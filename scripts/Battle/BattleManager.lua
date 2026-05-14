-- ============================================================================
-- BattleManager.lua - 回合制战斗流程控制器
-- 管理战斗初始化、回合制流程、行动执行、胜负判定、奖励结算
-- ============================================================================

local GameConfig    = require "Config.GameConfig"
local ElementConfig = require "Config.ElementConfig"
local PlayerData    = require "Core.PlayerData"
local DamageCalc    = require "Battle.DamageCalc"
local BuffSystem    = require "Battle.BuffSystem"
local SkillData     = require "Battle.SkillData"
local BattleAI      = require "Battle.BattleAI"
local DaoxingSystem = require "Systems.DaoxingSystem"
local PetTomeSystem = require "Systems.PetTomeSystem"
local ArtifactManager = require "Systems.ArtifactManager"

local M = {}

local function ForEachPetEpiphany(unit, trigger, callback)
    if not unit or not unit.isPet then return end
    local slots = unit.epiphanySlots or (unit.epiphanySkill and { unit.epiphanySkill }) or {}
    for _, slot in ipairs(slots) do
        local id = type(slot) == "table" and slot.id or slot
        local level = type(slot) == "table" and (slot.level or 1) or 1
        local data = id and SkillData.GetPetEpiphanySkillData(id, level)
        if data and data.trigger == trigger then
            callback(data, slot)
        elseif type(slot) == "table" and slot.trigger == trigger then
            callback(slot, slot)
        end
    end
end

local function RollEffect(effect)
    local rate = effect and effect.triggerRate
    return not rate or math.random() < rate
end

local function ApplyGuildSkillBonusToUnit(unit, guildSkills)
    if not unit or not guildSkills then return end
    local bonus = SkillData.CalcGuildSkillBattleBonus(guildSkills)
    for attr, value in pairs(bonus) do
        local before = unit[attr] or 0
        unit[attr] = before + value
        if attr == "maxHp" then
            unit.hp = math.min(unit.maxHp or unit.hp or 0, (unit.hp or 0) + math.max(0, value))
        elseif attr == "maxMp" then
            unit.mp = math.min(unit.maxMp or unit.mp or 0, (unit.mp or 0) + math.max(0, value))
        end
    end
end

-- ============================================================================
-- 战斗状态
-- ============================================================================
local STATE_IDLE          = "idle"
local STATE_PREPARE       = "prepare"
local STATE_COMMANDING    = "commanding"    -- 指令收集阶段（玩家逐个选指令）
local STATE_EXECUTING     = "executing"     -- 执行阶段（按速度排序依次出手）
local STATE_ROUND_END     = "round_end"
local STATE_VICTORY       = "victory"
local STATE_DEFEAT        = "defeat"

-- 兼容旧状态名（IsPlayerTurn 判断用）
local STATE_PLAYER_TURN   = STATE_COMMANDING

-- ============================================================================
-- 战斗数据
-- ============================================================================
local battle_ = nil
local battleType_ = nil  -- nil=普通战斗, "dao_monster"=刷道战斗
local waitingForContinue_ = false
-- 指令收集
local pendingCommands_ = {}       -- { unit, action } 玩家方已收集的指令
local commandQueue_ = {}          -- 等待玩家输入的玩家方单位队列
local commandIdx_ = 0             -- 当前正在等输入的单位在 commandQueue_ 中的索引
-- 执行阶段
local execOrder_ = {}             -- 按速度排序后的执行顺序（所有单位+指令）
local execIdx_ = 0                -- 当前执行到第几个

-- ============================================================================
-- 回调管理（支持多个onFinish回调，避免互相覆盖）
-- ============================================================================
local onFinishCallbacks_ = {}
local onUpdateCallback_ = nil

-- ============================================================================
-- 初始化战斗
-- ============================================================================

--- 开始一场新战斗
---@param playerUnits table[] 玩家方单位 (玩家+宠物)
---@param enemyUnits table[] 敌方单位
---@param mapId string 当前地图ID
---@param battleType string|nil 战斗类型 ("dao_monster"=刷道, nil=普通)
function M.StartBattle(playerUnits, enemyUnits, mapId, battleType)
    battleType_ = battleType  -- 存储战斗类型，供 EndBattle 使用

    -- 守护助阵：给玩家方添加守护单位
    local GuardianAssistManager = require "Systems.GuardianAssistManager"
    local assistUnits = GuardianAssistManager.GetGuardianAssistUnits(PlayerData.GetPlayer())
    for _, au in ipairs(assistUnits) do
        table.insert(playerUnits, au)
    end

    -- 结拜兄弟效果：肝胆相照
    local BrotherhoodBattleHandler = require "Battle.BrotherhoodBattleHandler"
    BrotherhoodBattleHandler.AddLog = M.AddLog
    BrotherhoodBattleHandler.ApplyBrotherhoodEffects(playerUnits)

    battle_ = {
        state      = STATE_PREPARE,
        round      = 0,
        maxRound   = GameConfig.Game.BATTLE_MAX_ROUND,
        playerTeam = playerUnits,
        enemyTeam  = enemyUnits,
        mapId      = mapId or "",
        currentIdx = 0,
        actionQueue = {},
        battleLog  = {},
        rewards    = nil,
        onUpdate   = nil,   -- UI回调
        onFinish   = nil,   -- 结束回调
    }

    -- 初始化所有单位
    for _, unit in ipairs(battle_.playerTeam) do
        unit.buffs = unit.buffs or {}
        unit.alive = unit.hp > 0
        unit.defending = false

        -- 顿悟被动：战斗开始/常驻属性
        ForEachPetEpiphany(unit, "onBattleStart", function(data)
            local eff = data.effect or {}
            if eff.spdMult then
                unit.speed = math.floor((unit.speed or 0) * eff.spdMult)
                M.AddLog("✨ " .. unit.name .. " 顿悟[" .. (data.name or "疾风") .. "]触发，速度提升")
            end
        end)
        ForEachPetEpiphany(unit, "onPassive", function(data)
            local eff = data.effect or {}
            if eff.critRateAdd then
                unit.critRate = (unit.critRate or 0) + eff.critRateAdd
            end
        end)
    end
    for _, unit in ipairs(battle_.enemyTeam) do
        unit.buffs = unit.buffs or {}
        unit.alive = unit.hp > 0
        unit.defending = false
    end

    M.AddLog("战斗开始！")
    print("[BattleManager] Battle started: " .. #playerUnits .. " vs " .. #enemyUnits)
end

-- ============================================================================
-- 回合流程
-- ============================================================================

--- 开始新回合
function M.StartNewRound()
    if not battle_ then return end

    battle_.round = battle_.round + 1
    if battle_.round > battle_.maxRound then
        -- 超时平局 -> 判定为失败
        M.EndBattle(false)
        return
    end

    M.AddLog("--- 第 " .. battle_.round .. " 回合 ---")

    -- 重置防御状态
    for _, unit in ipairs(battle_.playerTeam) do
        unit.defending = false
    end
    for _, unit in ipairs(battle_.enemyTeam) do
        unit.defending = false
    end

    -- 处理回合开始DOT
    local allUnits = M.GetAllAliveUnits()
    for _, unit in ipairs(allUnits) do
        local dotLogs = BuffSystem.ProcessTurnStart(unit)
        for _, log in ipairs(dotLogs) do
            if log.type == "dot_damage" then
                M.AddLog(log.target .. " 受到" .. log.buff .. "伤害 " .. log.value)
            elseif log.type == "dot_heal" then
                M.AddLog(log.target .. " " .. log.buff .. "恢复 " .. log.value)
            end
        end
    end

    -- 检查DOT是否导致死亡
    if M.CheckBattleEnd() then return end

    -- 肝胆相照：每回合开始概率恢复气血
    local BrotherhoodBattleHandler = require "Battle.BrotherhoodBattleHandler"
    BrotherhoodBattleHandler.TryTriggerGandanxiangzhao(battle_.playerTeam)

    -- ========== 指令收集阶段 ==========
    -- 收集所有存活的玩家方单位，按速度降序排列（不分角色/宠物），依次让玩家选指令
    -- 问道端游：人物和宠物在回合行动顺序上统一按速度排序
    pendingCommands_ = {}
    commandQueue_ = {}
    commandIdx_ = 0

    -- 收集所有存活玩家单位
    local playerAlive = {}
    for _, unit in ipairs(battle_.playerTeam) do
        if unit.alive then
            table.insert(playerAlive, unit)
        end
    end
    -- 按速度降序排列
    table.sort(playerAlive, function(a, b)
        local sa = a.speed or 0
        local sb = b.speed or 0
        if sa == sb then
            return (a.agility or 0) > (b.agility or 0)
        end
        return sa > sb
    end)

    -- 根据控制状态分类处理
    for _, unit in ipairs(playerAlive) do
        if BuffSystem.IsStunned(unit) then
            -- stun/freeze/sleep → 完全无法行动，自动跳过
            M.AddLog(unit.name .. " 处于控制状态，无法行动")
            table.insert(pendingCommands_, { unit = unit, action = { type = "stunned" } })
        elseif BuffSystem.IsSealed(unit) then
            -- seal(遗忘) → 只能选择普攻（技能禁用），仍需要选目标
            table.insert(commandQueue_, { unit = unit, sealed = true })
        elseif BuffSystem.IsConfused(unit) then
            -- confuse(混乱) → 自动随机攻击一个单位（敌我不分）
            M.AddLog(unit.name .. " 处于混乱状态，随机攻击！")
            -- 收集所有存活单位（含己方）
            local allTargets = {}
            for _, u in ipairs(battle_.enemyTeam) do if u.alive then table.insert(allTargets, u) end end
            for _, u in ipairs(battle_.playerTeam) do if u.alive and u ~= unit then table.insert(allTargets, u) end end
            local target = nil
            if #allTargets > 0 then
                target = allTargets[math.random(#allTargets)]
            end
            table.insert(pendingCommands_, { unit = unit, action = { type = "attack", targetIdx = nil, confuseTarget = target } })
        else
            -- 正常单位，需要玩家选指令
            table.insert(commandQueue_, { unit = unit })
        end
    end

    print("[BattleManager] Command phase: " .. #commandQueue_ .. " units need commands, " .. #pendingCommands_ .. " auto-skipped")
    for qi, qu in ipairs(commandQueue_) do
        print("[BattleManager]   commandQueue_[" .. qi .. "] = " .. qu.unit.name .. " isPet=" .. tostring(qu.unit.isPet) .. " sealed=" .. tostring(qu.sealed or false))
    end

    -- 开始收集第一个单位的指令
    M.NextCommand()
end



-- ============================================================================
-- 指令收集阶段
-- ============================================================================

--- 收集下一个玩家方单位的指令
function M.NextCommand()
    if not battle_ then return end

    commandIdx_ = commandIdx_ + 1

    -- 所有玩家方单位已收集完指令 -> 进入执行阶段
    if commandIdx_ > #commandQueue_ then
        print("[BattleManager] All commands collected (" .. #pendingCommands_ .. " total) -> StartExecution")
        M.StartExecution()
        return
    end

    local entry = commandQueue_[commandIdx_]
    local unit = entry.unit
    print("[BattleManager] NextCommand: idx=" .. commandIdx_ .. "/" .. #commandQueue_
        .. " name=" .. unit.name .. (unit.isPet and " (PET)" or "") .. (entry.sealed and " (SEALED)" or ""))

    -- 设置当前单位（用于 UI 显示和 GetCurrentUnit）
    battle_.currentIdx = commandIdx_
    battle_.state = STATE_COMMANDING

    -- 通知 UI 显示该单位的操作按钮
    if battle_.onUpdate then
        battle_.onUpdate("player_turn", unit)
    end
end

--- 获取当前正在选指令的单位
function M.GetCommandingUnit()
    if commandIdx_ >= 1 and commandIdx_ <= #commandQueue_ then
        return commandQueue_[commandIdx_].unit
    end
    return nil
end

-- ============================================================================
-- 执行阶段：所有单位按速度排序依次出手
-- ============================================================================

--- 开始执行阶段
function M.StartExecution()
    if not battle_ then return end

    battle_.state = STATE_EXECUTING

    -- 1. 为敌方存活单位生成 AI 指令
    for _, enemy in ipairs(battle_.enemyTeam) do
        if enemy.alive then
            if BuffSystem.IsStunned(enemy) then
                M.AddLog(enemy.name .. " 处于眩晕状态，无法行动")
                table.insert(pendingCommands_, { unit = enemy, action = { type = "stunned" } })
            else
                local decision = BattleAI.DecideAction(enemy, battle_.enemyTeam, battle_.playerTeam)
                table.insert(pendingCommands_, { unit = enemy, action = decision })
            end
        end
    end

    -- 2. 按速度降序排序所有指令
    table.sort(pendingCommands_, function(a, b)
        local sa = a.unit.speed or 0
        local sb = b.unit.speed or 0
        if sa == sb then
            return (a.unit.agility or 0) > (b.unit.agility or 0)
        end
        return sa > sb
    end)

    -- 打印执行顺序
    local orderStr = "[BattleManager] ExecOrder (round " .. battle_.round .. "): "
    for i, cmd in ipairs(pendingCommands_) do
        local tag = cmd.unit.isPet and "[PET]" or (cmd.unit.isPlayer and "[PLAYER]" or "[ENEMY]")
        orderStr = orderStr .. i .. "." .. cmd.unit.name .. tag
            .. "(spd=" .. (cmd.unit.speed or 0) .. ",act=" .. (cmd.action.type or cmd.action.action or "?") .. ") "
    end
    print(orderStr)

    execOrder_ = pendingCommands_
    execIdx_ = 0

    -- 开始执行第一个
    M.ExecNext()
end

--- 执行下一个单位的行动
function M.ExecNext()
    if not battle_ then return end

    execIdx_ = execIdx_ + 1

    -- 跳过已死亡的单位（可能在前面的行动中被击杀）
    while execIdx_ <= #execOrder_ do
        if execOrder_[execIdx_].unit.alive then
            break
        end
        print("[BattleManager] ExecNext: skip dead " .. execOrder_[execIdx_].unit.name)
        execIdx_ = execIdx_ + 1
    end

    -- 所有执行完毕 -> 回合结束
    if execIdx_ > #execOrder_ then
        print("[BattleManager] All actions executed -> EndRound (round=" .. battle_.round .. ")")
        M.EndRound()
        return
    end

    local cmd = execOrder_[execIdx_]
    local unit = cmd.unit
    local action = cmd.action
    local unitType = unit.isPet and "PET" or (unit.isPlayer and "PLAYER" or "ENEMY")
    print("[BattleManager] ExecNext: idx=" .. execIdx_ .. "/" .. #execOrder_
        .. " name=" .. unit.name .. " type=" .. unitType
        .. " action=" .. (action.type or action.action or "?"))

    -- 处理眩晕
    if action.type == "stunned" then
        if battle_.onUpdate then
            battle_.onUpdate("action_stunned", { actor = unit })
        end
        waitingForContinue_ = true
        return
    end

    -- 执行行动
    if unit.isPlayer then
        M.ExecuteCommand(unit, action)
    else
        M.ExecuteEnemyCommand(unit, action)
    end
end

--- 执行玩家方单位的预存指令
function M.ExecuteCommand(unit, action)
    if not unit.alive then
        M.ExecNext()
        return
    end

    if action.type == "defend" then
        unit.defending = true
        M.AddLog(unit.name .. " 采取防御姿态")
        if battle_.onUpdate then
            battle_.onUpdate("action_defend", { actor = unit })
        end

    elseif action.type == "skill" then
        local skill = nil
        for _, s in ipairs(unit.skills) do
            if s.id == action.skillId then
                skill = s
                break
            end
        end

        if not skill then
            M.AddLog(unit.name .. " 技能不存在")
            M.ExecNext()
            return
        end

        -- 执行时再次检查MP（可能被前面的行动影响）
        if unit.mp < (skill.mpCost or 0) then
            M.AddLog(unit.name .. " 法力不足，改为普攻")
            -- 法力不足，自动改为普攻第一个存活敌人
            local target = nil
            for _, e in ipairs(battle_.enemyTeam) do
                if e.alive then target = e; break end
            end
            if target then
                local result = DamageCalc.CalcPhysical(unit, target, 1.0)
                local dmgResult = DamageCalc.ApplyDamage(target, result.damage)
                local critStr = result.isCrit and " [暴击]" or ""
                M.AddLog(unit.name .. " 攻击 " .. target.name .. "，造成 " .. result.damage .. " 点伤害" .. critStr)
                if dmgResult and dmgResult.revived then
                    M.AddLog("✨ " .. target.name .. " 亲密度触发复活！恢复" .. dmgResult.reviveHp .. "点生命")
                end
                if battle_.onUpdate then
                    battle_.onUpdate("action_attack", {
                        actor = unit, target = target,
                        damage = result.damage, isCrit = result.isCrit,
                    })
                end
            end
            waitingForContinue_ = true
            return
        end

        -- 扣蓝
        unit.mp = unit.mp - (skill.mpCost or 0)
        if skill.cooldown and skill.cooldown > 0 then
            skill.currentCooldown = skill.cooldown
        end
        M.ExecuteSkill(unit, skill, action.targetIdx)

    elseif action.type == "attack" then
        -- 混乱攻击：目标可能是敌人也可能是友方
        local target = nil
        if action.confuseTarget then
            target = action.confuseTarget
        else
            -- 正常攻击：重新验证目标（可能已被击杀），随机切换到一个存活敌人
            target = M.GetTargetByIdx(action.targetIdx, false)
            if not target or not target.alive then
                local aliveEnemies = {}
                for _, e in ipairs(battle_.enemyTeam) do
                    if e.alive then table.insert(aliveEnemies, e) end
                end
                if #aliveEnemies > 0 then
                    target = aliveEnemies[math.random(#aliveEnemies)]
                else
                    target = nil
                end
            end
        end
        if target and target.alive then
            -- 受击移除昏睡状态
            if BuffSystem.IsSleeping(target) then
                BuffSystem.RemoveBuff(target, "sleep")
                M.AddLog(target.name .. " 被攻击惊醒，解除昏睡")
            end

            local result = DamageCalc.CalcPhysical(unit, target, 1.0)
            local dmgResult = DamageCalc.ApplyDamage(target, result.damage)
            local critStr = result.isCrit and " [暴击]" or ""
            local targetTag = action.confuseTarget and " (混乱)" or ""
            M.AddLog(unit.name .. targetTag .. " 攻击 " .. target.name .. "，造成 " .. result.damage .. " 点伤害" .. critStr)
            if dmgResult and dmgResult.revived then
                M.AddLog("✨ " .. target.name .. " 亲密度触发复活！恢复" .. dmgResult.reviveHp .. "点生命")
            end
            if battle_.onUpdate then
                battle_.onUpdate("action_attack", {
                    actor = unit, target = target,
                    damage = result.damage, isCrit = result.isCrit,
                })
            end
        end

    elseif action.type == "item" then
        -- 使用道具（战斗中吃药或捕捉）
        if action.bagIndex then
            local ok, msg = M.ExecuteUseItem(action.bagIndex, action.targetIdx)
            if not ok then
                M.AddLog("使用物品失败: " .. (msg or "未知错误"))
            end
        end

    elseif action.type == "capture" then
        -- 徒手捕捉（不消耗道具，基础概率较低）
        local ok, msg = M.ExecuteBareCapture(action.targetIdx)
        if not ok then
            M.AddLog(msg or "捕捉失败")
        end
    end

    waitingForContinue_ = true
end

--- 执行敌方单位的 AI 指令
function M.ExecuteEnemyCommand(unit, decision)
    if not unit.alive then
        M.ExecNext()
        return
    end

    if decision.action == "skill" and decision.skill then
        unit.mp = unit.mp - (decision.skill.mpCost or 0)
        if decision.skill.cooldown and decision.skill.cooldown > 0 then
            decision.skill.currentCooldown = decision.skill.cooldown
        end
        local targetIdx = nil
        if decision.target then
            local searchTeam = decision.skill.target == "self" and battle_.enemyTeam or battle_.playerTeam
            if decision.skill.type == "buff" or decision.skill.type == "heal" or decision.skill.target == "single_ally" or decision.skill.target == "all_ally" then
                searchTeam = battle_.enemyTeam
            end
            for i, u in ipairs(searchTeam) do
                if u.id == decision.target.id then
                    targetIdx = i
                    break
                end
            end
        end
        M.ExecuteSkill(unit, decision.skill, targetIdx)
    else
        -- 普攻
        local target = decision.target
        if not target or not target.alive then
            local aliveTargets = {}
            for _, p in ipairs(battle_.playerTeam) do
                if p.alive then table.insert(aliveTargets, p) end
            end
            if #aliveTargets > 0 then
                target = aliveTargets[math.random(1, #aliveTargets)]
            end
        end

        if target then
            -- 受击移除昏睡状态
            if BuffSystem.IsSleeping(target) then
                BuffSystem.RemoveBuff(target, "sleep")
                M.AddLog(target.name .. " 被攻击惊醒，解除昏睡")
            end

            local result = DamageCalc.CalcPhysical(unit, target, 1.0)
            local dmgResult = DamageCalc.ApplyDamage(target, result.damage)
            local critStr = result.isCrit and " [暴击]" or ""
            M.AddLog(unit.name .. " 攻击 " .. target.name .. "，造成 " .. result.damage .. " 点伤害" .. critStr)
            if dmgResult and dmgResult.revived then
                M.AddLog("✨ " .. target.name .. " 亲密度触发复活！恢复" .. dmgResult.reviveHp .. "点生命")
            end
            if battle_.onUpdate then
                battle_.onUpdate("action_attack", {
                    actor = unit, target = target,
                    damage = result.damage, isCrit = result.isCrit,
                })
            end
        end
    end

    waitingForContinue_ = true
end

--- 回合结束处理
function M.EndRound()
    if not battle_ then return end

    -- 处理Buff减少
    local allAlive = M.GetAllAliveUnits()
    for _, unit in ipairs(allAlive) do
        local expired = BuffSystem.ProcessTurnEnd(unit)
        for _, log in ipairs(expired) do
            M.AddLog(log.target .. " 的 " .. log.buff .. " 效果消失")
        end
    end

    -- 减少技能冷却
    for _, unit in ipairs(allAlive) do
        if unit.skills then
            for _, skill in ipairs(unit.skills) do
                if (skill.currentCooldown or 0) > 0 then
                    skill.currentCooldown = skill.currentCooldown - 1
                end
            end
        end
    end

    battle_.state = STATE_ROUND_END

    -- 开始下一回合
    M.StartNewRound()
end

-- ============================================================================
-- 行动执行
-- ============================================================================

--- 收集玩家行动指令（指令阶段，不立刻执行，存到 pendingCommands_）
---@param action table {type="attack"|"skill"|"defend"|"item"|"capture", skillId, targetIdx, bagIndex}
function M.ExecutePlayerAction(action)
    if not battle_ or battle_.state ~= STATE_COMMANDING then return end

    local unit = M.GetCommandingUnit()
    if not unit or not unit.alive then
        M.NextCommand()
        return
    end

    -- 检查封印状态（封印状态下只能普攻）
    local currentEntry = commandQueue_[commandIdx_]
    if currentEntry and currentEntry.sealed then
        if action.type ~= "attack" then
            if battle_.onUpdate then
                battle_.onUpdate("sealed_warning", unit)
            end
            return
        end
    end

    -- 技能法力检查（指令阶段就检查，不够让玩家重选）
    if action.type == "skill" then
        local skill = nil
        for _, s in ipairs(unit.skills) do
            if s.id == action.skillId then skill = s; break end
        end
        if skill and unit.mp < (skill.mpCost or 0) then
            if battle_.onUpdate then
                battle_.onUpdate("mp_insufficient", unit)
            end
            return
        end
    end

    -- 存储指令
    table.insert(pendingCommands_, { unit = unit, action = action })
    print("[BattleManager] Command stored: " .. unit.name .. " -> " .. action.type)

    -- 推进到下一个玩家方单位
    M.NextCommand()
end

--- UI动画完成后调用，继续执行下一个行动
function M.RequestContinue()
    if not waitingForContinue_ then
        print("[BattleManager] RequestContinue called but NOT waiting - IGNORING (prevent double-advance)")
        return
    end
    waitingForContinue_ = false
    print("[BattleManager] RequestContinue -> ExecNext")
    if M.CheckBattleEnd() then return end
    M.ExecNext()
end

--- 强制解除卡住状态（仅在UI检测到长时间无响应时调用）
function M.ForceUnstuck()
    print("[BattleManager] ForceUnstuck called! state=" .. tostring(battle_ and battle_.state) .. " waiting=" .. tostring(waitingForContinue_))
    waitingForContinue_ = false
    if not battle_ then return end
    if M.CheckBattleEnd() then return end
    M.ExecNext()
end

--- 执行技能
function M.ExecuteSkill(user, skill, targetIdx)
    -- 应用灵气消耗（天书）
    if user.isPet and user.tomes then
        for _, t in ipairs(user.tomes) do
            PetTomeSystem.ConsumeLingqi(t, false)
        end
    end

    if skill.type == "physical" or skill.type == "magic" then
        -- 伤害技能
        local targets = {}

        -- 法宝战斗开始时触发
        local artBattleStart = ArtifactManager.CheckBattleTrigger(user, "onBattleStart")
        if artBattleStart then
            M.AddLog("✨ 法宝[" .. artBattleStart.name .. "]效果触发！全队防御提升")
            if artBattleStart.id == "art_jiulong" then
                for _, pu in ipairs(battle_.playerTeam) do
                    if pu.alive then
                        BuffSystem.AddBuff(pu, "def_up", 5, 0.3, user.name)
                        BuffSystem.AddBuff(pu, "seal_resist", 5, 0.2, user.name)
                    end
                end
            end
        end

        if skill.target == "all_enemy" then
            -- 群体攻击
            if user.isPlayer then
                for _, e in ipairs(battle_.enemyTeam) do
                    if e.alive then table.insert(targets, e) end
                end
            else
                for _, p in ipairs(battle_.playerTeam) do
                    if p.alive then table.insert(targets, p) end
                end
            end
        else
            -- 单体攻击（目标阵亡时随机切换到存活敌人）
            local t = M.GetTargetByIdx(targetIdx, not user.isPlayer)
            if not t or not t.alive then
                local enemyTeam = user.isPlayer and battle_.enemyTeam or battle_.playerTeam
                local aliveTargets = {}
                for _, e in ipairs(enemyTeam) do
                    if e.alive then table.insert(aliveTargets, e) end
                end
                if #aliveTargets > 0 then
                    t = aliveTargets[math.random(#aliveTargets)]
                end
            end
            if t and t.alive then
                table.insert(targets, t)
            end
        end

        for _, target in ipairs(targets) do
            local result
            if skill.type == "physical" then
                result = DamageCalc.CalcPhysical(user, target, skill.power)

                -- 顿悟：低血狂暴、物攻吸血、攻击施毒
                ForEachPetEpiphany(user, "onHpLow", function(data)
                    local eff = data.effect or {}
                    if (user.hp or 0) / math.max(1, user.maxHp or 1) <= (eff.hpThreshold or 0.3) then
                        result.damage = math.floor(result.damage * (eff.atkMult or 1.2))
                        M.AddLog("✨ " .. user.name .. " 顿悟[" .. (data.name or "狂暴之力") .. "]触发，伤害提升")
                    end
                end)
                ForEachPetEpiphany(user, "onPhysAtk", function(data)
                    local eff = data.effect or {}
                    if eff.healPct and RollEffect(eff) then
                        local heal = math.floor(result.damage * eff.healPct)
                        user.hp = math.min(user.maxHp or user.hp, (user.hp or 0) + heal)
                        M.AddLog("✨ " .. user.name .. " 顿悟[" .. (data.name or "吸血") .. "]触发，恢复" .. heal .. "点气血")
                    end
                end)
                ForEachPetEpiphany(user, "onAtk", function(data)
                    local eff = data.effect or {}
                    if eff.poisonPower and RollEffect(eff) then
                        BuffSystem.AddBuff(target, "poison", eff.duration or 3, eff.poisonPower, user.name)
                        M.AddLog("✨ " .. user.name .. " 顿悟[" .. (data.name or "死亡毒") .. "]触发，" .. target.name .. " 中毒")
                    end
                end)

                -- 法宝触发：混元金斗(2.5倍)/麒麟臂(附加伤害)/盘古斧(全体)
                local art = ArtifactManager.CheckBattleTrigger(user, "onPhysAtk")
                if art then
                    if art.id == "art_hunyuan" then
                        result.damage = math.floor(result.damage * 2.5)
                        M.AddLog("✨ 法宝[混元金斗]触发！伤害x2.5，造成" .. result.damage .. "点伤害")
                    elseif art.id == "art_qilin" then
                        local extra = math.floor(result.damage * 0.5)
                        result.damage = result.damage + extra
                        M.AddLog("✨ 法宝[麒麟臂]触发！附加" .. extra .. "点伤害")
                    elseif art.id == "art_pangu" then
                        local allDmg = math.floor(result.damage * 0.6)
                        for _, e in ipairs(battle_.enemyTeam) do
                            if e.alive and e ~= target then
                                DamageCalc.ApplyDamage(e, allDmg)
                                M.AddLog("✨ 法宝[盘古斧]溅射" .. e.name .. "，" .. allDmg .. "点伤害")
                            end
                        end
                    end
                end

                -- 天书触发(物理)
                local tome = PetTomeSystem.CheckTrigger(user, "onPhysAtk")
                if tome then
                    PetTomeSystem.ConsumeLingqi(tome, true)
                    local def = PetTomeSystem.GetTomeDef(tome.id)
                    if def and def.category == "physical" then
                        if tome.id == "tome_kuangbao" then
                            -- 狂暴：溅射群伤
                            local splashTargets = {}
                            if user.isPlayer then
                                for _, e in ipairs(battle_.enemyTeam) do
                                    if e.alive and e ~= target then
                                        table.insert(splashTargets, e)
                                    end
                                end
                            end
                            for _, st in ipairs(splashTargets) do
                                local splashDmg = math.floor(result.damage * 0.5)
                                DamageCalc.ApplyDamage(st, splashDmg)
                                M.AddLog(user.name .. " 天书[狂暴]溅射 " .. st.name .. "，造成 " .. splashDmg .. " 点伤害")
                            end
                        elseif tome.id == "tome_potian" then
                            -- 破天：无视防御（在CalcPhysical中已处理ignoreDef）
                            M.AddLog(user.name .. " 天书[破天]触发，无视防御！")
                        elseif tome.id == "tome_moyin" then
                            -- 魔引：吸蓝
                            local mpSteal = math.floor(target.maxMp * 0.20)
                            target.mp = math.max(0, target.mp - mpSteal)
                            user.mp = math.min(user.maxMp, (user.mp or 0) + mpSteal)
                            M.AddLog(user.name .. " 天书[魔引]吸取 " .. target.name .. " " .. mpSteal .. " 点法力")
                        end
                    elseif def and def.category == "element" then
                        -- 五行天书：附加额外法术伤害
                        local extraDmg = math.floor(result.damage * 0.4)
                        DamageCalc.ApplyDamage(target, extraDmg)
                        M.AddLog(user.name .. " 天书[" .. def.name .. "]附加" .. extraDmg .. "点法术伤害")
                    end
                end
            else
                result = DamageCalc.CalcMagic(user, target, skill.power, skill.element)

                -- 顿悟：攻击施毒（法术同样属于攻击触发）
                ForEachPetEpiphany(user, "onAtk", function(data)
                    local eff = data.effect or {}
                    if eff.poisonPower and RollEffect(eff) then
                        BuffSystem.AddBuff(target, "poison", eff.duration or 3, eff.poisonPower, user.name)
                        M.AddLog("✨ " .. user.name .. " 顿悟[" .. (data.name or "死亡毒") .. "]触发，" .. target.name .. " 中毒")
                    end
                end)

                -- 法宝触发：番天印(多秒1个)/金仙镯(降抗)/伏羲琴(混乱)
                local art = ArtifactManager.CheckBattleTrigger(user, "onMagicAtk")
                if art then
                    if art.id == "art_fantian" then
                        -- 多秒1个目标
                        local extraTarget = nil
                        for _, e in ipairs(battle_.enemyTeam) do
                            if e.alive and e ~= target then extraTarget = e; break end
                        end
                        if extraTarget then
                            local extraDmg = math.floor(result.damage * 0.7)
                            DamageCalc.ApplyDamage(extraTarget, extraDmg)
                            M.AddLog("✨ 法宝[番天印]多秒1个目标，" .. extraTarget.name .. "受到" .. extraDmg .. "点伤害")
                        end
                    elseif art.id == "art_jinxian" then
                        if target.alive then
                            BuffSystem.AddBuff(target, "magic_def_down", 3, 0.3, user.name)
                            M.AddLog("✨ 法宝[金仙镯]降低" .. target.name .. "法抗30%")
                        end
                    elseif art.id == "art_fuxi" then
                        if math.random() < 0.5 then
                            BuffSystem.AddBuff(target, "confuse", 1, 1.0, user.name)
                            M.AddLog("✨ 法宝[伏羲琴]混乱了" .. target.name)
                        end
                    end
                end

                -- 天书：法术攻击触发检测
                local tome = PetTomeSystem.CheckTrigger(user, "onMagicAtk")
                if tome then
                    PetTomeSystem.ConsumeLingqi(tome, true)
                    if tome.id == "tome_xiuluo" then
                        -- 修罗术：法术连击（再放一次法术）
                        local comboDmg = math.floor(result.damage * 0.7)
                        DamageCalc.ApplyDamage(target, comboDmg)
                        M.AddLog(user.name .. " 天书[修罗术]连击！额外造成 " .. comboDmg .. " 点伤害")
                    elseif tome.id == "tome_nuji" then
                        -- 怒击：法术暴击
                        local critBonus = math.floor(result.damage * 0.5)
                        DamageCalc.ApplyDamage(target, critBonus)
                        M.AddLog(user.name .. " 天书[怒击]法术暴击！额外 " .. critBonus .. " 点伤害")
                    elseif tome.id == "tome_xiangmozhan" then
                        -- 降魔斩：忽视抗性（在CalcMagic中已处理）
                        M.AddLog(user.name .. " 天书[降魔斩]无视法术抗性！")
                    end
                end
            end

            local dmgResult = DamageCalc.ApplyDamage(target, result.damage)
            local critStr = result.isCrit and " [暴击]" or ""
            M.AddLog(user.name .. " 使用 " .. skill.name .. " 对 " .. target.name .. " 造成 " .. result.damage .. " 点伤害" .. critStr)
            if dmgResult and dmgResult.revived then
                M.AddLog("✨ " .. target.name .. " 亲密度触发复活！恢复" .. dmgResult.reviveHp .. "点生命")
            end
            if target.isPet and (not target.alive) then
                ForEachPetEpiphany(target, "onDeath", function(data)
                    local eff = data.effect or {}
                    if RollEffect({ triggerRate = eff.reviveRate or 0 }) then
                        local reviveHp = math.max(1, math.floor((target.maxHp or 1) * (eff.reviveHpPct or 0.2)))
                        target.alive = true
                        target.hp = reviveHp
                        M.AddLog("✨ " .. target.name .. " 顿悟[" .. (data.name or "复活") .. "]触发，恢复" .. reviveHp .. "点气血")
                    end
                end)
            end
            ForEachPetEpiphany(target, "onHit", function(data)
                local eff = data.effect or {}
                if target.alive and eff.defMult and RollEffect(eff) then
                    BuffSystem.AddBuff(target, "def_up", eff.duration or 2, eff.defMult - 1, target.name)
                    M.AddLog("✨ " .. target.name .. " 顿悟[" .. (data.name or "铁骨") .. "]触发，防御提升")
                end
            end)
            if skill.type == "physical" then
                ForEachPetEpiphany(target, "onPhysHit", function(data)
                    local eff = data.effect or {}
                    if not target.alive then return end
                    if eff.counterRate and math.random() < eff.counterRate and user.alive then
                        local counter = DamageCalc.CalcPhysical(target, user, eff.counterDmg or 0.6)
                        DamageCalc.ApplyDamage(user, counter.damage)
                        M.AddLog("✨ " .. target.name .. " 顿悟[" .. (data.name or "反击") .. "]触发，反击造成" .. counter.damage .. "点伤害")
                    end
                end)
            end

            -- 附加效果
            if skill.effect and target.alive then
                local applyChance = 0.5 + (skill.level or 1) * 0.05
                if math.random() < applyChance then
                    BuffSystem.AddBuff(target, skill.effect.type, skill.effect.duration, skill.effect.power, user.name)
                    M.AddLog(target.name .. " 被附加了 " .. (BuffSystem.BuffTypes[skill.effect.type] and BuffSystem.BuffTypes[skill.effect.type].name or skill.effect.type))
                end
            end

            if battle_.onUpdate then
                battle_.onUpdate("action_skill", {
                    actor = user, target = target, skill = skill,
                    damage = result.damage, isCrit = result.isCrit,
                })
            end
        end

    elseif skill.type == "heal" then
        -- 治疗
        local target = nil
        if skill.target == "self" then
            target = user
        elseif skill.target == "single_ally" then
            target = M.GetTargetByIdx(targetIdx, user.isPlayer)
            if not target then target = user end
        end

        if target then
            local result = DamageCalc.CalcHeal(user, target, skill.power)
            DamageCalc.ApplyHeal(target, result.heal)

            local critStr = result.isCrit and " [暴击治疗]" or ""
            M.AddLog(user.name .. " 使用 " .. skill.name .. " 治疗 " .. target.name .. "，恢复 " .. result.heal .. " 点生命" .. critStr)

            -- 凝心术（拉心）：治疗同时提升气血上限+持续恢复
            local skName = skill.name or ""
            if skName:find("凝心") or skName:find("拉心") then
                -- 临时提升maxHp（战斗结束同步后会恢复）
                local maxHpBoost = math.floor(target.maxHp * 0.15)
                target.maxHp = target.maxHp + maxHpBoost
                -- 也提升当前HP相应比例
                target.hp = target.hp + maxHpBoost
                -- 添加持续恢复Buff
                BuffSystem.AddBuff(target, "regen", 3, 0.05, user.name)
                M.AddLog("✨ 凝心术效果：" .. target.name .. " 气血上限提升" .. maxHpBoost .. "，获得持续恢复")
            end

            if battle_.onUpdate then
                battle_.onUpdate("action_heal", {
                    actor = user, target = target, skill = skill,
                    heal = result.heal, isCrit = result.isCrit,
                })
            end
        end

    elseif skill.type == "buff" then
        -- Buff技能
        local target = nil
        if skill.target == "self" then
            target = user
        elseif skill.target == "single_ally" then
            target = M.GetTargetByIdx(targetIdx, user.isPlayer)
            if not target then target = user end
        end

        if target and skill.effect then
            BuffSystem.AddBuff(target, skill.effect.type, skill.effect.duration, skill.effect.power, user.name)
            M.AddLog(user.name .. " 使用 " .. skill.name .. "，" .. target.name .. " 获得 " .. (BuffSystem.BuffTypes[skill.effect.type] and BuffSystem.BuffTypes[skill.effect.type].name or ""))

            if battle_.onUpdate then
                battle_.onUpdate("action_buff", {
                    actor = user, target = target, skill = skill,
                })
            end
        end

    elseif skill.type == "defend" then
        user.defending = true
        M.AddLog(user.name .. " 采取防御姿态")

    elseif skill.type == "seal" then
        -- 封印技能（遗忘/冰冻/昏睡/混乱）
        local target = nil
        if skill.target == "single" or skill.target == "single_enemy" then
            local team = user.isPlayer and battle_.enemyTeam or battle_.playerTeam
            if targetIdx and targetIdx >= 1 and targetIdx <= #team then
                target = team[targetIdx]
            else
                -- 自动找第一个存活目标
                for _, u in ipairs(team) do
                    if u.alive then target = u; break end
                end
            end
        end
        if target and target.alive then
            -- 成功率 = power * 0.5 + 随机 + 双方道行差影响
            local daoxingUser = user.daoXing or 0
            local daoxingTarget = target.daoXing or 0
            local daoFactor = 1.0 + (daoxingUser - daoxingTarget) / 1000
            local successRate = math.min(0.95, math.max(0.1, skill.power * 0.5 + math.random() * 0.3) * daoFactor)

            if math.random() < successRate then
                -- 根据技能名称/类别确定施加的Buff类型
                local buffType = "seal"  -- 默认遗忘
                local skName = skill.name or ""
                if skName:find("睡") or skName:find("sleep") then
                    buffType = "sleep"
                elseif skName:find("冻") or skName:find("冰") or skName:find("freeze") then
                    buffType = "freeze"
                elseif skName:find("混乱") or skName:find("confuse") then
                    buffType = "confuse"
                end
                local duration = 3
                BuffSystem.AddBuff(target, buffType, duration, skill.power, user.name)
                local buffName = (BuffSystem.BuffTypes[buffType] and BuffSystem.BuffTypes[buffType].name) or buffType
                M.AddLog(user.name .. " 使用 " .. skill.name .. "，" .. target.name .. " 被" .. buffName)
                if battle_.onUpdate then
                    battle_.onUpdate("action_skill", {
                        actor = user, target = target, skill = skill,
                        damage = 0, isCrit = false,
                    })
                end
            else
                M.AddLog(user.name .. " 使用 " .. skill.name .. " 对 " .. target.name .. " 施加失败")
            end
        end
    end
end



-- ============================================================================
-- 胜负判定
-- ============================================================================

function M.CheckBattleEnd()
    if not battle_ then return true end

    -- 检查玩家方全灭
    local playerAlive = false
    for _, unit in ipairs(battle_.playerTeam) do
        if unit.alive then
            playerAlive = true
            break
        end
    end

    if not playerAlive then
        M.EndBattle(false)
        return true
    end

    -- 检查敌方全灭
    local enemyAlive = false
    for _, unit in ipairs(battle_.enemyTeam) do
        if unit.alive then
            enemyAlive = true
            break
        end
    end

    if not enemyAlive then
        M.EndBattle(true)
        return true
    end

    return false
end

-- ============================================================================
-- 战斗结束与奖励
-- ============================================================================

function M.EndBattle(isVictory)
    if not battle_ then return end

    -- 批量模式：战斗结算涉及多次 Save，合并为一次云端同步
    local Save = require "Core.SaveSystem"
    Save.BeginBatch()

    if isVictory then
        battle_.state = STATE_VICTORY
        M.AddLog("=== 战斗胜利！ ===")

        -- 计算奖励
        local totalExp = 0
        local totalCopper = 0
        local drops = {}

        for _, enemy in ipairs(battle_.enemyTeam) do
            totalExp = totalExp + (enemy.exp or 0)

            -- 铜钱掉落
            if enemy.copperDrop then
                totalCopper = totalCopper + math.random(enemy.copperDrop.min, enemy.copperDrop.max)
            end

            -- 物品掉落
            if enemy.drops then
                for _, drop in ipairs(enemy.drops) do
                    if math.random() < drop.rate then
                        local qty = math.random(drop.min, drop.max)
                        table.insert(drops, { id = drop.id, count = qty })
                    end
                end
            end
        end

        battle_.rewards = {
            exp    = totalExp,
            copper = totalCopper,
            drops  = drops,
        }

        -- 应用奖励
        local player = PlayerData.GetPlayer()
        if player then
            PlayerData.AddExp(player, totalExp)
            player.money.copper = player.money.copper + totalCopper
            player.stats.totalBattles = player.stats.totalBattles + 1
            player.stats.totalWins = player.stats.totalWins + 1
            player.stats.totalKills = player.stats.totalKills + #battle_.enemyTeam

            -- 恢复玩家HP/MP到战斗后状态
            for _, unit in ipairs(battle_.playerTeam) do
                if unit.isPlayer then
                    player.hp = unit.hp
                    player.mp = unit.mp
                end
            end

            PlayerData.Save()

            -- 掉落物品实际入包（触发 collect_item 任务进度）
            if drops and #drops > 0 then
                local InventoryManager = require "Systems.InventoryManager"
                local ItemData = require "Systems.ItemData"
                for _, drop in ipairs(drops) do
                    local tmpl = ItemData.GetItemTemplate(drop.id)
                    if tmpl then
                        InventoryManager.AddItem(tmpl, drop.count)
                    else
                        -- 无物品模板时也触发 collect_item 进度（保底机制）
                        local QM = require "Systems.QuestManager"
                        QM.UpdateProgress("collect_item", drop.id, drop.count)
                    end
                end
            end

            -- 更新任务进度
            local QuestManager = require "Systems.QuestManager"
            QuestManager.UpdateProgress("win_battle", "any", 1)
            QuestManager.UpdateProgress("kill_monster", "any", #battle_.enemyTeam)
            -- 战斗采集：每场战斗胜利都产出通用材料进度（用于 collect_item 类任务）
            QuestManager.UpdateProgress("collect_item", "herb", #battle_.enemyTeam)

            -- 更新成就
            local AchievementManager = require "Systems.AchievementManager"
            AchievementManager.UpdateStat("totalKills", #battle_.enemyTeam)
            AchievementManager.UpdateStat("totalBattles", 1)

            -- 如果是刷道战斗，完成刷道任务
            if battleType_ == "dao_monster" then
                local ok, daoMsg = DaoxingSystem.CompleteDaoQuest()
                if ok then
                    M.AddLog(daoMsg)
                end
            end

            -- 如果是地星战斗，记录击杀
            for _, e in ipairs(battle_.enemyTeam or {}) do
                if e.isDiXing and e.diXingId then
                    local DiXingSystem = require "Systems.DiXingSystem"
                    local ok, dxMsg = DiXingSystem.KillDiXing(e.diXingId)
                    if ok then
                        M.AddLog("✨ " .. dxMsg)
                        -- 增加额外奖励显示
                        battle_.rewards = battle_.rewards or {}
                        battle_.rewards.dao = (battle_.rewards.dao or 0) + 20
                    end
                end
            end
        end -- 地星战斗结束

        -- 五神山修炼地图战斗：获得修为
        local WuShenShanSystem = require "Systems.WuShenShanSystem"
        if battle_.mapId and WuShenShanSystem.GetMountainByMap(battle_.mapId) then
            local leveled, xiuGain, daoGain = WuShenShanSystem.OnBattleWin(battle_.mapId)
            if xiuGain and xiuGain > 0 then
                M.AddLog("✨ 修为+" .. xiuGain .. (leveled and " 等级提升！" or ""))
            end
        end

        M.AddLog("获得经验: " .. totalExp .. " | 铜钱: " .. totalCopper)
    else
        battle_.state = STATE_DEFEAT
        M.AddLog("=== 战斗失败 ===")

        local player = PlayerData.GetPlayer()
        if player then
            player.stats.totalBattles = player.stats.totalBattles + 1
            -- 失败后HP恢复30%
            player.hp = math.floor(player.maxHp * 0.3)
            player.mp = math.floor(player.maxMp * 0.3)
            PlayerData.Save()
        end
    end

    print("[BattleManager] Battle ended: " .. (isVictory and "VICTORY" or "DEFEAT"))

    -- 宠物同步（出战宠物HP/MP/寿命/亲密度更新）
    local PetManager = require "Systems.PetManager"
    local activePet = PetManager.GetActivePet()
    if activePet then
        local playerUnit = nil
        for _, pu in ipairs(battle_.playerTeam or {}) do
            if pu and pu.isPlayer then playerUnit = pu; break end
        end
        if playerUnit then
            -- 同步出战宠物HP/MP
            for _, u in ipairs(battle_.playerTeam or {}) do
                if u and u.isPet then
                    PetManager.SyncPetAfterBattle(u)
                    break
                end
            end
        end
    end

    -- 结束批量模式：统一执行一次云端同步
    Save.EndBatch()

    -- 合并所有回调，统一执行
    local callbacks = {}
    if battle_.onFinish then
        table.insert(callbacks, battle_.onFinish)
        battle_.onFinish = nil   -- 立即清除，防止 battle_ 对象复用时残留
    end
    if onFinishCallbacks_ and #onFinishCallbacks_ > 0 then
        local cbs = onFinishCallbacks_
        onFinishCallbacks_ = {}
        for _, cb in ipairs(cbs) do
            table.insert(callbacks, cb)
        end
    end
    -- 统一执行（pcall 隔离，防止单个回调崩溃阻塞后续）
    for _, cb in ipairs(callbacks) do
        local ok, err = pcall(cb, isVictory, battle_.rewards)
        if not ok then
            Log.Warn("[BattleManager] onFinish callback error: %s", tostring(err))
        end
    end
end

-- ============================================================================
-- 辅助函数
-- ============================================================================

--- 战斗中使用的物品（吃药或捕捉）
function M.ExecuteUseItem(bagIndex, targetIdx)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end

    local slot = p.bag[bagIndex]
    if not slot then return false, "无效的物品" end

    local IM = require "Systems.InventoryManager"
    local ItemData = require "Systems.ItemData"
    local item = IM.GetSlotItem(slot)
    if not item then return false, "无效的物品" end
    -- 始终从模板获取 effect（不信任存档数据，防止 effect 丢失或为空表）
    local tmpl = nil
    if item.id then
        tmpl = ItemData.GetItemTemplate(item.id)
    end
    if not tmpl and item.name then
        tmpl = ItemData.GetItemTemplateByName(item.name)
    end
    if tmpl and tmpl.effect then
        item.effect = tmpl.effect
        if not item.id then item.id = tmpl.id end
    end
    local effect = item.effect

    -- 兼容 ShopData 格式（{type="heal_hp",value=N} / {type="heal_mp",value=N}）
    -- 统一转为 ItemData 格式（{hp=N} / {mp=N}）
    if effect and not effect.hp and not effect.mp then
        if effect.type == "heal_hp" and effect.value then
            effect.hp = effect.value
        elseif effect.type == "heal_mp" and effect.value then
            effect.mp = effect.value
        end
    end

    local msg = "使用了" .. (item.name or "物品")

    -- HP恢复（支持 targetIdx 选择己方目标）
    if effect and effect.hp then
        local unit
        if targetIdx then
            unit = M.GetTargetByIdx(targetIdx, true)
        end
        if not unit then unit = M.GetCurrentUnit() end
        if not unit then return false, "无当前单位" end
        local oldHp = unit.hp
        unit.hp = math.min(unit.maxHp, unit.hp + effect.hp)
        local healed = unit.hp - oldHp
        msg = msg .. "，" .. unit.name .. "恢复" .. healed .. "点生命"
        M.AddLog(msg)
        -- 同步数据：区分人物和宠物
        if unit.isPlayer and not unit.isPet then
            p.hp = unit.hp
        elseif unit.isPet then
            local PetManager = require "Systems.PetManager"
            local pet = PetManager.GetActivePet()
            if pet then pet.hp = unit.hp end
        end
        M.RemoveItem(bagIndex)
        return true, msg
    end

    -- MP恢复（支持 targetIdx 选择己方目标）
    if effect and effect.mp then
        local unit
        if targetIdx then
            unit = M.GetTargetByIdx(targetIdx, true)
        end
        if not unit then unit = M.GetCurrentUnit() end
        if not unit then return false, "无当前单位" end
        local oldMp = unit.mp
        unit.mp = math.min(unit.maxMp, unit.mp + effect.mp)
        local restored = unit.mp - oldMp
        msg = msg .. "，" .. unit.name .. "恢复" .. restored .. "点法力"
        M.AddLog(msg)
        if unit.isPlayer and not unit.isPet then
            p.mp = unit.mp
        elseif unit.isPet then
            local PetManager = require "Systems.PetManager"
            local pet = PetManager.GetActivePet()
            if pet then pet.mp = unit.mp end
        end
        M.RemoveItem(bagIndex)
        return true, msg
    end

    -- 复活阵亡队友（兼容两种格式: { revive = true, reviveRate = 0.3 } 和 { type = "revive", value = 0.5 }）
    if effect and (effect.revive or effect.type == "revive") then
        local target = M.GetTargetByIdx(targetIdx, true)
        if not target then
            -- 没指定目标，自动找第一个阵亡的己方单位
            for _, u in ipairs(battle_.playerTeam) do
                if not u.alive and not u.captured then
                    target = u
                    break
                end
            end
        end
        if not target then
            return false, "没有可复活的目标"
        end
        if target.alive then
            return false, target.name .. "还活着，不需要复活"
        end
        -- 复活并恢复一定比例HP（兼容 reviveRate 和 value 两种字段名）
        local reviveRate = effect.reviveRate or effect.value or 0.3
        target.alive = true
        target.hp = math.max(1, math.floor(target.maxHp * reviveRate))
        msg = msg .. "，复活了" .. target.name .. "，恢复" .. target.hp .. "点生命"
        M.AddLog(msg)
        -- 同步数据
        if target.isPlayer and not target.isPet then
            p.hp = target.hp
        elseif target.isPet then
            local PetManager = require "Systems.PetManager"
            local pet = PetManager.GetActivePet()
            if pet then
                pet.hp = target.hp
                pet.alive = true
            end
        end
        M.RemoveItem(bagIndex)
        if battle_.onUpdate then
            battle_.onUpdate("action_revive", {
                actor = M.GetCurrentUnit(), target = target,
                heal = target.hp, itemName = item.name or "复活道具",
            })
        end
        return true, msg
    end

    -- 捕捉怪物
    if effect and effect.capture then
        local target = M.GetTargetByIdx(targetIdx, false)
        if not target or not target.alive then
            return false, "没有可捕捉的目标"
        end
        if not target.canCapture then
            return false, target.name .. "无法被捕捉"
        end

        -- 捕捉概率 = 道具基础概率 + 血量越低概率越高(最多+40%) → 有网概率大幅高于徒手
        local baseRate = effect.captureRate or 0.45
        local hpRatio = target.hp / math.max(1, target.maxHp)
        local hpBonus = (1 - hpRatio) * 0.40
        local totalRate = math.min(0.95, baseRate + hpBonus)

        local roll = math.random()
        if roll < totalRate then
            local PetManager = require "Systems.PetManager"
            local tmplId = target.captureTemplate or target.templateId or ("mob_" .. target.name)
            local quality = math.random(1, 3)
            local ok, cMsg = PetManager.CapturePet(tmplId, quality, target.level or 1)
            if ok then
                -- 捕捉成功，目标离开战斗（标记captured，不走阵亡表现）
                target.alive = false
                target.hp = 0
                target.captured = true
                M.RemoveItem(bagIndex)
                M.AddLog("🎯 成功捕捉" .. target.name .. "！")
                if battle_.onUpdate then
                    battle_.onUpdate("action_capture", { actor = M.GetCurrentUnit(), target = target, success = true })
                end
                return true, "成功捕捉" .. target.name
            else
                M.AddLog("捕捉失败: " .. cMsg)
                M.RemoveItem(bagIndex)
                if battle_.onUpdate then
                    battle_.onUpdate("action_capture", { actor = M.GetCurrentUnit(), target = target, success = false, msg = cMsg })
                end
                return false, cMsg
            end
        else
            local pct = math.floor(totalRate * 100)
            local failMsg = "捕捉失败（成功率" .. pct .. "%）"
            M.AddLog("捕捉" .. target.name .. "失败（成功率" .. pct .. "%）")
            M.RemoveItem(bagIndex)
            if battle_.onUpdate then
                battle_.onUpdate("action_capture", { actor = M.GetCurrentUnit(), target = target, success = false, msg = failMsg })
            end
            return false, failMsg
        end
    end

    return false, "该物品不能在战斗中使用"
end

--- 徒手捕捉（不消耗道具，基础概率较低）
function M.ExecuteBareCapture(targetIdx)
    if not battle_ then return false, "不在战斗中" end
    local target = M.GetTargetByIdx(targetIdx, false)
    if not target or not target.alive then
        return false, "没有可捕捉的目标"
    end
    if not target.canCapture then
        return false, target.name .. "无法被捕捉"
    end

    -- 徒手基础概率 20% + 血量越低概率越高(最多+40%) = 最高60%
    local baseRate = 0.20
    local hpRatio = target.hp / math.max(1, target.maxHp)
    local hpBonus = (1 - hpRatio) * 0.40
    local totalRate = math.min(0.60, baseRate + hpBonus)

    local roll = math.random()
    if roll < totalRate then
        local PetManager = require "Systems.PetManager"
        local tmplId = target.captureTemplate or target.templateId or ("mob_" .. target.name)
        local quality = math.random(1, 3)
        local ok, cMsg = PetManager.CapturePet(tmplId, quality, target.level or 1)
        if ok then
            target.alive = false
            target.hp = 0
            target.captured = true
            M.AddLog("🎯 徒手成功捕捉" .. target.name .. "！")
            if battle_.onUpdate then
                battle_.onUpdate("action_capture", { actor = M.GetCurrentUnit(), target = target, success = true })
            end
            return true, "成功捕捉" .. target.name
        else
            M.AddLog("捕捉失败: " .. cMsg)
            if battle_.onUpdate then
                battle_.onUpdate("action_capture", { actor = M.GetCurrentUnit(), target = target, success = false, msg = cMsg })
            end
            return false, cMsg
        end
    else
        local pct = math.floor(totalRate * 100)
        local failMsg = "捕捉失败（成功率" .. pct .. "%）"
        M.AddLog("徒手捕捉" .. target.name .. failMsg)
        if battle_.onUpdate then
            battle_.onUpdate("action_capture", { actor = M.GetCurrentUnit(), target = target, success = false, msg = failMsg })
        end
        return false, failMsg
    end
end

function M.RemoveItem(bagIndex)
    local p = PlayerData.GetPlayer()
    if not p or not p.bag then return end
    local slot = p.bag[bagIndex]
    if not slot then return end
    slot.count = (slot.count or 1) - 1
    if slot.count <= 0 then
        table.remove(p.bag, bagIndex)
    end
end

function M.GetAllAliveUnits()
    local units = {}
    if not battle_ then return units end
    for _, unit in ipairs(battle_.playerTeam) do
        if unit.alive then table.insert(units, unit) end
    end
    for _, unit in ipairs(battle_.enemyTeam) do
        if unit.alive then table.insert(units, unit) end
    end
    return units
end

function M.GetTargetByIdx(idx, isPlayerTeam)
    if not battle_ or not idx then return nil end
    local team = isPlayerTeam and battle_.playerTeam or battle_.enemyTeam
    if idx >= 1 and idx <= #team then
        return team[idx]
    end
    return nil
end

function M.AddLog(msg)
    if not battle_ then return end
    table.insert(battle_.battleLog, msg)
    print("[Battle] " .. msg)
end

function M.GetBattle()
    return battle_
end

function M.GetState()
    return battle_ and battle_.state or STATE_IDLE
end

function M.GetLog()
    return battle_ and battle_.battleLog or {}
end

function M.GetRound()
    return battle_ and battle_.round or 0
end

function M.IsPlayerTurn()
    return battle_ and battle_.state == STATE_PLAYER_TURN
end

function M.GetCurrentUnit()
    if not battle_ then return nil end
    -- 指令收集阶段：返回当前正在选指令的玩家方单位
    if battle_.state == STATE_COMMANDING then
        return M.GetCommandingUnit()
    end
    -- 执行阶段：返回当前正在执行行动的单位
    if battle_.state == STATE_EXECUTING and execIdx_ >= 1 and execIdx_ <= #execOrder_ then
        return execOrder_[execIdx_].unit
    end
    return nil
end

function M.SetOnUpdate(callback)
    if battle_ then battle_.onUpdate = callback end
end

function M.SetOnFinish(callback)
    if not callback then return end
    if not battle_ then
        table.insert(onFinishCallbacks_, callback)
        return
    end
    battle_.onFinish = callback
end

function M.AddOnFinish(callback)
    if not callback then return end
    if not onFinishCallbacks_ then onFinishCallbacks_ = {} end
    table.insert(onFinishCallbacks_, callback)
end

--- 将玩家数据转为战斗单位
function M.CreatePlayerUnit(playerData)
    local SkillSystem = require "Systems.SkillSystem"
    local skills = SkillSystem.BuildBattleSkills(playerData, playerData.element)

    local unit = {
        id        = "player_" .. playerData.name,
        name      = playerData.name,
        level     = playerData.level,
        element   = playerData.element,
        gender    = playerData.gender or "male",
        isPlayer  = true,
        isPet     = false,

        maxHp     = playerData.maxHp,
        maxMp     = playerData.maxMp,
        hp        = playerData.hp,
        mp        = playerData.mp,
        attack    = playerData.attack,
        defense   = playerData.defense,
        magicAtk  = playerData.magicAtk,
        magicDef  = playerData.magicDef,
        speed     = playerData.speed,
        critRate  = playerData.critRate or 0.05,
        critDmg   = playerData.critDmg or 1.5,

        -- 问道完整属性体系
        allPhase      = playerData.allPhase or 0,
        phase_gold    = playerData.phase_gold or 0,
        phase_wood    = playerData.phase_wood or 0,
        phase_water   = playerData.phase_water or 0,
        phase_fire    = playerData.phase_fire or 0,
        phase_earth   = playerData.phase_earth or 0,
        allResist     = playerData.allResist or 0,
        allResistAbnormal = playerData.allResistAbnormal or 0,
        dodgeRate     = playerData.dodgeRate or 0,
        comboRate     = playerData.comboRate or 0,
        ignoreResistAll   = playerData.ignoreResistAll or 0,
        ignoreResist_gold    = playerData.ignoreResist_gold or 0,
        ignoreResist_wood    = playerData.ignoreResist_wood or 0,
        ignoreResist_water   = playerData.ignoreResist_water or 0,
        ignoreResist_fire    = playerData.ignoreResist_fire or 0,
        ignoreResist_earth   = playerData.ignoreResist_earth or 0,

        strength     = playerData.strength or 10,
        intelligence = playerData.intelligence or 10,
        vitality     = playerData.vitality or 10,
        endurance    = playerData.endurance or 10,
        agility      = playerData.agility or 10,

        skills    = skills,
        buffs     = {},
        alive     = playerData.hp > 0,
        defending = false,
    }

    ApplyGuildSkillBonusToUnit(unit, playerData.guildSkills)
    return unit
end

function M.Cleanup()
    if battle_ then
        battle_.onUpdate = nil
        battle_.onFinish = nil
    end
    battle_ = nil
    waitingForContinue_ = false
    pendingCommands_ = {}
    commandQueue_ = {}
    commandIdx_ = 0
    execOrder_ = {}
    execIdx_ = 0
end

return M

-- ============================================================================
-- BattleAI.lua - 敌方AI决策
-- 根据怪物类型、血量、技能选择最优行动
-- ============================================================================

local BuffSystem = require "Battle.BuffSystem"
local SkillData = require "Battle.SkillData"

local M = {}

local function IsAlive(u)
    return u and u.alive and (u.hp or 0) > 0
end

local function NormalizeTarget(target)
    if target == "single" then return "single_enemy" end
    if target == "all" then return "all_enemy" end
    return target or "single_enemy"
end

local function GetEpiphanySlots(unit)
    if not unit then return {} end
    if unit.epiphanySlots then return unit.epiphanySlots end
    if unit.epiphanySkill then return { unit.epiphanySkill } end
    return {}
end

local function HasEpiphanyTrigger(unit, trigger)
    for _, slot in ipairs(GetEpiphanySlots(unit)) do
        local id = type(slot) == "table" and slot.id or slot
        local data = id and SkillData.GetPetEpiphanySkillData(id, type(slot) == "table" and slot.level or 1)
        if data and data.trigger == trigger then return true, data end
        if type(slot) == "table" and slot.trigger == trigger then return true, slot end
    end
    return false, nil
end

local function HasTomePreference(unit, skillType)
    if not unit or not unit.tomes then return false end
    local trigger = skillType == "magic" and "onMagicAtk" or (skillType == "physical" and "onPhysAtk" or nil)
    if not trigger then return false end
    for _, tome in ipairs(unit.tomes) do
        if (tome.lingqi or 1) > 0 then
            local tomeId = tome.id or tome.tomeId
            local data = tomeId and SkillData.GetPetTomeTriggerData(tomeId)
            if (data and data.trigger == trigger) or tome.trigger == trigger then
                return true
            end
        end
    end
    return false
end

local function SkillScore(unit, skill, hpRatio)
    local score = (skill.aiWeight or 1) * 10
    if skill.type == "physical" or skill.type == "magic" then
        score = score + (skill.power or 1) * 20
        if HasTomePreference(unit, skill.type) then score = score + 35 end
        if HasEpiphanyTrigger(unit, "onAtk") then score = score + 8 end
        if skill.type == "physical" and HasEpiphanyTrigger(unit, "onPhysAtk") then score = score + 20 end
        if hpRatio < 0.35 and skill.type == "physical" and HasEpiphanyTrigger(unit, "onHpLow") then score = score + 25 end
    elseif skill.type == "seal" or skill.type == "debuff" then
        score = score + 28 + (skill.power or 0.5) * 20
    elseif skill.type == "heal" then
        score = score + (1 - hpRatio) * 60
    elseif skill.type == "buff" then
        score = score + 12
    end
    if (skill.currentCooldown or 0) > 0 then score = score - 1000 end
    if (unit.mp or 0) < (skill.mpCost or 0) then score = score - 1000 end
    return score
end

local function AddUsableSkill(list, unit, skill)
    if not skill or skill.type == "passive" then return end
    if (unit.mp or 0) < (skill.mpCost or 0) then return end
    if (skill.currentCooldown or 0) > 0 then return end
    skill.target = NormalizeTarget(skill.target)
    table.insert(list, skill)
end

-- ============================================================================
-- AI决策: 为一个怪物/托管宠物选择行动
-- ============================================================================

--- 选择AI行动
---@param unit table 怪物单位或托管宠物
---@param allies table[] 同方所有单位
---@param enemies table[] 敌方所有单位
---@return table {action, skill, target}
function M.DecideAction(unit, allies, enemies)
    if not unit or not unit.alive then
        return { action = "skip" }
    end

    -- 眩晕检查
    if BuffSystem.IsStunned(unit) then
        return { action = "stunned" }
    end

    allies = allies or {}
    enemies = enemies or {}

    -- 收集存活单位
    local aliveEnemies = {}
    for _, e in ipairs(enemies) do
        if IsAlive(e) then
            table.insert(aliveEnemies, e)
        end
    end

    local aliveAllies = {}
    local woundedAllies = {}
    local deadAllies = {}
    for _, a in ipairs(allies) do
        if IsAlive(a) then
            table.insert(aliveAllies, a)
            if (a.hp or 0) < (a.maxHp or 1) then table.insert(woundedAllies, a) end
        elseif a and not a.captured then
            table.insert(deadAllies, a)
        end
    end

    if #aliveEnemies == 0 then
        return { action = "skip" }
    end

    local hpRatio = (unit.maxHp or 0) > 0 and ((unit.hp or 0) / unit.maxHp) or 1

    -- 获取可用技能 (有蓝且冷却完毕)，跳过天书/顿悟等被动触发数据
    local usableSkills = {}
    for _, skill in ipairs(unit.skills or {}) do
        AddUsableSkill(usableSkills, unit, skill)
    end

    -- 如果没有可用技能，使用普攻
    if #usableSkills == 0 then
        return {
            action = "attack",
            skill  = nil,
            target = M.SelectTarget(aliveEnemies, "lowest_hp"),
        }
    end

    local healSkills, reviveSkills, attackSkills, sealSkills, buffSkills = {}, {}, {}, {}, {}
    for _, skill in ipairs(usableSkills) do
        if skill.type == "heal" then
            if skill.effect and skill.effect.type == "revive" then table.insert(reviveSkills, skill)
            else table.insert(healSkills, skill) end
        elseif skill.type == "physical" or skill.type == "magic" then
            table.insert(attackSkills, skill)
        elseif skill.type == "seal" or skill.type == "debuff" then
            table.insert(sealSkills, skill)
        elseif skill.type == "buff" then
            table.insert(buffSkills, skill)
        end
    end

    -- 队友阵亡且有复活技能时优先复活；敌方执行器只支持存活目标索引，玩家方复活交给UI选择
    if not unit.isPlayer and #deadAllies > 0 and #reviveSkills > 0 then
        return { action = "skill", skill = reviveSkills[1], target = deadAllies[1] }
    end

    -- 低血量优先治疗/自保；顿悟狂暴(onHpLow)会让物攻宠更倾向反打
    if hpRatio < 0.3 then
        if #healSkills > 0 then
            table.sort(healSkills, function(a, b) return SkillScore(unit, a, hpRatio) > SkillScore(unit, b, hpRatio) end)
            return { action = "skill", skill = healSkills[1], target = unit }
        end
        local hasFrenzy = HasEpiphanyTrigger(unit, "onHpLow")
        if not hasFrenzy then
            for _, skill in ipairs(buffSkills) do
                if skill.target == "self" and skill.effect and (skill.effect.type == "def_up" or skill.effect.type == "shield") then
                    return { action = "skill", skill = skill, target = unit }
                end
            end
        end
    end

    -- 友方受伤时治疗最低血量比例目标
    if #woundedAllies > 0 and #healSkills > 0 then
        local worst = woundedAllies[1]
        for i = 2, #woundedAllies do
            if (woundedAllies[i].hp / math.max(1, woundedAllies[i].maxHp or 1)) < (worst.hp / math.max(1, worst.maxHp or 1)) then
                worst = woundedAllies[i]
            end
        end
        if (worst.hp / math.max(1, worst.maxHp or 1)) < 0.55 then
            table.sort(healSkills, function(a, b) return SkillScore(unit, a, hpRatio) > SkillScore(unit, b, hpRatio) end)
            return { action = "skill", skill = healSkills[1], target = worst }
        end
    end

    -- 正常战斗：封控/输出/Buff 加权选择；天书和顿悟会提高相应攻击类型权重
    local candidates = {}
    for _, skill in ipairs(attackSkills) do table.insert(candidates, skill) end
    for _, skill in ipairs(sealSkills) do table.insert(candidates, skill) end
    for _, skill in ipairs(buffSkills) do table.insert(candidates, skill) end

    if #candidates > 0 and math.random() < 0.68 then
        table.sort(candidates, function(a, b) return SkillScore(unit, a, hpRatio) > SkillScore(unit, b, hpRatio) end)
        local chosenSkill = candidates[1]
        local target = unit
        if chosenSkill.target == "single_enemy" then
            local strategy = (chosenSkill.type == "seal" or chosenSkill.type == "debuff") and "highest_hp" or "lowest_hp"
            target = M.SelectTarget(aliveEnemies, strategy)
        elseif chosenSkill.target == "all_enemy" then
            target = M.SelectTarget(aliveEnemies, "lowest_hp")
        elseif chosenSkill.target == "single_ally" then
            target = M.SelectTarget(aliveAllies, hpRatio < 0.5 and "lowest_hp" or "random")
        elseif chosenSkill.target == "all_ally" then
            target = M.SelectTarget(aliveAllies, "lowest_hp")
        end

        return { action = "skill", skill = chosenSkill, target = target }
    end

    -- 普攻：带物理天书/吸血/狂暴顿悟时优先压低血目标，否则随机
    local preferPhysical = HasTomePreference(unit, "physical") or HasEpiphanyTrigger(unit, "onPhysAtk") or HasEpiphanyTrigger(unit, "onHpLow")
    return {
        action = "attack",
        skill  = usableSkills[1],
        target = M.SelectTarget(aliveEnemies, preferPhysical and "lowest_hp" or "random"),
    }
end

-- ============================================================================
-- 目标选择策略
-- ============================================================================

--- 选择攻击目标
---@param targets table[] 可选目标列表
---@param strategy string "lowest_hp"|"highest_hp"|"random"
---@return table 选中的目标
function M.SelectTarget(targets, strategy)
    if not targets or #targets == 0 then return nil end

    if strategy == "lowest_hp" then
        local best = targets[1]
        for i = 2, #targets do
            if targets[i].hp < best.hp then
                best = targets[i]
            end
        end
        return best

    elseif strategy == "highest_hp" then
        local best = targets[1]
        for i = 2, #targets do
            if targets[i].hp > best.hp then
                best = targets[i]
            end
        end
        return best

    else -- random
        return targets[math.random(1, #targets)]
    end
end

return M

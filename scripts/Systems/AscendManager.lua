-- ============================================================================
-- AscendManager.lua - 渡劫飞升系统（问道一比一）
-- 130级开启渡劫任务 → 收集渡劫材料 → 天劫试炼(真实战斗)
-- → 渡劫成功→飞升仙界 失败→修为受损可重试
-- 飞升后解锁：仙界地图、仙器、仙务、仙界技能
-- ============================================================================

local PlayerData = require "Core.PlayerData"
local BattleManager = require "Battle.BattleManager"
local MonsterData = require "Battle.MonsterData"
local PetManager = require "Systems.PetManager"

local M = {}

M.ASCEND_LEVEL = 130  -- 渡劫等级

-- 渡劫阶段
M.TRIALS = {
    { name = "天劫·一重", desc = "天雷降临，以肉身硬抗天雷洗礼",
      mobId = "mob_wolf", mobLevelAdd = 3, hpMult = 10, atkMult = 2.5, daoReq = 500 },
    { name = "天劫·二重", desc = "心魔丛生，击败内心心魔",
      mobId = "mob_wolf", mobLevelAdd = 5, hpMult = 12, atkMult = 3.0, daoReq = 800 },
    { name = "天劫·三重", desc = "天地色变，对抗最终天劫守卫",
      mobId = "mob_wolf", mobLevelAdd = 7, hpMult = 15, atkMult = 3.5, daoReq = 1200 },
}

-- 渡劫材料
M.MATERIALS = {
    { id = "mat_tianjie_stone", name = "渡劫石", desc = "天劫仪式所需灵石" },
    { id = "mat_tianjie_pill",  name = "渡劫丹", desc = "渡劫时服用可增加成功率" },
    { id = "mat_tianjie_talisman", name = "渡劫符", desc = "铭刻天劫咒文的符箓" },
}

function M.InitNewCharacter(p)
    if not p then return end
    p.ascendData = p.ascendData or {
        ascended = false,            -- 是否已飞升
        trialProgress = 0,           -- 已通过几重天劫(0-3)
        trialFailed = false,         -- 是否有天劫未通过
        attemptCount = 0,            -- 尝试次数
        ascendedAt = nil,            -- 飞升时间
    }
end

function M.EnsureData(p)
    if not p then return end
    if not p.ascendData then M.InitNewCharacter(p) end
end

--- 检查是否可以开始渡劫
function M.CanAscend(p)
    if not p then return false, "无角色数据" end
    M.EnsureData(p)
    if p.ascendData.ascended then return false, "已飞升仙界" end
    if p.level < M.ASCEND_LEVEL then return false, "需要" .. M.ASCEND_LEVEL .. "级" end
    if (p.daoXing or 0) < M.TRIALS[1].daoReq then
        return false, "道行不足" .. M.TRIALS[1].daoReq
    end
    return true
end

--- 检查渡劫材料是否齐全
function M.HasMaterials(p)
    if not p then return false end
    local InventoryManager = require "Systems.InventoryManager"
    for _, mat in ipairs(M.MATERIALS) do
        if InventoryManager.CountItem(mat.id) < 3 then
            return false, "缺少" .. mat.name .. "（需要3个）"
        end
    end
    return true
end

--- 进入天劫试炼战斗
function M.StartTrial(p, onFinish)
    if not p then return false, "无角色数据" end
    M.EnsureData(p)

    local trialIdx = p.ascendData.trialProgress or 0
    if trialIdx >= #M.TRIALS then
        return false, "已通过所有天劫"
    end

    local trial = M.TRIALS[trialIdx + 1]
    if (p.daoXing or 0) < trial.daoReq then
        return false, "道行需要达到" .. trial.daoReq
    end

    -- 检查并消耗渡劫材料
    local hasMat, matMsg = M.HasMaterials(p)
    if not hasMat then return false, matMsg or "渡劫材料不足" end
    M.ConsumeMaterials(p)

    -- 生成天劫守卫
    local monsters = {}
    local mobLevel = math.max(1, p.level + trial.mobLevelAdd)
    for i = 1, 3 do
        local mob = MonsterData.CreateMonster(trial.mobId, mobLevel)
        if mob then
            mob.name = "天劫守卫·" .. trial.name
            mob.maxHp = math.floor(mob.maxHp * trial.hpMult)
            mob.hp = mob.maxHp
            mob.attack = math.floor(mob.attack * trial.atkMult)
            mob.defense = math.floor(mob.defense * trial.atkMult * 0.8)
            table.insert(monsters, mob)
        end
    end

    if #monsters == 0 then return false, "无法生成天劫守卫" end

    -- 构建玩家战斗单位
    local SkillSystem = require "Systems.SkillSystem"
    local playerUnit = {
        id = "player_" .. p.name, name = p.name, level = p.level,
        element = p.element, isPlayer = true, isPet = false,
        maxHp = p.maxHp or 1000, maxMp = p.maxMp or 500,
        hp = p.hp or p.maxHp, mp = p.mp or p.maxMp,
        attack = p.attack or 50, defense = p.defense or 30,
        magicAtk = p.magicAtk or 50, magicDef = p.magicDef or 30,
        speed = p.speed or 30,
        critRate = p.critRate or 0.05, critDmg = p.critDmg or 1.5,
        skills = SkillSystem.BuildBattleSkills(p, p.element),
        buffs = {}, alive = true, defending = false,
    }
    local team = { playerUnit }
    local petUnit = PetManager.GetActivePetBattleUnit()
    if petUnit then table.insert(team, petUnit) end

    BattleManager.StartBattle(team, monsters, "kunlun_mountain", "ascend")
    BattleManager.AddOnFinish(function(isVictory)
        if isVictory then
            p.ascendData.trialProgress = (p.ascendData.trialProgress or 0) + 1
            p.ascendData.attemptCount = (p.ascendData.attemptCount or 0) + 1

            -- 检查所有天劫是否通过
            if p.ascendData.trialProgress >= #M.TRIALS then
                -- 飞升成功！
                p.ascendData.ascended = true
                p.ascendData.ascendedAt = os.time()
                p.title = "飞升仙人"
                -- 飞升后属性大幅度提升
                p.maxHp = math.floor((p.maxHp or 1000) * 1.5)
                p.maxMp = math.floor((p.maxMp or 500) * 1.5)
                p.attack = math.floor((p.attack or 50) * 1.3)
                p.magicAtk = math.floor((p.magicAtk or 50) * 1.3)
                p.defense = math.floor((p.defense or 30) * 1.3)
                p.speed = math.floor((p.speed or 30) * 1.2)

                -- 大量道行和奖励
                p.daoXing = (p.daoXing or 0) + 5000
                local InventoryManager = require "Systems.InventoryManager"
                InventoryManager.AddItem({ id = "hp_potion_l", name = "大还魂丹", type = "consumable", count = 10 })

                PlayerData.Save()
            end
            PlayerData.Save()
        end
    end)

    return true, "迎战" .. trial.name .. "！"
end

--- 消耗渡劫材料
function M.ConsumeMaterials(p)
    if not p then return false end
    local InventoryManager = require "Systems.InventoryManager"
    for _, mat in ipairs(M.MATERIALS) do
        if not InventoryManager.RemoveItemById(mat.id, 3) then
            return false
        end
    end
    return true
end

--- 获取飞升信息
function M.GetInfo(p)
    if not p then p = PlayerData.GetPlayer() end
    if not p then return {} end
    M.EnsureData(p)
    return {
        ascended = p.ascendData.ascended or false,
        trialProgress = p.ascendData.trialProgress or 0,
        maxTrials = #M.TRIALS,
        attemptCount = p.ascendData.attemptCount or 0,
        ascendedAt = p.ascendData.ascendedAt,
    }
end

return M

-- ============================================================================
-- PetEpiphanySystem.lua - 宠物顿悟系统（问道端游1:1还原）
-- 领悟被动技能，最多5槽，概率递减，每日3次，技能可升级
-- ============================================================================

local PlayerData = require "Core.PlayerData"
local PetData = require "Systems.PetData"

local M = {}

local EPIPHANY_PILL_ID = "epiphany_pill"
local DAILY_LIMIT = 3
local MAX_SLOTS = 5

-- 基础领悟概率（每次递减）
local BASE_RATES = { 0.8, 0.6, 0.4 }
-- 固定顿悟丹消耗
local PILL_COST = 1

-- ============================================================================
-- 顿悟技能池（问道端游经典顿悟技能）
-- ============================================================================
M.EpiphanySkills = {
    {
        id = "epiphany_poison", name = "死亡毒",
        desc = "攻击时有20%概率施毒，目标每回合受到伤害",
        type = "passive", trigger = "onAtk",
        levelDescs = { "毒伤+5%%", "毒伤+10%%", "毒伤+15%%", "毒伤+20%%", "毒伤+30%%" },
        baseEffect = { poisonPower = 0.05, duration = 3, triggerRate = 0.20 },
        levelMult = 1.0, maxLevel = 5,
    },
    {
        id = "epiphany_drain", name = "吸血",
        desc = "物理攻击时25%概率按伤害回血",
        type = "passive", trigger = "onPhysAtk",
        levelDescs = { "回复8%%", "回复10%%", "回复12%%", "回复15%%", "回复20%%" },
        baseEffect = { healPct = 0.08, triggerRate = 0.25 },
        levelMult = 1.0, maxLevel = 5,
    },
    {
        id = "epiphany_frenzy", name = "狂暴之力",
        desc = "生命低于30%时提升攻击力",
        type = "passive", trigger = "onHpLow",
        levelDescs = { "攻击+20%%", "攻击+25%%", "攻击+30%%", "攻击+35%%", "攻击+45%%" },
        baseEffect = { atkMult = 1.20, hpThreshold = 0.3 },
        levelMult = 1.0, maxLevel = 5,
    },
    {
        id = "epiphany_iron_skin", name = "铁骨",
        desc = "受到攻击时20%概率提升防御",
        type = "passive", trigger = "onHit",
        levelDescs = { "防御+10%%", "防御+12%%", "防御+15%%", "防御+18%%", "防御+25%%" },
        baseEffect = { defMult = 1.10, duration = 2, triggerRate = 0.20 },
        levelMult = 1.0, maxLevel = 5,
    },
    {
        id = "epiphany_swift", name = "疾风",
        desc = "战斗开始时提升自身速度",
        type = "passive", trigger = "onBattleStart",
        levelDescs = { "速度+8%%", "速度+10%%", "速度+12%%", "速度+15%%", "速度+20%%" },
        baseEffect = { spdMult = 1.08 },
        levelMult = 1.0, maxLevel = 5,
    },
    {
        id = "epiphany_critical", name = "致命一击",
        desc = "提升暴击率",
        type = "passive", trigger = "onPassive",
        levelDescs = { "暴击+3%%", "暴击+5%%", "暴击+7%%", "暴击+10%%", "暴击+15%%" },
        baseEffect = { critRateAdd = 0.03 },
        levelMult = 1.0, maxLevel = 5,
    },
    {
        id = "epiphany_counter", name = "反击",
        desc = "受到物理攻击时15%概率反击",
        type = "passive", trigger = "onPhysHit",
        levelDescs = { "反击15%%", "反击18%%", "反击20%%", "反击23%%", "反击28%%" },
        baseEffect = { counterRate = 0.15, counterDmg = 0.6 },
        levelMult = 1.0, maxLevel = 5,
    },
    {
        id = "epiphany_revive", name = "复活",
        desc = "死亡时有概率复活并回复部分气血",
        type = "passive", trigger = "onDeath",
        levelDescs = { "复活15%%，回复20%%", "复活18%%，回复25%%", "复活20%%，回复30%%", "复活25%%，回复35%%", "复活30%%，回复50%%" },
        baseEffect = { reviveRate = 0.15, reviveHpPct = 0.20 },
        levelMult = 1.0, maxLevel = 5,
    },
}

-- ============================================================================
-- 初始化
-- ============================================================================
function M.InitNewCharacter(p)
    if not p then return end
    p.pets = p.pets or {}
    for _, pet in ipairs(p.pets) do
        if pet.epiphanySlots == nil then pet.epiphanySlots = {} end
    end
    p.epiphanyDaily = p.epiphanyDaily or { count = 0, date = "" }
end

function M.EnsureData(p)
    if not p then return end
    if not p.epiphanyDaily then
        p.epiphanyDaily = { count = 0, date = "" }
    end
    if p.pets then
        for _, pet in ipairs(p.pets) do
            if pet.epiphanySlots == nil then pet.epiphanySlots = {} end
        end
    end
end

function M.CheckDailyReset(p)
    local today = os.date("%Y%m%d")
    if p.epiphanyDaily.date ~= today then
        p.epiphanyDaily.count = 0
        p.epiphanyDaily.date = today
        return true
    end
    return false
end

-- ============================================================================
-- 技能定义获取
-- ============================================================================
function M.GetEpiphanySkill(skillId)
    for _, s in ipairs(M.EpiphanySkills) do
        if s.id == skillId then return s end
    end
    return nil
end

-- ============================================================================
-- 道具管理
-- ============================================================================
function M.GetPillCount()
    local p = PlayerData.GetPlayer()
    if not p or not p.bag then return 0 end
    local count = 0
    for _, item in ipairs(p.bag) do
        if item and item.id == EPIPHANY_PILL_ID then count = count + (item.count or 1) end
    end
    return count
end

function M.ConsumePills(count)
    local p = PlayerData.GetPlayer()
    if not p or not p.bag then return false end
    local remain = count
    for i = #(p.bag), 1, -1 do
        local item = p.bag[i]
        if item and item.id == EPIPHANY_PILL_ID then
            local toRemove = math.min(remain, item.count or 1)
            item.count = (item.count or 1) - toRemove
            remain = remain - toRemove
            if item.count <= 0 then table.remove(p.bag, i) end
            if remain <= 0 then break end
        end
    end
    return remain <= 0
end

-- ============================================================================
-- 领悟顿悟技能
-- ============================================================================
function M.DoEpiphany(petIndex)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    M.EnsureData(p)
    M.CheckDailyReset(p)

    if (p.epiphanyDaily.count or 0) >= DAILY_LIMIT then
        return false, "今日顿悟已达上限(" .. DAILY_LIMIT .. "次)"
    end

    local pet = p.pets[petIndex]
    if not pet then return false, "宠物不存在" end

    pet.epiphanySlots = pet.epiphanySlots or {}
    if #pet.epiphanySlots >= MAX_SLOTS then
        return false, "顿悟槽位已满(" .. MAX_SLOTS .. "/" .. MAX_SLOTS .. ")"
    end

    -- 检查顿悟丹
    if M.GetPillCount() < PILL_COST then
        return false, "顿悟丹不足"
    end

    -- 获取可用技能（排除已有）
    local existing = {}
    for _, slot in ipairs(pet.epiphanySlots) do
        existing[slot.id] = true
    end

    local available = {}
    for _, sk in ipairs(M.EpiphanySkills) do
        if not existing[sk.id] then table.insert(available, sk) end
    end

    if #available == 0 then
        return false, "所有顿悟技能已学完"
    end

    -- 消耗
    M.ConsumePills(PILL_COST)
    p.epiphanyDaily.count = (p.epiphanyDaily.count or 0) + 1

    -- 概率计算（递减）
    local rateIdx = math.min(p.epiphanyDaily.count, #BASE_RATES)
    local successRate = BASE_RATES[rateIdx]

    if math.random() < successRate then
        -- 成功：随机领悟一个技能
        local chosen = available[math.random(#available)]
        table.insert(pet.epiphanySlots, {
            id = chosen.id,
            name = chosen.name,
            level = 1,
            desc = chosen.levelDescs[1] or chosen.desc,
            trigger = chosen.trigger,
            effect = chosen.baseEffect,
            maxLevel = chosen.maxLevel,
        })

        PlayerData.Save()
        return true, "顿悟成功！" .. pet.nickname .. "领悟了[" .. chosen.name .. "] 今日剩余" .. (DAILY_LIMIT - p.epiphanyDaily.count) .. "次"
    else
        PlayerData.Save()
        return true, "顿悟失败（概率" .. math.floor(successRate * 100) .. "%），今日剩余" .. (DAILY_LIMIT - p.epiphanyDaily.count) .. "次"
    end
end

-- ============================================================================
-- 提升顿悟技能等级
-- ============================================================================
function M.UpgradeEpiphanySkill(petIndex, slotIndex)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    M.EnsureData(p)

    local pet = p.pets[petIndex]
    if not pet then return false, "宠物不存在" end

    pet.epiphanySlots = pet.epiphanySlots or {}
    local skill = pet.epiphanySlots[slotIndex]
    if not skill then return false, "技能不存在" end

    local skillDef = M.GetEpiphanySkill(skill.id)
    if not skillDef then return false, "技能定义不存在" end

    if skill.level >= skill.maxLevel then return false, "技能已满级" end

    local pCost = skillDef.levelMult * 2 * skill.level * PILL_COST
    local sCost = 20000 * skill.level

    if M.GetPillCount() < pCost then return false, "需要" .. pCost .. "个顿悟丹" end
    if (p.money.silver or 0) < sCost then return false, "需要" .. sCost .. "银元宝" end

    M.ConsumePills(pCost)
    p.money.silver = p.money.silver - sCost
    skill.level = skill.level + 1
    skill.desc = (skillDef.levelDescs and skillDef.levelDescs[skill.level]) or (skillDef.desc .. " [Lv." .. skill.level .. "]")

    PlayerData.Save()
    return true, skill.name .. "已升到Lv." .. skill.level
end

-- ============================================================================
-- 重置顿悟（遗忘所有，返还部分材料）
-- ============================================================================
function M.ResetEpiphany(petIndex)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    M.EnsureData(p)

    local pet = p.pets[petIndex]
    if not pet then return false, "宠物不存在" end

    pet.epiphanySlots = pet.epiphanySlots or {}
    if #pet.epiphanySlots == 0 then return false, "没有顿悟技能可重置" end

    -- 返还部分顿悟丹（每级返还1个）
    local returnPills = 0
    for _, slot in ipairs(pet.epiphanySlots) do
        returnPills = returnPills + slot.level
    end

    local InventoryManager = require "Systems.InventoryManager"
    if returnPills > 0 then
        InventoryManager.AddItem({ id = EPIPHANY_PILL_ID, count = returnPills }, returnPills)
    end

    pet.epiphanySlots = {}
    PlayerData.Save()
    return true, "已重置顿悟，返还" .. returnPills .. "个顿悟丹"
end

-- ============================================================================
-- 信息查询
-- ============================================================================
function M.GetEpiphanyInfo(petIndex)
    local p = PlayerData.GetPlayer()
    if not p then return nil end
    M.EnsureData(p)
    M.CheckDailyReset(p)

    local pet = p.pets[petIndex]
    if not pet then return nil end

    pet.epiphanySlots = pet.epiphanySlots or {}
    return {
        slots = pet.epiphanySlots,
        usedSlots = #pet.epiphanySlots,
        maxSlots = MAX_SLOTS,
        dailyUsed = p.epiphanyDaily.count or 0,
        dailyLimit = DAILY_LIMIT,
        dailyRemaining = math.max(0, DAILY_LIMIT - (p.epiphanyDaily.count or 0)),
        pillCount = M.GetPillCount(),
        skillPool = M.EpiphanySkills,
        isFull = #pet.epiphanySlots >= MAX_SLOTS,
    }
end

-- ============================================================================
-- 宠物名称辅助
-- ============================================================================
function M.GetPetNickname(petIndex)
    local p = PlayerData.GetPlayer()
    if not p then return "宠物" end
    local pet = p.pets[petIndex]
    return (pet and (pet.nickname or pet.name)) or "宠物"
end

return M
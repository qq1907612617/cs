-- ============================================================================
-- EquipResonanceManager.lua - 装备共鸣/封印系统（问道一比一）
-- 共鸣：同品质套装凑齐3/5件激活额外属性加成
-- 封印：装备可封印宠物魂魄获得额外属性
-- ============================================================================

local PlayerData = require "Core.PlayerData"

local M = {}

-- 共鸣配置（按品质+件数）
M.RESONANCE = {
    { quality = 2, count3 = { attack = 30, defense = 20 },        count5 = { attack = 80, defense = 50, maxHp = 200 },        name = "凡品共鸣" },
    { quality = 3, count3 = { attack = 80, defense = 50, maxHp = 300 },  count5 = { attack = 200, defense = 120, maxHp = 800, criticalRate = 2 },  name = "灵品共鸣" },
    { quality = 4, count3 = { attack = 200, defense = 120, maxHp = 800 }, count5 = { attack = 500, defense = 300, maxHp = 2000, criticalRate = 5, speed = 30 }, name = "仙品共鸣" },
}

-- 可封印的宠物魂魄类型
M.SEAL_TYPES = {
    { id = "seal_wolf",  name = "狼魂", stat = "attack",  points = 50,  desc = "物攻+50" },
    { id = "seal_fox",   name = "狐魂", stat = "magicAtk", points = 50,  desc = "法攻+50" },
    { id = "seal_snake", name = "蛇魂", stat = "speed",    points = 25,  desc = "速度+25" },
    { id = "seal_turtle", name = "龟魂", stat = "defense",  points = 40,  desc = "防御+40" },
    { id = "seal_dragon", name = "龙魂", stat = "maxHp",    points = 500, desc = "气血+500" },
}

-- 封印消耗
M.SEAL_COST = {
    silver = 50000,
    mat_spirit = 5,
}

function M.InitNewCharacter(p)
    if not p then return end
    p.equipResonance = p.equipResonance or {
        seals = {},         -- { equipSlot = sealId } 每个装备位最多封印1个
        activeResonance = nil,  -- 当前激活的共鸣效果
    }
end

function M.EnsureData(p)
    if not p then return end
    if not p.equipResonance then M.InitNewCharacter(p) end
end

--- 计算共鸣加成
function M.CalcResonance(p)
    if not p then return {} end
    M.EnsureData(p)

    local bonus = { attack = 0, defense = 0, maxHp = 0, speed = 0, magicAtk = 0, criticalRate = 0 }

    -- 统计各品质装备数量
    local qualityCount = {}
    for _, slot in ipairs({ "weapon", "helmet", "armor", "waist", "shoes", "necklace", "jade_pendant", "bracelet" }) do
        local item = (p.equipment or {})[slot]
        if item and item.quality then
            qualityCount[item.quality] = (qualityCount[item.quality] or 0) + 1
        end
    end

    -- 计算共鸣
    for _, res in ipairs(M.RESONANCE) do
        local count = qualityCount[res.quality] or 0
        if count >= 5 then
            for k, v in pairs(res.count5) do
                if bonus[k] ~= nil then bonus[k] = bonus[k] + v end
            end
        elseif count >= 3 then
            for k, v in pairs(res.count3) do
                if bonus[k] ~= nil then bonus[k] = bonus[k] + v end
            end
        end
    end

    return bonus
end

--- 封印宠物魂魄到装备
function M.SealEquip(p, equipSlot, sealId)
    if not p then return false, "无角色数据" end
    M.EnsureData(p)

    local item = (p.equipment or {})[equipSlot]
    if not item then return false, "该部位没有装备" end

    local seal = nil
    for _, s in ipairs(M.SEAL_TYPES) do
        if s.id == sealId then seal = s; break end
    end
    if not seal then return false, "魂魄不存在" end

    if (p.money.silver or 0) < M.SEAL_COST.silver then
        return false, "银元宝不足" .. M.SEAL_COST.silver
    end

    local InventoryManager = require "Systems.InventoryManager"
    if InventoryManager.CountItem("mat_spirit") < M.SEAL_COST.mat_spirit then
        return false, "灵石不足" .. M.SEAL_COST.mat_spirit
    end

    p.money.silver = p.money.silver - M.SEAL_COST.silver
    InventoryManager.RemoveItemById("mat_spirit", M.SEAL_COST.mat_spirit)

    p.equipResonance.seals[equipSlot] = sealId

    PlayerData.RecalcCombat(p)
    PlayerData.Save()
    return true, "封印" .. seal.name .. "到" .. (item.name or equipSlot) .. "成功！"
end

--- 计算封印总加成
function M.CalcSealBonus(p)
    if not p then return {} end
    M.EnsureData(p)

    local bonus = { attack = 0, defense = 0, maxHp = 0, speed = 0, magicAtk = 0 }
    for equipSlot, sealId in pairs(p.equipResonance.seals or {}) do
        for _, s in ipairs(M.SEAL_TYPES) do
            if s.id == sealId and bonus[s.stat] ~= nil then
                bonus[s.stat] = bonus[s.stat] + s.points
            end
        end
    end
    return bonus
end

--- 获取共鸣信息（包含封印加成）
function M.GetInfo(p)
    if not p then p = PlayerData.GetPlayer() end
    if not p then return {} end
    M.EnsureData(p)

    local qualityCount = {}
    for _, slot in ipairs({ "weapon", "helmet", "armor", "waist", "shoes", "necklace", "jade_pendant", "bracelet" }) do
        local item = (p.equipment or {})[slot]
        if item and item.quality then
            qualityCount[item.quality] = (qualityCount[item.quality] or 0) + 1
        end
    end

    return {
        seals = p.equipResonance.seals or {},
        qualityCount = qualityCount,
        resonance = M.CalcResonance(p),
    }
end

--- 强化等级变化后重新计算共鸣（由 ForgeManager 在改造成功后调用）
--- 这个方法确保共鸣数据与装备当前改造状态一致
function M.RecomputeAfterRefine(p)
    if not p then return end
    M.EnsureData(p)
    -- 重新计算共鸣加成，结果会通过 CalcResonance 被 PlayerData.RecalcCombat 引用
    local resonance = M.CalcResonance(p)
    local sealBonus = M.CalcSealBonus(p)
    local total = {}
    for k, v in pairs(resonance) do total[k] = v end
    for k, v in pairs(sealBonus) do total[k] = (total[k] or 0) + v end
    return total
end

return M

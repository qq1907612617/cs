-- GemManager.lua - 宝石系统：攻击/防御/气血/速度，3合1，镶嵌/摘除，等级上限
local PlayerData = require "Core.PlayerData"

local M = {}

M.GEM_LEVEL_REQ = 40
M.MAX_GEM_LEVEL = 12
M.GemMergeCount = 3

M.GemTypes = {
    { id = "gem_atk",  name = "攻击宝石", stat = "attack",   baseValue = 10,  grow = 8,   maxLevel = 12, slots = { weapon = true, bracelet = true, necklace = true } },
    { id = "gem_def",  name = "防御宝石", stat = "defense",  baseValue = 8,   grow = 6,   maxLevel = 12, slots = { armor = true, helmet = true, waist = true, shoes = true } },
    { id = "gem_hp",   name = "气血宝石", stat = "maxHp",    baseValue = 100, grow = 80,  maxLevel = 12, slots = { armor = true, helmet = true, waist = true, jade_pendant = true } },
    { id = "gem_spd",  name = "速度宝石", stat = "speed",    baseValue = 5,   grow = 4,   maxLevel = 12, slots = { shoes = true, necklace = true, bracelet = true } },
    { id = "gem_matk", name = "法攻宝石", stat = "magicAtk", baseValue = 10,  grow = 8,   maxLevel = 12, slots = { weapon = true, necklace = true } },
    { id = "gem_crit", name = "暴击宝石", stat = "critRate", baseValue = 1,   grow = 0.6, maxLevel = 10, percent = true, slots = { weapon = true, bracelet = true } },
}

M.EquipSlots = { "weapon", "armor", "helmet", "waist", "shoes", "necklace", "jade_pendant", "bracelet" }
M.SlotNames = { weapon = "武器", armor = "衣服", helmet = "头盔", waist = "腰带", shoes = "鞋子", necklace = "项链", jade_pendant = "玉佩", bracelet = "手镯" }

M.GemUpgradeCost = {}
for i = 1, M.MAX_GEM_LEVEL do
    M.GemUpgradeCost[i] = { copper = 20000 + i * 12000, silver = 50 + i * 35 }
end

local function SafeSave()
    if PlayerData and PlayerData.Save then PlayerData.Save() end
end

function M.InitNewCharacter(p)
    if not p then return end
    p.gemData = p.gemData or {}
    p.gemData.bag = p.gemData.bag or {}
    p.gemData.equipped = p.gemData.equipped or {}
    p.gemData.history = p.gemData.history or {}
    p.gemData.totalLevel = p.gemData.totalLevel or 0
    for _, s in ipairs(M.EquipSlots) do
        p.gemData.equipped[s] = p.gemData.equipped[s] or {}
    end
end

function M.GetGemType(id)
    for _, g in ipairs(M.GemTypes) do
        if g.id == id then return g end
    end
    return nil
end

function M.Key(id, lv)
    return tostring(id) .. "_" .. tostring(lv or 1)
end

function M.AddGem(p, id, lv, count)
    if not p then return false, "无角色数据" end
    M.InitNewCharacter(p)
    local gt = M.GetGemType(id)
    if not gt then return false, "宝石类型不存在" end
    lv = math.max(1, math.min(tonumber(lv) or 1, gt.maxLevel or M.MAX_GEM_LEVEL))
    count = math.max(1, tonumber(count) or 1)
    local k = M.Key(id, lv)
    p.gemData.bag[k] = p.gemData.bag[k] or { id = id, level = lv, count = 0 }
    p.gemData.bag[k].count = (p.gemData.bag[k].count or 0) + count
    SafeSave()
    return true, "获得" .. gt.name .. "x" .. count
end

function M.CanEquipGem(p, id, lv, slot)
    if not p then return false, "无角色数据" end
    M.InitNewCharacter(p)
    if (p.level or 1) < M.GEM_LEVEL_REQ then return false, "需要" .. M.GEM_LEVEL_REQ .. "级开启宝石" end
    local gt = M.GetGemType(id)
    if not gt then return false, "宝石类型不存在" end
    lv = tonumber(lv) or 1
    if lv < 1 or lv > (gt.maxLevel or M.MAX_GEM_LEVEL) then return false, "宝石等级超出上限" end
    if not slot or not M.SlotNames[slot] then return false, "装备部位不存在" end
    if not gt.slots[slot] then return false, gt.name .. "不能镶嵌到" .. (M.SlotNames[slot] or slot) end
    local arr = p.gemData.equipped[slot] or {}
    if #arr >= 3 then return false, "该部位已镶嵌3颗宝石" end
    for _, g in ipairs(arr) do
        if g.id == id then return false, "同一部位不能重复镶嵌同类型宝石" end
    end
    return true, ""
end

function M.EquipGem(p, id, lv, slot)
    if not p then return false, "无角色数据" end
    M.InitNewCharacter(p)
    lv = tonumber(lv) or 1
    local k = M.Key(id, lv)
    local gem = p.gemData.bag[k]
    if not gem or (gem.count or 0) < 1 then return false, "背包中没有该宝石" end
    local ok, msg = M.CanEquipGem(p, id, lv, slot)
    if not ok then return false, msg end
    gem.count = (gem.count or 0) - 1
    if gem.count <= 0 then p.gemData.bag[k] = nil end
    table.insert(p.gemData.equipped[slot], { id = id, level = lv, bindTime = os.time() })
    table.insert(p.gemData.history, { type = "equip", id = id, level = lv, slot = slot, time = os.time() })
    M.RecalcGemBonus(p)
    SafeSave()
    return true, "镶嵌成功！"
end

function M.UnEquipGem(p, slot, idx)
    if not p then return false, "无角色数据" end
    M.InitNewCharacter(p)
    if not slot or not M.SlotNames[slot] then return false, "装备部位不存在" end
    idx = tonumber(idx)
    if not idx then return false, "缺少宝石位置" end
    local arr = p.gemData.equipped[slot] or {}
    local gem = arr[idx]
    if not gem then return false, "该位置没有宝石" end
    table.remove(arr, idx)
    local k = M.Key(gem.id, gem.level)
    p.gemData.bag[k] = p.gemData.bag[k] or { id = gem.id, level = gem.level or 1, count = 0 }
    p.gemData.bag[k].count = (p.gemData.bag[k].count or 0) + 1
    table.insert(p.gemData.history, { type = "unequip", id = gem.id, level = gem.level or 1, slot = slot, time = os.time() })
    M.RecalcGemBonus(p)
    SafeSave()
    return true, "摘除成功！"
end

function M.CanUpgradeGem(p, id, lv)
    if not p then return false, "无角色数据" end
    M.InitNewCharacter(p)
    local gt = M.GetGemType(id)
    if not gt then return false, "宝石类型不存在" end
    lv = tonumber(lv) or 1
    if lv >= (gt.maxLevel or M.MAX_GEM_LEVEL) then return false, "已达最高等级" end
    local gem = p.gemData.bag[M.Key(id, lv)]
    if not gem or (gem.count or 0) < M.GemMergeCount then return false, "需要" .. M.GemMergeCount .. "颗同等级" .. gt.name end
    local c = M.GemUpgradeCost[lv + 1] or { copper = 0, silver = 0 }
    p.money = p.money or {}
    if (p.money.copper or 0) < c.copper then return false, "铜钱不足" end
    if (p.money.silver or 0) < c.silver then return false, "银元宝不足" end
    return true, ""
end

function M.UpgradeGem(p, id, lv)
    local ok, msg = M.CanUpgradeGem(p, id, lv)
    if not ok then return false, msg end
    lv = tonumber(lv) or 1
    local c = M.GemUpgradeCost[lv + 1] or { copper = 0, silver = 0 }
    p.money.copper = (p.money.copper or 0) - c.copper
    p.money.silver = (p.money.silver or 0) - c.silver
    local old = M.Key(id, lv)
    p.gemData.bag[old].count = (p.gemData.bag[old].count or 0) - M.GemMergeCount
    if p.gemData.bag[old].count <= 0 then p.gemData.bag[old] = nil end
    local nk = M.Key(id, lv + 1)
    p.gemData.bag[nk] = p.gemData.bag[nk] or { id = id, level = lv + 1, count = 0 }
    p.gemData.bag[nk].count = (p.gemData.bag[nk].count or 0) + 1
    table.insert(p.gemData.history, { type = "merge", id = id, from = lv, to = lv + 1, time = os.time() })
    SafeSave()
    return true, "合成成功！获得" .. (lv + 1) .. "级宝石"
end

function M.RecalcGemBonus(p)
    if not p then return {} end
    M.InitNewCharacter(p)
    local b = { attack = 0, defense = 0, maxHp = 0, magicAtk = 0, speed = 0, critRate = 0 }
    local total = 0
    for _, slot in ipairs(M.EquipSlots) do
        for _, gem in ipairs(p.gemData.equipped[slot] or {}) do
            local gt = M.GetGemType(gem.id)
            local glv = tonumber(gem.level) or 1
            if gt then
                local val = gt.baseValue + (glv - 1) * gt.grow
                b[gt.stat] = (b[gt.stat] or 0) + (gt.percent and val / 100 or val)
                total = total + glv
            end
        end
    end
    p.gemData.totalLevel = total
    p.gemBonus = b
    return b
end

function M.GetGemBonus(p)
    return p and (p.gemBonus or M.RecalcGemBonus(p)) or { attack = 0, defense = 0, maxHp = 0, magicAtk = 0, speed = 0, critRate = 0 }
end

function M.GetInfo(p)
    if not p then return {} end
    M.InitNewCharacter(p)
    M.RecalcGemBonus(p)
    return p.gemData
end

return M

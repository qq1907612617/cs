-- ============================================================================
-- JewelryManager.lua - 首饰系统管理器（问道一比一）
-- 项链(法力/抗异常/技能)、玉佩(气血/抗异常/体质)、手镯(伤害/忽视/必杀)
-- 装备/卸下/属性计算、合成、强化
-- ============================================================================

local PlayerData = require "Core.PlayerData"
local ItemData = require "Systems.ItemData"
local InventoryManager = require "Systems.InventoryManager"

local M = {}

M.JEWELRY_SLOTS = { "necklace", "jade_pendant", "bracelet" }
M.JEWELRY_NAMES = { necklace = "项链", jade_pendant = "玉佩", bracelet = "手镯" }

-- ============================================================================
-- 装备首饰
-- ============================================================================
function M.EquipJewelry(bagIndex)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    p.bag = p.bag or {}

    local slot = p.bag[bagIndex]
    if not slot then return false, "无效的物品" end

    local item = InventoryManager.GetSlotItem(slot)
    if not item then return false, "无效的物品" end
    local slotKey = item.slot
    if not slotKey or not M.JEWELRY_NAMES[slotKey] then return false, "这不是首饰" end

    p.jewelry = p.jewelry or {}

    -- 从背包移除（兼容 qty/count 字段）
    local origCnt = slot.qty or slot.count or 1
    local bagRemoved = false
    if origCnt > 1 then
        if slot.qty then slot.qty = origCnt - 1 else slot.count = origCnt - 1 end
    else
        table.remove(p.bag, bagIndex)
        bagRemoved = true
    end

    -- 替换旧首饰：先移除当前物品，再把旧首饰放回背包，避免满包时误判
    local oldItem = p.jewelry[slotKey]
    p.jewelry[slotKey] = item
    if oldItem then
        local ok = InventoryManager.AddItem(oldItem, 1)
        if not ok then
            p.jewelry[slotKey] = oldItem
            -- 回滚背包：完全移除则加回；叠堆则恢复原数量
            if bagRemoved then
                InventoryManager.AddItem(item, 1)
            else
                if slot.qty then slot.qty = origCnt else slot.count = origCnt end
            end
            return false, "背包已满，无法替换首饰"
        end
    end

    -- 重算首饰加成
    M.CalcJewelryBonus(p)
    PlayerData.RecalcCombat(p)
    PlayerData.Save()

    return true, "装备" .. (M.JEWELRY_NAMES[slotKey] or "") .. ":" .. item.name
end

-- ============================================================================
-- 卸下首饰
-- ============================================================================
function M.UnequipJewelry(slotKey)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end

    p.jewelry = p.jewelry or {}
    local item = p.jewelry[slotKey]
    if not item then return false, "该部位没有装备首饰" end

    -- 放回背包
    if not InventoryManager.AddItem(item) then
        return false, "背包已满"
    end

    p.jewelry[slotKey] = nil
    M.CalcJewelryBonus(p)
    PlayerData.RecalcCombat(p)
    PlayerData.Save()

    return true, "已卸下" .. (M.JEWELRY_NAMES[slotKey] or "") .. ":" .. item.name
end

-- ============================================================================
-- 计算首饰属性加成->写入p.jewelryBonus
-- ============================================================================
function M.CalcJewelryBonus(p)
    p.jewelryBonus = { attack = 0, defense = 0, maxHp = 0, maxMp = 0, speed = 0, magicAtk = 0, magicDef = 0, allResistAbnormal = 0, critRate = 0, ignoreResistAll = 0 }

    for _, slotKey in ipairs(M.JEWELRY_SLOTS) do
        local item = (p.jewelry or {})[slotKey]
        if item then
            -- 基础属性
            for k, v in pairs(item.baseStats or {}) do
                if p.jewelryBonus[k] ~= nil then
                    p.jewelryBonus[k] = p.jewelryBonus[k] + v
                end
            end

            -- 相性加成（转为属性）
            local pb = item.phaseBonus or {}
            if pb.allPhase then
                p.jewelryBonus.attack = p.jewelryBonus.attack + pb.allPhase * 5
                p.jewelryBonus.magicAtk = p.jewelryBonus.magicAtk + pb.allPhase * 5
            end
            if pb.vitality then
                p.jewelryBonus.maxHp = p.jewelryBonus.maxHp + pb.vitality * 8
            end
            if pb.allResistAbnormal then
                -- 抗异常存入，后面战斗中用
                p.jewelryBonus.allResistAbnormal = (p.jewelryBonus.allResistAbnormal or 0) + pb.allResistAbnormal
            end
            if pb.criticalRate then
                p.jewelryBonus.critRate = (p.jewelryBonus.critRate or 0) + pb.criticalRate / 100
            end
            if pb.ignoreResistAll then
                p.jewelryBonus.ignoreResistAll = (p.jewelryBonus.ignoreResistAll or 0) + pb.ignoreResistAll / 100
            end

            -- 额外词条
            for _, extra in ipairs(item.extraAttrs or {}) do
                local attrKey = extra.key
                if p.jewelryBonus[attrKey] ~= nil then
                    p.jewelryBonus[attrKey] = p.jewelryBonus[attrKey] + (extra.value or 0)
                end
            end

            -- 改造加成：只增强当前首饰提供的属性，避免按件数重复放大全身首饰
            if item.refine and item.refine > 0 then
                local refineBonus = 0.03 * item.refine
                for k, v in pairs(item.baseStats or {}) do
                    if p.jewelryBonus[k] ~= nil and type(v) == "number" then
                        p.jewelryBonus[k] = p.jewelryBonus[k] + math.floor(v * refineBonus)
                    end
                end
            end
        end
    end
end

-- ============================================================================
-- 首饰合成（3个同等级首饰+女娲石→随机属性）
-- ============================================================================
function M.CraftJewelry(bagIndices)
    if not bagIndices or #bagIndices ~= 3 then
        return false, "需要3个同等级首饰"
    end

    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end

    -- 校验材料
    table.sort(bagIndices, function(a, b) return a > b end)
    local seen = {}
    local items = {}
    local level = nil
    for _, idx in ipairs(bagIndices) do
        if seen[idx] then return false, "材料格子重复" end
        seen[idx] = true
        local slot = p.bag[idx]
        if not slot then return false, "无效的物品" end
        local item = InventoryManager.GetSlotItem(slot)
        if not item then return false, "无效的物品" end
        if not M.JEWELRY_NAMES[item.slot] then return false, "物品不是首饰" end
        if level == nil then level = item.levelReq or 1 end
        if (item.levelReq or 1) ~= level then return false, "首饰等级不一致" end
        table.insert(items, item)
    end

    -- 消耗妖核（先检查，避免材料不足时误扣）
    if InventoryManager.CountItem and InventoryManager.CountItem("demon_core") < 1 then return false, "需要妖核" end
    if not InventoryManager.RemoveItemById("demon_core", 1) then return false, "需要妖核" end

    -- 消耗3个首饰（按索引倒序删除，避免重复对象/索引偏移）
    for _, idx in ipairs(bagIndices) do
        table.remove(p.bag, idx)
    end

    -- 随机生成新首饰（同部位随机）
    local slotKeys = {}
    for _, item in ipairs(items) do
        if not slotKeys[item.slot] then slotKeys[item.slot] = true end
    end
    -- 选出现最多的部位
    local slotCount = {}
    for _, item in ipairs(items) do
        slotCount[item.slot] = (slotCount[item.slot] or 0) + 1
    end
    local maxSlot, maxCount = "necklace", 0
    for k, v in pairs(slotCount) do
        if v > maxCount then maxSlot = k; maxCount = v end
    end

    -- 创建新首饰
    local newItem = {
        id = "jewelry_crafted_" .. maxSlot,
        name = "精炼" .. (M.JEWELRY_NAMES[maxSlot] or "首饰"),
        type = ItemData.Type.EQUIP,
        slot = maxSlot,
        levelReq = level,
        baseStats = { maxHp = level * 3, maxMp = level * 2 },
        extraAttrs = {},
        phaseBonus = {},
        refine = 0,
        quality = math.random(2, 4),
    }
    -- 随机属性
    if maxSlot == "necklace" then
        newItem.baseStats.maxMp = level * 8
        newItem.baseStats.magicDef = level
    elseif maxSlot == "jade_pendant" then
        newItem.baseStats.maxHp = level * 15
        newItem.baseStats.defense = level
    else
        newItem.baseStats.attack = level * 2
        newItem.baseStats.magicAtk = level * 2
    end

    local ok, msg = InventoryManager.AddItem(newItem, 1)
    if not ok then return false, msg or "背包已满" end
    PlayerData.Save()
    return true, "合成成功！获得" .. newItem.name .. " Lv." .. level
end

-- ============================================================================
-- 首饰强化（消耗灵石提升改造等级）
-- ============================================================================
function M.StrengthenJewelry(slotKey)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    p.jewelry = p.jewelry or {}
    local item = p.jewelry[slotKey]
    if not item then return false, "该部位没有装备首饰" end
    item.refine = item.refine or 0
    if item.refine >= 10 then return false, "首饰已强化到最高等级" end
    local cost = 5 + item.refine * 2
    if InventoryManager.CountItem("spirit_stone") < cost then return false, "灵石不足，需要" .. cost end
    if not InventoryManager.RemoveItemById("spirit_stone", cost) then return false, "灵石不足，需要" .. cost end
    item.refine = item.refine + 1
    M.CalcJewelryBonus(p)
    PlayerData.RecalcCombat(p)
    PlayerData.Save()
    return true, item.name .. "强化到+" .. item.refine
end

-- ============================================================================
-- 获取当前首饰信息
-- ============================================================================
function M.GetJewelryInfo(p)
    if not p then p = PlayerData.GetPlayer() end
    if not p then return {} end
    return p.jewelry or {}
end

return M

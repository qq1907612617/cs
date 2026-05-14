-- ============================================================================
-- StorageManager.lua - 钱大富仓库系统（问道一比一）
-- 天墉城钱大富NPC，额外存储空间，可存装备/道具/宠物/首饰
-- 取回/存入/整理，仓库和背包之间自由转移
-- ============================================================================

local PlayerData = require "Core.PlayerData"
local AudioManager = require "Systems.AudioManager"

local M = {}

-- 仓库初始格子数
M.DEFAULT_STORAGE_SLOTS = 32
-- 每次扩容增加的格子
M.UPGRADE_SLOTS = 10
-- 扩容消耗(银元宝)
M.UPGRADE_COST_SILVER = 50000
-- 扩容消耗(金元券)
M.UPGRADE_COST_GOLD = 100
-- 最大格子
M.MAX_STORAGE_SLOTS = 200

function M.InitNewCharacter(p)
    if not p then return end
    p.storage = p.storage or {
        slots = {},               -- 仓库格子 { item, count }
        maxSlots = M.DEFAULT_STORAGE_SLOTS,
        upgraded = 0,
    }
end

function M.EnsureData(p)
    if not p then return end
    if not p.storage then M.InitNewCharacter(p) end
end

--- 存入物品（从背包第bagIndex格存入仓库）
function M.StoreItem(bagIndex, qty)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    M.EnsureData(p)

    local bag = p.bag or {}
    local slot = bag[bagIndex]
    if not slot then return false, "背包没有这个物品" end

    local IM = require "Systems.InventoryManager"
    local item = IM.GetSlotItem(slot)
    if not item then return false, "背包没有这个物品" end

    qty = qty or slot.qty or slot.count or 1
    if qty <= 0 then return false, "数量错误" end
    if (slot.qty or slot.count or 1) < qty then return false, "数量不足" end

    local storage = p.storage

    -- 同类型可叠加物品自动找到已有格子
    local ItemData = require "Systems.ItemData"
    local stackable = item.stackable ~= false and item.type ~= ItemData.Type.EQUIP
    if stackable then
        for i, stSlot in ipairs(storage.slots) do
            if stSlot and stSlot.item and stSlot.item.id == item.id then
                stSlot.count = (stSlot.count or 1) + qty
                -- 扣除背包物品
                local cnt = (slot.qty or slot.count or 1) - qty
                if slot.qty then slot.qty = cnt else slot.count = cnt end
                if cnt <= 0 then table.remove(bag, bagIndex) end
                AudioManager.PlaySFX(AudioManager.SFX.ITEM_GET)
                PlayerData.Save()
                return true, "存入仓库 x" .. qty
            end
        end
    end

    -- 找空位
    local emptyIdx = nil
    for i = 1, storage.maxSlots do
        if not storage.slots[i] then emptyIdx = i; break end
    end
    if not emptyIdx then return false, "仓库已满，请先扩容" end

    -- 存入
    local storedItem = {}
    for k, v in pairs(item) do storedItem[k] = v end
    storage.slots[emptyIdx] = { item = storedItem, count = qty }

    -- 扣除背包
    local cnt = (slot.qty or slot.count or 1) - qty
    if slot.qty then slot.qty = cnt else slot.count = cnt end
    if cnt <= 0 then table.remove(bag, bagIndex) end

    AudioManager.PlaySFX(AudioManager.SFX.ITEM_GET)
    PlayerData.Save()
    return true, "存入仓库成功"
end

--- 取出物品（从仓库第index格取出到背包）
function M.TakeOutItem(storageIdx, qty)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    M.EnsureData(p)

    local storage = p.storage
    local stSlot = storage.slots[storageIdx]
    if not stSlot or not stSlot.item then return false, "仓库没有这个物品" end

    qty = qty or stSlot.count or 1
    if qty <= 0 then return false, "数量错误" end
    if (stSlot.count or 1) < qty then return false, "数量不足" end

    local item = stSlot.item
    local InventoryManager = require "Systems.InventoryManager"

    -- 尝试添加到背包
    if not InventoryManager.AddItem(item, qty) then
        return false, "背包已满"
    end

    -- 扣除仓库物品
    stSlot.count = (stSlot.count or 1) - qty
    if stSlot.count <= 0 then storage.slots[storageIdx] = nil end

    AudioManager.PlaySFX(AudioManager.SFX.ITEM_GET)
    PlayerData.Save()
    return true, "取出成功"
end

--- 仓库扩容
function M.UpgradeStorage()
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    M.EnsureData(p)

    local storage = p.storage
    if storage.maxSlots >= M.MAX_STORAGE_SLOTS then
        return false, "仓库已达最大容量" .. M.MAX_STORAGE_SLOTS
    end

    if not p.money then p.money = { gold = 0, silver = 0, copper = 0 } end
    if (p.money.silver or 0) < M.UPGRADE_COST_SILVER then
        return false, "银元宝不足，需要" .. M.UPGRADE_COST_SILVER
    end

    p.money.silver = p.money.silver - M.UPGRADE_COST_SILVER
    AudioManager.PlaySFX(AudioManager.SFX.UI_CLICK or AudioManager.SFX.ITEM_GET)
    storage.maxSlots = math.min(M.MAX_STORAGE_SLOTS, storage.maxSlots + M.UPGRADE_SLOTS)
    storage.upgraded = (storage.upgraded or 0) + 1

    PlayerData.Save()
    return true, string.format("仓库扩容成功！当前%d格（最大%d格）", storage.maxSlots, M.MAX_STORAGE_SLOTS)
end

--- 获取仓库信息
function M.GetStorageInfo()
    local p = PlayerData.GetPlayer()
    if not p then return {} end
    M.EnsureData(p)

    local storage = p.storage
    local used = 0
    for i = 1, storage.maxSlots do
        if storage.slots[i] and storage.slots[i].item then used = used + 1 end
    end
    return {
        slots = storage.slots,
        maxSlots = storage.maxSlots,
        used = used,
        upgraded = storage.upgraded or 0,
    }
end

return M

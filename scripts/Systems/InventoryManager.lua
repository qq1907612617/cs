-- ============================================================================
-- InventoryManager.lua - 背包与装备管理器
-- 增删改查物品、穿戴/卸下装备、使用消耗品、属性计算
-- ============================================================================

local GameConfig = require "Config.GameConfig"
local ItemData = require "Systems.ItemData"
local PlayerData = require "Core.PlayerData"
local QuestManager = require "Systems.QuestManager"
local ForgeData = require "Config.ForgeData"
local SuitSystem = require "Systems.SuitSystem"
local AudioManager = require "Systems.AudioManager"

---@class InventoryManager
local M = {}

local G = GameConfig.Game

--- 兼容服务端(扁平)和客户端(嵌套)两种 bag slot 格式
--- 服务端格式: { id, name, effect, qty, ... }  (字段直接在 slot 上)
--- 客户端格式: { item = { id, name, effect, ... }, qty }
---@param slot table bag 格子
---@return table item 物品对象
function M.GetSlotItem(slot)
    local item = slot.item or slot
    -- 统一标准化 effect 格式（ShopData → ItemData）
    -- ShopData 用 {type="heal_hp",value=N}，ItemData 用 {hp=N}
    local eff = item and item.effect
    if eff then
        if not eff.hp and eff.type == "heal_hp" and eff.value then
            eff.hp = eff.value
        end
        if not eff.mp and eff.type == "heal_mp" and eff.value then
            eff.mp = eff.value
        end
    end
    -- 自动推断缺失的 type 字段（兼容旧存档中缺少 type 的商店物品）
    if not item.type and eff then
        local et = eff.type
        if et == "heal_hp" or et == "heal_mp" or et == "revive"
            or et == "encounter_rate" or et == "escape" or et == "seed"
            or et == "pet_exp" or et == "pet_tome_exp" or et == "tianxing_exp"
            or et == "stat_permanent" or et == "exp_boost"
            or eff.hp or eff.mp or eff.exp or eff.petExp
            or eff.petLifespan or eff.petWash or eff.petWashSuper
            or eff.capture then
            item.type = "consumable"
        end
    end
    return item
end

-- ============================================================================
-- 背包操作
-- ============================================================================

--- 添加物品到背包
---@param itemObj table 物品对象
---@param qty? number 数量（可选，默认取 itemObj.count 或 1）
---@return boolean success
---@return string message
function M.AddItem(itemObj, qty)
    local p = PlayerData.GetPlayer()
    if not p then return false, "\u{65e0}\u{89d2}\u{8272}\u{6570}\u{636e}" end

    qty = qty or itemObj.count or 1
    local originalQty = qty

    -- 装备不可叠加,每件单独占一格
    if itemObj.type == ItemData.Type.EQUIP then
        local maxSlots = G.BAG_SLOTS + (p.extraBagSlots or 0)
        if #p.bag + qty > maxSlots then
            return false, "\u{80cc}\u{5305}\u{5df2}\u{6ee1}"
        end
        for _ = 1, qty do
            table.insert(p.bag, { item = itemObj, qty = 1 })
        end
        QuestManager.UpdateProgress("collect_item", itemObj.id or "any", originalQty)
        AudioManager.PlaySFX(AudioManager.SFX.ITEM_GET)
        return true, "\u{83b7}\u{5f97}" .. itemObj.name
    end

    -- 可叠加物品: 先查找已有堆叠
    for _, slot in ipairs(p.bag) do
        local sItem = M.GetSlotItem(slot)
        if sItem.id == itemObj.id then
            local canAdd = (itemObj.stackMax or 99) - slot.qty
            if canAdd > 0 then
                local adding = math.min(qty, canAdd)
                slot.qty = slot.qty + adding
                qty = qty - adding
                if qty <= 0 then
                    QuestManager.UpdateProgress("collect_item", itemObj.id or "any", originalQty)
                    AudioManager.PlaySFX(AudioManager.SFX.ITEM_GET)
                    return true, "\u{83b7}\u{5f97}" .. itemObj.name .. " x" .. originalQty
                end
            end
        end
    end

    local maxSlots = G.BAG_SLOTS + (p.extraBagSlots or 0)
    -- 预先检查背包容量（避免部分堆叠后失败导致道具蒸发）
    local totalExistingCapacity = 0
    for _, slot in ipairs(p.bag) do
        local sItem = M.GetSlotItem(slot)
        if sItem.id == itemObj.id then
            totalExistingCapacity = totalExistingCapacity + ((itemObj.stackMax or 99) - slot.qty)
        end
    end
    if qty > totalExistingCapacity then
        local remaining = qty - totalExistingCapacity
        local newSlotsNeeded = math.ceil(remaining / (itemObj.stackMax or 99))
        if #p.bag + newSlotsNeeded > maxSlots then
            return false, "\u{80cc}\u{5305}\u{5df2}\u{6ee1}\u{ff0c}\u{90e8}\u{5206}\u{7269}\u{54c1}\u{4e22}\u{5931}"
        end
    end
    -- 剩余数量新开格子
    while qty > 0 do
        local adding = math.min(qty, itemObj.stackMax or 99)
        table.insert(p.bag, { item = itemObj, qty = adding })
        qty = qty - adding
    end

    QuestManager.UpdateProgress("collect_item", itemObj.id or "any", originalQty)
    AudioManager.PlaySFX(AudioManager.SFX.ITEM_GET)
    return true, "\u{83b7}\u{5f97}" .. itemObj.name
end

--- 添加战利品列表
function M.AddLootList(lootList)
    if not lootList then return end
    for _, loot in ipairs(lootList) do
        M.AddItem(loot.item, loot.qty or 1)
    end
end

--- 移除物品
---@param bagIndex number 背包格子索引(1-based)
---@param qty number 移除数量
---@return boolean
function M.RemoveItem(bagIndex, qty)
    local p = PlayerData.GetPlayer()
    if not p then return false end

    qty = qty or 1
    local slot = p.bag[bagIndex]
    if not slot then return false end

    slot.qty = slot.qty - qty
    if slot.qty <= 0 then
        table.remove(p.bag, bagIndex)
    end
    return true
end

--- 获取背包物品列表
function M.GetBagItems()
    local p = PlayerData.GetPlayer()
    if not p then return {} end
    return p.bag
end

--- 按物品ID统计数量（供Forge/Auction等系统使用）
function M.CountItem(itemId)
    local p = PlayerData.GetPlayer()
    if not p then return 0 end
    local total = 0
    for _, slot in ipairs(p.bag) do
        local sItem = M.GetSlotItem(slot)
        if sItem and sItem.id == itemId then
            total = total + (slot.qty or 1)
        end
    end
    return total
end

--- 按物品ID移除指定数量（供Forge/Auction等系统使用）
function M.RemoveItemById(itemId, count)
    local p = PlayerData.GetPlayer()
    if not p then return false end
    local remain = count or 1
    for i = #p.bag, 1, -1 do
        local slot = p.bag[i]
        local sItem = M.GetSlotItem(slot)
        if sItem and sItem.id == itemId then
            local toRemove = math.min(remain, slot.qty or 1)
            slot.qty = (slot.qty or 1) - toRemove
            remain = remain - toRemove
            if slot.qty <= 0 then
                table.remove(p.bag, i)
            end
            if remain <= 0 then break end
        end
    end
    return remain <= 0
end

--- 通用消耗道具：从背包中消耗指定 map { itemId -> count }
---@param p table 玩家数据
---@param items table { [itemId] = count }
function M.ConsumeBagItems(p, items)
    for itemId, needCount in pairs(items) do
        local remain = needCount
        for i = #(p.bag or {}), 1, -1 do
            local slot = p.bag[i]
            local sItem = M.GetSlotItem(slot)
            if sItem and sItem.id == itemId then
                local toRemove = math.min(remain, slot.qty or 1)
                slot.qty = (slot.qty or 1) - toRemove
                remain = remain - toRemove
                if slot.qty <= 0 then table.remove(p.bag, i) end
                if remain <= 0 then break end
            end
        end
    end
end

--- 获取背包已用/总格数
function M.GetBagUsage()
    local p = PlayerData.GetPlayer()
    if not p then return 0, G.BAG_SLOTS end
    local maxSlots = G.BAG_SLOTS + (p.extraBagSlots or 0)
    return #p.bag, maxSlots
end

--- 按类型筛选背包
function M.GetBagByType(itemType)
    local p = PlayerData.GetPlayer()
    if not p then return {} end

    local result = {}
    for i, slot in ipairs(p.bag) do
        local sItem = M.GetSlotItem(slot)
        if sItem.type == itemType then
            table.insert(result, { index = i, slot = slot })
        end
    end
    return result
end

-- ============================================================================
-- 装备操作
-- ============================================================================

--- 穿戴装备(从背包穿到装备栏)
---@param bagIndex number 背包格子索引
---@return boolean success
---@return string message
function M.EquipItem(bagIndex)
    local p = PlayerData.GetPlayer()
    if not p then return false, "\u{65e0}\u{89d2}\u{8272}\u{6570}\u{636e}" end

    local slot = p.bag[bagIndex]
    if not slot then return false, "\u{65e0}\u{6548}\u{7684}\u{80cc}\u{5305}\u{683c}\u{5b50}" end

    local item = M.GetSlotItem(slot)
    if item.type ~= ItemData.Type.EQUIP then
        return false, "\u{8be5}\u{7269}\u{54c1}\u{4e0d}\u{53ef}\u{88c5}\u{5907}"
    end

    -- 等级检查
    if item.levelReq and p.level < item.levelReq then
        return false, "\u{7b49}\u{7ea7}\u{4e0d}\u{8db3}\u{ff0c}\u{9700}\u{8981}Lv." .. item.levelReq
    end

    local equipSlot = item.slot
    if not equipSlot then return false, "\u{88c5}\u{5907}\u{90e8}\u{4f4d}\u{65e0}\u{6548}" end

    -- 如果该部位已有装备,先卸下到背包
    if p.equipment[equipSlot] then
        local oldEquip = p.equipment[equipSlot]
        -- 检查背包是否有空间(因为要先移除再添加,实际空间不变)
        -- 但安全起见还是检查
        local maxSlots = G.BAG_SLOTS + (p.extraBagSlots or 0)
        if #p.bag >= maxSlots then
            return false, "\u{80cc}\u{5305}\u{5df2}\u{6ee1}\u{ff0c}\u{65e0}\u{6cd5}\u{66f4}\u{6362}\u{88c5}\u{5907}"
        end
        table.insert(p.bag, { item = oldEquip, qty = 1 })
    end

    -- 从背包移除
    table.remove(p.bag, bagIndex)

    -- 穿上新装备
    p.equipment[equipSlot] = item

    -- 重新计算属性
    M.RecalcAllStats()

    QuestManager.UpdateProgress("equip_item", "any", 1)
    QuestManager.UpdateProgress("equip_item", equipSlot, 1)
    return true, "\u{5df2}\u{88c5}\u{5907}" .. item.name
end

--- 卸下装备(从装备栏放回背包)
---@param slotKey string 装备栏位key
---@return boolean success
---@return string message
function M.UnequipItem(slotKey)
    local p = PlayerData.GetPlayer()
    if not p then return false, "\u{65e0}\u{89d2}\u{8272}\u{6570}\u{636e}" end

    local equip = p.equipment[slotKey]
    if not equip then
        return false, "\u{8be5}\u{90e8}\u{4f4d}\u{6ca1}\u{6709}\u{88c5}\u{5907}"
    end

    -- 检查背包空间
    local maxSlots = G.BAG_SLOTS + (p.extraBagSlots or 0)
    if #p.bag >= maxSlots then
        return false, "\u{80cc}\u{5305}\u{5df2}\u{6ee1}"
    end

    -- 卸下
    p.equipment[slotKey] = nil
    table.insert(p.bag, { item = equip, qty = 1 })

    -- 重新计算属性
    M.RecalcAllStats()

    return true, "\u{5df2}\u{5378}\u{4e0b}" .. equip.name
end

--- 获取装备栏
function M.GetEquipment()
    local p = PlayerData.GetPlayer()
    if not p then return {} end
    return p.equipment
end

--- 获取指定部位装备
function M.GetEquipAt(slotKey)
    local p = PlayerData.GetPlayer()
    if not p then return nil end
    return p.equipment[slotKey]
end

-- ============================================================================
-- 使用消耗品
-- ============================================================================

--- 使用消耗品
---@param bagIndex number 背包格子索引
---@param inBattle boolean|nil 是否在战斗中
---@param targetType string|nil "player" 或 "pet"
---@param petIndex number|nil 指定宠物索引（targetType="pet"时必须）
---@return boolean success
---@return string message
function M.UseItem(bagIndex, inBattle, targetType, petIndex)
    local p = PlayerData.GetPlayer()
    if not p then return false, "\u{65e0}\u{89d2}\u{8272}\u{6570}\u{636e}" end

    local slot = p.bag[bagIndex]
    if not slot then return false, "\u{65e0}\u{6548}\u{7684}\u{80cc}\u{5305}\u{683c}\u{5b50}" end

    local item = M.GetSlotItem(slot)
    if item.type ~= ItemData.Type.CONSUMABLE then
        return false, "\u{8be5}\u{7269}\u{54c1}\u{4e0d}\u{53ef}\u{4f7f}\u{7528}"
    end

    -- 等级检查
    if item.levelReq and p.level < item.levelReq then
        return false, "\u{7b49}\u{7ea7}\u{4e0d}\u{8db3}\u{ff0c}\u{9700}\u{8981}Lv." .. item.levelReq
    end

    local effect = item.effect
    if not effect then
        return false, "\u{8be5}\u{7269}\u{54c1}\u{6ca1}\u{6709}\u{6548}\u{679c}"
    end

    -- 兼容 ShopData effect 格式（{type="heal_hp/heal_mp",value=N}）→ 标准格式（{hp/mp=N}）
    if not effect.hp and not effect.mp then
        if effect.type == "heal_hp" and effect.value then
            effect.hp = effect.value
        elseif effect.type == "heal_mp" and effect.value then
            effect.mp = effect.value
        end
    end

    local msg = "使用了" .. item.name
    local PetManager = require "Systems.PetManager"
    local PetData = require "Systems.PetData"

    -- 根据目标类型决定对谁使用
    local useToPet = (targetType == "pet")
    ---@type table|nil
    local targetPet = nil
    if useToPet then
        targetPet = PetManager.GetPetAt(petIndex)
        if not targetPet then
            return false, "指定的宠物不存在"
        end
    end

    -- 恢复HP
    if effect.hp then
        if useToPet and targetPet then
            local oldHp = targetPet.hp or 0
            local maxHp = targetPet.maxHp or targetPet.hp or 999
            targetPet.hp = math.min(maxHp, oldHp + effect.hp)
            local healed = targetPet.hp - oldHp
            msg = msg .. "，" .. (targetPet.nickname or targetPet.name) .. "恢复" .. healed .. "点生命"
        else
            local oldHp = p.hp
            p.hp = math.min(p.maxHp, p.hp + effect.hp)
            local healed = p.hp - oldHp
            msg = msg .. "，恢复" .. healed .. "点生命"
        end
    end

    -- 恢复MP
    if effect.mp then
        if useToPet and targetPet then
            local oldMp = targetPet.mp or 0
            local maxMp = targetPet.maxMp or targetPet.mp or 999
            targetPet.mp = math.min(maxMp, oldMp + effect.mp)
            local restored = targetPet.mp - oldMp
            msg = msg .. "，" .. (targetPet.nickname or targetPet.name) .. "恢复" .. restored .. "点法力"
        else
            local oldMp = p.mp
            p.mp = math.min(p.maxMp, p.mp + effect.mp)
            local restored = p.mp - oldMp
            msg = msg .. "，恢复" .. restored .. "点法力"
        end
    end

    -- 经验（角色）
    if effect.exp then
        PlayerData.AddExp(p, effect.exp)
        msg = msg .. "，获得" .. effect.exp .. "点经验"
    end

    -- 宠物经验
    if effect.petExp then
        local pet = useToPet and targetPet or PetManager.GetActivePet()
        if pet then
            local leveled = PetData.AddPetExp(pet, effect.petExp)
            msg = msg .. "，" .. (pet.nickname or pet.name) .. "获得" .. effect.petExp .. "点经验"
            if leveled then msg = msg .. "，升级了！" end
        else
            return false, "没有出战宠物"
        end
    end

    -- 宠物寿命
    if effect.petLifespan then
        local pet = useToPet and targetPet or PetManager.GetActivePet()
        if pet then
            PetData.RestoreLifespan(pet, effect.petLifespan)
            msg = msg .. "，" .. (pet.nickname or pet.name) .. "恢复" .. effect.petLifespan .. "点寿命"
        else
            return false, "没有出战宠物"
        end
    end

    -- 归元露（宠物洗练）
    if effect.petWash or effect.petWashSuper then
        local pet, idx
        if useToPet and targetPet and petIndex then
            pet = targetPet
            idx = petIndex
        else
            pet, idx = PetManager.GetSelectedPet()
        end
        if not pet then
            return false, "请先选择一只宠物"
        end
        local isSuper = effect.petWashSuper and true or false
        if isSuper then
            local maxApt = 95
            local newApt = {}
            for k, _ in pairs(pet.aptitude) do
                newApt[k] = math.random(math.floor(maxApt * 0.8), maxApt)
            end
            PetManager.ConfirmWash(idx, newApt, 0)
            msg = msg .. "\u{ff0c}\u{5ba0}\u{7269}" .. (pet.nickname or pet.name) .. "\u{8d44}\u{8d28}\u{91cd}\u{7f6e}\u{ff08}\u{9ad8}\u{7ea7}\u{ff09}"
        else
            local preview = PetManager.PreviewWash(idx, {})
            if preview then
                PetManager.ConfirmWash(idx, preview.newAptitude, 0)
                msg = msg .. "\u{ff0c}\u{5ba0}\u{7269}" .. (pet.nickname or pet.name) .. "\u{8d44}\u{8d28}\u{91cd}\u{7f6e}"
            else
                return false, "\u{6d17}\u{7ec3}\u{5931}\u{8d25}"
            end
        end
    end

    -- 捕捉效果（在战斗中使用，由BattleManager调度）
    if effect.capture then
        if not inBattle then
            return false, "\u{6355}\u{517d}\u{7f51}\u{53ea}\u{80fd}\u{5728}\u{6218}\u{6597}\u{4e2d}\u{4f7f}\u{7528}"
        end
        msg = msg .. "\u{ff0c}\u{51c6}\u{5907}\u{6355}\u{6349}\u{76ee}\u{6807}"
    end

    -- 扣除物品
    M.RemoveItem(bagIndex, 1)

    return true, msg
end

-- ============================================================================
-- 出售物品
-- ============================================================================

--- 出售物品
---@param bagIndex number 背包格子索引
---@param qty number 出售数量
---@return boolean success
---@return string message
function M.SellItem(bagIndex, qty)
    local p = PlayerData.GetPlayer()
    if not p then return false, "\u{65e0}\u{89d2}\u{8272}\u{6570}\u{636e}" end

    local slot = p.bag[bagIndex]
    if not slot then return false, "\u{65e0}\u{6548}\u{7684}\u{80cc}\u{5305}\u{683c}\u{5b50}" end

    local item = M.GetSlotItem(slot)
    if item.type == ItemData.Type.QUEST then
        return false, "\u{4efb}\u{52a1}\u{7269}\u{54c1}\u{4e0d}\u{53ef}\u{51fa}\u{552e}"
    end

    qty = qty or 1
    qty = math.min(qty, slot.qty)
    local total = (item.sellPrice or 0) * qty

    -- 加钱
    p.money.copper = (p.money.copper or 0) + total

    -- 扣物品
    M.RemoveItem(bagIndex, qty)

    return true, "\u{51fa}\u{552e}" .. item.name .. " x" .. qty .. "\u{ff0c}\u{83b7}\u{5f97}" .. total .. "\u{94dc}\u{94b1}"
end

-- ============================================================================
-- 丢弃物品
-- ============================================================================

--- 丢弃物品
---@param bagIndex number 背包格子索引
---@param qty number 丢弃数量
---@return boolean success
---@return string message
function M.DiscardItem(bagIndex, qty)
    local p = PlayerData.GetPlayer()
    if not p then return false, "\u{65e0}\u{89d2}\u{8272}\u{6570}\u{636e}" end

    local slot = p.bag[bagIndex]
    if not slot then return false, "\u{65e0}\u{6548}\u{7684}\u{80cc}\u{5305}\u{683c}\u{5b50}" end

    local item = M.GetSlotItem(slot)
    if item.type == ItemData.Type.QUEST then
        return false, "\u{4efb}\u{52a1}\u{7269}\u{54c1}\u{4e0d}\u{53ef}\u{4e22}\u{5f03}"
    end

    qty = qty or slot.qty or 1
    qty = math.min(qty, slot.qty or 1)
    local itemName = item.name or ""

    M.RemoveItem(bagIndex, qty)
    AudioManager.PlaySFX(AudioManager.SFX.ITEM_DROP or AudioManager.SFX.UI_CLICK)

    if qty == 1 then
        return true, "\u{4e22\u5f03}" .. itemName
    else
        return true, "\u{4e22\u5f03}" .. itemName .. " x" .. qty
    end
end

-- ============================================================================
-- 拆分堆叠物品
-- ============================================================================

--- 拆分堆叠物品（从bagIndex格分出qty个到新格子）
---@param bagIndex number 背包格子索引
---@param qty number 拆分数量
---@return boolean success
---@return string message
function M.SplitStack(bagIndex, qty)
    local p = PlayerData.GetPlayer()
    if not p then return false, "\u{65e0}\u{89d2}\u{8272}\u{6570}\u{636e}" end

    local slot = p.bag[bagIndex]
    if not slot then return false, "\u{65e0}\u{6548}\u{7684}\u{80cc}\u{5305}\u{683c}\u{5b50}" end

    local item = M.GetSlotItem(slot)
    local curQty = slot.qty or 1

    if curQty <= 1 then
        return false, "\u{8be5}\u{7269}\u{54c1}\u{4e0d}\u{80fd}\u{62c6}\u{5206}"
    end

    if qty <= 0 or qty >= curQty then
        return false, "\u{62c6}\u{5206}\u{6570}\u{91cf}\u{65e0}\u{6548}"
    end

    -- 检查背包空间
    local maxSlots = G.BAG_SLOTS + (p.extraBagSlots or 0)
    if #p.bag >= maxSlots then
        return false, "\u{80cc}\u{5305}\u{5df2}\u{6ee1}\u{ff0c}\u{65e0}\u{6cd5}\u{62c6}\u{5206}"
    end

    -- 扣除原格子数量
    slot.qty = curQty - qty

    -- 创建新格子
    table.insert(p.bag, { item = item, qty = qty })

    AudioManager.PlaySFX(AudioManager.SFX.UI_CLICK)
    return true, "\u{5df2}\u{62c6}\u{5206}" .. (item.name or "") .. " x" .. qty
end

-- ============================================================================
-- 背包扩容
-- ============================================================================

--- 背包扩容（消耗银元宝）
---@return boolean success
---@return string message
function M.ExpandBagSlots()
    local p = PlayerData.GetPlayer()
    if not p then return false, "\u{65e0}\u{89d2}\u{8272}\u{6570}\u{636e}" end

    local currentMax = G.BAG_SLOTS + (p.extraBagSlots or 0)
    local MAX_BAG_SLOTS = G.BAG_SLOTS + 40  -- 最多扩容40格

    if currentMax >= MAX_BAG_SLOTS then
        return false, "\u{80cc}\u{5305}\u{5df2}\u{8fbe}\u{6700}\u{5927}\u{5bb9}\u{91cf}" .. MAX_BAG_SLOTS
    end

    local costSilver = 50000 + ((p.extraBagSlots or 0) / 10) * 30000
    if (p.money.silver or 0) < costSilver then
        return false, "\u{94f6}\u{5143}\u{5b9d}\u{4e0d}\u{8db3}\u{ff0c}\u{9700}\u{8981}" .. costSilver
    end

    p.money.silver = p.money.silver - costSilver
    p.extraBagSlots = (p.extraBagSlots or 0) + 10

    AudioManager.PlaySFX(AudioManager.SFX.ITEM_GET)
    return true, "\u{80cc}\u{5305}\u{6269}\u{5bb9}\u{6210}\u{529f}\u{ff01}\u{5f53}\u{524d}" .. (G.BAG_SLOTS + p.extraBagSlots) .. "\u{683c}"
end

-- ============================================================================
-- 装备对比（查看背包装备 vs 已穿戴装备）
-- ============================================================================

--- 对比装备：返回背包装备和对应部位已穿戴装备的属性表
---@param bagIndex number 背包格子索引
---@return table|nil result { bagEquip, wornEquip, betterStats, worseStats }
---  betterStats / worseStats 包含差异的属性名列表
function M.CompareEquipment(bagIndex)
    local p = PlayerData.GetPlayer()
    if not p then return nil end

    local slot = p.bag[bagIndex]
    if not slot then return nil end

    local item = M.GetSlotItem(slot)
    if item.type ~= ItemData.Type.EQUIP then return nil end

    local equipSlot = item.slot
    if not equipSlot then return nil end

    local wornEquip = p.equipment[equipSlot]
    if not wornEquip then
        -- 该部位没有装备，直接返回背包装备
        return { bagEquip = item, wornEquip = nil, betterStats = {}, worseStats = {}, slot = equipSlot }
    end

    -- 计算双方总属性
    local bagStats = ItemData.GetEquipTotalStats(item)
    local wornStats = ItemData.GetEquipTotalStats(wornEquip)

    -- 加入改造加成
    local bagRefine = ItemData.GetEquipRefineBonus(item)
    local wornRefine = ItemData.GetEquipRefineBonus(wornEquip)
    for k, v in pairs(bagRefine) do
        bagStats[k] = (bagStats[k] or 0) + v
    end
    for k, v in pairs(wornRefine) do
        wornStats[k] = (wornStats[k] or 0) + v
    end

    local betterStats = {}
    local worseStats = {}
    local allKeys = {}
    for k in pairs(bagStats) do allKeys[k] = true end
    for k in pairs(wornStats) do allKeys[k] = true end

    for k in pairs(allKeys) do
        local bv = bagStats[k] or 0
        local wv = wornStats[k] or 0
        if bv > wv then
            table.insert(betterStats, { stat = k, bagVal = bv, wornVal = wv, diff = bv - wv })
        elseif wv > bv then
            table.insert(worseStats, { stat = k, bagVal = bv, wornVal = wv, diff = wv - bv })
        end
    end

    return {
        bagEquip = item,
        wornEquip = wornEquip,
        betterStats = betterStats,
        worseStats = worseStats,
        slot = equipSlot,
    }
end

-- ============================================================================
-- 属性重算(含装备加成)
-- ============================================================================

function M.RecalcAllStats()
    local p = PlayerData.GetPlayer()
    if not p then return end

    -- 先计算基础属性
    PlayerData.RecalcCombat(p)

    -- 叠加所有装备属性（含改造加成）
    -- 注意：装备属性中可能包含 allPhase/allAttr/allResist/allResistAbnormal 等需要展开的特殊属性名
    for _, slotKey in ipairs(ItemData.SlotOrder) do
        local equip = p.equipment[slotKey]
        if equip then
            -- 装备基础属性+词条属性，展开特殊属性名
            local totalStats = ItemData.GetEquipTotalStats(equip)
            local expanded = ItemData.ExpandAndConvertStats(totalStats)
            for stat, val in pairs(expanded) do
                if stat == "criticalRate" then
                    p.critRate = (p.critRate or 0) + val / 100
                elseif stat == "comboRate" then
                    p.comboRate = (p.comboRate or 0) + val / 100
                elseif stat == "dodgeRate" then
                    p.dodgeRate = (p.dodgeRate or 0) + val / 100
                elseif stat == "ignoreResistAll" then
                    p.ignoreResistAll = (p.ignoreResistAll or 0) + val / 100
                elseif stat:find("^ignoreResist_") then
                    p[stat] = (p[stat] or 0) + val / 100
                elseif stat == "critDmg" then
                    p.critDmg = (p.critDmg or 1.5) + val / 100
                elseif p[stat] and type(val) == "number" then
                    p[stat] = p[stat] + val
                end
            end
            -- 装备改造加成（改造额外给的 allPhase/allAttr 也需要展开）
            local refineBonus = ItemData.GetEquipRefineBonus(equip)
            local expandedRefine = ItemData.ExpandAndConvertStats(refineBonus)
            for stat, val in pairs(expandedRefine) do
                if stat == "criticalRate" then
                    p.critRate = (p.critRate or 0) + val / 100
                elseif stat == "comboRate" then
                    p.comboRate = (p.comboRate or 0) + val / 100
                elseif stat == "dodgeRate" then
                    p.dodgeRate = (p.dodgeRate or 0) + val / 100
                elseif stat == "ignoreResistAll" then
                    p.ignoreResistAll = (p.ignoreResistAll or 0) + val / 100
                elseif stat:find("^ignoreResist_") then
                    p[stat] = (p[stat] or 0) + val / 100
                elseif stat == "critDmg" then
                    p.critDmg = (p.critDmg or 1.5) + val / 100
                elseif p[stat] and type(val) == "number" then
                    p[stat] = p[stat] + val
                end
            end
        end
    end

    -- 叠加五行套装+共振属性
    local suitBonus, resonanceBonus = SuitSystem.CalcTotalBonus(p)
    for stat, val in pairs(suitBonus) do
        if stat == "criticalRate" then
            p.critRate = (p.critRate or 0) + val / 100
        elseif stat == "comboRate" then
            p.comboRate = (p.comboRate or 0) + val / 100
        elseif stat == "dodgeRate" then
            p.dodgeRate = (p.dodgeRate or 0) + val / 100
        elseif stat == "ignoreResistAll" then
            p.ignoreResistAll = (p.ignoreResistAll or 0) + val / 100
        elseif p[stat] then
            p[stat] = p[stat] + val
        end
    end
    for stat, val in pairs(resonanceBonus) do
        if stat == "criticalRate" then
            p.critRate = (p.critRate or 0) + val / 100
        elseif stat == "comboRate" then
            p.comboRate = (p.comboRate or 0) + val / 100
        elseif stat == "dodgeRate" then
            p.dodgeRate = (p.dodgeRate or 0) + val / 100
        elseif stat == "ignoreResistAll" then
            p.ignoreResistAll = (p.ignoreResistAll or 0) + val / 100
        elseif p[stat] then
            p[stat] = p[stat] + val
        end
    end

    -- 确保HP/MP不超上限
    if p.hp > p.maxHp then p.hp = p.maxHp end
    if p.mp > p.maxMp then p.mp = p.maxMp end
end

--- 获取装备提供的总属性加成
function M.GetEquipBonusStats()
    local p = PlayerData.GetPlayer()
    if not p then return {} end

    local bonus = {}
    for _, slotKey in ipairs(ItemData.SlotOrder) do
        local equip = p.equipment[slotKey]
        if equip then
            local stats = ItemData.GetEquipTotalStats(equip)
            for stat, val in pairs(stats) do
                bonus[stat] = (bonus[stat] or 0) + val
            end
        end
    end
    return bonus
end

-- ============================================================================
-- 初始化新角色的背包和装备
-- ============================================================================

function M.InitNewCharacter()
    local p = PlayerData.GetPlayer()
    if not p then return end

    -- 初始化背包
    p.bag = p.bag or {}
    p.equipment = p.equipment or {}

    -- 给新手装备
    local starterEquips = ItemData.GetStarterEquipment()
    for _, equip in ipairs(starterEquips) do
        if equip then
            p.equipment[equip.slot] = equip
        end
    end

    -- 给新手物品
    local starterItems = ItemData.GetStarterItems()
    for _, loot in ipairs(starterItems) do
        M.AddItem(loot.item, loot.qty)
    end

    -- 重算属性
    M.RecalcAllStats()

    print("[InventoryManager] New character initialized with starter gear")
end

-- ============================================================================
-- 排序背包
-- ============================================================================

function M.SortBag()
    local p = PlayerData.GetPlayer()
    if not p then return end

    table.sort(p.bag, function(a, b)
        -- 按类型排序: 装备 > 消耗品 > 材料 > 其他
        local typeOrder = {
            [ItemData.Type.EQUIP] = 1,
            [ItemData.Type.CONSUMABLE] = 2,
            [ItemData.Type.MATERIAL] = 3,
            [ItemData.Type.GEM] = 4,
            [ItemData.Type.QUEST] = 5,
        }
        local orderA = typeOrder[a.item.type] or 9
        local orderB = typeOrder[b.item.type] or 9
        if orderA ~= orderB then return orderA < orderB end

        -- 同类型按品质降序
        local qA = a.item.quality or 1
        local qB = b.item.quality or 1
        if qA ~= qB then return qA > qB end

        -- 同品质按名称
        return (a.item.name or "") < (b.item.name or "")
    end)
end

-- ============================================================================
-- 计算装备改造加成(外部调用)
-- ============================================================================
function M.CalcEquipRefineBonus(p)
    if not p then return {} end
    local bonus = { attack = 0, defense = 0, maxHp = 0 }
    local equipped = p.equipment or {}

    for _, equip in pairs(equipped) do
        if equip and equip.refine and equip.refine > 0 then
            local refineBonus = ItemData.GetEquipRefineBonus(equip)
            for k, v in pairs(refineBonus) do
                if bonus[k] then
                    bonus[k] = bonus[k] + v
                else
                    bonus[k] = v
                end
            end
        end
    end

    return bonus
end

return M

-- ============================================================================
-- ShopManager.lua - 商城管理器
-- 购买验证、货币扣除、物品发放、购买记录、特效处理
-- ============================================================================

local ShopData     = require "Config.ShopData"
local GameConfig   = require "Config.GameConfig"
local PlayerData   = require "Core.PlayerData"
local InventoryManager = require "Systems.InventoryManager"

---@class ShopManager
local M = {}

local G = GameConfig.Game

-- ============================================================================
-- 初始化（新角色创建时调用）
-- ============================================================================
function M.InitNewCharacter(p)
    if not p then return end
    p.shopData = p.shopData or {
        purchaseHistory = {},   -- { [itemId] = count }
        dailyPurchases  = {},   -- { [itemId] = count } (每日重置)
        lastDailyReset  = 0,    -- 上次每日重置时间戳
        vipCards        = {},   -- 活跃月卡 { { endDay, silver, copper } }
    }
    print("[ShopManager] InitNewCharacter done")
end

-- ============================================================================
-- 每日重置检查
-- ============================================================================
function M.CheckDailyReset(p)
    if not p or not p.shopData then return end

    local today = os.date and os.date("%Y%m%d") or "0"
    local lastReset = p.shopData.lastDailyReset or "0"

    if today ~= lastReset then
        p.shopData.dailyPurchases = {}
        p.shopData.lastDailyReset = today

        -- 处理月卡每日奖励
        M.ProcessVipCardRewards(p)

        print("[ShopManager] Daily reset done: " .. today)
    end
end

-- ============================================================================
-- 月卡每日奖励
-- ============================================================================
function M.ProcessVipCardRewards(p)
    if not p or not p.shopData then return end
    if not p.shopData.vipCards then return end

    local validCards = {}
    local totalSilver = 0
    local totalCopper = 0

    for _, card in ipairs(p.shopData.vipCards) do
        if card.remainDays > 0 then
            totalSilver = totalSilver + (card.silver or 0)
            totalCopper = totalCopper + (card.copper or 0)
            card.remainDays = card.remainDays - 1
            if card.remainDays > 0 then
                table.insert(validCards, card)
            end
        end
    end

    p.shopData.vipCards = validCards

    if totalSilver > 0 then
        p.money.silver = (p.money.silver or 0) + totalSilver
    end
    if totalCopper > 0 then
        p.money.copper = (p.money.copper or 0) + totalCopper
    end

    if totalSilver > 0 or totalCopper > 0 then
        print("[ShopManager] VIP daily reward: silver+" .. totalSilver .. " copper+" .. totalCopper)
    end
end

-- ============================================================================
-- 购买验证
-- ============================================================================

--- 检查是否可以购买
---@param itemId string
---@param qty number
---@return boolean canBuy
---@return string reason
function M.CanBuy(itemId, qty)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end

    qty = qty or 1
    local itemDef = ShopData.FindItem(itemId)
    if not itemDef then return false, "商品不存在" end

    -- 等级检查
    if itemDef.requireLevel and p.level < itemDef.requireLevel then
        return false, "需要达到" .. itemDef.requireLevel .. "级"
    end

    -- 限购检查(永久限购/每日限购分开统计)
    if itemDef.dailyLimit then
        M.EnsureShopData(p)
        M.CheckDailyReset(p)
        local boughtDaily = (p.shopData.dailyPurchases[itemId] or 0)
        if boughtDaily + qty > itemDef.dailyLimit then
            return false, "今日最多还能购买" .. math.max(0, itemDef.dailyLimit - boughtDaily) .. "个"
        end
    end

    if itemDef.buyLimit then
        M.EnsureShopData(p)
        local bought = (p.shopData.purchaseHistory[itemId] or 0)
        if bought + qty > itemDef.buyLimit then
            local remain = itemDef.buyLimit - bought
            if remain <= 0 then
                return false, "已达到购买上限"
            end
            return false, "最多还能购买" .. remain .. "个"
        end
    end

    -- 货币检查（折扣后价格）
    local currType = itemDef.currency or "copper"
    local totalCost = math.max(1, math.floor(itemDef.price * qty * M.GetDiscount(itemDef)))
    local currName = ShopData.CurrencyName[currType] or currType
    local balance = p.money[currType] or 0

    if balance < totalCost then
        return false, currName .. "不足(需要" .. totalCost .. "，拥有" .. balance .. ")"
    end

    -- 背包空间检查(装备类)
    if itemDef.slot then
        local used, total = InventoryManager.GetBagUsage()
        if used + qty > total then
            return false, "背包空间不足"
        end
    end

    return true, ""
end

-- ============================================================================
-- 购买执行
-- ============================================================================

--- 购买商品
---@param itemId string
---@param qty number
---@return boolean success
---@return string message
function M.BuyItem(itemId, qty)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end

    qty = qty or 1
    M.EnsureShopData(p)

    -- 验证
    local canBuy, reason = M.CanBuy(itemId, qty)
    if not canBuy then
        print("[ShopManager] Buy failed: " .. itemId .. " - " .. reason)
        return false, reason
    end

    local itemDef = ShopData.FindItem(itemId)
    local currType = itemDef.currency or "copper"
    local totalCost = math.max(1, math.floor(itemDef.price * qty * M.GetDiscount(itemDef)))

    -- 扣除货币
    p.money[currType] = p.money[currType] - totalCost

    -- 处理特殊效果类商品
    local handled = M.HandleSpecialItem(p, itemDef, qty)

    -- 非特殊商品: 放入背包
    if not handled then
        local itemObj = M.CreateItemFromShop(itemDef)
        local ok, msg = InventoryManager.AddItem(itemObj, qty)
        if not ok then
            -- 退款
            p.money[currType] = p.money[currType] + totalCost
            print("[ShopManager] AddItem failed, refunded: " .. msg)
            return false, "物品添加失败: " .. msg
        end
    end

    -- 记录购买
    p.shopData.purchaseHistory[itemId] = (p.shopData.purchaseHistory[itemId] or 0) + qty
    if itemDef.dailyLimit then
        p.shopData.dailyPurchases[itemId] = (p.shopData.dailyPurchases[itemId] or 0) + qty
    end

    -- 保存
    PlayerData.Save()

    local currName = ShopData.CurrencyName[currType] or currType
    print("[ShopManager] Bought: " .. itemDef.name .. " x" .. qty .. " cost:" .. totalCost .. currName)
    return true, "购买成功: " .. itemDef.name .. " x" .. qty
end

-- ============================================================================
-- 特殊商品处理
-- ============================================================================

--- 处理不进背包的特殊商品
---@return boolean handled 是否已处理(不需要再放背包)
function M.HandleSpecialItem(p, itemDef, qty)
    if not itemDef.effect then return false end

    local eff = itemDef.effect

    -- 货币直充
    if eff.type == "currency" then
        local ct = eff.currencyType
        p.money[ct] = (p.money[ct] or 0) + eff.value * qty
        print("[ShopManager] Currency added: " .. ct .. " +" .. (eff.value * qty))
        return true
    end

    -- 月卡
    if eff.type == "daily_reward" then
        M.EnsureShopData(p)
        table.insert(p.shopData.vipCards, {
            remainDays = eff.days or 7,
            silver     = eff.silver or 0,
            copper     = eff.copper or 0,
        })
        print("[ShopManager] VIP card activated: " .. (eff.days or 7) .. " days")
        return true
    end

    -- 永久属性加成
    if eff.type == "stat_permanent" then
        local stat = eff.stat
        if stat and p[stat] then
            p[stat] = p[stat] + eff.value * qty
            PlayerData.RecalcCombat(p)
            print("[ShopManager] Stat boost: " .. stat .. " +" .. (eff.value * qty))
        end
        return true
    end

    -- 背包扩容
    if eff.type == "bag_expand" then
        p.extraBagSlots = (p.extraBagSlots or 0) + (eff.value or 10) * qty
        print("[ShopManager] Bag expanded: +" .. ((eff.value or 10) * qty) .. " slots for player " .. tostring(p.name or p.uid))
        -- 通知InventoryManager刷新
        return true
    end

    -- 改名卡(标记，由 UI 层处理)
    if eff.type == "rename" then
        M.EnsureShopData(p)
        p.shopData.renameCards = (p.shopData.renameCards or 0) + qty
        print("[ShopManager] Rename card: +" .. qty)
        return true
    end

    -- 其余效果(回血、回蓝、经验等)由消耗品使用时触发，需要进背包
    return false
end

-- ============================================================================
-- 从商城定义创建物品对象(适配 InventoryManager 格式)
-- ============================================================================
function M.CreateItemFromShop(shopItem)
    local itemObj = {
        id       = shopItem.id,
        name     = shopItem.name,
        desc     = shopItem.desc,
        icon     = shopItem.icon,
        stackMax = shopItem.maxStack or 99,
    }

    -- 装备类
    if shopItem.slot then
        itemObj.type    = "equip"
        itemObj.slot    = shopItem.slot
        itemObj.quality = shopItem.quality or "WHITE"
        itemObj.stats   = shopItem.stats or {}
    else
        -- 消耗品
        itemObj.type   = "consumable"
        itemObj.effect = shopItem.effect
    end

    return itemObj
end

-- ============================================================================
-- 数据确保
-- ============================================================================
function M.EnsureShopData(p)
    if not p then return end
    if not p.shopData then
        p.shopData = {
            purchaseHistory = {},
            dailyPurchases  = {},
            lastDailyReset  = 0,
            vipCards         = {},
            discountCards    = {},
            reputationDiscount = 0,
        }
    end
    if not p.shopData.purchaseHistory then p.shopData.purchaseHistory = {} end
    if not p.shopData.dailyPurchases  then p.shopData.dailyPurchases = {} end
    if not p.shopData.vipCards        then p.shopData.vipCards = {} end
    if not p.shopData.discountCards   then p.shopData.discountCards = {} end
    if not p.shopData.reputationDiscount then p.shopData.reputationDiscount = 0 end
end

-- ============================================================================
-- 查询接口
-- ============================================================================

--- 获取某商品的剩余可购买数量
function M.GetDiscount(itemDef)
    local p = PlayerData.GetPlayer()
    local discount = itemDef.discount or 1.0
    if p and p.shopData then
        discount = discount - (p.shopData.reputationDiscount or 0)
        for _, card in ipairs(p.shopData.discountCards or {}) do
            if not card.expireAt or os.time() < card.expireAt then
                if not card.category or card.category == itemDef.category then
                    discount = math.min(discount, card.discount or discount)
                end
            end
        end
    end
    return math.max(0.1, math.min(1.0, discount))
end

function M.GetNPCShopCategories()
    return {
        { id = ShopData.ShopCategory.GENERAL, name = "杂货铺", currency = "copper" },
        { id = ShopData.ShopCategory.EQUIP, name = "装备坊", currency = "silver" },
        { id = ShopData.ShopCategory.PILL, name = "丹药阁", currency = "copper/silver" },
        { id = ShopData.ShopCategory.PREMIUM, name = "仙品阁", currency = "gold" },
    }
end

function M.GetShopItems(category)
    local items = ShopData.GetItemsByCategory(category) or {}
    local result = {}
    for _, item in ipairs(items) do
        local copy = {}
        for k, v in pairs(item) do copy[k] = v end
        copy.discount = M.GetDiscount(item)
        copy.finalPrice = math.max(1, math.floor((item.price or 0) * copy.discount))
        table.insert(result, copy)
    end
    return result
end

--- 获取某商品的剩余可购买数量
function M.GetRemainingBuyCount(itemId)
    local p = PlayerData.GetPlayer()
    if not p then return 0 end

    local itemDef = ShopData.FindItem(itemId)
    if not itemDef then return 0 end

    M.EnsureShopData(p)
    M.CheckDailyReset(p)
    if itemDef.dailyLimit then
        return math.max(0, itemDef.dailyLimit - (p.shopData.dailyPurchases[itemId] or 0))
    end
    if not itemDef.buyLimit then return 999 end  -- 不限购

    M.EnsureShopData(p)
    local bought = p.shopData.purchaseHistory[itemId] or 0
    return math.max(0, itemDef.buyLimit - bought)
end

--- 获取玩家货币余额
function M.GetBalance(currType)
    local p = PlayerData.GetPlayer()
    if not p then return 0 end
    return p.money[currType] or 0
end

--- 获取所有货币余额
function M.GetAllBalance()
    local p = PlayerData.GetPlayer()
    if not p then return { gold = 0, silver = 0, copper = 0 } end
    return {
        gold   = p.money.gold   or 0,
        silver = p.money.silver or 0,
        copper = p.money.copper or 0,
    }
end

--- 获取月卡状态
function M.GetVipCardStatus()
    local p = PlayerData.GetPlayer()
    if not p then return {} end
    M.EnsureShopData(p)
    return p.shopData.vipCards or {}
end

--- 检查是否有改名卡
function M.HasRenameCard()
    local p = PlayerData.GetPlayer()
    if not p then return false end
    M.EnsureShopData(p)
    return (p.shopData.renameCards or 0) > 0
end

--- 使用改名卡
function M.UseRenameCard(newName)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    M.EnsureShopData(p)

    if (p.shopData.renameCards or 0) <= 0 then
        return false, "没有改名卡"
    end

    if not newName or #newName < 2 then
        return false, "名称太短"
    end

    local oldName = p.name
    p.name = newName
    p.shopData.renameCards = p.shopData.renameCards - 1
    PlayerData.Save()

    print("[ShopManager] Renamed: " .. oldName .. " -> " .. newName)
    return true, "改名成功"
end

--- 增加货币(用于外部系统奖励调用)
function M.AddCurrency(currType, amount)
    local p = PlayerData.GetPlayer()
    if not p then return false end

    if amount <= 0 then return false end
    p.money[currType] = (p.money[currType] or 0) + amount
    return true
end

--- 扣除货币(用于外部系统消耗调用)
function M.DeductCurrency(currType, amount)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end

    if amount <= 0 then return false, "无效数量" end
    local balance = p.money[currType] or 0
    if balance < amount then
        return false, "余额不足"
    end

    p.money[currType] = balance - amount
    return true, ""
end

return M

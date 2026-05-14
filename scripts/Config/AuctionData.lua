-- ============================================================================
-- AuctionData.lua - 拍卖系统配置数据
-- ============================================================================

local M = {}

-- 拍卖分类
M.CATEGORIES = {
    { id = "all",     name = "全部分类" },
    { id = "equip",   name = "装备" },
    { id = "consumable", name = "消耗品" },
    { id = "material", name = "材料" },
    { id = "pet",     name = "宠物" },
}

-- NPC出售物品（固定，不限量）
M.NPC_LISTINGS = {
    -- 装备类
    { id = "npc_equip_1",  name = "青铜剑",      type = "equip",   category = "equip",     price = 5000,   level = 10 },
    { id = "npc_equip_2",  name = "精铁剑",      type = "equip",   category = "equip",     price = 15000,  level = 20 },
    { id = "npc_equip_3",  name = "寒冰剑",      type = "equip",   category = "equip",     price = 50000,  level = 40 },
    { id = "npc_equip_4",  name = "布衣",        type = "equip",   category = "equip",     price = 3000,   level = 5 },
    { id = "npc_equip_5",  name = "皮甲",        type = "equip",   category = "equip",     price = 8000,   level = 15 },
    { id = "npc_equip_6",  name = "锁子甲",      type = "equip",   category = "equip",     price = 30000,  level = 35 },
    -- 材料类
    { id = "npc_mat_1",    name = "灵石",        type = "material", category = "material",  price = 2000,   level = 1 },
    { id = "npc_mat_2",    name = "天星石",      type = "material", category = "material",  price = 10000,  level = 1 },
    { id = "npc_mat_3",    name = "女娲石",      type = "material", category = "material",  price = 50000,  level = 1 },
    -- 消耗品
    { id = "npc_con_1",    name = "小还魂丹",    type = "consumable", category = "consumable", price = 500,   level = 1 },
    { id = "npc_con_2",    name = "中还魂丹",    type = "consumable", category = "consumable", price = 2000,  level = 1 },
    { id = "npc_con_3",    name = "捕兽网",      type = "consumable", category = "consumable", price = 5000,  level = 1 },
    { id = "npc_con_4",    name = "超级归元露",  type = "consumable", category = "consumable", price = 80000, level = 1 },
}

-- 拍卖行规则（问道端游向：竞价/一口价/流拍退还）
M.MIN_PRICE = 1000              -- 最低起拍/一口价
M.MAX_LISTINGS = 8              -- 单角色最大上架数
M.LISTING_DURATION = 24         -- 默认上架时长(小时)
M.TAX_RATE = 0.05               -- 成交手续费
M.FEE_RATE = M.TAX_RATE         -- 兼容旧 UI 命名
M.LIST_FEE = 1000               -- 上架保管费(银元宝)
M.MIN_BID_RAISE_RATE = 0.05     -- 最低加价幅度 5%
M.MIN_BID_RAISE = 100           -- 最低加价额

M.Rules = {
    minPrice = M.MIN_PRICE,
    maxListings = M.MAX_LISTINGS,
    durationHours = { 8, 12, 24, 48 },
    defaultDurationHours = M.LISTING_DURATION,
    listingFeeRate = 0.01,
    listingFeeMin = M.LIST_FEE,
    taxRate = M.TAX_RATE,
    feeRate = M.FEE_RATE,
    minBidRaiseRate = M.MIN_BID_RAISE_RATE,
    minBidRaise = M.MIN_BID_RAISE,
    unsoldRefundRate = 1.0,
    buyoutRequiredRate = 1.20,
}

-- 分类名映射
function M.GetCategoryName(catId)
    for _, c in ipairs(M.CATEGORIES) do
        if c.id == catId then return c.name end
    end
    return catId
end

return M

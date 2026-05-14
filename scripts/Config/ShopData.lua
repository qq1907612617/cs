-- ============================================================================
-- ShopData.lua - 商城数据定义
-- 杂货铺 / 装备坊 / 丹药阁 / 仙品阁(充值)
-- ============================================================================

local M = {}

-- ============================================================================
-- 商店分类
-- ============================================================================
M.ShopCategory = {
    GENERAL  = "general",   -- 杂货铺 (铜钱)
    EQUIP    = "equip",     -- 装备坊 (银元宝)
    PILL     = "pill",      -- 丹药阁 (铜钱/银元宝)
    PREMIUM  = "premium",   -- 仙品阁 (金元券)
    WEAPON   = "weapon",
    ARMOR    = "armor",
    MATERIAL = "material",
    PET      = "pet",
}

-- 货币类型
M.CurrencyType = {
    COPPER = "copper",
    SILVER = "silver",
    GOLD   = "gold",
}

-- 货币中文名
M.CurrencyName = {
    copper = "铜钱",
    silver = "银元宝",
    gold   = "金元券",
}

-- 货币颜色
M.CurrencyColor = {
    copper = {180, 140, 60, 255},
    silver = {180, 200, 220, 255},
    gold   = {220, 170, 40, 255},
}

-- ============================================================================
-- 杂货铺 (日常消耗品, 铜钱购买)
-- ============================================================================
M.GeneralItems = {
    {
        id = "potion_hp_s",
        name = "小回血丹",
        type = "consumable",
        desc = "恢复200点生命值",
        icon = "Textures/Icons/potion_hp.png",
        price = 50,
        currency = "copper",
        effect = { type = "heal_hp", value = 200, hp = 200 },
        maxStack = 99,
        requireLevel = 1,
    },
    {
        id = "potion_hp_m",
        name = "中回血丹",
        type = "consumable",
        desc = "恢复500点生命值",
        icon = "Textures/Icons/potion_hp.png",
        price = 150,
        currency = "copper",
        effect = { type = "heal_hp", value = 500, hp = 500 },
        maxStack = 99,
        requireLevel = 10,
    },
    {
        id = "potion_hp_l",
        name = "大回血丹",
        type = "consumable",
        desc = "恢复1200点生命值",
        icon = "Textures/Icons/potion_hp.png",
        price = 400,
        currency = "copper",
        effect = { type = "heal_hp", value = 1200, hp = 1200 },
        maxStack = 99,
        requireLevel = 25,
    },
    {
        id = "potion_mp_s",
        name = "小回蓝丹",
        type = "consumable",
        desc = "恢复100点法力值",
        icon = "Textures/Icons/potion_mp.png",
        price = 80,
        currency = "copper",
        effect = { type = "heal_mp", value = 100, mp = 100 },
        maxStack = 99,
        requireLevel = 1,
    },
    {
        id = "potion_mp_m",
        name = "中回蓝丹",
        type = "consumable",
        desc = "恢复300点法力值",
        icon = "Textures/Icons/potion_mp.png",
        price = 200,
        currency = "copper",
        effect = { type = "heal_mp", value = 300, mp = 300 },
        maxStack = 99,
        requireLevel = 10,
    },
    {
        id = "potion_revive",
        name = "还魂丹",
        type = "consumable",
        desc = "战斗中复活并恢复50%生命",
        icon = "Textures/Icons/potion_revive.png",
        price = 500,
        currency = "copper",
        effect = { type = "revive", value = 0.5 },
        maxStack = 10,
        requireLevel = 5,
    },
    {
        id = "monster_bait",
        name = "诱妖香",
        type = "consumable",
        desc = "吸引附近妖怪，增加遇怪率",
        icon = "Textures/Icons/item_incense.png",
        price = 200,
        currency = "copper",
        effect = { type = "encounter_rate", value = 2.0 },
        maxStack = 20,
        requireLevel = 3,
    },
    {
        id = "escape_talisman",
        name = "遁地符",
        type = "consumable",
        desc = "战斗中100%逃跑成功",
        icon = "Textures/Icons/item_talisman.png",
        price = 300,
        currency = "copper",
        effect = { type = "escape", value = 1.0 },
        maxStack = 20,
        requireLevel = 1,
    },
    {
        id = "seed_lingzhi",
        name = "灵芝种子",
        type = "consumable",
        desc = "可在居所花园种植灵芝，收获后可炼制丹药",
        icon = "Textures/Icons/item_seed.png",
        price = 500,
        currency = "copper",
        effect = { type = "seed", plantType = "lingzhi", growTime = 300 },
        maxStack = 20,
        requireLevel = 20,
    },
    {
        id = "seed_xuelian",
        name = "雪莲种子",
        type = "consumable",
        desc = "可在居所花园种植雪莲，稀有药材",
        icon = "Textures/Icons/item_seed.png",
        price = 2000,
        currency = "copper",
        effect = { type = "seed", plantType = "xuelian", growTime = 600 },
        maxStack = 20,
        requireLevel = 30,
    },
    {
        id = "pet_food_normal",
        name = "宠物粮",
        type = "consumable",
        desc = "宠物经验+200",
        icon = "Textures/Icons/item_petfood.png",
        price = 100,
        currency = "copper",
        effect = { type = "pet_exp", value = 200 },
        maxStack = 99,
        requireLevel = 5,
    },
    {
        id = "tianxing_stone_s",
        name = "天星石(小)",
        type = "consumable",
        desc = "天星系统修炼资源，使用后获得50天星值",
        icon = "Textures/Icons/item_stone.png",
        price = 300,
        currency = "silver",
        effect = { type = "tianxing_exp", value = 50 },
        maxStack = 99,
        requireLevel = 20,
    },
    {
        id = "tianxing_stone_m",
        name = "天星石(中)",
        type = "consumable",
        desc = "天星系统修炼资源，使用后获得200天星值",
        icon = "Textures/Icons/item_stone.png",
        price = 1000,
        currency = "silver",
        effect = { type = "tianxing_exp", value = 200 },
        maxStack = 99,
        requireLevel = 30,
    },
    {
        id = "pet_tome_scroll",
        name = "宠物天书残页",
        type = "consumable",
        desc = "可用于宠物天书领悟技能",
        icon = "Textures/Icons/item_scroll.png",
        price = 800,
        currency = "silver",
        effect = { type = "pet_tome_exp", value = 30 },
        maxStack = 50,
        requireLevel = 25,
    },
    {
        id = "capture_net",
        name = "捕兽网",
        type = "consumable",
        desc = "在战斗中使用，有30%概率捕捉怪物成为宠物",
        icon = "Textures/Icons/item_scroll.png",
        price = 500,
        currency = "copper",
        effect = { capture = true, captureRate = 0.3, battleUse = true },
        maxStack = 99,
        requireLevel = 5,
    },
    {
        id = "capture_net_super",
        name = "高级捕兽网",
        type = "consumable",
        desc = "在战斗中使用，有60%概率捕捉怪物成为宠物",
        icon = "Textures/Icons/item_scroll.png",
        price = 2000,
        currency = "copper",
        effect = { capture = true, captureRate = 0.6, battleUse = true },
        maxStack = 99,
        requireLevel = 15,
    },
    {
        id = "material_iron",
        name = "铁矿石",
        type = "material",
        desc = "锻造装备的基础材料",
        icon = "Textures/Icons/item_ore.png",
        price = 200,
        currency = "copper",
        effect = { type = "forge_material", materialType = "iron" },
        maxStack = 99,
        requireLevel = 1,
    },
    {
        id = "material_spirit",
        name = "灵石",
        type = "material",
        desc = "蕴含灵力的石头，用于高级锻造",
        icon = "Textures/Icons/item_gem.png",
        price = 1500,
        currency = "silver",
        effect = { type = "forge_material", materialType = "spirit" },
        maxStack = 99,
        requireLevel = 15,
    },
}

-- ============================================================================
-- 装备坊 (装备道具, 银元宝购买)
-- ============================================================================
M.EquipItems = {
    -- 武器
    {
        id = "weapon_sword_01",
        name = "青铜剑",
        desc = "入门级武器，攻击+15",
        icon = "Textures/Icons/equip_weapon.png",
        price = 200,
        currency = "silver",
        slot = "weapon",
        quality = "WHITE",
        stats = { attack = 15 },
        requireLevel = 1,
    },
    {
        id = "weapon_sword_02",
        name = "精铁剑",
        desc = "进阶武器，攻击+35",
        icon = "Textures/Icons/equip_weapon.png",
        price = 500,
        currency = "silver",
        slot = "weapon",
        quality = "GREEN",
        stats = { attack = 35 },
        requireLevel = 10,
    },
    {
        id = "weapon_sword_03",
        name = "寒冰剑",
        desc = "蓝色品质武器，攻击+60, 法攻+20",
        icon = "Textures/Icons/equip_weapon.png",
        price = 1200,
        currency = "silver",
        slot = "weapon",
        quality = "BLUE",
        stats = { attack = 60, magicAtk = 20 },
        requireLevel = 20,
    },
    {
        id = "weapon_fan_01",
        name = "羽扇",
        desc = "法系武器，法攻+20, 速度+5",
        icon = "Textures/Icons/equip_weapon.png",
        price = 250,
        currency = "silver",
        slot = "weapon",
        quality = "WHITE",
        stats = { magicAtk = 20, speed = 5 },
        requireLevel = 1,
    },
    -- 防具
    {
        id = "armor_cloth_01",
        name = "布衣",
        desc = "入门级防具，防御+10",
        icon = "Textures/Icons/equip_armor.png",
        price = 150,
        currency = "silver",
        slot = "armor",
        quality = "WHITE",
        stats = { defense = 10 },
        requireLevel = 1,
    },
    {
        id = "armor_leather_01",
        name = "皮甲",
        desc = "进阶防具，防御+25, 生命+80",
        icon = "Textures/Icons/equip_armor.png",
        price = 400,
        currency = "silver",
        slot = "armor",
        quality = "GREEN",
        stats = { defense = 25, maxHp = 80 },
        requireLevel = 10,
    },
    {
        id = "armor_chain_01",
        name = "锁子甲",
        desc = "蓝色防具，防御+50, 法防+20, 生命+150",
        icon = "Textures/Icons/equip_armor.png",
        price = 1000,
        currency = "silver",
        slot = "armor",
        quality = "BLUE",
        stats = { defense = 50, magicDef = 20, maxHp = 150 },
        requireLevel = 20,
    },
    -- 饰品
    {
        id = "acc_ring_01",
        name = "灵力戒指",
        desc = "法攻+10, 法防+5",
        icon = "Textures/Icons/equip_ring.png",
        price = 300,
        currency = "silver",
        slot = "accessory",
        quality = "GREEN",
        stats = { magicAtk = 10, magicDef = 5 },
        requireLevel = 5,
    },
    {
        id = "acc_necklace_01",
        name = "翡翠项链",
        desc = "生命+100, 防御+8",
        icon = "Textures/Icons/equip_necklace.png",
        price = 350,
        currency = "silver",
        slot = "accessory",
        quality = "GREEN",
        stats = { maxHp = 100, defense = 8 },
        requireLevel = 8,
    },
}

-- ============================================================================
-- 丹药阁 (增益药品, 银元宝购买)
-- ============================================================================
M.PillItems = {
    {
        id = "pill_str_small",
        name = "力量丹(小)",
        type = "consumable",
        desc = "永久增加2点力量",
        icon = "Textures/Icons/pill_str.png",
        price = 300,
        currency = "silver",
        effect = { type = "stat_permanent", stat = "strength", value = 2 },
        maxStack = 1,
        requireLevel = 10,
        buyLimit = 5,  -- 每个角色限购
    },
    {
        id = "pill_int_small",
        name = "智慧丹(小)",
        type = "consumable",
        desc = "永久增加2点智力",
        icon = "Textures/Icons/pill_int.png",
        price = 300,
        currency = "silver",
        effect = { type = "stat_permanent", stat = "intelligence", value = 2 },
        maxStack = 1,
        requireLevel = 10,
        buyLimit = 5,
    },
    {
        id = "pill_vit_small",
        name = "体魄丹(小)",
        type = "consumable",
        desc = "永久增加2点体质",
        icon = "Textures/Icons/pill_vit.png",
        price = 300,
        currency = "silver",
        effect = { type = "stat_permanent", stat = "vitality", value = 2 },
        maxStack = 1,
        requireLevel = 10,
        buyLimit = 5,
    },
    {
        id = "pill_exp_double",
        name = "双倍经验丹",
        type = "consumable",
        desc = "30分钟内获得经验翻倍",
        icon = "Textures/Icons/pill_exp.png",
        price = 500,
        currency = "silver",
        effect = { type = "exp_boost", value = 2.0, duration = 1800 },
        maxStack = 5,
        requireLevel = 5,
    },
    {
        id = "pet_food_premium",
        name = "灵兽粮",
        type = "consumable",
        desc = "宠物经验+500",
        icon = "Textures/Icons/item_petfood.png",
        price = 200,
        currency = "silver",
        effect = { type = "pet_exp", value = 500 },
        maxStack = 99,
        requireLevel = 15,
    },
    { id = "pill_agility_small", name = "敏捷丹(小)", type = "consumable", desc = "永久增加2点敏捷", icon = "Textures/Icons/pill_agi.png", price = 300, currency = "silver", effect = { type = "stat_permanent", stat = "agility", value = 2 }, maxStack = 1, requireLevel = 10, buyLimit = 5 },
    { id = "pill_endurance_small", name = "耐力丹(小)", type = "consumable", desc = "永久增加2点耐力", icon = "Textures/Icons/pill_end.png", price = 300, currency = "silver", effect = { type = "stat_permanent", stat = "endurance", value = 2 }, maxStack = 1, requireLevel = 10, buyLimit = 5 },
    { id = "pill_str_large", name = "力量丹(大)", type = "consumable", desc = "永久增加5点力量", icon = "Textures/Icons/pill_str.png", price = 800, currency = "silver", effect = { type = "stat_permanent", stat = "strength", value = 5 }, maxStack = 1, requireLevel = 30, buyLimit = 3 },
    { id = "pill_int_large", name = "智慧丹(大)", type = "consumable", desc = "永久增加5点智力", icon = "Textures/Icons/pill_int.png", price = 800, currency = "silver", effect = { type = "stat_permanent", stat = "intelligence", value = 5 }, maxStack = 1, requireLevel = 30, buyLimit = 3 },
    { id = "pill_vit_large", name = "体魄丹(大)", type = "consumable", desc = "永久增加5点体质", icon = "Textures/Icons/pill_vit.png", price = 800, currency = "silver", effect = { type = "stat_permanent", stat = "vitality", value = 5 }, maxStack = 1, requireLevel = 30, buyLimit = 3 },
    { id = "pill_agility_large", name = "敏捷丹(大)", type = "consumable", desc = "永久增加5点敏捷", icon = "Textures/Icons/pill_agi.png", price = 800, currency = "silver", effect = { type = "stat_permanent", stat = "agility", value = 5 }, maxStack = 1, requireLevel = 30, buyLimit = 3 },
    { id = "pill_endurance_large", name = "耐力丹(大)", type = "consumable", desc = "永久增加5点耐力", icon = "Textures/Icons/pill_end.png", price = 800, currency = "silver", effect = { type = "stat_permanent", stat = "endurance", value = 5 }, maxStack = 1, requireLevel = 30, buyLimit = 3 },
}

-- ============================================================================
-- 仙品阁 (充值货币购买, 高级道具)
-- ============================================================================
M.PremiumItems = {
    {
        id = "vip_card_7d",
        name = "修仙月卡(7天)",
        desc = "每日获得20银元宝+500铜钱，持续7天",
        icon = "Textures/Icons/item_vip.png",
        price = 30,
        currency = "gold",
        effect = { type = "daily_reward", silver = 20, copper = 500, days = 7 },
        maxStack = 1,
        buyLimit = 1,
        requireLevel = 1,
    },
    {
        id = "silver_pack_s",
        name = "银元宝礼包(小)",
        desc = "获得200银元宝",
        icon = "Textures/Icons/item_silver_pack.png",
        price = 10,
        currency = "gold",
        effect = { type = "currency", currencyType = "silver", value = 200 },
        maxStack = 1,
        requireLevel = 1,
    },
    {
        id = "silver_pack_l",
        name = "银元宝礼包(大)",
        desc = "获得1000银元宝",
        icon = "Textures/Icons/item_silver_pack.png",
        price = 40,
        currency = "gold",
        effect = { type = "currency", currencyType = "silver", value = 1000 },
        maxStack = 1,
        requireLevel = 1,
    },
    {
        id = "pill_str_large",
        name = "力量丹(大)",
        desc = "永久增加5点力量",
        icon = "Textures/Icons/pill_str.png",
        price = 20,
        currency = "gold",
        effect = { type = "stat_permanent", stat = "strength", value = 5 },
        maxStack = 1,
        buyLimit = 3,
        requireLevel = 20,
    },
    {
        id = "rename_card",
        name = "改名卡",
        desc = "修改角色名称一次",
        icon = "Textures/Icons/item_rename.png",
        price = 15,
        currency = "gold",
        effect = { type = "rename" },
        maxStack = 1,
        requireLevel = 1,
    },
    {
        id = "bag_expand_10",
        name = "背包扩容(10格)",
        desc = "背包永久增加10个格子",
        icon = "Textures/Icons/item_bag_expand.png",
        price = 25,
        currency = "gold",
        effect = { type = "bag_expand", value = 10 },
        maxStack = 1,
        buyLimit = 3,
        requireLevel = 1,
    },
}

-- ============================================================================
-- 查询函数
-- ============================================================================

--- 获取分类名称
function M.GetCategoryName(category)
    local names = {
        [M.ShopCategory.GENERAL] = "杂货铺",
        [M.ShopCategory.EQUIP]   = "装备坊",
        [M.ShopCategory.PILL]    = "丹药阁",
        [M.ShopCategory.PREMIUM] = "仙品阁",
        [M.ShopCategory.WEAPON] = "武器店",
        [M.ShopCategory.ARMOR] = "防具店",
        [M.ShopCategory.MATERIAL] = "材料店",
        [M.ShopCategory.PET] = "宠物店",
    }
    return names[category] or "未知"
end

--- 获取分类商品列表
function M.GetItemsByCategory(category)
    if category == M.ShopCategory.GENERAL then return M.GeneralItems end
    if category == M.ShopCategory.EQUIP   then return M.EquipItems end
    if category == M.ShopCategory.PILL    then return M.PillItems end
    if category == M.ShopCategory.PREMIUM then return M.PremiumItems end
    if category == M.ShopCategory.WEAPON then return M.WeaponItems end
    if category == M.ShopCategory.ARMOR then return M.ArmorItems end
    if category == M.ShopCategory.MATERIAL then return M.MaterialItems end
    if category == M.ShopCategory.PET then return M.PetItems end
    return {}
end

--- 查找单个商品
function M.FindItem(itemId)
    local allLists = { M.GeneralItems, M.EquipItems, M.PillItems, M.PremiumItems, M.WeaponItems, M.ArmorItems, M.MaterialItems, M.PetItems }
    for _, list in ipairs(allLists) do
        for _, item in ipairs(list) do
            if item.id == itemId then return item end
        end
    end
    return nil
end

--- 获取品质颜色
function M.GetQualityColor(quality)
    local colors = {
        WHITE  = {200, 200, 200, 255},
        GREEN  = {50, 205, 50, 255},
        BLUE   = {65, 105, 225, 255},
        PURPLE = {148, 103, 189, 255},
        ORANGE = {255, 165, 0, 255},
        RED    = {220, 20, 60, 255},
    }
    return colors[quality] or colors.WHITE
end

--- 获取货币图标路径
function M.GetCurrencyIcon(currType)
    local icons = {
        copper = "Textures/Icons/currency_copper.png",
        silver = "Textures/Icons/currency_silver.png",
        gold   = "Textures/Icons/currency_gold.png",
    }
    return icons[currType] or ""
end


-- NPC细分商店（端游式分类，每类10+商品）
M.WeaponItems = {
    { id = "weapon_01", name = "青铜剑", type = "weapon", desc = "青铜剑", icon = "Textures/Icons/weapon.png", price = 8000, currency = "silver", maxStack = 1, buyLimit = 0, requireLevel = 1 },
    { id = "weapon_02", name = "精铁剑", type = "weapon", desc = "精铁剑", icon = "Textures/Icons/weapon.png", price = 16000, currency = "silver", maxStack = 1, buyLimit = 0, requireLevel = 11 },
    { id = "weapon_03", name = "玄火刀", type = "weapon", desc = "玄火刀", icon = "Textures/Icons/weapon.png", price = 24000, currency = "silver", maxStack = 1, buyLimit = 0, requireLevel = 21 },
    { id = "weapon_04", name = "寒冰剑", type = "weapon", desc = "寒冰剑", icon = "Textures/Icons/weapon.png", price = 32000, currency = "silver", maxStack = 1, buyLimit = 0, requireLevel = 31 },
    { id = "weapon_05", name = "奔雷锤", type = "weapon", desc = "奔雷锤", icon = "Textures/Icons/weapon.png", price = 40000, currency = "silver", maxStack = 1, buyLimit = 0, requireLevel = 41 },
    { id = "weapon_06", name = "灵风剑", type = "weapon", desc = "灵风剑", icon = "Textures/Icons/weapon.png", price = 48000, currency = "silver", maxStack = 1, buyLimit = 0, requireLevel = 51 },
    { id = "weapon_07", name = "破军枪", type = "weapon", desc = "破军枪", icon = "Textures/Icons/weapon.png", price = 56000, currency = "silver", maxStack = 1, buyLimit = 0, requireLevel = 61 },
    { id = "weapon_08", name = "混元杖", type = "weapon", desc = "混元杖", icon = "Textures/Icons/weapon.png", price = 64000, currency = "silver", maxStack = 1, buyLimit = 0, requireLevel = 71 },
    { id = "weapon_09", name = "伏魔剑", type = "weapon", desc = "伏魔剑", icon = "Textures/Icons/weapon.png", price = 72000, currency = "silver", maxStack = 1, buyLimit = 0, requireLevel = 81 },
    { id = "weapon_10", name = "天罡刃", type = "weapon", desc = "天罡刃", icon = "Textures/Icons/weapon.png", price = 80000, currency = "silver", maxStack = 1, buyLimit = 0, requireLevel = 91 },
    { id = "weapon_11", name = "九霄剑", type = "weapon", desc = "九霄剑", icon = "Textures/Icons/weapon.png", price = 88000, currency = "silver", maxStack = 1, buyLimit = 0, requireLevel = 101 },
    { id = "weapon_12", name = "玄天杖", type = "weapon", desc = "玄天杖", icon = "Textures/Icons/weapon.png", price = 96000, currency = "silver", maxStack = 1, buyLimit = 0, requireLevel = 111 },
}
M.ArmorItems = {
    { id = "armor_01", name = "布衣", type = "armor", desc = "布衣", icon = "Textures/Icons/armor.png", price = 6000, currency = "silver", maxStack = 1, buyLimit = 0, requireLevel = 1 },
    { id = "armor_02", name = "皮甲", type = "armor", desc = "皮甲", icon = "Textures/Icons/armor.png", price = 12000, currency = "silver", maxStack = 1, buyLimit = 0, requireLevel = 11 },
    { id = "armor_03", name = "锁子甲", type = "armor", desc = "锁子甲", icon = "Textures/Icons/armor.png", price = 18000, currency = "silver", maxStack = 1, buyLimit = 0, requireLevel = 21 },
    { id = "armor_04", name = "道袍", type = "armor", desc = "道袍", icon = "Textures/Icons/armor.png", price = 24000, currency = "silver", maxStack = 1, buyLimit = 0, requireLevel = 31 },
    { id = "armor_05", name = "灵韵冠", type = "armor", desc = "灵韵冠", icon = "Textures/Icons/armor.png", price = 30000, currency = "silver", maxStack = 1, buyLimit = 0, requireLevel = 41 },
    { id = "armor_06", name = "灵犀带", type = "armor", desc = "灵犀带", icon = "Textures/Icons/armor.png", price = 36000, currency = "silver", maxStack = 1, buyLimit = 0, requireLevel = 51 },
    { id = "armor_07", name = "踏云靴", type = "armor", desc = "踏云靴", icon = "Textures/Icons/armor.png", price = 42000, currency = "silver", maxStack = 1, buyLimit = 0, requireLevel = 61 },
    { id = "armor_08", name = "护心镜", type = "armor", desc = "护心镜", icon = "Textures/Icons/armor.png", price = 48000, currency = "silver", maxStack = 1, buyLimit = 0, requireLevel = 71 },
    { id = "armor_09", name = "玄武甲", type = "armor", desc = "玄武甲", icon = "Textures/Icons/armor.png", price = 54000, currency = "silver", maxStack = 1, buyLimit = 0, requireLevel = 81 },
    { id = "armor_10", name = "云锦袍", type = "armor", desc = "云锦袍", icon = "Textures/Icons/armor.png", price = 60000, currency = "silver", maxStack = 1, buyLimit = 0, requireLevel = 91 },
    { id = "armor_11", name = "天蚕衣", type = "armor", desc = "天蚕衣", icon = "Textures/Icons/armor.png", price = 66000, currency = "silver", maxStack = 1, buyLimit = 0, requireLevel = 101 },
    { id = "armor_12", name = "金缕冠", type = "armor", desc = "金缕冠", icon = "Textures/Icons/armor.png", price = 72000, currency = "silver", maxStack = 1, buyLimit = 0, requireLevel = 111 },
}
M.MaterialItems = {
    { id = "material_01", name = "铁矿石", type = "material", desc = "铁矿石", icon = "Textures/Icons/material.png", price = 2000, currency = "copper", maxStack = 1, buyLimit = 0, requireLevel = 1 },
    { id = "material_02", name = "兽皮", type = "material", desc = "兽皮", icon = "Textures/Icons/material.png", price = 4000, currency = "copper", maxStack = 1, buyLimit = 0, requireLevel = 11 },
    { id = "material_03", name = "灵石", type = "material", desc = "灵石", icon = "Textures/Icons/material.png", price = 6000, currency = "copper", maxStack = 1, buyLimit = 0, requireLevel = 21 },
    { id = "material_04", name = "妖丹", type = "material", desc = "妖丹", icon = "Textures/Icons/material.png", price = 8000, currency = "copper", maxStack = 1, buyLimit = 0, requireLevel = 31 },
    { id = "material_05", name = "超级灵石", type = "material", desc = "超级灵石", icon = "Textures/Icons/material.png", price = 10000, currency = "copper", maxStack = 1, buyLimit = 0, requireLevel = 41 },
    { id = "material_06", name = "超级晶石", type = "material", desc = "超级晶石", icon = "Textures/Icons/material.png", price = 12000, currency = "copper", maxStack = 1, buyLimit = 0, requireLevel = 51 },
    { id = "material_07", name = "超级粉水晶", type = "material", desc = "超级粉水晶", icon = "Textures/Icons/material.png", price = 14000, currency = "copper", maxStack = 1, buyLimit = 0, requireLevel = 61 },
    { id = "material_08", name = "黄水晶", type = "material", desc = "黄水晶", icon = "Textures/Icons/material.png", price = 16000, currency = "copper", maxStack = 1, buyLimit = 0, requireLevel = 71 },
    { id = "material_09", name = "超级绿水晶", type = "material", desc = "超级绿水晶", icon = "Textures/Icons/material.png", price = 18000, currency = "copper", maxStack = 1, buyLimit = 0, requireLevel = 81 },
    { id = "material_10", name = "超级黑水晶", type = "material", desc = "超级黑水晶", icon = "Textures/Icons/material.png", price = 20000, currency = "copper", maxStack = 1, buyLimit = 0, requireLevel = 91 },
    { id = "material_11", name = "超级圣水晶", type = "material", desc = "超级圣水晶", icon = "Textures/Icons/material.png", price = 22000, currency = "copper", maxStack = 1, buyLimit = 0, requireLevel = 101 },
    { id = "material_12", name = "女娲石", type = "material", desc = "女娲石", icon = "Textures/Icons/material.png", price = 24000, currency = "copper", maxStack = 1, buyLimit = 0, requireLevel = 111 },
}
M.PetItems = {
    { id = "pet_01", name = "捕兽网", type = "pet_item", desc = "捕兽网", icon = "Textures/Icons/pet.png", price = 3000, currency = "silver", maxStack = 1, buyLimit = 0, requireLevel = 1 },
    { id = "pet_02", name = "归元露", type = "pet_item", desc = "归元露", icon = "Textures/Icons/pet.png", price = 6000, currency = "silver", maxStack = 1, buyLimit = 0, requireLevel = 11 },
    { id = "pet_03", name = "超级归元露", type = "pet_item", desc = "超级归元露", icon = "Textures/Icons/pet.png", price = 9000, currency = "silver", maxStack = 1, buyLimit = 0, requireLevel = 21 },
    { id = "pet_04", name = "宠物口粮", type = "pet_item", desc = "宠物口粮", icon = "Textures/Icons/pet.png", price = 12000, currency = "silver", maxStack = 1, buyLimit = 0, requireLevel = 31 },
    { id = "pet_05", name = "宠物经验丹", type = "pet_item", desc = "宠物经验丹", icon = "Textures/Icons/pet.png", price = 15000, currency = "silver", maxStack = 1, buyLimit = 0, requireLevel = 41 },
    { id = "pet_06", name = "宠物强化丹", type = "pet_item", desc = "宠物强化丹", icon = "Textures/Icons/pet.png", price = 18000, currency = "silver", maxStack = 1, buyLimit = 0, requireLevel = 51 },
    { id = "pet_07", name = "宠物洗髓丹", type = "pet_item", desc = "宠物洗髓丹", icon = "Textures/Icons/pet.png", price = 21000, currency = "silver", maxStack = 1, buyLimit = 0, requireLevel = 61 },
    { id = "pet_08", name = "妖石礼包", type = "pet_item", desc = "妖石礼包", icon = "Textures/Icons/pet.png", price = 24000, currency = "silver", maxStack = 1, buyLimit = 0, requireLevel = 71 },
    { id = "pet_09", name = "亲密丹", type = "pet_item", desc = "亲密丹", icon = "Textures/Icons/pet.png", price = 27000, currency = "silver", maxStack = 1, buyLimit = 0, requireLevel = 81 },
    { id = "pet_10", name = "宠物技能书", type = "pet_item", desc = "宠物技能书", icon = "Textures/Icons/pet.png", price = 30000, currency = "silver", maxStack = 1, buyLimit = 0, requireLevel = 91 },
    { id = "pet_11", name = "神兽丹", type = "pet_item", desc = "神兽丹", icon = "Textures/Icons/pet.png", price = 33000, currency = "silver", maxStack = 1, buyLimit = 0, requireLevel = 101 },
    { id = "pet_12", name = "变异精魄", type = "pet_item", desc = "变异精魄", icon = "Textures/Icons/pet.png", price = 36000, currency = "silver", maxStack = 1, buyLimit = 0, requireLevel = 111 },
}

return M

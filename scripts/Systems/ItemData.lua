-- ============================================================================
-- ItemData.lua - 物品与装备数据定义
-- 定义所有物品模板、装备模板、品质系统、随机词条生成
-- 一比一还原问道装备体系：部位、相性、品质(白蓝粉金绿)、炼化
-- ============================================================================

local GameConfig = require "Config.GameConfig"
local ElementConfig = require "Config.ElementConfig"

local M = {}

-- ============================================================================
-- 物品类型枚举
-- ============================================================================
M.Type = {
    EQUIP      = "equip",
    CONSUMABLE = "consumable",
    MATERIAL   = "material",
    QUEST      = "quest",
    GEM        = "gem",
}

-- ============================================================================
-- 装备部位枚举（问道5大类：武器、防具、首饰、法宝、仙器）
-- 防具：头/衣/腰/鞋 | 首饰：项链/玉佩/手镯
-- ============================================================================
M.EquipSlot = {
    WEAPON       = "weapon",
    HELMET       = "helmet",
    ARMOR        = "armor",
    WAIST        = "waist",
    SHOES        = "shoes",
    NECKLACE     = "necklace",
    JADE_PENDANT = "jade_pendant",
    BRACELET     = "bracelet",
}

M.SlotOrder = {
    "weapon", "helmet", "armor", "waist", "shoes",
    "necklace", "jade_pendant", "bracelet",
}

M.SlotNames = {
    weapon       = "武器",
    helmet       = "头盔",
    armor        = "衣服",
    waist        = "腰带",
    shoes        = "鞋子",
    necklace     = "项链",
    jade_pendant = "玉佩",
    bracelet     = "手镯",
}

M.SlotIcons = {
    weapon       = "Textures/Icons/equip_weapon.png",
    helmet       = "Textures/Icons/equip_helmet.png",
    armor        = "Textures/Icons/equip_armor.png",
    waist        = "Textures/Icons/equip_waist.png",
    shoes        = "Textures/Icons/equip_shoes.png",
    necklace     = "Textures/Icons/equip_necklace.png",
    jade_pendant = "Textures/Icons/equip_jade.png",
    bracelet     = "Textures/Icons/equip_bracelet.png",
}

-- ============================================================================
-- 问道品质体系（白→蓝→粉→金→绿）
-- 绿装=套装，需要4件同等级同相性激活
-- ============================================================================
M.Quality = {
    { id = 1, key = "WHITE",  name = "白色", color = {200,200,200,255}, statMult = 1.0, attrCount = 0 },
    { id = 2, key = "BLUE",   name = "蓝色", color = {65,105,225,255},  statMult = 1.3, attrCount = 2 },
    { id = 3, key = "PURPLE", name = "粉色", color = {200,120,200,255}, statMult = 1.6, attrCount = 3 },
    { id = 4, key = "GOLD",   name = "金色", color = {255,200,50,255},  statMult = 2.0, attrCount = 4 },
    { id = 5, key = "GREEN",  name = "绿色", color = {50,200,80,255},   statMult = 2.5, attrCount = 5 },
}

function M.GetQuality(qualityId)
    for _, q in ipairs(M.Quality) do
        if q.id == qualityId then return q end
    end
    return M.Quality[1]
end

function M.GetQualityColor(qualityId)
    local q = M.GetQuality(qualityId)
    return q.color
end

-- ============================================================================
-- 问道属性体系
-- 所有相性、单相性、必杀、连击、忽视抗性、强法伤、抗异常等
-- ============================================================================
M.StatNames = {
    -- 基础属性
    attack      = "物理伤害",
    magicAtk    = "法术伤害",
    defense     = "防御",
    maxHp       = "气血",
    maxMp       = "法力",
    speed       = "速度",
    -- 属性点
    strength     = "力量",
    intelligence = "灵力",
    vitality     = "体质",
    endurance    = "耐力",
    agility      = "敏捷",
    -- 人物属性
    allAttr      = "所有属性",
    -- 相性体系
    allPhase      = "所有相性",
    phase_gold    = "金相性",
    phase_wood    = "木相性",
    phase_water   = "水相性",
    phase_fire    = "火相性",
    phase_earth   = "土相性",
    -- 攻击特效
    criticalRate    = "必杀率",
    comboRate       = "连击率",
    ignoreResist_gold  = "忽视目标抗金",
    ignoreResist_wood  = "忽视目标抗木",
    ignoreResist_water = "忽视目标抗水",
    ignoreResist_fire  = "忽视目标抗火",
    ignoreResist_earth = "忽视目标抗土",
    strongMagic_gold   = "强金法伤害",
    strongMagic_wood   = "强木法伤害",
    strongMagic_water  = "强水法伤害",
    strongMagic_fire   = "强火法伤害",
    strongMagic_earth  = "强土法伤害",
    -- 抗性体系
    allResist      = "所有抗性",
    allResistAbnormal = "所有抗异常",
    resist_frozen  = "抗冰冻",
    resist_poison  = "抗中毒",
    resist_confuse = "抗混乱",
    resist_sleep   = "抗昏睡",
    resist_forget  = "抗遗忘",
    -- 防御特效
    dodgeRate    = "闪避率",
    -- 法宝相关
    skillLevel   = "技能等级提升",
    ignoreResistAll = "忽视所有抗性",
}

-- ============================================================================
-- 装备模板（完整问道风格）
-- ============================================================================
M.EquipTemplates = {
    -- ====== 武器（物理/法术/相性/必杀/连击） ======
    { id = "wpn_wood_sword", name = "桃木剑",   desc = "新手修道之剑",   slot = "weapon", icon = "Textures/Icons/equip_weapon.png", levelReq = 1,  baseStats = { attack = 10, speed = 1 } },
    { id = "wpn_iron_sword", name = "青铜剑",   desc = "百炼青铜所铸",   slot = "weapon", icon = "Textures/Icons/equip_weapon.png", levelReq = 10, baseStats = { attack = 25, speed = 2 }, phaseBonus = { allPhase = 1 } },
    { id = "wpn_flame_blade", name = "玄火刀",  desc = "烈焰精魂所化",   slot = "weapon", icon = "Textures/Icons/equip_weapon.png", levelReq = 25, element = "FIRE",  baseStats = { attack = 45, magicAtk = 15 }, phaseBonus = { phase_fire = 2, allPhase = 1 } },
    { id = "wpn_frost_staff", name = "霜华杖",  desc = "千年寒冰之杖",   slot = "weapon", icon = "Textures/Icons/equip_weapon.png", levelReq = 25, element = "WATER", baseStats = { magicAtk = 50, attack = 8 },  phaseBonus = { phase_water = 2 } },
    { id = "wpn_thunder_hammer", name = "奔雷锤", desc = "引天雷之力",   slot = "weapon", icon = "Textures/Icons/equip_weapon.png", levelReq = 35, element = "GOLD",  baseStats = { attack = 65, magicAtk = 10, speed = -2 } },
    { id = "wpn_wind_fan", name = "御风扇",     desc = "风灵之羽所制",   slot = "weapon", icon = "Textures/Icons/equip_weapon.png", levelReq = 30, element = "WOOD",  baseStats = { magicAtk = 35, speed = 15 }, phaseBonus = { allPhase = 2, speed = 5 } },
    { id = "wpn_earth_sword", name = "裂地剑",  desc = "地脉玄铁所铸",   slot = "weapon", icon = "Textures/Icons/equip_weapon.png", levelReq = 40, element = "EARTH", baseStats = { attack = 80, defense = 15 } },
    { id = "wpn_spirit_sword", name = "灵风剑",  desc = "风灵附体之剑",   slot = "weapon", icon = "Textures/Icons/equip_weapon.png", levelReq = 50, baseStats = { attack = 100, speed = 10 }, phaseBonus = { allPhase = 3, criticalRate = 5 } },
    { id = "wpn_dao_sword", name = "天罡剑",    desc = "天罡正气所化",   slot = "weapon", icon = "Textures/Icons/equip_weapon.png", levelReq = 60, baseStats = { attack = 140, magicAtk = 50 }, phaseBonus = { allPhase = 3, criticalRate = 8, comboRate = 5 } },
    { id = "wpn_tai_ji", name = "太极剑",       desc = "太极两仪之剑",   slot = "weapon", icon = "Textures/Icons/equip_weapon.png", levelReq = 80, baseStats = { attack = 220, magicAtk = 150 }, phaseBonus = { allPhase = 5, criticalRate = 12, comboRate = 8 }, element = "GOLD" },

    -- ====== 头盔（防御/气血/属性/抗异常） ======
    { id = "helm_cloth", name = "布帽",       desc = "普通布帽", slot = "helmet", icon = "Textures/Icons/equip_helmet.png", levelReq = 1,  baseStats = { defense = 3, maxHp = 20 } },
    { id = "helm_iron", name = "玄铁盔",     desc = "玄铁所铸", slot = "helmet", icon = "Textures/Icons/equip_helmet.png", levelReq = 15, baseStats = { defense = 10, maxHp = 80 }, phaseBonus = { allResistAbnormal = 3 } },
    { id = "helm_spirit", name = "灵韵冠",   desc = "灵玉镶嵌", slot = "helmet", icon = "Textures/Icons/equip_helmet.png", levelReq = 30, baseStats = { defense = 18, maxHp = 200, magicAtk = 8 } },
    { id = "helm_sky", name = "天罡冠",     desc = "天罡套装部件", slot = "helmet", icon = "Textures/Icons/equip_helmet.png", levelReq = 60, baseStats = { defense = 40, maxHp = 600 }, phaseBonus = { allAttr = 5, allResistAbnormal = 8 }, suit = "wu_xing" },

    -- ====== 衣服（防御/气血/抗性/抗异常） ======
    { id = "armor_cloth", name = "布衣",     desc = "简陋布衣", slot = "armor", icon = "Textures/Icons/equip_armor.png", levelReq = 1,  baseStats = { defense = 5, maxHp = 30 } },
    { id = "armor_leather", name = "皮甲",   desc = "兽皮制成", slot = "armor", icon = "Textures/Icons/equip_armor.png", levelReq = 12, baseStats = { defense = 14, maxHp = 100, speed = 1 } },
    { id = "armor_dao_robe", name = "道袍",  desc = "修道法袍", slot = "armor", icon = "Textures/Icons/equip_armor.png", levelReq = 25, baseStats = { defense = 20, maxHp = 250, magicDef = 20 }, phaseBonus = { allResist = 5 } },
    { id = "armor_sky", name = "天罡甲",    desc = "天罡套装部件", slot = "armor", icon = "Textures/Icons/equip_armor.png", levelReq = 60, baseStats = { defense = 55, maxHp = 800 }, phaseBonus = { allResist = 8, allResistAbnormal = 5 }, suit = "wu_xing" },

    -- ====== 腰带（气血/防御/闪避/抗异常） ======
    { id = "waist_cloth", name = "布带",     desc = "普通腰带", slot = "waist", icon = "Textures/Icons/equip_waist.png", levelReq = 1,  baseStats = { maxHp = 30, defense = 2 } },
    { id = "waist_leather", name = "兽皮带", desc = "兽皮腰带", slot = "waist", icon = "Textures/Icons/equip_waist.png", levelReq = 15, baseStats = { maxHp = 120, defense = 6, dodgeRate = 1 } },
    { id = "waist_spirit", name = "灵犀带",  desc = "灵玉腰带", slot = "waist", icon = "Textures/Icons/equip_waist.png", levelReq = 30, baseStats = { maxHp = 300, defense = 12 }, phaseBonus = { allResistAbnormal = 5 } },
    { id = "waist_sky", name = "天罡带",    desc = "天罡套装部件", slot = "waist", icon = "Textures/Icons/equip_waist.png", levelReq = 60, baseStats = { maxHp = 700, defense = 28, dodgeRate = 3 }, suit = "wu_xing" },

    -- ====== 鞋子（速度/防御/闪避） ======
    { id = "shoes_cloth", name = "布鞋",     desc = "轻便布鞋", slot = "shoes", icon = "Textures/Icons/equip_shoes.png", levelReq = 1,  baseStats = { speed = 3, defense = 2 } },
    { id = "shoes_leather", name = "皮靴",   desc = "兽皮靴子", slot = "shoes", icon = "Textures/Icons/equip_shoes.png", levelReq = 12, baseStats = { speed = 8, defense = 5, dodgeRate = 1 } },
    { id = "shoes_cloud", name = "踏云靴",   desc = "轻灵如云", slot = "shoes", icon = "Textures/Icons/equip_shoes.png", levelReq = 25, baseStats = { speed = 18, defense = 8, agility = 3 } },
    { id = "shoes_sky", name = "天罡靴",    desc = "天罡套装部件", slot = "shoes", icon = "Textures/Icons/equip_shoes.png", levelReq = 60, baseStats = { speed = 40, defense = 20, dodgeRate = 5 }, suit = "wu_xing" },

    -- ====== 项链（法力/相性/抗异常/技能） ======
    { id = "neck_jade", name = "玉佩",       desc = "温润玉佩", slot = "necklace", icon = "Textures/Icons/equip_necklace.png", levelReq = 5,  baseStats = { maxMp = 50, magicDef = 5 } },
    { id = "neck_spirit", name = "灵蕴链",   desc = "灵玉项链", slot = "necklace", icon = "Textures/Icons/equip_necklace.png", levelReq = 25, baseStats = { maxMp = 150, magicDef = 15 }, phaseBonus = { allPhase = 2, skillLevel = 1 } },
    { id = "neck_power", name = "玄天链",    desc = "玄铁项链", slot = "necklace", icon = "Textures/Icons/equip_necklace.png", levelReq = 40, baseStats = { maxMp = 300, magicDef = 25 }, phaseBonus = { allPhase = 3, allResistAbnormal = 8, skillLevel = 1 } },

    -- ====== 玉佩（气血/相性/抗异常/体质） ======
    { id = "jade_simple", name = "玉环",     desc = "朴素玉环", slot = "jade_pendant", icon = "Textures/Icons/equip_jade.png", levelReq = 5,  baseStats = { maxHp = 80, defense = 3 } },
    { id = "jade_spirit", name = "灵玉佩",   desc = "通灵玉佩", slot = "jade_pendant", icon = "Textures/Icons/equip_jade.png", levelReq = 25, baseStats = { maxHp = 250, defense = 8 }, phaseBonus = { allPhase = 2, vitality = 5 } },
    { id = "jade_ancient", name = "古玉",    desc = "上古玉佩", slot = "jade_pendant", icon = "Textures/Icons/equip_jade.png", levelReq = 45, baseStats = { maxHp = 500, defense = 15 }, phaseBonus = { allPhase = 3, vitality = 8, allResistAbnormal = 5 } },

    -- ====== 手镯（伤害/相性/忽视/必杀） ======
    { id = "brace_wood", name = "木镯",      desc = "百年灵木", slot = "bracelet", icon = "Textures/Icons/equip_bracelet.png", levelReq = 5,  baseStats = { attack = 5, magicAtk = 5 } },
    { id = "brace_jade", name = "灵玉镯",    desc = "灵玉手镯", slot = "bracelet", icon = "Textures/Icons/equip_bracelet.png", levelReq = 25, baseStats = { attack = 15, magicAtk = 15 }, phaseBonus = { allPhase = 2 } },
    { id = "brace_power", name = "龙鳞镯",   desc = "龙鳞所制", slot = "bracelet", icon = "Textures/Icons/equip_bracelet.png", levelReq = 45, baseStats = { attack = 35, magicAtk = 35 }, phaseBonus = { allPhase = 3, criticalRate = 5, ignoreResistAll = 3 } },

    -- ====== 白色装备基底（用于重组） ======
    { id = "base_weapon", name = "白板武器", desc = "未加工的武器胚子", slot = "weapon", icon = "Textures/Icons/equip_weapon.png", levelReq = 1, baseStats = { attack = 1 } },
    { id = "base_helmet", name = "白板头盔", desc = "未加工的头盔胚子", slot = "helmet", icon = "Textures/Icons/equip_helmet.png", levelReq = 1, baseStats = { defense = 1 } },
    { id = "base_armor", name = "白板衣服", desc = "未加工的衣服胚子", slot = "armor", icon = "Textures/Icons/equip_armor.png", levelReq = 1, baseStats = { defense = 1 } },
    { id = "base_waist", name = "白板腰带", desc = "未加工的腰带胚子", slot = "waist", icon = "Textures/Icons/equip_waist.png", levelReq = 1, baseStats = { maxHp = 10 } },
    { id = "base_shoes", name = "白板鞋子", desc = "未加工的鞋子胚子", slot = "shoes", icon = "Textures/Icons/equip_shoes.png", levelReq = 1, baseStats = { speed = 1 } },
    { id = "base_necklace", name = "白板项链", desc = "未加工的项链胚子", slot = "necklace", icon = "Textures/Icons/equip_necklace.png", levelReq = 1, baseStats = { maxMp = 10 } },
    { id = "base_jade_pendant", name = "白板玉佩", desc = "未加工的玉佩胚子", slot = "jade_pendant", icon = "Textures/Icons/equip_jade.png", levelReq = 1, baseStats = { maxHp = 10 } },
    { id = "base_bracelet", name = "白板手镯", desc = "未加工的手镯胚子", slot = "bracelet", icon = "Textures/Icons/equip_bracelet.png", levelReq = 1, baseStats = { attack = 1 } },
}

-- ============================================================================
-- 随机词条池（问道风格：相性/必杀/连击/忽视/抗性）
-- ============================================================================
local BonusPool = {
    { stat = "attack",       min = 3,    max = 25,  weight = 100 },
    { stat = "defense",      min = 2,    max = 15,  weight = 100 },
    { stat = "magicAtk",     min = 3,    max = 25,  weight = 100 },
    { stat = "maxHp",        min = 30,   max = 200, weight = 100 },
    { stat = "maxMp",        min = 15,   max = 100, weight = 80  },
    { stat = "speed",        min = 1,    max = 8,   weight = 80  },
    { stat = "allAttr",      min = 1,    max = 5,   weight = 60  },
    { stat = "strength",     min = 1,    max = 5,   weight = 70  },
    { stat = "intelligence", min = 1,    max = 5,   weight = 70  },
    { stat = "vitality",     min = 1,    max = 5,   weight = 70  },
    { stat = "agility",      min = 1,    max = 5,   weight = 70  },
    -- 相性（稀有）
    { stat = "allPhase",      min = 1,   max = 3,   weight = 20  },
    { stat = "phase_gold",    min = 1,   max = 5,   weight = 15  },
    { stat = "phase_wood",    min = 1,   max = 5,   weight = 15  },
    { stat = "phase_water",   min = 1,   max = 5,   weight = 15  },
    { stat = "phase_fire",    min = 1,   max = 5,   weight = 15  },
    { stat = "phase_earth",   min = 1,   max = 5,   weight = 15  },
    -- 必杀/连击（稀有）
    { stat = "criticalRate",  min = 1,   max = 5,   weight = 15  },
    { stat = "comboRate",     min = 1,   max = 5,   weight = 15  },
    -- 忽视抗性（稀有）
    { stat = "ignoreResistAll", min = 1, max = 5,   weight = 10  },
    -- 抗性
    { stat = "allResist",      min = 1,  max = 5,   weight = 30  },
    { stat = "allResistAbnormal", min = 1, max = 5, weight = 25  },
    { stat = "dodgeRate",      min = 1,  max = 3,   weight = 20  },
}

-- ============================================================================
-- 消耗品模板
-- ============================================================================
M.Consumables = {
    -- HP恢复类
    { id = "hp_potion_s",  name = "小还魂丹", desc = "恢复200点生命值", type = M.Type.CONSUMABLE, icon = "Textures/Icons/potion_hp.png", quality = 1, stackMax = 99, buyPrice = 50, sellPrice = 20,  effect = { hp = 200, battleUse = true }, levelReq = 1 },
    { id = "hp_potion_m",  name = "中还魂丹", desc = "恢复500点生命值", type = M.Type.CONSUMABLE, icon = "Textures/Icons/potion_hp.png", quality = 2, stackMax = 99, buyPrice = 150, sellPrice = 60, effect = { hp = 500, battleUse = true }, levelReq = 15 },
    { id = "hp_potion_l",  name = "大还魂丹", desc = "恢复1200点生命值", type = M.Type.CONSUMABLE, icon = "Textures/Icons/potion_hp.png", quality = 3, stackMax = 99, buyPrice = 400, sellPrice = 160, effect = { hp = 1200, battleUse = true }, levelReq = 35 },
    -- MP恢复类
    { id = "mp_potion_s",  name = "小回灵丹", desc = "恢复100点法力值", type = M.Type.CONSUMABLE, icon = "Textures/Icons/potion_mp.png", quality = 1, stackMax = 99, buyPrice = 60, sellPrice = 24,  effect = { mp = 100, battleUse = true }, levelReq = 1 },
    { id = "mp_potion_m",  name = "中回灵丹", desc = "恢复300点法力值", type = M.Type.CONSUMABLE, icon = "Textures/Icons/potion_mp.png", quality = 2, stackMax = 99, buyPrice = 200, sellPrice = 80, effect = { mp = 300, battleUse = true }, levelReq = 15 },
    -- 经验类
    { id = "exp_pill",     name = "聚灵丹",   desc = "角色获得500点经验值", type = M.Type.CONSUMABLE, icon = "Textures/Icons/pill_exp.png", quality = 3, stackMax = 99, buyPrice = 500, sellPrice = 200, effect = { exp = 500 }, levelReq = 1 },
    -- 宠物经验丹
    { id = "pet_exp_pill_s", name = "灵兽丹",  desc = "出战宠物获得300点经验", type = M.Type.CONSUMABLE, icon = "Textures/Icons/pill_exp.png", quality = 2, stackMax = 99, buyPrice = 300, sellPrice = 120, effect = { petExp = 300 }, levelReq = 10 },
    { id = "pet_exp_pill_m", name = "仙兽丹",  desc = "出战宠物获得800点经验", type = M.Type.CONSUMABLE, icon = "Textures/Icons/pill_exp.png", quality = 3, stackMax = 99, buyPrice = 800, sellPrice = 320, effect = { petExp = 800 }, levelReq = 30 },
    -- 宠物寿命丹
    { id = "pet_life_pill",  name = "长生丹",  desc = "出战宠物恢复500点寿命", type = M.Type.CONSUMABLE, icon = "Textures/Icons/pill_life.png", quality = 2, stackMax = 99, buyPrice = 200, sellPrice = 80, effect = { petLifespan = 500 }, levelReq = 1 },
    -- 归元露（宠物洗练）
    { id = "guiyuan_pill",   name = "归元露",  desc = "宠物洗练，随机重置资质", type = M.Type.CONSUMABLE, icon = "Textures/Icons/pill_wash.png", quality = 3, stackMax = 99, buyPrice = 1000, sellPrice = 400, effect = { petWash = true }, levelReq = 1 },
    { id = "super_guiyuan_pill", name = "超级归元露", desc = "宠物洗练，资质重置到最大范围", type = M.Type.CONSUMABLE, icon = "Textures/Icons/pill_wash.png", quality = 4, stackMax = 99, buyPrice = 5000, sellPrice = 2000, effect = { petWashSuper = true }, levelReq = 20 },
    -- 复活类（战斗中复活阵亡队友）
    { id = "revive_pill",    name = "九转还魂丹", desc = "战斗中复活阵亡队友，恢复30%生命", type = M.Type.CONSUMABLE, icon = "Textures/Icons/potion_revive_gold.png", quality = 3, stackMax = 20, buyPrice = 500, sellPrice = 200, effect = { revive = true, reviveRate = 0.3, battleUse = true }, levelReq = 5 },
    { id = "revive_pill_super", name = "天罡还魂丹", desc = "战斗中复活阵亡队友，恢复70%生命", type = M.Type.CONSUMABLE, icon = "Textures/Icons/potion_revive_gold.png", quality = 4, stackMax = 10, buyPrice = 2000, sellPrice = 800, effect = { revive = true, reviveRate = 0.7, battleUse = true }, levelReq = 25 },
    -- 捕捉网（战斗中捕捉怪物）
    { id = "capture_net",    name = "捕兽网",  desc = "在战斗中使用，大幅提高捕捉成功率", type = M.Type.CONSUMABLE, icon = "Textures/Icons/item_capture_net.png", quality = 2, stackMax = 99, buyPrice = 500, sellPrice = 200, effect = { capture = true, captureRate = 0.50, battleUse = true }, levelReq = 1 },
    { id = "capture_net_super", name = "高级捕兽网", desc = "在战斗中使用，极大提高捕捉成功率", type = M.Type.CONSUMABLE, icon = "Textures/Icons/item_capture_net.png", quality = 3, stackMax = 99, buyPrice = 2000, sellPrice = 800, effect = { capture = true, captureRate = 0.75, battleUse = true }, levelReq = 15 },
}

-- ============================================================================
-- 材料模板（含炼化材料）
-- ============================================================================
M.Materials = {
    { id = "iron_ore",     name = "玄铁石",   desc = "锻造装备的基础材料",    type = M.Type.MATERIAL, icon = "Textures/Icons/mat_iron.png",   quality = 1, stackMax = 999, buyPrice = 10,  sellPrice = 4  },
    { id = "spirit_stone", name = "灵石",     desc = "蕴涵灵气的石头",        type = M.Type.MATERIAL, icon = "Textures/Icons/mat_spirit.png", quality = 2, stackMax = 999, buyPrice = 50,  sellPrice = 20 },
    { id = "beast_leather", name = "兽皮",    desc = "凶兽的皮革",            type = M.Type.MATERIAL, icon = "Textures/Icons/mat_leather.png",   quality = 1, stackMax = 999, buyPrice = 15,  sellPrice = 6  },
    { id = "demon_core",   name = "妖核",     desc = "妖兽核心，珍贵材料",    type = M.Type.MATERIAL, icon = "Textures/Icons/mat_core.png",    quality = 3, stackMax = 99,  buyPrice = 300, sellPrice = 120 },
    -- 炼化材料
    { id = "pink_crystal", name = "粉水晶", desc = "将蓝装炼化为粉装",   type = M.Type.MATERIAL, icon = "Textures/Icons/mat_pink_crystal.png",    quality = 3, stackMax = 99,  buyPrice = 5000,  sellPrice = 2000 },
    { id = "gold_crystal", name = "黄水晶",   desc = "将粉装炼化为金装",     type = M.Type.MATERIAL, icon = "Textures/Icons/mat_gold_crystal.png",  quality = 4, stackMax = 99,  buyPrice = 10000, sellPrice = 4000 },
    { id = "green_crystal", name = "超级绿水晶", desc = "将金装炼化为绿装（套装）", type = M.Type.MATERIAL, icon = "Textures/Icons/mat_green_crystal.png", quality = 4, stackMax = 99,  buyPrice = 20000, sellPrice = 8000 },
    -- 强化附加属性
    { id = "super_saint_crystal", name = "超级圣水晶", desc = "强化60级以上装备附加属性数值，失败黑水晶不消失", type = M.Type.MATERIAL, icon = "Textures/Icons/mat_saint_crystal.png", quality = 4, stackMax = 99, buyPrice = 15000, sellPrice = 6000 },
    { id = "saint_crystal", name = "圣水晶", desc = "强化60级以下装备附加属性数值", type = M.Type.MATERIAL, icon = "Textures/Icons/mat_saint_crystal.png", quality = 3, stackMax = 99, buyPrice = 5000, sellPrice = 2000 },
    -- 共鸣材料
    { id = "resonance_stone", name = "共鸣石", desc = "激活套装共鸣属性", type = M.Type.MATERIAL, icon = "Textures/Icons/mat_resonance.png", quality = 4, stackMax = 99, buyPrice = 30000, sellPrice = 12000 },
    -- 拆分/重组材料
    { id = "black_crystal_super", name = "超级黑水晶", desc = "拆分60级以上装备属性，可拆出蓝/粉/金装备的附加属性", type = M.Type.MATERIAL, icon = "Textures/Icons/item_stone.png", quality = 3, stackMax = 99, buyPrice = 8000, sellPrice = 3000 },
    { id = "chaos_jade", name = "混沌玉", desc = "拆分装备时使用，保证100%成功", type = M.Type.MATERIAL, icon = "Textures/Icons/item_jade.png", quality = 4, stackMax = 99, buyPrice = 50000, sellPrice = 20000 },
    { id = "black_crystal", name = "黑水晶", desc = "拆分60级以下装备属性，可拆出蓝/粉/金装备的附加属性", type = M.Type.MATERIAL, icon = "Textures/Icons/item_stone.png", quality = 2, stackMax = 99, buyPrice = 4000, sellPrice = 1500 },
    -- 改造保护
    { id = "item_talisman", name = "保护符", desc = "改造装备时使用，失败不降级", type = M.Type.MATERIAL, icon = "Textures/Icons/item_talisman.png", quality = 3, stackMax = 99, buyPrice = 20000, sellPrice = 8000 },
    -- 改造道具（武器用超级灵石，防具用超级晶石）
    { id = "super_ling_shi", name = "超级灵石", desc = "改造武器专用，可提升武器伤害", type = M.Type.MATERIAL, icon = "Textures/Icons/mat_ling_shi.png", quality = 3, stackMax = 999, buyPrice = 398, sellPrice = 160 },
    { id = "super_jing_shi", name = "超级晶石", desc = "改造防具专用，可提升防具防御", type = M.Type.MATERIAL, icon = "Textures/Icons/mat_jing_shi.png", quality = 3, stackMax = 999, buyPrice = 108, sellPrice = 40 },
    -- 炼化用金色粉材
    { id = "gold_dust",      name = "金色粉材",       desc = "炼化粉装/金装/绿装必需材料", type = M.Type.MATERIAL, icon = "Textures/Icons/mat_gold_dust.png",   quality = 3, stackMax = 999, buyPrice = 5000,  sellPrice = 2000 },
    { id = "gold_dust_high", name = "高级金色粉材",   desc = "炼化高等级粉装/金装/绿装必需材料", type = M.Type.MATERIAL, icon = "Textures/Icons/mat_gold_dust.png",  quality = 4, stackMax = 999, buyPrice = 20000, sellPrice = 8000 },
    { id = "material_box",   name = "材料箱",         desc = "开启后获得金色粉材，方便批量存储", type = M.Type.MATERIAL, icon = "Textures/Icons/mat_box.png",          quality = 3, stackMax = 999, buyPrice = 10000, sellPrice = 4000 },
    { id = "tianhuan_stone", name = "天换石",         desc = "属性转换用，可转换装备附加属性类型", type = M.Type.MATERIAL, icon = "Textures/Icons/mat_tianhuan.png",    quality = 4, stackMax = 99,  buyPrice = 30000, sellPrice = 12000 },
    { id = "mat_nvwa",      name = "女娲石",         desc = "首饰合成必需材料，蕴含女娲神力",   type = M.Type.MATERIAL, icon = "Textures/Icons/mat_nvwa.png",       quality = 4, stackMax = 99,  buyPrice = 50000, sellPrice = 20000 },
}

-- ============================================================================
-- 金色粉材辅助函数
-- ============================================================================

-- 根据装备等级返回需要的金色粉材等级
function M.GetGoldDustLevel(equipLevel)
    if equipLevel <= 30 then
        return "gold_dust"
    elseif equipLevel <= 60 then
        return "gold_dust"
    elseif equipLevel <= 80 then
        return "gold_dust_high"
    else
        return "gold_dust_high"
    end
end

-- 判断是否金色粉材
function M.IsGoldDust(itemId)
    return itemId == "gold_dust" or itemId == "gold_dust_high"
end

-- 根据品质返回炼化需要的金色粉材数量（粉→金→绿依次递进）
function M.GetGoldDustCount(quality)
    if quality == 3 then
        -- 蓝→粉：需要 1 个粉水晶 + 若干粉材
        return 1
    elseif quality == 4 then
        -- 粉→金：需要 1 个黄水晶 + 更多粉材
        return 3
    elseif quality == 5 then
        -- 金→绿：需要 1 个绿水晶 + 最多粉材
        return 5
    else
        return 0
    end
end

-- ============================================================================
-- 装备实例化
-- ============================================================================
local instanceCounter_ = 0

function M.CreateEquipInstance(templateId, quality, level)
    local template = nil
    for _, t in ipairs(M.EquipTemplates) do
        if t.id == templateId then template = t; break end
    end
    if not template then return nil end

    quality = quality or 1
    level = level or template.levelReq
    local q = M.GetQuality(quality)
    local levelMult = 1.0 + (level - 1) * 0.04

    local stats = {}
    for k, v in pairs(template.baseStats) do
        if k == "criticalRate" or k == "comboRate" or k == "dodgeRate" then
            stats[k] = v * q.statMult
        else
            stats[k] = math.floor(v * q.statMult * levelMult + 0.5)
        end
    end

        -- 词条属性值上限保护（防止 levelMult * q.statMult 在高级别/高品质时超出合理范围）
    local STAT_ABSOLUTE_CAPS = {
        attack      = 200,
        defense     = 120,
        magicAtk    = 200,
        maxHp       = 1500,
        maxMp       = 750,
        speed       = 60,
        allAttr     = 15,
        strength     = 15,
        intelligence = 15,
        vitality     = 15,
        endurance    = 15,
        agility      = 15,
        allPhase      = 5,
        phase_gold    = 5,
        phase_wood    = 5,
        phase_water   = 5,
        phase_fire    = 5,
        phase_earth   = 5,
        criticalRate    = 30,
        comboRate       = 30,
        dodgeRate       = 20,
        allResist      = 20,
        allResistAbnormal = 20,
        ignoreResistAll = 15,
    }
    -- 品质附加词条（白0/蓝2/粉3/金4/绿5）
    local bonusCount = q.attrCount
    local bonusStats = {}
    local usedStats = {}
    for _ = 1, bonusCount do
        local attempts = 0
        local bonus = nil
        repeat
            bonus = BonusPool[math.random(1, #BonusPool)]
            attempts = attempts + 1
        until not usedStats[bonus.stat] or attempts > 30
        if bonus and not usedStats[bonus.stat] then
            usedStats[bonus.stat] = true
            local val = bonus.min + math.random() * (bonus.max - bonus.min)
            if bonus.stat == "criticalRate" or bonus.stat == "comboRate" or bonus.stat == "dodgeRate" or bonus.stat == "allResistAbnormal" or bonus.stat == "allResist" then
                val = math.floor(val * 10 + 0.5) / 10
            elseif bonus.stat == "ignoreResistAll" then
                val = math.floor(val * 10 + 0.5) / 10
            else
                val = math.floor(val * levelMult * q.statMult + 0.5)
            end
            -- 应用绝对值上限保护
            local cap = STAT_ABSOLUTE_CAPS[bonus.stat]
            if cap and val > cap then
                val = cap
            end
            -- 确保最低至少为1（有意义的词条值）
            if val < 1 then val = 1 end
            table.insert(bonusStats, { stat = bonus.stat, value = val, enhancedLevel = 0, maxValue = val * 1.5 })
        end
    end

    instanceCounter_ = instanceCounter_ + 1
    local phaseBonus = {}
    if template.phaseBonus then
        for k, v in pairs(template.phaseBonus) do
            phaseBonus[k] = v
        end
    end

    return {
        uid          = "eq_" .. instanceCounter_ .. "_" .. os.clock(),
        templateId   = templateId,
        name         = template.name,
        desc         = template.desc,
        slot         = template.slot,
        icon         = template.icon,
        type         = M.Type.EQUIP,
        quality      = quality,
        level        = level,
        levelReq     = template.levelReq,
        element      = template.element,
        stats        = stats,
        bonusStats   = bonusStats,
        phaseBonus   = phaseBonus,
        suit         = template.suit,
        refine       = 0,
        refineAttrBonus = 0,
        sellPrice    = math.floor(50 * quality * levelMult),
        isBound      = false,
    }
end

function M.GetEquipTotalStats(equip)
    local total = {}
    for k, v in pairs(equip.stats or {}) do
        total[k] = (total[k] or 0) + v
    end
    for _, b in ipairs(equip.bonusStats or {}) do
        total[b.stat] = (total[b.stat] or 0) + b.value
    end
    return total
end

-- ============================================================================
-- 计算装备改造（强化）加成
-- ============================================================================
function M.GetEquipRefineBonus(equip)
    local refineLevel = equip.refine or 0
    if refineLevel <= 0 then return {} end
    local bonus = {}
    local mult = 1 + refineLevel * 0.1
    local slot = equip.slot
    if slot == "weapon" then
        bonus.attack = math.floor(20 * mult)
        bonus.allPhase = math.floor(refineLevel / 3)
        bonus.criticalRate = math.floor(refineLevel / 2)
    elseif slot == "helmet" or slot == "armor" or slot == "waist" or slot == "shoes" then
        bonus.defense = math.floor(15 * mult)
        bonus.maxHp = math.floor(200 * mult)
        bonus.allAttr = math.floor(refineLevel / 4)
    elseif slot == "necklace" or slot == "jade_pendant" or slot == "bracelet" then
        bonus.maxHp = math.floor(100 * mult)
        bonus.maxMp = math.floor(80 * mult)
        bonus.allPhase = math.floor(refineLevel / 4)
    end
    return bonus
end

-- ============================================================================
-- Phase Bonus 展开辅助（处理 allPhase / allAttr 展开）
-- ============================================================================

--- 展开 allPhase/allAttr 为具体属性
--- 输入: { allPhase = 3, phase_fire = 2 }  → 输出: { phase_gold=3, phase_wood=3, phase_water=3, phase_fire=5, phase_earth=3 }
--- 输入: { allAttr = 5, vitality = 3 } → 输出: { strength=5, intelligence=5, vitality=8, endurance=5, agility=5 }
function M.ExpandPhaseBonus(phaseBonus)
    if not phaseBonus or next(phaseBonus) == nil then return {} end
    local result = {}
    for k, v in pairs(phaseBonus) do
        if k == "allPhase" then
            for _, phase in ipairs({"phase_gold", "phase_wood", "phase_water", "phase_fire", "phase_earth"}) do
                result[phase] = (result[phase] or 0) + v
            end
        elseif k == "allAttr" then
            for _, attr in ipairs({"strength", "intelligence", "vitality", "endurance", "agility"}) do
                result[attr] = (result[attr] or 0) + v
            end
        else
            result[k] = (result[k] or 0) + v
        end
    end
    return result
end

--- 将展开后的相性/属性加成表转换为战斗属性加成
--- 相性乘数与 PlayerData.RecalcCombat 中 phaseAllocated 的乘数一致
--- 属性点乘数与 PlayerData.CreateNew / RecalcCombat 的公式一致
function M.PhaseBonusToCombatBonus(expanded)
    if not expanded or next(expanded) == nil then return {} end
    local combat = {}
    -- 相性 → 战斗属性
    combat.magicAtk = (expanded.phase_gold or 0) * 5
    combat.maxHp    = (expanded.phase_wood or 0) * 20
    combat.defense  = (expanded.phase_water or 0) * 3
    combat.speed    = (expanded.phase_fire or 0) * 2
    combat.attack   = (expanded.phase_earth or 0) * 5
    -- 属性点 → 战斗属性（与 RecalcCombat 公式一致）
    combat.attack   = (combat.attack or 0) + (expanded.strength or 0) * 3
    combat.magicAtk = (combat.magicAtk or 0) + (expanded.intelligence or 0) * 3
    combat.maxHp    = (combat.maxHp or 0) + (expanded.vitality or 0) * 8 + (expanded.endurance or 0) * 4
    combat.maxMp    = (combat.maxMp or 0) + (expanded.intelligence or 0) * 6 + (expanded.vitality or 0) * 2
    combat.defense  = (combat.defense or 0) + (expanded.endurance or 0) * 2 + (expanded.vitality or 0) * 1
    combat.speed    = (combat.speed or 0) + (expanded.agility or 0) * 2
    combat.magicDef = (combat.magicDef or 0) + (expanded.intelligence or 0) * 1 + (expanded.endurance or 0) * 2
    return combat
end

local ResistList = {"resist_frozen", "resist_poison", "resist_confuse", "resist_sleep", "resist_forget"}

--- 统一展开并转换任意 stat 表（处理 allPhase/allAttr/allResist/allResistAbnormal 展开并转为战斗属性）
--- 输入: { allPhase = 3, phase_fire = 2, attack = 10, allResistAbnormal = 5 }
--- 输出: { attack=10, magicAtk=15, maxHp=60, defense=9, speed=4, resist_frozen=5, resist_poison=5, ... }
function M.ExpandAndConvertStats(rawStats)
    if not rawStats or next(rawStats) == nil then return {} end
    -- step1: 展开 allPhase/allAttr (输出相性/属性名)
    local expanded = M.ExpandPhaseBonus(rawStats)
    -- step2: 转换相性/属性 为 战斗属性
    local combat = M.PhaseBonusToCombatBonus(expanded)
    -- step3: 展开 allResist / allResistAbnormal (它们原本就在 rawStats 中, 不在 expanded 里)
    for k, v in pairs(rawStats) do
        if k == "allResist" then
            for _, r in ipairs({"resist_frozen", "resist_poison", "resist_confuse", "resist_sleep", "resist_forget"}) do
                combat[r] = (combat[r] or 0) + v
            end
        elseif k == "allResistAbnormal" then
            for _, r in ipairs({"resist_frozen", "resist_poison", "resist_confuse", "resist_sleep", "resist_forget"}) do
                combat[r] = (combat[r] or 0) + v
            end
        end
    end
    -- step4: 将 rawStats 中的普通属性直接合并 (排除已展开的特殊 key, 排除相性与属性名自身, 排除抗性展开名)
    local skipKeys = {"allPhase", "allAttr", "allResist", "allResistAbnormal"}
    local resistCheck = {resist_frozen=true, resist_poison=true, resist_confuse=true, resist_sleep=true, resist_forget=true}
    for k, v in pairs(rawStats) do
        local isSkip = false
        for _, s in ipairs(skipKeys) do if k == s then isSkip = true; break end end
        if not isSkip and not resistCheck[k] then
            combat[k] = (combat[k] or 0) + v
        end
    end
    return combat
end

-- ============================================================================
-- 消耗品/材料/模板查找
-- ============================================================================
function M.GetConsumableTemplate(itemId)
    for _, c in ipairs(M.Consumables) do
        if c.id == itemId then return c end
    end
    return nil
end

function M.GetMaterialTemplate(itemId)
    for _, m in ipairs(M.Materials) do
        if m.id == itemId then return m end
    end
    return nil
end

function M.GetEquipTemplate(templateId)
    for _, t in ipairs(M.EquipTemplates) do
        if t.id == templateId then return t end
    end
    return nil
end

-- ShopData id → ItemData id 映射（商店和背包使用不同 id 体系）
local ShopToItemIdMap = {
    potion_hp_s  = "hp_potion_s",
    potion_hp_m  = "hp_potion_m",
    potion_hp_l  = "hp_potion_l",
    potion_mp_s  = "mp_potion_s",
    potion_mp_m  = "mp_potion_m",
    potion_revive = "revive_pill",
    material_iron   = "iron_ore",
    material_spirit = "spirit_stone",
}

-- 任务奖励 id → ItemData id 映射
local QuestRewardToItemIdMap = {
    potion_hp_s   = "hp_potion_s",
    potion_mp_s   = "mp_potion_s",
    seal_pot      = "capture_net",
    pill_exp      = "exp_pill",
    mat_iron      = "iron_ore",
    mat_spirit    = "spirit_stone",
    mat_core      = "demon_core",
    mat_essence   = "gold_dust",
    -- 通用装备 → 具体模板（新手阶段）
    equip_weapon_common  = "wpn_iron_sword",
    equip_armor_common   = "armor_cloth",
    equip_weapon_epic    = "wpn_spirit_sword",
    equip_armor_epic     = "armor_leather",
    equip_helmet_epic    = "helm_iron",
    equip_ring_epic      = "brace_jade",
    -- daily_* 和 side_* 是任务标记/日常标记，不是实际道具，用 nil 跳过
}

function M.GetItemTemplate(itemId)
    local tmpl = M.GetConsumableTemplate(itemId) or M.GetMaterialTemplate(itemId) or M.GetEquipTemplate(itemId)
    -- 如果直接查不到，尝试 ShopData id → ItemData id 映射
    if not tmpl and itemId and ShopToItemIdMap[itemId] then
        tmpl = M.GetConsumableTemplate(ShopToItemIdMap[itemId])
    end
    -- 再尝试 QuestReward id → ItemData id 映射
    if not tmpl and itemId and QuestRewardToItemIdMap[itemId] then
        local mapped = QuestRewardToItemIdMap[itemId]
        tmpl = M.GetConsumableTemplate(mapped) or M.GetMaterialTemplate(mapped) or M.GetEquipTemplate(mapped)
    end
    return tmpl
end

-- ShopData 名称 → ItemData 名称映射
local ShopToItemNameMap = {
    ["小回血丹"] = "小还魂丹",
    ["中回血丹"] = "中还魂丹",
    ["大回血丹"] = "大还魂丹",
    ["小回蓝丹"] = "小回灵丹",
    ["中回蓝丹"] = "中回灵丹",
    ["还魂丹"]   = "九转还魂丹",
}

function M.GetItemTemplateByName(name)
    if not name then return nil end
    for _, c in ipairs(M.Consumables) do
        if c.name == name then return c end
    end
    for _, m in ipairs(M.Materials) do
        if m.name == name then return m end
    end
    for _, t in ipairs(M.EquipTemplates) do
        if t.name == name then return t end
    end
    -- 尝试 ShopData 名称 → ItemData 名称映射
    local mappedName = ShopToItemNameMap[name]
    if mappedName then
        for _, c in ipairs(M.Consumables) do
            if c.name == mappedName then return c end
        end
    end
    return nil
end

-- ============================================================================
-- 生成战利品
-- ============================================================================
function M.GenerateLoot(drops, monsterLevel)
    local loot = {}
    if not drops then return loot end
    for _, drop in ipairs(drops) do
        if math.random() <= (drop.rate or 0.5) then
            local qty = drop.qty or 1
            local equipTpl = M.GetEquipTemplate(drop.id)
            if equipTpl then
                local qualityRoll = math.random()
                local quality = 1
                if qualityRoll > 0.97 then quality = 5
                elseif qualityRoll > 0.90 then quality = 4
                elseif qualityRoll > 0.70 then quality = 3
                elseif qualityRoll > 0.40 then quality = 2
                end
                local eq = M.CreateEquipInstance(drop.id, quality, monsterLevel)
                if eq then table.insert(loot, { item = eq, qty = 1 }) end
            else
                local tpl = M.GetItemTemplate(drop.id)
                if tpl then
                    table.insert(loot, {
                        item = { id = tpl.id, name = tpl.name, desc = tpl.desc, icon = tpl.icon, type = tpl.type, quality = tpl.quality or 1, stackMax = tpl.stackMax or 99, sellPrice = tpl.sellPrice or 0, effect = tpl.effect },
                        qty = qty,
                    })
                end
            end
        end
    end
    return loot
end

-- ============================================================================
-- 新手初始装备
-- ============================================================================
function M.GetStarterEquipment()
    local list = {}
    table.insert(list, M.CreateEquipInstance("wpn_wood_sword", 1, 1))
    table.insert(list, M.CreateEquipInstance("helm_cloth", 1, 1))
    table.insert(list, M.CreateEquipInstance("armor_cloth", 1, 1))
    table.insert(list, M.CreateEquipInstance("waist_cloth", 1, 1))
    table.insert(list, M.CreateEquipInstance("shoes_cloth", 1, 1))
    return list
end

--- 浅拷贝 effect 表，避免模板引用被意外修改
local function CopyEffect(eff)
    if not eff then return nil end
    local copy = {}
    for k, v in pairs(eff) do copy[k] = v end
    return copy
end

function M.GetStarterItems()
    local items = {}
    local hpPot = M.GetConsumableTemplate("hp_potion_s")
    local mpPot = M.GetConsumableTemplate("mp_potion_s")
    if hpPot then table.insert(items, { item = { id = hpPot.id, name = hpPot.name, desc = hpPot.desc, icon = hpPot.icon, type = hpPot.type, quality = hpPot.quality, stackMax = hpPot.stackMax, sellPrice = hpPot.sellPrice, effect = CopyEffect(hpPot.effect) }, qty = 10 }) end
    if mpPot then table.insert(items, { item = { id = mpPot.id, name = mpPot.name, desc = mpPot.desc, icon = mpPot.icon, type = mpPot.type, quality = mpPot.quality, stackMax = mpPot.stackMax, sellPrice = mpPot.sellPrice, effect = CopyEffect(mpPot.effect) }, qty = 5 }) end
    return items
end

return M

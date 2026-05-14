-- ============================================================================
-- GameConfig.lua - 问道仙境 全局配置
-- 定义所有颜色、尺寸、游戏常量、资源路径
-- ============================================================================

local M = {}

-- ============================================================================
-- 颜色配置 (RGBA 0-255)
-- ============================================================================
M.Colors = {
    -- 主色调 - 仙侠宣纸风（加深古卷色）
    RICE_PAPER      = {230, 218, 192, 255},   -- 加深宣纸底色
    RICE_PAPER_DARK = {210, 195, 168, 255},   -- 深宣纸
    GOLD_PRIMARY    = {195, 120, 40, 255},     -- 金色主色（加深）
    GOLD_ACCENT     = {180, 148, 70, 255},     -- 金色点缀
    GOLD_LIGHT      = {215, 180, 105, 255},    -- 浅金色
    GOLD_DARK       = {140, 95, 28, 255},      -- 暗金色

    -- 文字颜色（加深增强可读性）
    TEXT_PRIMARY    = {50, 35, 22, 255},        -- 深棕主文字
    TEXT_SECONDARY  = {90, 68, 45, 255},        -- 次要文字
    TEXT_HINT       = {135, 115, 85, 255},      -- 提示文字
    TEXT_WHITE      = {255, 248, 235, 255},     -- #FFF8EB 白色文字
    TEXT_GOLD       = {212, 175, 55, 255},      -- #D4AF37 金色文字

    -- 五行元素色
    ELEMENT_GOLD    = {218, 165, 32, 255},      -- #DAA520 金
    ELEMENT_WOOD    = {34, 139, 34, 255},       -- #228B22 木
    ELEMENT_WATER   = {30, 144, 255, 255},      -- #1E90FF 水
    ELEMENT_FIRE    = {220, 50, 32, 255},       -- #DC3220 火
    ELEMENT_EARTH   = {160, 120, 60, 255},      -- #A0783C 土

    -- 品质颜色
    QUALITY_WHITE   = {200, 200, 200, 255},
    QUALITY_GREEN   = {50, 205, 50, 255},
    QUALITY_BLUE    = {65, 105, 225, 255},
    QUALITY_PURPLE  = {148, 103, 189, 255},
    QUALITY_ORANGE  = {255, 165, 0, 255},
    QUALITY_RED     = {220, 20, 60, 255},

    -- 状态色
    HP_GREEN        = {76, 175, 80, 255},
    HP_RED          = {220, 50, 50, 255},
    MP_BLUE         = {66, 133, 244, 255},
    EXP_YELLOW      = {255, 193, 7, 255},

    -- UI 辅助色
    OVERLAY_BLACK   = {0, 0, 0, 160},
    OVERLAY_DARK    = {0, 0, 0, 200},
    DIVIDER         = {180, 160, 130, 80},
    TRANSPARENT     = {0, 0, 0, 0},
    PANEL_BG        = {60, 40, 25, 220},
    PANEL_HEADER    = {80, 55, 30, 240},
    BTN_NORMAL      = {160, 110, 40, 255},
    BTN_PRESSED     = {130, 85, 25, 255},
    BTN_DISABLED    = {120, 100, 80, 255},
}

-- ============================================================================
-- UI 尺寸配置 (基准像素, 配合 UI.Scale.DEFAULT)
-- ============================================================================
M.Sizes = {
    -- 字体大小（楷体需更大字号才清晰）
    FONT_TITLE      = 26,
    FONT_SUBTITLE   = 21,
    FONT_BODY       = 17,
    FONT_SMALL      = 15,
    FONT_TINY       = 13,
    FONT_HUGE       = 32,

    -- 图标大小
    ICON_SM         = 24,
    ICON_MD         = 36,
    ICON_LG         = 48,
    ICON_XL         = 64,

    -- 间距
    PAD_XS          = 4,
    PAD_SM          = 8,
    PAD_MD          = 12,
    PAD_LG          = 16,
    PAD_XL          = 24,

    -- 圆角
    RADIUS_SM       = 4,
    RADIUS_MD       = 8,
    RADIUS_LG       = 12,
    RADIUS_XL       = 16,

    -- 条形高度
    BAR_HP          = 10,
    BAR_MP          = 8,
    BAR_EXP         = 6,

    -- 按钮高度
    BTN_HEIGHT      = 44,
    BTN_HEIGHT_SM   = 36,

    -- 导航栏
    NAV_HEIGHT      = 56,
    STATUS_BAR_H    = 48,
}

-- ============================================================================
-- 游戏常量
-- ============================================================================
M.Game = {
    MAX_LEVEL           = 150,
    BAG_SLOTS           = 60,
    MAX_PETS            = 6,
    BATTLE_MAX_ROUND    = 30,
    BATTLE_MAX_UNITS    = 10,
    EQUIP_SLOTS         = 8,
    SKILL_SLOTS         = 8,
    MAX_FRIENDS         = 50,
    MOVE_SPEED          = 3.0,
    LEVEL_UP_BASE_EXP   = 100,
    LEVEL_UP_EXP_FACTOR = 1.15,
    STAT_POINTS_PER_LVL = 5,
}

-- ============================================================================
-- 资源路径
-- ============================================================================
M.Assets = {
    -- UI 纹理
    LOGIN_BG        = "Textures/UI/login_bg.png",
    PANEL_BG        = "Textures/UI/panel_bg.png",
    GAME_LOGO       = "Textures/UI/game_logo.png",

    -- 元素图标
    ICON_GOLD       = "Textures/Icons/element_gold.png",
    ICON_WOOD       = "Textures/Icons/element_wood.png",
    ICON_WATER      = "Textures/Icons/element_water.png",
    ICON_FIRE       = "Textures/Icons/element_fire.png",
    ICON_EARTH      = "Textures/Icons/element_earth.png",

    -- 货币图标
    CURRENCY_GOLD   = "Textures/Icons/currency_gold.png",
    CURRENCY_SILVER = "Textures/Icons/currency_silver.png",
    CURRENCY_COPPER = "Textures/Icons/currency_copper.png",

    -- 装备栏位图标
    EQUIP_WEAPON    = "Textures/Icons/equip_weapon.png",
    EQUIP_HELMET    = "Textures/Icons/equip_helmet.png",
    EQUIP_ARMOR     = "Textures/Icons/equip_armor.png",
    EQUIP_PANTS     = "Textures/Icons/equip_pants.png",
    EQUIP_SHOES     = "Textures/Icons/equip_shoes.png",
    EQUIP_NECKLACE  = "Textures/Icons/equip_necklace.png",
    EQUIP_RING      = "Textures/Icons/equip_ring.png",
    EQUIP_BRACELET  = "Textures/Icons/equip_bracelet.png",

    -- 消耗品图标
    POTION_HP       = "Textures/Icons/potion_hp.png",
    POTION_MP       = "Textures/Icons/potion_mp.png",
    POTION_REVIVE   = "Textures/Icons/potion_revive.png",
    PILL_STR        = "Textures/Icons/pill_str.png",
    PILL_INT        = "Textures/Icons/pill_int.png",
    PILL_VIT        = "Textures/Icons/pill_vit.png",
    PILL_EXP        = "Textures/Icons/pill_exp.png",

    -- 材料图标
    MAT_IRON        = "Textures/Icons/mat_iron.png",
    MAT_SPIRIT      = "Textures/Icons/mat_spirit.png",
    MAT_CORE        = "Textures/Icons/mat_core.png",

    -- 道具图标
    ITEM_INCENSE    = "Textures/Icons/item_incense.png",
    ITEM_TALISMAN   = "Textures/Icons/item_talisman.png",
    ITEM_PETFOOD    = "Textures/Icons/item_petfood.png",
    ITEM_VIP        = "Textures/Icons/item_vip.png",
    ITEM_SILVER_PACK= "Textures/Icons/item_silver_pack.png",
    ITEM_RENAME     = "Textures/Icons/item_rename.png",
    ITEM_BAG_EXPAND = "Textures/Icons/item_bag_expand.png",

    -- 场景背景
    SCENE_VILLAGE   = "Textures/Scenes/scene_village.png",
    SCENE_FIELD     = "Textures/Scenes/scene_field.png",
    SCENE_CITY      = "Textures/Scenes/scene_city.png",
    SCENE_FOREST    = "Textures/Scenes/scene_forest.png",
    SCENE_CAVE      = "Textures/Scenes/scene_cave.png",
    SCENE_SWAMP     = "Textures/Scenes/scene_swamp.png",
    SCENE_MOUNTAIN  = "Textures/Scenes/scene_mountain.png",
    SCENE_COAST     = "Textures/Scenes/scene_coast.png",
    SCENE_TOWER     = "Textures/Scenes/scene_tower.png",
    SCENE_SNOW      = "Textures/Scenes/scene_snow.png",

    -- 角色
    CHAR_MALE       = "Textures/Characters/char_male.png",
    CHAR_FEMALE     = "Textures/Characters/char_female.png",
    NPC_ELDER       = "Textures/Characters/npc_elder.png",
    NPC_MERCHANT    = "Textures/Characters/npc_merchant.png",
    NPC_BLACKSMITH  = "Textures/Characters/npc_blacksmith.png",
    NPC_AUCTIONEER  = "Textures/Characters/npc_auctioneer.png",
    NPC_SKILL_MASTER= "Textures/Characters/npc_skill_master.png",
    NPC_MASTER      = "Textures/Characters/npc_master.png",

    -- BOSS头像
    BOSS_QIONGQI    = "Textures/Boss/boss_qiongqi.png",
    BOSS_TAOWU      = "Textures/Boss/boss_taowu.png",
    BOSS_YINGLONG   = "Textures/Boss/boss_yinglong.png",
    BOSS_XIAOYAO    = "Textures/Boss/boss_xiaoyao.png",
    BOSS_HUNDUN     = "Textures/Boss/boss_hundun.png",
    BOSS_TAOTIE     = "Textures/Boss/boss_taotie.png",
    BOSS_BAIZE      = "Textures/Boss/boss_baize.png",
    BOSS_QILIN      = "Textures/Boss/boss_qilin.png",
    BOSS_PHOENIX    = "Textures/Boss/boss_phoenix.png",
    BOSS_DRAGON     = "Textures/Boss/boss_dragon.png",

    -- 宝石图标
    GEM_ATK         = "Textures/Icons/gem_atk.png",
    GEM_DEF         = "Textures/Icons/gem_def.png",
    GEM_HP          = "Textures/Icons/gem_hp.png",

    -- 字体
    FONT_NORMAL     = "Fonts/MiSans-Regular.ttf",
}

-- ============================================================================
-- 道行系统配置
-- ============================================================================
M.DaoXing = {
    MAX_DAO_XING        = 100000,
    BASE_DAO_GAIN       = 5,
    DAO_LIMIT_PER_DAY   = 400,
    DAOXING_PER_LEVEL   = 100,
    -- 属性转化：每点道行增加属性
    STAT_PER_DAO        = {
        maxHp   = 2,
        attack  = 0.5,
        defense = 0.3,
        speed   = 0.1,
    },
    -- 刷道消耗
    COST_PER_ROUND      = {
        silver = 1000,
        vitality = 1,
    },
    -- 刷道任务配置
    MONSTER_APPEAR_INTERVAL = 8,
    -- 每个地图上的刷道怪物固定坐标（用于自动寻路）
    SPAWN_POSITIONS = {
        starter_field   = { posX = 0.72, posY = 0.38 },
        qingqiu_forest  = { posX = 0.48, posY = 0.58 },
        yunmeng_swamp   = { posX = 0.32, posY = 0.48 },
        longquan_cave   = { posX = 0.58, posY = 0.32 },
        jiange_falls    = { posX = 0.42, posY = 0.72 },
        lingxu_peak     = { posX = 0.52, posY = 0.42 },
        minghai_coast   = { posX = 0.68, posY = 0.62 },
        wangchuan_river = { posX = 0.28, posY = 0.28 },
        yunmeng_tower   = { posX = 0.48, posY = 0.52 },
        jiuxu_dungeon   = { posX = 0.42, posY = 0.38 },
        kunlun_mountain = { posX = 0.52, posY = 0.58 },
    },
    DAO_MAP_LEVEL_RANGE = {
        { minLevel = 1,  maxLevel = 30,  maps = {"starter_field", "qingqiu_forest"} },
        { minLevel = 30, maxLevel = 50,  maps = {"yunmeng_swamp", "longquan_cave"} },
        { minLevel = 50, maxLevel = 70,  maps = {"jiange_falls", "lingxu_peak"} },
        { minLevel = 70, maxLevel = 100, maps = {"minghai_coast", "wangchuan_river", "yunmeng_tower"} },
        { minLevel = 100, maxLevel = 150, maps = {"jiuxu_dungeon", "kunlun_mountain"} },
    },
    -- 自动刷道消耗道具
    AUTO_DAO_ITEM = {
        id = "auto_dao_token",
        name = "刷道令",
        icon = "Textures/Icons/item_token.png",
        consumePerRound = 1,
    },
    -- 自动刷道战斗回合数
    AUTO_BATTLE_ROUNDS = 30,
}

-- ============================================================================
-- 修行系统配置
-- ============================================================================
M.XiuXing = {
    OFFLINE_EXP_PER_MINUTE = 50,
    OFFLINE_DAO_PER_MINUTE = 1,
    OFFLINE_MAX_HOURS = 24,
    ONLINE_EXP_PER_SECOND = 10,
    ONLINE_DAO_PER_CYCLE = 1,
    ONLINE_CYCLE_SECONDS = 10,
    ONLINE_VITALITY_PER_MINUTE = 2,
    XIUXING_LEVEL_REQUIREMENTS = {
        { level = 1,  baseExp = 1000,  baseDao = 10  },
        { level = 10, baseExp = 5000,  baseDao = 50  },
        { level = 30, baseExp = 20000, baseDao = 200 },
        { level = 50, baseExp = 50000, baseDao = 500 },
        { level = 70, baseExp = 100000, baseDao = 1000 },
        { level = 100, baseExp = 200000, baseDao = 2000 },
    },
}

-- ============================================================================
-- 天星系统配置
-- ============================================================================
M.TianXing = {
    MAX_STAR_LEVEL = 12,
    MAX_STAR_SLOTS = 6,
    STAR_TYPES = {
        "TIAN_SHU",   -- 天枢 - 攻击
        "TIAN_XUAN",  -- 天璇 - 防御
        "TIAN_JI",    -- 天玑 - 生命
        "TIAN_QUAN",  -- 天权 - 法攻
        "YU_HENG",    -- 玉衡 - 速度
        "KAI_YANG",   -- 开阳 - 暴击
        "YAO_GUANG",  -- 摇光 - 法防
    },
    LEVEL_UP_COST = {
        { silver = 5000,  starStone = 2  },
        { silver = 10000, starStone = 3  },
        { silver = 20000, starStone = 5  },
        { silver = 40000, starStone = 8  },
        { silver = 80000, starStone = 12 },
        { silver = 150000, starStone = 18 },
        { silver = 300000, starStone = 25 },
        { silver = 500000, starStone = 35 },
        { silver = 800000, starStone = 50 },
        { silver = 1200000, starStone = 70 },
        { silver = 2000000, starStone = 100 },
        { silver = 5000000, starStone = 200 },
    },
}

-- ============================================================================
-- 品质配置
-- ============================================================================
M.Qualities = {
    { id = "WHITE",  name = "白色", color = M.Colors.QUALITY_WHITE },
    { id = "GREEN",  name = "绿色", color = M.Colors.QUALITY_GREEN },
    { id = "BLUE",   name = "蓝色", color = M.Colors.QUALITY_BLUE },
    { id = "PURPLE", name = "紫色", color = M.Colors.QUALITY_PURPLE },
    { id = "ORANGE", name = "橙色", color = M.Colors.QUALITY_ORANGE },
    { id = "RED",    name = "红色", color = M.Colors.QUALITY_RED },
}


-- ============================================================================
-- 角色等级经验曲线（1-150）
-- ============================================================================
M.LevelExp = {
    -- 1-10
    600, 1475, 2684, 4262, 6238, 8634, 11470, 14763, 18529, 22782,
    -- 11-20
    27536, 32801, 38590, 44912, 51779, 59200, 67182, 75736, 84869, 94589,
    -- 21-30
    104904, 115821, 127347, 139489, 152254, 165647, 179676, 194345, 209662, 225631,
    -- 31-40
    242258, 259549, 277509, 296143, 315456, 335453, 356139, 377519, 399597, 422378,
    -- 41-50
    445866, 470066, 494982, 520618, 546979, 574067, 601889, 630446, 659744, 689786,
    -- 51-60
    720576, 752118, 784415, 817471, 851289, 885873, 921226, 957352, 994254, 1031956,
    -- 61-70
    1070561, 1110191, 1150971, 1193023, 1236471, 1281437, 1328045, 1376417, 1426678, 1478948,
    -- 71-80
    1533352, 1590013, 1649053, 1710595, 1774762, 1841676, 1911461, 1984240, 2060134, 2139266,
    -- 81-90
    2221760, 2307737, 2397320, 2490633, 2587797, 2688935, 2794169, 2903623, 3017418, 3135676,
    -- 91-100
    3258521, 3386075, 3518460, 3655798, 3798212, 3945823, 4098756, 4257130, 4421070, 4590697,
    -- 101-110
    4766133, 4947501, 5134923, 5328521, 5528417, 5734733, 5947591, 6167115, 6393424, 6626643,
    -- 111-120
    6866892, 7114295, 7368972, 7631046, 7900640, 8177874, 8462871, 8755753, 9056643, 9365661,
    -- 121-130
    9682930, 10008572, 10342708, 10685461, 11036953, 11397305, 11766640, 12145078, 12532743, 12929755,
    -- 131-140
    13336237, 13752311, 14178098, 14613720, 15059299, 15514957, 15980815, 16456995, 16943619, 17440809,
    -- 141-150
    17948687, 18467373, 18996991, 19537661, 20089505, 20652645, 21227203, 21813300, 22411059, 23020599,
}

M.DaoLevelRelation = {
    daoPerLevel = 100,
    standardYearsFormula = "level * level * 2",
    suppressWhenBelowRate = 0.60,
    bonusWhenAboveRate = 1.20,
}

M.Probability = {
    baseCriticalRate = 0.05, baseDodgeRate = 0.03, baseHitRate = 0.95, baseComboRate = 0.02, baseCounterRate = 0.02,
    baseSealRate = 0.15, baseResistAbnormal = 0.05, criticalDamage = 1.50, minHitRate = 0.20, maxHitRate = 0.99,
}

M.BattleCoeff = {
    physicalDamage = { attack = 1.00, defense = 0.55, level = 3.0, randomMin = 0.90, randomMax = 1.10 },
    magicDamage    = { magicAtk = 1.00, defense = 0.35, level = 3.5, randomMin = 0.90, randomMax = 1.10 },
    speedToOrder   = 1.00, elementStrong = 1.40, elementWeak = 0.70, pvpDamageRate = 0.65, pveDamageRate = 1.00,
}

function M.GetLevelExp(level) return M.LevelExp[level] or M.LevelExp[#M.LevelExp] end

return M

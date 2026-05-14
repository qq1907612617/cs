-- ============================================================================
-- MapConfig.lua - 地图与NPC配置
-- 定义地图信息、NPC、传送点、怪物刷新
-- ============================================================================

local GameConfig = require "Config.GameConfig"

local M = {}

-- ============================================================================
-- 地图定义
-- ============================================================================

M.MAP_STARTER_VILLAGE = "starter_village"
M.MAP_STARTER_FIELD   = "starter_field"
M.MAP_MAIN_CITY       = "main_city"
M.MAP_QINGQIU_FOREST  = "qingqiu_forest"
M.MAP_LONGQUAN_CAVE   = "longquan_cave"
M.MAP_YUNMENG_SWAMP   = "yunmeng_swamp"
M.MAP_JIANGE_FALLS    = "jiange_falls"
M.MAP_POYUN_TEMPLE    = "poyun_temple"
M.MAP_LINGXU_PEAK     = "lingxu_peak"
M.MAP_MINGHAI_COAST   = "minghai_coast"
M.MAP_WANGCHUAN_RIVER = "wangchuan_river"
M.MAP_TIANYUAN_TOWN   = "tianyuan_town"
M.MAP_YUNMENG_TOWER   = "yunmeng_tower"
M.MAP_JIUXU_DUNGEON   = "jiuxu_dungeon"
M.MAP_KUNLUN_MOUNTAIN = "kunlun_mountain"

-- 仙界地图（飞升后130级+）
M.MAP_FAIRY_REALM    = "fairy_realm"
M.MAP_FAIRY_PALACE   = "fairy_palace"

-- 五神山独立地图
M.MAP_WSS_GOLD   = "wss_gold_mountain"
M.MAP_WSS_WOOD   = "wss_wood_mountain"
M.MAP_WSS_WATER  = "wss_water_mountain"
M.MAP_WSS_FIRE   = "wss_fire_mountain"
M.MAP_WSS_EARTH  = "wss_earth_mountain"

M.Maps = {
    [M.MAP_STARTER_VILLAGE] = {
        id       = M.MAP_STARTER_VILLAGE,
        name     = "新手村",
        desc     = "你苏醒的地方，一个宁静的修仙村落。",
        bg       = GameConfig.Assets.SCENE_VILLAGE,
        level    = {1, 10},
        type     = "town",
        npcs     = {
            {
                id       = "npc_elder",
                name     = "村长老人",
                type     = "quest",
                icon     = GameConfig.Assets.NPC_ELDER,
                posX     = 0.3,
                posY     = 0.55,
                dialogues = {
                    "年轻人，欢迎来到仙境。",
                    "我感受到你身上有不凡的气息……",
                    "去村外的野地磨练一下吧，那里有些小妖需要清理。",
                },
                quests   = {
                    "main_001", "main_002", "main_003", "main_004",
                    "main_005", "main_006", "main_007",
                    "side_001",
                },
            },
            {
                id       = "npc_merchant",
                name     = "杂货商人",
                type     = "shop",
                icon     = GameConfig.Assets.NPC_MERCHANT,
                posX     = 0.7,
                posY     = 0.6,
                dialogues = {
                    "客官，看看有什么需要的吧！",
                },
                shopItems = {
                    { id = "potion_hp_s", price = 50, currency = "copper" },
                    { id = "potion_mp_s", price = 80, currency = "copper" },
                },
            },
            {
                id       = "npc_instructor",
                name     = "修炼导师",
                type     = "trainer",
                icon     = GameConfig.Assets.NPC_MASTER,
                posX     = 0.5,
                posY     = 0.7,
                dialogues = {
                    "我来教你修仙的基础知识。",
                    "每天记得完成师门任务，对修行大有裨益。",
                    "达到10级后可以去天墉城闯荡了。",
                },
                quests   = {},  -- main_003-005的npcId为npc_elder，由村长统一管理
            },
            {
                id       = "npc_pet_trainer",
                name     = "灵兽师",
                type     = "pet",
                icon     = GameConfig.Assets.NPC_MERCHANT,
                posX     = 0.2,
                posY     = 0.35,
                dialogues = {
                    "喜欢宠物吗？我可以教你捕捉灵兽。",
                    "野外有不少灵兽，捕捉它们成为你的战斗伙伴吧！",
                },
                quests   = {"side_002", "side_003"},
            },
            {
                id = "npc_extra_1", name = "游方道士", type = "quest", icon = GameConfig.Assets.NPC_ELDER, posX = 0.3, posY = 0.3,
            },
            {
                id = "npc_extra_2", name = "行脚商人", type = "quest", icon = GameConfig.Assets.NPC_MERCHANT, posX = 0.35, posY = 0.4,
            },
            {
                id = "npc_extra_3", name = "采药女", type = "quest", icon = GameConfig.Assets.NPC_MERCHANT, posX = 0.4, posY = 0.5,
            },
            {
                id = "npc_extra_4", name = "流浪剑客", type = "quest", icon = GameConfig.Assets.NPC_ELDER, posX = 0.45, posY = 0.6,
            },
            {
                id = "npc_extra_5", name = "神秘老者", type = "quest", icon = GameConfig.Assets.NPC_ELDER, posX = 0.5, posY = 0.7,
            },
            {
                id = "npc_extra_6", name = "云游僧", type = "quest", icon = GameConfig.Assets.NPC_MASTER, posX = 0.55, posY = 0.65,
            },
            {
                id = "npc_extra_7", name = "古玩鉴定师", type = "quest", icon = GameConfig.Assets.NPC_MERCHANT, posX = 0.6, posY = 0.55,
            },
            {
                id = "npc_extra_8", name = "占卜先生", type = "quest", icon = GameConfig.Assets.NPC_ELDER, posX = 0.65, posY = 0.45,
            },
            {
                id = "npc_extra_9", name = "赏金猎人", type = "quest", icon = GameConfig.Assets.NPC_MASTER, posX = 0.7, posY = 0.35,
            },
            {
                id = "npc_extra_10", name = "隐居修士", type = "quest", icon = GameConfig.Assets.NPC_ELDER, posX = 0.75, posY = 0.25,
            },
        },
        teleports = {
            {
                id     = "tp_to_field",
                name   = "前往野外",
                target = "starter_field",
                posX   = 0.9,
                posY   = 0.5,
            },
        },
        monsters = {},
    },

    [M.MAP_STARTER_FIELD] = {
        id       = M.MAP_STARTER_FIELD,
        name     = "新手野地",
        desc     = "村外的荒野，有一些小妖出没。",
        bg       = GameConfig.Assets.SCENE_FIELD,
        level    = {1, 15},
        type     = "field",
        npcs     = {
            {
                id       = "npc_wandering_merchant",
                name     = "游方商人",
                type     = "shop",
                icon     = GameConfig.Assets.NPC_MERCHANT,
                posX     = 0.5,
                posY     = 0.3,
                dialogues = {
                    "走过路过不要错过！野外必备的好东西。",
                },
                shopItems = {
                    { id = "potion_hp_s", price = 60, currency = "copper" },
                    { id = "potion_mp_s", price = 100, currency = "copper" },
                    { id = "mat_iron", price = 200, currency = "copper" },
                },
            },
        },
        teleports = {
            {
                id     = "tp_to_village",
                name   = "返回新手村",
                target = "starter_village",
                posX   = 0.1,
                posY   = 0.5,
            },
            {
                id     = "tp_to_city",
                name   = "前往主城",
                target = "main_city",
                posX   = 0.9,
                posY   = 0.5,
                minLevel = 10,
            },
            {
                id     = "tp_to_forest",
                name   = "前往青丘森林",
                target = "qingqiu_forest",
                posX   = 0.7,
                posY   = 0.2,
                minLevel = 15,
            },
        },
        monsters = {
            { id = "mob_rabbit",   name = "妖兔",   level = {1, 5},   element = "WOOD",  exp = 15, rate = 0.4 },
            { id = "mob_fox",      name = "狐精",   level = {3, 8},   element = "FIRE",  exp = 25, rate = 0.3 },
            { id = "mob_snake",    name = "蛇妖",   level = {5, 12},  element = "EARTH", exp = 40, rate = 0.2 },
            { id = "mob_wolf",     name = "狼妖",   level = {8, 15},  element = "GOLD",  exp = 60, rate = 0.1 },
        },
    },

    [M.MAP_MAIN_CITY] = {
        id       = M.MAP_MAIN_CITY,
        name     = "天墉城",
        desc     = "修仙界的主城，繁华热闹。",
        bg       = GameConfig.Assets.SCENE_CITY,
        level    = {10, 150},
        type     = "city",
        npcs     = {
            {
                id       = "npc_master",
                name     = "掌门师尊",
                type     = "quest",
                icon     = GameConfig.Assets.NPC_MASTER,
                posX     = 0.5,
                posY     = 0.4,
                dialogues = {
                    "吾观你根骨不凡，假以时日必能成就大道。",
                    "修仙之路漫漫，需一步一个脚印。",
                    "有什么困难，尽管来找为师。",
                },
                quests   = {
                    "main_008", "main_009", "main_010", "main_011", "main_012",
                    "main_013", "main_014", "main_015", "main_016",
                    "main_017", "main_018", "main_019", "main_020", "main_021",
                    "main_022", "main_023", "main_024", "main_025", "main_026",
                    "main_027", "main_028", "main_029", "main_030",
                    "main_031", "main_032", "main_033", "main_034", "main_035",
                    "main_036", "main_037", "main_038", "main_039", "main_040",
                    "main_041", "main_042", "main_043", "main_044", "main_045",
                    "main_046", "main_047", "main_048", "main_049", "main_050",
                    "main_051", "main_052", "main_053", "main_054", "main_055",
                    "main_056", "main_057", "main_058", "main_059", "main_060",
                    "main_061", "main_062", "main_063", "main_064", "main_065",
                    "main_066", "main_067", "main_068", "main_069", "main_070",
                    "main_071", "main_072", "main_073", "main_074", "main_075",
                    "main_076", "main_077", "main_078",
                    "side_010", "side_011", "side_012", "side_013", "side_014",
                    "side_015", "side_016", "side_017", "side_018", "side_019",
                    "side_020", "side_021", "side_022", "side_023", "side_024",
                    "side_025", "side_026", "side_027", "side_028", "side_029",
                    "side_030", "side_031", "side_032", "side_033", "side_034",
                    "side_035",
                },
            },
            {
                id       = "npc_skill_master",
                name     = "技能师傅",
                type     = "skill_learn",
                icon     = GameConfig.Assets.NPC_SKILL_MASTER,
                posX     = 0.2,
                posY     = 0.55,
                dialogues = {
                    "想学师门技能就来找我吧。",
                    "技能修炼需要消耗银元宝，但实力提升是值得的。",
                },
            },
            {
                id       = "npc_forge_master",
                name     = "铁匠大师",
                type     = "forge",
                icon     = GameConfig.Assets.NPC_BLACKSMITH,
                posX     = 0.4,
                posY     = 0.6,
                dialogues = {
                    "我可以帮你强化装备，带上材料来吧。",
                },
            },
            {
                id       = "npc_auction",
                name     = "拍卖师",
                type     = "auction",
                icon     = GameConfig.Assets.NPC_AUCTIONEER,
                posX     = 0.65,
                posY     = 0.55,
                dialogues = {
                    "欢迎来到拍卖行！这里汇聚了天下奇珍异宝。",
                },
            },
            {
                id       = "npc_activity",
                name     = "活动使者",
                type     = "activity",
                icon     = GameConfig.Assets.NPC_ELDER,
                posX     = 0.35,
                posY     = 0.45,
                dialogues = {
                    "每天的师门、押镖、降妖任务都在我这里查看。",
                    "完成活动可以获得大量活跃度和奖励！",
                },
            },
            {
                id       = "npc_daoxing",
                name     = "道行道人",
                type     = "daoxing",
                icon     = GameConfig.Assets.NPC_MASTER,
                posX     = 0.12,
                posY     = 0.68,
                dialogues = {
                    "道行是修仙之根本，来修炼道行吧！",
                    "每日刷道可获得大量道行和修为。",
                },
            },
            {
                id       = "npc_tianxing",
                name     = "天星老人",
                type     = "tianxing",
                icon     = GameConfig.Assets.NPC_SKILL_MASTER,
                posX     = 0.82,
                posY     = 0.28,
                dialogues = {
                    "天地星辰，皆可为吾所用。",
                    "收集天星石，可获得星辰之力加持！",
                },
            },
            {
                id       = "npc_guild_manager",
                name     = "帮派总管",
                type     = "guild",
                icon     = GameConfig.Assets.NPC_AUCTIONEER,
                posX     = 0.78,
                posY     = 0.6,
                dialogues = {
                    "想要创建或加入帮派吗？我可以帮忙。",
                    "帮派中有许多福利和活动等着你。",
                },
            },
            {
                id       = "npc_daily_reward",
                name     = "签到仙子",
                type     = "reward",
                icon     = GameConfig.Assets.NPC_MERCHANT,
                posX     = 0.55,
                posY     = 0.75,
                dialogues = {
                    "每日签到领取丰厚奖励！",
                    "坚持签到还有额外惊喜哦。",
                },
            },
            {
                id       = "npc_wushenshan",
                name     = "五神山使者",
                type     = "wushenshan",
                icon     = GameConfig.Assets.NPC_MASTER,
                posX     = 0.58,
                posY     = 0.3,
                dialogues = {
                    "五神山灵气充沛，是修仙者的绝佳修炼场所！",
                    "金山、木山、水山、火山、土山，每座山都有独特的灵气。",
                },
            },
            {
                id       = "npc_qiandafu",
                name     = "钱大富",
                type     = "storage",
                icon     = GameConfig.Assets.NPC_MERCHANT,
                posX     = 0.22,
                posY     = 0.65,
                dialogues = {
                    "保管物品我最在行，仓库空间有限，需要扩容随时找我！",
                    "好东西放我这里安全得很，随时可以存取。",
                },
            },
            {
                id       = "npc_dungeon_master",
                name     = "副本使者",
                type     = "dungeon",
                icon     = GameConfig.Assets.NPC_MASTER,
                posX     = 0.88,
                posY     = 0.42,
                dialogues = {
                    "兰若寺、黑风洞、烈火涧、镇邪冢……想挑战哪个？",
                    "每天一次机会，击败副本Boss获得稀有装备！",
                },
            },
            {
                id       = "npc_ascend_master",
                name     = "渡劫仙人",
                type     = "ascend",
                icon     = GameConfig.Assets.NPC_MASTER,
                posX     = 0.92,
                posY     = 0.35,
                dialogues = {
                    "130级后便可渡劫飞升，进入仙界！",
                    "天劫三重考验，渡劫成功将脱胎换骨！",
                },
            },
            {
                id       = "npc_artifact_master",
                name     = "法宝道人",
                type     = "artifact",
                icon     = GameConfig.Assets.NPC_MASTER,
                posX     = 0.08,
                posY     = 0.45,
                dialogues = {
                    "法宝是修仙者强大的根基，70级后便可驾驭法宝。",
                    "番天印、混元金斗、定海珠……想要哪个？",
                },
            },
            {
                id       = "npc_jewelry_master",
                name     = "首饰工匠",
                type     = "jewelry",
                icon     = GameConfig.Assets.NPC_BLACKSMITH,
                posX     = 0.88,
                posY     = 0.52,
                dialogues = {
                    "项链、玉佩、手镯，我可以打造各种首饰。",
                    "好的首饰能大幅提升你的实力！",
                },
            },
            {
                id       = "npc_escort",
                name     = "镖局总管",
                type     = "escort",
                icon     = GameConfig.Assets.NPC_MASTER,
                posX     = 0.08,
                posY     = 0.55,
                dialogues = {
                    "押镖护送，安全送达！30级后可以接镖。",
                    "押镖路上会遇到劫匪，注意安全！",
                },
            },
            {
                id       = "npc_house_master",
                name     = "房屋管家",
                type     = "house",
                icon     = GameConfig.Assets.NPC_MERCHANT,
                posX     = 0.88,
                posY     = 0.68,
                dialogues = {
                    "在天墉城安家落户，先买套房子吧！",
                    "有了房子还可以购买家具、种植花草。",
                },
            },
            {
                id       = "npc_leader",
                name     = "掌门使者",
                type     = "leader",
                icon     = GameConfig.Assets.NPC_MASTER,
                posX     = 0.72,
                posY     = 0.23,
                dialogues = {
                    "挑战掌门，成为一统门派的老大！",
                    "80级以上可挑战掌门，每天1次。",
                },
            },
            {
                id       = "npc_zhengdao",
                name     = "证道真人",
                type     = "zhengdao",
                icon     = GameConfig.Assets.NPC_MASTER,
                posX     = 0.62,
                posY     = 0.18,
                dialogues = {
                    "证道殿是检验实力的最佳场所！",
                    "70级后可挑战本门护法雕像，获得门派称号。",
                },
            },
            {
                id       = "npc_hero_assembly",
                name     = "英雄会执事",
                type     = "hero_assembly",
                icon     = GameConfig.Assets.NPC_AUCTIONEER,
                posX     = 0.68,
                posY     = 0.74,
                dialogues = {
                    "英雄会汇聚群雄，90级以上可挑战全服雕像！",
                    "连胜可获得专属称号和丰厚奖励！",
                },
            },
            {
                id       = "npc_map_guardian",
                name     = "守护神使",
                type     = "map_guardian",
                icon     = GameConfig.Assets.NPC_MASTER,
                posX     = 0.4,
                posY     = 0.2,
                dialogues = {
                    "每个练功区都有守护神，挑战成功即可成为该区守护神！",
                    "60级以上可挑战，每天3次机会。",
                },
            },
            {
                id       = "npc_ranking",
                name     = "百晓通",
                type     = "ranking",
                icon     = GameConfig.Assets.NPC_ELDER,
                posX     = 0.22,
                posY     = 0.4,
                dialogues = {
                    "知晓天下事，通晓百家名！",
                    "排行榜记录着修仙界各路豪杰的实力排行。",
                    "等级、战力、道行、宠物、帮派、竞技——你想看哪个？",
                },
            },
            {
                id       = "npc_main_city_gem",
                name     = "宝石商人",
                type     = "gem",
                icon     = GameConfig.Assets.NPC_MERCHANT,
                posX     = 0.42,
                posY     = 0.7,
                dialogues = {
                    "上好的宝石，镶嵌在装备上能大幅提升实力！",
                    "3颗同等级宝石可以合成更高级的宝石。",
                },
            },
            {
                id       = "npc_main_city_soul",
                name     = "神魂大师",
                type     = "soul",
                icon     = GameConfig.Assets.NPC_MASTER,
                posX     = 0.68,
                posY     = 0.45,
                dialogues = {
                    "五行神魂，天地本源。修炼神魂可获本源之力。",
                    "60级以上可来修炼五行神魂。",
                },
            },
            {
                id       = "npc_tongtian",
                name     = "北斗星使",
                type     = "tongtian",
                icon     = GameConfig.Assets.NPC_MASTER,
                posX     = 0.78,
                posY     = 0.28,
                dialogues = {
                    "通天塔是试炼之地，每层都有北斗星君把守。",
                    "50级以上可进入挑战，每天5:00重置。",
                    "修炼阶段→突破阶段，战胜星君可获得丰厚奖励！",
                },
            },
        },
        teleports = {
            {
                id     = "tp_to_field",
                name   = "前往野外",
                target = "starter_field",
                posX   = 0.1,
                posY   = 0.5,
            },
            {
                id     = "tp_to_qingqiu",
                name   = "前往青丘森林",
                target = "qingqiu_forest",
                posX   = 0.2,
                posY   = 0.15,
                minLevel = 15,
            },
            {
                id     = "tp_to_tianyuan",
                name   = "前往田园镇",
                target = "tianyuan_town",
                posX   = 0.0,
                posY   = 0.0,
                minLevel = 45,
            },
            {
                id     = "tp_to_kunlun",
                name   = "前往昆仑山脉",
                target = "kunlun_mountain",
                posX   = 0.0,
                posY   = 0.0,
                minLevel = 100,
            },
            {
                id     = "tp_to_wss_gold",
                name   = "前往金山修炼",
                target = "wss_gold_mountain",
                posX   = 0.3,
                posY   = 0.68,
                minLevel = 50,
            },
            {
                id     = "tp_to_wss_wood",
                name   = "前往木山修炼",
                target = "wss_wood_mountain",
                posX   = 0.4,
                posY   = 0.72,
                minLevel = 50,
            },
            {
                id     = "tp_to_wss_water",
                name   = "前往水山修炼",
                target = "wss_water_mountain",
                posX   = 0.5,
                posY   = 0.76,
                minLevel = 55,
            },
            {
                id     = "tp_to_wss_fire",
                name   = "前往火山修炼",
                target = "wss_fire_mountain",
                posX   = 0.6,
                posY   = 0.72,
                minLevel = 60,
            },
            {
                id     = "tp_to_wss_earth",
                name   = "前往土山修炼",
                target = "wss_earth_mountain",
                posX   = 0.7,
                posY   = 0.68,
                minLevel = 60,
            },
        },
        monsters = {},
    },

    [M.MAP_QINGQIU_FOREST] = {
        id       = M.MAP_QINGQIU_FOREST,
        name     = "青丘森林",
        desc     = "狐族居住的茂密森林，灵气充沛，但也暗藏危机。",
        bg       = GameConfig.Assets.SCENE_FOREST,
        level    = {15, 30},
        type     = "field",
        npcs     = {
            {
                id       = "npc_qingqiu_elder",
                name     = "青丘长老",
                type     = "quest",
                icon     = GameConfig.Assets.NPC_ELDER,
                posX     = 0.4,
                posY     = 0.3,
                dialogues = {
                    "外人很少来到青丘森林，你来此所为何事？",
                    "森林深处有强大的妖兽，小心行事。",
                },
                quests   = {"main_006", "main_007"},
            },
            {
                id       = "npc_herbalist",
                name     = "采药老人",
                type     = "shop",
                icon     = GameConfig.Assets.NPC_MERCHANT,
                posX     = 0.6,
                posY     = 0.5,
                dialogues = {
                    "我在森林中采了不少好药材，要买一些吗？",
                },
                shopItems = {
                    { id = "potion_hp_m", price = 500, currency = "silver" },
                    { id = "potion_mp_m", price = 800, currency = "silver" },
                    { id = "mat_spirit", price = 5000, currency = "silver" },
                },
            },
        },
        teleports = {
            {
                id     = "tp_to_field",
                name   = "返回新手野地",
                target = "starter_field",
                posX   = 0.1,
                posY   = 0.5,
            },
            {
                id     = "tp_to_cave",
                name   = "前往龙泉洞窟",
                target = "longquan_cave",
                posX   = 0.8,
                posY   = 0.7,
                minLevel = 25,
            },
            {
                id     = "tp_to_swamp",
                name   = "前往云梦沼泽",
                target = "yunmeng_swamp",
                posX   = 0.9,
                posY   = 0.2,
                minLevel = 28,
            },
        },
        monsters = {
            { id = "mob_forest_fox",    name = "森林狐",    level = {15, 20}, element = "FIRE",  exp = 80,  rate = 0.3 },
            { id = "mob_wood_spirit",   name = "木灵",      level = {18, 25}, element = "WOOD",  exp = 100, rate = 0.25 },
            { id = "mob_forest_tiger",  name = "丛林虎",    level = {20, 28}, element = "GOLD",  exp = 130, rate = 0.2 },
            { id = "mob_forest_elf",    name = "花精",      level = {22, 30}, element = "WOOD",  exp = 150, rate = 0.15 },
            { id = "mob_poison_frog",   name = "毒蟾蜍",    level = {25, 30}, element = "EARTH", exp = 180, rate = 0.1 },
        },
    },

    [M.MAP_LONGQUAN_CAVE] = {
        id       = M.MAP_LONGQUAN_CAVE,
        name     = "龙泉洞窟",
        desc     = "深处的地下洞窟，传说有龙脉之气汇聚于此。",
        bg       = GameConfig.Assets.SCENE_CAVE,
        level    = {25, 40},
        type     = "dungeon",
        npcs     = {},
        teleports = {
            {
                id     = "tp_to_qingqiu",
                name   = "返回青丘森林",
                target = "qingqiu_forest",
                posX   = 0.1,
                posY   = 0.5,
            },
            {
                id     = "tp_to_swamp",
                name   = "前往云梦沼泽",
                target = "yunmeng_swamp",
                posX   = 0.9,
                posY   = 0.2,
                minLevel = 30,
            },
        },
        monsters = {
            { id = "mob_cave_bat",      name = "洞窟蝙蝠",  level = {25, 30}, element = "WATER", exp = 150, rate = 0.3 },
            { id = "mob_cave_lizard",   name = "岩蜥蜴",    level = {28, 35}, element = "EARTH", exp = 200, rate = 0.25 },
            { id = "mob_cave_golem",    name = "石傀儡",    level = {32, 38}, element = "EARTH", exp = 280, rate = 0.2 },
            { id = "mob_cave_spirit",   name = "幽灵",      level = {35, 40}, element = "WATER", exp = 350, rate = 0.15 },
            { id = "mob_cave_drake",    name = "幼龙",      level = {38, 40}, element = "FIRE",  exp = 500, rate = 0.05 },
        },
    },

    [M.MAP_YUNMENG_SWAMP] = {
        id       = M.MAP_YUNMENG_SWAMP,
        name     = "云梦沼泽",
        desc     = "终年迷雾笼罩的沼泽，毒虫遍布，危机四伏。",
        bg       = GameConfig.Assets.SCENE_SWAMP,
        level    = {28, 45},
        type     = "field",
        npcs     = {
            {
                id       = "npc_swamp_hermit",
                name     = "沼泽隐士",
                type     = "quest",
                icon     = GameConfig.Assets.NPC_ELDER,
                posX     = 0.3,
                posY     = 0.4,
                dialogues = {
                    "竟有人能来到这里……看来你有些本事。",
                    "沼泽深处有剧毒之物，但也有珍贵的药材。",
                },
                quests   = {"main_008", "side_004", "side_008", "side_009"},
            },
        },
        teleports = {
            {
                id     = "tp_to_qingqiu",
                name   = "返回青丘森林",
                target = "qingqiu_forest",
                posX   = 0.1,
                posY   = 0.5,
            },
            {
                id     = "tp_to_cave",
                name   = "前往龙泉洞窟",
                target = "longquan_cave",
                posX   = 0.2,
                posY   = 0.8,
            },
            {
                id     = "tp_to_falls",
                name   = "前往剑阁瀑布",
                target = "jiange_falls",
                posX   = 0.9,
                posY   = 0.3,
                minLevel = 35,
            },
        },
        monsters = {
            { id = "mob_swamp_frog",    name = "毒蛙",      level = {28, 35}, element = "WATER", exp = 200, rate = 0.3 },
            { id = "mob_swamp_snake",   name = "沼蛇",      level = {30, 38}, element = "EARTH", exp = 240, rate = 0.25 },
            { id = "mob_swamp_ghost",   name = "雾魅",      level = {35, 42}, element = "WATER", exp = 320, rate = 0.2 },
            { id = "mob_swamp_giant",   name = "沼泽巨人",  level = {40, 45}, element = "EARTH", exp = 450, rate = 0.1 },
        },
    },

    [M.MAP_JIANGE_FALLS] = {
        id       = M.MAP_JIANGE_FALLS,
        name     = "剑阁瀑布",
        desc     = "飞流直下的壮丽瀑布，水灵力充沛，是修炼水属性功法的绝佳之地。",
        bg       = GameConfig.Assets.SCENE_MOUNTAIN,
        level    = {35, 50},
        type     = "field",
        npcs     = {
            {
                id       = "npc_sword_sage",
                name     = "剑阁剑圣",
                type     = "quest",
                icon     = GameConfig.Assets.NPC_MASTER,
                posX     = 0.5,
                posY     = 0.4,
                dialogues = {
                    "剑气纵横三万里，一剑光寒十九洲。",
                    "想学剑法？先通过我的考验再说。",
                },
                quests   = {"main_009", "main_010", "side_005"},
            },
        },
        teleports = {
            {
                id     = "tp_to_swamp",
                name   = "返回云梦沼泽",
                target = "yunmeng_swamp",
                posX   = 0.1,
                posY   = 0.5,
            },
            {
                id     = "tp_to_temple",
                name   = "前往破云古刹",
                target = "poyun_temple",
                posX   = 0.8,
                posY   = 0.6,
                minLevel = 42,
            },
        },
        monsters = {
            { id = "mob_falls_water_elf",   name = "水精灵",    level = {35, 42}, element = "WATER", exp = 300, rate = 0.3 },
            { id = "mob_falls_crab",        name = "巨蟹",      level = {38, 45}, element = "WATER", exp = 380, rate = 0.25 },
            { id = "mob_falls_dragon",      name = "蛟龙",      level = {42, 50}, element = "WATER", exp = 500, rate = 0.1 },
            { id = "mob_falls_naga",        name = "娜迦",      level = {40, 48}, element = "WATER", exp = 450, rate = 0.15 },
        },
    },

    [M.MAP_POYUN_TEMPLE] = {
        id       = M.MAP_POYUN_TEMPLE,
        name     = "破云古刹",
        desc     = "一座废弃的古刹，传说曾有高僧在此坐化，留下佛门至宝。",
        bg       = GameConfig.Assets.SCENE_VILLAGE,
        level    = {42, 55},
        type     = "dungeon",
        npcs     = {},
        teleports = {
            {
                id     = "tp_to_falls",
                name   = "返回剑阁瀑布",
                target = "jiange_falls",
                posX   = 0.1,
                posY   = 0.5,
            },
            {
                id     = "tp_to_peak",
                name   = "前往灵虚峰",
                target = "lingxu_peak",
                posX   = 0.8,
                posY   = 0.3,
                minLevel = 50,
            },
        },
        monsters = {
            { id = "mob_temple_monk_ghost", name = "僧魂",      level = {42, 48}, element = "GOLD",  exp = 400, rate = 0.25 },
            { id = "mob_temple_guardian",   name = "护法石像",  level = {45, 52}, element = "EARTH", exp = 500, rate = 0.2 },
            { id = "mob_temple_demon",      name = "心魔",      level = {48, 55}, element = "FIRE",  exp = 600, rate = 0.15 },
            { id = "mob_temple_phantom",    name = "幻影",      level = {50, 55}, element = "WATER", exp = 700, rate = 0.1 },
        },
    },

    [M.MAP_LINGXU_PEAK] = {
        id       = M.MAP_LINGXU_PEAK,
        name     = "灵虚峰",
        desc     = "高耸入云的山峰，云雾缭绕，灵力充沛，是修炼宝地。",
        bg       = GameConfig.Assets.SCENE_MOUNTAIN,
        level    = {50, 65},
        type     = "field",
        npcs     = {
            {
                id       = "npc_peak_elder",
                name     = "灵虚真人",
                type     = "quest",
                icon     = GameConfig.Assets.NPC_MASTER,
                posX     = 0.5,
                posY     = 0.3,
                dialogues = {
                    "能登上灵虚峰，说明你已有一定修为。",
                    "山巅之上有更强大的灵兽，去挑战吧。",
                },
                quests   = {"main_011", "main_012", "main_013"},
            },
            {
                id       = "npc_peak_wudao",
                name     = "悟道仙人",
                type     = "wudao",
                icon     = GameConfig.Assets.NPC_MASTER,
                posX     = 0.75,
                posY     = 0.6,
                dialogues = {
                    "道可道，非常道。名可名，非常名。",
                    "50级以上可来此参悟天道，悟道可获永久属性加成。",
                },
            },
        },
        teleports = {
            {
                id     = "tp_to_temple",
                name   = "返回破云古刹",
                target = "poyun_temple",
                posX   = 0.1,
                posY   = 0.5,
            },
            {
                id     = "tp_to_coast",
                name   = "前往鸣海海岸",
                target = "minghai_coast",
                posX   = 0.7,
                posY   = 0.8,
                minLevel = 55,
            },
            {
                id     = "tp_to_tower",
                name   = "前往云梦塔",
                target = "yunmeng_tower",
                posX   = 0.9,
                posY   = 0.1,
                minLevel = 60,
            },
        },
        monsters = {
            { id = "mob_peak_thunder_bird", name = "雷鹰",      level = {50, 58}, element = "GOLD",  exp = 600, rate = 0.25 },
            { id = "mob_peak_wind_fairy",   name = "风仙子",    level = {52, 60}, element = "WOOD",  exp = 680, rate = 0.2 },
            { id = "mob_peak_cloud_dragon", name = "云龙",      level = {55, 65}, element = "WATER", exp = 800, rate = 0.1 },
            { id = "mob_peak_white_ape",    name = "白猿",      level = {53, 62}, element = "GOLD",  exp = 750, rate = 0.15 },
        },
    },

    [M.MAP_MINGHAI_COAST] = {
        id       = M.MAP_MINGHAI_COAST,
        name     = "鸣海海岸",
        desc     = "广阔无垠的海岸线，海浪拍打着礁石，海中常有妖兽出没。",
        bg       = GameConfig.Assets.SCENE_COAST,
        level    = {55, 70},
        type     = "field",
        npcs     = {
            {
                id       = "npc_coast_fisher",
                name     = "老渔翁",
                type     = "quest",
                icon     = GameConfig.Assets.NPC_ELDER,
                posX     = 0.4,
                posY     = 0.5,
                dialogues = {
                    "这片海域不太平，最近出了不少海妖。",
                    "年轻人，帮我解决掉那些海妖吧。",
                },
                quests   = {"main_014", "side_006"},
            },
        },
        teleports = {
            {
                id     = "tp_to_peak",
                name   = "返回灵虚峰",
                target = "lingxu_peak",
                posX   = 0.1,
                posY   = 0.5,
            },
            {
                id     = "tp_to_river",
                name   = "前往忘川河",
                target = "wangchuan_river",
                posX   = 0.8,
                posY   = 0.5,
                minLevel = 60,
            },
        },
        monsters = {
            { id = "mob_coast_crab",       name = "海蟹精",    level = {55, 62}, element = "WATER", exp = 700, rate = 0.3 },
            { id = "mob_coast_jellyfish",  name = "水母精",    level = {58, 65}, element = "WATER", exp = 800, rate = 0.2 },
            { id = "mob_coast_shark",      name = "鲨妖",      level = {60, 68}, element = "WATER", exp = 900, rate = 0.15 },
            { id = "mob_coast_kraken",     name = "海妖",      level = {65, 70}, element = "WATER", exp = 1200, rate = 0.05 },
        },
    },

    [M.MAP_WANGCHUAN_RIVER] = {
        id       = M.MAP_WANGCHUAN_RIVER,
        name     = "忘川河",
        desc     = "传说中的冥河，河水幽暗，两岸开满彼岸花。",
        bg       = GameConfig.Assets.SCENE_SWAMP,
        level    = {60, 75},
        type     = "field",
        npcs     = {},
        teleports = {
            {
                id     = "tp_to_coast",
                name   = "返回鸣海海岸",
                target = "minghai_coast",
                posX   = 0.1,
                posY   = 0.5,
            },
            {
                id     = "tp_to_town",
                name   = "前往田园镇",
                target = "tianyuan_town",
                posX   = 0.7,
                posY   = 0.2,
                minLevel = 65,
            },
        },
        monsters = {
            { id = "mob_river_soul",       name = "游魂",      level = {60, 68}, element = "WATER", exp = 900, rate = 0.3 },
            { id = "mob_river_banshee",    name = "女妖",      level = {62, 70}, element = "WATER", exp = 1000, rate = 0.2 },
            { id = "mob_river_reaper",     name = "死神",      level = {65, 72}, element = "GOLD",  exp = 1200, rate = 0.15 },
            { id = "mob_river_serpent",    name = "冥蛇",      level = {70, 75}, element = "WATER", exp = 1500, rate = 0.1 },
        },
    },

    [M.MAP_TIANYUAN_TOWN] = {
        id       = M.MAP_TIANYUAN_TOWN,
        name     = "田园镇",
        desc     = "天墉城外的田园小镇，民风淳朴，是通往高等级区域的必经之路。",
        bg       = GameConfig.Assets.SCENE_VILLAGE,
        level    = {45, 60},
        type     = "town",
        npcs     = {
            {
                id       = "npc_town_mayor",
                name     = "镇长",
                type     = "quest",
                icon     = GameConfig.Assets.NPC_ELDER,
                posX     = 0.5,
                posY     = 0.4,
                dialogues = {
                    "欢迎来到田园镇！这里虽然不大，但很安逸。",
                    "最近附近的山贼猖獗，你能帮忙清剿吗？",
                },
                quests   = {"main_015", "main_016"},
            },
            {
                id       = "npc_town_blacksmith",
                name     = "小镇铁匠",
                type     = "forge",
                icon     = GameConfig.Assets.NPC_BLACKSMITH,
                posX     = 0.3,
                posY     = 0.55,
                dialogues = {
                    "虽然比不上天墉城的大师，但我的打铁手艺也不差。",
                },
            },
            {
                id       = "npc_town_farmer",
                name     = "农夫",
                type     = "quest",
                icon     = GameConfig.Assets.NPC_MERCHANT,
                posX     = 0.7,
                posY     = 0.6,
                dialogues = {
                    "唉，地里的庄稼总被野兽糟蹋。",
                },
                quests   = {"side_007"},
            },
            {
                id       = "npc_town_matchmaker",
                name     = "月老",
                type     = "marriage",
                icon     = GameConfig.Assets.NPC_ELDER,
                posX     = 0.6,
                posY     = 0.3,
                dialogues = {
                    "有缘千里来相会，无缘对面不相逢。",
                    "缔结良缘，共修仙道。",
                },
            },
            {
                id       = "npc_town_baby",
                name     = "送子仙人",
                type     = "baby",
                icon     = GameConfig.Assets.NPC_MERCHANT,
                posX     = 0.2,
                posY     = 0.6,
                dialogues = {
                    "想要一个灵童陪伴修仙之路吗？",
                },
            },
            {
                id       = "npc_town_guardian",
                name     = "守护仙人",
                type     = "guardian",
                icon     = GameConfig.Assets.NPC_MASTER,
                posX     = 0.8,
                posY     = 0.35,
                dialogues = {
                    "守护之魂，只待有缘人召唤。",
                },
            },
            {
                id       = "npc_town_team",
                name     = "组队使",
                type     = "team",
                icon     = GameConfig.Assets.NPC_MERCHANT,
                posX     = 0.5,
                posY     = 0.5,
                dialogues = {
                    "修仙之路，结伴同行！",
                    "最多5人组队，获得额外战斗加成。",
                },
            },
        },
        teleports = {
            {
                id     = "tp_to_main_city",
                name   = "前往天墉城",
                target = "main_city",
                posX   = 0.0,
                posY   = 0.5,
            },
            {
                id     = "tp_to_river",
                name   = "前往忘川河",
                target = "wangchuan_river",
                posX   = 0.9,
                posY   = 0.5,
                minLevel = 60,
            },
            {
                id     = "tp_to_dungeon",
                name   = "前往九虚秘境",
                target = "jiuxu_dungeon",
                posX   = 0.0,
                posY   = 0.0,
                minLevel = 80,
            },
        },
        monsters = {},
    },

    [M.MAP_YUNMENG_TOWER] = {
        id       = M.MAP_YUNMENG_TOWER,
        name     = "云梦塔",
        desc     = "一座通天巨塔，共一百零八层，每层都有强大守护者。",
        bg       = GameConfig.Assets.SCENE_TOWER,
        level    = {60, 80},
        type     = "dungeon",
        npcs     = {},
        teleports = {
            {
                id     = "tp_to_peak",
                name   = "返回灵虚峰",
                target = "lingxu_peak",
                posX   = 0.1,
                posY   = 0.5,
            },
        },
        monsters = {
            { id = "mob_tower_soldier",    name = "塔卫兵",    level = {60, 68}, element = "GOLD",  exp = 1000, rate = 0.25 },
            { id = "mob_tower_mage",       name = "塔法师",    level = {65, 73}, element = "FIRE",  exp = 1300, rate = 0.2 },
            { id = "mob_tower_knight",     name = "塔骑士",    level = {70, 78}, element = "GOLD",  exp = 1600, rate = 0.15 },
            { id = "mob_tower_guardian",   name = "塔守护者",  level = {75, 80}, element = "EARTH", exp = 2000, rate = 0.1 },
        },
    },

    [M.MAP_JIUXU_DUNGEON] = {
        id       = M.MAP_JIUXU_DUNGEON,
        name     = "九虚秘境",
        desc     = "上古战场遗址，时空错乱，充满危险的异界生物。",
        bg       = GameConfig.Assets.SCENE_CAVE,
        level    = {80, 100},
        type     = "dungeon",
        npcs     = {},
        teleports = {
            {
                id     = "tp_to_town",
                name   = "返回田园镇",
                target = "tianyuan_town",
                posX   = 0.1,
                posY   = 0.5,
            },
            {
                id     = "tp_to_kunlun",
                name   = "前往昆仑山脉",
                target = "kunlun_mountain",
                posX   = 0.8,
                posY   = 0.5,
                minLevel = 100,
            },
        },
        monsters = {
            { id = "mob_jiuxu_phantom",    name = "虚空魅影",  level = {80, 88}, element = "WATER", exp = 2500, rate = 0.25 },
            { id = "mob_jiuxu_demon",      name = "异界恶魔",  level = {85, 92}, element = "FIRE",  exp = 3000, rate = 0.2 },
            { id = "mob_jiuxu_beast",      name = "虚空兽",    level = {90, 97}, element = "EARTH", exp = 4000, rate = 0.15 },
            { id = "mob_jiuxu_dragon",     name = "深渊龙",    level = {95, 100}, element = "FIRE",  exp = 5000, rate = 0.05 },
        },
    },

    [M.MAP_KUNLUN_MOUNTAIN] = {
        id       = M.MAP_KUNLUN_MOUNTAIN,
        name     = "昆仑山脉",
        desc     = "仙界的屋脊，灵气最为浓郁的修炼圣地，也是最终BOSS的巢穴所在。",
        bg       = GameConfig.Assets.SCENE_MOUNTAIN,
        level    = {100, 150},
        type     = "field",
        npcs     = {
            {
                id       = "npc_kunlun_elder",
                name     = "昆仑老祖",
                type     = "quest",
                icon     = GameConfig.Assets.NPC_MASTER,
                posX     = 0.5,
                posY     = 0.3,
                dialogues = {
                    "你能走到这里，已是修仙界的不世之才。",
                    "昆仑之巅有最终试炼，通过后可飞升成仙。",
                },
                quests   = {"main_017", "main_018", "main_019", "main_020"},
            },
            {
                id       = "npc_kunlun_nascent",
                name     = "元婴真人",
                type     = "nascent",
                icon     = GameConfig.Assets.NPC_MASTER,
                posX     = 0.7,
                posY     = 0.4,
                dialogues = {
                    "飞升之后，元婴之道才是真正的开始。",
                    "修炼元婴，可以大幅提升你的实力。",
                },
            },
        },
        teleports = {
            {
                id     = "tp_to_main_city",
                name   = "返回天墉城",
                target = "main_city",
                posX   = 0.1,
                posY   = 0.5,
            },
            {
                id     = "tp_to_jiuxu",
                name   = "前往九虚秘境",
                target = "jiuxu_dungeon",
                posX   = 0.2,
                posY   = 0.8,
            },
            {
                id       = "tp_to_fairy_realm",
                name     = "飞升仙界",
                target   = "fairy_realm",
                posX     = 0.8,
                posY     = 0.2,
                minLevel = 130,
            },
        },
        monsters = {
            { id = "mob_kunlun_fairy",     name = "昆仑仙子",  level = {100, 110}, element = "WOOD",  exp = 5000, rate = 0.25 },
            { id = "mob_kunlun_guardian",  name = "守护巨灵",  level = {105, 120}, element = "EARTH", exp = 6000, rate = 0.2 },
            { id = "mob_kunlun_dragon",    name = "冰霜巨龙",  level = {110, 130}, element = "WATER", exp = 8000, rate = 0.1 },
            { id = "mob_kunlun_phoenix",   name = "火凤凰",    level = {120, 140}, element = "FIRE",  exp = 10000, rate = 0.05 },
            { id = "mob_kunlun_ancient",   name = "上古魔神",  level = {130, 150}, element = "GOLD",  exp = 15000, rate = 0.02 },
        },
    },

    -- ============================================================================
    -- 仙界地图（飞升后130级+）
    -- ============================================================================
    [M.MAP_FAIRY_REALM] = {
        id       = M.MAP_FAIRY_REALM,
        name     = "仙界",
        desc     = "飞升后的仙界，灵气充沛，遍地仙草灵石，也有更强大的仙界妖兽",
        bg       = GameConfig.Assets.SCENE_CITY,
        level    = {130, 180},
        type     = "field",
        npcs     = {
            {
                id       = "npc_fairy_elder",
                name     = "仙界长老",
                type     = "quest",
                icon     = GameConfig.Assets.NPC_MASTER,
                posX     = 0.3,
                posY     = 0.4,
                dialogues = {
                    "欢迎来到仙界，飞升只是修仙路的开始。",
                    "仙界有更强大的对手等着你，也有更珍贵的机缘。",
                },
                quests   = {
                    "main_079", "main_080", "main_081", "main_082", "main_083",
                    "main_084", "main_085", "main_086", "main_087", "main_088",
                    "main_089", "main_090", "main_091", "main_092", "main_093",
                    "main_094", "main_095", "main_096", "main_097", "main_098",
                },
            },
            {
                id       = "npc_fairy_task",
                name     = "仙务使",
                type     = "fairy_task",
                icon     = GameConfig.Assets.NPC_MERCHANT,
                posX     = 0.6,
                posY     = 0.5,
                dialogues = {
                    "仙界每天都有新的仙务需要处理。",
                    "完成仙务可获得仙石和仙界贡献。",
                },
            },
            {
                id       = "npc_fairy_weapon",
                name     = "仙器师",
                type     = "fairy_weapon",
                icon     = GameConfig.Assets.NPC_BLACKSMITH,
                posX     = 0.4,
                posY     = 0.6,
                dialogues = {
                    "仙器与凡器不同，需要仙石和仙灵之气来锻造。",
                    "想要强大的仙器就来找我吧！",
                },
            },
        },
        teleports = {
            { id = "tp_fairy_back", name = "返回昆仑山脉", target = "kunlun_mountain", posX = 0.1, posY = 0.5, minLevel = 130 },
            { id = "tp_fairy_palace", name = "前往仙宫", target = "fairy_palace", posX = 0.8, posY = 0.3, minLevel = 140 },
        },
        monsters = {
            { id = "mob_wolf",    name = "仙界灵兽",  level = {130, 150}, element = "GOLD",  exp = 15000, rate = 0.3 },
            { id = "mob_fox",     name = "仙狐",      level = {135, 155}, element = "FIRE",  exp = 18000, rate = 0.25 },
            { id = "mob_snake",   name = "仙蛇",      level = {140, 160}, element = "WATER", exp = 20000, rate = 0.2 },
            { id = "mob_bandit",  name = "仙匪",      level = {145, 170}, element = "EARTH", exp = 25000, rate = 0.15 },
        },
    },
    [M.MAP_FAIRY_PALACE] = {
        id       = M.MAP_FAIRY_PALACE,
        name     = "仙宫",
        desc     = "仙界的核心宫殿，住着最强大的仙尊，也是最终挑战之地",
        bg       = GameConfig.Assets.SCENE_CITY,
        level    = {140, 200},
        type     = "dungeon",
        npcs     = {},
        teleports = {
            { id = "tp_fairy_realm_back", name = "返回仙界", target = "fairy_realm", posX = 0.1, posY = 0.5 },
        },
        monsters = {
            { id = "mob_wolf",   name = "仙宫守卫", level = {140, 160}, element = "GOLD",  exp = 30000, rate = 0.3 },
            { id = "mob_fox",    name = "仙宫法师", level = {145, 165}, element = "FIRE",  exp = 35000, rate = 0.25 },
            { id = "mob_snake",  name = "仙宫圣兽", level = {150, 180}, element = "WATER", exp = 40000, rate = 0.1 },
        },
    },

    -- ============================================================================
    -- 五神山修炼地图（50级+）
    -- ============================================================================
    [M.MAP_WSS_GOLD] = {
        id       = M.MAP_WSS_GOLD,
        name     = "金山（修炼）",
        desc     = "昆仑山脉金灵气汇聚之地，修习可大幅提升法术攻击",
        bg       = GameConfig.Assets.SCENE_CITY,
        level    = {50, 150},
        type     = "field",
        npcs     = {},
        teleports = {
            { id = "tp_wss_gold_back", name = "返回天墉城", target = "main_city", posX = 0.1, posY = 0.5, },
        },
        monsters = {
            { id = "mob_wolf", name = "金灵兽", level = {50, 90}, element = "GOLD", exp = 800, rate = 0.6 },
            { id = "mob_fox",  name = "金山狐", level = {55, 95}, element = "FIRE", exp = 1000, rate = 0.4 },
        },
    },
    [M.MAP_WSS_WOOD] = {
        id       = M.MAP_WSS_WOOD,
        name     = "木山（修炼）",
        desc     = "灵虚峰木灵气浓郁之地，修习可大幅提升气血上限",
        bg       = GameConfig.Assets.SCENE_FOREST,
        level    = {50, 150},
        type     = "field",
        npcs     = {},
        teleports = {
            { id = "tp_wss_wood_back", name = "返回天墉城", target = "main_city", posX = 0.1, posY = 0.5, },
        },
        monsters = {
            { id = "mob_fox",   name = "木灵兽", level = {50, 90}, element = "WOOD", exp = 800, rate = 0.6 },
            { id = "mob_rabbit", name = "木兔精", level = {55, 85}, element = "WOOD", exp = 700, rate = 0.4 },
        },
    },
    [M.MAP_WSS_WATER] = {
        id       = M.MAP_WSS_WATER,
        name     = "水山（修炼）",
        desc     = "鸣海海岸水灵气汇聚之地，修习可大幅提升防御力",
        bg       = GameConfig.Assets.SCENE_COAST,
        level    = {55, 150},
        type     = "field",
        npcs     = {},
        teleports = {
            { id = "tp_wss_water_back", name = "返回天墉城", target = "main_city", posX = 0.1, posY = 0.5, },
        },
        monsters = {
            { id = "mob_snake",  name = "水灵兽", level = {55, 95}, element = "WATER", exp = 900, rate = 0.6 },
            { id = "mob_wolf",   name = "水狼妖", level = {58, 90}, element = "WATER", exp = 850, rate = 0.4 },
        },
    },
    [M.MAP_WSS_FIRE] = {
        id       = M.MAP_WSS_FIRE,
        name     = "火山（修炼）",
        desc     = "龙泉洞窟火灵气沸腾之地，修习可大幅提升速度",
        bg       = GameConfig.Assets.SCENE_CAVE,
        level    = {60, 150},
        type     = "field",
        npcs     = {},
        teleports = {
            { id = "tp_wss_fire_back", name = "返回天墉城", target = "main_city", posX = 0.1, posY = 0.5, },
        },
        monsters = {
            { id = "mob_fox",  name = "火灵兽", level = {60, 100}, element = "FIRE", exp = 1000, rate = 0.6 },
            { id = "mob_wolf", name = "炎狼妖", level = {62, 100}, element = "FIRE", exp = 1100, rate = 0.4 },
        },
    },
    [M.MAP_WSS_EARTH] = {
        id       = M.MAP_WSS_EARTH,
        name     = "土山（修炼）",
        desc     = "云梦沼泽土灵气浑厚之地，修习可大幅提升物理攻击",
        bg       = GameConfig.Assets.SCENE_SWAMP,
        level    = {60, 150},
        type     = "field",
        npcs     = {},
        teleports = {
            { id = "tp_wss_earth_back", name = "返回天墉城", target = "main_city", posX = 0.1, posY = 0.5, },
        },
        monsters = {
            { id = "mob_wolf",  name = "土灵兽", level = {60, 100}, element = "EARTH", exp = 1000, rate = 0.6 },
            { id = "mob_snake", name = "岩蛇妖", level = {65, 100}, element = "EARTH", exp = 1200, rate = 0.4 },
        },
    },
}

-- 有序地图列表：供寻路/传送 UI 按主线进度稳定遍历，避免 pairs 无序导致地图切换体验不一致。
M.MapList = {
    M.MAP_STARTER_VILLAGE,
    M.MAP_STARTER_FIELD,
    M.MAP_MAIN_CITY,
    M.MAP_QINGQIU_FOREST,
    M.MAP_LONGQUAN_CAVE,
    M.MAP_YUNMENG_SWAMP,
    M.MAP_JIANGE_FALLS,
    M.MAP_POYUN_TEMPLE,
    M.MAP_LINGXU_PEAK,
    M.MAP_MINGHAI_COAST,
    M.MAP_WANGCHUAN_RIVER,
    M.MAP_TIANYUAN_TOWN,
    M.MAP_YUNMENG_TOWER,
    M.MAP_JIUXU_DUNGEON,
    M.MAP_KUNLUN_MOUNTAIN,
    M.MAP_FAIRY_REALM,
    M.MAP_FAIRY_PALACE,
    M.MAP_WSS_GOLD,
    M.MAP_WSS_WOOD,
    M.MAP_WSS_WATER,
    M.MAP_WSS_FIRE,
    M.MAP_WSS_EARTH,
}

-- ============================================================================
-- 辅助函数
-- ============================================================================

function M.GetMap(mapId)
    return M.Maps[mapId]
end

function M.GetNPC(mapId, npcId)
    local map = M.Maps[mapId]
    if not map then return nil end
    for _, npc in ipairs(map.npcs) do
        if npc.id == npcId then
            return npc
        end
    end
    return nil
end

--- 在所有地图中查找NPC所在的地图，返回 mapId, npc
--- @param npcId string
--- @return string|nil mapId, table|nil npc
function M.FindNPCMap(npcId)
    if npcId == nil then return nil, nil end

    -- 按有序地图列表查找，保证寻路多次调用结果稳定。
    for _, mapId in ipairs(M.MapList) do
        local map = M.Maps[mapId]
        if map and map.npcs then
            for _, npc in ipairs(map.npcs) do
                if npc.id == npcId then
                    return mapId, npc
                end
            end
        end
    end

    -- 兼容后续动态追加但忘记写入 MapList 的地图。
    for mapId, map in pairs(M.Maps) do
        if map.npcs then
            for _, npc in ipairs(map.npcs) do
                if npc.id == npcId then
                    return mapId, npc
                end
            end
        end
    end
    return nil, nil
end

--- 获取地图可刷新的怪物列表
function M.GetMapMonsters(mapId)
    local map = M.Maps[mapId]
    if not map then return {} end
    return map.monsters or {}
end

--- 根据玩家等级推荐地图
function M.GetRecommendedMap(playerLevel)
    local candidates = {}
    for mapId, map in pairs(M.Maps) do
        local minLvl, maxLvl = map.level[1], map.level[2]
        if playerLevel >= minLvl and playerLevel <= maxLvl then
            table.insert(candidates, map)
        end
    end
    if #candidates == 0 then
        for mapId, map in pairs(M.Maps) do
            table.insert(candidates, map)
        end
    end
    table.sort(candidates, function(a, b)
        local aDiff = math.abs(a.level[1] - playerLevel)
        local bDiff = math.abs(b.level[1] - playerLevel)
        return aDiff < bDiff
    end)
    return candidates[1]
end

return M

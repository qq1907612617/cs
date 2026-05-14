-- ============================================================================
-- QuestData.lua - 任务数据定义（完整版 1-150级）
-- 主线12章60+任务 / 支线35个 / 日常8个 / 活跃度奖励
-- ============================================================================

local M = {}

M.QuestType = {
    MAIN    = "main",
    SIDE    = "side",
    DAILY   = "daily",
    EVENT   = "event",
}

M.QuestStatus = {
    LOCKED      = 0,
    AVAILABLE   = 1,
    ACTIVE      = 2,
    COMPLETED   = 3,
    CLAIMED     = 4,
}

M.ObjectiveType = {
    TALK_NPC         = "talk_npc",
    KILL_MONSTER     = "kill_monster",
    COLLECT_ITEM     = "collect_item",
    REACH_LEVEL      = "reach_level",
    EQUIP_ITEM       = "equip_item",
    WIN_BATTLE       = "win_battle",
    EXPLORE_MAP      = "explore_map",
    UPGRADE_SKILL    = "upgrade_skill",
    CATCH_PET        = "catch_pet",
    UPGRADE_MERIDIAN = "upgrade_meridian",
    CRAFT_EQUIP      = "craft_equip",
    JOIN_GUILD       = "join_guild",
    ARENA_BATTLE     = "arena_battle",
}

-- ============================================================================
-- 主线任务（12章 60个，覆盖1-150级）
-- ============================================================================
M.MainQuests = {

    -- === 第1章：桃源初醒 Lv.1-10 ===
    {
        id = "main_001", chapter = 1, chapterName = "桃源初醒",
        name = "醒来之后", desc = "你从昏迷中醒来，发现自己躺在桃源村的草屋中。外面传来嘈杂声，似乎出了什么事。先和屋外的村民聊聊。",
        requireLevel = 1, preQuest = nil,
        npcId = "npc_elder",
        objectives = { { type = "talk_npc", target = "npc_elder", targetName = "村长老人", count = 1 } },
        rewards = { exp = 100, silver = 200 },
    },
    {
        id = "main_002", chapter = 1, chapterName = "桃源初醒",
        name = "村外的麻烦", desc = "村长告诉你，最近村外的山兔成精了，把庄稼都啃光了。请你帮忙消灭10只山兔精。",
        requireLevel = 1, preQuest = "main_001",
        npcId = "npc_elder",
        objectives = { { type = "kill_monster", target = "mob_rabbit", targetName = "山兔精", count = 10 } },
        rewards = { exp = 300, silver = 500, items = { { id = "potion_hp_s", count = 3 } } },
    },
    {
        id = "main_003", chapter = 1, chapterName = "桃源初醒",
        name = "习武防身", desc = "猎户张大山的女儿被狐妖抓走了。他答应如果你帮忙救人，就教你战斗技巧。先去找他学艺。",
        requireLevel = 2, preQuest = "main_002",
        npcId = "npc_elder",
        objectives = { { type = "talk_npc", target = "npc_elder", targetName = "村长老人", count = 1 } },
        rewards = { exp = 500, silver = 800 },
    },
    {
        id = "main_004", chapter = 1, chapterName = "桃源初醒",
        name = "狐妖作乱", desc = "在村外的竹林里找到了狐妖的巢穴。击败5只狐妖，救出张大山的女儿。",
        requireLevel = 3, preQuest = "main_003",
        npcId = "npc_elder",
        objectives = { { type = "kill_monster", target = "mob_fox", targetName = "狐妖", count = 5 } },
        rewards = { exp = 800, silver = 1200 },
    },
    {
        id = "main_005", chapter = 1, chapterName = "桃源初醒",
        name = "第一只宠物", desc = "张大山为了感谢你，决定送给你一只幼狼作为伙伴。去找他领取你的第一只宠物。",
        requireLevel = 5, preQuest = "main_004",
        npcId = "npc_elder",
        objectives = { { type = "talk_npc", target = "npc_elder", targetName = "猎户张大山", count = 1 } },
        rewards = { exp = 1000, silver = 2000 },
    },
    {
        id = "main_006", chapter = 1, chapterName = "桃源初醒",
        name = "蛇祸", desc = "村外溪边的水蛇妖越来越多，已经伤了几个村民。去清理15条蛇妖。",
        requireLevel = 6, preQuest = "main_005",
        npcId = "npc_elder",
        objectives = { { type = "kill_monster", target = "mob_snake", targetName = "蛇妖", count = 15 } },
        rewards = { exp = 1500, silver = 2500 },
    },
    {
        id = "main_007", chapter = 1, chapterName = "桃源初醒",
        name = "前往天墉城", desc = "村长说你的修为已经小有所成，建议你去天墉城拜入仙门。通过村外的传送阵前往主城。",
        requireLevel = 8, preQuest = "main_006",
        npcId = "npc_elder",
        objectives = { { type = "explore_map", target = "main_city", targetName = "天墉城", count = 1 } },
        rewards = { exp = 2000, silver = 4000 },
    },
    {
        id = "main_008", chapter = 1, chapterName = "桃源初醒",
        name = "拜师学艺", desc = "来到天墉城，前往城中的问道堂拜见师尊，选择你的修行门派。",
        requireLevel = 10, preQuest = "main_007",
        npcId = "npc_master",
        objectives = { { type = "talk_npc", target = "npc_master", targetName = "问道堂师尊", count = 1 } },
        rewards = { exp = 3000, silver = 5000, items = { { id = "potion_hp_s", count = 5 } } },
    },

    -- === 第2章：初入仙门 Lv.10-20 ===
    {
        id = "main_009", chapter = 2, chapterName = "初入仙门",
        name = "入门试炼", desc = "师尊交给你第一个任务：去天墉城外的荒野击败10只狼妖，证明你的实力。",
        requireLevel = 10, preQuest = "main_008",
        npcId = "npc_sword_sage",
        objectives = { { type = "kill_monster", target = "mob_wolf", targetName = "狼妖", count = 10 } },
        rewards = { exp = 4000, silver = 6000 },
    },
    {
        id = "main_010", chapter = 2, chapterName = "初入仙门",
        name = "学习技能", desc = "师尊说你的根基不错，该学习第一个真正的仙术了。去找技能导师学习技能。",
        requireLevel = 11, preQuest = "main_009",
        npcId = "npc_sword_sage",
        objectives = { { type = "upgrade_skill", target = "any", targetName = "学习技能", count = 1 } },
        rewards = { exp = 3000, silver = 5000 },
    },
    {
        id = "main_011", chapter = 2, chapterName = "初入仙门",
        name = "装备初成", desc = "铁匠铺的王师傅可以帮你打造一把像样的武器。去找他打造一件装备。",
        requireLevel = 12, preQuest = "main_010",
        npcId = "npc_peak_elder",
        objectives = { { type = "equip_item", target = "any", targetName = "装备武器", count = 1 } },
        rewards = { exp = 3500, silver = 6000, items = { { id = "potion_mp_s", count = 3 } } },
    },
    {
        id = "main_012", chapter = 2, chapterName = "初入仙门",
        name = "妖兽横行", desc = "天墉城附近出现了一伙厉害的妖兽，击败20只妖兽保护过路的商队。",
        requireLevel = 13, preQuest = "main_011",
        npcId = "npc_peak_elder",
        objectives = { { type = "kill_monster", target = "any", targetName = "妖兽", count = 20 } },
        rewards = { exp = 5000, silver = 8000 },
    },
    {
        id = "main_013", chapter = 2, chapterName = "初入仙门",
        name = "捉宠入门", desc = "师兄给了你一个封印壶，说野外有些灵兽可以收服为宠物。去捕捉一只宠物。",
        requireLevel = 14, preQuest = "main_012",
        npcId = "npc_peak_elder",
        objectives = { { type = "catch_pet", target = "any", targetName = "捕捉宠物", count = 1 } },
        rewards = { exp = 4000, silver = 7000, items = { { id = "seal_pot", count = 3 } } },
    },
    {
        id = "main_014", chapter = 2, chapterName = "初入仙门",
        name = "经脉初通", desc = "师尊教你打坐修炼经脉之法。尝试修炼一次经脉。",
        requireLevel = 15, preQuest = "main_013",
        npcId = "npc_coast_fisher",
        objectives = { { type = "upgrade_meridian", target = "any", targetName = "修炼经脉", count = 1 } },
        rewards = { exp = 6000, silver = 10000 },
    },
    {
        id = "main_015", chapter = 2, chapterName = "初入仙门",
        name = "驰援邻村", desc = "隔壁清风村遭到妖兽袭击！快速前去支援，击败来犯之敌。",
        requireLevel = 16, preQuest = "main_014",
        npcId = "npc_town_mayor",
        objectives = { { type = "win_battle", target = "any", targetName = "支援战斗", count = 3 } },
        rewards = { exp = 7000, silver = 12000 },
    },
    {
        id = "main_016", chapter = 2, chapterName = "初入仙门",
        name = "缉拿妖首", desc = "打探到这群妖兽的首领是一只狼王，躲在荒野深处。去击败它。",
        requireLevel = 18, preQuest = "main_015",
        npcId = "npc_town_mayor",
        objectives = { { type = "kill_monster", target = "any", targetName = "狼王", count = 1 } },
        rewards = { exp = 10000, silver = 18000, items = { { id = "equip_weapon_common", count = 1 } } },
    },

    -- === 第3章：风云际会 Lv.20-30 ===
    {
        id = "main_017", chapter = 3, chapterName = "风云际会",
        name = "比武大会", desc = "天墉城举办三年一度的比武大会，师尊推荐你参加。先报名参赛。",
        requireLevel = 20, preQuest = "main_016",
        npcId = "npc_kunlun_elder",
        objectives = { { type = "win_battle", target = "any", targetName = "比武获胜", count = 3 } },
        rewards = { exp = 12000, silver = 20000 },
    },
    {
        id = "main_018", chapter = 3, chapterName = "风云际会",
        name = "小有名气", desc = "你在比武大会上崭露头角，引起了一些江湖人士的注意。有人托你调查天墉城附近的山贼。",
        requireLevel = 21, preQuest = "main_017",
        npcId = "npc_kunlun_elder",
        objectives = { { type = "kill_monster", target = "any", targetName = "山贼", count = 15 } },
        rewards = { exp = 14000, silver = 25000 },
    },
    {
        id = "main_019", chapter = 3, chapterName = "风云际会",
        name = "结识仙友", desc = "在调查中山贼时，你遇到了一位神秘的道友。他建议你去社交广场结识更多修仙者。",
        requireLevel = 22, preQuest = "main_018",
        npcId = "npc_kunlun_elder",
        objectives = { { type = "talk_npc", target = "npc_kunlun_elder", targetName = "昆仑老祖", count = 1 } },
        rewards = { exp = 10000, silver = 20000 },
    },
    {
        id = "main_020", chapter = 3, chapterName = "风云际会",
        name = "妖丹妙用", desc = "你了解到妖丹可以用来炼制丹药。收集20颗妖丹交给炼丹师。",
        requireLevel = 23, preQuest = "main_019",
        npcId = "npc_kunlun_elder",
        objectives = { { type = "collect_item", target = "herb", targetName = "妖丹", count = 20 } },
        rewards = { exp = 16000, silver = 28000, items = { { id = "pill_exp", count = 2 } } },
    },
    {
        id = "main_021", chapter = 3, chapterName = "风云际会",
        name = "强化装备", desc = "铁匠王师傅教你如何强化装备。将一件装备强化到+3。",
        requireLevel = 25, preQuest = "main_020",
        npcId = "npc_master",
        objectives = { { type = "equip_item", target = "any", targetName = "强化装备", count = 1 } },
        rewards = { exp = 20000, silver = 35000, items = { { id = "mat_iron", count = 10 } } },
    },
    {
        id = "main_022", chapter = 3, chapterName = "风云际会",
        name = "密林探秘", desc = "天墉城东边的密林深处出现了异象。师尊派你去调查，击败密林中的所有怪物。",
        requireLevel = 26, preQuest = "main_021",
        npcId = "npc_master",
        objectives = { { type = "win_battle", target = "any", targetName = "密林战斗", count = 5 } },
        rewards = { exp = 25000, silver = 40000 },
    },
    {
        id = "main_023", chapter = 3, chapterName = "风云际会",
        name = "遗迹之谜", desc = "在密林深处发现了一座上古遗迹。遗迹中的怪物格外强大，击败30只遗迹守卫。",
        requireLevel = 28, preQuest = "main_022",
        npcId = "npc_master",
        objectives = { { type = "kill_monster", target = "any", targetName = "遗迹守卫", count = 30 } },
        rewards = { exp = 30000, silver = 50000, items = { { id = "mat_core", count = 3 } } },
    },

    -- === 第4章：魔影初现 Lv.30-40 ===
    {
        id = "main_024", chapter = 4, chapterName = "魔影初现",
        name = "异变突生", desc = "师尊紧急召见你。北方魔教蠢蠢欲动，边境已出现魔化妖兽。令你火速前往调查。",
        requireLevel = 30, preQuest = "main_023",
        npcId = "npc_master",
        objectives = { { type = "talk_npc", target = "npc_master", targetName = "师尊", count = 1 } },
        rewards = { exp = 30000, silver = 50000 },
    },
    {
        id = "main_025", chapter = 4, chapterName = "魔影初现",
        name = "边境告急", desc = "边境的守军已经快撑不住了。击败30只魔化妖兽，稳住战线。",
        requireLevel = 32, preQuest = "main_024",
        npcId = "npc_master",
        objectives = { { type = "kill_monster", target = "any", targetName = "魔化妖兽", count = 30 } },
        rewards = { exp = 40000, silver = 60000 },
    },
    {
        id = "main_026", chapter = 4, chapterName = "魔影初现",
        name = "魔教细作", desc = "发现天墉城内混入了魔教细作！找到并揭发他们。",
        requireLevel = 33, preQuest = "main_025",
        npcId = "npc_master",
        objectives = { { type = "talk_npc", target = "npc_master", targetName = "调查细作", count = 3 } },
        rewards = { exp = 35000, silver = 55000 },
    },
    {
        id = "main_027", chapter = 4, chapterName = "魔影初现",
        name = "邪教祭坛", desc = "魔教在城外建立了祭坛，不断召唤魔物。摧毁祭坛需要击败守护的魔教护法。",
        requireLevel = 34, preQuest = "main_026",
        npcId = "npc_master",
        objectives = { { type = "win_battle", target = "any", targetName = "挑战护法", count = 3 } },
        rewards = { exp = 50000, silver = 80000, items = { { id = "mat_spirit", count = 3 } } },
    },
    {
        id = "main_028", chapter = 4, chapterName = "魔影初现",
        name = "净化魔气", desc = "祭坛虽然被摧毁了，但残留的魔气还在蔓延。收集30份净化符咒净化这片土地。",
        requireLevel = 36, preQuest = "main_027",
        npcId = "npc_master",
        objectives = { { type = "collect_item", target = "herb", targetName = "净化符咒", count = 30 } },
        rewards = { exp = 60000, silver = 100000 },
    },
    {
        id = "main_029", chapter = 4, chapterName = "魔影初现",
        name = "魔教头目", desc = "情报显示魔教这次行动的头目就藏在落日沙漠中。前往沙漠追捕他。",
        requireLevel = 38, preQuest = "main_028",
        npcId = "npc_master",
        objectives = { { type = "explore_map", target = "starter_field", targetName = "落日沙漠", count = 1 } },
        rewards = { exp = 70000, silver = 120000 },
    },
    {
        id = "main_030", chapter = 4, chapterName = "魔影初现",
        name = "沙漠激战", desc = "魔教头目豢养了大量的沙漠毒蝎。击败40只毒蝎，打通前往头目藏身处的道路。",
        requireLevel = 40, preQuest = "main_029",
        npcId = "npc_master",
        objectives = { { type = "kill_monster", target = "any", targetName = "沙漠毒蝎", count = 40 } },
        rewards = { exp = 100000, silver = 180000, items = { { id = "equip_armor_common", count = 1 } } },
    },

    -- === 第5章：落日烽烟 Lv.40-55 ===
    {
        id = "main_031", chapter = 5, chapterName = "落日烽烟",
        name = "风沙古城", desc = "追踪魔教头目来到了一座废弃的古城。古城中似乎有宝藏，也暗藏杀机。",
        requireLevel = 42, preQuest = "main_030",
        npcId = "npc_master",
        objectives = { { type = "talk_npc", target = "npc_master", targetName = "古城探索", count = 3 } },
        rewards = { exp = 120000, silver = 200000 },
    },
    {
        id = "main_032", chapter = 5, chapterName = "落日烽烟",
        name = "古城机关", desc = "古城中遍布机关陷阱。突破三道机关封锁。",
        requireLevel = 44, preQuest = "main_031",
        npcId = "npc_master",
        objectives = { { type = "win_battle", target = "any", targetName = "突破机关", count = 3 } },
        rewards = { exp = 150000, silver = 250000 },
    },
    {
        id = "main_033", chapter = 5, chapterName = "落日烽烟",
        name = "血战群魔", desc = "古城深处有大量妖魔盘踞。击败50只妖魔，清扫出一条安全通道。",
        requireLevel = 46, preQuest = "main_032",
        npcId = "npc_master",
        objectives = { { type = "kill_monster", target = "any", targetName = "古城妖魔", count = 50 } },
        rewards = { exp = 200000, silver = 350000 },
    },
    {
        id = "main_034", chapter = 5, chapterName = "落日烽烟",
        name = "古城秘宝", desc = "在古城中发现了一件上古神器（碎片）。师尊说这可能与魔教的阴谋有关。",
        requireLevel = 48, preQuest = "main_033",
        npcId = "npc_master",
        objectives = { { type = "collect_item", target = "herb", targetName = "神器碎片", count = 5 } },
        rewards = { exp = 250000, silver = 400000 },
    },
    {
        id = "main_035", chapter = 5, chapterName = "落日烽烟",
        name = "魔教护法", desc = "魔教护法现身古城，要夺回神器碎片。击败他！",
        requireLevel = 50, preQuest = "main_034",
        npcId = "npc_master",
        objectives = { { type = "kill_monster", target = "any", targetName = "魔教护法", count = 1 } },
        rewards = { exp = 300000, silver = 500000, items = { { id = "mat_spirit", count = 5 } } },
    },
    {
        id = "main_036", chapter = 5, chapterName = "落日烽烟",
        name = "凯旋而归", desc = "带着神器碎片和击败魔教护法的消息返回天墉城向师尊复命。",
        requireLevel = 52, preQuest = "main_035",
        npcId = "npc_master",
        objectives = { { type = "talk_npc", target = "npc_master", targetName = "复命", count = 1 } },
        rewards = { exp = 350000, silver = 600000 },
    },
    {
        id = "main_037", chapter = 5, chapterName = "落日烽烟",
        name = "论功行赏", desc = "师尊对你的表现非常满意，授予你新的称号并传授更高深的法术。",
        requireLevel = 55, preQuest = "main_036",
        npcId = "npc_master",
        objectives = { { type = "upgrade_skill", target = "any", targetName = "学习新法术", count = 1 } },
        rewards = { exp = 400000, silver = 700000, items = { { id = "equip_weapon_epic", count = 1 } } },
    },

    -- === 第6章：冰封雪域 Lv.55-70 ===
    {
        id = "main_038", chapter = 6, chapterName = "冰封雪域",
        name = "北境告急", desc = "北方雪域传来急报，有上古冰兽冲破封印，正在袭击边境村落。师尊派你率队北上支援。",
        requireLevel = 55, preQuest = "main_037",
        npcId = "npc_master",
        objectives = { { type = "talk_npc", target = "npc_master", targetName = "接取军令", count = 1 } },
        rewards = { exp = 400000, silver = 700000 },
    },
    {
        id = "main_039", chapter = 6, chapterName = "冰封雪域",
        name = "雪地行军", desc = "前往北境的道路被暴风雪阻断。击败沿途的冰兽，打通道路。",
        requireLevel = 56, preQuest = "main_038",
        npcId = "npc_master",
        objectives = { { type = "kill_monster", target = "any", targetName = "冰兽", count = 40 } },
        rewards = { exp = 500000, silver = 800000 },
    },
    {
        id = "main_040", chapter = 6, chapterName = "冰封雪域",
        name = "冰晶矿脉", desc = "发现雪山下有丰富的冰晶矿脉，可以打造强大的冰系装备。采集20块冰晶矿石。",
        requireLevel = 58, preQuest = "main_039",
        npcId = "npc_master",
        objectives = { { type = "collect_item", target = "herb", targetName = "冰晶矿石", count = 20 } },
        rewards = { exp = 600000, silver = 1000000, items = { { id = "mat_core", count = 8 } } },
    },
    {
        id = "main_041", chapter = 6, chapterName = "冰封雪域",
        name = "冰原阻击战", desc = "大批冰兽从北方涌来。守住冰原防线，击败60只冰兽。",
        requireLevel = 60, preQuest = "main_040",
        npcId = "npc_master",
        objectives = { { type = "win_battle", target = "any", targetName = "冰原战斗", count = 5 } },
        rewards = { exp = 800000, silver = 1200000 },
    },
    {
        id = "main_042", chapter = 6, chapterName = "冰封雪域",
        name = "冰晶宫殿", desc = "冰兽的源头是一座冰晶宫殿。闯入宫殿，找到控制冰兽的核心法阵。",
        requireLevel = 62, preQuest = "main_041",
        npcId = "npc_master",
        objectives = { { type = "explore_map", target = "starter_field", targetName = "冰晶宫殿", count = 1 } },
        rewards = { exp = 1000000, silver = 1500000 },
    },
    {
        id = "main_043", chapter = 6, chapterName = "冰封雪域",
        name = "冰兽之王", desc = "在宫殿深处遇到了冰兽之王——一头巨大的冰晶巨兽。击败它！",
        requireLevel = 65, preQuest = "main_042",
        npcId = "npc_master",
        objectives = { { type = "kill_monster", target = "any", targetName = "冰兽之王", count = 1 } },
        rewards = { exp = 1500000, silver = 2000000, items = { { id = "mat_spirit", count = 8 } } },
    },
    {
        id = "main_044", chapter = 6, chapterName = "冰封雪域",
        name = "封印法阵", desc = "摧毁了冰兽之王后，需要重新封印冰晶宫殿的力量源泉。完成封印仪式。",
        requireLevel = 68, preQuest = "main_043",
        npcId = "npc_master",
        objectives = { { type = "talk_npc", target = "npc_master", targetName = "封印仪式", count = 1 } },
        rewards = { exp = 2000000, silver = 3000000 },
    },
    {
        id = "main_045", chapter = 6, chapterName = "冰封雪域",
        name = "北境英雄", desc = "成功封印冰晶宫殿，北境恢复了宁静。当地百姓为你立了功德碑。返回天墉城。",
        requireLevel = 70, preQuest = "main_044",
        npcId = "npc_master",
        objectives = { { type = "talk_npc", target = "npc_master", targetName = "班师回朝", count = 1 } },
        rewards = { exp = 2500000, silver = 3500000, items = { { id = "equip_armor_epic", count = 1 } } },
    },

    -- === 第7章：幽冥深渊 Lv.70-90 ===
    {
        id = "main_046", chapter = 7, chapterName = "幽冥深渊",
        name = "幽冥异动", desc = "天墉城地下突然裂开一道深渊，阴气冲天。师尊说这是通往幽冥界的裂缝。",
        requireLevel = 72, preQuest = "main_045",
        npcId = "npc_master",
        objectives = { { type = "talk_npc", target = "npc_master", targetName = "调查裂缝", count = 1 } },
        rewards = { exp = 3000000, silver = 4000000 },
    },
    {
        id = "main_047", chapter = 7, chapterName = "幽冥深渊",
        name = "深入幽冥", desc = "裂缝中不断涌出幽冥鬼物。你必须进入裂缝，关闭幽冥之门。",
        requireLevel = 74, preQuest = "main_046",
        npcId = "npc_master",
        objectives = { { type = "kill_monster", target = "any", targetName = "幽冥鬼物", count = 50 } },
        rewards = { exp = 3500000, silver = 5000000 },
    },
    {
        id = "main_048", chapter = 7, chapterName = "幽冥深渊",
        name = "亡灵军势", desc = "幽冥界派出了亡灵军团。击败60名亡灵士兵，阻止它们冲出裂缝。",
        requireLevel = 76, preQuest = "main_047",
        npcId = "npc_master",
        objectives = { { type = "win_battle", target = "any", targetName = "亡灵阻击战", count = 5 } },
        rewards = { exp = 4000000, silver = 6000000 },
    },
    {
        id = "main_049", chapter = 7, chapterName = "幽冥深渊",
        name = "幽冥桥", desc = "裂缝深处有一座幽冥桥，桥对面就是幽冥之门。但桥上有强大的守桥鬼将。",
        requireLevel = 78, preQuest = "main_048",
        npcId = "npc_master",
        objectives = { { type = "kill_monster", target = "any", targetName = "鬼将", count = 3 } },
        rewards = { exp = 5000000, silver = 8000000 },
    },
    {
        id = "main_050", chapter = 7, chapterName = "幽冥深渊",
        name = "幽冥鬼王", desc = "幽冥之门的守护者——幽冥鬼王出现了。击败他才能关闭幽冥之门！",
        requireLevel = 80, preQuest = "main_049",
        npcId = "npc_master",
        objectives = { { type = "kill_monster", target = "any", targetName = "幽冥鬼王", count = 1 } },
        rewards = { exp = 6000000, silver = 10000000, items = { { id = "mat_essence", count = 3 } } },
    },
    {
        id = "main_051", chapter = 7, chapterName = "幽冥深渊",
        name = "封印裂缝", desc = "击败鬼王后，需要5位高手合力施展封印术。集齐封印材料，关闭裂缝。",
        requireLevel = 82, preQuest = "main_050",
        npcId = "npc_master",
        objectives = { { type = "collect_item", target = "herb", targetName = "封印材料", count = 30 } },
        rewards = { exp = 7000000, silver = 12000000 },
    },
    {
        id = "main_052", chapter = 7, chapterName = "幽冥深渊",
        name = "来自幽冥的信件", desc = "在封印裂缝时，你发现了一封信。信中提到了一个更大的阴谋——魔教在幽冥界深处建立了基地。",
        requireLevel = 85, preQuest = "main_051",
        npcId = "npc_master",
        objectives = { { type = "talk_npc", target = "npc_master", targetName = "呈报师尊", count = 1 } },
        rewards = { exp = 8000000, silver = 15000000 },
    },
    {
        id = "main_053", chapter = 7, chapterName = "幽冥深渊",
        name = "备战", desc = "师尊决定组建一支精英队伍远征幽冥界。在此之前，你需要把自己的实力提升到新的高度。达到90级。",
        requireLevel = 88, preQuest = "main_052",
        npcId = "npc_master",
        objectives = { { type = "reach_level", target = 90, targetName = "修炼到90级", count = 1 } },
        rewards = { exp = 10000000, silver = 20000000, items = { { id = "equip_ring_epic", count = 1 } } },
    },

    -- === 第8章：仙界征途 Lv.90-110 ===
    {
        id = "main_054", chapter = 8, chapterName = "仙界征途",
        name = "远征幽冥", desc = "精英队伍集结完毕。穿过裂缝，远征幽冥界！",
        requireLevel = 90, preQuest = "main_053",
        npcId = "npc_master",
        objectives = { { type = "explore_map", target = "starter_field", targetName = "幽冥界", count = 1 } },
        rewards = { exp = 12000000, silver = 25000000 },
    },
    {
        id = "main_055", chapter = 8, chapterName = "仙界征途",
        name = "幽冥荒地", desc = "幽冥界一片荒凉，到处都是毒雾和陷阱。在荒地上杀出一条血路。",
        requireLevel = 92, preQuest = "main_054",
        npcId = "npc_master",
        objectives = { { type = "kill_monster", target = "any", targetName = "幽冥魔物", count = 60 } },
        rewards = { exp = 15000000, silver = 30000000 },
    },
    {
        id = "main_056", chapter = 8, chapterName = "仙界征途",
        name = "魔教堡垒", desc = "在幽冥界深处发现了魔教的堡垒。潜入堡垒，搜集魔教的阴谋情报。",
        requireLevel = 95, preQuest = "main_055",
        npcId = "npc_master",
        objectives = { { type = "win_battle", target = "any", targetName = "堡垒战斗", count = 5 } },
        rewards = { exp = 20000000, silver = 35000000 },
    },
    {
        id = "main_057", chapter = 8, chapterName = "仙界征途",
        name = "魔教长老", desc = "堡垒的指挥官是魔教的一位长老。击败他，获取魔教的计划。",
        requireLevel = 98, preQuest = "main_056",
        npcId = "npc_master",
        objectives = { { type = "kill_monster", target = "any", targetName = "魔教长老", count = 1 } },
        rewards = { exp = 25000000, silver = 40000000, items = { { id = "mat_essence", count = 5 } } },
    },
    {
        id = "main_058", chapter = 8, chapterName = "仙界征途",
        name = "惊天内幕", desc = "从长老口中得知，魔教正在寻找上古神器的所有碎片，意图召唤上古魔神。你手中的碎片只是其中之一。",
        requireLevel = 100, preQuest = "main_057",
        npcId = "npc_master",
        objectives = { { type = "talk_npc", target = "npc_master", targetName = "汇报情报", count = 1 } },
        rewards = { exp = 30000000, silver = 50000000 },
    },
    {
        id = "main_059", chapter = 8, chapterName = "仙界征途",
        name = "寻找碎片", desc = "根据情报，其他神器碎片分布在各个秘境中。前往秘境寻找碎片。",
        requireLevel = 102, preQuest = "main_058",
        npcId = "npc_master",
        objectives = { { type = "collect_item", target = "herb", targetName = "神器碎片", count = 10 } },
        rewards = { exp = 35000000, silver = 60000000, items = { { id = "mat_essence", count = 8 } } },
    },
    {
        id = "main_060", chapter = 8, chapterName = "仙界征途",
        name = "碎片之争", desc = "魔教也在收集碎片！必须在他们之前拿到所有碎片。击败魔教抢夺小队。",
        requireLevel = 105, preQuest = "main_059",
        npcId = "npc_master",
        objectives = { { type = "kill_monster", target = "any", targetName = "魔教抢夺队", count = 30 } },
        rewards = { exp = 40000000, silver = 70000000 },
    },
    {
        id = "main_061", chapter = 8, chapterName = "仙界征途",
        name = "碎片融合", desc = "收集齐了所有碎片，师尊将它们融合成了完整的神器——但还需要注入强大的灵力才能激活。",
        requireLevel = 108, preQuest = "main_060",
        npcId = "npc_master",
        objectives = { { type = "talk_npc", target = "npc_master", targetName = "注入灵力", count = 1 } },
        rewards = { exp = 50000000, silver = 80000000 },
    },
    {
        id = "main_062", chapter = 8, chapterName = "仙界征途",
        name = "突破桎梏", desc = "神器的力量太过强大，你的修为还不足以驾驭它。师尊建议你先突破到110级。",
        requireLevel = 110, preQuest = "main_061",
        npcId = "npc_master",
        objectives = { { type = "reach_level", target = 110, targetName = "突破110级", count = 1 } },
        rewards = { exp = 60000000, silver = 100000000, items = { { id = "equip_sword_epic", count = 1 } } },
    },

    -- === 第9章：神魔之战 Lv.110-130 ===
    {
        id = "main_063", chapter = 9, chapterName = "神魔之战",
        name = "神器觉醒", desc = "你的实力终于可以驾驭神器了。前往天墉城的封神台，激活神器。",
        requireLevel = 112, preQuest = "main_062",
        npcId = "npc_master",
        objectives = { { type = "talk_npc", target = "npc_master", targetName = "激活神器", count = 1 } },
        rewards = { exp = 70000000, silver = 120000000 },
    },
    {
        id = "main_064", chapter = 9, chapterName = "神魔之战",
        name = "魔教总攻", desc = "魔教发动了全面进攻！无数魔物涌入人间。带领正道弟子们抵御魔教大军。",
        requireLevel = 115, preQuest = "main_063",
        npcId = "npc_master",
        objectives = { { type = "win_battle", target = "any", targetName = "抵御魔军", count = 8 } },
        rewards = { exp = 80000000, silver = 150000000 },
    },
    {
        id = "main_065", chapter = 9, chapterName = "神魔之战",
        name = "万魔来袭", desc = "魔教教主亲自率领主力来袭。击败100只先锋魔军。",
        requireLevel = 118, preQuest = "main_064",
        npcId = "npc_master",
        objectives = { { type = "kill_monster", target = "any", targetName = "先锋魔军", count = 100 } },
        rewards = { exp = 100000000, silver = 200000000 },
    },
    {
        id = "main_066", chapter = 9, chapterName = "神魔之战",
        name = "五大门派", desc = "金木水火土五大门派掌门齐聚天墉城，共商御敌大计。拜访五位掌门。",
        requireLevel = 120, preQuest = "main_065",
        npcId = "npc_master",
        objectives = { { type = "talk_npc", target = "npc_master", targetName = "拜访掌门", count = 5 } },
        rewards = { exp = 120000000, silver = 250000000, items = { { id = "mat_essence", count = 10 } } },
    },
    {
        id = "main_067", chapter = 9, chapterName = "神魔之战",
        name = "五行大阵", desc = "五位掌门联手布下了五行大阵，需要你来作为阵眼。进入大阵，引导五行之力。",
        requireLevel = 122, preQuest = "main_066",
        npcId = "npc_master",
        objectives = { { type = "win_battle", target = "any", targetName = "五行试炼", count = 5 } },
        rewards = { exp = 150000000, silver = 300000000 },
    },
    {
        id = "main_068", chapter = 9, chapterName = "神魔之战",
        name = "魔教教主", desc = "魔教教主冲破了大阵，现在只有你手中的神器能与他抗衡。最终决战！",
        requireLevel = 125, preQuest = "main_067",
        npcId = "npc_master",
        objectives = { { type = "kill_monster", target = "any", targetName = "魔教教主", count = 1 } },
        rewards = { exp = 200000000, silver = 400000000, items = { { id = "equip_helmet_epic", count = 1 } } },
    },
    {
        id = "main_069", chapter = 9, chapterName = "神魔之战",
        name = "魔神降临", desc = "击败教主后，他体内的上古魔神之力爆发了！魔神即将降临人间，必须在完全降临前阻止他！",
        requireLevel = 128, preQuest = "main_068",
        npcId = "npc_master",
        objectives = { { type = "collect_item", target = "herb", targetName = "封印灵石", count = 50 } },
        rewards = { exp = 250000000, silver = 500000000 },
    },
    {
        id = "main_070", chapter = 9, chapterName = "神魔之战",
        name = "封印魔神", desc = "魔神降临了！集全部力量，将魔神封印回深渊！",
        requireLevel = 130, preQuest = "main_069",
        npcId = "npc_master",
        objectives = { { type = "kill_monster", target = "any", targetName = "上古魔神", count = 1 } },
        rewards = { exp = 300000000, silver = 600000000, items = { { id = "equip_ring_epic", count = 1 } } },
    },

    -- === 第10章：问道巅峰 Lv.130-150 ===
    {
        id = "main_071", chapter = 10, chapterName = "问道巅峰",
        name = "天下太平", desc = "魔神被封印后，人间恢复了和平。你的名字传遍了五湖四海。但师尊说，真正的试炼才刚刚开始。",
        requireLevel = 132, preQuest = "main_070",
        npcId = "npc_master",
        objectives = { { type = "talk_npc", target = "npc_master", targetName = "论道", count = 1 } },
        rewards = { exp = 350000000, silver = 700000000 },
    },
    {
        id = "main_072", chapter = 10, chapterName = "问道巅峰",
        name = "天人合一", desc = "师尊告诉你，修仙的终极目标是天人合一。你需要感悟天地法则，突破凡人极限。",
        requireLevel = 135, preQuest = "main_071",
        npcId = "npc_master",
        objectives = { { type = "upgrade_meridian", target = "any", targetName = "感悟天地", count = 3 } },
        rewards = { exp = 400000000, silver = 800000000 },
    },
    {
        id = "main_073", chapter = 10, chapterName = "问道巅峰",
        name = "仙缘秘境", desc = "传说在仙界深处有通往真仙的秘境。找到秘境入口，接受真仙试炼。",
        requireLevel = 138, preQuest = "main_072",
        npcId = "npc_master",
        objectives = { { type = "explore_map", target = "starter_field", targetName = "仙缘秘境", count = 1 } },
        rewards = { exp = 500000000, silver = 1000000000 },
    },
    {
        id = "main_074", chapter = 10, chapterName = "问道巅峰",
        name = "真仙试炼", desc = "秘境中有七重试炼，每通过一重都能获得无上法力。通过七重试炼。",
        requireLevel = 140, preQuest = "main_073",
        npcId = "npc_master",
        objectives = { { type = "win_battle", target = "any", targetName = "真仙试炼", count = 7 } },
        rewards = { exp = 600000000, silver = 1200000000 },
    },
    {
        id = "main_075", chapter = 10, chapterName = "问道巅峰",
        name = "心魔劫", desc = "最后一重试炼是心魔劫。你必须战胜自己内心最深处的恐惧。",
        requireLevel = 142, preQuest = "main_074",
        npcId = "npc_master",
        objectives = { { type = "collect_item", target = "herb", targetName = "心魔碎片", count = 30 } },
        rewards = { exp = 700000000, silver = 1500000000 },
    },
    {
        id = "main_076", chapter = 10, chapterName = "问道巅峰",
        name = "破茧成蝶", desc = "你终于突破了瓶颈，触摸到了真仙的门槛。现在需要渡劫飞升。准备好渡劫材料。",
        requireLevel = 145, preQuest = "main_075",
        npcId = "npc_master",
        objectives = { { type = "collect_item", target = "herb", targetName = "渡劫材料", count = 50 } },
        rewards = { exp = 800000000, silver = 2000000000 },
    },
    {
        id = "main_077", chapter = 10, chapterName = "问道巅峰",
        name = "渡劫飞升", desc = "天劫降临了！九重天雷、心魔劫、人劫三劫齐至。渡过此劫，立地飞升！",
        requireLevel = 148, preQuest = "main_076",
        npcId = "npc_master",
        objectives = { { type = "kill_monster", target = "any", targetName = "天劫守卫", count = 50 } },
        rewards = { exp = 1000000000, silver = 3000000000 },
    },
    {
        id = "main_078", chapter = 10, chapterName = "问道巅峰",
        name = "问道巅峰", desc = "你成功渡劫飞升，成为了真正的仙人！师尊为你感到骄傲。但你明白，修仙之路永无止境……",
        requireLevel = 150, preQuest = "main_077",
        npcId = "npc_master",
        objectives = { { type = "talk_npc", target = "npc_master", targetName = "飞升仪式", count = 1 } },
        rewards = { exp = 2000000000, silver = 5000000000, items = { { id = "equip_sword_epic", count = 1 } } },
    },

    -- === 第11章：万界巡游 Lv.130-150 (飞升后内容) ===
    {
        id = "main_079", chapter = 11, chapterName = "万界巡游",
        name = "初入仙界", desc = "飞升之后，你来到了真正的仙界。这里的灵气比人间浓郁百倍，但也充满了未知的危险。",
        requireLevel = 130, preQuest = "main_078",
        npcId = "npc_fairy_elder",
        objectives = { { type = "talk_npc", target = "npc_fairy_elder", targetName = "仙界长老", count = 1 } },
        rewards = { exp = 3000000000, silver = 6000000000 },
    },
    {
        id = "main_080", chapter = 11, chapterName = "万界巡游",
        name = "仙灵之气", desc = "仙界的空气中弥漫着浓郁的仙灵之气。你需要吸收100份仙灵之气来稳固飞升后的修为。",
        requireLevel = 131, preQuest = "main_079",
        npcId = "npc_fairy_elder",
        objectives = { { type = "collect_item", target = "herb", targetName = "仙灵之气", count = 100 } },
        rewards = { exp = 3500000000, silver = 7000000000 },
    },
    {
        id = "main_081", chapter = 11, chapterName = "万界巡游",
        name = "初战仙兽", desc = "仙界中的仙兽实力远非人间的妖兽可比。击败30只仙界灵兽来适应新的战斗环境。",
        requireLevel = 132, preQuest = "main_080",
        npcId = "npc_fairy_elder",
        objectives = { { type = "kill_monster", target = "any", targetName = "仙界灵兽", count = 30 } },
        rewards = { exp = 4000000000, silver = 8000000000 },
    },
    {
        id = "main_082", chapter = 11, chapterName = "万界巡游",
        name = "仙界城镇", desc = "前方有一座仙人的城镇。进入城镇，了解仙界的基本情况。",
        requireLevel = 133, preQuest = "main_081",
        npcId = "npc_fairy_elder",
        objectives = { { type = "talk_npc", target = "npc_fairy_elder", targetName = "仙界长老", count = 3 } },
        rewards = { exp = 4500000000, silver = 9000000000 },
    },
    {
        id = "main_083", chapter = 11, chapterName = "万界巡游",
        name = "仙法初悟", desc = "仙界的修炼法门与人间的截然不同。找一位仙师学习更高深的仙法。",
        requireLevel = 134, preQuest = "main_082",
        npcId = "npc_fairy_elder",
        objectives = { { type = "upgrade_skill", target = "any", targetName = "学习仙法", count = 3 } },
        rewards = { exp = 5000000000, silver = 10000000000 },
    },
    {
        id = "main_084", chapter = 11, chapterName = "万界巡游",
        name = "仙界任务堂", desc = "仙界任务堂发布了悬赏令，有妖魔在仙界边境作乱。接受悬赏令。",
        requireLevel = 135, preQuest = "main_083",
        npcId = "npc_fairy_elder",
        objectives = { { type = "win_battle", target = "any", targetName = "仙界悬赏", count = 5 } },
        rewards = { exp = 6000000000, silver = 12000000000, items = { { id = "mat_essence", count = 10 } } },
    },
    {
        id = "main_085", chapter = 11, chapterName = "万界巡游",
        name = "仙器炼制", desc = "在仙界，你的装备需要升级为仙器。收集材料炼制一件仙器装备。",
        requireLevel = 136, preQuest = "main_084",
        npcId = "npc_fairy_elder",
        objectives = { { type = "craft_equip", target = "any", targetName = "炼制仙器", count = 1 } },
        rewards = { exp = 7000000000, silver = 15000000000, items = { { id = "mat_essence", count = 15 } } },
    },
    {
        id = "main_086", chapter = 11, chapterName = "万界巡游",
        name = "万界之门", desc = "仙界中有通往各个位面的万界之门。但守门人要求你先证明自己的实力。",
        requireLevel = 138, preQuest = "main_085",
        npcId = "npc_fairy_elder",
        objectives = { { type = "kill_monster", target = "any", targetName = "位面守卫", count = 50 } },
        rewards = { exp = 8000000000, silver = 18000000000 },
    },
    {
        id = "main_087", chapter = 11, chapterName = "万界巡游",
        name = "异界探索", desc = "通过万界之门来到了一个陌生的异世界。这里的法则与仙界完全不同，需要小心探索。",
        requireLevel = 140, preQuest = "main_086",
        npcId = "npc_fairy_elder",
        objectives = { { type = "explore_map", target = "starter_field", targetName = "探索异界", count = 3 } },
        rewards = { exp = 10000000000, silver = 20000000000 },
    },
    {
        id = "main_088", chapter = 11, chapterName = "万界巡游",
        name = "异界霸主", desc = "异世界的霸主感受到了你的入侵，派出了精锐大军。击败60只异界精英。",
        requireLevel = 142, preQuest = "main_087",
        npcId = "npc_fairy_elder",
        objectives = { { type = "win_battle", target = "any", targetName = "异界战斗", count = 8 } },
        rewards = { exp = 12000000000, silver = 25000000000 },
    },
    {
        id = "main_089", chapter = 11, chapterName = "万界巡游",
        name = "位面之心", desc = "每个位面都有一颗位面之心，掌控它就能掌控整个位面。寻找并获取位面之心。",
        requireLevel = 145, preQuest = "main_088",
        npcId = "npc_fairy_elder",
        objectives = { { type = "collect_item", target = "herb", targetName = "位面之心碎片", count = 30 } },
        rewards = { exp = 15000000000, silver = 30000000000, items = { { id = "mat_essence", count = 20 } } },
    },
    {
        id = "main_090", chapter = 11, chapterName = "万界巡游",
        name = "位面之主", desc = "异世界的霸主亲自出手了！击败位面之主，掌控这个位面！",
        requireLevel = 148, preQuest = "main_089",
        npcId = "npc_fairy_elder",
        objectives = { { type = "kill_monster", target = "any", targetName = "位面之主", count = 1 } },
        rewards = { exp = 20000000000, silver = 40000000000, items = { { id = "equip_ring_epic", count = 1 } } },
    },
    {
        id = "main_091", chapter = 11, chapterName = "万界巡游",
        name = "征服万界", desc = "你成功掌控了一个位面！但仙界中有999个位面等待你去征服。这只是开始……",
        requireLevel = 150, preQuest = "main_090",
        npcId = "npc_fairy_elder",
        objectives = { { type = "talk_npc", target = "npc_master", targetName = "征服宣言", count = 1 } },
        rewards = { exp = 30000000000, silver = 50000000000 },
    },

    -- === 第12章：天道争锋 Lv.140-150 (终极挑战) ===
    {
        id = "main_092", chapter = 12, chapterName = "天道争锋",
        name = "天道之秘", desc = "你听说在万界之上，还有更高的存在——天道。掌控天道，才能真正超脱。",
        requireLevel = 140, preQuest = "main_091",
        npcId = "npc_fairy_elder",
        objectives = { { type = "talk_npc", target = "npc_fairy_elder", targetName = "仙界长老", count = 1 } },
        rewards = { exp = 50000000000, silver = 80000000000 },
    },
    {
        id = "main_093", chapter = 12, chapterName = "天道争锋",
        name = "天道试炼", desc = "天道设下了九重试炼，只有最强者才能通过。每一重都比前一重更加艰难。",
        requireLevel = 142, preQuest = "main_092",
        npcId = "npc_fairy_elder",
        objectives = { { type = "win_battle", target = "any", targetName = "天道试炼", count = 9 } },
        rewards = { exp = 80000000000, silver = 120000000000 },
    },
    {
        id = "main_094", chapter = 12, chapterName = "天道争锋",
        name = "天道守卫", desc = "九重试炼的守护者——天道守卫。击败100只天道守卫，证明你有资格面见天道。",
        requireLevel = 145, preQuest = "main_093",
        npcId = "npc_fairy_elder",
        objectives = { { type = "kill_monster", target = "any", targetName = "天道守卫", count = 100 } },
        rewards = { exp = 100000000000, silver = 200000000000 },
    },
    {
        id = "main_095", chapter = 12, chapterName = "天道争锋",
        name = "天道法则", desc = "击败守卫后，你开始领悟天道法则。收集50份天道碎片，掌握天道的力量。",
        requireLevel = 148, preQuest = "main_094",
        npcId = "npc_fairy_elder",
        objectives = { { type = "collect_item", target = "herb", targetName = "天道碎片", count = 50 } },
        rewards = { exp = 150000000000, silver = 300000000000 },
    },
    {
        id = "main_096", chapter = 12, chapterName = "天道争锋",
        name = "心魔大劫", desc = "天道的最后一道考验是心魔大劫。你将面对自己所有的恐惧、遗憾和执念。",
        requireLevel = 150, preQuest = "main_095",
        npcId = "npc_fairy_elder",
        objectives = { { type = "collect_item", target = "herb", targetName = "心魔", count = 50 } },
        rewards = { exp = 200000000000, silver = 400000000000 },
    },
    {
        id = "main_097", chapter = 12, chapterName = "天道争锋",
        name = "天道化身", desc = "你终于来到了天道的面前！天道化身——拥有毁天灭地的力量！击败它，掌控天道！",
        requireLevel = 150, preQuest = "main_096",
        npcId = "npc_fairy_elder",
        objectives = { { type = "kill_monster", target = "any", targetName = "天道化身", count = 1 } },
        rewards = { exp = 500000000000, silver = 1000000000000, items = { { id = "equip_helmet_epic", count = 1 } } },
    },
    {
        id = "main_098", chapter = 12, chapterName = "天道争锋",
        name = "超脱轮回", desc = "你击败了天道化身，掌控了天道法则！从此超脱轮回，与天地同寿。但……你隐隐感觉到，在天道之上，似乎还有更恐怖的存在……（未完待续）",
        requireLevel = 150, preQuest = "main_097",
        npcId = "npc_fairy_elder",
        objectives = { { type = "talk_npc", target = "npc_fairy_elder", targetName = "仙界长老", count = 1 } },
        rewards = { exp = 1000000000000, silver = 2000000000000, items = { { id = "equip_sword_epic", count = 1 } } },
    },
}

-- ============================================================================
-- 支线任务（35个，覆盖2-120级）
-- ============================================================================
M.SideQuests = {
    { id = "side_001", name = "采药人", desc = "村里的药师需要一些草药，帮他收集3份药材。", requireLevel = 2,
      objectives = { { type = "collect_item", target = "herb", targetName = "药材", count = 3 } },
      rewards = { exp = 80, silver = 150 } },
    { id = "side_002", name = "陪练", desc = "师弟想找人练习战斗，陪他打2场吧。", requireLevel = 3,
      objectives = { { type = "win_battle", target = "any", targetName = "陪练战斗", count = 2 } },
      rewards = { exp = 120, silver = 200 } },
    { id = "side_003", name = "神秘商人", desc = "神秘商人想看看你的装备，装备3件装备让他看看。", requireLevel = 8,
      objectives = { { type = "equip_item", target = "any", targetName = "装备展示", count = 3 } },
      rewards = { exp = 400, silver = 600 } },
    { id = "side_004", name = "魔派之塔", desc = "魔影森林深处有强大的魔物，击败8只魔物。", requireLevel = 15,
      objectives = { { type = "kill_monster", target = "any", targetName = "魔物", count = 8 } },
      rewards = { exp = 1500, silver = 2500 } },
    { id = "side_005", name = "灵宠大师", desc = "捕捉2只灵宠，成为真正的灵宠大师。", requireLevel = 18,
      objectives = { { type = "catch_pet", target = "any", targetName = "灵宠", count = 2 } },
      rewards = { exp = 2000, silver = 3000 } },
    { id = "side_006", name = "修炼达人", desc = "将任意经脉修炼到3级，展现你的修炼天赋。", requireLevel = 20,
      objectives = { { type = "upgrade_meridian", target = "any", targetName = "经脉修炼", count = 3 } },
      rewards = { exp = 3000, silver = 5000 } },
    { id = "side_007", name = "商队护卫", desc = "护送商队安全穿越妖兽出没的区域。", requireLevel = 22,
      objectives = { { type = "win_battle", target = "any", targetName = "护卫战斗", count = 3 } },
      rewards = { exp = 5000, silver = 8000 } },
    { id = "side_008", name = "寻宝猎人", desc = "有人在落日沙漠发现了宝藏，但需要清理周围的毒蝎。", requireLevel = 25,
      objectives = { { type = "kill_monster", target = "any", targetName = "毒蝎", count = 20 } },
      rewards = { exp = 8000, silver = 12000, items = { { id = "mat_core", count = 2 } } } },
    { id = "side_009", name = "炼丹学徒", desc = "炼丹师需要10份千年灵芝来炼制丹药。", requireLevel = 28,
      objectives = { { type = "collect_item", target = "herb", targetName = "千年灵芝", count = 10 } },
      rewards = { exp = 10000, silver = 15000, items = { { id = "pill_exp", count = 3 } } } },
    { id = "side_010", name = "竞技挑战", desc = "在竞技场中获得3场胜利。", requireLevel = 30,
      objectives = { { type = "arena_battle", target = "any", targetName = "竞技胜利", count = 3 } },
      rewards = { exp = 15000, silver = 20000 } },
    { id = "side_011", name = "帮派招募", desc = "加入一个帮派，体验团队的力量。", requireLevel = 35,
      objectives = { { type = "join_guild", target = "any", targetName = "加入帮派", count = 1 } },
      rewards = { exp = 20000, silver = 30000 } },
    { id = "side_012", name = "百妖斩", desc = "累计击败100只各种妖怪。", requireLevel = 40,
      objectives = { { type = "kill_monster", target = "any", targetName = "妖怪", count = 100 } },
      rewards = { exp = 50000, silver = 80000, items = { { id = "mat_spirit", count = 2 } } } },
    { id = "side_013", name = "装备收集", desc = "收集一套完整的蓝色品质装备。", requireLevel = 45,
      objectives = { { type = "equip_item", target = "any", targetName = "蓝色装备", count = 5 } },
      rewards = { exp = 80000, silver = 100000 } },
    { id = "side_014", name = "锻造大师", desc = "成功打造一件粉色品质装备。", requireLevel = 50,
      objectives = { { type = "craft_equip", target = "any", targetName = "锻造装备", count = 1 } },
      rewards = { exp = 100000, silver = 150000, items = { { id = "mat_core", count = 5 } } } },
    { id = "side_015", name = "冰晶采集", desc = "在冰封雪域采集30块冰晶矿石。", requireLevel = 55,
      objectives = { { type = "collect_item", target = "herb", targetName = "冰晶矿石", count = 30 } },
      rewards = { exp = 150000, silver = 200000 } },
    { id = "side_016", name = "冰兽猎人", desc = "在冰封雪域击败50只冰兽。", requireLevel = 58,
      objectives = { { type = "kill_monster", target = "any", targetName = "冰兽", count = 50 } },
      rewards = { exp = 200000, silver = 300000 } },
    { id = "side_017", name = "强化狂人", desc = "将任意装备强化到+5。", requireLevel = 60,
      objectives = { { type = "equip_item", target = "any", targetName = "强化+5", count = 1 } },
      rewards = { exp = 300000, silver = 500000, items = { { id = "mat_spirit", count = 5 } } } },
    { id = "side_018", name = "宠物收集家", desc = "拥有5只不同的宠物。", requireLevel = 62,
      objectives = { { type = "catch_pet", target = "any", targetName = "收集宠物", count = 5 } },
      rewards = { exp = 400000, silver = 600000 } },
    { id = "side_019", name = "幽冥探险", desc = "在幽冥深渊击败60只幽冥鬼物。", requireLevel = 70,
      objectives = { { type = "kill_monster", target = "any", targetName = "幽冥鬼物", count = 60 } },
      rewards = { exp = 500000, silver = 800000 } },
    { id = "side_020", name = "鬼将克星", desc = "击败5只幽冥鬼将。", requireLevel = 75,
      objectives = { { type = "kill_monster", target = "any", targetName = "幽冥鬼将", count = 5 } },
      rewards = { exp = 800000, silver = 1200000, items = { { id = "mat_essence", count = 2 } } } },
    { id = "side_021", name = "铁壁防御", desc = "累计防御成功100次。", requireLevel = 80,
      objectives = { { type = "win_battle", target = "any", targetName = "防御战斗", count = 10 } },
      rewards = { exp = 1000000, silver = 1500000 } },
    { id = "side_022", name = "终极宠物", desc = "将一只宠物进化到最终形态。", requireLevel = 85,
      objectives = { { type = "catch_pet", target = "any", targetName = "宠物进化", count = 1 } },
      rewards = { exp = 1500000, silver = 2000000, items = { { id = "mat_essence", count = 3 } } } },
    { id = "side_023", name = "装备升品", desc = "将任意装备品质提升到金色。", requireLevel = 90,
      objectives = { { type = "craft_equip", target = "any", targetName = "金色装备", count = 1 } },
      rewards = { exp = 2000000, silver = 3000000 } },
    { id = "side_024", name = "远征先锋", desc = "在仙界远征中击败80只魔物。", requireLevel = 95,
      objectives = { { type = "kill_monster", target = "any", targetName = "魔物", count = 80 } },
      rewards = { exp = 3000000, silver = 4000000 } },
    { id = "side_025", name = "秘境探索", desc = "探索3个不同的秘境地图。", requireLevel = 100,
      objectives = { { type = "explore_map", target = "any", targetName = "探索秘境", count = 3 } },
      rewards = { exp = 5000000, silver = 8000000, items = { { id = "mat_essence", count = 5 } } } },
    { id = "side_026", name = "技能宗师", desc = "将任意门派技能升到满级。", requireLevel = 105,
      objectives = { { type = "upgrade_skill", target = "any", targetName = "技能满级", count = 1 } },
      rewards = { exp = 8000000, silver = 12000000 } },
    { id = "side_027", name = "经脉贯通", desc = "将所有经脉修炼到5级以上。", requireLevel = 110,
      objectives = { { type = "upgrade_meridian", target = "any", targetName = "经脉5级", count = 5 } },
      rewards = { exp = 10000000, silver = 20000000, items = { { id = "mat_essence", count = 8 } } } },
    { id = "side_028", name = "改造宗师", desc = "将任意装备强化到+10。", requireLevel = 115,
      objectives = { { type = "equip_item", target = "any", targetName = "强化+10", count = 1 } },
      rewards = { exp = 20000000, silver = 30000000 } },
    { id = "side_029", name = "万妖之王", desc = "累计击败10000只怪物。", requireLevel = 120,
      objectives = { { type = "kill_monster", target = "any", targetName = "怪物", count = 10000 } },
      rewards = { exp = 50000000, silver = 80000000, items = { { id = "equip_sword_epic", count = 1 } } } },
    { id = "side_030", name = "仁心济世", desc = "帮助10位不同的NPC解决他们的麻烦。", requireLevel = 65,
      objectives = { { type = "talk_npc", target = "any", targetName = "帮助NPC", count = 10 } },
      rewards = { exp = 1000000, silver = 1500000 } },
    { id = "side_031", name = "铸剑师", desc = "打造10把不同种类的武器。", requireLevel = 50,
      objectives = { { type = "craft_equip", target = "any", targetName = "打造武器", count = 10 } },
      rewards = { exp = 200000, silver = 300000 } },
    { id = "side_032", name = "制药大师", desc = "制作20瓶回复药品。", requireLevel = 30,
      objectives = { { type = "collect_item", target = "herb", targetName = "制作药品", count = 20 } },
      rewards = { exp = 30000, silver = 50000 } },
    { id = "side_033", name = "竞技王者", desc = "在竞技场中累计获得50场胜利。", requireLevel = 70,
      objectives = { { type = "arena_battle", target = "any", targetName = "竞技胜利", count = 50 } },
      rewards = { exp = 2000000, silver = 3000000, items = { { id = "equip_ring_epic", count = 1 } } } },
    { id = "side_034", name = "帮派功臣", desc = "完成30次帮派任务。", requireLevel = 40,
      objectives = { { type = "join_guild", target = "any", targetName = "帮派任务", count = 30 } },
      rewards = { exp = 100000, silver = 200000 } },
    { id = "side_035", name = "问道行者", desc = "在所有地图留下你的足迹。", requireLevel = 100,
      objectives = { { type = "explore_map", target = "any", targetName = "全地图探索", count = 10 } },
      rewards = { exp = 10000000, silver = 15000000, items = { { id = "mat_essence", count = 10 } } } },
}

-- ============================================================================
-- 日常任务定义（8个）
-- ============================================================================

-- 补充支线：端游式地图/NPC委托链
local EXTRA_SIDE_QUESTS = {
    { id = "side_extra_001", name = "民间委托1", desc = "协助各地百姓处理妖患与物资委托", requireLevel = 18, objectives = { { type = "talk_npc", target = "npc_extra_1", targetName = "委托人", count = 1 }, { type = "kill_monster", target = "monster_extra_1", targetName = "作乱妖物", count = 6 } }, rewards = { exp = 6480, silver = 54000, items = { { id = "side_box", count = 1 } } } },
    { id = "side_extra_002", name = "民间委托2", desc = "协助各地百姓处理妖患与物资委托", requireLevel = 26, objectives = { { type = "talk_npc", target = "npc_extra_2", targetName = "委托人", count = 1 }, { type = "kill_monster", target = "monster_extra_2", targetName = "作乱妖物", count = 7 } }, rewards = { exp = 13520, silver = 78000, items = { { id = "side_box", count = 1 } } } },
    { id = "side_extra_003", name = "民间委托3", desc = "协助各地百姓处理妖患与物资委托", requireLevel = 34, objectives = { { type = "talk_npc", target = "npc_extra_3", targetName = "委托人", count = 1 }, { type = "kill_monster", target = "monster_extra_3", targetName = "作乱妖物", count = 8 } }, rewards = { exp = 23120, silver = 102000, items = { { id = "side_box", count = 1 } } } },
    { id = "side_extra_004", name = "民间委托4", desc = "协助各地百姓处理妖患与物资委托", requireLevel = 42, objectives = { { type = "talk_npc", target = "npc_extra_4", targetName = "委托人", count = 1 }, { type = "kill_monster", target = "monster_extra_4", targetName = "作乱妖物", count = 9 } }, rewards = { exp = 35280, silver = 126000, items = { { id = "side_box", count = 1 } } } },
    { id = "side_extra_005", name = "民间委托5", desc = "协助各地百姓处理妖患与物资委托", requireLevel = 50, objectives = { { type = "talk_npc", target = "npc_extra_5", targetName = "委托人", count = 1 }, { type = "kill_monster", target = "monster_extra_5", targetName = "作乱妖物", count = 10 } }, rewards = { exp = 50000, silver = 150000, items = { { id = "side_box", count = 1 } } } },
    { id = "side_extra_006", name = "民间委托6", desc = "协助各地百姓处理妖患与物资委托", requireLevel = 58, objectives = { { type = "talk_npc", target = "npc_extra_6", targetName = "委托人", count = 1 }, { type = "kill_monster", target = "monster_extra_6", targetName = "作乱妖物", count = 11 } }, rewards = { exp = 67280, silver = 174000, items = { { id = "side_box", count = 1 } } } },
    { id = "side_extra_007", name = "民间委托7", desc = "协助各地百姓处理妖患与物资委托", requireLevel = 66, objectives = { { type = "talk_npc", target = "npc_extra_7", targetName = "委托人", count = 1 }, { type = "kill_monster", target = "monster_extra_7", targetName = "作乱妖物", count = 12 } }, rewards = { exp = 87120, silver = 198000, items = { { id = "side_box", count = 1 } } } },
    { id = "side_extra_008", name = "民间委托8", desc = "协助各地百姓处理妖患与物资委托", requireLevel = 74, objectives = { { type = "talk_npc", target = "npc_extra_8", targetName = "委托人", count = 1 }, { type = "kill_monster", target = "monster_extra_8", targetName = "作乱妖物", count = 13 } }, rewards = { exp = 109520, silver = 222000, items = { { id = "side_box", count = 1 } } } },
    { id = "side_extra_009", name = "民间委托9", desc = "协助各地百姓处理妖患与物资委托", requireLevel = 82, objectives = { { type = "talk_npc", target = "npc_extra_9", targetName = "委托人", count = 1 }, { type = "kill_monster", target = "monster_extra_9", targetName = "作乱妖物", count = 14 } }, rewards = { exp = 134480, silver = 246000, items = { { id = "side_box", count = 1 } } } },
    { id = "side_extra_010", name = "民间委托10", desc = "协助各地百姓处理妖患与物资委托", requireLevel = 90, objectives = { { type = "talk_npc", target = "npc_extra_10", targetName = "委托人", count = 1 }, { type = "kill_monster", target = "monster_extra_10", targetName = "作乱妖物", count = 15 } }, rewards = { exp = 162000, silver = 270000, items = { { id = "side_box", count = 1 } } } },
}
for _, q in ipairs(EXTRA_SIDE_QUESTS) do table.insert(M.SideQuests, q) end

M.DailyQuests = {
    { id = "daily_login",   name = "每日签到",   desc = "每日登录游戏即可完成",
      objectives = { { type = "talk_npc", target = "auto", targetName = "签到", count = 1 } },
      score = 15, rewards = { exp = 500, silver = 1000 } },
    { id = "daily_battle1", name = "日常除妖",   desc = "击败10只妖怪，修炼战斗技巧",
      objectives = { { type = "kill_monster", target = "any", targetName = "妖怪", count = 10 } },
      score = 25, rewards = { exp = 2000, silver = 5000 } },
    { id = "daily_battle2", name = "百战不殆",   desc = "赢得5场战斗的胜利",
      objectives = { { type = "win_battle", target = "any", targetName = "战斗胜利", count = 5 } },
      score = 20, rewards = { exp = 1500, silver = 3000 } },
    { id = "daily_skill",   name = "勤加修炼",   desc = "修炼技能或经脉2次",
      objectives = { { type = "upgrade_skill", target = "any", targetName = "修炼", count = 2 } },
      score = 20, rewards = { exp = 1500, silver = 3000 } },
    { id = "daily_pet",     name = "宠物出战",   desc = "携带宠物完成3场战斗",
      objectives = { { type = "win_battle", target = "any", targetName = "战斗胜利", count = 3 } },
      score = 15, rewards = { exp = 1000, silver = 2000 } },
    { id = "daily_arena",   name = "竞技切磋",   desc = "在竞技场中挑战2次",
      objectives = { { type = "arena_battle", target = "any", targetName = "竞技挑战", count = 2 } },
      score = 20, rewards = { exp = 2000, silver = 5000 } },
    { id = "daily_gather",  name = "采集物资",   desc = "采集10份资源材料",
      objectives = { { type = "collect_item", target = "herb", targetName = "采集", count = 10 } },
      score = 15, rewards = { exp = 1000, silver = 2000 } },
    { id = "daily_guild",   name = "帮派贡献",   desc = "完成一次帮派捐献或任务",
      objectives = { { type = "join_guild", target = "any", targetName = "帮派活动", count = 1 } },
      score = 20, rewards = { exp = 2000, silver = 5000 } },
}

-- 日常活跃度阶梯奖励
M.DailyScoreRewards = {
    { score = 30,  name = "初出茅庐",   rewards = { exp = 5000,  silver = 10000 } },
    { score = 60,  name = "小有名气",   rewards = { exp = 15000, silver = 30000, items = { { id = "potion_hp_s", count = 5 } } } },
    { score = 100, name = "每日达人",   rewards = { exp = 30000, silver = 60000, items = { { id = "mat_iron", count = 10 } } } },
    { score = 150, name = "修炼狂人",   rewards = { exp = 50000, silver = 100000, items = { { id = "mat_core", count = 3 } } } },
}

-- ============================================================================
-- 查询函数
-- ============================================================================
function M.GetMainQuest(questId)
    for _, q in ipairs(M.MainQuests) do
        if q.id == questId then return q end
    end
    return nil
end

function M.GetSideQuest(questId)
    for _, q in ipairs(M.SideQuests) do
        if q.id == questId then return q end
    end
    return nil
end

function M.GetDailyQuest(questId)
    for _, q in ipairs(M.DailyQuests) do
        if q.id == questId then return q end
    end
    return nil
end

--- 获取可接取的主线任务（根据等级和已完成列表）
function M.GetAvailableMainQuests(level, completedIds)
    local result = {}
    for _, q in ipairs(M.MainQuests) do
        if level >= q.requireLevel then
            -- 排除已完成的任务
            local alreadyDone = false
            for _, cid in ipairs(completedIds) do
                if cid == q.id then alreadyDone = true; break end
            end
            if not alreadyDone then
                -- 检查前置
                local preOk = true
                if q.preQuest then
                    local found = false
                    for _, cid in ipairs(completedIds) do
                        if cid == q.preQuest then found = true; break end
                    end
                    if not found then preOk = false end
                end
                if preOk then
                    table.insert(result, q)
                end
            end
        end
    end
    return result
end

function M.GetAvailableSideQuests(level, completedIds)
    local result = {}
    for _, q in ipairs(M.SideQuests) do
        if level >= q.requireLevel then
            local found = false
            for _, cid in ipairs(completedIds) do
                if cid == q.id then found = true; break end
            end
            if not found then
                table.insert(result, q)
            end
        end
    end
    return result
end

--- 获取目标类型的中文名称
local OBJECTIVE_TYPE_NAMES = {
    talk_npc         = "对话",
    kill_monster     = "击杀",
    collect_item     = "收集",
    reach_level      = "等级",
    equip_item       = "装备",
    win_battle       = "战斗",
    explore_map      = "探索",
    upgrade_skill    = "技能",
    catch_pet        = "捕捉",
    upgrade_meridian = "经脉",
    craft_equip      = "锻造",
    join_guild       = "帮派",
    arena_battle     = "竞技",
}

---@param objType string
---@return string
function M.GetObjectiveTypeName(objType)
    return OBJECTIVE_TYPE_NAMES[objType] or objType or "未知"
end

return M

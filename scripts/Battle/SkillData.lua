-- ============================================================================
-- SkillData.lua - 玩家技能数据
-- 定义各门派初始技能、高阶技能、经脉系统、绝学系统
-- ============================================================================

local M = {}

-- ============================================================================
-- 技能定义
-- ============================================================================
M.Skills = {
    -- ==================== 通用技能 ====================
    skill_normal_atk = {
        id       = "skill_normal_atk",
        name     = "普通攻击",
        type     = "physical",
        power    = 1.0,
        mpCost   = 0,
        target   = "single_enemy",
        cooldown = 0,
        level    = 1,
        maxLevel = 1,
        desc     = "普通的物理攻击",
    },
    skill_defend = {
        id       = "skill_defend",
        name     = "防御",
        type     = "defend",
        power    = 0,
        mpCost   = 0,
        target   = "self",
        cooldown = 0,
        level    = 1,
        maxLevel = 1,
        desc     = "采取防御姿态，受到的伤害减半",
    },

    -- ==================== 金行门技能 ====================
    skill_gold_slash = {
        id       = "skill_gold_slash",
        name     = "金刃斩",
        type     = "physical",
        power    = 1.5,
        mpCost   = 10,
        target   = "single_enemy",
        cooldown = 0,
        level    = 1,
        maxLevel = 10,
        element  = "GOLD",
        desc     = "金气凝聚为刃，斩击敌人",
        levelScale = { power = 0.15 },
    },
    skill_gold_storm = {
        id       = "skill_gold_storm",
        name     = "金风暴",
        type     = "physical",
        power    = 0.8,
        mpCost   = 20,
        target   = "all_enemy",
        cooldown = 2,
        level    = 1,
        maxLevel = 10,
        element  = "GOLD",
        unlockLevel = 10,
        desc     = "金风卷起，攻击所有敌人",
        levelScale = { power = 0.1 },
    },

    -- ==================== 木行门技能 ====================
    skill_wood_heal = {
        id       = "skill_wood_heal",
        name     = "木灵术",
        type     = "heal",
        power    = 1.5,
        mpCost   = 12,
        target   = "single_ally",
        cooldown = 0,
        level    = 1,
        maxLevel = 10,
        element  = "WOOD",
        desc     = "木灵之力治疗目标",
        levelScale = { power = 0.2 },
    },
    skill_wood_regen = {
        id       = "skill_wood_regen",
        name     = "生生不息",
        type     = "buff",
        power    = 0.08,
        mpCost   = 18,
        target   = "single_ally",
        cooldown = 3,
        level    = 1,
        maxLevel = 10,
        element  = "WOOD",
        unlockLevel = 10,
        effect   = { type = "regen", duration = 3, power = 0.08 },
        desc     = "为目标附加持续回复效果",
        levelScale = { power = 0.01 },
    },

    -- ==================== 水行门技能 ====================
    skill_water_bolt = {
        id       = "skill_water_bolt",
        name     = "水箭术",
        type     = "magic",
        power    = 1.4,
        mpCost   = 10,
        target   = "single_enemy",
        cooldown = 0,
        level    = 1,
        maxLevel = 10,
        element  = "WATER",
        desc     = "发射水箭攻击敌人",
        levelScale = { power = 0.15 },
    },
    skill_water_flood = {
        id       = "skill_water_flood",
        name     = "洪水满金山",
        type     = "magic",
        power    = 0.9,
        mpCost   = 22,
        target   = "all_enemy",
        cooldown = 2,
        level    = 1,
        maxLevel = 10,
        element  = "WATER",
        unlockLevel = 10,
        desc     = "召唤洪水攻击所有敌人",
        levelScale = { power = 0.1 },
    },

    -- ==================== 火行门技能 ====================
    skill_fire_strike = {
        id       = "skill_fire_strike",
        name     = "烈焰击",
        type     = "physical",
        power    = 1.3,
        mpCost   = 8,
        target   = "single_enemy",
        cooldown = 0,
        level    = 1,
        maxLevel = 10,
        element  = "FIRE",
        desc     = "燃烧拳头猛击敌人",
        levelScale = { power = 0.12 },
    },
    skill_fire_burst = {
        id       = "skill_fire_burst",
        name     = "爆燃天",
        type     = "magic",
        power    = 1.0,
        mpCost   = 20,
        target   = "all_enemy",
        cooldown = 2,
        level    = 1,
        maxLevel = 10,
        element  = "FIRE",
        unlockLevel = 10,
        effect   = { type = "burn", duration = 2, power = 0.04 },
        desc     = "天降火雨，灸烧所有敌人",
        levelScale = { power = 0.1 },
    },

    -- ==================== 土行门技能 ====================
    skill_earth_shield = {
        id       = "skill_earth_shield",
        name     = "土盾术",
        type     = "buff",
        power    = 0.3,
        mpCost   = 10,
        target   = "self",
        cooldown = 2,
        level    = 1,
        maxLevel = 10,
        element  = "EARTH",
        effect   = { type = "def_up", duration = 3, power = 0.3 },
        desc     = "召唤土盾，提升防御",
        levelScale = { power = 0.03 },
    },
    skill_earth_quake = {
        id       = "skill_earth_quake",
        name     = "地裂术",
        type     = "physical",
        power    = 1.1,
        mpCost   = 18,
        target   = "all_enemy",
        cooldown = 2,
        level    = 1,
        maxLevel = 10,
        element  = "EARTH",
        unlockLevel = 10,
        effect   = { type = "spd_down", duration = 2, power = 0.2 },
        desc     = "地裂山崩，攻击并减速所有敌人",
        levelScale = { power = 0.1 },
    },

    -- ==================== 金行门高阶技能 ====================
    skill_gold_fury = {
        id       = "skill_gold_fury",
        name     = "破军斩",
        type     = "physical",
        power    = 2.2,
        mpCost   = 28,
        target   = "single_enemy",
        cooldown = 3,
        level    = 1,
        maxLevel = 10,
        element  = "GOLD",
        unlockLevel = 30,
        effect   = { type = "def_down", duration = 2, power = 0.2 },
        desc     = "金气贯体，破敌护甲，降低防御",
        levelScale = { power = 0.2 },
    },
    skill_gold_cleave = {
        id       = "skill_gold_cleave",
        name     = "万刃齐发",
        type     = "physical",
        power    = 1.3,
        mpCost   = 35,
        target   = "all_enemy",
        cooldown = 3,
        level    = 1,
        maxLevel = 10,
        element  = "GOLD",
        unlockLevel = 50,
        desc     = "千万金刃齐飞，斐灭群敌",
        levelScale = { power = 0.15 },
    },

    -- ==================== 木行门高阶技能 ====================
    skill_wood_group_heal = {
        id       = "skill_wood_group_heal",
        name     = "春风化雨",
        type     = "heal",
        power    = 1.0,
        mpCost   = 30,
        target   = "all_ally",
        cooldown = 3,
        level    = 1,
        maxLevel = 10,
        element  = "WOOD",
        unlockLevel = 30,
        desc     = "春风化雨，治疗全体友方",
        levelScale = { power = 0.15 },
    },
    skill_wood_revive = {
        id       = "skill_wood_revive",
        name     = "起死回生",
        type     = "heal",
        power    = 0.5,
        mpCost   = 40,
        target   = "single_ally",
        cooldown = 5,
        level    = 1,
        maxLevel = 10,
        element  = "WOOD",
        unlockLevel = 50,
        effect   = { type = "revive", power = 0.3 },
        desc     = "复活已死亡友方并恢复生命",
        levelScale = { power = 0.05 },
    },

    -- ==================== 水行门高阶技能 ====================
    skill_water_ice_seal = {
        id       = "skill_water_ice_seal",
        name     = "冰封千里",
        type     = "magic",
        power    = 1.6,
        mpCost   = 26,
        target   = "single_enemy",
        cooldown = 2,
        level    = 1,
        maxLevel = 10,
        element  = "WATER",
        unlockLevel = 30,
        effect   = { type = "freeze", duration = 1, power = 0 },
        desc     = "冰寒侵袭，攻击并冻结敌人",
        levelScale = { power = 0.15 },
    },
    skill_water_tsunami = {
        id       = "skill_water_tsunami",
        name     = "海啸山崩",
        type     = "magic",
        power    = 1.5,
        mpCost   = 38,
        target   = "all_enemy",
        cooldown = 3,
        level    = 1,
        maxLevel = 10,
        element  = "WATER",
        unlockLevel = 50,
        desc     = "召唤海啸，淄灭所有敌人",
        levelScale = { power = 0.12 },
    },

    -- ==================== 火行门高阶技能 ====================
    skill_fire_inferno = {
        id       = "skill_fire_inferno",
        name     = "天火燎原",
        type     = "magic",
        power    = 1.8,
        mpCost   = 25,
        target   = "single_enemy",
        cooldown = 2,
        level    = 1,
        maxLevel = 10,
        element  = "FIRE",
        unlockLevel = 30,
        effect   = { type = "burn", duration = 3, power = 0.06 },
        desc     = "天火降世，灸烧敌人三回合",
        levelScale = { power = 0.18 },
    },
    skill_fire_explosion = {
        id       = "skill_fire_explosion",
        name     = "焰爆九天",
        type     = "magic",
        power    = 1.4,
        mpCost   = 36,
        target   = "all_enemy",
        cooldown = 3,
        level    = 1,
        maxLevel = 10,
        element  = "FIRE",
        unlockLevel = 50,
        effect   = { type = "burn", duration = 2, power = 0.04 },
        desc     = "九天真火，焚烧全场敌人",
        levelScale = { power = 0.12 },
    },

    -- ==================== 土行门高阶技能 ====================
    skill_earth_fortress = {
        id       = "skill_earth_fortress",
        name     = "金钟罩",
        type     = "buff",
        power    = 0.5,
        mpCost   = 22,
        target   = "single_ally",
        cooldown = 3,
        level    = 1,
        maxLevel = 10,
        element  = "EARTH",
        unlockLevel = 30,
        effect   = { type = "shield", duration = 3, power = 0.5 },
        desc     = "召唤金钟护体，抗受伤害",
        levelScale = { power = 0.05 },
    },
    skill_earth_mountain = {
        id       = "skill_earth_mountain",
        name     = "山岳压顶",
        type     = "physical",
        power    = 2.0,
        mpCost   = 35,
        target   = "single_enemy",
        cooldown = 3,
        level    = 1,
        maxLevel = 10,
        element  = "EARTH",
        unlockLevel = 50,
        effect   = { type = "stun", duration = 1 },
        desc     = "移山压顶，重创并眉痴敌人",
        levelScale = { power = 0.18 },
    },
}

-- ============================================================================
-- 各门派技能解锁映射 (按等级排列)
-- ============================================================================
M.ElementSkillUnlocks = {
    GOLD  = {
        { level = 1,  skillId = "skill_gold_slash" },
        { level = 10, skillId = "skill_gold_storm" },
        { level = 30, skillId = "skill_gold_fury" },
        { level = 50, skillId = "skill_gold_cleave" },
    },
    WOOD  = {
        { level = 1,  skillId = "skill_wood_heal" },
        { level = 10, skillId = "skill_wood_regen" },
        { level = 30, skillId = "skill_wood_group_heal" },
        { level = 50, skillId = "skill_wood_revive" },
    },
    WATER = {
        { level = 1,  skillId = "skill_water_bolt" },
        { level = 10, skillId = "skill_water_flood" },
        { level = 30, skillId = "skill_water_ice_seal" },
        { level = 50, skillId = "skill_water_tsunami" },
    },
    FIRE  = {
        { level = 1,  skillId = "skill_fire_strike" },
        { level = 10, skillId = "skill_fire_burst" },
        { level = 30, skillId = "skill_fire_inferno" },
        { level = 50, skillId = "skill_fire_explosion" },
    },
    EARTH = {
        { level = 1,  skillId = "skill_earth_shield" },
        { level = 10, skillId = "skill_earth_quake" },
        { level = 30, skillId = "skill_earth_fortress" },
        { level = 50, skillId = "skill_earth_mountain" },
    },
}

-- ============================================================================
-- 技能升级消耗表 (等级 → {exp, silver})
-- ============================================================================
M.SkillUpgradeCost = {
    [2]  = { exp = 200,   silver = 100 },
    [3]  = { exp = 500,   silver = 250 },
    [4]  = { exp = 1000,  silver = 500 },
    [5]  = { exp = 2000,  silver = 1000 },
    [6]  = { exp = 4000,  silver = 2000 },
    [7]  = { exp = 8000,  silver = 4000 },
    [8]  = { exp = 15000, silver = 8000 },
    [9]  = { exp = 30000, silver = 15000 },
    [10] = { exp = 50000, silver = 30000 },
}

--- 获取技能升级消耗
function M.GetUpgradeCost(targetLevel)
    return M.SkillUpgradeCost[targetLevel]
end

-- ============================================================================
-- 经脉系统数据
-- ============================================================================
M.Meridians = {
    {
        id    = "ren",
        name  = "任脉",
        desc  = "打通任脉，提升生命上限与防御",
        maxLevel = 10,
        bonusPerLevel = { maxHp = 50, defense = 3 },
    },
    {
        id    = "du",
        name  = "督脉",
        desc  = "打通督脉，提升攻击与法攻",
        maxLevel = 10,
        bonusPerLevel = { attack = 5, magicAtk = 5 },
    },
    {
        id    = "chong",
        name  = "冲脉",
        desc  = "打通冲脉，提升速度与暴击",
        maxLevel = 10,
        bonusPerLevel = { speed = 3, critRate = 0.005 },
    },
    {
        id    = "dai",
        name  = "带脉",
        desc  = "打通带脉，提升法防与法力上限",
        maxLevel = 10,
        bonusPerLevel = { maxMp = 30, magicDef = 4 },
    },
}

--- 经脉升级消耗 (等级 → {exp, silver})
M.MeridianUpgradeCost = {
    [2]  = { exp = 300,   silver = 200 },
    [3]  = { exp = 800,   silver = 500 },
    [4]  = { exp = 1500,  silver = 1000 },
    [5]  = { exp = 3000,  silver = 2000 },
    [6]  = { exp = 6000,  silver = 4000 },
    [7]  = { exp = 12000, silver = 8000 },
    [8]  = { exp = 24000, silver = 15000 },
    [9]  = { exp = 48000, silver = 30000 },
    [10] = { exp = 80000, silver = 50000 },
}

--- 获取经脉信息
function M.GetMeridian(meridianId)
    for _, m in ipairs(M.Meridians) do
        if m.id == meridianId then return m end
    end
    return nil
end

--- 获取经脉升级消耗
function M.GetMeridianUpgradeCost(targetLevel)
    return M.MeridianUpgradeCost[targetLevel]
end

--- 计算经脉属性加成
function M.CalcMeridianBonus(meridianId, level)
    local m = M.GetMeridian(meridianId)
    if not m or level < 1 then return {} end
    local bonus = {}
    for stat, perLvl in pairs(m.bonusPerLevel) do
        bonus[stat] = perLvl * level
    end
    return bonus
end

-- ============================================================================
-- 绝学系统数据
-- 3条路线分别对应元素特性，每个门派都有独立的绝学
-- ============================================================================
M.UltimateTechniques = {
    GOLD = {
        {
            id    = "ulti_gold_1",
            name  = "金刚不坏",
            desc  = "金气护体，永久提升攻击与防御",
            maxLevel = 5,
            activateCost = { silver = 2000 },
            upgradeCostPerLevel = { silver = 1500, exp = 3000 },
            bonusPerLevel = { attack = 8, defense = 5 },
        },
        {
            id    = "ulti_gold_2",
            name  = "白虎杀意",
            desc  = "激发白虎杀意，提升暴击率与暴击伤害",
            maxLevel = 5,
            activateCost = { silver = 5000 },
            upgradeCostPerLevel = { silver = 3000, exp = 6000 },
            bonusPerLevel = { critRate = 0.02, critDmg = 0.1 },
            requireLevel = 30,
        },
        {
            id    = "ulti_gold_3",
            name  = "天罡神兵",
            desc  = "召唤天罡神兵，大幅提升攻击和速度",
            maxLevel = 5,
            activateCost = { silver = 10000 },
            upgradeCostPerLevel = { silver = 5000, exp = 10000 },
            bonusPerLevel = { attack = 15, speed = 5 },
            requireLevel = 60,
        },
    },
    WOOD = {
        {
            id    = "ulti_wood_1",
            name  = "木灵复苏",
            desc  = "木灵体质，提升生命与治疗效果",
            maxLevel = 5,
            activateCost = { silver = 2000 },
            upgradeCostPerLevel = { silver = 1500, exp = 3000 },
            bonusPerLevel = { maxHp = 60, magicAtk = 4 },
        },
        {
            id    = "ulti_wood_2",
            name  = "万物春生",
            desc  = "万物复苏，提升法防与生命上限",
            maxLevel = 5,
            activateCost = { silver = 5000 },
            upgradeCostPerLevel = { silver = 3000, exp = 6000 },
            bonusPerLevel = { magicDef = 6, maxHp = 40 },
            requireLevel = 30,
        },
        {
            id    = "ulti_wood_3",
            name  = "天地同寿",
            desc  = "与天地同寿，大幅提升所有防御属性",
            maxLevel = 5,
            activateCost = { silver = 10000 },
            upgradeCostPerLevel = { silver = 5000, exp = 10000 },
            bonusPerLevel = { maxHp = 100, defense = 8, magicDef = 8 },
            requireLevel = 60,
        },
    },
    WATER = {
        {
            id    = "ulti_water_1",
            name  = "海潮蒙召",
            desc  = "海潮之力，提升法力与法攻",
            maxLevel = 5,
            activateCost = { silver = 2000 },
            upgradeCostPerLevel = { silver = 1500, exp = 3000 },
            bonusPerLevel = { magicAtk = 8, maxMp = 30 },
        },
        {
            id    = "ulti_water_2",
            name  = "寒江独铓",
            desc  = "寒冰之力，提升法攻和法防",
            maxLevel = 5,
            activateCost = { silver = 5000 },
            upgradeCostPerLevel = { silver = 3000, exp = 6000 },
            bonusPerLevel = { magicAtk = 6, magicDef = 6 },
            requireLevel = 30,
        },
        {
            id    = "ulti_water_3",
            name  = "北海玄武",
            desc  = "北海玄武真经，大幅提升法攻和暴击",
            maxLevel = 5,
            activateCost = { silver = 10000 },
            upgradeCostPerLevel = { silver = 5000, exp = 10000 },
            bonusPerLevel = { magicAtk = 15, critRate = 0.015, critDmg = 0.08 },
            requireLevel = 60,
        },
    },
    FIRE = {
        {
            id    = "ulti_fire_1",
            name  = "烈焰焦火",
            desc  = "烈焰之心，提升攻击与速度",
            maxLevel = 5,
            activateCost = { silver = 2000 },
            upgradeCostPerLevel = { silver = 1500, exp = 3000 },
            bonusPerLevel = { attack = 6, speed = 4 },
        },
        {
            id    = "ulti_fire_2",
            name  = "三昧真火",
            desc  = "三昧真火，提升暴击率和攻击",
            maxLevel = 5,
            activateCost = { silver = 5000 },
            upgradeCostPerLevel = { silver = 3000, exp = 6000 },
            bonusPerLevel = { attack = 5, critRate = 0.015 },
            requireLevel = 30,
        },
        {
            id    = "ulti_fire_3",
            name  = "浴火凤凰",
            desc  = "浴火重生，大幅提升攻击和速度",
            maxLevel = 5,
            activateCost = { silver = 10000 },
            upgradeCostPerLevel = { silver = 5000, exp = 10000 },
            bonusPerLevel = { attack = 12, speed = 8, critDmg = 0.1 },
            requireLevel = 60,
        },
    },
    EARTH = {
        {
            id    = "ulti_earth_1",
            name  = "厚土载物",
            desc  = "大地之力，提升防御与生命",
            maxLevel = 5,
            activateCost = { silver = 2000 },
            upgradeCostPerLevel = { silver = 1500, exp = 3000 },
            bonusPerLevel = { defense = 6, maxHp = 50 },
        },
        {
            id    = "ulti_earth_2",
            name  = "磐石之躯",
            desc  = "磐石护体，提升防御和法防",
            maxLevel = 5,
            activateCost = { silver = 5000 },
            upgradeCostPerLevel = { silver = 3000, exp = 6000 },
            bonusPerLevel = { defense = 8, magicDef = 6 },
            requireLevel = 30,
        },
        {
            id    = "ulti_earth_3",
            name  = "泰山压顶",
            desc  = "泰山之威，大幅提升防御、法防和生命",
            maxLevel = 5,
            activateCost = { silver = 10000 },
            upgradeCostPerLevel = { silver = 5000, exp = 10000 },
            bonusPerLevel = { defense = 12, magicDef = 10, maxHp = 80 },
            requireLevel = 60,
        },
    },
}

--- 获取绝学信息
function M.GetUltimateTechnique(elementId, ultiId)
    local ultis = M.UltimateTechniques[elementId]
    if not ultis then return nil end
    for _, u in ipairs(ultis) do
        if u.id == ultiId then return u end
    end
    return nil
end

--- 获取绝学列表
function M.GetUltimateTechniques(elementId)
    return M.UltimateTechniques[elementId] or {}
end

-- ============================================================================
-- 各门派初始技能映射
-- ============================================================================
M.ElementStartSkills = {
    GOLD  = { "skill_normal_atk", "skill_defend", "skill_gold_slash" },
    WOOD  = { "skill_normal_atk", "skill_defend", "skill_wood_heal" },
    WATER = { "skill_normal_atk", "skill_defend", "skill_water_bolt" },
    FIRE  = { "skill_normal_atk", "skill_defend", "skill_fire_strike" },
    EARTH = { "skill_normal_atk", "skill_defend", "skill_earth_shield" },
}


-- ============================================================================
-- 宠物天书战斗触发数据（对接 PetTomeSystem）
-- ============================================================================
M.PetTomeTriggerData = {
    tome_xiuluo      = { trigger = "onMagicAtk", category = "magic",    priority = 80, effect = { comboCount = 1, comboDmgReduce = 0.7, triggerRate = 0.20 }, aiPrefer = { "magic" } },
    tome_nuji        = { trigger = "onMagicAtk", category = "magic",    priority = 70, effect = { critMult = 1.5, triggerRate = 0.20 }, aiPrefer = { "magic" } },
    tome_xiangmozhan = { trigger = "onMagicAtk", category = "magic",    priority = 65, effect = { ignoreResist = 1.0, triggerRate = 0.25 }, aiPrefer = { "magic" } },
    tome_kuangbao    = { trigger = "onPhysAtk",  category = "physical", priority = 80, effect = { splashCount = 2, splashDmg = 0.5, triggerRate = 0.25 }, aiPrefer = { "physical" } },
    tome_potian      = { trigger = "onPhysAtk",  category = "physical", priority = 70, effect = { ignoreDef = 1.0, triggerRate = 0.25 }, aiPrefer = { "physical" } },
    tome_moyin       = { trigger = "onPhysAtk",  category = "physical", priority = 60, effect = { mpSteal = 0.20, triggerRate = 0.25 }, aiPrefer = { "physical" } },
    tome_jinglei     = { trigger = "onPhysAtk",  category = "element",  priority = 55, element = "GOLD",  effect = { extraDmgMult = 0.4, triggerRate = 0.30 }, aiPrefer = { "physical" } },
    tome_qingmu      = { trigger = "onPhysAtk",  category = "element",  priority = 55, element = "WOOD",  effect = { extraDmgMult = 0.4, triggerRate = 0.30 }, aiPrefer = { "physical" } },
    tome_hanbing     = { trigger = "onPhysAtk",  category = "element",  priority = 55, element = "WATER", effect = { extraDmgMult = 0.4, triggerRate = 0.30 }, aiPrefer = { "physical" } },
    tome_lieyan      = { trigger = "onPhysAtk",  category = "element",  priority = 55, element = "FIRE",  effect = { extraDmgMult = 0.4, triggerRate = 0.30 }, aiPrefer = { "physical" } },
    tome_suishi      = { trigger = "onPhysAtk",  category = "element",  priority = 55, element = "EARTH", effect = { extraDmgMult = 0.4, triggerRate = 0.30 }, aiPrefer = { "physical" } },
    tome_xianfeng    = { trigger = "onComboHit", category = "defense",  priority = 40, effect = { blockCombo = true, triggerRate = 0.25 } },
    tome_yunti       = { trigger = "onCritHit",  category = "defense",  priority = 40, effect = { blockCrit = true, triggerRate = 0.25 } },
    tome_fanji       = { trigger = "onPhysHit",  category = "defense",  priority = 45, effect = { counterDmgPct = 0.6, triggerRate = 0.20 } },
    tome_jinzhong    = { trigger = "onBattleEnd",category = "defense",  priority = 10, effect = { lifespanSave = 0.5, triggerRate = 1.0 } },
    tome_fengzhen    = { trigger = "onPhysHit",  category = "defense",  priority = 45, effect = { dmgReducePct = 0.40, triggerRate = 0.25 } },
}

-- ============================================================================
-- 宠物顿悟技能战斗数据（对接 PetEpiphanySystem）
-- ============================================================================
M.PetEpiphanySkillData = {
    epiphany_poison = {
        name = "死亡毒", type = "passive", trigger = "onAtk", priority = 55,
        effect = { poisonPower = 0.05, duration = 3, triggerRate = 0.20 }, aiHint = "attack",
    },
    epiphany_drain = {
        name = "吸血", type = "passive", trigger = "onPhysAtk", priority = 65,
        effect = { healPct = 0.08, triggerRate = 0.25 }, aiHint = "physical",
    },
    epiphany_frenzy = {
        name = "狂暴之力", type = "passive", trigger = "onHpLow", priority = 75,
        effect = { atkMult = 1.20, hpThreshold = 0.3 }, aiHint = "physical_when_low_hp",
    },
    epiphany_iron_skin = {
        name = "铁骨", type = "passive", trigger = "onHit", priority = 45,
        effect = { defMult = 1.10, duration = 2, triggerRate = 0.20 }, aiHint = "defense",
    },
    epiphany_swift = {
        name = "疾风", type = "passive", trigger = "onBattleStart", priority = 35,
        effect = { spdMult = 1.08 }, aiHint = "passive_stat",
    },
    epiphany_critical = {
        name = "致命一击", type = "passive", trigger = "onPassive", priority = 60,
        effect = { critRateAdd = 0.03 }, aiHint = "attack",
    },
    epiphany_counter = {
        name = "反击", type = "passive", trigger = "onPhysHit", priority = 45,
        effect = { counterRate = 0.15, counterDmg = 0.6 }, aiHint = "counter",
    },
    epiphany_revive = {
        name = "复活", type = "passive", trigger = "onDeath", priority = 90,
        effect = { reviveRate = 0.15, reviveHpPct = 0.20 }, aiHint = "survive",
    },
}

-- ============================================================================
-- 帮派技能战斗属性数据（与 Config.GuildData.GuildSkills 保持字段兼容）
-- ============================================================================
M.GuildBattleSkills = {
    -- Config.GuildData 使用的新式ID
    skill_attack  = { name = "物攻修炼", maxLevel = 20, effectPerLevel = { attack = 12 }, battleAttr = true },
    skill_magic   = { name = "法攻修炼", maxLevel = 20, effectPerLevel = { magicAtk = 12 }, battleAttr = true },
    skill_defense = { name = "防御修炼", maxLevel = 20, effectPerLevel = { defense = 10 }, battleAttr = true },
    skill_hp      = { name = "气血修炼", maxLevel = 20, effectPerLevel = { maxHp = 120 }, battleAttr = true },
    skill_speed   = { name = "速度修炼", maxLevel = 20, effectPerLevel = { speed = 4 }, battleAttr = true },
    skill_combo   = { name = "连击修炼", maxLevel = 10, effectPerLevel = { comboRate = 0.003 }, battleAttr = true },
    skill_counter = { name = "反击修炼", maxLevel = 10, effectPerLevel = { counterRate = 0.003 }, battleAttr = true },
    skill_resist  = { name = "抗障修炼", maxLevel = 20, effectPerLevel = { allResistAbnormal = 1 }, battleAttr = true },
    skill_exp     = { name = "经验加成", maxLevel = 10, effectPerLevel = { expBonus = 0.01 }, battleAttr = false },
    skill_dao     = { name = "道行加成", maxLevel = 10, effectPerLevel = { daoBonus = 0.01 }, battleAttr = false },

    -- SkillManager/PlayerData 现存旧式ID，按战斗属性直接生效
    qiangshen = { name = "强身术", maxLevel = 160, effectPerLevel = { maxHp = 18 }, battleAttr = true },
    shenti    = { name = "神体术", maxLevel = 160, effectPerLevel = { defense = 3, magicDef = 2 }, battleAttr = true },
    jifeng    = { name = "疾风步", maxLevel = 160, effectPerLevel = { speed = 1 }, battleAttr = true },
    fahun     = { name = "法魂术", maxLevel = 160, effectPerLevel = { magicAtk = 4 }, battleAttr = true },
    wupo      = { name = "武魄术", maxLevel = 160, effectPerLevel = { attack = 4 }, battleAttr = true },
}

-- ============================================================================
-- 辅助函数
-- ============================================================================

local function CopyTable(src)
    if type(src) ~= "table" then return src end
    local dst = {}
    for k, v in pairs(src) do dst[k] = CopyTable(v) end
    return dst
end

local function ScaleEffect(effect, level)
    local e = CopyTable(effect or {})
    local lv = math.max(1, level or 1)
    -- 与 PetEpiphanySystem.levelDescs 保持一致，避免战斗侧另算一套成长
    if e.poisonPower then e.poisonPower = ({0.05, 0.10, 0.15, 0.20, 0.30})[math.min(lv, 5)] or e.poisonPower end
    if e.healPct then e.healPct = ({0.08, 0.10, 0.12, 0.15, 0.20})[math.min(lv, 5)] or e.healPct end
    if e.atkMult then e.atkMult = ({1.20, 1.25, 1.30, 1.35, 1.45})[math.min(lv, 5)] or e.atkMult end
    if e.defMult then e.defMult = ({1.10, 1.12, 1.15, 1.18, 1.25})[math.min(lv, 5)] or e.defMult end
    if e.spdMult then e.spdMult = ({1.08, 1.10, 1.12, 1.15, 1.20})[math.min(lv, 5)] or e.spdMult end
    if e.critRateAdd then e.critRateAdd = ({0.03, 0.05, 0.07, 0.10, 0.15})[math.min(lv, 5)] or e.critRateAdd end
    if e.counterRate then e.counterRate = ({0.15, 0.18, 0.20, 0.23, 0.28})[math.min(lv, 5)] or e.counterRate end
    if e.reviveRate then e.reviveRate = ({0.15, 0.18, 0.20, 0.25, 0.30})[math.min(lv, 5)] or e.reviveRate end
    if e.reviveHpPct then e.reviveHpPct = ({0.20, 0.25, 0.30, 0.35, 0.50})[math.min(lv, 5)] or e.reviveHpPct end
    return e
end

--- 获取技能数据 (含等级缩放)
function M.GetSkill(skillId, level)
    local base = M.Skills[skillId]
    if not base then return nil end

    level = level or base.level or 1
    local skill = {}
    for k, v in pairs(base) do
        skill[k] = v
    end
    skill.level = level

    -- 等级缩放
    if base.levelScale and level > 1 then
        local extra = level - 1
        if base.levelScale.power then
            skill.power = base.power + base.levelScale.power * extra
        end
        if skill.effect and base.levelScale.power then
            skill.effect = {}
            for k, v in pairs(base.effect) do
                skill.effect[k] = v
            end
            if base.effect.power then
                skill.effect.power = base.effect.power + base.levelScale.power * extra * 0.5
            end
        end
    end

    return skill
end

--- 获取天书触发数据
function M.GetPetTomeTriggerData(tomeId)
    local id = tomeId
    if type(tomeId) == "table" then id = tomeId.id or tomeId.tomeId end
    local base = M.PetTomeTriggerData[id]
    return base and CopyTable(base) or nil
end

--- 获取顿悟技能战斗数据（含等级缩放）
function M.GetPetEpiphanySkillData(skillId, level)
    local base = M.PetEpiphanySkillData[skillId]
    if not base then return nil end
    local data = CopyTable(base)
    data.id = skillId
    data.level = level or 1
    data.effect = ScaleEffect(base.effect, data.level)
    return data
end

--- 获取帮派技能战斗加成
function M.CalcGuildSkillBattleBonus(guildSkills)
    local bonus = {}
    if not guildSkills then return bonus end
    for skillId, level in pairs(guildSkills) do
        local def = M.GuildBattleSkills[skillId]
        if def and def.battleAttr and type(level) == "number" and level > 0 then
            local lv = math.min(level, def.maxLevel or level)
            for attr, perLevel in pairs(def.effectPerLevel or {}) do
                bonus[attr] = (bonus[attr] or 0) + perLevel * lv
            end
        end
    end
    return bonus
end

--- 获取门派初始技能列表
function M.GetStartSkills(elementId)
    local skillIds = M.ElementStartSkills[elementId]
    if not skillIds then return {} end

    local skills = {}
    for _, sid in ipairs(skillIds) do
        local s = M.GetSkill(sid, 1)
        if s then
            table.insert(skills, s)
        end
    end
    return skills
end

return M

-- ============================================================================
-- ForgeData.lua - 锻造数据配置（一比一问道风格）
-- 炼化链(蓝→粉→金→绿)、改造强化、共鸣配置
-- ============================================================================

local M = {}

-- ============================================================================
-- 品质升级序列（炼化链）
-- ============================================================================
M.QualityList = { "WHITE", "BLUE", "PURPLE", "GOLD", "GREEN" }

-- ============================================================================
-- 炼化配置
-- ============================================================================
M.RefineCraft = {
    {
        fromQuality = 2,  -- BLUE
        toQuality   = 3,  -- PURPLE
        name        = "蓝→粉",
        needItem    = "pink_crystal",
        needCount   = 1,
        needGoldDust = 3,  -- 需要3个金色粉材（粉材等级≥装备等级）
        needSilver  = 50000,
        successRate = 1.0,
        addAttrCount = 1,
        minLevel    = 60,
        desc        = "消耗1个超级粉水晶+3个金色粉材，新增1条粉色属性",
    },
    {
        fromQuality = 3,  -- PURPLE
        toQuality   = 4,  -- GOLD
        name        = "粉→金",
        needItem    = "gold_crystal",
        needCount   = 1,  -- 最少1颗，1-2颗只升品质不加黄属性，3-6颗有成功率和黄属性
        needGoldDust = 3,  -- 需要3个金色粉材
        needSilver  = 150000,
        successRate = 0.75,
        addAttrCount = 1,
        minLevel    = 60,
        minCrystalForAttr = 3,  -- 小于此数只升级品质，不附加黄属性
        desc        = "消耗1-6个黄水晶（1-2颗只升品质，3-6颗有黄属性+成功率），3个金色粉材",
    },
    {
        fromQuality = 4,  -- GOLD
        toQuality   = 5,  -- GREEN
        name        = "金→绿（套装）",
        needItem    = "green_crystal",
        needCount   = 1,
        needGoldDust = 5,  -- 需要5个金色粉材
        needSilver  = 300000,
        successRate = 1.0,
        addAttrCount = 2,
        minLevel    = 70,
        desc        = "消耗1个超级绿水晶+5个金色粉材，新增2条绿色属性（1明1暗），可选择五行相性",
        isSuit       = true,
    },
}

--- 计算炼化黄属性实际成功率（基于投入的黄水晶数量）
--- 规则：投入1-2颗只升级品质（toQuality=4），不加黄属性，100%成功
---      投入3-6颗有黄属性，成功率随数量提升
function M.CalcRefineQualitySuccessRate(cfg, crystalCount)
    crystalCount = crystalCount or cfg.needCount
    -- 小于最小黄属性阈值时，只升品质不加黄属性，100%成功
    if cfg.minCrystalForAttr and crystalCount < cfg.minCrystalForAttr then
        return 1.0
    end
    if cfg.successRate >= 1.0 then return 1.0 end
    crystalCount = math.max(cfg.minCrystalForAttr or 3, math.min(6, crystalCount))
    if crystalCount >= 6 then return 1.0 end
    local rates = { [3] = 0.75, [4] = 0.87, [5] = 0.94 }
    return rates[crystalCount] or 0.75
end

-- ============================================================================
-- 改造（强化）等级配置（改一到改十二）
-- 官方规则：
--   - 武器用超级灵石，防具用超级晶石
--   - 1-3级 100%成功，消耗2颗
--   - 4级+ 有失败，累计完成度，到100%必成
--   - 每次消耗2-6颗，放越多成功率越高
--   - 改5奖励：额外所有属性
-- ============================================================================
M.RefineLevels = {
    { level = 1,  name = "改一",   baseSuccess = 1.0,  minStone = 1, maxStone = 1, costSilver = 2000,   weaponBonus = { attack = 20 }, armorBonus = { defense = 10, maxHp = 100 }, extraAllAttr = 0 },
    { level = 2,  name = "改二",   baseSuccess = 1.0,  minStone = 1, maxStone = 1, costSilver = 5000,   weaponBonus = { attack = 50 }, armorBonus = { defense = 20, maxHp = 200 }, extraAllAttr = 0 },
    { level = 3,  name = "改三",   baseSuccess = 1.0,  minStone = 1, maxStone = 1, costSilver = 10000,  weaponBonus = { attack = 100 }, armorBonus = { defense = 40, maxHp = 400 }, extraAllAttr = 0 },
    { level = 4,  name = "改四",   baseSuccess = 0.60, minStone = 1, maxStone = 6, costSilver = 25000,  weaponBonus = { attack = 180 }, armorBonus = { defense = 70, maxHp = 700 }, extraAllAttr = 0 },
    { level = 5,  name = "改五",   baseSuccess = 0.45, minStone = 1, maxStone = 6, costSilver = 50000,  weaponBonus = { attack = 300 }, armorBonus = { defense = 120, maxHp = 1200 }, extraAllAttr = 3 },
    { level = 6,  name = "改六",   baseSuccess = 0.35, minStone = 1, maxStone = 6, costSilver = 100000, weaponBonus = { attack = 500 }, armorBonus = { defense = 200, maxHp = 2000 }, extraAllAttr = 5 },
    { level = 7,  name = "改七",   baseSuccess = 0.25, minStone = 1, maxStone = 6, costSilver = 200000, weaponBonus = { attack = 800 }, armorBonus = { defense = 350, maxHp = 3500 }, extraAllAttr = 7 },
    { level = 8,  name = "改八",   baseSuccess = 0.15, minStone = 1, maxStone = 6, costSilver = 400000, weaponBonus = { attack = 1200 }, armorBonus = { defense = 500, maxHp = 5000 }, extraAllAttr = 10 },
    { level = 9,  name = "改九",   baseSuccess = 0.08, minStone = 1, maxStone = 6, costSilver = 800000, weaponBonus = { attack = 2000 }, armorBonus = { defense = 800, maxHp = 8000 }, extraAllAttr = 12 },
    { level = 10, name = "改十",   baseSuccess = 0.04, minStone = 1, maxStone = 6, costSilver = 1500000, weaponBonus = { attack = 3500 }, armorBonus = { defense = 1200, maxHp = 12000 }, extraAllAttr = 15 },
    { level = 11, name = "改十一", baseSuccess = 0.02, minStone = 1, maxStone = 6, costSilver = 3000000, weaponBonus = { attack = 5000 }, armorBonus = { defense = 2000, maxHp = 20000 }, extraAllAttr = 18 },
    { level = 12, name = "改十二", baseSuccess = 0.01, minStone = 1, maxStone = 6, costSilver = 6000000, weaponBonus = { attack = 8000 }, armorBonus = { defense = 3500, maxHp = 35000 }, extraAllAttr = 20 },
}

--- 计算改造实际成功率（基于投入的石头数量）
function M.CalcRefineSuccessRate(levelCfg, stoneCount)
    if levelCfg.baseSuccess >= 1.0 then return 1.0 end
    stoneCount = math.max(levelCfg.minStone, math.min(levelCfg.maxStone, stoneCount or levelCfg.minStone))
    if levelCfg.maxStone <= levelCfg.minStone then return levelCfg.baseSuccess end
    local ratio = (stoneCount - levelCfg.minStone) / (levelCfg.maxStone - levelCfg.minStone)
    local maxBoost = (1.0 - levelCfg.baseSuccess) * 0.6
    return math.min(1.0, levelCfg.baseSuccess + maxBoost * ratio)
end

--- 获取改造武器消耗的道具ID
function M.GetRefineStoneId(slot)
    if slot == "weapon" then return "super_ling_shi" end
    return "super_jing_shi"
end

--- 获取改造加成（统一接口）
function M.GetRefineBonus(refineLevel, slot)
    local lv = nil
    for _, l in ipairs(M.RefineLevels) do
        if l.level == refineLevel then lv = l; break end
    end
    if not lv then return {} end
    local bonus = {}
    if slot == "weapon" then
        for k, v in pairs(lv.weaponBonus) do bonus[k] = v end
    else
        for k, v in pairs(lv.armorBonus) do bonus[k] = v end
    end
    if lv.extraAllAttr > 0 then
        bonus.allAttr = lv.extraAllAttr
    end
    return bonus
end

-- ============================================================================
-- 强化附加属性（用超级圣水晶+同等级同属性超级黑水晶提升词条数值）
-- 官方规则：
--   - 消耗1颗同等级同属性超级黑水晶 + 1颗超级圣水晶
--   - 失败累计完成度，到100%必成
--   - 失败时黑水晶不消失
-- ============================================================================
M.BonusEnhance = {
    { enhanceLevel = 1,  successRate = 0.9,  costSaintCrystal = 1, costBlackCrystal = 1, costSilver = 10000,  minFactor = 1.0, maxFactor = 1.1, completionPerFail = 20 },
    { enhanceLevel = 2,  successRate = 0.8,  costSaintCrystal = 1, costBlackCrystal = 1, costSilver = 20000,  minFactor = 1.1, maxFactor = 1.2, completionPerFail = 15 },
    { enhanceLevel = 3,  successRate = 0.7,  costSaintCrystal = 1, costBlackCrystal = 1, costSilver = 40000,  minFactor = 1.2, maxFactor = 1.3, completionPerFail = 12 },
    { enhanceLevel = 4,  successRate = 0.6,  costSaintCrystal = 1, costBlackCrystal = 1, costSilver = 80000,  minFactor = 1.3, maxFactor = 1.4, completionPerFail = 10 },
    { enhanceLevel = 5,  successRate = 0.5,  costSaintCrystal = 1, costBlackCrystal = 1, costSilver = 150000, minFactor = 1.4, maxFactor = 1.5, completionPerFail = 8 },
}

-- 改造完成度/属性系数补充
M.RefineCompletion = {
    { level = 1, failProgress = 100 }, { level = 2, failProgress = 100 }, { level = 3, failProgress = 100 },
    { level = 4, failProgress = 20 }, { level = 5, failProgress = 15 }, { level = 6, failProgress = 12 },
    { level = 7, failProgress = 9 }, { level = 8, failProgress = 7 }, { level = 9, failProgress = 5 },
    { level = 10, failProgress = 3 }, { level = 11, failProgress = 2 }, { level = 12, failProgress = 1 },
}
M.QualityCraftConditions = {
    pink = { minLevel = 60, baseQuality = "BLUE", needItems = { pink_crystal = 1, gold_dust = 3 }, resultAttr = "粉属性", keepOriginalAttrs = true },
    yellow = { minLevel = 60, baseQuality = "PURPLE", needItems = { gold_crystal = "1-6", gold_dust = 3 }, resultAttr = "黄属性", keepOriginalAttrs = true },
    green = { minLevel = 70, baseQuality = "GOLD", needItems = { green_crystal = 1, gold_dust = 5 }, resultAttr = "绿套装属性", needPhase = true, keepOriginalAttrs = true },
}
M.RefineAttrRate = {
    weapon = { [1]=1.08,[2]=1.18,[3]=1.32,[4]=1.52,[5]=1.80,[6]=2.15,[7]=2.60,[8]=3.15,[9]=3.85,[10]=4.70,[11]=5.75,[12]=7.00 },
    armor  = { [1]=1.06,[2]=1.14,[3]=1.26,[4]=1.42,[5]=1.65,[6]=1.95,[7]=2.35,[8]=2.80,[9]=3.40,[10]=4.10,[11]=5.00,[12]=6.10 },
}

-- ============================================================================
-- 装备打造配方（按等级划分）
-- ============================================================================
M.CraftRecipes = {
    { id = "wpn_iron_sword",   name = "青铜剑",   slot = "weapon",       level = 10, element = "GOLD",  costSilver = 5000,   materials = { iron_ore = 5, beast_leather = 3 } },
    { id = "wpn_flame_blade",  name = "玄火刀",   slot = "weapon",       level = 25, element = "FIRE",  costSilver = 20000,  materials = { iron_ore = 10, spirit_stone = 5, beast_leather = 5 } },
    { id = "wpn_frost_staff",  name = "霜华杖",   slot = "weapon",       level = 25, element = "WATER", costSilver = 20000,  materials = { iron_ore = 10, spirit_stone = 5, beast_leather = 5 } },
    { id = "wpn_thunder_hammer", name = "奔雷锤", slot = "weapon",       level = 35, element = "GOLD",  costSilver = 50000,  materials = { iron_ore = 15, spirit_stone = 8, demon_core = 2 } },
    { id = "wpn_spirit_sword", name = "灵风剑",   slot = "weapon",       level = 50, element = "WOOD",  costSilver = 100000, materials = { iron_ore = 20, spirit_stone = 12, demon_core = 5 } },
    { id = "armor_dao_robe",   name = "道袍",     slot = "armor",        level = 25, costSilver = 15000,  materials = { beast_leather = 8, spirit_stone = 3, iron_ore = 5 } },
    { id = "helm_spirit",      name = "灵韵冠",   slot = "helmet",       level = 30, costSilver = 25000,  materials = { iron_ore = 8, spirit_stone = 5, beast_leather = 5 } },
    { id = "waist_spirit",     name = "灵犀带",   slot = "waist",        level = 30, costSilver = 20000,  materials = { beast_leather = 8, spirit_stone = 3, iron_ore = 3 } },
    { id = "shoes_cloud",      name = "踏云靴",   slot = "shoes",        level = 25, costSilver = 18000,  materials = { beast_leather = 6, spirit_stone = 3, iron_ore = 3 } },
    { id = "neck_spirit",      name = "灵蕴链",   slot = "necklace",     level = 25, costSilver = 25000,  materials = { spirit_stone = 8, demon_core = 2, iron_ore = 3 } },
    { id = "jade_spirit",      name = "灵玉佩",   slot = "jade_pendant", level = 25, costSilver = 25000,  materials = { spirit_stone = 8, demon_core = 2, beast_leather = 3 } },
    { id = "brace_jade",       name = "灵玉镯",   slot = "bracelet",     level = 25, costSilver = 20000,  materials = { spirit_stone = 6, demon_core = 2, iron_ore = 5 } },
}

-- ============================================================================
-- 共鸣配置（4件同等级同相性绿装激活）
-- ============================================================================
M.ResonanceConfig = {
    {
        suitPhase = "GOLD",
        suitName  = "金套",
        desc      = "增加法术攻击",
        bonus     = { magicAtk = 200, allPhase = 2, criticalRate = 5, ignoreResistAll = 3 },
        resonance = { magicAtk = 80, allPhase = 1, criticalRate = 2 },
    },
    {
        suitPhase = "WOOD",
        suitName  = "木套",
        desc      = "增加气血上限",
        bonus     = { maxHp = 2000, vitality = 8, allResistAbnormal = 5 },
        resonance = { maxHp = 800, vitality = 3, allResist = 2 },
    },
    {
        suitPhase = "WATER",
        suitName  = "水套",
        desc      = "增加防御",
        bonus     = { defense = 150, endurance = 8, allResist = 5 },
        resonance = { defense = 60, endurance = 3, dodgeRate = 2 },
    },
    {
        suitPhase = "FIRE",
        suitName  = "火套",
        desc      = "增加速度",
        bonus     = { speed = 50, agility = 8, dodgeRate = 3 },
        resonance = { speed = 20, agility = 3, allResistAbnormal = 2 },
    },
    {
        suitPhase = "EARTH",
        suitName  = "土套",
        desc      = "增加物理攻击",
        bonus     = { attack = 200, strength = 8, criticalRate = 5, comboRate = 3 },
        resonance = { attack = 80, strength = 3, criticalRate = 2 },
    },
}

-- ============================================================================
-- 生成额外属性（炼化后新增/替换）
-- ============================================================================
function M.GenerateExtraAttrs(qualityId, level)
    local attrs = {}
    local attrCount = 0
    local qualityMap = { WHITE = 0, BLUE = 1, PURPLE = 2, GOLD = 3, GREEN = 4 }
    local count = qualityMap[qualityId] or 0

    local pool = {
        { stat = "attack",       min = 1,   max = 8,   weight = 10 },
        { stat = "defense",      min = 1,   max = 5,   weight = 10 },
        { stat = "magicAtk",     min = 1,   max = 8,   weight = 10 },
        { stat = "maxHp",        min = 10,  max = 60,  weight = 10 },
        { stat = "speed",        min = 1,   max = 3,   weight = 8  },
        { stat = "strength",     min = 1,   max = 3,   weight = 7  },
        { stat = "intelligence", min = 1,   max = 3,   weight = 7  },
        { stat = "vitality",     min = 1,   max = 3,   weight = 7  },
        { stat = "agility",      min = 1,   max = 3,   weight = 7  },
        { stat = "allPhase",     min = 1,   max = 1,   weight = 2  },
    }

    local used = {}
    for _ = 1, count do
        local attempts = 0
        repeat
            local entry = pool[math.random(#pool)]
            attempts = attempts + 1
            if not used[entry.stat] or attempts > 20 then
                used[entry.stat] = true
                local val = math.floor(entry.min + math.random() * (entry.max - entry.min) + level * 0.1)
                table.insert(attrs, { stat = entry.stat, value = math.max(1, val), enhancedLevel = 0, maxValue = val * 1.5 })
                break
            end
        until attempts > 30
    end
    return attrs
end

-- ============================================================================
-- 获取强化配置
-- ============================================================================
function M.GetRefineLevel(level)
    for _, lv in ipairs(M.RefineLevels) do
        if lv.level == level then return lv end
    end
    return nil
end

-- ============================================================================
-- 获取共鸣配置
-- ============================================================================
function M.GetResonanceConfig(phase)
    for _, cfg in ipairs(M.ResonanceConfig) do
        if cfg.suitPhase == phase then return cfg end
    end
    return nil
end

return M

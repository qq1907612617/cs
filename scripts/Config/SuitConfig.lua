-- SuitConfig.lua - 五行套装配置表
-- 完整还原问道端游的天罡/苍穹/明暗/共鸣配置
-- Lua 5.1 兼容
-- 所有数值基于问道端游经典版设定

local M = {}

------------------------------------------------------------------------
-- 天罡套装配置（白/蓝/粉/金/绿 5件）
------------------------------------------------------------------------
-- 2件套、3件套、4件套、5件套分别触发不同bonus
-- 白装：基础属性，仅maxHp
-- 蓝装：增加防御
-- 粉装：增加攻击
-- 金装：增加速度
-- 绿装：完全体，含所有属性
M.TIANGANG = {
    -- 天罡·白装（白色品质）
    {
        quality = "white",
        name = "天罡白装",
        [2] = { maxHp = 2000 },
        [3] = { maxHp = 2000, defense = 300 },
        [4] = { maxHp = 2000, defense = 300, attack = 500 },
        [5] = { maxHp = 2000, defense = 300, attack = 500, speed = 50 },
    },
    -- 天罡·蓝装（蓝色品质）
    {
        quality = "blue",
        name = "天罡蓝装",
        [2] = { maxHp = 2500 },
        [3] = { maxHp = 2500, defense = 400 },
        [4] = { maxHp = 2500, defense = 400, attack = 700 },
        [5] = { maxHp = 2500, defense = 400, attack = 700, speed = 65 },
    },
    -- 天罡·粉装（粉色品质）
    {
        quality = "pink",
        name = "天罡粉装",
        [2] = { maxHp = 3000 },
        [3] = { maxHp = 3000, defense = 500 },
        [4] = { maxHp = 3000, defense = 500, attack = 900 },
        [5] = { maxHp = 3000, defense = 500, attack = 900, speed = 80 },
    },
    -- 天罡·金装（金色品质）
    {
        quality = "gold",
        name = "天罡金装",
        [2] = { maxHp = 3500 },
        [3] = { maxHp = 3500, defense = 600 },
        [4] = { maxHp = 3500, defense = 600, attack = 1100 },
        [5] = { maxHp = 3500, defense = 600, attack = 1100, speed = 100 },
    },
    -- 天罡·绿装（绿色品质，最高级）
    {
        quality = "green",
        name = "天罡绿装",
        [2] = { maxHp = 4000 },
        [3] = { maxHp = 4000, defense = 800 },
        [4] = { maxHp = 4000, defense = 800, attack = 1300 },
        [5] = { maxHp = 4000, defense = 800, attack = 1300, speed = 120, resistance = 30 },
    },
}

------------------------------------------------------------------------
-- 苍穹套装配置（100级以上绿装）
------------------------------------------------------------------------
-- 苍穹套为100级玩家终极套装，比天罡高级
M.CANGQIONG = {
    -- 苍穹·100级
    {
        level = 100,
        name = "苍穹·100级",
        [2] = { maxHp = 5000, defense = 500 },
        [3] = { maxHp = 5000, defense = 500, attack = 800 },
        [4] = { maxHp = 5000, defense = 500, attack = 800, speed = 80 },
        [5] = { maxHp = 5000, defense = 500, attack = 800, speed = 80, resistance = 50 },
    },
    -- 苍穹·110级
    {
        level = 110,
        name = "苍穹·110级",
        [2] = { maxHp = 6000, defense = 600 },
        [3] = { maxHp = 6000, defense = 600, attack = 1000 },
        [4] = { maxHp = 6000, defense = 600, attack = 1000, speed = 100 },
        [5] = { maxHp = 6000, defense = 600, attack = 1000, speed = 100, resistance = 65 },
    },
    -- 苍穹·120级
    {
        level = 120,
        name = "苍穹·120级",
        [2] = { maxHp = 7000, defense = 700 },
        [3] = { maxHp = 7000, defense = 700, attack = 1200 },
        [4] = { maxHp = 7000, defense = 700, attack = 1200, speed = 120 },
        [5] = { maxHp = 7000, defense = 700, attack = 1200, speed = 120, resistance = 80 },
    },
    -- 苍穹·130级
    {
        level = 130,
        name = "苍穹·130级",
        [2] = { maxHp = 8500, defense = 850 },
        [3] = { maxHp = 8500, defense = 850, attack = 1500 },
        [4] = { maxHp = 8500, defense = 850, attack = 1500, speed = 150 },
        [5] = { maxHp = 8500, defense = 850, attack = 1500, speed = 150, resistance = 100 },
    },
    -- 苍穹·140级
    {
        level = 140,
        name = "苍穹·140级",
        [2] = { maxHp = 10000, defense = 1000 },
        [3] = { maxHp = 10000, defense = 1000, attack = 1800 },
        [4] = { maxHp = 10000, defense = 1000, attack = 1800, speed = 180 },
        [5] = { maxHp = 10000, defense = 1000, attack = 1800, speed = 180, resistance = 120 },
    },
}

------------------------------------------------------------------------
-- 天罡套装·平铺查表（由 SuitSystem 直接按件数查找）
-- 使用最高品质（天罡绿装）的数值
------------------------------------------------------------------------
M.TIANGANG_BONUS = {
    [2] = { maxHp = 4000 },
    [3] = { maxHp = 4000, defense = 800 },
    [4] = { maxHp = 4000, defense = 800, attack = 1300 },
    [5] = { maxHp = 4000, defense = 800, attack = 1300, speed = 120, resistance = 30 },
}

------------------------------------------------------------------------
-- 苍穹套装·平铺查表（由 SuitSystem 直接按件数查找）
-- 使用100级苍穹套装的数值
------------------------------------------------------------------------
M.CANGQIONG_BONUS = {
    [2] = { maxHp = 5000, defense = 500 },
    [3] = { maxHp = 5000, defense = 500, attack = 800 },
    [4] = { maxHp = 5000, defense = 500, attack = 800, speed = 80 },
    [5] = { maxHp = 5000, defense = 500, attack = 800, speed = 80, resistance = 50 },
}

------------------------------------------------------------------------
-- 明属性配置（绿装特有——基础属性）
------------------------------------------------------------------------
-- 绿装5件套时，每件装备随机生成一条明属性
-- 明属性偏向攻击/伤害类
M.BRIGHT_ATTRS = {
    { key = "attack",          name = "伤害",         range = { min = 200, max = 1000 },     priority = 10 },
    { key = "allPhase",        name = "所有相性",     range = { min = 1, max = 5 },           priority = 9 },
    { key = "phaseBonus",      name = "单相性",       range = { min = 1, max = 5 },           priority = 8 },
    { key = "criticalRate",    name = "必杀率",       range = { min = 5, max = 30 },          priority = 7 },
    { key = "criticalDamage",  name = "必杀伤害",     range = { min = 100, max = 500 },       priority = 6 },
    { key = "hitRate",         name = "命中率",       range = { min = 5, max = 25 },          priority = 5 },
    { key = "manaCostReduce",  name = "降低法力消耗", range = { min = 5, max = 20 },          priority = 4 },
    { key = "ignoreDefense",   name = "忽视防御",     range = { min = 5, max = 20 },          priority = 3 },
    { key = "antiCritical",    name = "抗必杀",       range = { min = 5, max = 20 },          priority = 2 },
    { key = "healEffect",      name = "治疗效果",     range = { min = 50, max = 300 },        priority = 1 },
}

------------------------------------------------------------------------
-- 暗属性配置（绿装特有——防御/辅助属性）
------------------------------------------------------------------------
-- 绿装5件套时，每件装备随机生成一条暗属性
-- 暗属性偏向防御/生存类
M.DARK_ATTRS = {
    { key = "defense",         name = "防御",         range = { min = 100, max = 500 },       priority = 10 },
    { key = "maxHp",           name = "气血",         range = { min = 500, max = 3000 },      priority = 9 },
    { key = "speed",           name = "速度",         range = { min = 10, max = 80 },         priority = 8 },
    { key = "damageReduce",    name = "物理伤害减免", range = { min = 50, max = 300 },        priority = 7 },
    { key = "magicResist",     name = "法术伤害减免", range = { min = 50, max = 300 },        priority = 6 },
    { key = "dodgeRate",       name = "闪避率",       range = { min = 5, max = 25 },          priority = 5 },
    { key = "reflectDamage",   name = "反震率",       range = { min = 5, max = 30 },          priority = 4 },
    { key = "reflectAmount",   name = "反震度",       range = { min = 10, max = 50 },         priority = 3 },
    { key = "recoveryRate",    name = "气血恢复率",   range = { min = 1, max = 10 },          priority = 2 },
    { key = "manaRecovery",    name = "法力恢复率",   range = { min = 1, max = 5 },           priority = 1 },
}

------------------------------------------------------------------------
-- 各相性明暗属性随机生成权重（按装备部位）
------------------------------------------------------------------------
M.SLOT_ATTR_WEIGHT = {
    head = {
        bright = { attack = 15, allPhase = 10, phaseBonus = 10, criticalRate = 20,
                   criticalDamage = 15, hitRate = 10, manaCostReduce = 10,
                   ignoreDefense = 5, antiCritical = 3, healEffect = 2 },
        dark   = { defense = 10, maxHp = 20, speed = 10, damageReduce = 15,
                   magicResist = 15, dodgeRate = 10, reflectDamage = 5,
                   reflectAmount = 5, recoveryRate = 5, manaRecovery = 5 },
    },
    body = {
        bright = { attack = 10, allPhase = 10, phaseBonus = 10, criticalRate = 10,
                   criticalDamage = 10, hitRate = 5, manaCostReduce = 5,
                   ignoreDefense = 10, antiCritical = 15, healEffect = 15 },
        dark   = { defense = 20, maxHp = 20, speed = 5, damageReduce = 15,
                   magicResist = 15, dodgeRate = 5, reflectDamage = 5,
                   reflectAmount = 5, recoveryRate = 5, manaRecovery = 5 },
    },
    weapon = {
        bright = { attack = 30, allPhase = 15, phaseBonus = 15, criticalRate = 15,
                   criticalDamage = 10, hitRate = 5, manaCostReduce = 3,
                   ignoreDefense = 5, antiCritical = 1, healEffect = 1 },
        dark   = { defense = 5, maxHp = 5, speed = 15, damageReduce = 5,
                   magicResist = 5, dodgeRate = 10, reflectDamage = 15,
                   reflectAmount = 20, recoveryRate = 10, manaRecovery = 10 },
    },
    accessory = {
        bright = { attack = 5, allPhase = 10, phaseBonus = 10, criticalRate = 5,
                   criticalDamage = 5, hitRate = 15, manaCostReduce = 15,
                   ignoreDefense = 15, antiCritical = 10, healEffect = 10 },
        dark   = { defense = 10, maxHp = 10, speed = 20, damageReduce = 10,
                   magicResist = 10, dodgeRate = 15, reflectDamage = 5,
                   reflectAmount = 5, recoveryRate = 10, manaRecovery = 5 },
    },
    boots = {
        bright = { attack = 5, allPhase = 5, phaseBonus = 5, criticalRate = 5,
                   criticalDamage = 5, hitRate = 5, manaCostReduce = 5,
                   ignoreDefense = 5, antiCritical = 5, healEffect = 5 },
        dark   = { defense = 10, maxHp = 10, speed = 30, damageReduce = 10,
                   magicResist = 10, dodgeRate = 10, reflectDamage = 5,
                   reflectAmount = 5, recoveryRate = 5, manaRecovery = 5 },
    },
}

------------------------------------------------------------------------
-- 五行共鸣配置
------------------------------------------------------------------------
-- 当套装中五行属性达到一定值后激活共鸣效果
-- phase: 金(gold) 木(wood) 水(water) 火(fire) 土(earth)
M.RESONANCE = {
    -- 金系共鸣——增加伤害
    {
        phase = "gold",
        name = "金系共鸣·天罡",
        req  = { attack = 500 },
        bonus = { attack = 200 },
        desc = "攻击+500时激活，额外增加伤害200",
    },
    {
        phase = "gold",
        name = "金系共鸣·苍穹",
        req  = { attack = 800 },
        bonus = { attack = 400 },
        desc = "攻击+800时激活，额外增加伤害400",
    },
    -- 木系共鸣——增加气血
    {
        phase = "wood",
        name = "木系共鸣·天罡",
        req  = { maxHp = 3000 },
        bonus = { maxHp = 1500 },
        desc = "气血+3000时激活，额外增加气血1500",
    },
    {
        phase = "wood",
        name = "木系共鸣·苍穹",
        req  = { maxHp = 5000 },
        bonus = { maxHp = 3000 },
        desc = "气血+5000时激活，额外增加气血3000",
    },
    -- 水系共鸣——增加防御
    {
        phase = "water",
        name = "水系共鸣·天罡",
        req  = { defense = 300 },
        bonus = { defense = 200 },
        desc = "防御+300时激活，额外增加防御200",
    },
    {
        phase = "water",
        name = "水系共鸣·苍穹",
        req  = { defense = 500 },
        bonus = { defense = 300 },
        desc = "防御+500时激活，额外增加防御300",
    },
    -- 火系共鸣——增加速度
    {
        phase = "fire",
        name = "火系共鸣·天罡",
        req  = { speed = 50 },
        bonus = { speed = 30 },
        desc = "速度+50时激活，额外增加速度30",
    },
    {
        phase = "fire",
        name = "火系共鸣·苍穹",
        req  = { speed = 80 },
        bonus = { speed = 50 },
        desc = "速度+80时激活，额外增加速度50",
    },
    -- 土系共鸣——增加抗性
    {
        phase = "earth",
        name = "土系共鸣·天罡",
        req  = { resistance = 20 },
        bonus = { resistance = 15 },
        desc = "抗性+20时激活，额外增加抗性15",
    },
    {
        phase = "earth",
        name = "土系共鸣·苍穹",
        req  = { resistance = 40 },
        bonus = { resistance = 25 },
        desc = "抗性+40时激活，额外增加抗性25",
    },
}

------------------------------------------------------------------------
-- 套装品质对照表
------------------------------------------------------------------------
M.QUALITY_MAP = {
    { id = 0, key = "white",     name = "白色品质", suffix = "白装",   levelMin = 1,   color = "#FFFFFF" },
    { id = 1, key = "blue",      name = "蓝色品质", suffix = "蓝装",   levelMin = 1,   color = "#3366FF" },
    { id = 2, key = "pink",      name = "粉色品质", suffix = "粉装",   levelMin = 40,  color = "#FF66CC" },
    { id = 3, key = "gold",      name = "金色品质", suffix = "金装",   levelMin = 60,  color = "#FFD700" },
    { id = 4, key = "green",     name = "绿色品质", suffix = "绿装",   levelMin = 80,  color = "#00CC66" },
}

------------------------------------------------------------------------
-- 装备部位对照表
------------------------------------------------------------------------
M.SLOT_MAP = {
    { key = "head",       name = "头饰",     index = 1, icon = "helmet" },
    { key = "body",       name = "衣服",     index = 2, icon = "armor"  },
    { key = "weapon",     name = "武器",     index = 3, icon = "sword"  },
    { key = "accessory",  name = "配饰",     index = 4, icon = "ring"   },
    { key = "boots",      name = "鞋子",     index = 5, icon = "boots"  },
}

------------------------------------------------------------------------
-- 五行相性对照表
------------------------------------------------------------------------
M.PHASE_MAP = {
    { key = "gold",   name = "金", element = "metal",  color = "#FFD700", counter = "fire"   },
    { key = "wood",   name = "木", element = "wood",   color = "#00AA00", counter = "gold"   },
    { key = "water",  name = "水", element = "water",  color = "#0066FF", counter = "earth"  },
    { key = "fire",   name = "火", element = "fire",   color = "#FF4400", counter = "water"  },
    { key = "earth",  name = "土", element = "earth",  color = "#996600", counter = "wood"   },
}

------------------------------------------------------------------------
-- 装备进阶消耗配置
------------------------------------------------------------------------
M.UPGRADE_COST = {
    white_to_blue = {
        silver = 50000,
        stones = { { id = "stone_enhance", count = 5 } },
        levelMin = 1,
    },
    blue_to_pink = {
        silver = 200000,
        stones = { { id = "stone_enhance", count = 10 }, { id = "stone_pink", count = 3 } },
        levelMin = 40,
    },
    pink_to_gold = {
        silver = 500000,
        stones = { { id = "stone_enhance", count = 15 }, { id = "stone_gold", count = 5 } },
        levelMin = 60,
    },
    gold_to_green = {
        silver = 1000000,
        stones = { { id = "stone_enhance", count = 20 }, { id = "stone_green", count = 5 } },
        levelMin = 80,
        items = { { id = "item_phase_stone", count = 1 } },
    },
}

------------------------------------------------------------------------
-- 属性获取/查询接口（Lua 5.1 兼容）
------------------------------------------------------------------------

function M.getTiangangBonus(quality, pieceCount)
    for _, tier in ipairs(M.TIANGANG) do
        if tier.quality == quality then
            return tier[pieceCount]
        end
    end
    return nil
end

function M.getCangqiongBonus(level, pieceCount)
    for _, tier in ipairs(M.CANGQIONG) do
        if tier.level == level then
            return tier[pieceCount]
        end
    end
    return nil
end

function M.getBrightAttrByKey(key)
    for _, attr in ipairs(M.BRIGHT_ATTRS) do
        if attr.key == key then
            return attr
        end
    end
    return nil
end

function M.getDarkAttrByKey(key)
    for _, attr in ipairs(M.DARK_ATTRS) do
        if attr.key == key then
            return attr
        end
    end
    return nil
end

function M.getResonanceByPhase(phase)
    local results = {}
    for _, res in ipairs(M.RESONANCE) do
        if res.phase == phase then
            table.insert(results, res)
        end
    end
    return results
end

function M.getSlotWeight(slot, attrType)
    local slotCfg = M.SLOT_ATTR_WEIGHT[slot]
    if not slotCfg then
        return nil
    end
    return slotCfg[attrType]
end

function M.getQualityConfig(idOrKey)
    for _, q in ipairs(M.QUALITY_MAP) do
        if q.id == idOrKey or q.key == idOrKey then
            return q
        end
    end
    return nil
end

function M.getPhaseConfig(key)
    for _, p in ipairs(M.PHASE_MAP) do
        if p.key == key then
            return p
        end
    end
    return nil
end

function M.getSlotConfig(key)
    for _, s in ipairs(M.SLOT_MAP) do
        if s.key == key then
            return s
        end
    end
    return nil
end

------------------------------------------------------------------------
-- 随机生成明属性和暗属性（用于游戏内绿装生成）
------------------------------------------------------------------------

function M.randBrightAttr(slot)
    local weights = M.getSlotWeight(slot, "bright")
    if not weights then
        return nil
    end
    return M._weightedRandom(M.BRIGHT_ATTRS, weights)
end

function M.randDarkAttr(slot)
    local weights = M.getSlotWeight(slot, "dark")
    if not weights then
        return nil
    end
    return M._weightedRandom(M.DARK_ATTRS, weights)
end

function M._weightedRandom(attrList, weightMap)
    local total = 0
    for _, attr in ipairs(attrList) do
        local w = weightMap[attr.key] or 0
        total = total + w
    end
    if total <= 0 then
        return nil
    end
    local roll = math.random(1, total)
    local accum = 0
    for _, attr in ipairs(attrList) do
        local w = weightMap[attr.key] or 0
        accum = accum + w
        if roll <= accum then
            return attr
        end
    end
    return attrList[#attrList]
end

function M.randBonusValue(attr)
    local r = attr.range
    if not r then
        return 0
    end
    return math.random(r.min, r.max)
end

return M

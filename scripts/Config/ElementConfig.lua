-- ============================================================================
-- ElementConfig.lua - 五行元素配置
-- 定义金木水火土五行属性、克制关系、门派信息
-- ============================================================================

local GameConfig = require "Config.GameConfig"
local C = GameConfig.Colors

local M = {}

-- ============================================================================
-- 五行元素定义
-- ============================================================================
M.Elements = {
    {
        id       = "GOLD",
        name     = "\u{91d1}",
        fullName = "\u{91d1}\u{884c}\u{95e8}",
        desc     = "\u{91d1}\u{4e3b}\u{6740}\u{4f10}\u{ff0c}\u{653b}\u{51fb}\u{5f3a}\u{52b2}\u{ff0c}\u{9002}\u{5408}\u{8f93}\u{51fa}\u{578b}\u{6218}\u{58eb}\u{3002}\u{91d1}\u{514b}\u{6728}\u{ff0c}\u{88ab}\u{706b}\u{514b}\u{3002}",
        color    = C.ELEMENT_GOLD,
        icon     = GameConfig.Assets.ICON_GOLD,
        mainAttr = "\u{529b}\u{91cf}",
        role     = "\u{7269}\u{7406}\u{8f93}\u{51fa}",
        bonus    = { strength = 3, intelligence = 1, vitality = 2, endurance = 1, agility = 1 },
        strong   = "WOOD",
        weak     = "FIRE",
    },
    {
        id       = "WOOD",
        name     = "\u{6728}",
        fullName = "\u{6728}\u{884c}\u{95e8}",
        desc     = "\u{6728}\u{4e3b}\u{751f}\u{53d1}\u{ff0c}\u{56de}\u{590d}\u{80fd}\u{529b}\u{5f3a}\u{ff0c}\u{9002}\u{5408}\u{6cbb}\u{7597}\u{8f85}\u{52a9}\u{3002}\u{6728}\u{514b}\u{571f}\u{ff0c}\u{88ab}\u{91d1}\u{514b}\u{3002}",
        color    = C.ELEMENT_WOOD,
        icon     = GameConfig.Assets.ICON_WOOD,
        mainAttr = "\u{4f53}\u{8d28}",
        role     = "\u{6cbb}\u{7597}\u{8f85}\u{52a9}",
        bonus    = { strength = 1, intelligence = 2, vitality = 3, endurance = 1, agility = 1 },
        strong   = "EARTH",
        weak     = "GOLD",
    },
    {
        id       = "WATER",
        name     = "\u{6c34}",
        fullName = "\u{6c34}\u{884c}\u{95e8}",
        desc     = "\u{6c34}\u{4e3b}\u{667a}\u{6167}\u{ff0c}\u{6cd5}\u{672f}\u{7cbe}\u{901a}\u{ff0c}\u{9002}\u{5408}\u{6cd5}\u{672f}\u{8f93}\u{51fa}\u{3002}\u{6c34}\u{514b}\u{706b}\u{ff0c}\u{88ab}\u{571f}\u{514b}\u{3002}",
        color    = C.ELEMENT_WATER,
        icon     = GameConfig.Assets.ICON_WATER,
        mainAttr = "\u{667a}\u{529b}",
        role     = "\u{6cd5}\u{672f}\u{8f93}\u{51fa}",
        bonus    = { strength = 1, intelligence = 3, vitality = 1, endurance = 2, agility = 1 },
        strong   = "FIRE",
        weak     = "EARTH",
    },
    {
        id       = "FIRE",
        name     = "\u{706b}",
        fullName = "\u{706b}\u{884c}\u{95e8}",
        desc     = "\u{706b}\u{4e3b}\u{7206}\u{53d1}\u{ff0c}\u{901f}\u{5ea6}\u{6781}\u{5feb}\u{ff0c}\u{9002}\u{5408}\u{654f}\u{6377}\u{578b}\u{523a}\u{5ba2}\u{3002}\u{706b}\u{514b}\u{91d1}\u{ff0c}\u{88ab}\u{6c34}\u{514b}\u{3002}",
        color    = C.ELEMENT_FIRE,
        icon     = GameConfig.Assets.ICON_FIRE,
        mainAttr = "\u{654f}\u{6377}",
        role     = "\u{654f}\u{6377}\u{523a}\u{5ba2}",
        bonus    = { strength = 2, intelligence = 1, vitality = 1, endurance = 1, agility = 3 },
        strong   = "GOLD",
        weak     = "WATER",
    },
    {
        id       = "EARTH",
        name     = "\u{571f}",
        fullName = "\u{571f}\u{884c}\u{95e8}",
        desc     = "\u{571f}\u{4e3b}\u{9632}\u{5fa1}\u{ff0c}\u{751f}\u{547d}\u{529b}\u{5f3a}\u{ff0c}\u{9002}\u{5408}\u{8089}\u{76fe}\u{5766}\u{514b}\u{3002}\u{571f}\u{514b}\u{6c34}\u{ff0c}\u{88ab}\u{6728}\u{514b}\u{3002}",
        color    = C.ELEMENT_EARTH,
        icon     = GameConfig.Assets.ICON_EARTH,
        mainAttr = "\u{8010}\u{529b}",
        role     = "\u{8089}\u{76fe}\u{5766}\u{514b}",
        bonus    = { strength = 1, intelligence = 1, vitality = 2, endurance = 3, agility = 1 },
        strong   = "WATER",
        weak     = "WOOD",
    },
}

-- ============================================================================
-- 克制系数表
-- ============================================================================
M.ElementBonus = {
    GOLD  = { WOOD = 1.4, FIRE = 0.7 },
    WOOD  = { EARTH = 1.4, GOLD = 0.7 },
    WATER = { FIRE = 1.4, EARTH = 0.7 },
    FIRE  = { GOLD = 1.4, WATER = 0.7 },
    EARTH = { WATER = 1.4, WOOD = 0.7 },
}

-- 每点相性增益：保留问道五相性定位，供属性面板按点数线性叠加
M.PhasePointBonus = {
    GOLD  = { attack = 5, magicAtk = 3, hitRate = 0.001 },
    WOOD  = { maxHp = 80, maxMp = 30, healPower = 0.002 },
    WATER = { defense = 6, allResist = 0.002, freezeResist = 0.003 },
    FIRE  = { speed = 2, dodgeRate = 0.001, comboRate = 0.001 },
    EARTH = { attack = 3, defense = 3, criticalRate = 0.001 },
}

M.ControlRelation = {
    GOLD = "WOOD", WOOD = "EARTH", EARTH = "WATER", WATER = "FIRE", FIRE = "GOLD",
}
M.ControlledBy = {
    WOOD = "GOLD", EARTH = "WOOD", WATER = "EARTH", FIRE = "WATER", GOLD = "FIRE",
}
M.ControlBonusRate = 1.40
M.ControlWeakRate = 0.70

function M.GetPhasePointBonus(elementId, points)
    local cfg = M.PhasePointBonus[elementId]; if not cfg then return {} end
    local ret = {}; points = points or 1
    for k,v in pairs(cfg) do ret[k] = v * points end
    return ret
end

-- ============================================================================
-- 辅助函数
-- ============================================================================

function M.GetElementBonus(attackerElement, defenderElement)
    local bonusTable = M.ElementBonus[attackerElement]
    if bonusTable and bonusTable[defenderElement] then
        return bonusTable[defenderElement]
    end
    return 1.0
end

function M.GetElement(elementId)
    for _, elem in ipairs(M.Elements) do
        if elem.id == elementId then
            return elem
        end
    end
    return nil
end

function M.GetElementIndex(elementId)
    for i, elem in ipairs(M.Elements) do
        if elem.id == elementId then
            return i
        end
    end
    return 1
end

return M

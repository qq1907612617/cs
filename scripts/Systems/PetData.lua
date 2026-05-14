-- ============================================================================
-- PetData.lua - 宠物数据定义（问道一比一完整版）
-- 宠物模板、品质、成长率、天生技能、武学、亲密度、寿命、天书、顿悟
-- ============================================================================

local GameConfig = require "Config.GameConfig"
local ElementConfig = require "Config.ElementConfig"

---@class PetData
local M = {}

-- ============================================================================
-- 宠物品质（6阶）
-- ============================================================================
M.Quality = {
    { id = 1, key = "NORMAL",   name = "凡品", color = {200,200,200,255}, growthMult = 1.0,  aptMax = 60 },
    { id = 2, key = "GOOD",     name = "良品", color = {50,205,50,255},   growthMult = 1.15, aptMax = 75 },
    { id = 3, key = "RARE",     name = "优品", color = {65,105,225,255},  growthMult = 1.3,  aptMax = 85 },
    { id = 4, key = "EPIC",     name = "极品", color = {148,103,189,255}, growthMult = 1.5,  aptMax = 95 },
    { id = 5, key = "LEGEND",   name = "仙品", color = {255,165,0,255},   growthMult = 1.8,  aptMax = 100 },
    { id = 6, key = "MYTHIC",   name = "神品", color = {255,50,50,255},   growthMult = 2.2,  aptMax = 100 },
}

function M.GetQuality(qualityId)
    for _, q in ipairs(M.Quality) do
        if q.id == qualityId then return q end
    end
    return M.Quality[1]
end

function M.GetQualityColor(qualityId)
    return M.GetQuality(qualityId).color
end

-- ============================================================================
-- 宠物类型
-- ============================================================================
M.PetType = {
    ATTACK   = "attack",    -- 攻击型
    DEFENSE  = "defense",   -- 防御型
    MAGIC    = "magic",     -- 法术型
    SPEED    = "speed",     -- 敏捷型
    BALANCE  = "balance",   -- 均衡型
}

M.PetTypeNames = {
    attack  = "攻击型",
    defense = "防御型",
    magic   = "法术型",
    speed   = "敏捷型",
    balance = "均衡型",
}

-- ============================================================================
-- 宠物技能
-- ============================================================================
M.PetSkills = {
    -- 物理系
    {
        id = "pet_strike", name = "猛击", type = "physical", power = 1.2, mpCost = 5, target = "single",
        desc = "猛烈的物理攻击",
    },
    {
        id = "pet_frenzy", name = "狂暴", type = "physical", power = 1.6, mpCost = 12, target = "single",
        cooldown = 2, desc = "狂暴一击，伤害极高",
    },
    {
        id = "pet_sweep", name = "横扫", type = "physical", power = 0.8, mpCost = 10, target = "all_enemy",
        cooldown = 3, desc = "攻击所有敌人",
    },
    -- 法术系
    {
        id = "pet_magic_bolt", name = "灵弹", type = "magic", power = 1.3, mpCost = 8, target = "single",
        desc = "发射灵力弹丸",
    },
    {
        id = "pet_elemental_blast", name = "元素爆发", type = "magic", power = 1.8, mpCost = 18, target = "single",
        cooldown = 3, desc = "释放元素之力的强力一击",
    },
    -- 辅助系
    {
        id = "pet_heal", name = "灵气治疗", type = "heal", power = 1.2, mpCost = 10, target = "single_ally",
        desc = "治疗友方单体",
    },
    {
        id = "pet_shield", name = "护体术", type = "buff", power = 0, mpCost = 8, target = "single_ally",
        effect = { type = "def_up", duration = 3, power = 0.25 }, cooldown = 3,
        desc = "提升友方防御25%",
    },
    -- 特殊系
    {
        id = "pet_poison_fang", name = "毒牙血爪", type = "physical", power = 0.9, mpCost = 7, target = "single",
        effect = { type = "poison", duration = 3, power = 0.06 },
        desc = "攻击并可能中毒",
    },
    {
        id = "pet_stun_roar", name = "震慑啸", type = "physical", power = 0.7, mpCost = 12, target = "single",
        effect = { type = "stun", duration = 1 }, cooldown = 4,
        desc = "发出咆哮，可能晕眩敌人",
    },
}

-- ============================================================================
-- 天书技能（由PetTomeSystem管理，此处仅保留引用）
-- 天书是道具装备，不是技能，不在此处定义
-- 详见 PetTomeSystem.lua
-- ============================================================================
M.TomeSkills = {} -- 已迁移到PetTomeSystem，保留空表兼容旧引用

function M.GetPetSkill(skillId)
    for _, s in ipairs(M.PetSkills) do
        if s.id == skillId then return s end
    end
    return nil
end

-- ============================================================================
-- 宠物模板
-- ============================================================================
M.Templates = {
    -- === 攻击型 ===
    {
        id       = "pet_tiger",
        name     = "白额虎",
        element  = "GOLD",
        petType  = "attack",
        icon     = "Textures/Pets/pet_tiger.png",
        desc     = "凶猛的白额虎，攻击力强大",
        captureLevel = 5,
        baseHp   = 80,    hpGrow   = 14,
        baseMp   = 30,    mpGrow   = 4,
        baseAtk  = 15,    atkGrow  = 4,
        baseDef  = 7,     defGrow  = 2,
        baseMAtk = 5,     mAtkGrow = 1,
        baseMDef = 5,     mDefGrow = 1,
        baseSpd  = 12,    spdGrow  = 2,
        defaultSkills = {"pet_strike"},
        learnableSkills = {
            { skillId = "pet_frenzy", level = 15 },
            { skillId = "pet_sweep",  level = 30 },
        },
        fromMonster = "mob_wolf",
    },
    {
        id       = "pet_wolf",
        name     = "灵狼",
        element  = "GOLD",
        petType  = "speed",
        icon     = "Textures/Pets/pet_wolf.png",
        desc     = "敏捷的灵狼，速度极快",
        captureLevel = 3,
        baseHp   = 65,    hpGrow   = 10,
        baseMp   = 35,    mpGrow   = 4,
        baseAtk  = 12,    atkGrow  = 3,
        baseDef  = 5,     defGrow  = 1,
        baseMAtk = 6,     mAtkGrow = 1,
        baseMDef = 4,     mDefGrow = 1,
        baseSpd  = 18,    spdGrow  = 3,
        defaultSkills = {"pet_strike"},
        learnableSkills = {
            { skillId = "pet_poison_fang", level = 10 },
            { skillId = "pet_stun_roar",   level = 25 },
        },
        fromMonster = "mob_wolf",
    },
    -- === 法术型 ===
    {
        id       = "pet_fox",
        name     = "灵狐",
        element  = "FIRE",
        petType  = "magic",
        icon     = "Textures/Pets/pet_fox.png",
        desc     = "灵气充沛的狐灵，法术强大",
        captureLevel = 5,
        baseHp   = 60,    hpGrow   = 10,
        baseMp   = 50,    mpGrow   = 7,
        baseAtk  = 6,     atkGrow  = 1,
        baseDef  = 4,     defGrow  = 1,
        baseMAtk = 16,    mAtkGrow = 4,
        baseMDef = 8,     mDefGrow = 2,
        baseSpd  = 14,    spdGrow  = 2,
        defaultSkills = {"pet_magic_bolt"},
        learnableSkills = {
            { skillId = "pet_elemental_blast", level = 20 },
            { skillId = "pet_heal",            level = 12 },
        },
        fromMonster = "mob_fox",
    },
    -- === 防御型 ===
    {
        id       = "pet_tortoise",
        name     = "玄武龟",
        element  = "WATER",
        petType  = "defense",
        icon     = "Textures/Pets/pet_turtle.png",
        desc     = "坚实的玄武龟，防御力极强",
        captureLevel = 8,
        baseHp   = 120,   hpGrow   = 20,
        baseMp   = 25,    mpGrow   = 3,
        baseAtk  = 8,     atkGrow  = 2,
        baseDef  = 15,    defGrow  = 4,
        baseMAtk = 4,     mAtkGrow = 1,
        baseMDef = 10,    mDefGrow = 3,
        baseSpd  = 5,     spdGrow  = 1,
        defaultSkills = {"pet_shield"},
        learnableSkills = {
            { skillId = "pet_heal",       level = 15 },
            { skillId = "pet_stun_roar",  level = 30 },
        },
        fromMonster = "mob_snake",
    },
    -- === 均衡型 ===
    {
        id       = "pet_crane",
        name     = "仙鹤",
        element  = "WOOD",
        petType  = "balance",
        icon     = "Textures/Pets/pet_crane.png",
        desc     = "仙风道骨的仙鹤，攻守兼备",
        captureLevel = 12,
        baseHp   = 90,    hpGrow   = 15,
        baseMp   = 40,    mpGrow   = 5,
        baseAtk  = 11,    atkGrow  = 3,
        baseDef  = 9,     defGrow  = 2,
        baseMAtk = 11,    mAtkGrow = 3,
        baseMDef = 8,     mDefGrow = 2,
        baseSpd  = 13,    spdGrow  = 2,
        defaultSkills = {"pet_strike", "pet_heal"},
        learnableSkills = {
            { skillId = "pet_magic_bolt",      level = 10 },
            { skillId = "pet_elemental_blast",  level = 25 },
        },
        fromMonster = "mob_forest_elf",
    },
    -- === 土系 ===
    {
        id       = "pet_bear",
        name     = "地焰熊",
        element  = "EARTH",
        petType  = "attack",
        icon     = "Textures/Pets/pet_bear.png",
        desc     = "大地之力化身的巨熊，力大无穷",
        captureLevel = 10,
        baseHp   = 110,   hpGrow   = 18,
        baseMp   = 20,    mpGrow   = 3,
        baseAtk  = 16,    atkGrow  = 4,
        baseDef  = 12,    defGrow  = 3,
        baseMAtk = 4,     mAtkGrow = 1,
        baseMDef = 6,     mDefGrow = 1,
        baseSpd  = 6,     spdGrow  = 1,
        defaultSkills = {"pet_strike"},
        learnableSkills = {
            { skillId = "pet_frenzy",    level = 15 },
            { skillId = "pet_stun_roar", level = 20 },
            { skillId = "pet_sweep",     level = 35 },
        },
        fromMonster = "mob_cave_golem",
    },
    -- === 新增：青蛙（路线7） ===
    {
        id       = "pet_frog",
        name     = "青蛙",
        element  = "WATER",
        petType  = "magic",
        icon     = "Textures/Pets/pet_frog.png",
        desc     = "水池中常见的青蛙，灵性十足",
        captureLevel = 3,
        baseHp   = 50,    hpGrow   = 8,
        baseMp   = 35,    mpGrow   = 5,
        baseAtk  = 5,     atkGrow  = 1,
        baseDef  = 3,     defGrow  = 1,
        baseMAtk = 10,    mAtkGrow = 3,
        baseMDef = 4,     mDefGrow = 1,
        baseSpd  = 8,     spdGrow  = 2,
        defaultSkills = {"pet_magic_bolt"},
        learnableSkills = {
            { skillId = "pet_poison_fang", level = 12 },
        },
        fromMonster = "mob_frog",
    },
    -- === 新增：花妖（路线8） ===
    {
        id       = "pet_flower",
        name     = "花妖",
        element  = "WOOD",
        petType  = "magic",
        icon     = "Textures/Pets/pet_flower.png",
        desc     = "花中孕育的精灵，擅长木系法术",
        captureLevel = 5,
        baseHp   = 55,    hpGrow   = 9,
        baseMp   = 40,    mpGrow   = 6,
        baseAtk  = 5,     atkGrow  = 1,
        baseDef  = 4,     defGrow  = 1,
        baseMAtk = 12,    mAtkGrow = 3,
        baseMDef = 5,     mDefGrow = 1,
        baseSpd  = 10,    spdGrow  = 2,
        defaultSkills = {"pet_magic_bolt"},
        learnableSkills = {
            { skillId = "pet_heal", level = 10 },
        },
        fromMonster = "mob_flower",
    },
    -- === 新增：山猫（路线9） ===
    {
        id       = "pet_cat",
        name     = "山猫",
        element  = "GOLD",
        petType  = "speed",
        icon     = "Textures/Pets/pet_cat.png",
        desc     = "山林中的野猫，行动敏捷",
        captureLevel = 4,
        baseHp   = 50,    hpGrow   = 8,
        baseMp   = 30,    mpGrow   = 4,
        baseAtk  = 10,    atkGrow  = 3,
        baseDef  = 4,     defGrow  = 1,
        baseMAtk = 5,     mAtkGrow = 1,
        baseMDef = 3,     mDefGrow = 1,
        baseSpd  = 16,    spdGrow  = 3,
        defaultSkills = {"pet_strike"},
        learnableSkills = {
            { skillId = "pet_poison_fang", level = 8 },
            { skillId = "pet_stun_roar",   level = 20 },
        },
        fromMonster = "mob_cat",
    },
    -- === 新增：蝙蝠（路线10） ===
    {
        id       = "pet_bat",
        name     = "蝙蝠",
        element  = "WATER",
        petType  = "speed",
        icon     = "Textures/Pets/pet_bat.png",
        desc     = "暗夜中的蝙蝠，擅长吸血攻击",
        captureLevel = 6,
        baseHp   = 45,    hpGrow   = 7,
        baseMp   = 35,    mpGrow   = 5,
        baseAtk  = 8,     atkGrow  = 2,
        baseDef  = 3,     defGrow  = 1,
        baseMAtk = 8,     mAtkGrow = 2,
        baseMDef = 3,     mDefGrow = 1,
        baseSpd  = 15,    spdGrow  = 3,
        defaultSkills = {"pet_magic_bolt"},
        learnableSkills = {
            { skillId = "pet_poison_fang", level = 10 },
            { skillId = "pet_frenzy",      level = 22 },
        },
        fromMonster = "mob_bat",
    },
}

function M.GetTemplate(templateId)
    for _, t in ipairs(M.Templates) do
        if t.id == templateId then return t end
    end
    return nil
end

-- ============================================================================
-- 资质随机(五维: 攻资/防资/法资/法防资/速资, 范围0-100)
-- ============================================================================
local function RollAptitude(quality)
    local minApt = { 10, 20, 30, 45, 60, 75 }
    local maxApt = { 60, 75, 85, 95, 100, 100 }
    local lo = minApt[quality] or 10
    local hi = maxApt[quality] or 60
    return math.random(lo, hi)
end

-- ============================================================================
-- 创建技能实例
-- ============================================================================
local function CreateSkillInstance(skillId, element)
    local sk = M.GetPetSkill(skillId)
    if not sk then return nil end
    return {
        id       = sk.id,
        name     = sk.name,
        type     = sk.type,
        power    = sk.power,
        mpCost   = sk.mpCost,
        target   = sk.target,
        element  = sk.element or element,
        effect   = sk.effect,
        cooldown = sk.cooldown,
        desc     = sk.desc,
        currentCooldown = 0,
    }
end

-- ============================================================================
-- 创建宠物实例（完整问道属性）
-- ============================================================================
local petCounter_ = 0

function M.CreatePetInstance(templateId, quality, level)
    local tmpl = M.GetTemplate(templateId)
    if not tmpl then
        print("[PetData] ERROR: Unknown pet template: " .. tostring(templateId))
        return nil
    end

    quality = quality or 1
    level = level or 1
    local q = M.GetQuality(quality)
    local growMult = q.growthMult
    local lvFactor = level - 1

    -- 五维资质
    local aptAtk  = RollAptitude(quality)
    local aptDef  = RollAptitude(quality)
    local aptMAtk = RollAptitude(quality)
    local aptMDef = RollAptitude(quality)
    local aptSpd  = RollAptitude(quality)

    -- 计算属性 = (基础 + 成长*等级) * 品质系数 * (1 + 资质/200)
    local function calcStat(base, grow, apt)
        return math.floor((base + grow * lvFactor) * growMult * (1 + apt / 200) + 0.5)
    end

    local maxHp  = calcStat(tmpl.baseHp,   tmpl.hpGrow,   math.floor((aptDef + aptAtk) / 2))
    local maxMp  = calcStat(tmpl.baseMp,   tmpl.mpGrow,   aptMAtk)
    local atk    = calcStat(tmpl.baseAtk,  tmpl.atkGrow,  aptAtk)
    local def    = calcStat(tmpl.baseDef,  tmpl.defGrow,  aptDef)
    local mAtk   = calcStat(tmpl.baseMAtk, tmpl.mAtkGrow, aptMAtk)
    local mDef   = calcStat(tmpl.baseMDef, tmpl.mDefGrow, aptMDef)
    local spd    = calcStat(tmpl.baseSpd,  tmpl.spdGrow,  aptSpd)

    -- 加载默认技能
    local skills = {}
    for _, sid in ipairs(tmpl.defaultSkills) do
        local inst = CreateSkillInstance(sid, tmpl.element)
        if inst then table.insert(skills, inst) end
    end

    -- 可学技能按等级
    for _, ls in ipairs(tmpl.learnableSkills or {}) do
        if level >= ls.level then
            local alreadyHas = false
            for _, s in ipairs(skills) do
                if s.id == ls.skillId then alreadyHas = true; break end
            end
            if not alreadyHas then
                local inst = CreateSkillInstance(ls.skillId, tmpl.element)
                if inst then table.insert(skills, inst) end
            end
        end
    end

    petCounter_ = petCounter_ + 1

    return {
        uid        = "pet_" .. petCounter_ .. "_" .. os.clock(),
        templateId = templateId,
        name       = tmpl.name,
        nickname   = nil,
        element    = tmpl.element,
        petType    = tmpl.petType,
        icon       = tmpl.icon,
        desc       = tmpl.desc,
        quality    = quality,
        level      = level,
        exp        = 0,
        expToNext  = 50 + level * 30,

        -- 基础属性
        maxHp    = maxHp,
        maxMp    = maxMp,
        hp       = maxHp,
        mp       = maxMp,
        attack   = atk,
        defense  = def,
        magicAtk = mAtk,
        magicDef = mDef,
        speed    = spd,
        critRate = 0.05,
        critDmg  = 1.5,

        -- 资质（问道叫成长率）
        aptitude = {
            attack   = aptAtk,
            defense  = aptDef,
            magicAtk = aptMAtk,
            magicDef = aptMDef,
            speed    = aptSpd,
        },

        -- 武学（抗控制能力）
        wuxue = 0,

        -- 亲密度（影响战斗表现）
        intimacy = 100,
        maxIntimacy = 1000,

        -- 寿命（战斗中消耗）
        lifespan = 10000,
        maxLifespan = 10000,

        -- 可用属性点（加点系统）
        statPoints = 0,
        statAllocation = {
            strength = 0,
            vitality = 0,
            agility  = 0,
            intelligence = 0,
            endurance = 0,
        },

        -- 技能(最多4个)
        skills = skills,

        -- 天书技能 (最多3本)
        tomes = {},

        -- 顿悟技能
        epiphanySkill = nil,

        -- 点化(问道: 提升成长率百分比)
        enlightenLevel = 0,
        enlightenProgress = 0,

        -- 羽化(问道: 三阶段)
        transmutePhase = 0,
        transmuteVal = 0,

        -- 强化(问道: 强化等级)
        enhanceLevel = 0,

        -- 进化状态
        evolved = false,
        ascended = false,

        -- 状态
        isActive  = false,
        isAlive   = true,
    }
end

-- ============================================================================
-- 宠物升级（含武学/亲密度成长）
-- ============================================================================
function M.AddPetExp(pet, amount)
    if not pet then return false end

    pet.exp = pet.exp + amount
    local leveled = false

    while pet.exp >= pet.expToNext and pet.level < GameConfig.Game.MAX_LEVEL do
        pet.exp = pet.exp - pet.expToNext
        pet.level = pet.level + 1
        pet.expToNext = 50 + pet.level * 30
        -- 每次升级获得属性点
        pet.statPoints = (pet.statPoints or 0) + 4
        -- 升级增加武学
        pet.wuxue = (pet.wuxue or 0) + 1
        leveled = true
    end

    if leveled then
        M.RecalcPetStats(pet)
        -- 检查新技能
        local tmpl = M.GetTemplate(pet.templateId)
        if tmpl then
            for _, ls in ipairs(tmpl.learnableSkills or {}) do
                if pet.level >= ls.level then
                    local alreadyHas = false
                    for _, s in ipairs(pet.skills or {}) do
                        if s.id == ls.skillId then alreadyHas = true; break end
                    end
                    if not alreadyHas and #pet.skills < 4 then
                        local inst = CreateSkillInstance(ls.skillId, tmpl.element)
                        if inst then
                            table.insert(pet.skills, inst)
                            print("[PetData] " .. pet.name .. " 领悟新技能: " .. inst.name)
                        end
                    end
                end
            end
        end
    end

    return leveled
end

-- ============================================================================
-- 重算宠物属性（含加点/点化/羽化/强化）
-- ============================================================================
function M.RecalcPetStats(pet)
    if not pet then return end
    local tmpl = M.GetTemplate(pet.templateId)
    if not tmpl then return end

    local q = M.GetQuality(pet.quality or 1)
    local growMult = q.growthMult
    local lvFactor = (pet.level or 1) - 1
    local apt = pet.aptitude or {}
    apt.attack = apt.attack or 0
    apt.defense = apt.defense or 0
    apt.magicAtk = apt.magicAtk or 0
    apt.magicDef = apt.magicDef or 0
    apt.speed = apt.speed or 0

    -- 点化加成（问道：按成长率百分比提升）
    local enlightenMult = 1.0 + (pet.enlightenLevel or 0) * 0.03

    -- 羽化加成（问道三阶段）
    local transmuteMult = 1.0 + (pet.transmutePhase or 0) * 0.08

    -- 强化加成（问道：按数值增加）
    local enhanceAtkBonus = (pet.enhanceLevel or 0) * 3
    local enhanceHpBonus = (pet.enhanceLevel or 0) * 20

    local function calcStat(base, grow, aptVal)
        return math.floor((base + grow * lvFactor) * growMult * (1 + aptVal / 200) * enlightenMult * transmuteMult + 0.5)
    end

    -- 加点加成
    local alloc = pet.statAllocation or {}
    local strBonus = (alloc.strength or 0) * 2
    local vitBonus = (alloc.vitality or 0) * 8
    local agiBonus = (alloc.agility or 0) * 2
    local intBonus = (alloc.intelligence or 0) * 2
    local endBonus = (alloc.endurance or 0) * 2

    pet.maxHp    = calcStat(tmpl.baseHp,   tmpl.hpGrow,   math.floor((apt.defense + apt.attack) / 2)) + vitBonus + enhanceHpBonus
    pet.maxMp    = calcStat(tmpl.baseMp,   tmpl.mpGrow,   apt.magicAtk) + intBonus
    pet.attack   = calcStat(tmpl.baseAtk,  tmpl.atkGrow,  apt.attack)   + strBonus + enhanceAtkBonus
    pet.defense  = calcStat(tmpl.baseDef,  tmpl.defGrow,  apt.defense)  + endBonus
    pet.magicAtk = calcStat(tmpl.baseMAtk, tmpl.mAtkGrow, apt.magicAtk) + intBonus
    pet.magicDef = calcStat(tmpl.baseMDef, tmpl.mDefGrow, apt.magicDef) + endBonus
    pet.speed    = calcStat(tmpl.baseSpd,  tmpl.spdGrow,  apt.speed)    + agiBonus

    pet.hp = pet.hp or pet.maxHp
    pet.mp = pet.mp or pet.maxMp
    if pet.hp > pet.maxHp then pet.hp = pet.maxHp end
    if pet.mp > pet.maxMp then pet.mp = pet.maxMp end
end

-- ============================================================================
-- 加点
-- ============================================================================
function M.AllocateStat(pet, statKey, points)
    if not pet or not statKey then return false end
    points = points or 1
    if (pet.statPoints or 0) < points then return false end

    local validStats = { strength = true, vitality = true, agility = true, intelligence = true, endurance = true }
    if not validStats[statKey] then return false end

    pet.statPoints = (pet.statPoints or 0) - points
    pet.statAllocation = pet.statAllocation or {}
    pet.statAllocation[statKey] = (pet.statAllocation[statKey] or 0) + points

    M.RecalcPetStats(pet)
    pet.hp = pet.maxHp
    pet.mp = pet.maxMp
    return true
end

-- ============================================================================
-- 洗练
-- ============================================================================
function M.WashPet(pet, lockStats)
    if not pet then return nil end

    lockStats = lockStats or {}
    local oldApt = {}
    for k, v in pairs(pet.aptitude) do
        oldApt[k] = v
    end

    local newApt = {}
    for _, key in ipairs({"attack", "defense", "magicAtk", "magicDef", "speed"}) do
        if lockStats[key] then
            newApt[key] = oldApt[key]
        else
            newApt[key] = RollAptitude(pet.quality)
        end
    end

    return {
        oldAptitude = oldApt,
        newAptitude = newApt,
    }
end

function M.ApplyWash(pet, newAptitude)
    if not pet or not newAptitude then return end
    pet.aptitude = newAptitude
    M.RecalcPetStats(pet)
    pet.hp = pet.maxHp
    pet.mp = pet.maxMp
end

-- ============================================================================
-- 亲密度/寿命操作
-- ============================================================================
function M.AddIntimacy(pet, amount)
    if not pet then return end
    pet.intimacy = math.min(pet.maxIntimacy or 1000, (pet.intimacy or 0) + amount)
end

function M.ConsumeLifespan(pet, amount)
    if not pet then return end
    pet.lifespan = math.max(0, (pet.lifespan or 0) - (amount or 1))
    if pet.lifespan <= 0 then
        pet.isAlive = false
    end
end

function M.RestoreLifespan(pet, amount)
    if not pet then return end
    pet.lifespan = math.min(pet.maxLifespan or 10000, (pet.lifespan or 0) + amount)
    if pet.lifespan > 0 then
        pet.isAlive = true
    end
end

-- ============================================================================
-- 宠物转为战斗单位（含天书/顿悟/亲密度加成）
-- ============================================================================
function M.CreateBattleUnit(pet)
    if not pet then return nil end

    local skills = {}
    for _, s in ipairs(pet.skills or {}) do
        table.insert(skills, {
            id       = s.id,
            name     = s.name,
            type     = s.type,
            power    = s.power,
            mpCost   = s.mpCost,
            target   = s.target,
            element  = s.element or pet.element,
            effect   = s.effect,
            cooldown = s.cooldown,
            desc     = s.desc,
            currentCooldown = 0,
        })
    end

    -- 亲密度加成系数
    local intimacyBonus = 1.0 + ((pet.intimacy or 0) / 1000) * 0.1

    return {
        id        = "pet_" .. pet.uid,
        templateId = pet.templateId,
        name      = pet.nickname or pet.name,
        level     = pet.level,
        element   = pet.element,
        isPlayer  = true,
        isPet     = true,

        maxHp     = math.floor((pet.maxHp or 100) * intimacyBonus),
        maxMp     = math.floor((pet.maxMp or 50) * intimacyBonus),
        hp        = pet.hp or pet.maxHp or 100,
        mp        = pet.mp or pet.maxMp or 50,
        attack    = math.floor((pet.attack or 10) * intimacyBonus),
        defense   = math.floor((pet.defense or 5) * intimacyBonus),
        magicAtk  = math.floor((pet.magicAtk or 5) * intimacyBonus),
        magicDef  = math.floor((pet.magicDef or 5) * intimacyBonus),
        speed     = math.floor((pet.speed or 5) * intimacyBonus),
        critRate  = (pet.critRate or 0.05) + (pet.intimacy or 0) / 10000,
        critDmg   = 1.5,

        -- 武学（抗性）
        wuxue = pet.wuxue or 0,

        -- 亲密度复活率
        intimacyReviveRate = math.min(0.30, (pet.intimacy or 0) / 10000),

        -- 天书技能
        tomes = pet.tomes or {},

        -- 顿悟技能
        epiphanySkill = pet.epiphanySkill or nil,

        skills    = skills,
        buffs     = {},
        alive     = (pet.hp or pet.maxHp or 0) > 0 and (pet.lifespan or 0) > 0,
        defending = false,
    }
end

-- ============================================================================
-- 资质评分
-- ============================================================================
function M.GetAptitudeScore(pet)
    if not pet or not pet.aptitude then return 0 end
    local apt = pet.aptitude
    return (apt.attack or 0) + (apt.defense or 0) + (apt.magicAtk or 0) + (apt.magicDef or 0) + (apt.speed or 0)
end

function M.GetAptitudeGrade(score)
    if score >= 450 then return "天地灵根", {255, 50, 50, 255}
    elseif score >= 380 then return "天赋异禀", {255, 165, 0, 255}
    elseif score >= 300 then return "资质上佳", {148, 103, 189, 255}
    elseif score >= 220 then return "天赋过人", {65, 105, 225, 255}
    elseif score >= 150 then return "资质普通", {50, 205, 50, 255}
    else return "驽材平庸", {200, 200, 200, 255}
    end
end

-- ============================================================================
-- 捕捉概率
-- ============================================================================
function M.GetCaptureRate(playerLevel, petTemplate, petHpPercent)
    local baseRate = 0.3
    local levelDiff = playerLevel - (petTemplate.captureLevel or 1)
    local levelBonus = math.min(0.3, math.max(-0.2, levelDiff * 0.02))
    local hpBonus = (1 - petHpPercent) * 0.3
    return math.min(0.9, math.max(0.05, baseRate + levelBonus + hpBonus))
end

return M

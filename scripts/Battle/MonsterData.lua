-- ============================================================================
-- MonsterData.lua - 怪物数据定义与工厂
-- 根据怪物ID和等级生成战斗单位数据
-- ============================================================================

local ElementConfig = require "Config.ElementConfig"

local M = {}

local TARGET_ALIASES = {
    single = "single_enemy",
    enemy = "single_enemy",
    ally = "single_ally",
    all = "all_enemy",
}

local function NormalizeTarget(target)
    return TARGET_ALIASES[target] or target or "single_enemy"
end

local function CopyTable(src)
    if type(src) ~= "table" then return src end
    local dst = {}
    for k, v in pairs(src) do
        dst[k] = CopyTable(v)
    end
    return dst
end

local function NormalizeSkillRef(ref)
    if type(ref) == "string" then
        return ref, nil
    end
    if type(ref) == "table" then
        return ref.id or ref.skillId or ref[1], ref
    end
    return nil, nil
end

-- ============================================================================
-- 怪物模板 (基础属性 = 等级1时的值, 每级成长)
-- ============================================================================
M.Templates = {
    -- 新手野地怪物
    mob_rabbit = {
        name     = "妖兔",
        element  = "WOOD",
        baseHp   = 60,   hpGrow   = 12,
        baseMp   = 20,   mpGrow   = 3,
        baseAtk  = 8,    atkGrow  = 2,
        baseDef  = 4,    defGrow  = 1,
        baseMAtk = 5,    mAtkGrow = 1,
        baseMDef = 3,    mDefGrow = 1,
        baseSpd  = 12,   spdGrow  = 1,
        skills   = {"skill_bite"},
        expBase  = 15,   expGrow  = 3,
        drops    = {
            { id = "hp_potion_s", rate = 0.3, min = 1, max = 1 },
            { id = "herb_green",  rate = 0.2, min = 1, max = 2 },
            { id = "capture_net", rate = 0.02, min = 1, max = 1 },
        },
        copperDrop = {min = 5, max = 15},
    },

    mob_fox = {
        name     = "狐精",
        element  = "FIRE",
        baseHp   = 80,   hpGrow   = 15,
        baseMp   = 40,   mpGrow   = 5,
        baseAtk  = 10,   atkGrow  = 2,
        baseDef  = 5,    defGrow  = 1,
        baseMAtk = 12,   mAtkGrow = 3,
        baseMDef = 6,    mDefGrow = 1,
        baseSpd  = 15,   spdGrow  = 2,
        skills   = {"skill_fireball", "skill_bite"},
        expBase  = 25,   expGrow  = 5,
        drops    = {
            { id = "potion_hp_s", rate = 0.25, min = 1, max = 1 },
            { id = "fox_fur",     rate = 0.15, min = 1, max = 1 },
            { id = "capture_net", rate = 0.05, min = 1, max = 1 },
        },
        copperDrop = {min = 10, max = 25},
        fromPetTemplate = "pet_fox",
        captureLevel = 5,
    },

    mob_snake = {
        name     = "蛇妖",
        element  = "EARTH",
        baseHp   = 100,  hpGrow   = 18,
        baseMp   = 30,   mpGrow   = 4,
        baseAtk  = 14,   atkGrow  = 3,
        baseDef  = 8,    defGrow  = 2,
        baseMAtk = 8,    mAtkGrow = 2,
        baseMDef = 5,    mDefGrow = 1,
        baseSpd  = 10,   spdGrow  = 1,
        skills   = {"skill_poison_bite", "skill_coil"},
        expBase  = 40,   expGrow  = 8,
        drops    = {
            { id = "hp_potion_s",  rate = 0.2,  min = 1, max = 2 },
            { id = "snake_skin",   rate = 0.15, min = 1, max = 1 },
            { id = "capture_net",  rate = 0.03, min = 1, max = 1 },
        },
        copperDrop = {min = 15, max = 40},
        fromPetTemplate = "pet_tortoise",
        captureLevel = 8,
    },

    mob_wolf = {
        name     = "狼妖",
        element  = "GOLD",
        baseHp   = 130,  hpGrow   = 22,
        baseMp   = 25,   mpGrow   = 3,
        baseAtk  = 18,   atkGrow  = 4,
        baseDef  = 10,   defGrow  = 2,
        baseMAtk = 6,    mAtkGrow = 1,
        baseMDef = 7,    mDefGrow = 2,
        baseSpd  = 14,   spdGrow  = 2,
        skills   = {"skill_claw", "skill_howl"},
        expBase  = 60,   expGrow  = 12,
        drops    = {
            { id = "hp_potion_m",   rate = 0.15, min = 1, max = 1 },
            { id = "wolf_fang",     rate = 0.12, min = 1, max = 1 },
            { id = "capture_net",   rate = 0.05, min = 1, max = 1 },
        },
        copperDrop = {min = 25, max = 60},
        fromPetTemplate = "pet_wolf",
        captureLevel = 3,
    },

    -- 青丘森林怪物
    mob_forest_fox = {
        name = "森林狐", element = "FIRE",
        baseHp = 200, hpGrow = 30, baseMp = 60, mpGrow = 8,
        baseAtk = 22, atkGrow = 4, baseDef = 12, defGrow = 2,
        baseMAtk = 25, mAtkGrow = 5, baseMDef = 10, mDefGrow = 2,
        baseSpd = 18, spdGrow = 2,
        skills = {"skill_fireball", "skill_bite"},
        expBase = 80, expGrow = 15,
        drops = {{ id = "potion_hp_m", rate = 0.3, min = 1, max = 1 }},
        copperDrop = {min = 30, max = 60},
        fromPetTemplate = "pet_fox", captureLevel = 8,
    },
    mob_wood_spirit = {
        name = "木灵", element = "WOOD",
        baseHp = 240, hpGrow = 35, baseMp = 80, mpGrow = 12,
        baseAtk = 18, atkGrow = 3, baseDef = 15, defGrow = 3,
        baseMAtk = 28, mAtkGrow = 6, baseMDef = 14, mDefGrow = 3,
        baseSpd = 12, spdGrow = 1,
        skills = {"skill_bite", "skill_coil"},
        expBase = 100, expGrow = 20,
        drops = {{ id = "mat_spirit", rate = 0.2, min = 1, max = 2 }},
        copperDrop = {min = 40, max = 80},
    },
    mob_forest_tiger = {
        name = "丛林虎", element = "GOLD",
        baseHp = 300, hpGrow = 42, baseMp = 40, mpGrow = 5,
        baseAtk = 32, atkGrow = 6, baseDef = 18, defGrow = 3,
        baseMAtk = 10, mAtkGrow = 2, baseMDef = 12, mDefGrow = 2,
        baseSpd = 16, spdGrow = 2,
        skills = {"skill_claw", "skill_howl"},
        expBase = 130, expGrow = 25,
        drops = {{ id = "potion_hp_m", rate = 0.2, min = 1, max = 2 }},
        copperDrop = {min = 50, max = 100},
    },
    mob_forest_elf = {
        name = "花精", element = "WOOD",
        baseHp = 200, hpGrow = 28, baseMp = 100, mpGrow = 15,
        baseAtk = 14, atkGrow = 2, baseDef = 10, defGrow = 2,
        baseMAtk = 32, mAtkGrow = 7, baseMDef = 16, mDefGrow = 3,
        baseSpd = 20, spdGrow = 3,
        skills = {"skill_wood_heal", {id = "skill_sleep_dust", aiWeight = 0.8}},
        expBase = 150, expGrow = 30,
        drops = {{ id = "potion_mp_m", rate = 0.25, min = 1, max = 1 }},
        copperDrop = {min = 60, max = 120},
        fromPetTemplate = "pet_crane",
        captureLevel = 12,
    },
    mob_poison_frog = {
        name = "毒蟾蜍", element = "EARTH",
        baseHp = 350, hpGrow = 48, baseMp = 50, mpGrow = 6,
        baseAtk = 28, atkGrow = 5, baseDef = 22, defGrow = 4,
        baseMAtk = 20, mAtkGrow = 3, baseMDef = 18, mDefGrow = 3,
        baseSpd = 8, spdGrow = 1,
        skills = {"skill_poison_bite", "skill_coil"},
        expBase = 180, expGrow = 35,
        drops = {{ id = "potion_hp_m", rate = 0.2, min = 1, max = 2 }},
        copperDrop = {min = 70, max = 140},
    },

    -- 龙泉洞窟怪物
    mob_cave_bat = {
        name = "洞窟蝙蝠", element = "WATER",
        baseHp = 280, hpGrow = 38, baseMp = 30, mpGrow = 4,
        baseAtk = 26, atkGrow = 5, baseDef = 10, defGrow = 2,
        baseMAtk = 18, mAtkGrow = 3, baseMDef = 8, mDefGrow = 1,
        baseSpd = 28, spdGrow = 4,
        skills = {"skill_bite"},
        expBase = 150, expGrow = 30,
        drops = {{ id = "potion_hp_m", rate = 0.25, min = 1, max = 1 }},
        copperDrop = {min = 40, max = 80},
    },
    mob_cave_lizard = {
        name = "岩蜥蜴", element = "EARTH",
        baseHp = 380, hpGrow = 52, baseMp = 30, mpGrow = 4,
        baseAtk = 34, atkGrow = 6, baseDef = 28, defGrow = 5,
        baseMAtk = 12, mAtkGrow = 2, baseMDef = 20, mDefGrow = 4,
        baseSpd = 12, spdGrow = 1,
        skills = {"skill_claw", "skill_coil"},
        expBase = 200, expGrow = 40,
        drops = {{ id = "material_iron", rate = 0.3, min = 1, max = 2 }},
        copperDrop = {min = 60, max = 120},
    },
    mob_cave_golem = {
        name = "石傀儡", element = "EARTH",
        baseHp = 500, hpGrow = 65, baseMp = 20, mpGrow = 3,
        baseAtk = 40, atkGrow = 7, baseDef = 38, defGrow = 7,
        baseMAtk = 8, mAtkGrow = 1, baseMDef = 28, mDefGrow = 5,
        baseSpd = 6, spdGrow = 1,
        skills = {"skill_claw"},
        expBase = 280, expGrow = 50,
        drops = {{ id = "material_iron", rate = 0.2, min = 2, max = 3 }},
        copperDrop = {min = 80, max = 160},
        fromPetTemplate = "pet_bear",
        captureLevel = 10,
    },
    mob_cave_spirit = {
        name = "幽灵", element = "WATER",
        baseHp = 300, hpGrow = 40, baseMp = 120, mpGrow = 18,
        baseAtk = 20, atkGrow = 3, baseDef = 12, defGrow = 2,
        baseMAtk = 38, mAtkGrow = 8, baseMDef = 14, mDefGrow = 3,
        baseSpd = 22, spdGrow = 3,
        skills = {"skill_fireball"},
        expBase = 350, expGrow = 60,
        drops = {{ id = "potion_mp_m", rate = 0.2, min = 1, max = 2 }},
        copperDrop = {min = 100, max = 200},
    },
    mob_cave_drake = {
        name = "幼龙", element = "FIRE",
        baseHp = 600, hpGrow = 80, baseMp = 80, mpGrow = 12,
        baseAtk = 48, atkGrow = 9, baseDef = 32, defGrow = 5,
        baseMAtk = 42, mAtkGrow = 8, baseMDef = 24, mDefGrow = 4,
        baseSpd = 18, spdGrow = 2,
        skills = {"skill_fireball", "skill_claw"},
        expBase = 500, expGrow = 80,
        drops = {{ id = "mat_spirit", rate = 0.5, min = 1, max = 2 }},
        copperDrop = {min = 200, max = 400},
    },

    -- 云梦沼泽怪物
    mob_swamp_frog = {
        name = "毒蛙", element = "WATER",
        baseHp = 380, hpGrow = 48, baseMp = 60, mpGrow = 8,
        baseAtk = 32, atkGrow = 6, baseDef = 20, defGrow = 3,
        baseMAtk = 24, mAtkGrow = 4, baseMDef = 16, mDefGrow = 3,
        baseSpd = 10, spdGrow = 1,
        skills = {"skill_poison_bite"},
        expBase = 200, expGrow = 40,
        drops = {{ id = "potion_hp_m", rate = 0.25, min = 1, max = 2 }},
        copperDrop = {min = 50, max = 100},
    },
    mob_swamp_snake = {
        name = "沼蛇", element = "EARTH",
        baseHp = 420, hpGrow = 55, baseMp = 50, mpGrow = 6,
        baseAtk = 38, atkGrow = 7, baseDef = 24, defGrow = 4,
        baseMAtk = 20, mAtkGrow = 3, baseMDef = 18, mDefGrow = 3,
        baseSpd = 14, spdGrow = 2,
        skills = {"skill_poison_bite", "skill_coil"},
        expBase = 240, expGrow = 48,
        drops = {{ id = "potion_hp_m", rate = 0.2, min = 1, max = 2 }},
        copperDrop = {min = 60, max = 120},
    },
    mob_swamp_ghost = {
        name = "雾魅", element = "WATER",
        baseHp = 340, hpGrow = 45, baseMp = 100, mpGrow = 15,
        baseAtk = 24, atkGrow = 4, baseDef = 14, defGrow = 2,
        baseMAtk = 40, mAtkGrow = 8, baseMDef = 16, mDefGrow = 3,
        baseSpd = 24, spdGrow = 3,
        skills = {"skill_fireball"},
        expBase = 320, expGrow = 55,
        drops = {{ id = "potion_mp_m", rate = 0.2, min = 1, max = 2 }},
        copperDrop = {min = 80, max = 160},
    },
    mob_swamp_giant = {
        name = "沼泽巨人", element = "EARTH",
        baseHp = 700, hpGrow = 90, baseMp = 30, mpGrow = 4,
        baseAtk = 52, atkGrow = 10, baseDef = 40, defGrow = 7,
        baseMAtk = 10, mAtkGrow = 2, baseMDef = 30, mDefGrow = 5,
        baseSpd = 6, spdGrow = 0,
        skills = {"skill_claw"},
        expBase = 450, expGrow = 70,
        drops = {{ id = "mat_spirit", rate = 0.3, min = 1, max = 2 }},
        copperDrop = {min = 150, max = 300},
    },

    -- 剑阁瀑布怪物
    mob_falls_water_elf = {
        name = "水精灵", element = "WATER",
        baseHp = 400, hpGrow = 52, baseMp = 140, mpGrow = 20,
        baseAtk = 24, atkGrow = 4, baseDef = 16, defGrow = 3,
        baseMAtk = 45, mAtkGrow = 9, baseMDef = 20, mDefGrow = 4,
        baseSpd = 26, spdGrow = 3,
        skills = {"skill_fireball"},
        expBase = 300, expGrow = 55,
        drops = {{ id = "potion_mp_m", rate = 0.25, min = 1, max = 2 }},
        copperDrop = {min = 80, max = 160},
    },
    mob_falls_crab = {
        name = "巨蟹", element = "WATER",
        baseHp = 550, hpGrow = 70, baseMp = 40, mpGrow = 5,
        baseAtk = 42, atkGrow = 8, baseDef = 38, defGrow = 7,
        baseMAtk = 18, mAtkGrow = 3, baseMDef = 28, mDefGrow = 5,
        baseSpd = 10, spdGrow = 1,
        skills = {"skill_claw"},
        expBase = 380, expGrow = 65,
        drops = {{ id = "material_iron", rate = 0.3, min = 1, max = 2 }},
        copperDrop = {min = 100, max = 200},
    },
    mob_falls_naga = {
        name = "娜迦", element = "WATER",
        baseHp = 500, hpGrow = 65, baseMp = 100, mpGrow = 14,
        baseAtk = 38, atkGrow = 7, baseDef = 24, defGrow = 4,
        baseMAtk = 42, mAtkGrow = 8, baseMDef = 22, mDefGrow = 4,
        baseSpd = 20, spdGrow = 2,
        skills = {"skill_fireball", {id = "skill_coil", aiWeight = 1.2}},
        expBase = 450, expGrow = 75,
        drops = {{ id = "mat_spirit", rate = 0.25, min = 1, max = 2 }},
        copperDrop = {min = 120, max = 240},
    },
    mob_falls_dragon = {
        name = "蛟龙", element = "WATER",
        baseHp = 800, hpGrow = 100, baseMp = 120, mpGrow = 16,
        baseAtk = 55, atkGrow = 10, baseDef = 35, defGrow = 6,
        baseMAtk = 50, mAtkGrow = 10, baseMDef = 30, mDefGrow = 5,
        baseSpd = 20, spdGrow = 2,
        skills = {"skill_water_blast", {id = "skill_coil", aiWeight = 1.1}},
        expBase = 500, expGrow = 85,
        drops = {{ id = "mat_spirit", rate = 0.4, min = 1, max = 3 }},
        copperDrop = {min = 200, max = 400},
    },

    -- 破云古刹怪物
    mob_temple_monk_ghost = {
        name = "僧魂", element = "GOLD",
        baseHp = 500, hpGrow = 65, baseMp = 80, mpGrow = 12,
        baseAtk = 40, atkGrow = 7, baseDef = 22, defGrow = 4,
        baseMAtk = 35, mAtkGrow = 7, baseMDef = 20, mDefGrow = 4,
        baseSpd = 16, spdGrow = 2,
        skills = {"skill_bite", {id = "skill_fireball", aiWeight = 1.1}},
        expBase = 400, expGrow = 70,
        drops = {{ id = "potion_hp_m", rate = 0.25, min = 1, max = 2 }},
        copperDrop = {min = 100, max = 200},
    },
    mob_temple_guardian = {
        name = "护法石像", element = "EARTH",
        baseHp = 800, hpGrow = 100, baseMp = 20, mpGrow = 3,
        baseAtk = 48, atkGrow = 9, baseDef = 50, defGrow = 9,
        baseMAtk = 8, mAtkGrow = 1, baseMDef = 38, mDefGrow = 7,
        baseSpd = 6, spdGrow = 0,
        skills = {"skill_claw"},
        expBase = 500, expGrow = 85,
        drops = {{ id = "material_iron", rate = 0.35, min = 2, max = 4 }},
        copperDrop = {min = 120, max = 240},
    },
    mob_temple_demon = {
        name = "心魔", element = "FIRE",
        baseHp = 450, hpGrow = 58, baseMp = 120, mpGrow = 18,
        baseAtk = 36, atkGrow = 7, baseDef = 18, defGrow = 3,
        baseMAtk = 48, mAtkGrow = 10, baseMDef = 16, mDefGrow = 3,
        baseSpd = 24, spdGrow = 3,
        skills = {"skill_thunder", "skill_claw"},
        expBase = 600, expGrow = 100,
        drops = {{ id = "potion_mp_m", rate = 0.25, min = 1, max = 2 }},
        copperDrop = {min = 150, max = 300},
    },
    mob_temple_phantom = {
        name = "幻影", element = "WATER",
        baseHp = 380, hpGrow = 50, baseMp = 160, mpGrow = 24,
        baseAtk = 28, atkGrow = 5, baseDef = 14, defGrow = 2,
        baseMAtk = 55, mAtkGrow = 11, baseMDef = 18, mDefGrow = 3,
        baseSpd = 30, spdGrow = 4,
        skills = {"skill_fireball"},
        expBase = 700, expGrow = 120,
        drops = {{ id = "mat_spirit", rate = 0.2, min = 1, max = 2 }},
        copperDrop = {min = 180, max = 360},
    },

    -- 灵虚峰怪物
    mob_peak_thunder_bird = {
        name = "雷鹰", element = "GOLD",
        baseHp = 650, hpGrow = 82, baseMp = 100, mpGrow = 14,
        baseAtk = 55, atkGrow = 10, baseDef = 28, defGrow = 5,
        baseMAtk = 50, mAtkGrow = 10, baseMDef = 24, mDefGrow = 4,
        baseSpd = 34, spdGrow = 5,
        skills = {"skill_fireball", "skill_claw"},
        expBase = 600, expGrow = 100,
        drops = {{ id = "potion_hp_l", rate = 0.2, min = 1, max = 1 }},
        copperDrop = {min = 150, max = 300},
    },
    mob_peak_wind_fairy = {
        name = "风仙子", element = "WOOD",
        baseHp = 500, hpGrow = 65, baseMp = 180, mpGrow = 26,
        baseAtk = 30, atkGrow = 5, baseDef = 20, defGrow = 3,
        baseMAtk = 60, mAtkGrow = 12, baseMDef = 24, mDefGrow = 4,
        baseSpd = 32, spdGrow = 4,
        skills = {"skill_fireball"},
        expBase = 680, expGrow = 115,
        drops = {{ id = "potion_mp_m", rate = 0.25, min = 1, max = 2 }},
        copperDrop = {min = 180, max = 360},
    },
    mob_peak_white_ape = {
        name = "白猿", element = "GOLD",
        baseHp = 900, hpGrow = 115, baseMp = 60, mpGrow = 8,
        baseAtk = 65, atkGrow = 12, baseDef = 42, defGrow = 7,
        baseMAtk = 20, mAtkGrow = 3, baseMDef = 30, mDefGrow = 5,
        baseSpd = 18, spdGrow = 2,
        skills = {"skill_claw", {id = "skill_howl", aiWeight = 1.2}},
        expBase = 750, expGrow = 125,
        drops = {{ id = "mat_spirit", rate = 0.3, min = 1, max = 2 }},
        copperDrop = {min = 200, max = 400},
    },
    mob_peak_cloud_dragon = {
        name = "云龙", element = "WATER",
        baseHp = 1100, hpGrow = 140, baseMp = 150, mpGrow = 20,
        baseAtk = 70, atkGrow = 13, baseDef = 45, defGrow = 8,
        baseMAtk = 65, mAtkGrow = 13, baseMDef = 38, mDefGrow = 6,
        baseSpd = 24, spdGrow = 3,
        skills = {"skill_water_blast", "skill_coil"},
        expBase = 800, expGrow = 135,
        drops = {{ id = "mat_spirit", rate = 0.4, min = 1, max = 3 }},
        copperDrop = {min = 250, max = 500},
    },

    -- 鸣海海岸怪物
    mob_coast_crab = {
        name = "海蟹精", element = "WATER",
        baseHp = 750, hpGrow = 95, baseMp = 40, mpGrow = 5,
        baseAtk = 52, atkGrow = 10, baseDef = 45, defGrow = 8,
        baseMAtk = 18, mAtkGrow = 3, baseMDef = 32, mDefGrow = 6,
        baseSpd = 10, spdGrow = 1,
        skills = {"skill_claw"},
        expBase = 700, expGrow = 120,
        drops = {{ id = "material_iron", rate = 0.3, min = 2, max = 3 }},
        copperDrop = {min = 180, max = 360},
    },
    mob_coast_jellyfish = {
        name = "水母精", element = "WATER",
        baseHp = 550, hpGrow = 70, baseMp = 160, mpGrow = 24,
        baseAtk = 32, atkGrow = 6, baseDef = 18, defGrow = 3,
        baseMAtk = 58, mAtkGrow = 12, baseMDef = 20, mDefGrow = 4,
        baseSpd = 28, spdGrow = 3,
        skills = {"skill_fireball"},
        expBase = 800, expGrow = 140,
        drops = {{ id = "potion_mp_m", rate = 0.25, min = 1, max = 2 }},
        copperDrop = {min = 200, max = 400},
    },
    mob_coast_shark = {
        name = "鲨妖", element = "WATER",
        baseHp = 900, hpGrow = 115, baseMp = 60, mpGrow = 8,
        baseAtk = 68, atkGrow = 13, baseDef = 35, defGrow = 6,
        baseMAtk = 28, mAtkGrow = 5, baseMDef = 26, mDefGrow = 5,
        baseSpd = 22, spdGrow = 3,
        skills = {"skill_claw", {id = "skill_bite", aiWeight = 0.8}},
        expBase = 900, expGrow = 150,
        drops = {{ id = "mat_spirit", rate = 0.3, min = 1, max = 2 }},
        copperDrop = {min = 250, max = 500},
    },
    mob_coast_kraken = {
        name = "海妖", element = "WATER",
        baseHp = 1400, hpGrow = 180, baseMp = 200, mpGrow = 28,
        baseAtk = 80, atkGrow = 15, baseDef = 48, defGrow = 8,
        baseMAtk = 75, mAtkGrow = 15, baseMDef = 40, mDefGrow = 7,
        baseSpd = 18, spdGrow = 2,
        skills = {"skill_fireball", "skill_coil"},
        expBase = 1200, expGrow = 180,
        drops = {{ id = "mat_spirit", rate = 0.5, min = 2, max = 4 }},
        copperDrop = {min = 400, max = 800},
    },

    -- 忘川河怪物
    mob_river_soul = {
        name = "游魂", element = "WATER",
        baseHp = 750, hpGrow = 95, baseMp = 120, mpGrow = 18,
        baseAtk = 40, atkGrow = 7, baseDef = 20, defGrow = 3,
        baseMAtk = 55, mAtkGrow = 11, baseMDef = 22, mDefGrow = 4,
        baseSpd = 20, spdGrow = 2,
        skills = {"skill_fireball"},
        expBase = 900, expGrow = 150,
        drops = {{ id = "potion_hp_l", rate = 0.2, min = 1, max = 1 }},
        copperDrop = {min = 200, max = 400},
    },
    mob_river_banshee = {
        name = "女妖", element = "WATER",
        baseHp = 600, hpGrow = 78, baseMp = 200, mpGrow = 30,
        baseAtk = 36, atkGrow = 6, baseDef = 16, defGrow = 2,
        baseMAtk = 70, mAtkGrow = 14, baseMDef = 18, mDefGrow = 3,
        baseSpd = 30, spdGrow = 4,
        skills = {"skill_fireball"},
        expBase = 1000, expGrow = 170,
        drops = {{ id = "potion_mp_l", rate = 0.2, min = 1, max = 1 }},
        copperDrop = {min = 250, max = 500},
    },
    mob_river_reaper = {
        name = "死神", element = "GOLD",
        baseHp = 850, hpGrow = 108, baseMp = 100, mpGrow = 14,
        baseAtk = 72, atkGrow = 14, baseDef = 38, defGrow = 6,
        baseMAtk = 50, mAtkGrow = 10, baseMDef = 30, mDefGrow = 5,
        baseSpd = 26, spdGrow = 3,
        skills = {"skill_claw", {id = "skill_fireball", aiWeight = 1.1}},
        expBase = 1200, expGrow = 190,
        drops = {{ id = "mat_spirit", rate = 0.3, min = 1, max = 3 }},
        copperDrop = {min = 300, max = 600},
    },
    mob_river_serpent = {
        name = "冥蛇", element = "WATER",
        baseHp = 1000, hpGrow = 130, baseMp = 140, mpGrow = 20,
        baseAtk = 78, atkGrow = 15, baseDef = 42, defGrow = 7,
        baseMAtk = 68, mAtkGrow = 13, baseMDef = 36, mDefGrow = 6,
        baseSpd = 22, spdGrow = 3,
        skills = {"skill_poison_bite", {id = "skill_fireball", aiWeight = 1.1}},
        expBase = 1500, expGrow = 220,
        drops = {{ id = "mat_spirit", rate = 0.4, min = 2, max = 3 }},
        copperDrop = {min = 400, max = 800},
    },

    -- 云梦塔怪物
    mob_tower_soldier = {
        name = "塔卫兵", element = "GOLD",
        baseHp = 900, hpGrow = 115, baseMp = 60, mpGrow = 8,
        baseAtk = 68, atkGrow = 13, baseDef = 40, defGrow = 7,
        baseMAtk = 30, mAtkGrow = 5, baseMDef = 28, mDefGrow = 5,
        baseSpd = 18, spdGrow = 2,
        skills = {"skill_claw"},
        expBase = 1000, expGrow = 170,
        drops = {{ id = "potion_hp_l", rate = 0.2, min = 1, max = 1 }},
        copperDrop = {min = 250, max = 500},
    },
    mob_tower_mage = {
        name = "塔法师", element = "FIRE",
        baseHp = 650, hpGrow = 82, baseMp = 220, mpGrow = 32,
        baseAtk = 30, atkGrow = 5, baseDef = 18, defGrow = 3,
        baseMAtk = 78, mAtkGrow = 16, baseMDef = 22, mDefGrow = 4,
        baseSpd = 26, spdGrow = 3,
        skills = {"skill_fireball"},
        expBase = 1300, expGrow = 210,
        drops = {{ id = "potion_mp_l", rate = 0.2, min = 1, max = 1 }},
        copperDrop = {min = 300, max = 600},
    },
    mob_tower_knight = {
        name = "塔骑士", element = "GOLD",
        baseHp = 1200, hpGrow = 150, baseMp = 80, mpGrow = 10,
        baseAtk = 85, atkGrow = 16, baseDef = 52, defGrow = 9,
        baseMAtk = 28, mAtkGrow = 4, baseMDef = 38, mDefGrow = 7,
        baseSpd = 16, spdGrow = 2,
        skills = {"skill_claw", {id = "skill_howl", aiWeight = 1.2}},
        expBase = 1600, expGrow = 250,
        drops = {{ id = "mat_spirit", rate = 0.35, min = 1, max = 3 }},
        copperDrop = {min = 400, max = 800},
    },
    mob_tower_guardian = {
        name = "塔守护者", element = "EARTH",
        baseHp = 1600, hpGrow = 200, baseMp = 40, mpGrow = 5,
        baseAtk = 90, atkGrow = 17, baseDef = 60, defGrow = 11,
        baseMAtk = 20, mAtkGrow = 3, baseMDef = 48, mDefGrow = 9,
        baseSpd = 10, spdGrow = 1,
        skills = {"skill_claw"},
        expBase = 2000, expGrow = 300,
        drops = {{ id = "mat_spirit", rate = 0.4, min = 2, max = 4 }},
        copperDrop = {min = 500, max = 1000},
    },

    -- 九虚秘境怪物
    mob_jiuxu_phantom = {
        name = "虚空魅影", element = "WATER",
        baseHp = 1400, hpGrow = 175, baseMp = 280, mpGrow = 40,
        baseAtk = 60, atkGrow = 11, baseDef = 30, defGrow = 5,
        baseMAtk = 110, mAtkGrow = 22, baseMDef = 34, mDefGrow = 6,
        baseSpd = 36, spdGrow = 5,
        skills = {"skill_fireball"},
        expBase = 2500, expGrow = 380,
        drops = {{ id = "potion_hp_l", rate = 0.25, min = 1, max = 2 }},
        copperDrop = {min = 600, max = 1200},
    },
    mob_jiuxu_demon = {
        name = "异界恶魔", element = "FIRE",
        baseHp = 1800, hpGrow = 230, baseMp = 200, mpGrow = 28,
        baseAtk = 100, atkGrow = 19, baseDef = 55, defGrow = 10,
        baseMAtk = 95, mAtkGrow = 19, baseMDef = 44, mDefGrow = 8,
        baseSpd = 22, spdGrow = 3,
        skills = {"skill_fireball", "skill_claw"},
        expBase = 3000, expGrow = 450,
        drops = {{ id = "mat_spirit", rate = 0.35, min = 2, max = 4 }},
        copperDrop = {min = 800, max = 1600},
    },
    mob_jiuxu_beast = {
        name = "虚空兽", element = "EARTH",
        baseHp = 2400, hpGrow = 300, baseMp = 80, mpGrow = 10,
        baseAtk = 120, atkGrow = 23, baseDef = 72, defGrow = 13,
        baseMAtk = 40, mAtkGrow = 6, baseMDef = 58, mDefGrow = 11,
        baseSpd = 14, spdGrow = 2,
        skills = {"skill_claw", "skill_howl"},
        expBase = 4000, expGrow = 550,
        drops = {{ id = "mat_spirit", rate = 0.4, min = 2, max = 5 }},
        copperDrop = {min = 1000, max = 2000},
    },
    mob_jiuxu_dragon = {
        name = "深渊龙", element = "FIRE",
        baseHp = 3200, hpGrow = 400, baseMp = 300, mpGrow = 40,
        baseAtk = 145, atkGrow = 28, baseDef = 80, defGrow = 14,
        baseMAtk = 130, mAtkGrow = 26, baseMDef = 60, mDefGrow = 11,
        baseSpd = 20, spdGrow = 3,
        skills = {"skill_water_blast", {id = "skill_sleep_dust", aiWeight = 0.7}},
        expBase = 5000, expGrow = 700,
        drops = {{ id = "mat_spirit", rate = 0.5, min = 3, max = 5 }},
        copperDrop = {min = 1500, max = 3000},
    },

    -- 昆仑山脉怪物(100-150级)
    mob_kunlun_fairy = {
        name = "昆仑仙子", element = "WOOD",
        baseHp = 3200, hpGrow = 400, baseMp = 400, mpGrow = 55,
        baseAtk = 100, atkGrow = 18, baseDef = 55, defGrow = 10,
        baseMAtk = 150, mAtkGrow = 28, baseMDef = 50, mDefGrow = 9,
        baseSpd = 34, spdGrow = 4,
        skills = {"skill_fireball"},
        expBase = 5000, expGrow = 750,
        drops = {{ id = "potion_hp_l", rate = 0.3, min = 1, max = 2 }},
        copperDrop = {min = 800, max = 1600},
    },
    mob_kunlun_guardian = {
        name = "守护巨灵", element = "EARTH",
        baseHp = 5000, hpGrow = 600, baseMp = 120, mpGrow = 15,
        baseAtk = 150, atkGrow = 28, baseDef = 100, defGrow = 18,
        baseMAtk = 50, mAtkGrow = 8, baseMDef = 80, mDefGrow = 15,
        baseSpd = 14, spdGrow = 2,
        skills = {"skill_claw"},
        expBase = 6000, expGrow = 850,
        drops = {{ id = "mat_spirit", rate = 0.4, min = 2, max = 4 }},
        copperDrop = {min = 1000, max = 2000},
    },
    mob_kunlun_dragon = {
        name = "冰霜巨龙", element = "WATER",
        baseHp = 6000, hpGrow = 750, baseMp = 350, mpGrow = 48,
        baseAtk = 200, atkGrow = 38, baseDef = 120, defGrow = 22,
        baseMAtk = 180, mAtkGrow = 34, baseMDef = 90, mDefGrow = 17,
        baseSpd = 24, spdGrow = 3,
        skills = {"skill_fireball"},
        expBase = 8000, expGrow = 1100,
        drops = {{ id = "mat_spirit", rate = 0.5, min = 3, max = 5 }},
        copperDrop = {min = 1500, max = 3000},
    },
    mob_kunlun_phoenix = {
        name = "火凤凰", element = "FIRE",
        baseHp = 4500, hpGrow = 560, baseMp = 500, mpGrow = 70,
        baseAtk = 160, atkGrow = 30, baseDef = 70, defGrow = 13,
        baseMAtk = 220, mAtkGrow = 42, baseMDef = 60, mDefGrow = 11,
        baseSpd = 40, spdGrow = 5,
        skills = {"skill_fireball", {id = "skill_wood_heal", aiWeight = 0.9}},
        expBase = 10000, expGrow = 1400,
        drops = {{ id = "mat_spirit", rate = 0.6, min = 3, max = 6 }},
        copperDrop = {min = 2000, max = 4000},
    },
    mob_kunlun_ancient = {
        name = "上古魔神", element = "GOLD",
        baseHp = 8000, hpGrow = 1000, baseMp = 400, mpGrow = 55,
        baseAtk = 280, atkGrow = 52, baseDef = 150, defGrow = 28,
        baseMAtk = 250, mAtkGrow = 48, baseMDef = 120, mDefGrow = 22,
        baseSpd = 28, spdGrow = 4,
        skills = {"skill_fireball", {id = "skill_claw", aiWeight = 1.1}, {id = "skill_howl", aiWeight = 1.3}},
        expBase = 15000, expGrow = 2000,
        drops = {{ id = "mat_spirit", rate = 0.7, min = 4, max = 8 }},
        copperDrop = {min = 3000, max = 6000},
    },

    -- 仙界怪物(130-200级)
    mob_bandit = {
        name = "仙匪", element = "EARTH",
        baseHp = 5000, hpGrow = 620, baseMp = 300, mpGrow = 40,
        baseAtk = 220, atkGrow = 40, baseDef = 110, defGrow = 20,
        baseMAtk = 160, mAtkGrow = 30, baseMDef = 90, mDefGrow = 16,
        baseSpd = 30, spdGrow = 4,
        skills = {"skill_claw", "skill_fireball"},
        expBase = 25000, expGrow = 3500,
        drops = {{ id = "mat_spirit", rate = 0.5, min = 3, max = 6 }},
        copperDrop = {min = 3000, max = 6000},
    },
}

-- ============================================================================
-- 技能模板 (怪物技能)
-- ============================================================================
M.MonsterSkills = {
    skill_bite = {
        name     = "\u{6492}\u{54ac}",
        type     = "physical",
        power    = 1.0,
        mpCost   = 0,
        target   = "single",
        desc     = "\u{666e}\u{901a}\u{7269}\u{7406}\u{653b}\u{51fb}",
    },
    skill_claw = {
        name     = "\u{5229}\u{722a}",
        type     = "physical",
        power    = 1.3,
        mpCost   = 5,
        target   = "single",
        desc     = "\u{9510}\u{5229}\u{7684}\u{722a}\u{51fb}",
    },
    skill_fireball = {
        name     = "\u{706b}\u{7403}\u{672f}",
        type     = "magic",
        power    = 1.2,
        mpCost   = 8,
        target   = "single",
        element  = "FIRE",
        desc     = "\u{53d1}\u{5c04}\u{706b}\u{7403}\u{653b}\u{51fb}\u{654c}\u{4eba}",
    },
    skill_poison_bite = {
        name     = "\u{6bd2}\u{7259}",
        type     = "physical",
        power    = 0.8,
        mpCost   = 5,
        target   = "single",
        effect   = { type = "poison", duration = 3, power = 0.05 },
        desc     = "\u{6bd2}\u{7259}\u{653b}\u{51fb}\u{ff0c}\u{53ef}\u{80fd}\u{9644}\u{52a0}\u{4e2d}\u{6bd2}",
    },
    skill_coil = {
        name     = "\u{7f20}\u{7ed5}",
        type     = "physical",
        power    = 0.6,
        mpCost   = 8,
        target   = "single",
        effect   = { type = "stun", duration = 1 },
        desc     = "\u{7f20}\u{7ed5}\u{654c}\u{4eba}\u{ff0c}\u{53ef}\u{80fd}\u{7709}\u{75f9}",
    },
    skill_howl = {
        name     = "\u{72fc}\u{5578}",
        type     = "buff",
        power    = 0,
        mpCost   = 10,
        target   = "self",
        effect   = { type = "atk_up", duration = 3, power = 0.3 },
        desc     = "\u{53d1}\u{51fa}\u{5578}\u{53eb}\u{ff0c}\u{63d0}\u{5347}\u{81ea}\u{8eab}\u{653b}\u{51fb}",
    },
    skill_thunder = {
        name     = "惊雷击",
        type     = "magic",
        power    = 1.35,
        mpCost   = 12,
        target   = "single_enemy",
        element  = "GOLD",
        desc     = "金系法术攻击，适合高阶雷系怪物",
    },
    skill_water_blast = {
        name     = "水龙吟",
        type     = "magic",
        power    = 1.35,
        mpCost   = 12,
        target   = "single_enemy",
        element  = "WATER",
        desc     = "水系法术攻击",
    },
    skill_wood_heal = {
        name     = "木灵回春",
        type     = "heal",
        power    = 1.0,
        mpCost   = 16,
        target   = "single_ally",
        desc     = "恢复友方单体气血",
    },
    skill_sleep_dust = {
        name     = "迷魂散",
        type     = "seal",
        power    = 0.45,
        mpCost   = 14,
        target   = "single_enemy",
        effect   = { type = "sleep", duration = 2, power = 0.45 },
        desc     = "概率使敌人昏睡",
    },
    skill_confuse_roar = {
        name     = "摄魂吼",
        type     = "seal",
        power    = 0.45,
        mpCost   = 14,
        target   = "single_enemy",
        effect   = { type = "confuse", duration = 2, power = 0.45 },
        desc     = "概率使敌人混乱",
    },
}

-- ============================================================================
-- 生成战斗单位
-- ============================================================================
function M.CreateMonster(monsterId, level)
    local tmpl = M.Templates[monsterId]
    if not tmpl then
        print("[MonsterData] ERROR: Unknown monster: " .. tostring(monsterId))
        return nil
    end

    level = level or 1
    local lvFactor = level - 1

    local unit = {
        id        = monsterId .. "_" .. tostring(math.random(10000, 99999)),
        templateId = monsterId,
        name      = tmpl.name,
        level     = level,
        element   = tmpl.element,
        isPlayer  = false,
        isPet     = false,

        -- 可捕捉标记（有fromPetTemplate的怪物才能被捕捉）
        canCapture = tmpl.fromPetTemplate ~= nil,
        captureTemplate = tmpl.fromPetTemplate,
        captureLevel = tmpl.captureLevel,

        -- 战斗属性
        maxHp     = tmpl.baseHp + tmpl.hpGrow * lvFactor,
        maxMp     = tmpl.baseMp + tmpl.mpGrow * lvFactor,
        hp        = 0,
        mp        = 0,
        attack    = tmpl.baseAtk + tmpl.atkGrow * lvFactor,
        defense   = tmpl.baseDef + tmpl.defGrow * lvFactor,
        magicAtk  = tmpl.baseMAtk + tmpl.mAtkGrow * lvFactor,
        magicDef  = tmpl.baseMDef + tmpl.mDefGrow * lvFactor,
        speed     = tmpl.baseSpd + tmpl.spdGrow * lvFactor,
        critRate  = 0.03,
        critDmg   = 1.5,

        -- 技能
        skills    = {},
        -- Buff/Debuff
        buffs     = {},
        -- 掉落
        exp       = tmpl.expBase + tmpl.expGrow * lvFactor,
        drops     = tmpl.drops,
        copperDrop = tmpl.copperDrop,

        -- 战斗状态
        alive     = true,
        defending = false,
    }

    -- 满血满蓝
    unit.hp = unit.maxHp
    unit.mp = unit.maxMp

    -- 加载技能：兼容字符串、单元素表、带覆盖字段表三种格式
    for _, skillRef in ipairs(tmpl.skills or {}) do
        local skillId, overrides = NormalizeSkillRef(skillRef)
        local skill = skillId and M.MonsterSkills[skillId] or nil
        if skill then
            local battleSkill = CopyTable(skill)
            battleSkill.id = skillId
            battleSkill.name = (overrides and overrides.name) or battleSkill.name
            battleSkill.type = (overrides and overrides.type) or battleSkill.type
            battleSkill.power = (overrides and overrides.power) or battleSkill.power or 1.0
            battleSkill.mpCost = (overrides and overrides.mpCost) or battleSkill.mpCost or 0
            battleSkill.target = NormalizeTarget((overrides and overrides.target) or battleSkill.target)
            battleSkill.element = (overrides and overrides.element) or battleSkill.element or tmpl.element
            battleSkill.cooldown = (overrides and overrides.cooldown) or battleSkill.cooldown or 0
            battleSkill.currentCooldown = 0
            battleSkill.level = (overrides and overrides.level) or battleSkill.level or level
            battleSkill.aiWeight = (overrides and overrides.aiWeight) or battleSkill.aiWeight or 1
            if overrides and overrides.effect then battleSkill.effect = CopyTable(overrides.effect) end
            table.insert(unit.skills, battleSkill)
        else
            print("[MonsterData] WARN: Unknown monster skill " .. tostring(skillId) .. " for " .. tostring(monsterId))
        end
    end

    return unit
end

-- ============================================================================
-- 根据地图怪物配置随机生成一组怪物
-- ============================================================================
function M.GenerateEncounter(mapMonsters, playerLevel)
    if not mapMonsters or #mapMonsters == 0 then
        return {}
    end

    -- 随机1-3只怪物
    local count = math.random(1, 3)
    local enemies = {}

    for i = 1, count do
        -- 按概率选怪物
        local roll = math.random()
        local cumulative = 0
        local selected = mapMonsters[1]

        for _, mob in ipairs(mapMonsters) do
            cumulative = cumulative + mob.rate
            if roll <= cumulative then
                selected = mob
                break
            end
        end

        -- 在等级范围内随机
        local minLv = math.max(1, selected.level[1])
        local maxLv = math.min(selected.level[2], playerLevel + 3)
        if maxLv < minLv then maxLv = minLv end
        local mobLevel = math.random(minLv, maxLv)

        local unit = M.CreateMonster(selected.id, mobLevel)
        if unit then
            -- 地图配置可复用模板但覆盖显示名/五行/经验（如五神山、仙界地图）
            if selected.name then unit.name = selected.name end
            if selected.element then unit.element = selected.element end
            if selected.exp then unit.exp = selected.exp end
            table.insert(enemies, unit)
        end
    end

    return enemies
end

return M

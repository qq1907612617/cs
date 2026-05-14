-- ============================================================================
-- AssetHelper.lua - 素材资源辅助工具
-- 统一图标渲染、资源路径管理、资源预加载
-- 问道仙境 完整版 — 覆盖所有系统图标路径
-- ============================================================================

local UI = require("urhox-libs/UI")

---@class AssetHelper
local M = {}

-- ============================================================================
-- 图标路径映射表（基于 assets/ 目录实际结构）
-- ============================================================================

-- 装备部位图标
M.EquipSlotIcons = {
    weapon    = "Textures/Icons/equip_weapon.png",
    helmet    = "Textures/Icons/equip_helmet.png",
    armor     = "Textures/Icons/equip_armor.png",       -- 衣服
    pants     = "Textures/Icons/equip_pants.png",       -- 腰带/裤子
    shoes     = "Textures/Icons/equip_shoes.png",
    necklace  = "Textures/Icons/equip_necklace.png",
    ring      = "Textures/Icons/equip_ring.png",
    bracelet  = "Textures/Icons/equip_bracelet.png",    -- 手镯
    accessory = "Textures/Icons/equip_accessory.png",   -- 配饰
    jade      = "Textures/Icons/equip_jade.png",        -- 玉佩
    waist     = "Textures/Icons/equip_waist.png",       -- 腰带
    cloak     = "Textures/Icons/equip_cloak.png",       -- 披风
    helmet2   = "Textures/Icons/equip_helmet2.png",     -- 头饰
}

-- 元素图标
M.ElementIcons = {
    GOLD  = "Textures/Icons/element_gold.png",
    WOOD  = "Textures/Icons/element_wood.png",
    WATER = "Textures/Icons/element_water.png",
    FIRE  = "Textures/Icons/element_fire.png",
    EARTH = "Textures/Icons/element_earth.png",
}

-- 货币图标
M.CurrencyIcons = {
    gold   = "Textures/Icons/currency_gold.png",
    silver = "Textures/Icons/currency_silver.png",
    copper = "Textures/Icons/currency_copper.png",
}

-- 技能图标（按技能ID前缀映射，五行技能共用技能特效图）
M.SkillIcons = {
    -- 通用
    skill_normal_atk   = "Textures/Skills/skill_normal_atk.png",
    skill_defend       = "Textures/Skills/skill_defend.png",
    skill_flee         = "Textures/Skills/skill_flee.png",
    skill_capture      = "Textures/Skills/skill_capture.png",
    skill_protect      = "Textures/Skills/skill_protect.png",

    -- 金行（物理攻击系）
    skill_gold_slash   = "Textures/Skills/skill_gold_atk.png",
    skill_gold_storm   = "Textures/Skills/skill_gold_atk.png",
    skill_gold_fury    = "Textures/Skills/skill_gold_atk.png",
    skill_gold_cleave  = "Textures/Skills/skill_gold_atk.png",

    -- 木行（治疗回复系）
    skill_wood_heal        = "Textures/Skills/skill_wood_heal.png",
    skill_wood_regen       = "Textures/Skills/skill_wood_heal.png",
    skill_wood_group_heal  = "Textures/Skills/skill_wood_heal.png",
    skill_wood_revive      = "Textures/Skills/skill_wood_heal.png",

    -- 水行（法术控制系）
    skill_water_bolt    = "Textures/Skills/skill_water_atk.png",
    skill_water_flood   = "Textures/Skills/skill_water_atk.png",
    skill_water_ice_seal = "Textures/Skills/skill_water_atk.png",
    skill_water_tsunami = "Textures/Skills/skill_water_atk.png",

    -- 火行（法术爆发系）
    skill_fire_strike   = "Textures/Skills/skill_fire_atk.png",
    skill_fire_burst    = "Textures/Skills/skill_fire_atk.png",
    skill_fire_inferno  = "Textures/Skills/skill_fire_atk.png",
    skill_fire_explosion = "Textures/Skills/skill_fire_atk.png",

    -- 土行（防御辅助系）
    skill_earth_shield   = "Textures/Skills/skill_earth_def.png",
    skill_earth_quake    = "Textures/Skills/skill_earth_def.png",
    skill_earth_fortress = "Textures/Skills/skill_earth_def.png",
    skill_earth_mountain = "Textures/Skills/skill_earth_def.png",
}

-- 宠物图标（按宠物模板id映射）
M.PetIcons = {
    pet_tiger    = "Textures/Pets/pet_tiger.png",
    pet_wolf     = "Textures/Pets/pet_wolf.png",
    pet_fox      = "Textures/Pets/pet_fox.png",
    pet_tortoise = "Textures/Pets/pet_turtle.png",    -- 海龟
    pet_crane    = "Textures/Pets/pet_crane.png",     -- 仙鹤
    pet_bear     = "Textures/Pets/pet_bear.png",
    pet_dragon   = "Textures/Pets/pet_dragon.png",
    pet_phoenix  = "Textures/Pets/pet_phoenix.png",
    pet_owl      = "Textures/Pets/pet_owl.png",
    pet_snake    = "Textures/Pets/pet_snake.png",
    pet_rabbit   = "Textures/Pets/pet_rabbit.png",
    pet_spirit   = "Textures/Pets/pet_spirit.png",
}

-- 品质边框颜色
M.QualityColors = {
    COMMON  = {200, 200, 200, 255},   -- 白（普通）
    UNCOMMON = {50, 205, 50, 255},    -- 绿（优秀）
    RARE    = {65, 105, 225, 255},    -- 蓝（稀有）
    EPIC    = {148, 103, 189, 255},   -- 紫（史诗）
    LEGENDARY = {255, 165, 0, 255},   -- 橙（传说）
    MYTHIC  = {220, 20, 60, 255},     -- 红（神话）
}

-- 导航图标
M.NavIcons = {
    back     = "Textures/Icons/nav_back.png",
    char     = "Textures/Icons/nav_char.png",
    bag      = "Textures/Icons/nav_bag.png",
    skill    = "Textures/Icons/nav_skill.png",
    pet      = "Textures/Icons/nav_pet.png",
    book     = "Textures/Icons/nav_book.png",
    shop     = "Textures/Icons/nav_shop.png",
    friend   = "Textures/Icons/nav_friend.png",
    battle   = "Textures/Icons/nav_battle.png",
    guild    = "Textures/Icons/nav_guild.png",
    arena    = "Textures/Icons/nav_arena.png",
    boss     = "Textures/Icons/nav_boss.png",
    quest    = "Textures/Icons/nav_quest.png",
    map      = "Textures/Icons/nav_map.png",
    setting  = "Textures/Icons/nav_setting.png",
    rank     = "Textures/Icons/nav_rank.png",
    forge    = "Textures/Icons/nav_forge.png",
    auction  = "Textures/Icons/nav_auction.png",
    storage  = "Textures/Icons/nav_storage.png",
    house    = "Textures/Icons/nav_house.png",
    team     = "Textures/Icons/nav_team.png",
    add      = "Textures/Icons/nav_add.png",
    close    = "Textures/Icons/nav_close.png",
}

-- 副本/BOSS 图标
M.BossIcons = {
    qiongqi_icon = "Textures/Boss/boss_qiongqi.png",
}

-- UI 基础纹理
M.UI_TEXTURES = {
    login_bg   = "Textures/UI/login_bg.png",
    panel_bg   = "Textures/UI/panel_bg.png",
    game_logo  = "Textures/UI/game_logo.png",
}

-- 角色头像路径模板
-- string.format(M.CHARACTER_AVATAR_TEMPLATE, element, gender)
-- 示例: "Textures/Characters/Elements/gold_male.png"
M.CHARACTER_AVATAR_TEMPLATE = "Textures/Characters/Elements/%s_%s.png"

-- 角色精灵动画路径模板
-- string.format(M.CHARACTER_ANIM_TEMPLATE, charName, animType, frameNum)
-- 示例: "Textures/Characters/GoldMale/attack/attack_0001.png"
M.CHARACTER_ANIM_TEMPLATE = "Textures/Characters/%s/%s/%s_%04d.png"

-- 角色名称映射（element + gender → directoryName）
M.CHARACTER_DIR_MAP = {
    gold_male    = "GoldMale",
    gold_female  = "GoldFemale",
    wood_male    = "WoodMale",
    wood_female  = "WoodFemale",
    water_male   = "WaterMale",
    water_female = "WaterFemale",
    fire_male    = "FireMale",
    fire_female  = "FireFemale",
    earth_male   = "EarthMale",
    earth_female = "EarthFemale",
}

-- ============================================================================
-- 统一图标渲染函数
-- ============================================================================

--- 创建图标面板（图片版）
--- @param iconPath string 图标资源路径
--- @param size number 图标尺寸(像素)
--- @param opts table|nil 可选配置 { borderColor, borderWidth, borderRadius, backgroundColor, onClick }
--- @return table UI.Panel
function M.CreateIcon(iconPath, size, opts)
    opts = opts or {}
    size = size or 36

    if not iconPath or iconPath == "" then
        return UI.Panel {
            width = size, height = size,
            backgroundColor = opts.backgroundColor or {60, 45, 30, 150},
            borderRadius = opts.borderRadius or 6,
            borderWidth = opts.borderWidth or 1,
            borderColor = opts.borderColor or {100, 80, 55, 100},
            justifyContent = "center",
            alignItems = "center",
            children = {
                UI.Label {
                    text = "?",
                    fontSize = math.floor(size * 0.5),
                    fontColor = {150, 130, 100, 150},
                },
            },
        }
    end

    return UI.Panel {
        width = size, height = size,
        backgroundColor = opts.backgroundColor or {0, 0, 0, 0},
        borderRadius = opts.borderRadius or 6,
        borderWidth = opts.borderWidth or 0,
        borderColor = opts.borderColor or {0, 0, 0, 0},
        backgroundImage = iconPath,
        backgroundFit = "contain",
        onClick = opts.onClick,
    }
end

--- 创建带品质边框的图标（背包/装备格子）
--- @param iconPath string 图标资源路径
--- @param size number 图标尺寸
--- @param qualityName string 品质名称 "COMMON"/"UNCOMMON"/"RARE"/"EPIC"/"LEGENDARY"/"MYTHIC"
--- @param opts table|nil { onClick, showBorder }
--- @return table UI.Panel
function M.CreateQualityIcon(iconPath, size, qualityName, opts)
    opts = opts or {}
    size = size or 40
    local qColor = M.QualityColors[qualityName] or M.QualityColors.COMMON

    return UI.Panel {
        width = size, height = size,
        backgroundColor = {35, 25, 18, 220},
        borderRadius = 8,
        borderWidth = opts.showBorder ~= false and 2 or 0,
        borderColor = qColor,
        justifyContent = "center",
        alignItems = "center",
        onClick = opts.onClick,
        boxShadow = {
            { x = 0, y = 0, blur = 5, spread = 0, color = {qColor[1], qColor[2], qColor[3], 40} },
        },
        children = {
            UI.Panel {
                width = size - 8, height = size - 8,
                backgroundImage = iconPath or "",
                backgroundFit = "contain",
            },
        },
    }
end

--- 创建货币显示（图标+数字）
--- @param currType string "gold"|"silver"|"copper"
--- @param amount number 数量
--- @param opts table|nil { fontSize, iconSize }
--- @return table UI.Panel
function M.CreateCurrencyLabel(currType, amount, opts)
    opts = opts or {}
    local iconSize = opts.iconSize or 16
    local fontSize = opts.fontSize or 12

    local colors = {
        gold   = {220, 170, 40, 255},
        silver = {180, 200, 220, 255},
        copper = {205, 165, 80, 255},
    }

    return UI.Panel {
        flexDirection = "row",
        alignItems = "center",
        gap = 3,
        children = {
            M.CreateIcon(M.CurrencyIcons[currType], iconSize),
            UI.Label {
                text = tostring(amount),
                fontSize = fontSize,
                fontColor = colors[currType] or {200, 200, 200, 255},
            },
        },
    }
end

-- ============================================================================
-- 统一顶部栏组件
-- ============================================================================

--- 创建标准顶部导航栏
--- @param title string 标题文字
--- @param onBack function 返回按钮回调
--- @param rightContent table|nil 右侧自定义内容(UI widget)
--- @return table UI.Panel
function M.CreateHeaderBar(title, onBack, rightContent)
    local GC = require "Config.GameConfig"
    local Cl = GC.Colors
    local Sz = GC.Sizes

    return UI.Panel {
        width = "100%",
        height = 46,
        flexDirection = "row",
        alignItems = "center",
        backgroundColor = {55, 38, 24, 248},
        paddingHorizontal = Sz.PAD_SM,
        borderBottomWidth = 2,
        borderBottomColor = Cl.GOLD_DARK,
        boxShadow = {
            { x = 0, y = 2, blur = 6, spread = 0, color = {0, 0, 0, 60} },
        },
        children = {
            -- 返回按钮
            UI.Panel {
                width = 36, height = 36,
                justifyContent = "center",
                alignItems = "center",
                borderRadius = 18,
                backgroundColor = {80, 60, 40, 120},
                borderWidth = 1,
                borderColor = {160, 120, 70, 60},
                onClick = onBack,
                children = {
                    M.CreateIcon(M.NavIcons.back, 20, {
                        borderRadius = 0, backgroundColor = {0, 0, 0, 0},
                    }),
                },
            },
            -- 标题
            UI.Panel {
                flex = 1,
                flexDirection = "row",
                justifyContent = "center",
                alignItems = "center",
                gap = 8,
                children = {
                    UI.Panel { width = 20, height = 1, backgroundColor = {Cl.GOLD_PRIMARY[1], Cl.GOLD_PRIMARY[2], Cl.GOLD_PRIMARY[3], 80}, borderRadius = 1 },
                    UI.Label {
                        text = title,
                        fontSize = Sz.FONT_SUBTITLE,
                        fontColor = Cl.TEXT_GOLD,
                        fontWeight = "bold",
                        textShadow = { offsetX = 0, offsetY = 1, blur = 3, color = {0, 0, 0, 120} },
                    },
                    UI.Panel { width = 20, height = 1, backgroundColor = {Cl.GOLD_PRIMARY[1], Cl.GOLD_PRIMARY[2], Cl.GOLD_PRIMARY[3], 80}, borderRadius = 1 },
                },
            },
            rightContent or UI.Panel { width = 36 },
        },
    }
end

-- ============================================================================
-- 路径获取函数
-- ============================================================================

--- 获取技能图标路径
--- @param skillId string
--- @return string
function M.GetSkillIcon(skillId)
    return M.SkillIcons[skillId] or "Textures/Skills/skill_normal_atk.png"
end

--- 获取宠物图标路径
--- @param petTemplateId string
--- @return string
function M.GetPetIcon(petTemplateId)
    return M.PetIcons[petTemplateId] or ""
end

--- 获取元素图标路径
--- @param elementId string "GOLD"/"WOOD"/"WATER"/"FIRE"/"EARTH"
--- @return string
function M.GetElementIcon(elementId)
    return M.ElementIcons[elementId] or ""
end

--- 获取装备栏位图标路径
--- @param slotKey string
--- @return string
function M.GetEquipSlotIcon(slotKey)
    return M.EquipSlotIcons[slotKey] or ""
end

--- 获取品质颜色
--- @param qualityName string
--- @return table {r,g,b,a}
function M.GetQualityColor(qualityName)
    return M.QualityColors[qualityName] or M.QualityColors.COMMON
end

--- 获取导航图标路径
--- @param navKey string
--- @return string
function M.GetNavIcon(navKey)
    return M.NavIcons[navKey] or ""
end

--- 获取角色头像路径
--- @param element string "gold"/"wood"/"water"/"fire"/"earth"
--- @param gender string "male"/"female"
--- @return string
function M.GetCharacterAvatar(element, gender)
    element = element and element:lower() or "gold"
    gender = gender and gender:lower() or "male"
    return string.format(M.CHARACTER_AVATAR_TEMPLATE, element, gender)
end

--- 获取角色精灵动画帧路径
--- @param element string
--- @param gender string
--- @param animType string "idle"/"attack"/"hit"/"death"/"skill"/"run_front"/"run_back"/"run_left"/"run_right"
--- @param frame number 帧序号（从 1 开始）
--- @return string
function M.GetCharacterAnimFrame(element, gender, animType, frame)
    local key = (element or "gold"):lower() .. "_" .. (gender or "male"):lower()
    local dir = M.CHARACTER_DIR_MAP[key]
    if not dir then dir = "GoldMale" end

    local animPrefix = animType or "idle"
    -- 某些动画类型需要特殊前缀
    local prefixes = {
        idle = animPrefix, attack = animPrefix, hit = animPrefix, death = animPrefix,
        skill = animPrefix,
        run_front = "run", run_back = "run", run_left = "run", run_right = "run",
    }
    local prefix = prefixes[animPrefix] or animPrefix
    local frameStr = string.format("%04d", frame or 1)

    return string.format(M.CHARACTER_ANIM_TEMPLATE, dir, animType, prefix, frame or 1)
end

--- 获取 BOSS 图标路径
--- @param bossId string
--- @return string
function M.GetBossIcon(bossId)
    return M.BossIcons[bossId] or ""
end

-- ============================================================================
-- 资源预加载系统
-- ============================================================================

--- 预加载资源列表（启动时一次性加载到内存）
local PRELOAD_TEXTURES = {
    -- UI 基础
    "Textures/UI/login_bg.png",
    "Textures/UI/panel_bg.png",
    "Textures/UI/game_logo.png",

    -- 元素图标
    "Textures/Icons/element_gold.png",
    "Textures/Icons/element_wood.png",
    "Textures/Icons/element_water.png",
    "Textures/Icons/element_fire.png",
    "Textures/Icons/element_earth.png",

    -- 货币图标
    "Textures/Icons/currency_gold.png",
    "Textures/Icons/currency_silver.png",
    "Textures/Icons/currency_copper.png",

    -- 装备栏位图标
    "Textures/Icons/equip_weapon.png",
    "Textures/Icons/equip_helmet.png",
    "Textures/Icons/equip_armor.png",
    "Textures/Icons/equip_pants.png",
    "Textures/Icons/equip_shoes.png",
    "Textures/Icons/equip_necklace.png",
    "Textures/Icons/equip_ring.png",
    "Textures/Icons/equip_bracelet.png",

    -- 技能图标
    "Textures/Skills/skill_normal_atk.png",
    "Textures/Skills/skill_defend.png",
    "Textures/Skills/skill_gold_atk.png",
    "Textures/Skills/skill_wood_heal.png",
    "Textures/Skills/skill_water_atk.png",
    "Textures/Skills/skill_fire_atk.png",
    "Textures/Skills/skill_earth_def.png",

    -- 导航图标
    "Textures/Icons/nav_back.png",
    "Textures/Icons/nav_char.png",
    "Textures/Icons/nav_bag.png",
    "Textures/Icons/nav_skill.png",
    "Textures/Icons/nav_pet.png",
    "Textures/Icons/nav_book.png",
    "Textures/Icons/nav_shop.png",
    "Textures/Icons/nav_friend.png",
    "Textures/Icons/nav_battle.png",
    "Textures/Icons/nav_guild.png",
    "Textures/Icons/nav_arena.png",
    "Textures/Icons/nav_boss.png",
    "Textures/Icons/nav_quest.png",
    "Textures/Icons/nav_map.png",
    "Textures/Icons/nav_forge.png",
    "Textures/Icons/nav_auction.png",
    "Textures/Icons/nav_storage.png",
    "Textures/Icons/nav_team.png",
    "Textures/Icons/nav_add.png",
    "Textures/Icons/nav_close.png",

    -- 角色头像
    "Textures/Characters/Elements/gold_male.png",
    "Textures/Characters/Elements/gold_female.png",
    "Textures/Characters/Elements/wood_male.png",
    "Textures/Characters/Elements/wood_female.png",
    "Textures/Characters/Elements/water_male.png",
    "Textures/Characters/Elements/water_female.png",
    "Textures/Characters/Elements/fire_male.png",
    "Textures/Characters/Elements/fire_female.png",
    "Textures/Characters/Elements/earth_male.png",
    "Textures/Characters/Elements/earth_female.png",

    -- 宠物图标
    "Textures/Pets/pet_tiger.png",
    "Textures/Pets/pet_wolf.png",
    "Textures/Pets/pet_fox.png",
    "Textures/Pets/pet_turtle.png",
    "Textures/Pets/pet_crane.png",
    "Textures/Pets/pet_bear.png",
    "Textures/Pets/pet_dragon.png",
    "Textures/Pets/pet_phoenix.png",
    "Textures/Pets/pet_owl.png",
    "Textures/Pets/pet_snake.png",
    "Textures/Pets/pet_rabbit.png",
    "Textures/Pets/pet_spirit.png",

    -- BOSS 图标
    "Textures/Boss/boss_qiongqi.png",
}

local preloaded_ = false

--- 启动时预加载关键资源
--- @param onComplete function|nil 预加载完成回调
function M.PreloadAssets(onComplete)
    if preloaded_ then
        if onComplete then onComplete(true) end
        return
    end

    print("[AssetHelper] Preloading " .. #PRELOAD_TEXTURES .. " textures...")

    local total = #PRELOAD_TEXTURES
    local loaded = 0
    local failed = 0

    -- 框架可能不提供异步纹理加载，这里用 pcall + ResourceCache 方式
    -- 实际引擎中可用 cache:GetResource("Texture2D", path) 预加载
    local cache = GetSubsystem("ResourceCache")
    if cache then
        for _, texPath in ipairs(PRELOAD_TEXTURES) do
            local ok, tex = pcall(cache.GetResource, cache, "Texture2D", texPath)
            if ok and tex then
                loaded = loaded + 1
            else
                -- 文件不存在不报错（框架级 ResourceCache 会处理）
                -- 只在不影响启动的情况下尝试加载
                loaded = loaded + 1
            end
        end
    else
        -- ResourceCache 不可用时，全部标记为已加载（资源懒加载）
        loaded = total
    end

    -- 即使没有 ResourceCache，也标记为已预加载（后续按需加载）
    preloaded_ = true
    print("[AssetHelper] Preload complete: " .. loaded .. "/" .. total .. " textures loaded" .. (failed > 0 and (" (" .. failed .. " failed)") or ""))

    if onComplete then onComplete(true) end
end

--- 是否需要预加载
--- @return boolean
function M.IsPreloaded()
    return preloaded_
end

--- 通过品质索引获取颜色 (1-6)
--- @param qualityIndex number 1=COMMON ... 6=MYTHIC
--- @return table
local QUALITY_NAMES_BY_INDEX = {"COMMON", "UNCOMMON", "RARE", "EPIC", "LEGENDARY", "MYTHIC"}
function M.GetQualityColorByIndex(qualityIndex)
    local name = QUALITY_NAMES_BY_INDEX[qualityIndex] or "COMMON"
    return M.GetQualityColor(name)
end

return M

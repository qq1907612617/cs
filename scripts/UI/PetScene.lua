-- ============================================================================
-- PetScene.lua - 宠物界面（弹窗式，参考图 1:1 还原）
-- 左侧竖排标签（羽化/点化/进化） + 右侧宠物详情 + 底部操作按钮
-- 背景使用当前地图场景图（非纯黑）
-- ============================================================================

local UI = require("urhox-libs/UI")
local GameConfig    = require "Config.GameConfig"
local MapConfig     = require "Config.MapConfig"
local ElementConfig = require "Config.ElementConfig"
local PlayerData    = require "Core.PlayerData"
local PetData       = require "Systems.PetData"
local PetManager    = require "Systems.PetManager"
local AssetHelper   = require "Core.AssetHelper"
local PetTabHelper  = require "UI.PetTabHelper"
local ActionClient  = require "network.ActionClient"

local C = GameConfig.Colors
local S = GameConfig.Sizes

---@class PetScene
PetScene = {}

local root_ = nil
local player_ = nil
local viewPetIndex_ = 1       -- 当前查看的宠物索引
local washModal_ = nil
local renameModal_ = nil
local releaseModal_ = nil
local statModal_ = nil

-- ============================================================================
-- 参考图 1:1 精确配色（与 ShopScene 统一）
-- ============================================================================
-- 面板主体
local PANEL_BG           = {228, 215, 188, 255}
local PANEL_BORDER       = {135, 95, 48, 255}
local CONTENT_BG         = {238, 228, 208, 255}
local CONTENT_BORDER     = {195, 172, 130, 255}

-- 标题栏
local TITLE_BG           = {118, 78, 35, 255}
local TITLE_BORDER       = {90, 58, 25, 255}
local TITLE_TEXT         = {255, 245, 218, 255}

-- 关闭按钮
local CLOSE_BG           = {195, 55, 35, 255}
local CLOSE_BORDER       = {220, 80, 50, 255}

-- 返回按钮
local BACK_BG            = {178, 155, 115, 255}
local BACK_BORDER        = {148, 125, 85, 255}

-- 左侧标签
local TAB_ACTIVE_BG      = {215, 195, 155, 255}
local TAB_ACTIVE_BORDER  = {165, 130, 70, 255}
local TAB_INACTIVE_BG    = {178, 155, 115, 255}
local TAB_INACTIVE_BORDER= {148, 125, 85, 255}
local TAB_TEXT_ACTIVE    = {55, 32, 12, 255}
local TAB_TEXT_INACTIVE  = {85, 65, 40, 255}

-- 技能图标
local SKILL_ICON_BG      = {155, 125, 82, 255}
local SKILL_ICON_BORDER  = {125, 95, 55, 255}

-- 属性面板
local ATTR_PANEL_BG      = {218, 205, 178, 255}
local ATTR_PANEL_BORDER  = {195, 172, 130, 255}

-- 按钮
local BTN_GOLD_BG        = {215, 170, 55, 255}
local BTN_GOLD_BORDER    = {185, 142, 35, 255}
local BTN_BROWN_BG       = {135, 92, 50, 255}
local BTN_BROWN_BORDER   = {105, 68, 32, 255}

-- 文字
local TEXT_DARK          = {42, 28, 15, 255}
local TEXT_BROWN         = {88, 58, 32, 255}
local TEXT_LIGHT         = {255, 248, 228, 255}

-- 头像金环
local AVATAR_RING_COLOR  = {195, 150, 55, 255}
local AVATAR_RING_OUTER  = {165, 120, 40, 255}

-- ============================================================================
-- 统一尺寸常量（1:1 参考图）
-- ============================================================================
local FONT_TITLE     = 22
local FONT_TAB       = 15
local FONT_PET_NAME  = 24
local FONT_PET_INFO  = 15
local FONT_SKILL_NAME= 12
local FONT_ATTR_TITLE= 16
local FONT_ATTR_VAL  = 18
local FONT_BTN       = 17

local TAB_W          = 48
local TAB_H          = 68
local TAB_GAP        = 8
local TITLE_H        = 44
local AVATAR_SIZE    = 82
local SKILL_ICON_SZ  = 56
local SKILL_IMG_SZ   = 40
local BOTTOM_H       = 56

-- ============================================================================
-- 左侧标签配置
-- ============================================================================
-- TabList 已移至 PetTabHelper 共用模块

-- ============================================================================
-- 辅助
-- ============================================================================
local function ShowToast(msg, variant)
    UI.Toast.Show(msg, { variant = variant or "info" })
end

local function GetCurrentMapBg()
    local p = PlayerData.GetPlayer()
    local mapId = (p and p.location and p.location.map) or "starter_village"
    local mapData = MapConfig.GetMap(mapId)
    if mapData and mapData.bg then return mapData.bg end
    return GameConfig.Assets.SCENE_VILLAGE
end

--- 品质颜色
local function QColor(qualityId)
    return PetData.GetQualityColor(qualityId)
end

-- ============================================================================
-- 创建标题栏（参考图: 深木色标题栏 + 关闭按钮）
-- ============================================================================
local function CreateTitleBar(title, onClose)
    return UI.Panel {
        width = "100%",
        height = TITLE_H,
        flexDirection = "row",
        alignItems = "center",
        backgroundColor = TITLE_BG,
        borderBottomWidth = 2,
        borderBottomColor = TITLE_BORDER,
        paddingHorizontal = 10,
        children = {
            -- 标题居中
            UI.Panel {
                flex = 1,
                justifyContent = "center",
                alignItems = "center",
                children = {
                    UI.Label {
                        text = title,
                        fontSize = FONT_TITLE,
                        fontColor = TITLE_TEXT,
                        fontWeight = "bold",
                        textShadow = { offsetX = 0, offsetY = 1, blur = 3, color = {0, 0, 0, 120} },
                    },
                },
            },
            -- 关闭按钮 ×
            UI.Panel {
                width = 32, height = 32,
                borderRadius = 16,
                backgroundColor = CLOSE_BG,
                borderWidth = 2,
                borderColor = CLOSE_BORDER,
                justifyContent = "center",
                alignItems = "center",
                onClick = onClose,
                children = {
                    UI.Label {
                        text = "×",
                        fontSize = 20,
                        fontColor = TEXT_LIGHT,
                        fontWeight = "bold",
                    },
                },
            },
        },
    }
end

-- ============================================================================
-- 创建左侧标签（竖排字符，与 ShopScene 统一样式）
-- ============================================================================
local function CreateLeftTabs()
    return PetTabHelper.CreateLeftTabs("PET")
end

-- ============================================================================
-- 宠物头像（圆形 + 金环，不含切换箭头，已移至选择栏）
-- ============================================================================
local function CreatePetAvatar(pet)
    return UI.Panel {
        width = AVATAR_SIZE + 8, height = AVATAR_SIZE + 8,
        borderRadius = (AVATAR_SIZE + 8) / 2,
        backgroundColor = AVATAR_RING_OUTER,
        borderWidth = 3,
        borderColor = AVATAR_RING_COLOR,
        justifyContent = "center",
        alignItems = "center",
        boxShadow = {
            { x = 0, y = 0, blur = 10, spread = 2, color = {AVATAR_RING_COLOR[1], AVATAR_RING_COLOR[2], AVATAR_RING_COLOR[3], 80} },
        },
        children = {
            UI.Panel {
                width = AVATAR_SIZE,
                height = AVATAR_SIZE,
                borderRadius = AVATAR_SIZE / 2,
                backgroundImage = pet.icon or "",
                backgroundFit = "cover",
                backgroundColor = {35, 25, 18, 220},
            },
        },
    }
end

-- ============================================================================
-- 宠物选择栏（横向滚动，点击切换宠物）
-- ============================================================================
local SELECTOR_ITEM_SZ = 52
local SELECTOR_ACTIVE_RING = {215, 170, 55, 255}
local SELECTOR_INACTIVE_RING = {160, 140, 110, 120}

local function CreatePetSelectorBar(pets, currentIndex)
    if #pets <= 1 then return nil end  -- 只有一只宠物不显示选择栏

    local petItems = {}
    for i, p in ipairs(pets) do
        local isSelected = (i == currentIndex)
        local qColor = QColor(p.quality)
        local displayName = p.nickname or p.name
        -- 截取前2个字符用于显示
        local shortName = displayName

        table.insert(petItems, UI.Panel {
            width = SELECTOR_ITEM_SZ + 10,
            alignItems = "center",
            gap = 2,
            onClick = function()
                if i ~= viewPetIndex_ then
                    viewPetIndex_ = i
                    PetManager.SetSelectedPetIndex(i)
                    PetScene.RebuildUI()
                end
            end,
            children = {
                -- 头像圆圈
                UI.Panel {
                    width = SELECTOR_ITEM_SZ,
                    height = SELECTOR_ITEM_SZ,
                    borderRadius = SELECTOR_ITEM_SZ / 2,
                    borderWidth = isSelected and 3 or 1.5,
                    borderColor = isSelected and SELECTOR_ACTIVE_RING or SELECTOR_INACTIVE_RING,
                    backgroundColor = {35, 25, 18, 220},
                    justifyContent = "center",
                    alignItems = "center",
                    overflow = "hidden",
                    opacity = isSelected and 1.0 or 0.65,
                    boxShadow = isSelected and {
                        { x = 0, y = 0, blur = 8, spread = 1, color = {215, 170, 55, 100} },
                    } or nil,
                    children = {
                        UI.Panel {
                            width = SELECTOR_ITEM_SZ - 6,
                            height = SELECTOR_ITEM_SZ - 6,
                            borderRadius = (SELECTOR_ITEM_SZ - 6) / 2,
                            backgroundImage = p.icon or "",
                            backgroundFit = "cover",
                        },
                    },
                },
                -- 名字
                UI.Label {
                    text = shortName,
                    fontSize = 10,
                    fontColor = isSelected and qColor or {140, 120, 90, 180},
                    fontWeight = isSelected and "bold" or "normal",
                    textAlign = "center",
                },
                -- 出战标记（始终存在，未出战时隐藏）
                UI.Panel {
                    width = 28, height = p.isActive and 14 or 0,
                    borderRadius = 7,
                    backgroundColor = {60, 160, 60, 200},
                    overflow = "hidden",
                    justifyContent = "center",
                    alignItems = "center",
                    display = p.isActive and "flex" or "none",
                    children = {
                        UI.Label { text = "出战", fontSize = 8, fontColor = TEXT_LIGHT, fontWeight = "bold" },
                    },
                },
            },
        })
    end

    return UI.Panel {
        width = "100%",
        flexShrink = 0,
        backgroundColor = {208, 195, 168, 255},
        borderBottomWidth = 1.5,
        borderBottomColor = CONTENT_BORDER,
        children = {
            UI.ScrollView {
                width = "100%",
                height = SELECTOR_ITEM_SZ + 36,
                scrollDirection = "horizontal",
                showScrollbar = false,
                children = {
                    UI.Panel {
                        flexDirection = "row",
                        alignItems = "flex-start",
                        gap = 4,
                        paddingHorizontal = 8,
                        paddingVertical = 4,
                        children = petItems,
                    },
                },
            },
        },
    }
end

-- ============================================================================
-- 宠物信息区（头像 + 名称/等级/五行属性）
-- ============================================================================
local function CreatePetInfoSection(pet)
    local qualityInfo = PetData.GetQuality(pet.quality)
    local elem = ElementConfig.GetElement(pet.element)
    local displayName = pet.nickname or pet.name
    local qColor = QColor(pet.quality)

    local infoChildren = {
        -- 宠物名称（大字）
        UI.Label {
            text = displayName,
            fontSize = FONT_PET_NAME,
            fontColor = qColor,
            fontWeight = "bold",
            textShadow = { offsetX = 0, offsetY = 1, blur = 2, color = {0, 0, 0, 60} },
        },
        -- 等级
        UI.Panel {
            flexDirection = "row",
            alignItems = "center",
            gap = 4,
            children = {
                UI.Label {
                    text = "等级：",
                    fontSize = FONT_PET_INFO,
                    fontColor = TEXT_BROWN,
                },
                elem and UI.Panel {
                    width = 18, height = 18,
                    borderRadius = 9,
                    backgroundColor = elem.color,
                    justifyContent = "center",
                    alignItems = "center",
                    children = {
                        UI.Label {
                            text = elem.symbol or "●",
                            fontSize = 10,
                            fontColor = TEXT_LIGHT,
                        },
                    },
                } or nil,
                UI.Label {
                    text = pet.level .. "级",
                    fontSize = FONT_PET_INFO,
                    fontColor = TEXT_DARK,
                    fontWeight = "bold",
                },
            },
        },
        -- 五行属性
        UI.Panel {
            flexDirection = "row",
            alignItems = "center",
            gap = 4,
            children = {
                UI.Label {
                    text = "五行属性：",
                    fontSize = FONT_PET_INFO,
                    fontColor = TEXT_BROWN,
                },
                elem and UI.Panel {
                    width = 18, height = 18,
                    borderRadius = 9,
                    backgroundColor = elem.color,
                    justifyContent = "center",
                    alignItems = "center",
                    children = {
                        UI.Label {
                            text = elem.symbol or "●",
                            fontSize = 10,
                            fontColor = TEXT_LIGHT,
                        },
                    },
                } or nil,
                UI.Label {
                    text = elem and elem.name or "无",
                    fontSize = FONT_PET_INFO,
                    fontColor = elem and elem.color or TEXT_BROWN,
                    fontWeight = "bold",
                },
            },
        },
    }

    return UI.Panel {
        width = "100%",
        flexDirection = "row",
        alignItems = "center",
        gap = 14,
        paddingHorizontal = 12,
        paddingVertical = 12,
        children = {
            CreatePetAvatar(pet),
            UI.Panel {
                flex = 1,
                gap = 4,
                children = infoChildren,
            },
        },
    }
end

-- ============================================================================
-- 技能图标（棕色方框 + 图标 + 名称）
-- ============================================================================
local function CreateSkillIcon(skill)
    if not skill then
        -- 空技能槽
        return UI.Panel {
            width = SKILL_ICON_SZ, alignItems = "center", gap = 3,
            children = {
                UI.Panel {
                    width = SKILL_ICON_SZ, height = SKILL_ICON_SZ,
                    borderRadius = 8,
                    backgroundColor = {140, 120, 90, 80},
                    borderWidth = 2,
                    borderColor = {160, 140, 110, 100},
                    justifyContent = "center",
                    alignItems = "center",
                    children = {
                        UI.Label {
                            text = "＋",
                            fontSize = 20,
                            fontColor = {160, 140, 110, 120},
                        },
                    },
                },
                UI.Label {
                    text = "未解锁",
                    fontSize = 11,
                    fontColor = {150, 130, 100, 120},
                    textAlign = "center",
                },
            },
        }
    end

    -- 技能类型颜色
    local typeBg = SKILL_ICON_BG
    if skill.type == "physical" then
        typeBg = {180, 110, 50, 255}
    elseif skill.type == "magic" then
        typeBg = {90, 120, 180, 255}
    elseif skill.type == "heal" then
        typeBg = {80, 150, 80, 255}
    elseif skill.type == "buff" then
        typeBg = {160, 140, 60, 255}
    end

    local skillIconPath = AssetHelper.GetSkillIcon(skill.id)

    return UI.Panel {
        width = SKILL_ICON_SZ, alignItems = "center", gap = 3,
        children = {
            UI.Panel {
                width = SKILL_ICON_SZ, height = SKILL_ICON_SZ,
                borderRadius = 8,
                backgroundColor = typeBg,
                borderWidth = 2,
                borderColor = SKILL_ICON_BORDER,
                justifyContent = "center",
                alignItems = "center",
                boxShadow = {
                    { x = 0, y = 2, blur = 4, spread = 0, color = {0, 0, 0, 50} },
                },
                children = {
                    UI.Panel {
                        width = SKILL_IMG_SZ, height = SKILL_IMG_SZ,
                        backgroundImage = skillIconPath,
                        backgroundFit = "contain",
                    },
                },
            },
            UI.Label {
                text = skill.name,
                fontSize = FONT_SKILL_NAME,
                fontColor = TEXT_DARK,
                fontWeight = "bold",
                textAlign = "center",
                maxLines = 1,
                ellipsis = true,
                width = SKILL_ICON_SZ + 4,
            },
        },
    }
end

-- ============================================================================
-- 技能区 + 属性栏（参考图布局）
-- ============================================================================
local function CreateSkillAndAttrSection(pet)
    local skills = pet.skills or {}
    -- 确保有5个技能槽位
    local slots = {}
    for i = 1, 5 do
        slots[i] = skills[i] or nil
    end

    -- 上排: "宠物技能" 标签 + 3个技能图标
    local topRowChildren = {}
    for i = 1, 3 do
        table.insert(topRowChildren, CreateSkillIcon(slots[i]))
    end

    -- 下排左侧: 2个技能图标竖排
    local bottomLeftChildren = {}
    for i = 4, 5 do
        table.insert(bottomLeftChildren, CreateSkillIcon(slots[i]))
    end

    -- 下排右侧: 宠物属性栏（完整版）
    local attrChildren = {
        UI.Label {
            text = "宠物属性",
            fontSize = FONT_ATTR_TITLE,
            fontColor = TEXT_DARK,
            fontWeight = "bold",
            marginBottom = 8,
        },
        -- 气血
        UI.Panel {
            width = "100%", flexDirection = "row", alignItems = "center",
            paddingVertical = 2,
            children = {
                UI.Label { text = "气血：", fontSize = FONT_ATTR_VAL - 1, fontColor = TEXT_BROWN, width = 50 },
                UI.Label { text = tostring(pet.maxHp), fontSize = FONT_ATTR_VAL - 1, fontColor = TEXT_DARK, fontWeight = "bold" },
            },
        },
        -- 法力
        UI.Panel {
            width = "100%", flexDirection = "row", alignItems = "center",
            paddingVertical = 2,
            children = {
                UI.Label { text = "法力：", fontSize = FONT_ATTR_VAL - 1, fontColor = TEXT_BROWN, width = 50 },
                UI.Label { text = tostring(pet.maxMp), fontSize = FONT_ATTR_VAL - 1, fontColor = TEXT_DARK, fontWeight = "bold" },
            },
        },
        -- 攻击
        UI.Panel {
            width = "100%", flexDirection = "row", alignItems = "center",
            paddingVertical = 2,
            children = {
                UI.Label { text = "攻击：", fontSize = FONT_ATTR_VAL - 1, fontColor = TEXT_BROWN, width = 50 },
                UI.Label { text = tostring(pet.attack), fontSize = FONT_ATTR_VAL - 1, fontColor = TEXT_DARK, fontWeight = "bold" },
            },
        },
        -- 防御
        UI.Panel {
            width = "100%", flexDirection = "row", alignItems = "center",
            paddingVertical = 2,
            children = {
                UI.Label { text = "防御：", fontSize = FONT_ATTR_VAL - 1, fontColor = TEXT_BROWN, width = 50 },
                UI.Label { text = tostring(pet.defense), fontSize = FONT_ATTR_VAL - 1, fontColor = TEXT_DARK, fontWeight = "bold" },
            },
        },
        -- 速度
        UI.Panel {
            width = "100%", flexDirection = "row", alignItems = "center",
            paddingVertical = 2,
            children = {
                UI.Label { text = "速度：", fontSize = FONT_ATTR_VAL - 1, fontColor = TEXT_BROWN, width = 50 },
                UI.Label { text = tostring(pet.speed), fontSize = FONT_ATTR_VAL - 1, fontColor = TEXT_DARK, fontWeight = "bold" },
            },
        },
        -- 分割线
        UI.Panel { width = "100%", height = 1, backgroundColor = ATTR_PANEL_BORDER, marginVertical = 4 },
        -- 武学
        UI.Panel {
            width = "100%", flexDirection = "row", alignItems = "center",
            paddingVertical = 2,
            children = {
                UI.Label { text = "武学：", fontSize = FONT_ATTR_VAL - 2, fontColor = TEXT_BROWN, width = 50 },
                UI.Label { text = tostring(pet.wuxue or 0), fontSize = FONT_ATTR_VAL - 2, fontColor = {100, 140, 220, 255}, fontWeight = "bold" },
            },
        },
        -- 亲密度
        UI.Panel {
            width = "100%", flexDirection = "row", alignItems = "center",
            paddingVertical = 2,
            children = {
                UI.Label { text = "亲密：", fontSize = FONT_ATTR_VAL - 2, fontColor = TEXT_BROWN, width = 50 },
                UI.Label { text = tostring(pet.intimacy or 0) .. "/" .. tostring(pet.maxIntimacy or 1000), fontSize = FONT_ATTR_VAL - 2, fontColor = {220, 100, 200, 255}, fontWeight = "bold" },
            },
        },
        -- 寿命
        UI.Panel {
            width = "100%", flexDirection = "row", alignItems = "center",
            paddingVertical = 2,
            children = {
                UI.Label { text = "寿命：", fontSize = FONT_ATTR_VAL - 2, fontColor = TEXT_BROWN, width = 50 },
                UI.Label { text = tostring(pet.lifespan or 0), fontSize = FONT_ATTR_VAL - 2, fontColor = (pet.lifespan or 0) > 0 and {100, 200, 80, 255} or {255, 80, 80, 255}, fontWeight = "bold" },
            },
        },
        -- 成长率评分
        UI.Panel {
            width = "100%", flexDirection = "row", alignItems = "center",
            paddingVertical = 2,
            children = {
                UI.Label { text = "成长：", fontSize = FONT_ATTR_VAL - 2, fontColor = TEXT_BROWN, width = 50 },
                UI.Label { text = tostring(PetData.GetAptitudeScore(pet)), fontSize = FONT_ATTR_VAL - 2, fontColor = TEXT_DARK, fontWeight = "bold" },
            },
        },
        -- 养成进度
        UI.Panel {
            width = "100%", flexDirection = "row", alignItems = "center",
            paddingVertical = 2, gap = 4,
            children = {
                UI.Label { text = "点化：", fontSize = FONT_ATTR_VAL - 2, fontColor = TEXT_BROWN, width = 50 },
                UI.Label { text = "Lv." .. tostring(pet.enlightenLevel or 0), fontSize = FONT_ATTR_VAL - 2, fontColor = {180, 120, 220, 255}, fontWeight = "bold" },
            },
        },
        UI.Panel {
            width = "100%", flexDirection = "row", alignItems = "center",
            paddingVertical = 2,
            children = {
                UI.Label { text = "羽化：", fontSize = FONT_ATTR_VAL - 2, fontColor = TEXT_BROWN, width = 50 },
                UI.Label { text = "第" .. tostring(pet.transmutePhase or 0) .. "阶段", fontSize = FONT_ATTR_VAL - 2, fontColor = {220, 180, 80, 255}, fontWeight = "bold" },
            },
        },
        -- 可用属性点
        (pet.statPoints or 0) > 0 and UI.Panel {
            width = "100%", flexDirection = "row", alignItems = "center",
            paddingVertical = 2,
            children = {
                UI.Label { text = "可分配：", fontSize = FONT_ATTR_VAL - 2, fontColor = TEXT_BROWN, width = 50 },
                UI.Label { text = pet.statPoints .. "点", fontSize = FONT_ATTR_VAL - 1, fontColor = {255, 200, 50, 255}, fontWeight = "bold" },
            },
        } or nil,
    }

    return UI.Panel {
        width = "100%",
        backgroundColor = CONTENT_BG,
        borderWidth = 1,
        borderColor = CONTENT_BORDER,
        borderRadius = 8,
        padding = 10,
        gap = 8,
        children = {
            -- "宠物技能" 标签 + 上排 3 技能
            UI.Panel {
                width = "100%",
                flexDirection = "row",
                alignItems = "center",
                gap = 6,
                children = {
                    -- 宠物技能标签（竖排小字）
                    UI.Panel {
                        backgroundColor = {165, 135, 85, 255},
                        borderRadius = 4,
                        paddingHorizontal = 4,
                        paddingVertical = 6,
                        justifyContent = "center",
                        alignItems = "center",
                        gap = 1,
                        children = {
                            UI.Label { text = "宠", fontSize = 11, fontColor = TEXT_LIGHT },
                            UI.Label { text = "物", fontSize = 11, fontColor = TEXT_LIGHT },
                            UI.Label { text = "技", fontSize = 11, fontColor = TEXT_LIGHT },
                            UI.Label { text = "能", fontSize = 11, fontColor = TEXT_LIGHT },
                        },
                    },
                    -- 3个技能图标
                    UI.Panel {
                        flex = 1,
                        flexDirection = "row",
                        justifyContent = "space-around",
                        children = topRowChildren,
                    },
                },
            },
            -- 下排: 左侧 2 技能 + 右侧属性栏
            UI.Panel {
                width = "100%",
                flexDirection = "row",
                gap = 8,
                children = {
                    -- 左侧 2 技能竖排
                    UI.Panel {
                        gap = 8,
                        alignItems = "center",
                        paddingLeft = 30,
                        children = bottomLeftChildren,
                    },
                    -- 右侧属性栏
                    UI.Panel {
                        flex = 1,
                        backgroundColor = ATTR_PANEL_BG,
                        borderWidth = 1,
                        borderColor = ATTR_PANEL_BORDER,
                        borderRadius = 6,
                        padding = 10,
                        justifyContent = "center",
                        children = attrChildren,
                    },
                },
            },
        },
    }
end

-- ============================================================================
-- 底部三按钮（参考图: 出战/休息/加点，金色方框按钮）
-- ============================================================================
local function CreateBottomButtons(pet, petIndex)
    local isActive = pet.isActive

    local function MakeBtn(text, onClick, isPrimary)
        local bgColor = isPrimary and BTN_GOLD_BG or BTN_BROWN_BG
        local bdColor = isPrimary and BTN_GOLD_BORDER or BTN_BROWN_BORDER
        local txColor = isPrimary and TEXT_DARK or TEXT_LIGHT

        return UI.Panel {
            flex = 1,
            height = 46,
            backgroundColor = bgColor,
            borderWidth = 3,
            borderColor = bdColor,
            borderRadius = 8,
            justifyContent = "center",
            alignItems = "center",
            boxShadow = {
                { x = 0, y = 2, blur = 5, spread = 0, color = {0, 0, 0, 50} },
                { x = 0, y = -1, blur = 0, spread = 0, color = {255, 255, 200, isPrimary and 40 or 0} },
            },
            onClick = onClick,
            children = {
                UI.Label {
                    text = text,
                    fontSize = FONT_BTN,
                    fontColor = txColor,
                    fontWeight = "bold",
                    textShadow = isPrimary
                        and { offsetX = 0, offsetY = 1, blur = 1, color = {0, 0, 0, 40} }
                        or nil,
                },
            },
        }
    end

    -- 出战/休息按钮
    local battleBtn
    local petHpZero = (pet.hp or 0) <= 0
    if isActive then
        battleBtn = MakeBtn("休息", function()
            ActionClient.PetDismiss(function(ok, msg)
                ShowToast(ok and "宠物已休息" or (msg or "操作失败"), ok and "success" or "error")
                PetScene.RebuildUI()
            end)
        end, false)
    elseif petHpZero then
        -- 血量为0时，按钮显示提示而非直接出战
        battleBtn = MakeBtn("出战", function()
            ShowToast("当前血量不足，无法出战", "error")
        end, false)
    else
        battleBtn = MakeBtn("出战", function()
            ActionClient.PetSetActive(petIndex, function(ok, msg)
                ShowToast(msg, ok and "success" or "error")
                PetScene.RebuildUI()
            end)
        end, true)
    end

    return UI.Panel {
        width = "100%",
        flexShrink = 0,
        flexDirection = "row",
        gap = 6,
        paddingHorizontal = 8,
        paddingVertical = 6,
        backgroundColor = {218, 205, 178, 255},
        borderTopWidth = 2,
        borderTopColor = CONTENT_BORDER,
        children = {
            battleBtn,
            MakeBtn("洗练", function()
                PetScene.ShowWashModal(petIndex)
            end, true),
            -- 加点（如果有可分配点数）
            MakeBtn((pet.statPoints or 0) > 0 and ("加点("..pet.statPoints..")") or "加点", function()
                if (pet.statPoints or 0) <= 0 then
                    ShowToast("没有可分配的属性点", "info")
                    return
                end
                PetScene.ShowStatAllocModal(petIndex)
            end, (pet.statPoints or 0) > 0),
            MakeBtn("改名", function()
                PetScene.ShowRenameModal(petIndex)
            end, false),
            MakeBtn("重置", function()
                local alloc = pet.statAllocation or {}
                if next(alloc) == nil then
                    ShowToast("没有已分配的属性点", "info")
                    return
                end
                ActionClient.PetResetStats(petIndex, function(ok, msg)
                    ShowToast(msg or (ok and "重置成功" or "重置失败"), ok and "success" or "error")
                    if ok then PetScene.RebuildUI() end
                end)
            end, false),
            MakeBtn("放生", function()
                PetScene.ShowReleaseModal(petIndex)
            end, false),
        },
    }
end

-- ============================================================================
-- 空宠物提示
-- ============================================================================
local function CreateEmptyPetContent()
    return UI.Panel {
        width = "100%",
        flex = 1,
        justifyContent = "center",
        alignItems = "center",
        gap = 12,
        children = {
            UI.Label {
                text = "尚无宠物",
                fontSize = FONT_PET_NAME,
                fontColor = TEXT_BROWN,
            },
            UI.Label {
                text = "在战斗中捕捉怪物可获得宠物",
                fontSize = FONT_PET_INFO,
                fontColor = {150, 130, 100, 180},
            },
        },
    }
end

-- ============================================================================
-- 宠物详情主内容（参考图布局）
-- ============================================================================
local function CreatePetDetailContent(pet, petIndex)
    if not pet then return CreateEmptyPetContent() end

    local contentChildren = {}

    -- 宠物信息区（头像 + 名称/等级/五行）
    table.insert(contentChildren, CreatePetInfoSection(pet))

    -- 分割线
    table.insert(contentChildren, UI.Panel {
        width = "90%",
        height = 1,
        backgroundColor = CONTENT_BORDER,
        alignSelf = "center",
    })

    -- 技能区 + 属性栏
    table.insert(contentChildren, CreateSkillAndAttrSection(pet))

    return UI.ScrollView {
        width = "100%",
        flex = 1,
        flexBasis = 0,
        scrollDirection = "vertical",
        showScrollbar = false,
        children = {
            UI.Panel {
                width = "100%",
                padding = 8,
                gap = 8,
                children = contentChildren,
            },
        },
    }
end

-- ============================================================================
-- 切换宠物（点击头像上的 > 箭头）
-- ============================================================================
function PetScene.CyclePet()
    local pets = PetManager.GetPets()
    if #pets <= 1 then
        ShowToast("只有一只宠物", "info")
        return
    end
    viewPetIndex_ = viewPetIndex_ + 1
    if viewPetIndex_ > #pets then
        viewPetIndex_ = 1
    end
    PetManager.SetSelectedPetIndex(viewPetIndex_)
    PetScene.RebuildUI()
end

-- ============================================================================
-- 洗练弹窗（简化版）
-- ============================================================================
function PetScene.ShowWashModal(petIndex)
    local pet = PetManager.GetPetAt(petIndex)
    if not pet then return end

    local lockStats = {
        attack = false, defense = false,
        magicAtk = false, magicDef = false, speed = false,
    }

    local displayName = pet.nickname or pet.name
    local washCost = PetManager.GetWashCost(lockStats)

    local aptNames = {
        { key = "attack",   label = "攻资" },
        { key = "defense",  label = "防资" },
        { key = "magicAtk", label = "法资" },
        { key = "magicDef", label = "法防资" },
        { key = "speed",    label = "速资" },
    }

    local rows = {}
    local apt = pet.aptitude
    for _, info in ipairs(aptNames) do
        local key = info.key
        local curVal = apt[key]
        local locked = lockStats[key]

        local rowChildren = {
            UI.Label { text = info.label, fontSize = 12, fontColor = TEXT_BROWN, width = 42 },
            UI.Label { text = tostring(curVal), fontSize = 13, fontColor = TEXT_DARK, fontWeight = "bold", width = 30, textAlign = "center" },
            UI.Panel { flex = 1 },
            UI.Panel {
                width = 38, height = 26,
                justifyContent = "center",
                alignItems = "center",
                backgroundColor = locked and BTN_GOLD_BG or {80, 60, 40, 200},
                borderRadius = 6,
                borderWidth = 1,
                borderColor = locked and BTN_GOLD_BORDER or {100, 80, 55, 120},
                onClick = function()
                    lockStats[key] = not lockStats[key]
                    if washModal_ then washModal_:Close() end
                    PetScene.ShowWashModal(petIndex)
                end,
                children = {
                    UI.Label {
                        text = locked and "锁" or "—",
                        fontSize = 11,
                        fontColor = locked and TEXT_DARK or {150, 130, 100, 150},
                    },
                },
            },
        }

        table.insert(rows, UI.Panel {
            width = "100%",
            flexDirection = "row",
            alignItems = "center",
            gap = 4,
            paddingVertical = 3,
            children = rowChildren,
        })
    end

    washModal_ = UI.Modal {
        title = "",
        size = "sm",
        showCloseButton = false,
        closeOnOverlay = true,
        closeOnEscape = true,
    }

    local modalChildren = {
        UI.Label {
            text = displayName .. " - 洗练资质",
            fontSize = S.FONT_SUBTITLE,
            fontColor = C.TEXT_GOLD,
            fontWeight = "bold",
        },
        UI.Divider { color = C.GOLD_LIGHT, spacing = 4 },
    }
    for _, row in ipairs(rows) do
        table.insert(modalChildren, row)
    end
    table.insert(modalChildren, UI.Divider { color = C.GOLD_LIGHT, spacing = 4 })
    table.insert(modalChildren, UI.Panel {
        width = "100%",
        flexDirection = "row",
        justifyContent = "flex-end",
        gap = 8,
        children = {
            UI.Button {
                text = "预览(费" .. washCost .. "银)",
                fontSize = S.FONT_SMALL,
                textColor = TEXT_LIGHT,
                backgroundColor = {100, 60, 160, 255},
                borderRadius = S.RADIUS_MD,
                height = 34,
                paddingHorizontal = 12,
                onClick = function()
                    local result = PetManager.PreviewWash(petIndex, lockStats)
                    if not result then
                        ShowToast("银元宝不足", "error")
                        return
                    end
                    if washModal_ then washModal_:Close() end
                    PetScene.ShowWashPreview(petIndex, lockStats, result, washCost)
                end,
            },
            UI.Button {
                text = "关闭",
                fontSize = S.FONT_SMALL,
                textColor = C.TEXT_SECONDARY,
                backgroundColor = {80, 60, 40, 200},
                borderRadius = S.RADIUS_MD,
                height = 34,
                paddingHorizontal = 12,
                onClick = function()
                    if washModal_ then washModal_:Close() end
                end,
            },
        },
    })

    washModal_:AddContent(UI.Panel {
        width = "100%",
        padding = S.PAD_MD,
        gap = 8,
        backgroundColor = C.RICE_PAPER,
        borderRadius = S.RADIUS_LG,
        borderWidth = 2,
        borderColor = {100, 60, 160, 255},
        children = modalChildren,
    })

    washModal_:Open()
end

--- 洗练预览弹窗
function PetScene.ShowWashPreview(petIndex, lockStats, previewResult, washCost)
    local pet = PetManager.GetPetAt(petIndex)
    if not pet then return end

    local apt = pet.aptitude
    local aptNames = {
        { key = "attack",   label = "攻资" },
        { key = "defense",  label = "防资" },
        { key = "magicAtk", label = "法资" },
        { key = "magicDef", label = "法防资" },
        { key = "speed",    label = "速资" },
    }

    local rows = {}
    for _, info in ipairs(aptNames) do
        local key = info.key
        local curVal = apt[key]
        local newVal = previewResult.newAptitude[key]
        local locked = lockStats[key]

        local newColor = C.TEXT_WHITE
        if newVal > curVal then newColor = {100, 255, 100, 255}
        elseif newVal < curVal then newColor = {255, 100, 100, 255}
        end

        table.insert(rows, UI.Panel {
            width = "100%",
            flexDirection = "row",
            alignItems = "center",
            gap = 4,
            paddingVertical = 3,
            children = {
                UI.Label { text = info.label, fontSize = 12, fontColor = TEXT_BROWN, width = 42 },
                UI.Label { text = tostring(curVal), fontSize = 13, fontColor = TEXT_DARK, fontWeight = "bold", width = 30, textAlign = "center" },
                UI.Label { text = " > ", fontSize = 12, fontColor = C.TEXT_HINT },
                UI.Label { text = tostring(newVal), fontSize = 13, fontColor = newColor, fontWeight = "bold", width = 30, textAlign = "center" },
                UI.Panel { flex = 1 },
                locked and UI.Label { text = "锁", fontSize = 11, fontColor = BTN_GOLD_BG } or nil,
            },
        })
    end

    local displayName = pet.nickname or pet.name

    washModal_ = UI.Modal {
        title = "",
        size = "sm",
        showCloseButton = false,
        closeOnOverlay = true,
        closeOnEscape = true,
    }

    local modalChildren = {
        UI.Label {
            text = displayName .. " - 洗练预览",
            fontSize = S.FONT_SUBTITLE,
            fontColor = C.TEXT_GOLD,
            fontWeight = "bold",
        },
        UI.Divider { color = C.GOLD_LIGHT, spacing = 4 },
    }
    for _, row in ipairs(rows) do
        table.insert(modalChildren, row)
    end
    table.insert(modalChildren, UI.Divider { color = C.GOLD_LIGHT, spacing = 4 })
    table.insert(modalChildren, UI.Panel {
        width = "100%",
        flexDirection = "row",
        justifyContent = "flex-end",
        gap = 8,
        children = {
            UI.Button {
                text = "确认洗练",
                fontSize = S.FONT_SMALL,
                textColor = TEXT_LIGHT,
                backgroundColor = {60, 160, 60, 255},
                borderRadius = S.RADIUS_MD,
                height = 34,
                paddingHorizontal = 12,
                onClick = function()
                    if washModal_ then washModal_:Close() end
                    ActionClient.PetConfirmWash(petIndex, previewResult.newAptitude, washCost, function(ok, msg)
                        ShowToast(msg, ok and "success" or "error")
                        if ok then PetScene.RebuildUI() end
                    end)
                end,
            },
            UI.Button {
                text = "放弃",
                fontSize = S.FONT_SMALL,
                textColor = C.TEXT_SECONDARY,
                backgroundColor = {80, 60, 40, 200},
                borderRadius = S.RADIUS_MD,
                height = 34,
                paddingHorizontal = 12,
                onClick = function()
                    if washModal_ then washModal_:Close() end
                end,
            },
        },
    })

    washModal_:AddContent(UI.Panel {
        width = "100%",
        padding = S.PAD_MD,
        gap = 8,
        backgroundColor = C.RICE_PAPER,
        borderRadius = S.RADIUS_LG,
        borderWidth = 2,
        borderColor = {100, 60, 160, 255},
        children = modalChildren,
    })

    washModal_:Open()
end


-- ============================================================================
-- 改名弹窗
-- ============================================================================
function PetScene.ShowRenameModal(petIndex)
    local pet = PetManager.GetPetAt(petIndex)
    if not pet then
        ShowToast("宠物不存在", "error")
        return
    end
    if renameModal_ then renameModal_:Close() end

    local newName = pet.nickname or pet.name or ""
    renameModal_ = UI.Modal {
        title = "宠物改名",
        size = "sm",
        showCloseButton = true,
        closeOnOverlay = true,
        closeOnEscape = true,
        onClose = function() renameModal_ = nil end,
    }

    renameModal_:AddContent(UI.Panel {
        width = "100%",
        padding = S.PAD_MD,
        gap = 10,
        backgroundColor = CONTENT_BG,
        borderRadius = S.RADIUS_MD,
        borderWidth = 2,
        borderColor = CONTENT_BORDER,
        children = {
            UI.Label { text = "给 " .. (pet.nickname or pet.name or "宠物") .. " 输入新名字", fontSize = FONT_PET_INFO, fontColor = TEXT_DARK, fontWeight = "bold" },
            UI.Input {
                width = "100%", height = 38,
                placeholder = "最多6个汉字/18字符",
                value = newName,
                onChange = function(v) newName = v or "" end,
                backgroundColor = {255, 250, 235, 255},
                borderColor = CONTENT_BORDER,
                borderRadius = 6,
            },
            UI.Panel {
                width = "100%", flexDirection = "row", gap = 8,
                children = {
                    UI.Panel { flex = 1, height = 38, borderRadius = 6, backgroundColor = BTN_GOLD_BG, borderWidth = 2, borderColor = BTN_GOLD_BORDER, justifyContent = "center", alignItems = "center",
                        onClick = function()
                            if not newName or #newName < 1 then ShowToast("名字不能为空", "warning"); return end
                            if #newName > 18 then ShowToast("名字太长（最多6个字）", "warning"); return end
                            ActionClient.PetRename(petIndex, newName, function(ok, msg)
                                if ok then PetManager.RenamePet(petIndex, newName) end
                                ShowToast(msg or (ok and "改名成功" or "改名失败"), ok and "success" or "error")
                                if renameModal_ then renameModal_:Close(); renameModal_ = nil end
                                if ok then PetScene.RebuildUI() end
                            end)
                        end,
                        children = { UI.Label { text = "确认改名", fontSize = FONT_PET_INFO, fontColor = TEXT_DARK, fontWeight = "bold" } } },
                    UI.Panel { flex = 1, height = 38, borderRadius = 6, backgroundColor = {100, 80, 60, 200}, justifyContent = "center", alignItems = "center",
                        onClick = function() if renameModal_ then renameModal_:Close(); renameModal_ = nil end end,
                        children = { UI.Label { text = "取消", fontSize = FONT_PET_INFO, fontColor = TEXT_LIGHT, fontWeight = "bold" } } },
                },
            },
        },
    })
    renameModal_:Open()
end

-- ============================================================================
-- 放生确认弹窗
-- ============================================================================
function PetScene.ShowReleaseModal(petIndex)
    local pet = PetManager.GetPetAt(petIndex)
    if not pet then
        ShowToast("宠物不存在", "error")
        return
    end
    if releaseModal_ then releaseModal_:Close() end

    local displayName = pet.nickname or pet.name or "宠物"
    releaseModal_ = UI.Modal {
        title = "放生确认",
        size = "sm",
        showCloseButton = false,
        closeOnOverlay = true,
        closeOnEscape = true,
        onClose = function() releaseModal_ = nil end,
    }

    releaseModal_:AddContent(UI.Panel {
        width = "100%",
        padding = S.PAD_MD,
        gap = 10,
        backgroundColor = CONTENT_BG,
        borderRadius = S.RADIUS_MD,
        borderWidth = 2,
        borderColor = {180, 80, 60, 220},
        children = {
            UI.Label { text = "确定要放生「" .. displayName .. "」吗？", fontSize = FONT_PET_INFO, fontColor = TEXT_DARK, fontWeight = "bold", textAlign = "center" },
            UI.Label { text = "放生后该宠物将从列表移除，若当前出战也会自动休息。", fontSize = 12, fontColor = TEXT_BROWN, textAlign = "center" },
            UI.Panel {
                width = "100%", flexDirection = "row", gap = 8,
                children = {
                    UI.Panel { flex = 1, height = 38, borderRadius = 6, backgroundColor = {170, 55, 40, 255}, justifyContent = "center", alignItems = "center",
                        onClick = function()
                            ActionClient.PetRelease(petIndex, function(ok, msg)
                                if ok then
                                    -- ActionClient 已先应用服务端 delta；这里只同步查看索引，避免再次本地 table.remove 误删下一只宠物。
                                    local pets = PetManager.GetPets()
                                    if #pets > 0 then
                                        viewPetIndex_ = math.min(petIndex, #pets)
                                        PetManager.SetSelectedPetIndex(viewPetIndex_)
                                    else
                                        viewPetIndex_ = 1
                                    end
                                end
                                ShowToast(msg or (ok and "已放生" or "放生失败"), ok and "success" or "error")
                                if releaseModal_ then releaseModal_:Close(); releaseModal_ = nil end
                                PetScene.RebuildUI()
                            end)
                        end,
                        children = { UI.Label { text = "确认放生", fontSize = FONT_PET_INFO, fontColor = TEXT_LIGHT, fontWeight = "bold" } } },
                    UI.Panel { flex = 1, height = 38, borderRadius = 6, backgroundColor = {100, 80, 60, 200}, justifyContent = "center", alignItems = "center",
                        onClick = function() if releaseModal_ then releaseModal_:Close(); releaseModal_ = nil end end,
                        children = { UI.Label { text = "取消", fontSize = FONT_PET_INFO, fontColor = TEXT_LIGHT, fontWeight = "bold" } } },
                },
            },
        },
    })
    releaseModal_:Open()
end

-- ============================================================================
-- 加点弹窗
-- ============================================================================
function PetScene.ShowStatAllocModal(petIndex)
    local pet = PetManager.GetPetAt(petIndex)
    if not pet then return end

    if statModal_ then statModal_:Close() end

    local alloc = pet.statAllocation or {}

    local modalChildren = {
        UI.Panel {
            flexDirection = "row", alignItems = "center", gap = 6, marginBottom = 8,
            children = {
                UI.Panel { width = 4, height = 16, backgroundColor = {255, 200, 50, 255}, borderRadius = 2 },
                UI.Label { text = "属性分配（剩余" .. (pet.statPoints or 0) .. "点）", fontSize = 15, fontColor = TEXT_DARK, fontWeight = "bold" },
            },
        },
    }

    local statDefs = {
        { key = "strength",     label = "力量",     icon = "⚔", desc = "+2攻击", color = {220, 80, 80, 255} },
        { key = "vitality",     label = "体质",     icon = "❤", desc = "+8气血", color = {80, 200, 80, 255} },
        { key = "agility",      label = "敏捷",     icon = "💨", desc = "+2速度", color = {80, 180, 220, 255} },
        { key = "intelligence", label = "灵力",     icon = "🔮", desc = "+2法攻/+2法力", color = {180, 120, 220, 255} },
        { key = "endurance",    label = "耐力",     icon = "🛡", desc = "+2防御/+2法防", color = {220, 180, 80, 255} },
    }

    for _, sd in ipairs(statDefs) do
        local curVal = alloc[sd.key] or 0
        table.insert(modalChildren, UI.Panel {
            width = "100%", flexDirection = "row", alignItems = "center", gap = 4,
            padding = 6, marginBottom = 3,
            backgroundColor = {228, 218, 198, 255}, borderRadius = 6,
            borderWidth = 1, borderColor = {195, 172, 130, 200},
            children = {
                UI.Label { text = sd.icon, fontSize = 14, fontColor = sd.color, width = 24, textAlign = "center" },
                UI.Label { text = sd.label, fontSize = 13, fontColor = TEXT_DARK, fontWeight = "bold", width = 40 },
                UI.Label { text = sd.desc, fontSize = 11, fontColor = TEXT_BROWN, width = 100 },
                UI.Label { text = curVal, fontSize = 13, fontColor = sd.color, fontWeight = "bold", width = 30, textAlign = "center" },
                UI.Panel {
                    width = 40, height = 30,
                    justifyContent = "center", alignItems = "center",
                    backgroundColor = {80, 180, 80, 255}, borderRadius = 4,
                    enabled = (pet.statPoints or 0) > 0,
                    onClick = function()
                        if (pet.statPoints or 0) <= 0 then
                            ShowToast("属性点不足", "error")
                            return
                        end
                        ActionClient.PetAllocateStat(petIndex, sd.key, 1, function(ok, msg)
                            if ok then
                                ShowToast(sd.label .. "+1", "success")
                                PetScene.ShowStatAllocModal(petIndex)
                            else
                                ShowToast(msg, "error")
                            end
                        end)
                    end,
                    children = { UI.Label { text = "+", fontSize = 16, fontColor = {255, 255, 255, 255}, fontWeight = "bold" } },
                },
            },
        })
    end

    table.insert(modalChildren, UI.Panel {
        width = "100%", alignItems = "center", marginTop = 4,
        children = {
            UI.Panel {
                width = 100, height = 34,
                justifyContent = "center", alignItems = "center",
                backgroundColor = {180, 80, 80, 255}, borderRadius = 6,
                onClick = function()
                    if statModal_ then statModal_:Close() end
                end,
                children = { UI.Label { text = "关闭", fontSize = 13, fontColor = {255, 255, 255, 255} } },
            },
        },
    })

    statModal_ = UI.Modal {
        title = "属性分配",
        onClose = function() statModal_ = nil end,
    }
    statModal_:AddContent(UI.Panel {
        width = "100%",
        padding = 10,
        gap = 4,
        backgroundColor = {238, 228, 208, 255},
        borderRadius = 8,
        borderWidth = 2,
        borderColor = {195, 155, 75, 220},
        children = modalChildren,
    })
    statModal_:Open()
end

-- ============================================================================
-- 构建完整 UI
-- ============================================================================
function PetScene.RebuildUI()
    player_ = PlayerData.GetPlayer()
    if not player_ then return end

    local pets = PetManager.GetPets()
    local mapBg = GetCurrentMapBg()

    -- 确定查看哪只宠物（使用共享状态）
    if #pets > 0 then
        viewPetIndex_ = PetManager.GetSelectedPetIndex()
        if viewPetIndex_ < 1 or viewPetIndex_ > #pets then
            viewPetIndex_ = PetManager.GetActivePetIndex() or 1
            PetManager.SetSelectedPetIndex(viewPetIndex_)
        end
    end

    local pet = pets[viewPetIndex_]

    -- 左侧标签
    local leftTabs = CreateLeftTabs()

    -- 右侧主面板内容
    local mainPanelChildren = {}

    -- 标题栏
    table.insert(mainPanelChildren, CreateTitleBar("宠物", function()
        GameState.ChangeState("MAIN_SCENE")
    end))

    -- 宠物选择栏（多只宠物时显示横向头像列表）
    local selectorBar = CreatePetSelectorBar(pets, viewPetIndex_)
    if selectorBar then
        table.insert(mainPanelChildren, selectorBar)
    end

    -- 宠物详情内容
    table.insert(mainPanelChildren, CreatePetDetailContent(pet, viewPetIndex_))

    -- 底部按钮
    if pet then
        table.insert(mainPanelChildren, CreateBottomButtons(pet, viewPetIndex_))
    end

    -- 构建主面板
    local mainPanel = UI.Panel {
        flex = 1,
        maxHeight = "100%",
        backgroundColor = PANEL_BG,
        borderWidth = 3,
        borderColor = PANEL_BORDER,
        borderRadius = 10,
        overflow = "hidden",
        boxShadow = {
            { x = 3, y = 3, blur = 12, spread = 0, color = {0, 0, 0, 80} },
        },
        children = mainPanelChildren,
    }

    -- 如有宠物指示器插入到底部按钮之前
    -- 实际上我们已经用 > 箭头切换了，指示器放在底部

    -- 三层弹窗结构
    local popupChildren = {}

    -- 返回箭头（左上角）
    table.insert(popupChildren, UI.Panel {
        position = "absolute",
        left = 6,
        top = 10,
        zIndex = 10,
        width = 36,
        height = 36,
        borderRadius = 18,
        backgroundColor = BACK_BG,
        borderWidth = 2,
        borderColor = BACK_BORDER,
        justifyContent = "center",
        alignItems = "center",
        boxShadow = {
            { x = 0, y = 2, blur = 4, spread = 0, color = {0, 0, 0, 50} },
        },
        onClick = function()
            GameState.ChangeState("MAIN_SCENE")
        end,
        children = {
            UI.Label {
                text = "←",
                fontSize = 20,
                fontColor = TEXT_LIGHT,
                fontWeight = "bold",
            },
        },
    })

    -- 弹窗主体（左标签 + 右面板）
    table.insert(popupChildren, UI.Panel {
        width = "100%",
        height = "100%",
        justifyContent = "center",
        alignItems = "center",
        children = {
            UI.Panel {
                flexDirection = "row",
                width = "96%",
                height = "82%",
                alignItems = "stretch",
                children = {
                    leftTabs,
                    mainPanel,
                },
            },
        },
    })

    root_ = UI.Panel {
        width = "100%", height = "100%",
        children = {
            -- Layer 1: 地图背景
            UI.Panel {
                position = "absolute",
                left = 0, top = 0, right = 0, bottom = 0,
                backgroundImage = mapBg,
                backgroundFit = "cover",
            },
            -- Layer 2: 半透明遮罩
            UI.Panel {
                position = "absolute",
                left = 0, top = 0, right = 0, bottom = 0,
                backgroundColor = {20, 15, 10, 160},
            },
            -- Layer 3: 弹窗内容
            UI.SafeAreaView {
                width = "100%", height = "100%",
                children = popupChildren,
            },
        },
    }

    UI.SetRoot(root_, true)
end

-- ============================================================================
-- 生命周期
-- ============================================================================
function PetScene.OnEnter()
    print("[PetScene] Enter")
    player_ = PlayerData.GetPlayer()
    if not player_ then
        GameState.ChangeState("LOGIN")
        return
    end
    -- 使用共享选中索引（首次进入时默认出战宠物）
    viewPetIndex_ = PetManager.GetSelectedPetIndex()
    PetScene.RebuildUI()
end

function PetScene.OnExit()
    print("[PetScene] Exit")
    if washModal_ then washModal_:Close(); washModal_ = nil end
    if renameModal_ then renameModal_:Close(); renameModal_ = nil end
    if releaseModal_ then releaseModal_:Close(); releaseModal_ = nil end
    if statModal_ then statModal_:Close(); statModal_ = nil end
    root_ = nil
end

function PetScene.OnUpdate(dt)
    -- 不需要持续更新
end

return PetScene

-- ============================================================================
-- CharCreateScene.lua - 角色创建界面（仙侠风格 · 精品还原）
-- ============================================================================

local UI = require("urhox-libs/UI")
local GameConfig = require "Config.GameConfig"
local ElementConfig = require "Config.ElementConfig"
local PlayerData = require "Core.PlayerData"
local InventoryManager = require "Systems.InventoryManager"
local PetManager       = require "Systems.PetManager"
local SkillManager     = require "Systems.SkillManager"
local QuestManager     = require "Systems.QuestManager"
local ShopManager      = require "Systems.ShopManager"
local SocialManager    = require "Systems.SocialManager"
local GuildManager     = require "Systems.GuildManager"
local ArenaManager     = require "Systems.ArenaManager"
local ActionClient     = require "network.ActionClient"
local C = GameConfig.Colors

---@class CharCreateScene
CharCreateScene = {}

local root_ = nil
local selectedElement_ = 1
local selectedGender_ = "male"
local inputName_ = ""

local factionCards_ = {}
local genderBtns_ = {}
local elementBtns_ = {}
local descTitleLabel_ = nil
local previewImage_ = nil
local elementDescLabels_ = {}

-- 帧动画配置表：按 "gender_element" 索引（element 为序号 1~5）
-- 元素顺序：1=金, 2=木, 3=水, 4=火, 5=土
local CHAR_CREATE_ANIMS = {
    -- 男角色（金/木/水/火/土）
    ["male_1"]   = { folder = "Textures/Characters/GoldMale/idle",   prefix = "idle_", count = 10, fps = 8 },   -- 男金
    ["male_2"]   = { folder = "Textures/Characters/WoodMale/idle",   prefix = "idle_", count = 13, fps = 8 },   -- 男木
    ["male_3"]   = { folder = "Textures/Characters/WaterMale/idle",  prefix = "idle_", count = 16, fps = 8 },   -- 男水
    ["male_5"]   = { folder = "Textures/Characters/EarthMale/idle",  prefix = "idle_", count = 14, fps = 8 },   -- 男土
    -- 女角色（金/木/水/火/土）
    ["female_2"] = { folder = "Textures/Characters/WoodFemale/idle", prefix = "idle_", count = 16, fps = 8 },   -- 女木
    ["female_3"] = { folder = "Textures/Characters/WaterFemale/idle",prefix = "idle_", count = 16, fps = 8 },   -- 女水
    ["female_4"] = { folder = "Textures/Characters/FireFemale/idle", prefix = "idle_", count =  9, fps = 8 },   -- 女火
}

local charCreateAnimState_ = nil  -- { frame, elapsed, anim }

--- 生成帧路径
local function getCreateFramePath(anim, frameIdx)
    return string.format("%s/%s%04d.png", anim.folder, anim.prefix, frameIdx)
end

--- 获取当前选择对应的帧动画配置，无则返回 nil
local function getCurrentCreateAnim()
    local key = selectedGender_ .. "_" .. selectedElement_
    return CHAR_CREATE_ANIMS[key]
end

--- 启动/停止立绘帧动画
local function refreshCharCreateAnim()
    local anim = getCurrentCreateAnim()
    if anim then
        charCreateAnimState_ = { frame = 1, elapsed = 0, anim = anim }
        if previewImage_ then
            previewImage_:SetStyle({ backgroundImage = getCreateFramePath(anim, 1) })
        end
    else
        charCreateAnimState_ = nil
    end
end

-- ============================================================================
-- 图片路径
-- ============================================================================
local ELEMENT_IMAGES = {
    male = {
        "Textures/Characters/GoldMale/idle/idle_0001.png",   -- 男金（帧动画）
        "Textures/Characters/WoodMale/idle/idle_0001.png",   -- 男木（帧动画）
        "Textures/Characters/WaterMale/idle/idle_0001.png",  -- 男水（帧动画）
        "Textures/Characters/Elements/fire_male.png",        -- 男火（无帧动画）
        "Textures/Characters/EarthMale/idle/idle_0001.png",  -- 男土（帧动画）
    },
    female = {
        "Textures/Characters/Elements/gold_female.png",      -- 女金（无帧动画）
        "Textures/Characters/WoodFemale/idle/idle_0001.png",  -- 女木（帧动画）
        "Textures/Characters/WaterFemale/idle/idle_0001.png", -- 女水（帧动画）
        "Textures/Characters/FireFemale/idle/idle_0001.png",  -- 女火（帧动画）
        "Textures/Characters/Elements/earth_female.png",      -- 女土（无帧动画）
    },
}

-- ============================================================================
-- 色彩配置（从参考图精确提取）
-- ============================================================================
-- 五行元素色
local ELEM_COLORS = {
    {218, 170, 45, 255},   -- 金 - 暖金
    {65, 145, 60, 255},    -- 木 - 翠绿
    {60, 140, 210, 255},   -- 水 - 天蓝
    {205, 68, 50, 255},    -- 火 - 朱红
    {165, 130, 70, 255},   -- 土 - 赭黄
}
-- 卡片底色（淡）
local CARD_BG = {
    {255, 242, 200, 245},  -- 金
    {215, 240, 210, 245},  -- 木
    {215, 232, 250, 245},  -- 水
    {250, 218, 212, 245},  -- 火
    {242, 230, 210, 245},  -- 土
}
-- 按钮暗色
local BTN_DIM = {
    {148, 120, 52, 230},
    {52, 105, 48, 230},
    {42, 90, 150, 230},
    {158, 52, 42, 230},
    {120, 95, 52, 230},
}

local ELEM_NAMES = { "金", "木", "水", "火", "土" }

local ELEM_DESCS = {
    "金系：金相性的提升可以使人物法术攻击提升",
    "木系：木相性的提升可以使人物气血和法力上限提升",
    "水系：水相性的提升可以使人物防御能力提升",
    "火系：火相性的提升可以使人物攻击速度提升",
    "土系：土相性的提升可以使人物物理攻击和命中率提升",
}

-- 主题色
local T = {
    BG1         = {15, 32, 40, 255},
    BG2         = {10, 24, 32, 255},
    PANEL       = {240, 232, 216, 255},
    PANEL_DARK  = {232, 222, 204, 255},
    ROOF        = {78, 118, 110, 255},
    ROOF_D      = {50, 82, 75, 255},
    ROOF_L      = {108, 158, 148, 255},
    GOLD        = {205, 170, 78, 255},
    GOLD_D      = {165, 125, 42, 255},
    GOLD_B      = {232, 202, 108, 255},
    BORDER      = {180, 160, 120, 160},
    TXT         = {42, 32, 18, 255},
    TXT2        = {80, 62, 40, 255},
    TXT_G       = {190, 150, 52, 255},
    TXT_W       = {250, 242, 228, 255},
    DIV         = {172, 155, 122, 100},
    DESC_BG     = {246, 240, 226, 252},
    DESC_BD     = {188, 172, 138, 180},
}

-- ============================================================================
-- 更新选中
-- ============================================================================
local function UpdateFactionSelection(idx)
    selectedElement_ = idx

    for i, card in ipairs(factionCards_) do
        if i == idx then
            card:SetStyle({
                borderColor = ELEM_COLORS[i],
                borderWidth = 3,
                boxShadow = {{ x=0, y=2, blur=12, spread=1, color={ELEM_COLORS[i][1], ELEM_COLORS[i][2], ELEM_COLORS[i][3], 90} }},
            })
        else
            card:SetStyle({
                borderColor = T.BORDER,
                borderWidth = 1,
                boxShadow = {},
            })
        end
    end

    for i, btn in ipairs(elementBtns_) do
        if i == idx then
            btn:SetStyle({
                backgroundColor = ELEM_COLORS[i],
                borderColor = {255, 255, 255, 150},
                borderWidth = 2,
            })
        else
            btn:SetStyle({
                backgroundColor = BTN_DIM[i],
                borderColor = {0, 0, 0, 25},
                borderWidth = 1,
            })
        end
    end

    if descTitleLabel_ then
        descTitleLabel_:SetText(ELEM_DESCS[idx])
    end

    if previewImage_ then
        previewImage_:SetStyle({ backgroundImage = ELEMENT_IMAGES[selectedGender_][idx] })
    end

    for i, lbl in pairs(elementDescLabels_) do
        if lbl then
            lbl:SetStyle({ fontColor = (i == idx) and ELEM_COLORS[i] or T.TXT2 })
        end
    end

    refreshCharCreateAnim()
end

local function UpdateGenderSelection(gender)
    selectedGender_ = gender
    for _, btn in ipairs(genderBtns_) do
        local sel = btn.props._gender == gender
        btn:SetStyle({
            backgroundColor = sel and T.GOLD or {45, 55, 52, 230},
            borderColor = sel and T.GOLD_B or {75, 70, 55, 150},
            borderWidth = sel and 2 or 1,
        })
    end
    for i, card in ipairs(factionCards_) do
        local img = card.props._imgRef
        if img then img:SetStyle({ backgroundImage = ELEMENT_IMAGES[gender][i] }) end
    end
    if previewImage_ then
        previewImage_:SetStyle({ backgroundImage = ELEMENT_IMAGES[gender][selectedElement_] })
    end

    refreshCharCreateAnim()
end

-- ============================================================================
-- 创建角色
-- ============================================================================
local function DoCreateCharacter()
    if #inputName_ < 6 then
        UI.Toast.Show("角色名至少2个汉字", { variant = "warning" })
        return
    end
    local elemId = ElementConfig.Elements[selectedElement_].id
    ActionClient.Request("create_character", {
        name = inputName_,
        element = elemId,
        gender = selectedGender_,
    }, function(ok, msg)
        if ok then
            UI.Toast.Show(msg or "角色创建成功", { variant = "success" })
            GameState.ChangeState("MAIN_SCENE")
        else
            UI.Toast.Show(msg or "角色创建失败", { variant = "error" })
        end
    end)
end

-- ============================================================================
-- OnEnter
-- ============================================================================
function CharCreateScene.OnEnter()
    print("[CharCreateScene] Enter")
    selectedElement_ = 1
    selectedGender_ = "male"
    inputName_ = ""
    factionCards_ = {}
    genderBtns_ = {}
    elementBtns_ = {}
    elementDescLabels_ = {}

    -- ===================== 角色卡片 =====================
    local charCards = {}
    for i = 1, 5 do
        local imgPanel = UI.Panel {
            width = "100%", flexGrow = 1, flexBasis = 0,
            backgroundImage = ELEMENT_IMAGES["male"][i],
            backgroundFit = "contain",
            pointerEvents = "none",
        }
        local card = UI.Panel {
            flexGrow = 1, flexShrink = 1, flexBasis = 0,
            borderRadius = 10,
            borderWidth = 1,
            borderColor = T.BORDER,
            backgroundColor = CARD_BG[i],
            overflow = "hidden",
            alignItems = "center",
            paddingTop = 6, paddingBottom = 6,
            _index = i, _imgRef = imgPanel,
            onClick = function(self) UpdateFactionSelection(self.props._index) end,
            children = { imgPanel },
        }
        factionCards_[i] = card
        charCards[i] = card
    end

    -- ===================== 五行按钮 =====================
    local elemBtns = {}
    for i = 1, 5 do
        local btn = UI.Panel {
            flexGrow = 1, flexShrink = 1, flexBasis = 0,
            height = 32,
            borderRadius = 5,
            backgroundColor = BTN_DIM[i],
            borderWidth = 1,
            borderColor = {0, 0, 0, 25},
            alignItems = "center", justifyContent = "center",
            _index = i,
            onClick = function(self) UpdateFactionSelection(self.props._index) end,
            children = {
                UI.Label {
                    text = ELEM_NAMES[i], fontSize = 15,
                    fontColor = T.TXT_W, fontWeight = "bold",
                    pointerEvents = "none",
                    textShadow = { offsetX=0, offsetY=1, blur=2, color={0,0,0,90} },
                },
            },
        }
        elementBtns_[i] = btn
        elemBtns[i] = btn
    end

    -- ===================== 描述标题 =====================
    descTitleLabel_ = UI.Label {
        text = ELEM_DESCS[1],
        fontSize = 15, fontColor = T.TXT, fontWeight = "bold",
        whiteSpace = "normal", lineHeight = 1.5,
        flexShrink = 1, flexGrow = 1, flexBasis = 0,
    }

    -- ===================== 预览大图 =====================
    previewImage_ = UI.Panel {
        width = 115, height = 155,
        borderRadius = 10, borderWidth = 2, borderColor = T.ROOF_L,
        backgroundColor = {220, 235, 228, 230},
        backgroundImage = ELEMENT_IMAGES["male"][1],
        backgroundFit = "contain",
        overflow = "hidden", flexShrink = 0,
    }

    -- ===================== 五行描述行 =====================
    -- 关键：每个描述行用 column 布局，避免 row 里 Label 被挤压
    local descRows = {}
    for i = 1, 5 do
        local elem = ElementConfig.Elements[i]
        local lbl = UI.Label {
            text = ELEM_DESCS[i],
            fontSize = 12, fontColor = T.TXT2,
            whiteSpace = "normal", lineHeight = 1.4,
            width = "100%",
        }
        elementDescLabels_[i] = lbl

        descRows[i] = UI.Panel {
            width = "100%",
            flexDirection = "row",
            alignItems = "flex-start",
            gap = 6,
            paddingVertical = 2,
            children = {
                -- 元素图标
                UI.Panel {
                    width = 20, height = 20, borderRadius = 10,
                    backgroundColor = { ELEM_COLORS[i][1], ELEM_COLORS[i][2], ELEM_COLORS[i][3], 35 },
                    borderWidth = 2, borderColor = ELEM_COLORS[i],
                    alignItems = "center", justifyContent = "center",
                    flexShrink = 0, marginTop = 2,
                    children = {
                        UI.Panel {
                            width = 12, height = 12,
                            backgroundImage = elem.icon,
                            backgroundFit = "contain",
                            pointerEvents = "none",
                        },
                    },
                },
                -- 文字容器 - 用 Panel 包裹 Label，确保 flexShrink 生效
                UI.Panel {
                    flexGrow = 1, flexShrink = 1, flexBasis = 0,
                    children = { lbl },
                },
            },
        }
    end

    -- ===================== 性别按钮 =====================
    local maleBtn = UI.Panel {
        width = 42, height = 62, borderRadius = 6,
        backgroundColor = T.GOLD, borderWidth = 2, borderColor = T.GOLD_B,
        alignItems = "center", justifyContent = "center",
        boxShadow = {{ x=0, y=2, blur=8, spread=0, color={0,0,0,60} }},
        _gender = "male",
        onClick = function() UpdateGenderSelection("male") end,
        children = {
            UI.Label { text = "男", fontSize = 20, fontColor = {55, 35, 12, 255}, fontWeight = "bold", pointerEvents = "none" },
        },
    }
    local femaleBtn = UI.Panel {
        width = 42, height = 62, borderRadius = 6,
        backgroundColor = {45, 55, 52, 230}, borderWidth = 1, borderColor = {75, 70, 55, 150},
        alignItems = "center", justifyContent = "center",
        boxShadow = {{ x=0, y=2, blur=8, spread=0, color={0,0,0,60} }},
        _gender = "female",
        onClick = function() UpdateGenderSelection("female") end,
        children = {
            UI.Label { text = "女", fontSize = 20, fontColor = T.TXT_G, fontWeight = "bold", pointerEvents = "none" },
        },
    }
    genderBtns_ = { maleBtn, femaleBtn }

    -- ===================== 门派标签 + 流苏 =====================
    local factionTab = UI.Panel {
        width = 42, alignItems = "center", gap = 0, flexShrink = 0,
        children = {
            UI.Panel {
                width = 42, height = 95, borderRadius = 8,
                backgroundColor = T.ROOF_D, borderWidth = 1, borderColor = T.ROOF_L,
                alignItems = "center", justifyContent = "center", gap = 5,
                boxShadow = {{ x=0, y=2, blur=8, spread=0, color={0,0,0,70} }},
                children = {
                    UI.Label { text = "门", fontSize = 22, fontColor = T.TXT_G, fontWeight = "bold" },
                    UI.Label { text = "派", fontSize = 22, fontColor = T.TXT_G, fontWeight = "bold" },
                },
            },
            -- 流苏
            UI.Panel { width = 2, height = 30, backgroundColor = T.GOLD },
            UI.Panel { width = 8, height = 8, borderRadius = 4, backgroundColor = T.GOLD },
            UI.Panel { width = 2, height = 18, backgroundColor = {210, 125, 48, 200} },
            UI.Panel { width = 6, height = 6, borderRadius = 3, backgroundColor = {215, 95, 38, 230} },
        },
    }

    -- ===================== 主面板内容 =====================
    local panelContent = UI.Panel {
        width = "100%", flexGrow = 1, flexShrink = 1, flexBasis = 0,
        paddingHorizontal = 14, paddingTop = 8, paddingBottom = 12,
        gap = 10,
        children = {
            -- 角色卡片行
            UI.Panel {
                width = "100%", height = 190,
                flexDirection = "row", gap = 5,
                children = charCards,
            },

            -- 五行按钮行
            UI.Panel {
                width = "100%", flexDirection = "row", gap = 7,
                children = elemBtns,
            },

            -- 分隔线
            UI.Panel { width = "100%", height = 1, backgroundColor = T.DIV },

            -- 当前门派描述
            UI.Panel {
                width = "100%",
                flexDirection = "row", alignItems = "flex-start", gap = 8,
                children = {
                    UI.Panel { width = 4, height = 18, backgroundColor = T.GOLD, borderRadius = 2, flexShrink = 0, marginTop = 2 },
                    descTitleLabel_,
                },
            },

            -- 详情区：左预览 + 右描述
            UI.Panel {
                width = "100%",
                flexDirection = "row",
                gap = 10,
                padding = 10,
                backgroundColor = T.DESC_BG,
                borderRadius = 10, borderWidth = 1, borderColor = T.DESC_BD,
                children = {
                    previewImage_,
                    -- 右侧描述列表
                    UI.Panel {
                        flexGrow = 1, flexShrink = 1, flexBasis = 0,
                        gap = 0,
                        justifyContent = "center",
                        children = descRows,
                    },
                },
            },

            -- 姓名输入行
            UI.Panel {
                width = "100%", flexDirection = "row", alignItems = "center", gap = 8,
                children = {
                    UI.Label {
                        text = "名名：", fontSize = 16, fontColor = T.TXT,
                        fontWeight = "bold", flexShrink = 0,
                    },
                    UI.Panel {
                        flexGrow = 1, flexShrink = 1, flexBasis = 0,
                        children = {
                            UI.TextField {
                                placeholder = "请输入名称(2-6字)",
                                maxLength = 18, fontSize = 14, height = 38,
                                backgroundColor = {255, 252, 244, 255},
                                borderColor = T.BORDER, borderWidth = 1, borderRadius = 8,
                                onChange = function(self, v) inputName_ = v end,
                            },
                        },
                    },
                },
            },

            -- 创建角色按钮
            UI.Panel {
                width = "100%", alignItems = "center",
                marginTop = 4, marginBottom = 2,
                children = {
                    UI.Panel {
                        width = 220, height = 50, borderRadius = 25,
                        backgroundGradient = { type = "linear", direction = "to-bottom",
                            from = {232, 200, 100, 255}, to = {182, 138, 45, 255} },
                        borderWidth = 2, borderColor = T.GOLD_B,
                        alignItems = "center", justifyContent = "center",
                        boxShadow = {
                            { x=0, y=3, blur=14, spread=0, color={168, 128, 38, 150} },
                            { x=0, y=0, blur=6, spread=2, color={255, 222, 108, 35} },
                        },
                        onClick = DoCreateCharacter,
                        children = {
                            UI.Label {
                                text = "创建角色", fontSize = 21,
                                fontColor = {58, 35, 8, 255}, fontWeight = "bold",
                                pointerEvents = "none",
                                textShadow = { offsetX=0, offsetY=1, blur=2, color={255,255,200,70} },
                            },
                        },
                    },
                },
            },
        },
    }

    -- ===================== 主面板 =====================
    local mainPanel = UI.Panel {
        flexGrow = 1, flexShrink = 1, flexBasis = 0,
        height = "95%", maxWidth = 400,
        backgroundColor = T.PANEL, borderRadius = 12,
        borderWidth = 2, borderColor = T.ROOF,
        overflow = "hidden",
        boxShadow = {
            { x=0, y=4, blur=28, spread=2, color={0,0,0,140} },
            { x=0, y=0, blur=2, spread=0, color={108, 158, 148, 70} },
        },
        children = {
            -- 屋檐装饰栏
            UI.Panel {
                width = "100%", height = 46,
                backgroundGradient = { type = "linear", direction = "to-bottom",
                    from = T.ROOF, to = {70, 110, 102, 160} },
                alignItems = "center", justifyContent = "center",
                children = {
                    -- 左翼
                    UI.Panel {
                        position = "absolute", left = 0, top = 0, bottom = 0, width = 35,
                        backgroundGradient = { type = "linear", direction = "to-right",
                            from = T.ROOF_D, to = {0,0,0,0} },
                    },
                    -- 右翼
                    UI.Panel {
                        position = "absolute", right = 0, top = 0, bottom = 0, width = 35,
                        backgroundGradient = { type = "linear", direction = "to-left",
                            from = T.ROOF_D, to = {0,0,0,0} },
                    },
                    -- 菱形"侠"
                    UI.Panel {
                        width = 38, height = 38, borderRadius = 5,
                        backgroundColor = T.ROOF_D, borderWidth = 2, borderColor = T.GOLD,
                        alignItems = "center", justifyContent = "center",
                        transform = { rotate = 45 },
                        boxShadow = {{ x=0, y=2, blur=8, spread=0, color={0,0,0,80} }},
                        children = {
                            UI.Label {
                                text = "侠", fontSize = 17, fontColor = T.GOLD,
                                fontWeight = "bold", pointerEvents = "none",
                                transform = { rotate = -45 },
                                textShadow = { offsetX=0, offsetY=1, blur=3, color={0,0,0,120} },
                            },
                        },
                    },
                    -- 屋檐底部装饰线
                    UI.Panel {
                        position = "absolute", left = 0, right = 0, bottom = 0, height = 2,
                        backgroundColor = T.ROOF_D,
                    },
                },
            },

            -- 关闭按钮
            UI.Panel {
                position = "absolute", top = 8, right = 8,
                width = 26, height = 26, borderRadius = 13, zIndex = 10,
                backgroundColor = T.GOLD, borderWidth = 1, borderColor = T.GOLD_D,
                alignItems = "center", justifyContent = "center",
                onClick = function() GameState.ChangeState("LOGIN") end,
                children = {
                    UI.Label { text = "✕", fontSize = 13, fontColor = {55,35,10,255}, fontWeight = "bold", pointerEvents = "none" },
                },
            },

            -- 内容区（用 ScrollView 保证小屏可滚动）
            UI.ScrollView {
                width = "100%", flexGrow = 1, flexBasis = 0,
                showScrollbar = false,
                children = { panelContent },
            },

            -- 底部装饰条
            UI.Panel { width = "100%", height = 3, backgroundColor = T.ROOF, opacity = 0.6 },
        },
    }

    -- ===================== 根布局 =====================
    root_ = UI.Panel {
        width = "100%", height = "100%",
        backgroundGradient = { type = "linear", direction = "to-bottom",
            from = T.BG1, to = T.BG2 },
        children = {
            UI.SafeAreaView {
                width = "100%", height = "100%",
                flexDirection = "row",
                alignItems = "center", justifyContent = "center",
                paddingHorizontal = 3, gap = 4,
                children = {
                    -- 左侧性别
                    UI.Panel {
                        width = 46, gap = 12,
                        alignItems = "center", justifyContent = "center",
                        flexShrink = 0,
                        children = { maleBtn, femaleBtn },
                    },
                    -- 中间主面板
                    mainPanel,
                    -- 右侧门派
                    factionTab,
                },
            },
        },
    }

    UI.SetRoot(root_, true)
    UpdateFactionSelection(1)
end

function CharCreateScene.OnExit()
    print("[CharCreateScene] Exit")
    root_ = nil
    factionCards_ = {}
    genderBtns_ = {}
    elementBtns_ = {}
    elementDescLabels_ = {}
    descTitleLabel_ = nil
    previewImage_ = nil
    charCreateAnimState_ = nil
end

function CharCreateScene.OnUpdate(dt)
    -- 驱动立绘帧动画（支持所有有帧动画的角色）
    if charCreateAnimState_ and previewImage_ then
        local st = charCreateAnimState_
        local anim = st.anim
        st.elapsed = st.elapsed + dt
        local interval = 1.0 / anim.fps
        if st.elapsed >= interval then
            st.elapsed = st.elapsed - interval
            st.frame = st.frame + 1
            if st.frame > anim.count then
                st.frame = 1
            end
            previewImage_:SetStyle({ backgroundImage = getCreateFramePath(anim, st.frame) })
        end
    end
end

return CharCreateScene

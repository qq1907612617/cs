-- ============================================================================
-- PetEnlightenScene.lua - 宠物点化界面（弹框式）
-- 参考图1:1还原：左宠物信息卡 + 右点化按钮组 + 底部进度条
-- ============================================================================

local UI = require("urhox-libs/UI")
local GameConfig   = require "Config.GameConfig"
local MapConfig    = require "Config.MapConfig"
local PlayerData   = require "Core.PlayerData"
local PetData      = require "Systems.PetData"
local PetManager   = require "Systems.PetManager"
local PetEnlightenSystem = require "Systems.PetEnlightenSystem"
local AssetHelper  = require "Core.AssetHelper"
local PetTabHelper = require "UI.PetTabHelper"
local ActionClient = require "network.ActionClient"

local C = GameConfig.Colors
local S = GameConfig.Sizes

---@class PetEnlightenScene
PetEnlightenScene = {}

local root_ = nil

-- ============================================================================
-- 1:1 参考图配色
-- ============================================================================
local PANEL_BG        = {228, 215, 188, 255}
local PANEL_BORDER    = {135, 95, 48, 255}
local CONTENT_BG      = {238, 228, 208, 255}
local CONTENT_BORDER  = {195, 172, 130, 255}
local TITLE_BG        = {118, 78, 35, 255}
local TITLE_BORDER    = {90, 58, 25, 255}
local TITLE_TEXT      = {255, 245, 218, 255}
local CLOSE_BG        = {195, 55, 35, 255}
local CLOSE_BORDER    = {220, 80, 50, 255}
local TEXT_DARK       = {42, 28, 15, 255}
local TEXT_BROWN      = {88, 58, 32, 255}
local TEXT_LIGHT      = {255, 248, 228, 255}
local BTN_GOLD_BG     = {215, 170, 55, 255}
local BTN_GOLD_BORDER = {185, 142, 35, 255}
local BTN_BROWN_BG    = {135, 92, 50, 255}
local BTN_BROWN_BORDER= {105, 68, 32, 255}
local CARD_BG         = {245, 238, 222, 255}
local CARD_BORDER     = {205, 185, 148, 255}
local PROGRESS_BG     = {178, 160, 128, 255}
local PROGRESS_FILL   = {120, 165, 80, 255}
local DIVIDER_COLOR   = {195, 175, 140, 255}

-- 统一尺寸
local FONT_TITLE   = 20
local FONT_SECTION = 14
local FONT_BODY    = 13
local FONT_SMALL   = 11
local FONT_BTN     = 14
local TITLE_H      = 42

-- ============================================================================
-- 辅助
-- ============================================================================
local function GetCurrentMapBg()
    local p = PlayerData.GetPlayer()
    local mapId = (p and p.location and p.location.map) or "starter_village"
    local mapData = MapConfig.GetMap(mapId)
    if mapData and mapData.bg then return mapData.bg end
    return GameConfig.Assets.SCENE_VILLAGE
end

local function ShowToast(msg, variant)
    UI.Toast.Show(msg, { variant = variant or "info" })
end

-- ============================================================================
-- 标题栏
-- ============================================================================
local function CreateTitleBar()
    return UI.Panel {
        width = "100%",
        height = TITLE_H,
        flexDirection = "row",
        alignItems = "center",
        justifyContent = "center",
        backgroundColor = TITLE_BG,
        borderBottomWidth = 2,
        borderColor = TITLE_BORDER,
        borderTopLeftRadius = 10,
        borderTopRightRadius = 10,
        children = {
            UI.Label {
                text = "宠物点化",
                fontSize = FONT_TITLE,
                fontColor = TITLE_TEXT,
                fontWeight = "bold",
            },
            UI.Panel {
                position = "absolute",
                right = 6, top = 4,
                width = 32, height = 32,
                justifyContent = "center",
                alignItems = "center",
                borderRadius = 16,
                backgroundColor = CLOSE_BG,
                borderWidth = 2,
                borderColor = CLOSE_BORDER,
                onClick = function()
                    if GameState then GameState.ChangeState("PET") end
                end,
                children = {
                    UI.Label { text = "X", fontSize = 14, fontColor = {255,255,255,255}, fontWeight = "bold" },
                },
            },
        },
    }
end

-- ============================================================================
-- 左侧：宠物信息卡（头像 + 名称/等级 + 战斗属性）
-- ============================================================================
local function CreatePetInfoCard(pet)
    pet = pet or {}
    local qColor = PetData.GetQualityColor(pet.quality or 1)
    local qualityInfo = PetData.GetQuality(pet.quality or 1)

    -- 属性列表
    local statItems = {
        { label = "生命", value = pet.maxHp or 0 },
        { label = "攻击", value = pet.attack or 0 },
        { label = "防御", value = pet.defense or 0 },
        { label = "法攻", value = pet.magicAtk or 0 },
        { label = "法防", value = pet.magicDef or 0 },
        { label = "速度", value = pet.speed or 0 },
    }

    local statRows = {}
    for _, st in ipairs(statItems) do
        table.insert(statRows, UI.Panel {
            width = "100%",
            flexDirection = "row",
            justifyContent = "space-between",
            alignItems = "center",
            paddingVertical = 2,
            children = {
                UI.Label { text = st.label, fontSize = FONT_SMALL, fontColor = TEXT_BROWN },
                UI.Label { text = tostring(st.value), fontSize = FONT_SMALL, fontColor = TEXT_DARK, fontWeight = "bold" },
            },
        })
    end

    return UI.Panel {
        flex = 1,
        backgroundColor = CARD_BG,
        borderRadius = 8,
        borderWidth = 1.5,
        borderColor = CARD_BORDER,
        padding = 8,
        gap = 6,
        alignItems = "center",
        children = {
            -- 宠物头像（圆形 + 品质边框）
            UI.Panel {
                width = 64, height = 64,
                borderRadius = 32,
                borderWidth = 3,
                borderColor = qColor,
                backgroundColor = {35, 25, 18, 220},
                justifyContent = "center",
                alignItems = "center",
                overflow = "hidden",
                boxShadow = {
                    { x = 0, y = 0, blur = 8, spread = 0, color = {qColor[1], qColor[2], qColor[3], 60} },
                },
                children = {
                    UI.Panel {
                        width = 48, height = 48,
                        backgroundImage = pet.icon or "",
                        backgroundFit = "contain",
                    },
                },
            },
            -- 名称 + 品质
            UI.Label {
                text = pet.nickname or pet.name or "宠物",
                fontSize = FONT_BODY + 1,
                fontColor = qColor,
                fontWeight = "bold",
            },
            UI.Panel {
                flexDirection = "row",
                gap = 6,
                children = {
                    UI.Label { text = qualityInfo.name or "普通", fontSize = 10, fontColor = qColor },
                    UI.Label { text = "Lv." .. (pet.level or 1), fontSize = 10, fontColor = TEXT_BROWN },
                },
            },
            -- 分割线
            UI.Panel { width = "90%", height = 1, backgroundColor = DIVIDER_COLOR, marginVertical = 2 },
            -- 属性列表
            UI.Panel {
                width = "100%",
                gap = 1,
                children = statRows,
            },
        },
    }
end

-- ============================================================================
-- 右侧：点化按钮组（4个金色按钮竖排）
-- ============================================================================
local function CreateEnlightenButtons()
    local btnConfigs = {
        { text = "点化攻击", key = "attack" },
        { text = "点化防御", key = "defense" },
        { text = "自动点化", key = "auto" },
        { text = "点化预览", key = "preview" },
    }

    local children = {}
    for _, b in ipairs(btnConfigs) do
        local isAuto = b.key == "auto"
        local isPreview = b.key == "preview"
        local bgColor = isPreview and BTN_BROWN_BG or (isAuto and {180, 130, 45, 255} or BTN_GOLD_BG)
        local borderColor = isPreview and BTN_BROWN_BORDER or (isAuto and {155, 110, 30, 255} or BTN_GOLD_BORDER)

        table.insert(children, UI.Panel {
            width = "100%",
            height = 40,
            justifyContent = "center",
            alignItems = "center",
            backgroundColor = bgColor,
            borderRadius = 8,
            borderWidth = 1.5,
            borderColor = borderColor,
            boxShadow = {
                { x = 0, y = 1, blur = 4, spread = 0, color = {0, 0, 0, 40} },
            },
            onClick = function()
                local petIdx = PetManager.GetSelectedPetIndex()
                if b.key == "attack" or b.key == "defense" then
                    -- 点化系统是成长进度制，不区分攻/防；两个按钮保留端游式入口，统一触发一次点化。
                    ActionClient.PetEnlighten(petIdx, function(ok, msg)
                        if ok then ShowToast(msg or "点化成功", "success") else ShowToast(msg or "点化失败", "error") end
                        PetEnlightenScene.RebuildUI()
                    end)
                elseif b.key == "auto" then
                    ActionClient.PetAutoEnlighten(petIdx, function(ok, msg)
                        if ok then ShowToast(msg or "批量启灵完成", "success") else ShowToast(msg or "启灵失败", "error") end
                        PetEnlightenScene.RebuildUI()
                    end)
                elseif b.key == "preview" then
                    local info = PetEnlightenSystem.GetEnlightenInfo(petIdx)
                    if info then
                        ShowToast(string.format("点化等级%d，进度%d/%d，点化丹%d个",
                            info.level, info.progress, info.maxProgress, info.pillCount), "info")
                    else
                        ShowToast("暂无数据", "info")
                    end
                    PetEnlightenScene.RebuildUI()
                end
            end,
            children = {
                UI.Label {
                    text = b.text,
                    fontSize = FONT_BTN,
                    fontColor = isPreview and TEXT_LIGHT or TEXT_DARK,
                    fontWeight = "bold",
                },
            },
        })
    end

    return UI.Panel {
        flex = 1,
        backgroundColor = CARD_BG,
        borderRadius = 8,
        borderWidth = 1.5,
        borderColor = CARD_BORDER,
        padding = 8,
        gap = 8,
        justifyContent = "center",
        children = {
            UI.Label {
                text = "点化操作",
                fontSize = FONT_SECTION,
                fontColor = TEXT_DARK,
                fontWeight = "bold",
                textAlign = "center",
                marginBottom = 2,
            },
            table.unpack(children),
        },
    }
end

-- ============================================================================
-- 底部：进度条 + 点化丹数量（实时数据）
-- ============================================================================
local function CreateBottomProgress()
    local petIdx = PetManager.GetSelectedPetIndex()
    local info = PetEnlightenSystem.GetEnlightenInfo(petIdx)
    local progressPct = 0
    local pillHave = 0
    local pillNeed = 10
    if info then
        progressPct = info.maxProgress > 0 and info.progress / info.maxProgress or 0
        progressPct = math.max(0, math.min(1, progressPct))
        pillHave = info.pillCount or 0
        pillNeed = info.pillsPerRound or 10
    end

    return UI.Panel {
        width = "100%",
        backgroundColor = CARD_BG,
        borderRadius = 8,
        borderWidth = 1,
        borderColor = CARD_BORDER,
        padding = 10,
        gap = 8,
        children = {
            -- 当前进度标签
            UI.Panel {
                width = "100%",
                flexDirection = "row",
                justifyContent = "space-between",
                alignItems = "center",
                children = {
                    UI.Label {
                        text = "当前进度",
                        fontSize = FONT_BODY,
                        fontColor = TEXT_DARK,
                        fontWeight = "bold",
                    },
                    UI.Label {
                        text = math.floor(progressPct * 100) .. "%",
                        fontSize = FONT_BODY,
                        fontColor = {120, 165, 80, 255},
                        fontWeight = "bold",
                    },
                },
            },
            -- 进度条
            UI.Panel {
                width = "100%", height = 16,
                backgroundColor = PROGRESS_BG,
                borderRadius = 8,
                overflow = "hidden",
                children = {
                    UI.Panel {
                        width = tostring(math.floor(progressPct * 100)) .. "%",
                        height = "100%",
                        backgroundColor = PROGRESS_FILL,
                        borderRadius = 8,
                    },
                },
            },
            -- 点化丹数量
            UI.Panel {
                width = "100%",
                flexDirection = "row",
                justifyContent = "space-between",
                alignItems = "center",
                children = {
                    UI.Panel {
                        flexDirection = "row",
                        alignItems = "center",
                        gap = 4,
                        children = {
                            UI.Panel {
                                width = 18, height = 18,
                                backgroundImage = "Textures/Icons/gem_atk.png",
                                backgroundFit = "contain",
                            },
                            UI.Label {
                                text = "点化丹数量",
                                fontSize = FONT_SMALL,
                                fontColor = TEXT_BROWN,
                            },
                        },
                    },
                    UI.Label {
                        text = pillHave .. "/" .. pillNeed,
                        fontSize = FONT_BODY,
                        fontColor = pillHave >= pillNeed and {120, 165, 80, 255} or {200, 60, 40, 255},
                        fontWeight = "bold",
                    },
                },
            },
        },
    }
end

-- ============================================================================
-- 场景生命周期
-- ============================================================================
function PetEnlightenScene.OnEnter()
    print("[PetEnlightenScene] Enter")
    PetEnlightenScene.RebuildUI()
end

function PetEnlightenScene.RebuildUI()
    local pet = PetManager.GetSelectedPet()
    if not pet then
        local pets = PetManager.GetPets()
        if #pets > 0 then
            pet = pets[1]
            PetManager.SetSelectedPetIndex(1)
        end
    end
    if not pet then
        ShowToast("暂无宠物，请先捕捉", "warning")
        if GameState then GameState.ChangeState("PET") end
        return
    end

    local mapBg = GetCurrentMapBg()

    root_ = UI.Panel {
        width = "100%", height = "100%",
        children = {
            -- 层1: 地图背景
            UI.Panel {
                position = "absolute",
                left = 0, top = 0, right = 0, bottom = 0,
                backgroundImage = mapBg,
                backgroundFit = "cover",
            },
            -- 层2: 半透明遮罩
            UI.Panel {
                position = "absolute",
                left = 0, top = 0, right = 0, bottom = 0,
                backgroundColor = {20, 15, 10, 160},
            },
            -- 层3: SafeArea + 左标签 + 弹框
            UI.SafeAreaView {
                width = "100%", height = "100%",
                justifyContent = "center",
                alignItems = "center",
                children = {
                    -- 横排: 左标签 + 主面板
                    UI.Panel {
                        flexDirection = "row",
                        width = "96%",
                        height = "82%",
                        alignItems = "stretch",
                        children = {
                            -- 左侧标签栏
                            PetTabHelper.CreateLeftTabs("PET_ENLIGHTEN"),
                            -- 右侧弹窗主体
                            UI.Panel {
                                flex = 1,
                                maxHeight = "100%",
                                backgroundColor = PANEL_BG,
                                borderRadius = 10,
                                borderWidth = 2.5,
                                borderColor = PANEL_BORDER,
                                overflow = "hidden",
                                children = {
                                    -- 标题栏
                                    CreateTitleBar(),
                                    -- 内容区
                                    UI.ScrollView {
                                        flex = 1, flexBasis = 0,
                                        width = "100%",
                                        scrollDirection = "vertical",
                                        children = {
                                            UI.Panel {
                                                width = "100%",
                                                padding = 10,
                                                gap = 8,
                                                children = {
                                                    -- 宠物信息 + 点化按钮（左右双栏）
                                                    UI.Panel {
                                                        width = "100%",
                                                        flexDirection = "row",
                                                        gap = 6,
                                                        alignItems = "stretch",
                                                        children = {
                                                            CreatePetInfoCard(pet),
                                                            CreateEnlightenButtons(),
                                                        },
                                                    },
                                                    -- 底部进度区
                                                    CreateBottomProgress(),
                                                },
                                            },
                                        },
                                    },
                                },
                            },
                        },
                    },
                },
            },
        },
    }

    UI.SetRoot(root_, true)
end

function PetEnlightenScene.OnExit()
    print("[PetEnlightenScene] Exit")
    root_ = nil
end

function PetEnlightenScene.OnUpdate(dt) end

return PetEnlightenScene

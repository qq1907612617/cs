-- ============================================================================
-- PetTransmuteScene.lua - 宠物羽化界面（弹框式）
-- 参考图1:1还原：顶部进度 + 左材料格 + 右属性预览 + 底部按钮
-- ============================================================================

local UI = require("urhox-libs/UI")
local GameConfig   = require "Config.GameConfig"
local MapConfig    = require "Config.MapConfig"
local PlayerData   = require "Core.PlayerData"
local PetData      = require "Systems.PetData"
local PetManager   = require "Systems.PetManager"
local PetTransmuteSystem = require "Systems.PetTransmuteSystem"
local AssetHelper  = require "Core.AssetHelper"
local PetTabHelper = require "UI.PetTabHelper"
local ActionClient = require "network.ActionClient"

local C = GameConfig.Colors
local S = GameConfig.Sizes

---@class PetTransmuteScene
PetTransmuteScene = {}

local root_ = nil

-- ============================================================================
-- 1:1 参考图配色（与 ShopScene 统一仙侠风）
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
local TEXT_GREEN      = {50, 180, 50, 255}
local BTN_GOLD_BG     = {215, 170, 55, 255}
local BTN_GOLD_BORDER = {185, 142, 35, 255}
local SECTION_BG      = {245, 238, 222, 255}
local SECTION_BORDER  = {205, 185, 148, 255}
local SLOT_BG         = {215, 200, 172, 255}
local SLOT_BORDER     = {178, 155, 115, 255}
local PROGRESS_BG     = {178, 160, 128, 255}
local PROGRESS_FILL   = {180, 120, 45, 255}

-- 统一尺寸
local FONT_TITLE   = 20
local FONT_SECTION = 14
local FONT_BODY    = 13
local FONT_SMALL   = 11
local FONT_BTN     = 15
local ICON_SLOT    = 44
local TITLE_H      = 42

-- ============================================================================
-- 羽化材料定义（从PetTransmuteSystem动态获取）
-- ============================================================================
local TransmuteMaterials = nil

local function RefreshMaterials()
    local preview = PetTransmuteSystem.GetTransmutePreview(PetManager.GetSelectedPetIndex())
    if not preview then
        TransmuteMaterials = {
            { name = "羽化石",   icon = "Textures/Icons/gem_hp.png",  need = 5,  have = 0 },
            { name = "灵气珠",   icon = "Textures/Icons/gem_atk.png", need = 3,  have = 0 },
            { name = "天灵丹",   icon = "Textures/Icons/gem_def.png", need = 2,  have = 0 },
            { name = "凝魂露",   icon = "Textures/Icons/gem_hp.png",  need = 4,  have = 0 },
            { name = "归元草",   icon = "Textures/Icons/gem_atk.png", need = 6,  have = 0 },
            { name = "破障符",   icon = "Textures/Icons/gem_def.png", need = 1,  have = 0 },
        }
        return
    end
    local mats = {}
    local p = PlayerData.GetPlayer()
    for i, mat in ipairs(preview.materials or {}) do
        local haveCount = 0
        if p and p.bag then
            for _, item in ipairs(p.bag) do
                if item and item.id == mat.id then
                    haveCount = haveCount + (item.count or 1)
                end
            end
        end
        local icons = {"Textures/Icons/gem_hp.png", "Textures/Icons/gem_atk.png", "Textures/Icons/gem_def.png", "Textures/Icons/gem_hp.png", "Textures/Icons/gem_atk.png", "Textures/Icons/gem_def.png"}
        table.insert(mats, {
            name = mat.name,
            icon = icons[i] or "Textures/Icons/gem_hp.png",
            need = mat.need,
            have = haveCount,
        })
    end
    TransmuteMaterials = mats
end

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
                text = "宠物羽化",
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
-- 羽化进度区（宠物头像 + 羽化值进度条）
-- ============================================================================
local function CreateProgressSection(pet)
    pet = pet or {}
    local qColor = PetData.GetQualityColor(pet.quality or 1)
    local transmuteVal = pet.transmuteVal or 0
    local transmuteMax = 100
    if transmuteMax <= 0 then transmuteMax = 100 end
    local progressPct = math.max(0, math.min(100, math.floor(transmuteVal / transmuteMax * 100)))

    return UI.Panel {
        width = "100%",
        flexDirection = "row",
        alignItems = "center",
        gap = 10,
        padding = 10,
        backgroundColor = SECTION_BG,
        borderRadius = 8,
        borderWidth = 1,
        borderColor = SECTION_BORDER,
        children = {
            -- 宠物头像（圆形）
            UI.Panel {
                width = 56, height = 56,
                borderRadius = 28,
                borderWidth = 2.5,
                borderColor = qColor,
                backgroundColor = {35, 25, 18, 220},
                justifyContent = "center",
                alignItems = "center",
                overflow = "hidden",
                children = {
                    UI.Panel {
                        width = 42, height = 42,
                        backgroundImage = pet.icon or "",
                        backgroundFit = "contain",
                    },
                },
            },
            -- 名称 + 进度条
            UI.Panel {
                flex = 1,
                gap = 4,
                children = {
                    UI.Panel {
                        flexDirection = "row",
                        alignItems = "center",
                        gap = 6,
                        children = {
                            UI.Label {
                                text = pet.nickname or pet.name or "宠物",
                                fontSize = FONT_BODY + 1,
                                fontColor = qColor,
                                fontWeight = "bold",
                            },
                            UI.Label {
                                text = "Lv." .. (pet.level or 1),
                                fontSize = FONT_SMALL,
                                fontColor = TEXT_BROWN,
                            },
                        },
                    },
                    -- 羽化值标签
                    UI.Label {
                        text = "羽化值",
                        fontSize = FONT_SMALL,
                        fontColor = TEXT_BROWN,
                    },
                    -- 进度条
                    UI.Panel {
                        width = "100%", height = 14,
                        backgroundColor = PROGRESS_BG,
                        borderRadius = 7,
                        overflow = "hidden",
                        children = {
                            UI.Panel {
                                width = tostring(progressPct) .. "%",
                                height = "100%",
                                backgroundColor = PROGRESS_FILL,
                                borderRadius = 7,
                            },
                            UI.Panel {
                                position = "absolute",
                                left = 0, top = 0, right = 0, bottom = 0,
                                justifyContent = "center",
                                alignItems = "center",
                                children = {
                                    UI.Label {
                                        text = transmuteVal .. "/" .. transmuteMax,
                                        fontSize = 10,
                                        fontColor = TEXT_LIGHT,
                                        fontWeight = "bold",
                                    },
                                },
                            },
                        },
                    },
                },
            },
        },
    }
end

-- ============================================================================
-- 左侧材料面板（3×3 网格）
-- ============================================================================
local function CreateMaterialsPanel()
    local slots = {}
    for i = 1, 6 do
        local mat = TransmuteMaterials[i]
        local enough = mat.have >= mat.need
        table.insert(slots, UI.Panel {
            width = "30%",
            aspectRatio = 1,
            justifyContent = "center",
            alignItems = "center",
            backgroundColor = SLOT_BG,
            borderRadius = 6,
            borderWidth = 1.5,
            borderColor = enough and {120, 160, 80, 255} or SLOT_BORDER,
            children = {
                UI.Panel {
                    width = 28, height = 28,
                    backgroundImage = mat.icon,
                    backgroundFit = "contain",
                },
                UI.Label {
                    text = mat.have .. "/" .. mat.need,
                    fontSize = 9,
                    fontColor = enough and TEXT_GREEN or {200, 60, 40, 255},
                    fontWeight = "bold",
                    marginTop = 2,
                },
            },
        })
    end
    -- 填充空位到9格
    for _ = 7, 9 do
        table.insert(slots, UI.Panel {
            width = "30%",
            aspectRatio = 1,
            backgroundColor = {225, 215, 195, 255},
            borderRadius = 6,
            borderWidth = 1,
            borderColor = {210, 200, 178, 255},
            justifyContent = "center",
            alignItems = "center",
            children = {
                UI.Label { text = "+", fontSize = 18, fontColor = {190, 175, 148, 255} },
            },
        })
    end

    return UI.Panel {
        flex = 1,
        backgroundColor = SECTION_BG,
        borderRadius = 8,
        borderWidth = 1,
        borderColor = SECTION_BORDER,
        padding = 6,
        children = {
            UI.Label {
                text = "羽化材料",
                fontSize = FONT_SECTION,
                fontColor = TEXT_DARK,
                fontWeight = "bold",
                marginBottom = 6,
                textAlign = "center",
            },
            UI.Panel {
                width = "100%",
                flexDirection = "row",
                flexWrap = "wrap",
                justifyContent = "space-between",
                gap = 5,
                children = slots,
            },
        },
    }
end

-- ============================================================================
-- 右侧属性面板（羽化后属性预览）
-- ============================================================================
local function CreateAttributePanel(pet)
    pet = pet or {}
    local maxHp = pet.maxHp or 0
    local attack = pet.attack or 0
    local defense = pet.defense or 0
    local magicAtk = pet.magicAtk or 0
    local magicDef = pet.magicDef or 0
    local speed = pet.speed or 0
    local attrs = {
        { label = "生命", cur = maxHp,    add = math.floor(maxHp * 0.08) },
        { label = "攻击", cur = attack,   add = math.floor(attack * 0.10) },
        { label = "防御", cur = defense,  add = math.floor(defense * 0.10) },
        { label = "法攻", cur = magicAtk, add = math.floor(magicAtk * 0.08) },
        { label = "法防", cur = magicDef, add = math.floor(magicDef * 0.08) },
        { label = "速度", cur = speed,    add = math.floor(speed * 0.05) },
    }

    local rows = {}
    for _, a in ipairs(attrs) do
        table.insert(rows, UI.Panel {
            width = "100%",
            flexDirection = "row",
            alignItems = "center",
            paddingVertical = 2,
            children = {
                UI.Label { text = a.label, fontSize = FONT_SMALL, fontColor = TEXT_BROWN, width = 30 },
                UI.Label { text = tostring(a.cur), fontSize = FONT_SMALL, fontColor = TEXT_DARK, fontWeight = "bold", width = 36, textAlign = "right" },
                UI.Label { text = " +" .. a.add, fontSize = FONT_SMALL, fontColor = TEXT_GREEN, fontWeight = "bold" },
            },
        })
    end

    return UI.Panel {
        flex = 1,
        backgroundColor = SECTION_BG,
        borderRadius = 8,
        borderWidth = 1,
        borderColor = SECTION_BORDER,
        padding = 6,
        children = {
            UI.Label {
                text = "羽化属性",
                fontSize = FONT_SECTION,
                fontColor = TEXT_DARK,
                fontWeight = "bold",
                marginBottom = 6,
                textAlign = "center",
            },
            -- 宠物小图标居中
            UI.Panel {
                width = "100%",
                alignItems = "center",
                marginBottom = 4,
                children = {
                    AssetHelper.CreateQualityIcon(pet.icon, 36, PetData.GetQualityColor(pet.quality)),
                },
            },
            -- 属性列表
            UI.Panel {
                width = "100%",
                gap = 1,
                children = rows,
            },
        },
    }
end

-- ============================================================================
-- 场景生命周期
-- ============================================================================
function PetTransmuteScene.OnEnter()
    print("[PetTransmuteScene] Enter")
    PetTransmuteScene.RebuildUI()
end

function PetTransmuteScene.RebuildUI()
    RefreshMaterials()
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
                            PetTabHelper.CreateLeftTabs("PET_TRANSMUTE"),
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
                                    -- 内容区（可滚动）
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
                                                    -- 羽化进度
                                                    CreateProgressSection(pet),
                                                    -- 材料 + 属性（左右双栏）
                                                    UI.Panel {
                                                        width = "100%",
                                                        flexDirection = "row",
                                                        gap = 6,
                                                        children = {
                                                            CreateMaterialsPanel(),
                                                            CreateAttributePanel(pet),
                                                        },
                                                    },
                                                    -- 提示文字
                                                    UI.Panel {
                                                        width = "100%",
                                                        backgroundColor = {248, 242, 228, 255},
                                                        borderRadius = 6,
                                                        padding = 8,
                                                        borderWidth = 1,
                                                        borderColor = {215, 200, 170, 255},
                                                        children = {
                                                            UI.Label {
                                                                text = "提示：羽化可永久提升宠物基础属性，消耗材料后不可逆。羽化值满100后可触发突破，大幅提升属性上限。",
                                                                fontSize = FONT_SMALL,
                                                                fontColor = {145, 120, 80, 255},
                                                                lineHeight = 1.4,
                                                            },
                                                        },
                                                    },
                                                    -- 开始羽化按钮
                                                    UI.Panel {
                                                        width = "100%",
                                                        alignItems = "center",
                                                        marginTop = 4,
                                                        marginBottom = 6,
                                                        children = {
                                                            UI.Panel {
                                                                width = "70%",
                                                                height = 42,
                                                                justifyContent = "center",
                                                                alignItems = "center",
                                                                backgroundColor = BTN_GOLD_BG,
                                                                borderRadius = 8,
                                                                borderWidth = 2,
                                                                borderColor = BTN_GOLD_BORDER,
                                                                boxShadow = {
                                                                    { x = 0, y = 2, blur = 6, spread = 0, color = {185, 142, 35, 80} },
                                                                },
                                                                onClick = function()
                                                                    local petIdx = PetManager.GetSelectedPetIndex()
                                                                    ActionClient.PetTransmute(petIdx, nil, function(ok, msg)
                                                                        if ok then
                                                                            ShowToast(msg, "success")
                                                                        else
                                                                            local preview = PetTransmuteSystem.GetTransmutePreview(petIdx)
                                                                            if preview and preview.currentVal >= preview.maxVal then
                                                                                ActionClient.PetTransmuteBreakthrough(petIdx, function(ok2, msg2)
                                                                                    ShowToast(msg2, ok2 and "success" or "info")
                                                                                    PetTransmuteScene.RebuildUI()
                                                                                end)
                                                                                return
                                                                            else
                                                                                ShowToast(msg, "error")
                                                                            end
                                                                        end
                                                                        PetTransmuteScene.RebuildUI()
                                                                    end)
                                                                end,
                                                                children = {
                                                                    UI.Label {
                                                                        text = "开始羽化",
                                                                        fontSize = FONT_BTN,
                                                                        fontColor = TEXT_DARK,
                                                                        fontWeight = "bold",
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
                        },
                    },
                },
            },
        },
    }

    UI.SetRoot(root_, true)
end

function PetTransmuteScene.OnExit()
    print("[PetTransmuteScene] Exit")
    root_ = nil
end

function PetTransmuteScene.OnUpdate(dt) end

return PetTransmuteScene

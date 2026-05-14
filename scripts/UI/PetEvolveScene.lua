-- ============================================================================
-- PetEvolveScene.lua - 宠物进化界面（弹框式）
-- 参考图1:1还原：当前宠物卡 → 进化后卡 + 进化材料 + 确认/取消
-- ============================================================================

local UI = require("urhox-libs/UI")
local GameConfig      = require "Config.GameConfig"
local MapConfig       = require "Config.MapConfig"
local PlayerData      = require "Core.PlayerData"
local PetData         = require "Systems.PetData"
local PetManager      = require "Systems.PetManager"
local PetEvolveSystem = require "Systems.PetEvolveSystem"
local AssetHelper     = require "Core.AssetHelper"
local PetTabHelper    = require "UI.PetTabHelper"
local ActionClient    = require "network.ActionClient"

local C = GameConfig.Colors
local S = GameConfig.Sizes

---@class PetEvolveScene
PetEvolveScene = {}

local root_ = nil
local selectedPetIndex_ = nil

-- ============================================================================
-- 1:1 参考图配色
-- ============================================================================
local PANEL_BG        = {228, 215, 188, 255}
local PANEL_BORDER    = {135, 95, 48, 255}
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
local BTN_BROWN_BG    = {135, 92, 50, 255}
local BTN_BROWN_BORDER= {105, 68, 32, 255}
local CARD_BG         = {245, 238, 222, 255}
local CARD_BORDER     = {205, 185, 148, 255}
local PROGRESS_BG     = {178, 160, 128, 255}
local PROGRESS_FILL   = {180, 120, 45, 255}
local ARROW_COLOR     = {195, 150, 55, 255}
local SECTION_BG      = {238, 228, 208, 255}
local SECTION_BORDER  = {195, 172, 130, 255}

-- 统一尺寸
local FONT_TITLE   = 20
local FONT_SECTION = 14
local FONT_BODY    = 13
local FONT_SMALL   = 11
local FONT_BTN     = 15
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
                text = "宠物进化",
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
-- 宠物属性卡（当前 / 进化后）
-- ============================================================================
local function CreatePetCard(label, petName, petIcon, petLevel, stats, qColor, highlight)
    local statItems = {
        { label = "生命", value = stats.maxHp or 0 },
        { label = "攻击", value = stats.attack or 0 },
        { label = "防御", value = stats.defense or 0 },
        { label = "法攻", value = stats.magicAtk or 0 },
        { label = "速度", value = stats.speed or 0 },
    }

    local statRows = {}
    for _, st in ipairs(statItems) do
        table.insert(statRows, UI.Panel {
            width = "100%",
            flexDirection = "row",
            justifyContent = "space-between",
            paddingVertical = 1.5,
            children = {
                UI.Label { text = st.label, fontSize = FONT_SMALL, fontColor = TEXT_BROWN },
                UI.Label {
                    text = tostring(st.value),
                    fontSize = FONT_SMALL,
                    fontColor = highlight and TEXT_GREEN or TEXT_DARK,
                    fontWeight = "bold",
                },
            },
        })
    end

    return UI.Panel {
        flex = 1,
        backgroundColor = CARD_BG,
        borderRadius = 8,
        borderWidth = highlight and 2 or 1.5,
        borderColor = highlight and {120, 180, 80, 255} or CARD_BORDER,
        padding = 8,
        gap = 4,
        alignItems = "center",
        children = {
            -- 标签
            UI.Label {
                text = label,
                fontSize = FONT_SMALL,
                fontColor = highlight and TEXT_GREEN or TEXT_BROWN,
                fontWeight = "bold",
            },
            -- 头像
            UI.Panel {
                width = 56, height = 56,
                borderRadius = 28,
                borderWidth = 2.5,
                borderColor = qColor,
                backgroundColor = {35, 25, 18, 220},
                justifyContent = "center",
                alignItems = "center",
                overflow = "hidden",
                boxShadow = highlight and {
                    { x = 0, y = 0, blur = 10, spread = 0, color = {120, 200, 80, 60} },
                } or nil,
                children = {
                    UI.Panel {
                        width = 40, height = 40,
                        backgroundImage = petIcon or "",
                        backgroundFit = "contain",
                    },
                },
            },
            -- 名称
            UI.Label {
                text = petName,
                fontSize = FONT_BODY,
                fontColor = qColor,
                fontWeight = "bold",
            },
            UI.Label {
                text = "Lv." .. petLevel,
                fontSize = 10,
                fontColor = TEXT_BROWN,
            },
            -- 分割线
            UI.Panel { width = "80%", height = 1, backgroundColor = {195, 175, 140, 255}, marginVertical = 2 },
            -- 属性
            UI.Panel {
                width = "100%",
                gap = 0,
                children = statRows,
            },
        },
    }
end

-- ============================================================================
-- 进化条件 + 进度区
-- ============================================================================
local function CreateEvolveConditions(pet, route)
    pet = pet or {}
    route = route or {}
    route.costItems = route.costItems or {}
    route.needLevel = route.needLevel or 1
    route.costSilver = route.costSilver or 0
    route.successRate = route.successRate or 0
    local conditionRows = {}

    -- 等级条件
    local levelOk = (pet.level or 1) >= route.needLevel
    table.insert(conditionRows, UI.Panel {
        width = "100%",
        flexDirection = "row",
        justifyContent = "space-between",
        alignItems = "center",
        children = {
            UI.Label { text = "等级要求", fontSize = FONT_SMALL, fontColor = TEXT_BROWN },
            UI.Label {
                text = "Lv." .. route.needLevel .. (levelOk and " ✓" or " ✗"),
                fontSize = FONT_SMALL,
                fontColor = levelOk and TEXT_GREEN or {200, 60, 40, 255},
                fontWeight = "bold",
            },
        },
    })

    -- 银元宝
    local p = PlayerData.GetPlayer()
    local silver = (p and p.money and p.money.silver) or 0
    local silverOk = silver >= route.costSilver
    table.insert(conditionRows, UI.Panel {
        width = "100%",
        flexDirection = "row",
        justifyContent = "space-between",
        alignItems = "center",
        children = {
            UI.Label { text = "银元宝", fontSize = FONT_SMALL, fontColor = TEXT_BROWN },
            UI.Label {
                text = silver .. "/" .. route.costSilver,
                fontSize = FONT_SMALL,
                fontColor = silverOk and TEXT_GREEN or {200, 60, 40, 255},
                fontWeight = "bold",
            },
        },
    })

    -- 材料
    for itemId, needCount in pairs(route.costItems) do
        local itemName = itemId == "mat_core" and "进化丹" or
                         itemId == "mat_spirit" and "灵魄石" or itemId
        table.insert(conditionRows, UI.Panel {
            width = "100%",
            flexDirection = "row",
            justifyContent = "space-between",
            alignItems = "center",
            children = {
                UI.Label { text = itemName, fontSize = FONT_SMALL, fontColor = TEXT_BROWN },
                UI.Label {
                    text = "0/" .. needCount,
                    fontSize = FONT_SMALL,
                    fontColor = {200, 60, 40, 255},
                    fontWeight = "bold",
                },
            },
        })
    end

    -- 成功率
    table.insert(conditionRows, UI.Panel {
        width = "100%",
        flexDirection = "row",
        justifyContent = "space-between",
        alignItems = "center",
        children = {
            UI.Label { text = "成功率", fontSize = FONT_SMALL, fontColor = TEXT_BROWN },
            UI.Label {
                text = math.floor(route.successRate * 100) .. "%",
                fontSize = FONT_SMALL,
                fontColor = route.successRate >= 0.7 and TEXT_GREEN or {220, 170, 40, 255},
                fontWeight = "bold",
            },
        },
    })

    -- 进度条（模拟）
    local progressPct = 0.3

    return UI.Panel {
        width = "100%",
        backgroundColor = SECTION_BG,
        borderRadius = 8,
        borderWidth = 1,
        borderColor = SECTION_BORDER,
        padding = 10,
        gap = 5,
        children = {
            UI.Label {
                text = "进化条件",
                fontSize = FONT_SECTION,
                fontColor = TEXT_DARK,
                fontWeight = "bold",
                marginBottom = 2,
            },
            -- 条件列表
            table.unpack(conditionRows),
            -- 进度条
            UI.Panel {
                width = "100%",
                marginTop = 4,
                gap = 3,
                children = {
                    UI.Panel {
                        width = "100%",
                        flexDirection = "row",
                        justifyContent = "space-between",
                        children = {
                            UI.Label { text = "进化进度", fontSize = FONT_SMALL, fontColor = TEXT_BROWN },
                            UI.Label {
                                text = math.floor(progressPct * 100) .. "%",
                                fontSize = FONT_SMALL,
                                fontColor = ARROW_COLOR,
                                fontWeight = "bold",
                            },
                        },
                    },
                    UI.Panel {
                        width = "100%", height = 14,
                        backgroundColor = PROGRESS_BG,
                        borderRadius = 7,
                        overflow = "hidden",
                        children = {
                            UI.Panel {
                                width = tostring(math.floor(progressPct * 100)) .. "%",
                                height = "100%",
                                backgroundColor = PROGRESS_FILL,
                                borderRadius = 7,
                            },
                        },
                    },
                },
            },
        },
    }
end

-- ============================================================================
-- 无进化路线提示
-- ============================================================================
local function CreateNoRoutePanel(pet)
    pet = pet or {}
    local qColor = PetData.GetQualityColor(pet.quality or 1)

    return UI.Panel {
        width = "100%",
        padding = 20,
        gap = 12,
        alignItems = "center",
        justifyContent = "center",
        children = {
            -- 当前宠物展示
            UI.Panel {
                width = 72, height = 72,
                borderRadius = 36,
                borderWidth = 3,
                borderColor = qColor,
                backgroundColor = {35, 25, 18, 220},
                justifyContent = "center",
                alignItems = "center",
                overflow = "hidden",
                children = {
                    UI.Panel {
                        width = 52, height = 52,
                        backgroundImage = pet.icon or "",
                        backgroundFit = "contain",
                    },
                },
            },
            UI.Label {
                text = (pet.nickname or pet.name or "宠物") .. " Lv." .. (pet.level or 1),
                fontSize = FONT_BODY + 1,
                fontColor = qColor,
                fontWeight = "bold",
            },
            UI.Panel { width = "60%", height = 1, backgroundColor = {195, 175, 140, 255} },
            UI.Label {
                text = "该宠物暂无可用进化路线",
                fontSize = FONT_BODY,
                fontColor = TEXT_BROWN,
            },
            UI.Label {
                text = "已达最终形态或未开放进化",
                fontSize = FONT_SMALL,
                fontColor = {165, 145, 110, 255},
            },
        },
    }
end

-- ============================================================================
-- 底部按钮栏
-- ============================================================================
local function CreateBottomButtons(pet, route)
    return UI.Panel {
        width = "100%",
        flexDirection = "row",
        gap = 10,
        paddingHorizontal = 16,
        paddingVertical = 8,
        children = {
            -- 确认进化
            UI.Panel {
                flex = 2,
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
                    if not route then
                        ShowToast("无法进化", "warning")
                        return
                    end
                    local petIdx = PetManager.GetSelectedPetIndex()
                    selectedPetIndex_ = petIdx
                    ActionClient.PetEvolve(petIdx, function(ok, msg)
                        if ok then ShowToast(msg or "进化成功", "success") else ShowToast(msg or "进化失败", "error") end
                        PetEvolveScene.RebuildUI()
                    end)
                end,
                children = {
                    UI.Label {
                        text = "确认进化",
                        fontSize = FONT_BTN,
                        fontColor = TEXT_DARK,
                        fontWeight = "bold",
                    },
                },
            },
            -- 取消
            UI.Panel {
                flex = 1,
                height = 42,
                justifyContent = "center",
                alignItems = "center",
                backgroundColor = BTN_BROWN_BG,
                borderRadius = 8,
                borderWidth = 2,
                borderColor = BTN_BROWN_BORDER,
                onClick = function()
                    if GameState then GameState.ChangeState("PET") end
                end,
                children = {
                    UI.Label {
                        text = "取消",
                        fontSize = FONT_BTN,
                        fontColor = TEXT_LIGHT,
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
function PetEvolveScene.OnEnter()
    print("[PetEvolveScene] Enter")
    selectedPetIndex_ = PetManager.GetSelectedPetIndex()
    PetEvolveScene.RebuildUI()
end

function PetEvolveScene.RebuildUI()
    selectedPetIndex_ = PetManager.GetSelectedPetIndex()
    local pet = PetManager.GetPetAt(selectedPetIndex_)
    if not pet then
        local pets = PetManager.GetPets()
        if #pets > 0 then
            pet = pets[1]
            selectedPetIndex_ = 1
            PetManager.SetSelectedPetIndex(1)
        end
    end
    if not pet then
        ShowToast("暂无宠物，请先捕捉", "warning")
        if GameState then GameState.ChangeState("PET") end
        return
    end

    local mapBg = GetCurrentMapBg()
    local route = PetEvolveSystem.GetEvolveTarget(pet)
    local qColor = PetData.GetQualityColor(pet.quality or 1)

    -- 构建内容区子元素
    local contentChildren = {}

    if route then
        -- 小标题
        table.insert(contentChildren, UI.Label {
            text = "宠物进化",
            fontSize = FONT_SECTION + 1,
            fontColor = TEXT_DARK,
            fontWeight = "bold",
            textAlign = "center",
        })

        -- 左右对比卡片 + 中间箭头
        local evolvedStats = {
            maxHp    = (pet.maxHp or 0) + (route.bonus.maxHp or 0),
            attack   = (pet.attack or 0) + (route.bonus.attack or 0),
            defense  = (pet.defense or 0) + (route.bonus.defense or 0),
            magicAtk = (pet.magicAtk or 0) + (route.bonus.magicAtk or 0),
            speed    = (pet.speed or 0) + (route.bonus.speed or 0),
        }

        local evolvedQuality = math.min(6, (pet.quality or 1) + 1)
        local evolvedQColor = PetData.GetQualityColor(evolvedQuality)

        table.insert(contentChildren, UI.Panel {
            width = "100%",
            flexDirection = "row",
            alignItems = "center",
            gap = 4,
            children = {
                -- 当前宠物卡
                CreatePetCard(
                    "当前宠物",
                    pet.nickname or pet.name or "宠物",
                    pet.icon, pet.level or 1,
                    pet, qColor, false
                ),
                -- 箭头
                UI.Panel {
                    width = 28,
                    justifyContent = "center",
                    alignItems = "center",
                    children = {
                        UI.Label {
                            text = "→",
                            fontSize = 22,
                            fontColor = ARROW_COLOR,
                            fontWeight = "bold",
                        },
                    },
                },
                -- 进化后宠物卡
                CreatePetCard(
                    "进化后",
                    route.toName,
                    pet.icon, pet.level or 1,
                    evolvedStats, evolvedQColor, true
                ),
            },
        })

        -- 进化条件区
        table.insert(contentChildren, CreateEvolveConditions(pet, route))
    else
        -- 无进化路线
        table.insert(contentChildren, CreateNoRoutePanel(pet))
    end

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
                            PetTabHelper.CreateLeftTabs("PET_EVOLVE"),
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
                                                children = contentChildren,
                                            },
                                        },
                                    },
                                    -- 底部按钮
                                    CreateBottomButtons(pet, route),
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

function PetEvolveScene.OnExit()
    print("[PetEvolveScene] Exit")
    root_ = nil
end

function PetEvolveScene.OnUpdate(dt) end

return PetEvolveScene

-- ============================================================================
-- PetEnhanceScene.lua - 宠物强化界面（弹框式）
-- 参考图1:1还原：宠物卡 + 强化材料 + 进度条 + 成功率
-- ============================================================================

local UI = require("urhox-libs/UI")
local GameConfig = require "Config.GameConfig"
local MapConfig  = require "Config.MapConfig"
local PlayerData = require "Core.PlayerData"
local PetData    = require "Systems.PetData"
local PetManager = require "Systems.PetManager"
local AssetHelper = require "Core.AssetHelper"
local PetTabHelper = require "UI.PetTabHelper"
local ActionClient = require "network.ActionClient"

local C = GameConfig.Colors
local S = GameConfig.Sizes

---@class PetEnhanceScene
PetEnhanceScene = {}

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
local TEXT_GOLD       = {195, 150, 55, 255}
local CARD_BG         = {245, 238, 222, 255}
local CARD_BORDER     = {205, 185, 148, 255}
local SECTION_BG      = {238, 228, 208, 255}
local SECTION_BORDER  = {195, 172, 130, 255}
local BTN_GOLD_BG     = {215, 170, 55, 255}
local BTN_GOLD_BORDER = {185, 142, 35, 255}
local PROGRESS_BG     = {100, 75, 48, 255}
local PROGRESS_FILL   = {215, 170, 55, 255}
local PROGRESS_NODE   = {215, 185, 80, 255}
local DIVIDER_COLOR   = {195, 172, 130, 255}
local ITEM_ICON_BG    = {178, 155, 115, 255}
local ITEM_ICON_BORDER = {148, 125, 85, 255}
local CHECK_COLOR     = {180, 145, 55, 255}

-- 统一尺寸
local FONT_TITLE   = 20
local FONT_SECTION = 16
local FONT_BODY    = 14
local FONT_SMALL   = 12
local FONT_BTN     = 16
local TITLE_H      = 42

-- ============================================================================
-- 强化数据定义
-- ============================================================================
local ENHANCE_MAX_LEVEL = 12

--- 获取强化等级对应的属性加成百分比
local function GetEnhanceBonus(enhLevel)
    return {
        maxHp   = enhLevel * 5,
        attack  = enhLevel * 3,
        defense = enhLevel * 2,
        speed   = enhLevel * 1,
    }
end

--- 获取强化所需材料
local function GetEnhanceCost(enhLevel)
    local nextLevel = enhLevel + 1
    return {
        guiyuanlu = math.max(3, nextLevel * 2),    -- 超级归元露
        qianghuadan = 1,                            -- 宠物强化丹
    }
end

--- 获取强化成功率
local function GetSuccessRate(enhLevel)
    local rates = {100, 100, 95, 90, 85, 80, 75, 65, 55, 45, 35, 25}
    return rates[math.min(enhLevel + 1, #rates)]
end

--- 获取强化进度
local function GetEnhanceProgress(enhLevel)
    return math.min(100, math.floor((enhLevel / ENHANCE_MAX_LEVEL) * 100))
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
                text = "宠物强化",
                fontSize = FONT_TITLE,
                fontColor = TITLE_TEXT,
                fontWeight = "bold",
            },
            UI.Panel {
                position = "absolute",
                right = 6, top = 5,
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
-- 宠物信息卡片（参考图上半部分）
-- ============================================================================
local function CreatePetInfoCard(pet, enhLevel)
    local qColor = PetData.GetQualityColor(pet.quality or 1)

    return UI.Panel {
        width = "100%",
        backgroundColor = CARD_BG,
        borderRadius = 8,
        borderWidth = 1.5,
        borderColor = CARD_BORDER,
        padding = 12,
        flexDirection = "row",
        alignItems = "center",
        gap = 12,
        children = {
            -- 宠物头像
            UI.Panel {
                width = 80, height = 80,
                borderRadius = 8,
                borderWidth = 3,
                borderColor = qColor,
                backgroundColor = {35, 25, 18, 220},
                justifyContent = "center",
                alignItems = "center",
                overflow = "hidden",
                boxShadow = {
                    { x = 0, y = 2, blur = 8, spread = 0, color = {0, 0, 0, 60} },
                },
                children = {
                    UI.Panel {
                        width = 60, height = 60,
                        backgroundImage = pet.icon or "",
                        backgroundFit = "contain",
                    },
                },
            },
            -- 右侧信息
            UI.Panel {
                flex = 1,
                gap = 4,
                children = {
                    -- 名称 + 等级
                    UI.Panel {
                        flexDirection = "row",
                        alignItems = "baseline",
                        gap = 10,
                        children = {
                            UI.Label {
                                text = pet.nickname or pet.name or "未知",
                                fontSize = 18,
                                fontColor = qColor,
                                fontWeight = "bold",
                            },
                            UI.Label {
                                text = (pet.level or 1) .. "级",
                                fontSize = 18,
                                fontColor = TEXT_DARK,
                                fontWeight = "bold",
                            },
                        },
                    },
                    -- 等级小标
                    UI.Label {
                        text = "等级",
                        fontSize = FONT_SMALL,
                        fontColor = TEXT_BROWN,
                    },
                    -- 当前强化等级
                    UI.Panel {
                        flexDirection = "row",
                        alignItems = "baseline",
                        gap = 6,
                        children = {
                            UI.Label {
                                text = "当前强化等级：",
                                fontSize = FONT_BODY,
                                fontColor = TEXT_BROWN,
                            },
                            UI.Label {
                                text = "强化+" .. enhLevel,
                                fontSize = 18,
                                fontColor = TEXT_DARK,
                                fontWeight = "bold",
                            },
                        },
                    },
                },
            },
        },
    }
end

-- ============================================================================
-- 强化材料区域（参考图中间部分）
-- ============================================================================
local function CreateMaterialSection(pet, enhLevel)
    local cost = GetEnhanceCost(enhLevel)

    -- 分割线装饰
    local function Divider()
        return UI.Panel {
            width = "100%",
            flexDirection = "row",
            alignItems = "center",
            justifyContent = "center",
            gap = 8,
            marginVertical = 4,
            children = {
                UI.Panel { flex = 1, height = 1, backgroundColor = DIVIDER_COLOR },
                UI.Label { text = "◇", fontSize = 10, fontColor = DIVIDER_COLOR },
                UI.Panel { flex = 1, height = 1, backgroundColor = DIVIDER_COLOR },
            },
        }
    end

    -- 材料行：图标 + 名称 + 勾选/数量
    local function MaterialRow(iconText, iconBg, name, hasEnough, countText, isButton)
        local rightContent
        if isButton then
            rightContent = UI.Panel {
                paddingHorizontal = 16,
                paddingVertical = 8,
                backgroundColor = BTN_GOLD_BG,
                borderRadius = 6,
                borderWidth = 2,
                borderColor = BTN_GOLD_BORDER,
                justifyContent = "center",
                alignItems = "center",
                boxShadow = {
                    { x = 0, y = 2, blur = 6, spread = 0, color = {185, 142, 35, 80} },
                },
                onClick = function()
                    -- 执行强化
                    local petIdx = PetManager.GetSelectedPetIndex()
                    selectedPetIndex_ = petIdx
                    local p = PlayerData.GetPlayer()
                    if not p or not p.pets or not p.pets[petIdx] then
                        ShowToast("宠物数据异常", "error")
                        return
                    end
                    local thePet = p.pets[petIdx]
                    thePet.enhanceLevel = thePet.enhanceLevel or 0
                    if thePet.enhanceLevel >= ENHANCE_MAX_LEVEL then
                        ShowToast("已达最大强化等级！", "warning")
                        return
                    end
                    ActionClient.PetEnhance(petIdx, nil, function(ok, msg)
                        if ok then ShowToast(msg or "强化成功", "success") else ShowToast(msg or "强化失败", "error") end
                        PetEnhanceScene.RebuildUI()
                    end)
                end,
                children = {
                    UI.Label {
                        text = "开始强化",
                        fontSize = FONT_BTN,
                        fontColor = TEXT_DARK,
                        fontWeight = "bold",
                    },
                },
            }
        else
            rightContent = UI.Panel {
                flexDirection = "row",
                alignItems = "center",
                gap = 6,
                children = {
                    -- 勾选图标
                    UI.Panel {
                        width = 24, height = 24,
                        borderRadius = 12,
                        borderWidth = 2,
                        borderColor = CHECK_COLOR,
                        backgroundColor = hasEnough and CHECK_COLOR or {0,0,0,0},
                        justifyContent = "center",
                        alignItems = "center",
                        children = hasEnough and {
                            UI.Label { text = "✓", fontSize = 12, fontColor = {255,255,255,255}, fontWeight = "bold" },
                        } or {},
                    },
                    UI.Label {
                        text = countText,
                        fontSize = FONT_BODY + 2,
                        fontColor = TEXT_DARK,
                        fontWeight = "bold",
                    },
                },
            }
        end

        return UI.Panel {
            width = "100%",
            flexDirection = "row",
            alignItems = "center",
            paddingVertical = 8,
            paddingHorizontal = 4,
            gap = 10,
            children = {
                -- 材料图标
                UI.Panel {
                    width = 48, height = 48,
                    borderRadius = 8,
                    borderWidth = 2,
                    borderColor = ITEM_ICON_BORDER,
                    backgroundColor = iconBg,
                    justifyContent = "center",
                    alignItems = "center",
                    children = {
                        UI.Label {
                            text = iconText,
                            fontSize = 22,
                        },
                    },
                },
                -- 名称
                UI.Panel {
                    flex = 1,
                    children = {
                        UI.Label {
                            text = name,
                            fontSize = FONT_BODY + 1,
                            fontColor = TEXT_DARK,
                            fontWeight = "bold",
                        },
                    },
                },
                -- 右侧
                rightContent,
            },
        }
    end

    return UI.Panel {
        width = "100%",
        backgroundColor = SECTION_BG,
        borderRadius = 8,
        borderWidth = 1,
        borderColor = SECTION_BORDER,
        padding = 12,
        gap = 2,
        children = {
            -- 小标题
            Divider(),
            UI.Label {
                text = "强化材料",
                fontSize = FONT_SECTION,
                fontColor = TEXT_DARK,
                fontWeight = "bold",
                textAlign = "center",
                marginBottom = 4,
            },
            Divider(),
            -- 超级归元露
            MaterialRow(
                "💧", {95, 165, 195, 255},
                "超级归元露",
                true,
                "×" .. cost.guiyuanlu,
                false
            ),
            -- 分隔线
            UI.Panel { width = "100%", height = 1, backgroundColor = {215, 200, 170, 255}, marginVertical = 2 },
            -- 宠物强化丹 + 开始强化按钮
            MaterialRow(
                "💰", {185, 145, 65, 255},
                "宠物强化丹",
                false,
                "",
                true
            ),
        },
    }
end

-- ============================================================================
-- 强化进度条区域（参考图下方）
-- ============================================================================
local function CreateProgressSection(enhLevel)
    local progress = GetEnhanceProgress(enhLevel)
    local successRate = GetSuccessRate(enhLevel)

    return UI.Panel {
        width = "100%",
        backgroundColor = SECTION_BG,
        borderRadius = 8,
        borderWidth = 1,
        borderColor = SECTION_BORDER,
        padding = 12,
        gap = 8,
        children = {
            -- 强化进度标签
            UI.Panel {
                width = "100%",
                flexDirection = "row",
                justifyContent = "center",
                children = {
                    UI.Label {
                        text = "强化进度：" .. progress .. "%",
                        fontSize = FONT_BODY + 1,
                        fontColor = TEXT_DARK,
                        fontWeight = "bold",
                    },
                },
            },
            -- 进度条
            UI.Panel {
                width = "100%", height = 22,
                backgroundColor = PROGRESS_BG,
                borderRadius = 11,
                overflow = "hidden",
                borderWidth = 1.5,
                borderColor = {75, 55, 35, 255},
                children = {
                    UI.Panel {
                        width = tostring(math.max(2, progress)) .. "%",
                        height = "100%",
                        backgroundColor = PROGRESS_FILL,
                        borderRadius = 11,
                        justifyContent = "center",
                        alignItems = "flex-end",
                        paddingRight = 2,
                        children = {
                            -- 进度节点圆圈
                            UI.Panel {
                                width = 22, height = 22,
                                borderRadius = 11,
                                backgroundColor = PROGRESS_NODE,
                                borderWidth = 2,
                                borderColor = {255, 255, 255, 200},
                                justifyContent = "center",
                                alignItems = "center",
                                boxShadow = {
                                    { x = 0, y = 0, blur = 6, spread = 0, color = {215, 185, 80, 120} },
                                },
                                children = {
                                    UI.Label { text = "+", fontSize = 14, fontColor = {255,255,255,255}, fontWeight = "bold" },
                                },
                            },
                        },
                    },
                },
            },
            -- 当前成功率
            UI.Panel {
                width = "100%",
                flexDirection = "row",
                justifyContent = "center",
                marginTop = 2,
                children = {
                    UI.Label {
                        text = "当前成功率：" .. successRate .. "%",
                        fontSize = FONT_BODY,
                        fontColor = TEXT_BROWN,
                        fontWeight = "bold",
                    },
                },
            },
        },
    }
end

-- ============================================================================
-- 强化加成预览
-- ============================================================================
local function CreateBonusPreview(enhLevel)
    if enhLevel >= ENHANCE_MAX_LEVEL then
        return UI.Panel {
            width = "100%",
            padding = 10,
            alignItems = "center",
            children = {
                UI.Label {
                    text = "已达最大强化等级",
                    fontSize = FONT_BODY,
                    fontColor = TEXT_GOLD,
                    fontWeight = "bold",
                },
            },
        }
    end

    local nextBonus = GetEnhanceBonus(1)
    local bonusItems = {
        { label = "生命", value = "+" .. nextBonus.maxHp },
        { label = "攻击", value = "+" .. nextBonus.attack },
        { label = "防御", value = "+" .. nextBonus.defense },
        { label = "速度", value = "+" .. nextBonus.speed },
    }

    local bonusCols = {}
    for _, b in ipairs(bonusItems) do
        table.insert(bonusCols, UI.Panel {
            flex = 1,
            alignItems = "center",
            gap = 2,
            children = {
                UI.Label { text = b.label, fontSize = FONT_SMALL, fontColor = TEXT_BROWN },
                UI.Label { text = b.value, fontSize = FONT_BODY, fontColor = TEXT_GREEN, fontWeight = "bold" },
            },
        })
    end

    return UI.Panel {
        width = "100%",
        backgroundColor = SECTION_BG,
        borderRadius = 8,
        borderWidth = 1,
        borderColor = SECTION_BORDER,
        padding = 10,
        gap = 6,
        children = {
            UI.Label {
                text = "下次强化加成",
                fontSize = FONT_SMALL,
                fontColor = TEXT_BROWN,
                fontWeight = "bold",
                textAlign = "center",
            },
            UI.Panel {
                width = "100%",
                flexDirection = "row",
                children = bonusCols,
            },
        },
    }
end

-- ============================================================================
-- 场景生命周期
-- ============================================================================
function PetEnhanceScene.OnEnter()
    print("[PetEnhanceScene] Enter")
    selectedPetIndex_ = PetManager.GetSelectedPetIndex()
    PetEnhanceScene.RebuildUI()
end

function PetEnhanceScene.RebuildUI()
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
    local enhLevel = pet.enhanceLevel or 0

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
                            PetTabHelper.CreateLeftTabs("PET_ENHANCE"),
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
                                                gap = 10,
                                                children = {
                                                    -- 宠物信息卡
                                                    CreatePetInfoCard(pet, enhLevel),
                                                    -- 强化材料区域
                                                    CreateMaterialSection(pet, enhLevel),
                                                    -- 强化进度
                                                    CreateProgressSection(enhLevel),
                                                    -- 加成预览
                                                    CreateBonusPreview(enhLevel),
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

function PetEnhanceScene.OnExit()
    print("[PetEnhanceScene] Exit")
    root_ = nil
end

function PetEnhanceScene.OnUpdate(dt) end

return PetEnhanceScene

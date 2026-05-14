-- ============================================================================
-- TianXingScene.lua - 天地星系统界面（竖屏适配 + TianXingSystem对接）
-- 七星觉醒、星位升级、星辰属性预览
-- ============================================================================

local UI = require("urhox-libs/UI")
local GameConfig = require "Config.GameConfig"
local GameState = require "Core.GameState"
local PlayerData = require "Core.PlayerData"
local TianXingSystem = require "Systems.TianXingSystem"
local ActionClient = require "network.ActionClient"

local C = GameConfig.Colors

TianXingScene = {}
local root_ = nil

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
local PROGRESS_BG     = {200, 190, 170, 255}
local CARD_BORDER     = {205, 185, 148, 255}
local SECTION_BG      = {238, 228, 208, 255}
local SECTION_BORDER  = {195, 172, 130, 255}
local BTN_GOLD_BG     = {215, 170, 55, 255}
local BTN_GOLD_BORDER = {185, 142, 35, 255}
local STAR_ACTIVE     = {255, 200, 50, 255}
local STAR_INACTIVE   = {150, 130, 100, 255}

local FONT_TITLE   = 20
local FONT_SECTION = 16
local FONT_BODY    = 14
local FONT_SMALL   = 12
local FONT_BTN     = 14
local TITLE_H      = 42

local function ShowToast(msg, variant)
    UI.Toast.Show(msg, { variant = variant or "info" })
end

local function CreateTitleBar()
    return UI.Panel {
        width = "100%", height = TITLE_H,
        flexDirection = "row", alignItems = "center", justifyContent = "center",
        backgroundColor = TITLE_BG, borderBottomWidth = 2, borderColor = TITLE_BORDER,
        borderTopLeftRadius = 10, borderTopRightRadius = 10,
        children = {
            UI.Label { text = "天地星辰", fontSize = FONT_TITLE, color = TITLE_TEXT, fontWeight = "bold" },
            UI.Panel {
                position = "absolute", right = 6, top = 5,
                width = 32, height = 32, justifyContent = "center", alignItems = "center",
                borderRadius = 16, backgroundColor = CLOSE_BG, borderWidth = 2, borderColor = CLOSE_BORDER,
                onClick = function() GameState.ChangeState("MAIN_SCENE") end,
                children = { UI.Label { text = "X", fontSize = 14, color = {255,255,255,255}, fontWeight = "bold" } },
            },
        },
    }
end

local function CreateStarInfoHeader()
    local totalLevel = TianXingSystem.GetTotalStarsLevel()
    local slots = TianXingSystem.GetActivatedSlots()
    return UI.Panel {
        width = "100%", backgroundColor = CARD_BG, borderRadius = 8, borderWidth = 1.5, borderColor = CARD_BORDER,
        padding = 10, gap = 4,
        children = {
            UI.Label { text = "星辰之力", fontSize = FONT_SECTION, color = TEXT_GOLD, fontWeight = "bold", textAlign = "center" },
            UI.Panel {
                width = "100%", flexDirection = "row", justifyContent = "space-between",
                children = {
                    UI.Label { text = "总星级", fontSize = FONT_BODY, color = TEXT_BROWN },
                    UI.Label { text = totalLevel .. "星", fontSize = FONT_BODY, color = TEXT_GOLD, fontWeight = "bold" },
                },
            },
            UI.Panel {
                width = "100%", flexDirection = "row", justifyContent = "space-between",
                children = {
                    UI.Label { text = "已激活槽位", fontSize = FONT_BODY, color = TEXT_BROWN },
                    UI.Label { text = slots .. "/6", fontSize = FONT_BODY, color = TEXT_GREEN, fontWeight = "bold" },
                },
            },
        },
    }
end

local function CreateStarCard(starInfo)
    local isMaxLevel = starInfo.level >= starInfo.maxLevel
    local levelColor = starInfo.level > 0 and STAR_ACTIVE or STAR_INACTIVE

    return UI.Panel {
        width = "100%", backgroundColor = SECTION_BG, borderRadius = 8, borderWidth = 1, borderColor = SECTION_BORDER,
        padding = 10, gap = 6,
        children = {
            UI.Panel {
                width = "100%", flexDirection = "row", justifyContent = "space-between", alignItems = "center",
                children = {
                    UI.Label { text = starInfo.name, fontSize = FONT_SECTION, color = levelColor, fontWeight = "bold" },
                    UI.Label { text = "Lv." .. starInfo.level .. "/" .. starInfo.maxLevel, fontSize = FONT_BODY, color = TEXT_DARK, fontWeight = "bold" },
                },
            },
            UI.Label { text = starInfo.desc, fontSize = FONT_SMALL, color = TEXT_BROWN },
            UI.Panel {
                width = "100%", height = 8, backgroundColor = PROGRESS_BG, borderRadius = 4, overflow = "hidden",
                children = {
                    UI.Panel {
                        width = tostring(math.floor(starInfo.level / starInfo.maxLevel * 100)) .. "%",
                        height = "100%", backgroundColor = STAR_ACTIVE, borderRadius = 4,
                    },
                },
            },
            UI.Panel {
                width = "100%", alignItems = "center",
                children = {
                    UI.Panel {
                        width = "60%", height = 36, justifyContent = "center", alignItems = "center",
                        backgroundColor = isMaxLevel and {150,150,150,255} or BTN_GOLD_BG,
                        borderRadius = 6, borderWidth = 1.5,
                        borderColor = isMaxLevel and {120,120,120,255} or BTN_GOLD_BORDER,
                        onClick = function()
                            if isMaxLevel then ShowToast("已达最高等级", "info"); return end
                            ActionClient.TianXingLevelUp(starInfo.type, function(ok, msg)
                                if ok then ShowToast(msg, "success") else ShowToast(msg, "error") end
                                TianXingScene.RebuildUI()
                            end)
                        end,
                        children = { UI.Label { text = isMaxLevel and "已满级" or "升级", fontSize = FONT_BTN, color = TEXT_DARK, fontWeight = "bold" } },
                    },
                },
            },
        },
    }
end

function TianXingScene.OnEnter()
    print("[TianXingScene] Enter")
    TianXingScene.RebuildUI()
end

function TianXingScene.RebuildUI()
    local starsInfo = TianXingSystem.GetAllStarsInfo()
    local starCards = {}
    for _, info in ipairs(starsInfo) do
        table.insert(starCards, CreateStarCard(info))
    end

    root_ = UI.Panel {
        width = "100%", height = "100%",
        children = {
            UI.Panel {
                position = "absolute", left = 0, top = 0, right = 0, bottom = 0,
                backgroundColor = {20, 15, 10, 200},
            },
            UI.SafeAreaView {
                width = "100%", height = "100%",
                justifyContent = "center", alignItems = "center",
                children = {
                    UI.Panel {
                        width = "88%", maxHeight = "85%",
                        backgroundColor = PANEL_BG, borderRadius = 10, borderWidth = 2.5, borderColor = PANEL_BORDER,
                        overflow = "hidden",
                        children = {
                            CreateTitleBar(),
                            UI.ScrollView {
                                flex = 1, flexBasis = 0, width = "100%", scrollDirection = "vertical",
                                children = {
                                    UI.Panel {
                                        width = "100%", padding = 12, gap = 10,
                                        children = {
                                            CreateStarInfoHeader(),
                                            table.unpack(starCards),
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

function TianXingScene.OnExit()
    root_ = nil
end
function TianXingScene.OnUpdate(dt) end

return TianXingScene

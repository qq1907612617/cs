-- AscendScene.lua - 渡劫飞升界面（竖屏适配 + AscendManager对接）
local UI = require("urhox-libs/UI")
local GameState = require "Core.GameState"
local PlayerData = require "Core.PlayerData"
local AscendManager = require "Systems.AscendManager"
local ActionClient = require "network.ActionClient"

local AscendScene = {}
local root_ = nil

-- ==============================
-- 仙侠古卷配色
-- ==============================
local PANEL_BG        = {228, 215, 188, 255}
local PANEL_BORDER    = {135, 95, 48, 255}
local TITLE_BG        = {118, 78, 35, 255}
local TITLE_BORDER    = {90, 58, 25, 255}
local TITLE_TEXT      = {255, 245, 218, 255}
local CONTENT_BG      = {238, 228, 208, 255}
local CONTENT_BORDER  = {195, 172, 130, 255}
local TEXT_DARK       = {42, 28, 15, 255}
local TEXT_BROWN      = {88, 58, 32, 255}
local TEXT_LIGHT      = {255, 248, 228, 255}
local TEXT_GOLD       = {215, 185, 110, 255}
local BTN_GOLD_BG     = {215, 170, 55, 255}
local BTN_GOLD_BORDER = {185, 142, 35, 255}
local BTN_BROWN_BG    = {135, 92, 50, 255}
local BTN_BROWN_BORDER= {105, 68, 32, 255}
local BTN_TEXT        = {65, 38, 10, 255}
local CARD_BG         = {215, 195, 165, 220}
local CARD_BORDER     = {170, 145, 105, 150}
local CARD_SEL_BG     = {235, 210, 150, 255}
local CARD_SEL_BORDER = {195, 160, 80, 255}
local CLOSE_BG        = {180, 50, 35, 240}
local RED_TEXT        = {190, 60, 38, 255}
local GREEN_ONLINE    = {60, 180, 60, 255}
local DIVIDER_GOLD    = {215, 170, 55, 255}
local OVERLAY_BG      = {0, 0, 0, 120}

-- ==============================
-- 字体常量
-- ==============================
local FONT_TITLE     = 18
local FONT_SUBTITLE  = 15
local FONT_SECTION   = 14
local FONT_BODY      = 13
local FONT_BTN       = 14
local FONT_SMALL     = 11
local FONT_TINY      = 10

function AscendScene.ShowToast(m, v) if UI.ShowToast then UI.ShowToast(m, v or "info") end end
function AscendScene.OnEnter() AscendScene.RebuildUI() end
function AscendScene.OnExit() root_ = nil end
function AscendScene.OnUpdate(dt) end

function AscendScene.RebuildUI()
    root_ = nil
    local p = PlayerData.GetPlayer()
    local info = AscendManager.GetInfo(p)

    local trialCards = {}
    for i, trial in ipairs(AscendManager.TRIALS) do
        local done = i <= info.trialProgress
        local current = i == info.trialProgress + 1
        local statusText = done and "✅ 已通过" or (current and "当前挑战" or "🔒 未解锁")
        local bgColor = done and {200,230,200,220} or (current and {230,220,180,220} or CARD_BG)

        table.insert(trialCards, UI.Panel {
            width = "100%", padding = 10, marginBottom = 5,
            backgroundColor = bgColor, borderRadius = 8,
            borderWidth = 1.5,
            borderColor = done and {80,180,80,200} or (current and {215,185,110,200} or CARD_BORDER),
            children = {
                UI.Panel { flexDirection = "row", justifyContent = "space-between",
                    children = {
                        UI.Label { text = trial.name, fontSize = FONT_SECTION, fontColor = TEXT_DARK, fontWeight = "bold" },
                        UI.Label { text = statusText, fontSize = FONT_SMALL, fontColor = done and GREEN_ONLINE or (current and TEXT_GOLD or {140,120,100,255}) },
                    },
                },
                UI.Label { text = trial.desc .. " 道行要求:" .. trial.daoReq, fontSize = FONT_SMALL, fontColor = TEXT_BROWN, marginTop = 3 },
                not done and current and UI.Panel {
                    width = 88, height = 38, marginTop = 8,
                    justifyContent = "center", alignItems = "center",
                    backgroundColor = CLOSE_BG, borderRadius = 6,
                    onClick = function()
                        if p.level < AscendManager.ASCEND_LEVEL then
                            AscendScene.ShowToast("需要" .. AscendManager.ASCEND_LEVEL .. "级", "error"); return end
                        ActionClient.AscendTrial(function(ok, msg)
                            AscendScene.ShowToast(msg, ok and "success" or "error")
                        end)
                    end,
                    children = { UI.Label { text = "迎战天劫", fontSize = FONT_BTN, fontColor = TEXT_LIGHT, fontWeight = "bold" } },
                } or nil,
            },
        })
    end

    root_ = UI.Panel { width = "100%", height = "100%", backgroundColor = OVERLAY_BG,
        children = {
            UI.SafeAreaView { width = "100%", height = "100%", justifyContent = "center", alignItems = "center",
                children = {
                    UI.Panel {
                        width = "88%", maxHeight = "88%", backgroundColor = PANEL_BG, borderRadius = 10,
                        borderWidth = 2.5, borderColor = PANEL_BORDER, overflow = "hidden",
                        children = {
                            UI.Panel { width = "100%", height = 48,
                                flexDirection = "row", alignItems = "center", justifyContent = "center",
                                backgroundColor = TITLE_BG,
                                borderBottomWidth = 2, borderColor = TITLE_BORDER,
                                children = {
                                    UI.Panel { position = "absolute", left = 8, top = 6, width = 36, height = 36,
                                        justifyContent = "center", alignItems = "center", borderRadius = 18,
                                        backgroundColor = CLOSE_BG, borderWidth = 2, borderColor = {220,80,50,255},
                                        onClick = function() GameState.ChangeState("MAIN_SCENE") end,
                                        children = { UI.Label { text = "←", fontSize = 18, fontColor = TEXT_LIGHT, fontWeight = "bold" } },
                                    },
                                    UI.Label { text = info.ascended and "飞升仙人" or "渡劫飞升（130级）", fontSize = FONT_TITLE, fontColor = TITLE_TEXT, fontWeight = "bold" },
                                },
                            },
                            UI.Panel { width = "100%", padding = 10, backgroundColor = CONTENT_BG,
                                children = {
                                    info.ascended and
                                    UI.Panel { width = "100%", padding = 10, backgroundColor = {200,230,200,220}, borderRadius = 6,
                                        children = { UI.Label { text = "🎉 恭喜飞升仙界！属性大幅提升！", fontSize = FONT_BODY, fontColor = {60,140,60,255}, fontWeight = "bold", textAlign = "center" } },
                                    } or
                                    UI.Panel { width = "100%", padding = 10, backgroundColor = {230,220,180,180}, borderRadius = 6,
                                        children = { UI.Label { text = "等级 Lv." .. p.level .. "/" .. AscendManager.ASCEND_LEVEL .. "  道行 " .. (p.daoXing or 0), fontSize = FONT_BODY, fontColor = TEXT_BROWN } },
                                    },
                                },
                            },
                            UI.ScrollView { flex = 1, flexBasis = 0, width = "100%", scrollDirection = "vertical",
                                children = { UI.Panel { width = "100%", padding = 6, gap = 3, backgroundColor = CONTENT_BG, children = trialCards } },
                            },
                        },
                    },
                },
            },
        },
    }
    UI.SetRoot(root_, true)
end

return AscendScene

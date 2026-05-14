-- EscortScene.lua - 押镖界面（竖屏适配 + EscortManager对接）
local UI = require("urhox-libs/UI")
local GameState = require "Core.GameState"
local PlayerData = require "Core.PlayerData"
local EscortManager = require "Systems.EscortManager"
local ActionClient = require "network.ActionClient"

local EscortScene = {}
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
local CLOSE_BG        = {180, 50, 35, 240}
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

function EscortScene.ShowToast(m,v) if UI.ShowToast then UI.ShowToast(m,v or "info") end end
function EscortScene.OnEnter() EscortScene.RebuildUI() end
function EscortScene.OnExit() root_ = nil end
function EscortScene.OnUpdate(dt) end

function EscortScene.RebuildUI()
    root_ = nil
    local p = PlayerData.GetPlayer()
    if not p then EscortScene.ShowToast("无角色数据", "error"); return end
    local info = EscortManager.GetInfo(p)
    local levels = info.availableLevels or {}

    local cards = {}
    for _, lv in ipairs(levels) do
        local lvl = lv.cfg
        local canStart = not info.inProgress and (info.todayCount or 0) < info.maxPerDay
        table.insert(cards, UI.Panel {
            width = "100%", padding = 10, marginBottom = 5,
            backgroundColor = CARD_BG, borderRadius = 8, borderWidth = 1.5, borderColor = CARD_BORDER,
            flexDirection = "row", alignItems = "center", gap = 10,
            children = {
                UI.Panel { width = 40, height = 40, backgroundColor = {180,160,80,200}, borderRadius = 8,
                    justifyContent = "center", alignItems = "center",
                    children = { UI.Label { text = "🚚", fontSize = 18 } } },
                UI.Panel { flex = 1, gap = 2, children = {
                    UI.Label { text = lvl.name, fontSize = FONT_SECTION, fontColor = TEXT_DARK, fontWeight = "bold" },
                    UI.Label { text = lvl.desc .. "  Lv." .. lvl.levelReq .. "  押金" .. lvl.silverCost, fontSize = FONT_SMALL, fontColor = TEXT_BROWN },
                    UI.Label { text = "奖励倍率×" .. lvl.rewardMult, fontSize = FONT_SMALL, fontColor = {100,160,220,255} },
                }},
                UI.Panel { width = 56, height = 36, justifyContent = "center", alignItems = "center",
                    backgroundColor = canStart and BTN_GOLD_BG or {140,120,100,180}, borderRadius = 6,
                    onClick = function()
                        if info.inProgress then EscortScene.ShowToast("已有押镖进行中", "info"); return end
                        ActionClient.Request("escort_start", { levelIndex = lv.index }, function(ok, msg)
                            EscortScene.ShowToast(msg, ok and "success" or "error")
                            EscortScene.RebuildUI()
                        end)
                    end,
                    children = { UI.Label { text = "接镖", fontSize = FONT_BTN, fontColor = TEXT_LIGHT, fontWeight = "bold" } },
                },
            },
        })
    end

    local progressPanel = nil
    if info.inProgress then
        local route = info.currentRoute or {}
        local defeated = route.banditCount or 0
        local need = route.maxBandits or 0
        local canSubmit = need > 0 and defeated >= need
        progressPanel = UI.Panel { width = "100%", padding = 10,
            children = {
                UI.Panel { width = "100%", padding = 10, backgroundColor = {215,235,215,230}, borderRadius = 6,
                    children = {
                        UI.Label { text = "🚚 押镖进行中  " .. tostring(defeated) .. "/" .. tostring(need), fontSize = FONT_BODY, fontColor = {60,140,60,255}, fontWeight = "bold", marginBottom = 6 },
                        UI.Panel { width = "100%", flexDirection = "row", gap = 8, children = {
                            UI.Panel { flex = 1, height = 36, justifyContent = "center", alignItems = "center",
                                backgroundColor = CLOSE_BG, borderRadius = 6,
                                onClick = function()
                                    ActionClient.Request("escort_encounter", {}, function(ok, msg)
                                        EscortScene.ShowToast(msg, ok and "success" or "error")
                                        if ok then GameState.ChangeState("BATTLE") else EscortScene.RebuildUI() end
                                    end)
                                end,
                                children = { UI.Label { text = "遇敌", fontSize = FONT_SMALL, fontColor = TEXT_LIGHT, fontWeight = "bold" } },
                            },
                            UI.Panel { flex = 1, height = 36, justifyContent = "center", alignItems = "center",
                                backgroundColor = canSubmit and BTN_GOLD_BG or {140,120,100,180}, borderRadius = 6,
                                onClick = function()
                                    if not canSubmit then EscortScene.ShowToast("尚有劫匪未击退", "info"); return end
                                    ActionClient.EscortSubmit(function(ok, msg)
                                        EscortScene.ShowToast(msg, ok and "success" or "error")
                                        EscortScene.RebuildUI()
                                    end)
                                end,
                                children = { UI.Label { text = "交镖", fontSize = FONT_SMALL, fontColor = TEXT_LIGHT, fontWeight = "bold" } },
                            },
                        }},
                    },
                },
            },
        }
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
                                    UI.Label { text = "✦ 押镖护送 ✦", fontSize = FONT_TITLE, fontColor = TITLE_TEXT, fontWeight = "bold" },
                                },
                            },
                            progressPanel or UI.Panel { width = "100%", padding = 8, backgroundColor = CONTENT_BG,
                                children = {
                                    UI.Label { text = "今日" .. (info.todayCount or 0) .. "/" .. info.maxPerDay .. "次  累计" .. (info.totalEscorts or 0) .. "次",
                                        fontSize = FONT_BODY, fontColor = TEXT_BROWN },
                                },
                            },
                            UI.ScrollView { flex = 1, flexBasis = 0, width = "100%", scrollDirection = "vertical",
                                children = { UI.Panel { width = "100%", padding = 8, gap = 3, backgroundColor = CONTENT_BG, children = cards } },
                            },
                        },
                    },
                },
            },
        },
    }
    UI.SetRoot(root_, true)
end

return EscortScene

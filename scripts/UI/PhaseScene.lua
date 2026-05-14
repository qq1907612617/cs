-- ============================================================================
-- PhaseScene.lua - 相性点分配界面（杂货商人仙侠风）
-- 金木水火土，每级1点最高30点，真实属性加成到战斗
-- ============================================================================

local UI = require("urhox-libs/UI")
local GameState = require "Core.GameState"
local GameConfig = require "Config.GameConfig"
local PlayerData = require "Core.PlayerData"
local PhaseSystem = require "Systems.PhaseSystem"
local ActionClient = require "network.ActionClient"

local PhaseScene = {}

local root_ = nil

local PANEL_BG       = {228, 215, 188, 255}
local PANEL_BORDER   = {135, 95, 48, 255}
local TITLE_BG       = {118, 78, 35, 255}
local TITLE_TEXT     = {255, 245, 218, 255}
local TEXT_DARK      = {42, 28, 15, 255}
local TEXT_BROWN     = {88, 58, 32, 255}
local CONTENT_BG     = {238, 228, 208, 255}
local CONTENT_BORDER = {195, 172, 130, 255}
local CARD_BG        = {215, 195, 165, 220}
local CARD_BORDER    = {170, 145, 105, 150}
local BTN_GOLD       = {215, 170, 55, 255}
local BTN_GOLD_BORDER = {185, 142, 35, 255}

local FONT_TITLE = 20
local FONT_BODY  = 12
local FONT_SMALL = 11

local PHASES = {
    { key = "gold",   name = "金相性", icon = "⚡", color = {255, 215, 0, 255}, effect = "法攻+5/点", bgColor = {80, 70, 30, 100} },
    { key = "wood",   name = "木相性", icon = "🌿", color = {100, 200, 100, 255}, effect = "气血+20/点", bgColor = {30, 80, 30, 100} },
    { key = "water",  name = "水相性", icon = "💧", color = {80, 160, 240, 255}, effect = "防御+3/点", bgColor = {30, 50, 80, 100} },
    { key = "fire",   name = "火相性", icon = "🔥", color = {240, 120, 80, 255}, effect = "速度+2/点", bgColor = {80, 40, 30, 100} },
    { key = "earth",  name = "土相性", icon = "⛰", color = {180, 140, 80, 255}, effect = "物攻+5/点", bgColor = {60, 50, 30, 100} },
}

function PhaseScene.ShowToast(msg, variant)
    if UI.ShowToast then UI.ShowToast(msg, variant or "info") end
end

function PhaseScene.OnEnter()
    PhaseScene.RebuildUI()
end

function PhaseScene.OnExit()
    if root_ then root_:Destroy() end
end

function PhaseScene.OnUpdate(dt) end

function PhaseScene.RebuildUI()
    if root_ then root_:Destroy() end

    local p = PlayerData.GetPlayer()
    local info = PhaseSystem.GetInfo(p)
    local pa = info.allocated
    local canBreak, breakReason = PhaseSystem.CanBreakthrough(p)
    local realm = info.realm or { name = "炼气" }
    local nextRealm = info.nextRealm

    local phaseCards = {}
    for _, ph in ipairs(PHASES) do
        local val = pa[ph.key] or 0
        local canAdd = info.points > 0 and val < info.max

        table.insert(phaseCards, UI.Panel {
            width = "100%",
            padding = 8,
            marginBottom = 5,
            backgroundColor = CARD_BG,
            borderRadius = 8,
            borderWidth = 1.5,
            borderColor = CARD_BORDER,
            flexDirection = "row",
            alignItems = "center",
            gap = 8,
            children = {
                -- 图标
                UI.Panel {
                    width = 40, height = 40,
                    backgroundColor = ph.color,
                    borderRadius = 8,
                    justifyContent = "center", alignItems = "center",
                    children = { UI.Label { text = ph.icon, fontSize = 20 } },
                },
                -- 文字
                UI.Panel {
                    flex = 1, gap = 1,
                    children = {
                        UI.Label { text = ph.name, fontSize = 14, fontColor = TEXT_DARK, fontWeight = "bold" },
                        UI.Label { text = ph.effect, fontSize = 11, fontColor = TEXT_BROWN },
                    },
                },
                -- 数值
                UI.Label { text = val .. "/" .. info.max, fontSize = 14, fontColor = ph.color, fontWeight = "bold", width = 60, textAlign = "center" },
                -- +按钮
                UI.Panel {
                    width = 36, height = 36,
                    justifyContent = "center", alignItems = "center",
                    backgroundColor = canAdd and BTN_GOLD or {140, 120, 100, 180},
                    borderRadius = 6,
                    borderWidth = 1.5, borderColor = canAdd and BTN_GOLD_BORDER or {120, 100, 80, 150},
                    enabled = canAdd,
                    onClick = function()
                        if not canAdd then
                            if val >= info.max then
                                PhaseScene.ShowToast(ph.name .. "已达上限30点", "error")
                            else
                                PhaseScene.ShowToast("相性点不足", "error")
                            end
                            return
                        end
                        ActionClient.PhaseAllocate(ph.key, 1, function(ok, msg)
                            PhaseScene.ShowToast(msg, ok and "success" or "error")
                            if ok then PhaseScene.RebuildUI() end
                        end)
                    end,
                    children = { UI.Label { text = "+", fontSize = 18, fontColor = canAdd and {255,255,255,255} or {180,170,160,255}, fontWeight = "bold" } },
                },
            },
        })
    end

    root_ = UI.Panel {
        width = "100%", height = "100%",
        backgroundColor = PANEL_BG,
        children = {
            UI.SafeAreaView {
                width = "100%", height = "100%", flexDirection = "column",
                children = {
                    -- 标题
                    UI.Panel {
                        width = "100%", height = 44,
                        flexDirection = "row", alignItems = "center", justifyContent = "center",
                        backgroundGradient = { type = "linear", direction = "to-bottom",
                            from = {145, 100, 45, 255}, to = {90, 58, 25, 255} },
                        borderBottomWidth = 3, borderColor = {195, 155, 75, 255},
                        children = {
                            UI.Panel {
                                position = "absolute", left = 6, top = 6,
                                width = 34, height = 34,
                                justifyContent = "center", alignItems = "center",
                                borderRadius = 17,
                                backgroundColor = {178, 155, 115, 255},
                                borderWidth = 1.5, borderColor = {148, 125, 85, 255},
                                onClick = function() GameState.ChangeState("CHAR_INFO") end,
                                children = { UI.Label { text = "←", fontSize = 18, fontColor = {70, 48, 22, 255}, fontWeight = "bold" } },
                            },
                            UI.Label { text = "✦", fontSize = 14, fontColor = {215, 185, 110, 180}, marginRight = 6 },
                            UI.Label { text = "相性分配", fontSize = FONT_TITLE, fontColor = TITLE_TEXT, fontWeight = "bold" },
                            UI.Label { text = "✦", fontSize = 14, fontColor = {215, 185, 110, 180}, marginLeft = 6 },
                        },
                    },
                    -- 剩余相性点
                    UI.Panel {
                        width = "100%", paddingHorizontal = 10, paddingVertical = 6,
                        backgroundColor = CONTENT_BG,
                        children = {
                            UI.Panel {
                                width = "100%", padding = 8,
                                backgroundColor = {215, 195, 165, 200}, borderRadius = 6,
                                flexDirection = "row", justifyContent = "space-between", alignItems = "center",
                                children = {
                                    UI.Label { text = "剩余相性点", fontSize = 14, fontColor = TEXT_BROWN, fontWeight = "bold" },
                                    UI.Label { text = info.points .. " 点", fontSize = 16, fontColor = info.points > 0 and {255,200,50,255} or {140,120,100,255}, fontWeight = "bold" },
                                },
                            },
                        },
                    },
                    -- 当前境界/突破条件
                    UI.Panel {
                        width = "100%", paddingHorizontal = 10, paddingBottom = 6,
                        backgroundColor = CONTENT_BG,
                        children = {
                            UI.Panel {
                                width = "100%", padding = 8,
                                backgroundColor = {215, 195, 165, 200}, borderRadius = 6,
                                borderWidth = 1, borderColor = CONTENT_BORDER,
                                children = {
                                    UI.Panel { width = "100%", flexDirection = "row", justifyContent = "space-between", alignItems = "center", children = {
                                        UI.Label { text = "当前境界：" .. (realm.name or "炼气"), fontSize = 13, fontColor = TEXT_DARK, fontWeight = "bold" },
                                        UI.Label { text = "已分配 " .. (info.totalAllocated or 0) .. " 点", fontSize = 12, fontColor = TEXT_BROWN },
                                    }},
                                    UI.Label { text = nextRealm and ("突破至" .. nextRealm.name .. "：等级" .. nextRealm.levelReq .. " 道行" .. nextRealm.daoReq .. " 铜钱" .. nextRealm.copper) or "已达最高境界", fontSize = 11, fontColor = TEXT_BROWN, marginTop = 4 },
                                    nextRealm and UI.Panel {
                                        width = "100%", height = 32, marginTop = 6,
                                        justifyContent = "center", alignItems = "center",
                                        backgroundColor = canBreak and {200, 80, 60, 255} or {140, 120, 100, 180},
                                        borderRadius = 6, borderWidth = 1.5,
                                        borderColor = canBreak and {220, 120, 80, 255} or {120, 100, 80, 150},
                                        onClick = function()
                                            if not canBreak then PhaseScene.ShowToast(breakReason or "条件不足", "error"); return end
                                            local ok, msg = PhaseSystem.Breakthrough(p)
                                            PhaseScene.ShowToast(msg, ok and "success" or "error")
                                            if ok then PhaseScene.RebuildUI() end
                                        end,
                                        children = { UI.Label { text = canBreak and "突破境界" or (breakReason or "条件不足"), fontSize = 12, fontColor = {255,255,255,255}, fontWeight = "bold" } },
                                    } or nil,
                                },
                            },
                        },
                    },
                    -- 相性列表
                    UI.Panel {
                        flex = 1, flexBasis = 0, width = "100%",
                        marginHorizontal = 6, marginBottom = 6,
                        backgroundColor = PANEL_BORDER,
                        borderRadius = 8, borderWidth = 2, borderColor = CONTENT_BORDER,
                        children = {
                            UI.ScrollView {
                                flex = 1, flexBasis = 0, width = "100%", scrollDirection = "vertical",
                                children = {
                                    UI.Panel { width = "100%", padding = 6, gap = 2, backgroundColor = CONTENT_BG, children = phaseCards },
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

return PhaseScene

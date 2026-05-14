-- ============================================================================
-- JewelryScene.lua - 首饰装备/合成界面（杂货商人仙侠风）
-- 项链/玉佩/手镯 装备卸下合成
-- ============================================================================

local UI = require("urhox-libs/UI")
local GameState = require "Core.GameState"
local GameConfig = require "Config.GameConfig"
local PlayerData = require "Core.PlayerData"
local JewelryManager = require "Systems.JewelryManager"
local ActionClient = require "network.ActionClient"
local InventoryManager = require "Systems.InventoryManager"

local JewelryScene = {}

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
local FONT_TITLE     = 20

local SLOT_NAMES = { necklace = "项链", jade_pendant = "玉佩", bracelet = "手镯" }
local SLOT_ICONS = { necklace = "📿", jade_pendant = "💎", bracelet = "📯" }
local SLOT_COLORS = { necklace = {220, 180, 80, 255}, jade_pendant = {80, 200, 80, 255}, bracelet = {220, 120, 80, 255} }

function JewelryScene.ShowToast(msg, v)
    if UI.ShowToast then UI.ShowToast(msg, v or "info") end
end

function JewelryScene.OnEnter()
    JewelryScene.RebuildUI()
end

function JewelryScene.OnExit()
    if root_ then root_:Destroy() end
end
function JewelryScene.OnUpdate(dt) end

function JewelryScene.RebuildUI()
    if root_ then root_:Destroy() end
    local p = PlayerData.GetPlayer()
    local jewelry = p.jewelry or {}

    local slots = {}
    for _, slotKey in ipairs(JewelryManager.JEWELRY_SLOTS) do
        local item = jewelry[slotKey]
        local sname = SLOT_NAMES[slotKey] or slotKey
        local color = SLOT_COLORS[slotKey] or TEXT_BROWN

        local statsText = ""
        if item and item.baseStats then
            local parts = {}
            for k, v in pairs(item.baseStats) do parts[#parts+1] = k .. "+" .. v end
            statsText = table.concat(parts, " ")
        end

        table.insert(slots, UI.Panel {
            width = "100%", padding = 8, marginBottom = 5,
            backgroundColor = item and {220, 235, 210, 230} or CARD_BG,
            borderRadius = 8, borderWidth = 1.5,
            borderColor = item and {80, 180, 80, 180} or CARD_BORDER,
            flexDirection = "row", alignItems = "center", gap = 8,
            children = {
                UI.Panel { width = 40, height = 40, backgroundColor = color, borderRadius = 8,
                    justifyContent = "center", alignItems = "center",
                    children = { UI.Label { text = SLOT_ICONS[slotKey] or "?", fontSize = 20 } },
                },
                UI.Panel { flex = 1, gap = 1, children = {
                    UI.Panel { flexDirection = "row", justifyContent = "space-between",
                        children = {
                            UI.Label { text = sname, fontSize = 13, fontColor = TEXT_DARK, fontWeight = "bold" },
                            UI.Label { text = item and item.name or "空", fontSize = 12, fontColor = item and color or {140,120,100,255} },
                        },
                    },
                    UI.Label { text = item and statsText or "未装备", fontSize = 10, fontColor = TEXT_BROWN },
                }},
                UI.Panel {
                    width = 50, height = 30,
                    justifyContent = "center", alignItems = "center",
                    backgroundColor = item and {180,80,80,255} or BTN_GOLD,
                    borderRadius = 4, borderWidth = 1, borderColor = BTN_GOLD_BORDER,
                    onClick = function()
                        if item then
                            ActionClient.Request("jewelry_unequip", { slot = slotKey }, function(ok, msg)
                                JewelryScene.ShowToast(msg or (ok and "已卸下" or "卸下失败"), ok and "success" or "error")
                                if ok then JewelryScene.RebuildUI() end
                            end)
                        else
                            JewelryScene.ShowToast("请从背包中选择首饰装备", "info")
                        end
                    end,
                    children = {
                        UI.Label { text = item and "卸下" or "空", fontSize = 10, fontColor = {255,255,255,255}, fontWeight = "bold" },
                    },
                },
            },
        })
    end

    -- 背包首饰列表（可装备）
    local bagJewelry = {}
    if p.bag then
        for i = #p.bag, 1, -1 do
            local slot = p.bag[i]
            local jItem = slot and InventoryManager.GetSlotItem(slot) or nil
            if jItem and JewelryManager.JEWELRY_NAMES[jItem.slot] then
                local item = jItem
                local sname = SLOT_NAMES[item.slot] or item.slot
                local color = SLOT_COLORS[item.slot] or TEXT_BROWN

                local statsText = ""
                if item.baseStats then
                    local parts = {}
                    for k, v in pairs(item.baseStats) do parts[#parts+1] = k .. "+" .. v end
                    statsText = table.concat(parts, " ")
                end

                table.insert(bagJewelry, UI.Panel {
                    width = "100%", padding = 6, marginBottom = 3,
                    backgroundColor = {235, 225, 205, 230}, borderRadius = 6,
                    borderWidth = 1, borderColor = {185, 165, 135, 180},
                    flexDirection = "row", alignItems = "center", gap = 6,
                    children = {
                        UI.Label { text = SLOT_ICONS[item.slot] or "?", fontSize = 16 },
                        UI.Panel { flex = 1, gap = 1, children = {
                            UI.Label { text = item.name .. " (" .. sname .. ")", fontSize = 12, fontColor = TEXT_DARK, fontWeight = "bold" },
                            UI.Label { text = statsText, fontSize = 10, fontColor = TEXT_BROWN },
                        }},
                        UI.Panel {
                            width = 50, height = 28,
                            justifyContent = "center", alignItems = "center",
                            backgroundColor = BTN_GOLD, borderRadius = 4,
                            onClick = function()
                                ActionClient.Request("jewelry_equip", { bagIndex = i }, function(ok, msg)
                                    JewelryScene.ShowToast(msg or (ok and "装备成功" or "装备失败"), ok and "success" or "error")
                                    if ok then JewelryScene.RebuildUI() end
                                end)
                            end,
                            children = { UI.Label { text = "装备", fontSize = 10, fontColor = {255,255,255,255}, fontWeight = "bold" } },
                        },
                    },
                })
            end
        end
    end

    root_ = UI.Panel {
        width = "100%", height = "100%", backgroundColor = PANEL_BG,
        children = {
            UI.SafeAreaView { width = "100%", height = "100%", flexDirection = "column", children = {
                -- 标题
                UI.Panel { width = "100%", height = 44, flexDirection = "row", alignItems = "center", justifyContent = "center",
                    backgroundGradient = { type = "linear", direction = "to-bottom", from = {145, 100, 45, 255}, to = {90, 58, 25, 255} },
                    borderBottomWidth = 3, borderColor = {195, 155, 75, 255},
                    children = {
                        UI.Panel { position = "absolute", left = 6, top = 6, width = 34, height = 34,
                            justifyContent = "center", alignItems = "center", borderRadius = 17,
                            backgroundColor = {178, 155, 115, 255}, borderWidth = 1.5, borderColor = {148, 125, 85, 255},
                            onClick = function() GameState.ChangeState("BAG") end,
                            children = { UI.Label { text = "←", fontSize = 18, fontColor = {70, 48, 22, 255}, fontWeight = "bold" } },
                        },
                        UI.Label { text = "✦", fontSize = 14, fontColor = {215, 185, 110, 180}, marginRight = 6 },
                        UI.Label { text = "首饰（项链/玉佩/手镯）", fontSize = FONT_TITLE, fontColor = TITLE_TEXT, fontWeight = "bold" },
                        UI.Label { text = "✦", fontSize = 14, fontColor = {215, 185, 110, 180}, marginLeft = 6 },
                    },
                },
                -- 已装备
                UI.Panel { width = "100%", padding = 6, backgroundColor = CONTENT_BG, children = slots },
                -- 分隔
                UI.Panel { width = "100%", paddingHorizontal = 10, paddingVertical = 4, backgroundColor = CONTENT_BG,
                    children = {
                        UI.Panel { width = "100%", height = 1, backgroundColor = {180, 160, 130, 200} },
                    },
                },
                UI.Panel { width = "100%", paddingHorizontal = 8, backgroundColor = CONTENT_BG,
                    children = {
                        UI.Label { text = "背包首饰" .. (#bagJewelry > 0 and " ("..#bagJewelry.."件)" or " (无)"), fontSize = 12, fontColor = TEXT_BROWN, fontWeight = "bold" },
                    },
                },
                -- 背包列表
                UI.Panel { flex = 1, flexBasis = 0, width = "100%", marginHorizontal = 6, marginBottom = 6,
                    backgroundColor = PANEL_BORDER, borderRadius = 8, borderWidth = 2, borderColor = CONTENT_BORDER,
                    children = {
                        UI.ScrollView { flex = 1, flexBasis = 0, width = "100%", scrollDirection = "vertical",
                            children = { UI.Panel { width = "100%", padding = 6, gap = 2, backgroundColor = CONTENT_BG,
                                children = #bagJewelry > 0 and bagJewelry or { UI.Panel { width = "100%", padding = 20, alignItems = "center",
                                    children = { UI.Label { text = "背包中没有首饰", fontSize = 12, fontColor = {140,120,100,255} } } } }
                            } },
                        },
                    },
                },
            }},
        },
    }
end

return JewelryScene

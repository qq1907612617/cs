-- ============================================================================
-- DungeonScene.lua - 日常副本界面（杂货商人仙侠风）
-- 兰若寺/黑风洞/烈火涧/镇邪冢 每天1次
-- ============================================================================

local UI = require("urhox-libs/UI")
local GameState = require "Core.GameState"
local PlayerData = require "Core.PlayerData"
local DungeonManager = require "Systems.DungeonManager"
local ActionClient = require "network.ActionClient"

local DungeonScene = {}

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
local BTN_GOLD       = {215, 170, 55, 255}

function DungeonScene.ShowToast(msg, v)
    if UI.ShowToast then UI.ShowToast(msg, v or "info") end
end

function DungeonScene.OnEnter()
    DungeonScene.RebuildUI()
end

function DungeonScene.OnExit()
    if root_ then root_:Destroy() end
end
function DungeonScene.OnUpdate(dt) end

function DungeonScene.RebuildUI()
    if root_ then root_:Destroy() end
    local p = PlayerData.GetPlayer()
    if not p then DungeonScene.ShowToast("无角色数据", "error"); return end
    local status = DungeonManager.GetStatus(p)

    local cards = {}
    for dgId, dg in pairs(DungeonManager.DUNGEONS) do
        local st = status[dgId] or {}
        local canEnter = p.level >= dg.levelReq and not st.doneToday
        local statusText = st.doneToday and "今日已通关" or (p.level >= dg.levelReq and "可挑战" or "等级不足")
        local statusColor = st.doneToday and {140,120,100,255} or (p.level >= dg.levelReq and {80,200,80,255} or {200,100,100,255})

        table.insert(cards, UI.Panel {
            width = "100%", padding = 8, marginBottom = 5,
            backgroundColor = CARD_BG, borderRadius = 8,
            borderWidth = 1.5, borderColor = canEnter and {180,140,80,200} or {170,145,105,150},
            flexDirection = "row", alignItems = "center", gap = 8,
            children = {
                UI.Panel { width = 42, height = 42, backgroundColor = {150,100,60,200}, borderRadius = 8,
                    justifyContent = "center", alignItems = "center",
                    children = { UI.Label { text = dg.icon, fontSize = 20 } },
                },
                UI.Panel { flex = 1, gap = 1, children = {
                    UI.Panel { flexDirection = "row", justifyContent = "space-between",
                        children = {
                            UI.Label { text = dg.name, fontSize = 14, fontColor = TEXT_DARK, fontWeight = "bold" },
                            UI.Label { text = "Lv." .. dg.levelReq, fontSize = 11, fontColor = TEXT_BROWN },
                        },
                    },
                    UI.Label { text = dg.desc, fontSize = 10, fontColor = TEXT_BROWN },
                    UI.Label { text = "通关 " .. (st.totalClears or 0) .. "次", fontSize = 10, fontColor = {140,120,100,255} },
                }},
                UI.Panel { width = 60, height = 32,
                    justifyContent = "center", alignItems = "center",
                    backgroundColor = canEnter and BTN_GOLD or {140,120,100,180},
                    borderRadius = 4, borderWidth = 1, borderColor = {185,142,35,200},
                    onClick = function()
                        if st.doneToday then DungeonScene.ShowToast("今日已通关", "info"); return end
                        if p.level < dg.levelReq then DungeonScene.ShowToast("需要" .. dg.levelReq .. "级", "error"); return end
                        ActionClient.Request("dungeon_enter", { dungeonId = dgId }, function(ok, msg)
                            if ok then
                                GameState.ChangeState("BATTLE")
                            else
                                DungeonScene.ShowToast(msg or "无法进入", "error")
                            end
                            DungeonScene.RebuildUI()
                        end)
                    end,
                    children = {
                        UI.Label { text = statusText, fontSize = 10, fontColor = (canEnter or st.doneToday) and {255,255,255,255} or {180,170,160,255}, fontWeight = "bold" },
                    },
                },
            },
        })
    end

    root_ = UI.Panel {
        width = "100%", height = "100%", backgroundColor = PANEL_BG,
        children = {
            UI.SafeAreaView { width = "100%", height = "100%", flexDirection = "column", children = {
                UI.Panel { width = "100%", height = 44, flexDirection = "row", alignItems = "center", justifyContent = "center",
                    backgroundGradient = { type = "linear", direction = "to-bottom", from = {145, 100, 45, 255}, to = {90, 58, 25, 255} },
                    borderBottomWidth = 3, borderColor = {195, 155, 75, 255},
                    children = {
                        UI.Panel { position = "absolute", left = 6, top = 6, width = 34, height = 34,
                            justifyContent = "center", alignItems = "center", borderRadius = 17,
                            backgroundColor = {178, 155, 115, 255}, borderWidth = 1.5, borderColor = {148, 125, 85, 255},
                            onClick = function() GameState.ChangeState("MAIN_SCENE") end,
                            children = { UI.Label { text = "←", fontSize = 18, fontColor = {70, 48, 22, 255}, fontWeight = "bold" } },
                        },
                        UI.Label { text = "✦", fontSize = 14, fontColor = {215, 185, 110, 180}, marginRight = 6 },
                        UI.Label { text = "日常副本（75级开启）", fontSize = 20, fontColor = TITLE_TEXT, fontWeight = "bold" },
                        UI.Label { text = "✦", fontSize = 14, fontColor = {215, 185, 110, 180}, marginLeft = 6 },
                    },
                },
                UI.Panel { width = "100%", padding = 6, backgroundColor = CONTENT_BG, children = {
                    UI.Label { text = "每天可挑战1次，击败副本Boss获得大量经验、道行和稀有装备", fontSize = 11, fontColor = TEXT_BROWN },
                }},
                UI.Panel { flex = 1, flexBasis = 0, width = "100%", marginHorizontal = 6, marginBottom = 6,
                    backgroundColor = PANEL_BORDER, borderRadius = 8, borderWidth = 2, borderColor = {195,172,130,255},
                    children = {
                        UI.ScrollView { flex = 1, flexBasis = 0, width = "100%",
                            children = { UI.Panel { width = "100%", padding = 6, gap = 2, backgroundColor = CONTENT_BG, children = cards } },
                        },
                    },
                },
            }},
        },
    }
    UI.SetRoot(root_, true)
end

return DungeonScene

-- TeamScene.lua - 组队界面（竖屏适配 + TeamManager对接）
local UI = require("urhox-libs/UI")
local GameState = require "Core.GameState"
local PlayerData = require "Core.PlayerData"
local TeamManager = require "Systems.TeamManager"
local ActionClient = require "network.ActionClient"

local TeamScene = {}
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

function TeamScene.ShowToast(m, v) if UI.ShowToast then UI.ShowToast(m, v or "info") end end
function TeamScene.OnEnter() TeamScene.RebuildUI() end
function TeamScene.OnExit() root_ = nil end
function TeamScene.OnUpdate(dt) end

function TeamScene.RebuildUI()
    root_ = nil
    local p = PlayerData.GetPlayer()
    local team = TeamManager.GetTeamInfo(p)
    local children = {}

    if team then
        table.insert(children, UI.Panel {
            width = "100%", padding = 10, marginBottom = 6,
            backgroundColor = CONTENT_BG, borderRadius = 8, borderWidth = 1.5, borderColor = CONTENT_BORDER,
            flexDirection = "row", justifyContent = "space-between", alignItems = "center",
            children = {
                UI.Label { text = "队伍 (" .. #team.members .. "/" .. team.maxSize .. ")", fontSize = FONT_SECTION, fontColor = TEXT_DARK, fontWeight = "bold" },
                UI.Label { text = "队长：" .. team.leader, fontSize = FONT_SMALL, fontColor = TEXT_BROWN },
            },
        })

        for _, m in ipairs(team.members) do
            local isLeader = m.isLeader
            table.insert(children, UI.Panel {
                width = "100%", padding = 8, marginBottom = 4,
                backgroundColor = CONTENT_BG, borderRadius = 6, borderWidth = 1.5,
                borderColor = isLeader and TEXT_GOLD or CONTENT_BORDER,
                flexDirection = "row", alignItems = "center", gap = 8,
                children = {
                    UI.Panel { width = 36, height = 36, borderRadius = 18,
                        backgroundColor = isLeader and TEXT_GOLD or {160,130,90,200},
                        justifyContent = "center", alignItems = "center",
                        children = { UI.Label { text = isLeader and "队" or "员", fontSize = 15, fontColor = TEXT_LIGHT } },
                    },
                    UI.Panel { flex = 1, children = {
                        UI.Label { text = m.name .. (isLeader and " (队长)" or ""), fontSize = FONT_BODY, fontColor = TEXT_DARK, fontWeight = "bold" },
                        UI.Label { text = "Lv." .. (m.level or "?") .. " " .. (m.element or ""), fontSize = FONT_SMALL, fontColor = TEXT_BROWN },
                    }},
                    (not isLeader and p.teamData and p.teamData.isLeader) and
                    UI.Panel { width = 40, height = 32, justifyContent = "center", alignItems = "center",
                        backgroundColor = CLOSE_BG, borderRadius = 6,
                        onClick = function()
                            ActionClient.Request("team_kick", { memberName = m.name }, function(ok, msg)
                                TeamScene.ShowToast(msg, ok and "success" or "error")
                                TeamScene.RebuildUI()
                            end)
                        end,
                        children = { UI.Label { text = "踢", fontSize = FONT_SMALL, fontColor = TEXT_LIGHT, fontWeight = "bold" } },
                    } or nil,
                },
            })
        end

        if #team.members < team.maxSize then
            table.insert(children, UI.Label { text = "-- 邀请队友 --", fontSize = FONT_BODY, fontColor = TEXT_DARK, fontWeight = "bold", textAlign = "center", marginTop = 4, marginBottom = 4 })
        end

        table.insert(children, UI.Panel {
            width = "100%", height = 38, marginTop = 6,
            backgroundColor = CLOSE_BG, borderRadius = 6, borderWidth = 1.5, borderColor = {220,80,50,255},
            justifyContent = "center", alignItems = "center",
            onClick = function()
                ActionClient.Request("team_leave", {}, function(ok, msg)
                    TeamScene.ShowToast(msg, ok and "success" or "error")
                    TeamScene.RebuildUI()
                end)
            end,
            children = { UI.Label { text = "退出队伍", fontSize = FONT_SECTION, fontColor = TEXT_LIGHT, fontWeight = "bold" } },
        })
    else
        table.insert(children, UI.Panel {
            width = "100%", padding = 12, marginBottom = 6,
            backgroundColor = CONTENT_BG, borderRadius = 8, borderWidth = 1.5, borderColor = CONTENT_BORDER,
            children = {
                UI.Label { text = "组队系统", fontSize = FONT_SECTION, fontColor = TEXT_DARK, fontWeight = "bold", textAlign = "center", marginBottom = 5 },
                UI.Label { text = "最多5人组队，组队战斗获得额外加成", fontSize = FONT_SMALL, fontColor = TEXT_BROWN, textAlign = "center" },
                UI.Label { text = "队伍加成：每人增加全队5%属性", fontSize = FONT_SMALL, fontColor = TEXT_BROWN, textAlign = "center" },
            },
        })
        table.insert(children, UI.Panel {
            width = "100%", height = 40, marginBottom = 5,
            justifyContent = "center", alignItems = "center",
            backgroundColor = BTN_GOLD_BG, borderRadius = 6, borderWidth = 1.5, borderColor = BTN_GOLD_BORDER,
            onClick = function()
                ActionClient.Request("team_create", {}, function(ok, msg)
                    TeamScene.ShowToast(msg, ok and "success" or "error")
                    TeamScene.RebuildUI()
                end)
            end,
            children = { UI.Label { text = "创建队伍", fontSize = FONT_SECTION, fontColor = BTN_TEXT, fontWeight = "bold" } },
        })
    end

    table.insert(children, UI.Panel {
        width = "100%", height = 38, marginTop = 6,
        backgroundColor = BTN_BROWN_BG, borderRadius = 6, borderWidth = 1.5, borderColor = BTN_BROWN_BORDER,
        justifyContent = "center", alignItems = "center",
        onClick = function() GameState.ChangeState("MAIN_SCENE") end,
        children = { UI.Label { text = "返回", fontSize = FONT_SECTION, fontColor = TEXT_LIGHT, fontWeight = "bold" } },
    })

    root_ = UI.Panel { width = "100%", height = "100%", justifyContent = "center", alignItems = "center",
        backgroundColor = OVERLAY_BG,
        children = {
            UI.Panel { width = "88%", maxHeight = "88%", backgroundColor = PANEL_BG, borderRadius = 12,
                borderWidth = 2.5, borderColor = PANEL_BORDER, overflow = "hidden",
                children = {
                    UI.Panel { width = "100%", height = 48, backgroundColor = TITLE_BG,
                        justifyContent = "center", alignItems = "center",
                        children = { UI.Label { text = team and "队伍管理" or "组队系统", fontSize = FONT_TITLE, fontColor = TITLE_TEXT, fontWeight = "bold" } },
                    },
                    UI.ScrollView { flex = 1, flexBasis = 0, width = "100%", scrollDirection = "vertical",
                        children = { UI.Panel { width = "100%", padding = 10, children = children } },
                    },
                },
            },
        },
    }
    UI.SetRoot(root_, true)
end

return TeamScene

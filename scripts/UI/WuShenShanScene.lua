-- ============================================================================
-- WuShenShanScene.lua - 五神山修仙界面（竖屏适配 + WuShenShanSystem对接）
-- 金山/木山/水山/火山/土山 修炼突破
-- ============================================================================

local UI = require("urhox-libs/UI")
local GameState = require "Core.GameState"
local PlayerData = require "Core.PlayerData"
local WuShenShanSystem = require "Systems.WuShenShanSystem"
local ActionClient = require "network.ActionClient"

local WuShenShanScene = {}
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
local TEXT_MUTED      = {128, 106, 78, 255}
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

local MOUNT_ORDER = { "gold", "wood", "water", "fire", "earth" }
local MOUNT_COLORS = {
    gold = {255, 215, 0, 255}, wood = {100, 200, 100, 255},
    water = {80, 160, 240, 255}, fire = {240, 120, 80, 255}, earth = {180, 140, 80, 255},
}
local MOUNT_ICONS = { gold = "⚡", wood = "🌿", water = "💧", fire = "🔥", earth = "⛰" }
local MOUNT_BG = {
    gold = {80, 60, 20, 80}, wood = {30, 80, 30, 80},
    water = {30, 50, 80, 80}, fire = {80, 40, 30, 80}, earth = {60, 50, 30, 80},
}

function WuShenShanScene.ShowToast(msg, v) if UI.ShowToast then UI.ShowToast(msg, v or "info") end end
function WuShenShanScene.OnEnter() WuShenShanScene.RebuildUI() end
function WuShenShanScene.OnExit() root_ = nil end
function WuShenShanScene.OnUpdate(dt) end

function WuShenShanScene.RebuildUI()
    root_ = nil
    local p = PlayerData.GetPlayer()
    local status = WuShenShanSystem.GetStatus(p)
    if not status then status = {} end

    local mountCards = {}
    for _, mid in ipairs(MOUNT_ORDER) do
        local mt = WuShenShanSystem.MOUNTAINS[mid]
        if mt then
            local st = status[mid] or { level = 0, lingqi = 0, maxLingqi = 100, canLevelUp = false, tasksDone = 0 }
            local color = MOUNT_COLORS[mid] or {180,150,100,255}
            local bgColor = MOUNT_BG[mid] or {60,50,30,80}
            local icon = MOUNT_ICONS[mid] or "?"
            local canDo = p.level >= mt.levelReq and st.level < WuShenShanSystem.MAX_MOUNT_LEVEL

            table.insert(mountCards, UI.Panel {
                width = "100%", padding = 10, marginBottom = 6,
                backgroundColor = CARD_BG, borderRadius = 8,
                borderWidth = 1.5, borderColor = color,
                flexDirection = "row", alignItems = "center", gap = 10,
                children = {
                    UI.Panel {
                        width = 44, height = 44,
                        backgroundColor = bgColor, borderRadius = 8,
                        justifyContent = "center", alignItems = "center",
                        borderWidth = 2, borderColor = {color[1], color[2], color[3], 200},
                        children = { UI.Label { text = icon, fontSize = 24 } },
                    },
                    UI.Panel { flex = 1, gap = 3, children = {
                        UI.Panel { flexDirection = "row", justifyContent = "space-between",
                            children = {
                                UI.Label { text = mt.name, fontSize = FONT_SECTION, fontColor = TEXT_DARK, fontWeight = "bold" },
                                UI.Label { text = "Lv." .. st.level .. "/" .. WuShenShanSystem.MAX_MOUNT_LEVEL, fontSize = FONT_BODY, fontColor = color, fontWeight = "bold" },
                            },
                        },
                        UI.Panel { width = "100%", height = 12, backgroundColor = {200,180,150,200}, borderRadius = 6,
                            children = {
                                UI.Panel { width = tostring(st.lingqi / math.max(1, st.maxLingqi) * 100) .. "%",
                                    height = "100%", backgroundColor = color, borderRadius = 6 },
                            },
                        },
                        UI.Panel { flexDirection = "row", justifyContent = "space-between",
                            children = {
                                UI.Label { text = "灵气 " .. st.lingqi .. "/" .. st.maxLingqi .. "  任务" .. (st.tasksDone or 0), fontSize = FONT_SMALL, fontColor = TEXT_BROWN },
                                UI.Label { text = mt.effect .. "+" .. st.totalStatGain, fontSize = FONT_SMALL, fontColor = color },
                            },
                        },
                    }},
                    UI.Panel { gap = 6, children = {
                        UI.Panel { width = 56, height = 34,
                            justifyContent = "center", alignItems = "center",
                            backgroundColor = canDo and BTN_GOLD_BG or {140,120,100,180},
                            borderRadius = 6, borderWidth = 1, borderColor = BTN_GOLD_BORDER,
                            onClick = function()
                                if not canDo then
                                    if p.level < mt.levelReq then
                                        WuShenShanScene.ShowToast("需要" .. mt.levelReq .. "级", "error")
                                    else
                                        WuShenShanScene.ShowToast(mt.name .. "已满级", "info")
                                    end
                                    return
                                end
                                ActionClient.Request("wushenshan_train", { mountainId = mid }, function(ok, msg)
                                    WuShenShanScene.ShowToast(msg, ok and "success" or "error")
                                    if ok then WuShenShanScene.RebuildUI() end
                                end)
                            end,
                            children = { UI.Label { text = "修炼", fontSize = FONT_BTN, fontColor = canDo and TEXT_LIGHT or {180,170,160,255}, fontWeight = "bold" } },
                        },
                        st.canLevelUp and UI.Panel { width = 56, height = 34,
                            justifyContent = "center", alignItems = "center",
                            backgroundColor = CLOSE_BG, borderRadius = 6,
                            onClick = function()
                                ActionClient.Request("wushenshan_levelup", { mountainId = mid }, function(ok, msg)
                                    WuShenShanScene.ShowToast(msg, ok and "success" or "error")
                                    if ok then WuShenShanScene.RebuildUI() end
                                end)
                            end,
                            children = { UI.Label { text = "突破", fontSize = FONT_BTN, fontColor = TEXT_LIGHT, fontWeight = "bold" } },
                        } or nil,
                    }},
                },
            })
        end -- if mt
    end -- for loop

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
                                    UI.Label { text = "五神山修仙（50级开启）", fontSize = FONT_TITLE, fontColor = TITLE_TEXT, fontWeight = "bold" },
                                },
                            },
                            UI.Panel { width = "100%", padding = 10, backgroundColor = CONTENT_BG,
                                children = {
                                    UI.Label {
                                        text = "在五座神山修炼，击败灵兽获得灵气，灵气满后可突破升级获得永久属性加成",
                                        fontSize = FONT_SMALL, fontColor = TEXT_BROWN, whiteSpace = "normal",
                                    },
                                },
                            },
                            UI.ScrollView { flex = 1, flexBasis = 0, width = "100%", scrollDirection = "vertical",
                                children = { UI.Panel { width = "100%", padding = 8, gap = 3, backgroundColor = CONTENT_BG, children = mountCards } },
                            },
                        },
                    },
                },
            },
        },
    }
    UI.SetRoot(root_, true)
end

return WuShenShanScene

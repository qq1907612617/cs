-- WuDaoScene.lua - 悟道界面（竖屏适配 + WuDaoManager对接）
local UI = require("urhox-libs/UI")
local GameState = require "Core.GameState"
local PlayerData = require "Core.PlayerData"
local WuDaoManager = require "Systems.WuDaoManager"
local ActionClient = require "network.ActionClient"

local WuDaoScene = {}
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
local OVERLAY_BG      = {0, 0, 0, 120}
local GREEN_ONLINE    = {60, 180, 60, 255}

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

function WuDaoScene.ShowToast(m, v) if UI.ShowToast then UI.ShowToast(m, v or "info") end end
function WuDaoScene.OnEnter() WuDaoScene.RebuildUI() end
function WuDaoScene.OnExit() root_ = nil end
function WuDaoScene.OnUpdate(dt) end

function WuDaoScene.RebuildUI()
    root_ = nil
    local p = PlayerData.GetPlayer()
    local info = WuDaoManager.GetInfo(p)
    local children = {}

    table.insert(children, UI.Panel {
        width = "100%", padding = 10, marginBottom = 6,
        backgroundColor = CONTENT_BG, borderRadius = 8, borderWidth = 1.5, borderColor = CONTENT_BORDER,
        children = {
            UI.Label { text = "悟道系统·参悟天道", fontSize = FONT_SECTION, fontColor = TEXT_DARK, fontWeight = "bold", textAlign = "center", marginBottom = 3 },
            UI.Label { text = "已悟道：" .. (info.comprehensionCount or 0) .. "次", fontSize = FONT_SMALL, fontColor = TEXT_BROWN, textAlign = "center" },
        },
    })

    for _, tier in ipairs(WuDaoManager.DaoTiers) do
        local comprehended = info.comprehendedTiers and info.comprehendedTiers[tier.id]
        local canComprehend, reason = WuDaoManager.CanComprehend(p, tier.id)
        local bonusText = "攻+" .. tier.bonus.attack .. " 防+" .. tier.bonus.defense .. " 血+" .. tier.bonus.maxHp .. " 速+" .. tier.bonus.speed

        table.insert(children, UI.Panel {
            width = "100%", padding = 8, marginBottom = 4,
            backgroundColor = CONTENT_BG, borderRadius = 6, borderWidth = 1.5,
            borderColor = comprehended and {100,200,100,200} or CONTENT_BORDER,
            flexDirection = "row", alignItems = "center", gap = 6,
            children = {
                UI.Panel { width = 40, height = 40, borderRadius = 20,
                    backgroundColor = comprehended and {100,180,100,200} or {160,130,90,200},
                    justifyContent = "center", alignItems = "center",
                    children = { UI.Label { text = comprehended and "悟" or (tier.id):sub(5,6), fontSize = 15, fontColor = TEXT_LIGHT } },
                },
                UI.Panel { flex = 1, gap = 2, children = {
                    UI.Label { text = tier.name .. "（Lv." .. tier.levelReq .. "）", fontSize = FONT_BODY, fontColor = TEXT_DARK, fontWeight = "bold" },
                    UI.Label { text = tier.desc, fontSize = FONT_TINY, fontColor = TEXT_BROWN },
                    UI.Label { text = bonusText, fontSize = FONT_TINY, fontColor = {100,150,200,255} },
                }},
                UI.Panel { width = 56, height = 36, justifyContent = "center", alignItems = "center",
                    backgroundColor = comprehended and {140,120,100,180} or (canComprehend and BTN_GOLD_BG or {160,140,120,200}), borderRadius = 6,
                    onClick = function()
                        if comprehended then WuDaoScene.ShowToast("已领悟", "info"); return end
                        ActionClient.Request("wudao_comprehend", { tierId = tier.id }, function(ok, msg)
                            WuDaoScene.ShowToast(msg, ok and "success" or "error")
                            if ok then WuDaoScene.RebuildUI() end
                        end)
                    end,
                    children = { UI.Label { text = comprehended and "已悟" or "领悟", fontSize = FONT_SMALL, fontColor = TEXT_LIGHT, fontWeight = "bold" } },
                },
            },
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
                        children = { UI.Label { text = "悟道", fontSize = FONT_TITLE, fontColor = TITLE_TEXT, fontWeight = "bold" } },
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

return WuDaoScene

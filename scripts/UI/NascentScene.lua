-- NascentScene.lua - 飞升元婴界面（竖屏适配 + NascentManager对接）
local UI = require("urhox-libs/UI")
local GameState = require "Core.GameState"
local PlayerData = require "Core.PlayerData"
local NascentManager = require "Systems.NascentManager"
local ActionClient = require "network.ActionClient"

local NascentScene = {}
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

function NascentScene.ShowToast(m, v) if UI.ShowToast then UI.ShowToast(m, v or "info") end end
function NascentScene.OnEnter() NascentScene.RebuildUI() end
function NascentScene.OnExit() root_ = nil end
function NascentScene.OnUpdate(dt) end

function NascentScene.RebuildUI()
    root_ = nil
    local p = PlayerData.GetPlayer()
    local info = NascentManager.GetInfo(p)
    local opened = info and info.opened
    local children = {}

    if opened then
        local gradeCfg = NascentManager.NascentGrade[info.grade] or NascentManager.NascentGrade[1]
        local expProgress = info.cultivateExpNext > 0 and (info.cultivateExp or 0) / info.cultivateExpNext or 0

        children = {
            UI.Panel {
                width = "100%", padding = 12, marginBottom = 6,
                backgroundColor = CONTENT_BG, borderRadius = 8, borderWidth = 1.5, borderColor = CONTENT_BORDER,
                children = {
                    UI.Label { text = gradeCfg.name or "元婴", fontSize = FONT_SUBTITLE, fontColor = TEXT_GOLD, fontWeight = "bold", textAlign = "center", marginBottom = 5 },
                    UI.Label { text = "修炼等级：Lv." .. (info.cultivateLevel or 1), fontSize = FONT_BODY, fontColor = TEXT_DARK, textAlign = "center" },
                    UI.Panel { width = "100%", height = 10, marginVertical = 6, backgroundColor = {180,160,130,200}, borderRadius = 5,
                        children = { UI.Panel { width = math.floor(expProgress * 100) .. "%", height = "100%", backgroundColor = BTN_GOLD_BG, borderRadius = 5 } },
                    },
                    UI.Label { text = "修炼经验：" .. (info.cultivateExp or 0) .. "/" .. (info.cultivateExpNext or 200), fontSize = FONT_SMALL, fontColor = TEXT_BROWN, textAlign = "center" },
                },
            },
            UI.Panel {
                width = "100%", padding = 8, marginBottom = 5,
                backgroundColor = CONTENT_BG, borderRadius = 6, borderWidth = 1, borderColor = CONTENT_BORDER,
                children = {
                    UI.Label { text = "元婴属性加成", fontSize = FONT_BODY, fontColor = TEXT_DARK, fontWeight = "bold", marginBottom = 4 },
                    UI.Label { text = "攻击+" .. (info.attackBonus or 0), fontSize = FONT_SMALL, fontColor = {200,80,50,255} },
                    UI.Label { text = "防御+" .. (info.defenseBonus or 0), fontSize = FONT_SMALL, fontColor = {50,120,200,255} },
                    UI.Label { text = "生命+" .. (info.maxHpBonus or 0), fontSize = FONT_SMALL, fontColor = {80,200,80,255} },
                },
            },
            UI.Panel {
                width = "100%", height = 40, marginBottom = 5,
                justifyContent = "center", alignItems = "center",
                backgroundColor = BTN_GOLD_BG, borderRadius = 6, borderWidth = 1.5, borderColor = BTN_GOLD_BORDER,
                onClick = function()
                    ActionClient.Request("nascent_cultivate", {}, function(ok, msg)
                        if ok then NascentScene.ShowToast(msg or "修炼成功", "success") else NascentScene.ShowToast(msg or "修炼失败", "error") end
                        NascentScene.RebuildUI()
                    end)
                end,
                children = { UI.Label { text = "修炼元婴（铜钱" .. NascentManager.CULTIVATE_COST_COPPER .. "）", fontSize = FONT_SECTION, fontColor = BTN_TEXT, fontWeight = "bold" } },
            },
        }
    else
        local canOpen, reason = NascentManager.CanOpen(p)
        children = {
            UI.Panel {
                width = "100%", padding = 12, marginBottom = 6,
                backgroundColor = CONTENT_BG, borderRadius = 8, borderWidth = 1.5, borderColor = CONTENT_BORDER,
                children = {
                    UI.Label { text = "飞升元婴", fontSize = FONT_SECTION, fontColor = TEXT_DARK, fontWeight = "bold", textAlign = "center", marginBottom = 5 },
                    UI.Label { text = "渡劫飞升后可开启元婴系统", fontSize = FONT_SMALL, fontColor = TEXT_BROWN, textAlign = "center" },
                    UI.Label { text = "需要等级：飞升后" .. NascentManager.NASCENT_LEVEL_REQ .. "级", fontSize = FONT_SMALL, fontColor = TEXT_BROWN, textAlign = "center" },
                    UI.Label { text = "开启费用：铜钱" .. NascentManager.OPEN_COST_COPPER .. "  银元宝" .. NascentManager.OPEN_COST_SILVER, fontSize = FONT_SMALL, fontColor = TEXT_BROWN, textAlign = "center" },
                },
            },
            UI.Panel {
                width = "100%", height = 40, marginBottom = 5,
                justifyContent = "center", alignItems = "center",
                backgroundColor = canOpen and BTN_GOLD_BG or {140,120,100,180}, borderRadius = 6, borderWidth = 1.5, borderColor = BTN_GOLD_BORDER,
                onClick = function()
                    if not canOpen then NascentScene.ShowToast(reason or "条件不足", "warning"); return end
                    ActionClient.Request("nascent_open", {}, function(ok, msg)
                        if ok then NascentScene.ShowToast(msg or "开启成功", "success") else NascentScene.ShowToast(msg or "开启失败", "error") end
                        NascentScene.RebuildUI()
                    end)
                end,
                children = { UI.Label { text = "开启元婴", fontSize = FONT_SECTION, fontColor = canOpen and BTN_TEXT or {180,160,140,255}, fontWeight = "bold" } },
            },
        }
    end

    table.insert(children, UI.Panel {
        width = "100%", height = 38, marginTop = 6,
        justifyContent = "center", alignItems = "center",
        backgroundColor = BTN_BROWN_BG, borderRadius = 6, borderWidth = 1.5, borderColor = BTN_BROWN_BORDER,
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
                        children = { UI.Label { text = opened and "元婴修炼" or "飞升元婴", fontSize = FONT_TITLE, fontColor = TITLE_TEXT, fontWeight = "bold" } },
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

return NascentScene

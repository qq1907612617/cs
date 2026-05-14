-- ZhengDaoScene.lua - 证道殿界面（竖屏适配 + ZhengDaoManager对接）
local UI = require("urhox-libs/UI")
local GameState = require "Core.GameState"
local PlayerData = require "Core.PlayerData"
local ZhengDaoManager = require "Systems.ZhengDaoManager"
local BattleManager = require "Battle.BattleManager"
local ActionClient = require "network.ActionClient"

local ZhengDaoScene = {}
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

function ZhengDaoScene.ShowToast(m, v) if UI.ShowToast then UI.ShowToast(m, v or "info") end end
function ZhengDaoScene.OnEnter() ZhengDaoScene.RebuildUI() end
function ZhengDaoScene.OnExit() root_ = nil end
function ZhengDaoScene.OnUpdate(dt) end

function ZhengDaoScene.RebuildUI()
    root_ = nil
    local p = PlayerData.GetPlayer()
    local info = ZhengDaoManager.GetInfo(p)
    local children = {}

    table.insert(children, UI.Panel {
        width = "100%", padding = 10, marginBottom = 6,
        backgroundColor = CONTENT_BG, borderRadius = 8, borderWidth = 1.5, borderColor = CONTENT_BORDER,
        children = {
            UI.Label { text = "证道殿（本门派等级段挑战）", fontSize = FONT_SECTION, fontColor = TEXT_DARK, fontWeight = "bold", textAlign = "center", marginBottom = 3 },
            UI.Label { text = (info.currentTitle and info.currentTitle ~= "") and "当前称号：" .. info.currentTitle or "暂无称号", fontSize = FONT_SMALL, fontColor = TEXT_BROWN, textAlign = "center" },
            UI.Label { text = "每天1次  挑战成功获得门派称号", fontSize = FONT_SMALL, fontColor = TEXT_BROWN, textAlign = "center" },
        },
    })

    for _, tier in ipairs(ZhengDaoManager.LevelTiers) do
        local cleared = info.clearedTiers and info.clearedTiers[tier.id]
        local canChallenge = not cleared
        local titleName = (ZhengDaoManager.TITLE_NAMES[tier.id] or {})[1] or ""

        table.insert(children, UI.Panel {
            width = "100%", padding = 8, marginBottom = 4,
            backgroundColor = CONTENT_BG, borderRadius = 6, borderWidth = 1.5,
            borderColor = cleared and {100,200,100,200} or CONTENT_BORDER,
            flexDirection = "row", alignItems = "center", gap = 8,
            children = {
                UI.Panel { width = 40, height = 40, borderRadius = 8,
                    backgroundColor = cleared and {100,180,100,200} or {160,130,90,200},
                    justifyContent = "center", alignItems = "center",
                    children = { UI.Label { text = cleared and "✓" or "战", fontSize = 16, fontColor = TEXT_LIGHT } },
                },
                UI.Panel { flex = 1, gap = 2, children = {
                    UI.Label { text = tier.name .. "（Lv." .. tier.levelReq .. "~" .. tier.levelMax .. "）", fontSize = FONT_BODY, fontColor = TEXT_DARK, fontWeight = "bold" },
                    UI.Label { text = "称号：" .. titleName, fontSize = FONT_SMALL, fontColor = TEXT_BROWN },
                }},
                UI.Panel { width = 56, height = 36, justifyContent = "center", alignItems = "center",
                    backgroundColor = canChallenge and BTN_GOLD_BG or {140,120,100,180}, borderRadius = 6,
                    onClick = function()
                        if cleared then ZhengDaoScene.ShowToast("已通过该等级段", "info"); return end
                        local can, reason = ZhengDaoManager.CanChallenge(p, tier.id)
                        if not can then ZhengDaoScene.ShowToast(reason, "error"); return end
                        local enemy = ZhengDaoManager.BuildEnemy(p, tier.id)
                        if not enemy then return end
                        local playerUnit = PlayerData.CreatePlayerUnit(p)
                        if not playerUnit then return end
                        BattleManager.StartBattle({playerUnit}, {enemy}, "main_city", "zhengdao")
                        BattleManager.AddOnFinish(function(victory)
                            if victory then
                                ActionClient.Request("zhengdao_victory", { tierId = tier.id }, function(ok, msg)
                                    ZhengDaoScene.ShowToast(msg or "胜利！", ok and "success" or "error")
                                    ZhengDaoScene.RebuildUI()
                                end)
                            else
                                ActionClient.Request("zhengdao_defeat", { tierId = tier.id }, function(ok, msg)
                                    ZhengDaoScene.ShowToast(msg or "战斗失败", ok and "success" or "error")
                                    ZhengDaoScene.RebuildUI()
                                end)
                            end
                        end)
                        GameState.ChangeState("BATTLE")
                    end,
                    children = { UI.Label { text = cleared and "已过" or "挑战", fontSize = FONT_SMALL, fontColor = TEXT_LIGHT, fontWeight = "bold" } },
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
                        children = { UI.Label { text = "证道殿", fontSize = FONT_TITLE, fontColor = TITLE_TEXT, fontWeight = "bold" } },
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

return ZhengDaoScene

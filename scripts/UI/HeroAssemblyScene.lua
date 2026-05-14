-- HeroAssemblyScene.lua - 英雄会界面（仙侠古卷风格）
local UI = require("urhox-libs/UI")
local GameState = require "Core.GameState"
local PlayerData = require "Core.PlayerData"
local HeroAssemblyManager = require "Systems.HeroAssemblyManager"
local BattleManager = require "Battle.BattleManager"
local ElementConfig = require "Config.ElementConfig"
local ActionClient = require "network.ActionClient"

local HeroAssemblyScene = {}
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

function HeroAssemblyScene.ShowToast(m,v) if UI.ShowToast then UI.ShowToast(m,v or "info") end end
function HeroAssemblyScene.OnEnter() HeroAssemblyScene.RebuildUI() end
function HeroAssemblyScene.OnExit() if root_ then root_:Destroy() end end
function HeroAssemblyScene.OnUpdate(dt) end

function HeroAssemblyScene.RebuildUI()
    if root_ then root_:Destroy() end
    local p = PlayerData.GetPlayer()
    local info = HeroAssemblyManager.GetInfo(p)
    local statues = HeroAssemblyManager.GetStatues()
    local wins = info.winCount or 0
    local children = {}

    table.insert(children, UI.Panel { width="100%", padding=10, marginBottom=5,
        backgroundColor=CONTENT_BG, borderRadius=8, borderWidth=1.5, borderColor=CONTENT_BORDER,
        children={
            UI.Label { text="英雄会（全服混合职业）", fontSize=FONT_SECTION, fontColor=TEXT_DARK, fontWeight="bold", textAlign="center", marginBottom=3 },
            UI.Label { text="连胜："..wins.."场  称号："..(info.currentTitle or "无"), fontSize=FONT_SMALL, fontColor=TEXT_BROWN, textAlign="center" },
            UI.Label { text="每天1次  需要Lv."..HeroAssemblyManager.LEVEL_REQ, fontSize=FONT_SMALL, fontColor=TEXT_BROWN, textAlign="center" },
        }
    })

    table.insert(children, UI.Label { text="-- 称号列表 --", fontSize=FONT_SECTION, fontColor=TEXT_DARK, fontWeight="bold", textAlign="center", marginBottom=4 })
    for _, t in ipairs(HeroAssemblyManager.HeroTitles) do
        local has = wins >= t.winReq
        table.insert(children, UI.Panel { width="100%", padding=6, marginBottom=3,
            backgroundColor=CONTENT_BG, borderRadius=6, borderWidth=1, borderColor=has and {100,200,100,200} or CONTENT_BORDER,
            flexDirection="row", justifyContent="space-between",
            children={
                UI.Label { text=t.name, fontSize=FONT_SMALL, fontColor=has and GREEN_ONLINE or TEXT_DARK, fontWeight=has and "bold" or "normal" },
                UI.Label { text="需"..t.winReq.."胜 攻+"..t.atkBonus.." 血+"..t.hpBonus, fontSize=FONT_TINY, fontColor=TEXT_BROWN },
            }
        })
    end

    if #statues > 0 then
        table.insert(children, UI.Label { text="-- 英雄雕像 --", fontSize=FONT_SECTION, fontColor=TEXT_DARK, fontWeight="bold", textAlign="center", marginTop=4, marginBottom=4 })
        for i, st in ipairs(statues) do
            if i > 10 then break end
            table.insert(children, UI.Panel { width="100%", padding=6, marginBottom=3,
                backgroundColor=CONTENT_BG, borderRadius=6, borderWidth=1, borderColor=CONTENT_BORDER,
                flexDirection="row", alignItems="center", gap=6,
                children={
                    UI.Label { text="No."..i, fontSize=FONT_SMALL, fontColor=TEXT_BROWN, width=32 },
                    UI.Label { text=st.playerName, fontSize=FONT_SECTION, fontColor=TEXT_DARK, fontWeight="bold", flex=1 },
                    UI.Label { text="Lv."..st.level, fontSize=FONT_SMALL, fontColor=TEXT_BROWN, width=44 },
                }
            })
        end
    end

    table.insert(children, UI.Panel { width="100%", height=40, marginTop=6,
        justifyContent="center", alignItems="center",
        backgroundColor=BTN_GOLD_BG, borderRadius=6, borderWidth=1.5, borderColor=BTN_GOLD_BORDER,
        onClick=function()
            local can, reason = HeroAssemblyManager.CanChallenge(p)
            if not can then HeroAssemblyScene.ShowToast(reason,"error"); return end
            local sts = HeroAssemblyManager.GetStatues()
            local target = #sts > 0 and sts[math.random(math.min(#sts, 5))] or nil
            local enemy = HeroAssemblyManager.BuildEnemy(target)
            if not enemy then return end
            BattleManager.StartBattle(PlayerData.CreatePlayerUnit(p), {enemy}, "main_city")
            BattleManager.SetOnFinish(function(victory)
                if victory then
                    ActionClient.Request("hero_assembly_victory", {}, function(ok, msg)
                        HeroAssemblyScene.ShowToast(msg or "群英大会胜利", ok and "success" or "error")
                        HeroAssemblyScene.RebuildUI()
                    end)
                else
                    ActionClient.Request("hero_assembly_defeat", {}, function(ok, msg)
                        HeroAssemblyScene.ShowToast(msg or "群英大会失败", ok and "success" or "error")
                        HeroAssemblyScene.RebuildUI()
                    end)
                end
            end)
            GameState.ChangeState("BATTLE")
        end,
        children={ UI.Label { text="挑战英雄会", fontSize=FONT_BTN, fontColor=BTN_TEXT, fontWeight="bold" } }
    })

    table.insert(children, UI.Panel { width="100%", height=38, marginTop=6,
        backgroundColor=BTN_BROWN_BG, borderRadius=6, borderWidth=1.5, borderColor=BTN_BROWN_BORDER,
        justifyContent="center", alignItems="center",
        onClick=function() GameState.ChangeState("MAIN_SCENE") end,
        children={ UI.Label { text="返回", fontSize=FONT_SECTION, fontColor=TEXT_LIGHT, fontWeight="bold" } }
    })

    root_ = UI.Panel { width="100%", height="100%", justifyContent="center", alignItems="center", backgroundColor=OVERLAY_BG,
        children={ UI.Panel { width="88%", maxWidth=380, backgroundColor=PANEL_BG, borderRadius=12, borderWidth=2.5, borderColor=PANEL_BORDER, overflow="hidden",
            children={
                UI.Panel { width="100%", height=48, backgroundColor=TITLE_BG, justifyContent="center", alignItems="center",
                    children={ UI.Label { text="英雄会", fontSize=FONT_TITLE, fontColor=TITLE_TEXT, fontWeight="bold" } }
                },
                UI.ScrollView { width="100%", maxHeight=440, scrollDirection="vertical",
                    children={ UI.Panel { width="100%", padding=10, children=children } }
                },
            }
        }}
    }
    UI.SetRoot(root_, true)
end

return HeroAssemblyScene

-- MapGuardianScene.lua - 地图守护神界面（仙侠古卷风格）
local UI = require("urhox-libs/UI")
local GameState = require "Core.GameState"
local PlayerData = require "Core.PlayerData"
local MapGuardianManager = require "Systems.MapGuardianManager"
local BattleManager = require "Battle.BattleManager"
local ActionClient = require "network.ActionClient"

local MapGuardianScene = {}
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

function MapGuardianScene.ShowToast(m,v) if UI.ShowToast then UI.ShowToast(m,v or "info") end end
function MapGuardianScene.OnEnter() MapGuardianScene.RebuildUI() end
function MapGuardianScene.OnExit() if root_ then root_:Destroy() end end
function MapGuardianScene.OnUpdate(dt) end

function MapGuardianScene.RebuildUI()
    if root_ then root_:Destroy() end
    local p = PlayerData.GetPlayer()
    local info = MapGuardianManager.GetInfo(p)
    local children = {}

    table.insert(children, UI.Panel { width="100%", padding=10, marginBottom=5,
        backgroundColor=CONTENT_BG, borderRadius=8, borderWidth=1.5, borderColor=CONTENT_BORDER,
        children={
            UI.Label { text="地图守护神", fontSize=FONT_SECTION, fontColor=TEXT_DARK, fontWeight="bold", textAlign="center", marginBottom=3 },
            UI.Label { text="挑战成功成为地图守护神  每天3次", fontSize=FONT_SMALL, fontColor=TEXT_BROWN, textAlign="center" },
            UI.Label { text="需要Lv."..MapGuardianManager.CHALLENGE_LEVEL_REQ.."  每次铜钱"..MapGuardianManager.CHALLENGE_COST_COPPER, fontSize=FONT_SMALL, fontColor=TEXT_BROWN, textAlign="center" },
        }
    })

    for _, m in ipairs(MapGuardianManager.GuardianMaps) do
        local guardian = MapGuardianManager.GetGuardian(m.mapId)
        local isMe = guardian and guardian.playerName == p.name

        table.insert(children, UI.Panel { width="100%", padding=6, marginBottom=3,
            backgroundColor=CONTENT_BG, borderRadius=6, borderWidth=1, borderColor=isMe and {255,200,50,200} or CONTENT_BORDER,
            flexDirection="row", alignItems="center", gap=6,
            children={
                UI.Panel { width=32, height=32, borderRadius=16, backgroundColor=isMe and TEXT_GOLD or {150,110,70,200},
                    justifyContent="center", alignItems="center",
                    children={ UI.Label { text=isMe and "神" or "守", fontSize=FONT_SECTION, fontColor=TEXT_LIGHT } }
                },
                UI.Panel { flex=1, children={
                    UI.Label { text=m.mapName, fontSize=FONT_SECTION, fontColor=TEXT_DARK, fontWeight="bold" },
                    UI.Label { text=guardian and ("守护者："..guardian.playerName.." Lv."..guardian.level) or "无人守护", fontSize=FONT_TINY, fontColor=TEXT_BROWN },
                }},
                UI.Panel { width=50, height=32, justifyContent="center", alignItems="center",
                    backgroundColor=isMe and {140,120,100,180} or BTN_GOLD_BG, borderRadius=6,
                    onClick=function()
                        if isMe then MapGuardianScene.ShowToast("你已是守护神","info"); return end
                        local can, reason = MapGuardianManager.CanChallenge(p, m.mapId)
                        if not can then MapGuardianScene.ShowToast(reason,"error"); return end
                        local enemy = MapGuardianManager.BuildEnemy(p, m.mapId)
                        if not enemy then return end
                        BattleManager.StartBattle(PlayerData.CreatePlayerUnit(p), {enemy}, m.mapId)
                        BattleManager.SetOnFinish(function(victory)
                            if victory then
                                ActionClient.Request("map_guardian_victory", { mapId = m.mapId }, function(ok, msg)
                                    MapGuardianScene.ShowToast(msg or "成为守护者", ok and "success" or "error")
                                    MapGuardianScene.RebuildUI()
                                end)
                            else
                                ActionClient.Request("map_guardian_defeat", {}, function(ok, msg)
                                    MapGuardianScene.ShowToast(msg or "挑战失败", ok and "success" or "error")
                                    MapGuardianScene.RebuildUI()
                                end)
                            end
                        end)
                        GameState.ChangeState("BATTLE")
                    end,
                    children={ UI.Label { text=isMe and "在位" or "挑战", fontSize=FONT_SMALL, fontColor=TEXT_LIGHT, fontWeight="bold" } }
                },
            }
        })
    end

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
                    children={ UI.Label { text="地图守护神", fontSize=FONT_TITLE, fontColor=TITLE_TEXT, fontWeight="bold" } }
                },
                UI.ScrollView { width="100%", maxHeight=440, scrollDirection="vertical",
                    children={ UI.Panel { width="100%", padding=10, children=children } }
                },
            }
        }}
    }
    UI.SetRoot(root_, true)
end

return MapGuardianScene

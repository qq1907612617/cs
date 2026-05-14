-- FairyWeaponScene.lua - 仙器界面（仙侠古卷风格）
local UI = require("urhox-libs/UI")
local GameState = require "Core.GameState"
local PlayerData = require "Core.PlayerData"
local FairyWeaponManager = require "Systems.FairyWeaponManager"
local ActionClient = require "network.ActionClient"

local FairyWeaponScene = {}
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
local TAB_ACTIVE_BG   = {215, 195, 155, 255}
local TAB_ACTIVE_BORDER = {165, 130, 70, 255}
local TAB_INACTIVE_BG = {178, 155, 115, 255}
local TAB_INACTIVE_BORDER = {148, 125, 85, 255}
local TAB_TEXT_ACTIVE = {55, 32, 12, 255}
local TAB_TEXT_INACT  = {85, 65, 40, 255}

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

function FairyWeaponScene.ShowToast(m,v) if UI.ShowToast then UI.ShowToast(m,v or "info") end end
function FairyWeaponScene.OnEnter() FairyWeaponScene.RebuildUI() end
function FairyWeaponScene.OnExit() if root_ then root_:Destroy() end end
function FairyWeaponScene.OnUpdate(dt) end

function FairyWeaponScene.RebuildUI()
    if root_ then root_:Destroy() end
    local p = PlayerData.GetPlayer()
    local info = FairyWeaponManager.GetInfo(p)

    local cards = {}
    for sk, slot in pairs(FairyWeaponManager.SLOTS) do
        local fw = info[sk] or { active=false, level=0, gradeName="未激活", statValue=0, name=slot.name, icon=slot.icon }
        table.insert(cards, UI.Panel { width="100%", padding=10, marginBottom=5,
            backgroundColor=fw.active and {210,225,210,230} or CARD_BG, borderRadius=8,
            borderWidth=1.5, borderColor=fw.active and {80,180,80,200} or CARD_BORDER,
            flexDirection="row", alignItems="center", gap=10,
            children = {
                UI.Panel { width=44, height=44, backgroundColor={150,120,200,200}, borderRadius=8,
                    justifyContent="center", alignItems="center",
                    children={ UI.Label { text=fw.icon or "?", fontSize=20 } } },
                UI.Panel { flex=1, gap=2, children={
                    UI.Label { text=fw.name.." "..(fw.active and fw.gradeName or "未激活"), fontSize=FONT_SECTION, fontColor=TEXT_DARK, fontWeight="bold" },
                    UI.Label { text=fw.active and ("强化+"..fw.level.."  "..fw.statName.."+"..fw.statValue) or "点击锻造激活", fontSize=FONT_SMALL, fontColor=TEXT_BROWN },
                }},
                UI.Panel { gap=6, children={
                    fw.active and UI.Panel { width=56, height=36, justifyContent="center", alignItems="center",
                        backgroundColor={80,160,220,255}, borderRadius=6,
                        onClick=function()
                            ActionClient.FairyWeaponUpgrade(sk, function(ok, msg)
                                FairyWeaponScene.ShowToast(msg or (ok and "强化成功" or "强化失败"), ok and "success" or "error")
                                if ok then FairyWeaponScene.RebuildUI() end
                            end)
                        end,
                        children={ UI.Label { text="强化", fontSize=FONT_SMALL, fontColor=TEXT_LIGHT, fontWeight="bold" } },
                    } or UI.Panel { width=56, height=36, justifyContent="center", alignItems="center",
                        backgroundColor=BTN_GOLD_BG, borderRadius=6,
                        onClick=function()
                            ActionClient.Request("fairy_weapon_forge", { weaponSlot = sk }, function(ok, msg)
                                FairyWeaponScene.ShowToast(msg or (ok and "锻造成功" or "锻造失败"), ok and "success" or "error")
                                if ok then FairyWeaponScene.RebuildUI() end
                            end)
                        end,
                        children={ UI.Label { text="锻造", fontSize=FONT_SMALL, fontColor=TEXT_LIGHT, fontWeight="bold" } },
                    },
                }},
            },
        })
    end

    root_ = UI.Panel { width="100%", height="100%", backgroundColor=PANEL_BG, children={
        UI.SafeAreaView { width="100%", height="100%", flexDirection="column", children={
            UI.Panel { width="100%", height=48, flexDirection="row", alignItems="center", justifyContent="center",
                backgroundGradient={ type="linear", direction="to-bottom", from={145,100,45,255}, to={90,58,25,255} },
                borderBottomWidth=3, borderColor={195,155,75,255},
                children={
                    UI.Panel { position="absolute", left=8, top=7, width=36, height=36,
                        justifyContent="center", alignItems="center", borderRadius=18, backgroundColor=TAB_INACTIVE_BG, borderWidth=1.5, borderColor=TAB_INACTIVE_BORDER,
                        onClick=function() GameState.ChangeState("MAIN_SCENE") end,
                        children={ UI.Label { text="←", fontSize=20, fontColor=TAB_TEXT_ACTIVE, fontWeight="bold" } },
                    },
                    UI.Label { text="✦", fontSize=FONT_SUBTITLE, fontColor={215,185,110,180}, marginRight=8 },
                    UI.Label { text="仙器锻造（飞升后）", fontSize=FONT_TITLE, fontColor=TITLE_TEXT, fontWeight="bold" },
                    UI.Label { text="✦", fontSize=FONT_SUBTITLE, fontColor={215,185,110,180}, marginLeft=8 },
                },
            },
            UI.Panel { width="100%", padding=8, backgroundColor=CONTENT_BG, children={
                UI.Label { text="消耗仙石和仙界贡献锻造强化仙器，获得巨额属性加成", fontSize=FONT_SMALL, fontColor=TEXT_BROWN },
            }},
            UI.Panel { flex=1, flexBasis=0, width="100%", marginHorizontal=8, marginBottom=8,
                backgroundColor=PANEL_BORDER, borderRadius=8, borderWidth=2, borderColor=CONTENT_BORDER,
                children={
                    UI.ScrollView { flex=1, flexBasis=0, width="100%",
                        children={ UI.Panel { width="100%", padding=8, gap=3, backgroundColor=CONTENT_BG, children=cards } },
                    },
                },
            },
        }},
    }}
end
return FairyWeaponScene

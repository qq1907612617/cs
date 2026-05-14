-- GuardianScene.lua - 守护系统界面（仙侠古卷风格）
local UI = require("urhox-libs/UI")
local GameState = require "Core.GameState"
local PlayerData = require "Core.PlayerData"
local GuardianManager = require "Systems.GuardianManager"
local ActionClient = require "network.ActionClient"

local GuardianScene = {}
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
local CARD_SEL_BG     = {235, 210, 150, 255}
local CARD_SEL_BORDER = {195, 160, 80, 255}
local DIVIDER_GOLD    = {215, 170, 55, 255}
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

local function getQualityColor(q)
    local _qc = { WHITE={180,180,180,255}, GREEN={50,205,50,255}, BLUE={65,105,225,255}, PURPLE={148,103,189,255}, ORANGE={255,165,0,255} }
    return _qc[q] or {180,180,180,255}
end

function GuardianScene.ShowToast(m,v) if UI.ShowToast then UI.ShowToast(m,v or "info") end end
function GuardianScene.OnEnter() GuardianScene.RebuildUI() end
function GuardianScene.OnExit() if root_ then root_:Destroy() end end
function GuardianScene.OnUpdate(dt) end

function GuardianScene.RebuildUI()
    if root_ then root_:Destroy() end
    local p = PlayerData.GetPlayer()
    local info = GuardianManager.GetInfo(p)
    local guardians = info.guardians or {}
    local activeSlots = info.activeSlots or {}

    local children = {}

    table.insert(children, UI.Panel { width="100%", padding=8, marginBottom=5,
        backgroundColor=CONTENT_BG, borderRadius=6, borderWidth=1, borderColor=CONTENT_BORDER,
        flexDirection="row", justifyContent="space-around",
        children={
            UI.Label { text="已拥有："..#guardians.."个", fontSize=FONT_SMALL, fontColor=TEXT_DARK },
            UI.Label { text="槽位："..(info.totalSlots or 2), fontSize=FONT_SMALL, fontColor=TEXT_DARK },
        }
    })

    -- 已拥有守护列表
    if #guardians > 0 then
        table.insert(children, UI.Label { text="-- 我的守护 --", fontSize=FONT_SECTION, fontColor=TEXT_DARK, fontWeight="bold", textAlign="center", marginBottom=4 })
        for idx, g in ipairs(guardians) do
            local qColor = getQualityColor(g.quality)
            local isActive = g.equipped
            table.insert(children, UI.Panel { width="100%", padding=8, marginBottom=4,
                backgroundColor=CONTENT_BG, borderRadius=6, borderWidth=1.5, borderColor=isActive and {180,140,80,200} or CONTENT_BORDER,
                flexDirection="row", alignItems="center", gap=8,
                children={
                    UI.Panel { width=40, height=40, borderRadius=20, backgroundColor={150,100,60,200},
                        justifyContent="center", alignItems="center",
                        children={ UI.Label { text="守", fontSize=16, fontColor=TEXT_LIGHT } }
                    },
                    UI.Panel { flex=1, gap=2, children={
                        UI.Panel { flexDirection="row", justifyContent="space-between", children={
                            UI.Label { text=g.id, fontSize=FONT_SECTION, fontColor=TEXT_DARK, fontWeight="bold" },
                            UI.Label { text=GuardianManager.GuardianQuality[g.quality] or "凡品", fontSize=FONT_SMALL, fontColor=qColor, fontWeight="bold" },
                        }},
                        UI.Label { text="Lv."..(g.level or 1).." 攻:"..(g.attack or 0).." 防:"..(g.defense or 0).." 血:"..(g.maxHp or 0), fontSize=FONT_TINY, fontColor=TEXT_BROWN },
                    }},
                    UI.Panel { width=50, height=36, justifyContent="center", alignItems="center",
                        backgroundColor=isActive and {140,120,100,200} or BTN_GOLD_BG, borderRadius=6,
                        onClick=function()
                            if isActive then
                                ActionClient.Request("guardian_unequip", { index = idx }, function(ok, msg)
                                    GuardianScene.ShowToast(msg or (ok and "已卸下" or "卸下失败"), ok and "success" or "error")
                                    if ok then GuardianScene.RebuildUI() end
                                end)
                            else
                                local slot = 1
                                for s=1, (info.totalSlots or 2) do
                                    if not activeSlots[s] then slot = s; break end
                                end
                                ActionClient.Request("guardian_equip", { index = idx, slot = slot }, function(ok, msg)
                                    GuardianScene.ShowToast(msg or (ok and "出战成功" or "出战失败"), ok and "success" or "error")
                                    if ok then GuardianScene.RebuildUI() end
                                end)
                            end
                        end,
                        children={ UI.Label { text=isActive and "卸下" or "出战", fontSize=FONT_SMALL, fontColor=TEXT_LIGHT, fontWeight="bold" } }
                    },
                }
            })
        end
    end

    -- 招募列表
    table.insert(children, UI.Label { text="-- 招募守护 --", fontSize=FONT_SECTION, fontColor=TEXT_DARK, fontWeight="bold", textAlign="center", marginTop=4, marginBottom=4 })
    for _, def in ipairs(GuardianManager.GuardianList) do
        local owned = false
        for _, g in ipairs(guardians) do
            if g.id == def.id then owned = true; break end
        end
        table.insert(children, UI.Panel { width="100%", padding=6, marginBottom=3,
            backgroundColor=CONTENT_BG, borderRadius=6, borderWidth=1, borderColor=CONTENT_BORDER,
            flexDirection="row", alignItems="center", gap=6,
            children={
                UI.Panel { flex=1, children={
                    UI.Label { text=def.name, fontSize=FONT_SECTION, fontColor=TEXT_DARK, fontWeight="bold" },
                    UI.Label { text=def.desc, fontSize=FONT_TINY, fontColor=TEXT_BROWN },
                    UI.Label { text="铜钱"..def.costCopper.." 银元宝"..def.costSilver, fontSize=FONT_TINY, fontColor={140,120,100,255} },
                }},
                UI.Panel { width=50, height=32, justifyContent="center", alignItems="center",
                    backgroundColor=owned and {140,120,100,180} or BTN_GOLD_BG, borderRadius=6,
                    onClick=function()
                        if owned then GuardianScene.ShowToast("已拥有", "info"); return end
                        ActionClient.Request("guardian_recruit", { guardianId = def.id }, function(ok, msg)
                            GuardianScene.ShowToast(msg or (ok and "招募成功" or "招募失败"), ok and "success" or "error")
                            if ok then GuardianScene.RebuildUI() end
                        end)
                    end,
                    children={ UI.Label { text=owned and "已拥" or "招募", fontSize=FONT_SMALL, fontColor=TEXT_LIGHT, fontWeight="bold" } }
                },
            }
        })
    end

    table.insert(children, UI.Panel { width="100%", height=40, marginTop=6,
        justifyContent="center", alignItems="center",
        backgroundColor=BTN_BROWN_BG, borderRadius=6, borderWidth=1.5, borderColor=BTN_BROWN_BORDER,
        onClick=function() GameState.ChangeState("MAIN_SCENE") end,
        children={ UI.Label { text="返回", fontSize=FONT_BTN, fontColor=TEXT_LIGHT, fontWeight="bold" } }
    })

    root_ = UI.Panel { width="100%", height="100%",
        justifyContent="center", alignItems="center",
        backgroundColor=OVERLAY_BG,
        children={ UI.Panel { width="88%", maxWidth=380,
            backgroundColor=PANEL_BG, borderRadius=12, borderWidth=2.5, borderColor=PANEL_BORDER,
            overflow="hidden",
            children={
                UI.Panel { width="100%", height=48, backgroundColor=TITLE_BG,
                    justifyContent="center", alignItems="center",
                    children={ UI.Label { text="守护系统", fontSize=FONT_TITLE, fontColor=TITLE_TEXT, fontWeight="bold" } }
                },
                UI.ScrollView { width="100%", maxHeight=420, scrollDirection="vertical",
                    children={ UI.Panel { width="100%", padding=10, children=children } }
                },
            }
        }}
    }
    UI.SetRoot(root_, true)
end

return GuardianScene

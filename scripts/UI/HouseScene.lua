-- HouseScene.lua - 居所界面（仙侠古卷风格）
local UI = require("urhox-libs/UI")
local GameState = require "Core.GameState"
local PlayerData = require "Core.PlayerData"
local HouseManager = require "Systems.HouseManager"
local ActionClient = require "network.ActionClient"

local HouseScene = {}
local root_ = nil
local currentTab_ = "house"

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

function HouseScene.ShowToast(m,v) if UI.ShowToast then UI.ShowToast(m,v or "info") end end
function HouseScene.OnEnter() HouseScene.RebuildUI() end
function HouseScene.OnExit() if root_ then root_:Destroy() end end
function HouseScene.OnUpdate(dt) end

function HouseScene.RebuildUI()
    if root_ then root_:Destroy() end
    local p = PlayerData.GetPlayer()
    local info = HouseManager.GetInfo(p)

    local contentChildren = {}

    if not info.hasHouse then
        -- 展示房屋列表
        local houseCards = {}
        for i, hl in ipairs(HouseManager.HOUSE_LEVELS) do
            local canBuy = p.level >= hl.levelReq and (p.houseData.level or 0) == i - 1
            table.insert(houseCards, UI.Panel { width="100%", padding=10, marginBottom=5,
                backgroundColor=CARD_BG, borderRadius=8, borderWidth=1.5, borderColor=CARD_BORDER,
                flexDirection="row", alignItems="center", gap=10,
                children = {
                    UI.Panel { width=40, height=40, backgroundColor={160,130,90,200}, borderRadius=8, justifyContent="center", alignItems="center",
                        children={ UI.Label { text="🏠", fontSize=18 } } },
                    UI.Panel { flex=1, gap=2, children={
                        UI.Label { text=hl.name, fontSize=FONT_SECTION, fontColor=TEXT_DARK, fontWeight="bold" },
                        UI.Label { text=hl.desc.."  家具"..hl.furnitureSlots.."格  花园"..hl.gardenSlots.."格", fontSize=FONT_SMALL, fontColor=TEXT_BROWN },
                        UI.Label { text="需要"..hl.levelReq.."级 银元宝"..hl.costSilver.." 金元券"..hl.costGold, fontSize=FONT_SMALL, fontColor={140,120,100,255} },
                    }},
                    UI.Panel { width=56, height=36, justifyContent="center", alignItems="center",
                        backgroundColor=canBuy and BTN_GOLD_BG or {140,120,100,180}, borderRadius=6,
                        enabled=canBuy,
                        onClick=function()
                            if not canBuy then HouseScene.ShowToast("条件不足","error"); return end
                            ActionClient.Request("house_buy", { houseIndex = i }, function(ok, msg)
                                HouseScene.ShowToast(msg, ok and "success" or "error")
                                if ok then HouseScene.RebuildUI() end
                            end)
                        end,
                        children={ UI.Label { text="购买", fontSize=FONT_SMALL, fontColor=TEXT_LIGHT, fontWeight="bold" } },
                    },
                },
            })
        end
        contentChildren = houseCards
    else
        -- 已拥有房屋：显示信息+家具+花园
        local hl = HouseManager.HOUSE_LEVELS[p.houseData.level or 1]

        -- 信息条
        local infoChildren = {
            UI.Label { text=hl.name.."  Lv."..(p.houseData.level or 1).."  家具"..info.furnitureCount.."/"..info.maxFurniture, fontSize=FONT_BODY, fontColor=TEXT_DARK, fontWeight="bold" },
        }

        -- 家具购买列表
        local furnCards = {}
        for _, f in ipairs(HouseManager.FURNITURE) do
            local cost = HouseManager.FURNITURE_COST[f.id]
            local canBuy = (info.furnitureCount or 0) < (info.maxFurniture or 4)
            table.insert(furnCards, UI.Panel { width="100%", padding=8, marginBottom=4,
                backgroundColor={235,225,205,230}, borderRadius=6, borderWidth=1, borderColor={185,165,135,180},
                flexDirection="row", alignItems="center", gap=8,
                children = {
                    UI.Panel { flex=1, children={
                        UI.Label { text=f.name.."  "..f.desc, fontSize=FONT_SMALL, fontColor=TEXT_DARK },
                        UI.Label { text="银元宝"..cost.silver, fontSize=FONT_SMALL, fontColor=TEXT_BROWN },
                    }},
                    UI.Panel { width=50, height=32, justifyContent="center", alignItems="center",
                        backgroundColor=canBuy and BTN_GOLD_BG or {140,120,100,180}, borderRadius=6,
                        onClick=function()
                            ActionClient.Request("house_buy_furniture", { furnitureId = f.id }, function(ok, msg)
                                HouseScene.ShowToast(msg, ok and "success" or "error")
                                if ok then HouseScene.RebuildUI() end
                            end)
                        end,
                        children={ UI.Label { text="购买", fontSize=FONT_SMALL, fontColor=TEXT_LIGHT, fontWeight="bold" } },
                    },
                },
            })
        end

        -- 花园
        local gardenPlots = {}
        local maxPlots = p.houseData.garden.maxPlots or 2
        for i = 1, maxPlots do
            local plot = (p.houseData.garden.plots or {})[i]
            local seedName = "空"
            local growText = ""
            local canWater = false
            local canHarvest = false
            local elapsed = 0
            local matureColor = {80, 170, 80, 255}

            if plot and plot.seedId then
                for _, s in ipairs(HouseManager.SEEDS) do
                    if s.id == plot.seedId then
                        seedName = s.name
                        elapsed = os.time() - (plot.plantedAt or 0)
                        canHarvest = elapsed >= s.growTime
                        canWater = not plot.watered and not canHarvest
                        growText = canHarvest and "🌺 可收获" or (elapsed .. "s/" .. s.growTime .. "s")
                        break
                    end
                end
            end

            table.insert(gardenPlots, UI.Panel { width="48%", marginHorizontal="1%", marginBottom=5,
                padding=8, backgroundColor=plot and {215,225,205,230} or {200,195,185,180}, borderRadius=6, borderWidth=1, borderColor={180,170,150,180},
                children = {
                    UI.Label { text="🌱"..seedName, fontSize=FONT_SMALL, fontColor=TEXT_DARK },
                    plot and plot.seedId and UI.Label { text=growText, fontSize=FONT_TINY, fontColor=canHarvest and matureColor or TEXT_BROWN } or nil,
                    UI.Panel { flexDirection="row", gap=6, marginTop=6,
                        children = {
                            (not plot or not plot.seedId) and UI.Panel { width=50, height=28, justifyContent="center", alignItems="center",
                                backgroundColor=BTN_GOLD_BG, borderRadius=6,
                                onClick=function()
                                    HouseScene.ShowToast("请从背包选择种子播种","info")
                                end,
                                children={ UI.Label { text="播种", fontSize=FONT_TINY, fontColor=TEXT_LIGHT } },
                            } or nil,
                            canWater and UI.Panel { width=50, height=28, justifyContent="center", alignItems="center",
                                backgroundColor={80,160,220,255}, borderRadius=6,
                                onClick=function()
                                    ActionClient.Request("house_water", { plotIndex = i }, function(ok, msg)
                                        HouseScene.ShowToast(msg, ok and "success" or "error")
                                        if ok then HouseScene.RebuildUI() end
                                    end)
                                end,
                                children={ UI.Label { text="浇水", fontSize=FONT_TINY, fontColor=TEXT_LIGHT } },
                            } or nil,
                            canHarvest and UI.Panel { width=50, height=28, justifyContent="center", alignItems="center",
                                backgroundColor={80,200,80,255}, borderRadius=6,
                                onClick=function()
                                    ActionClient.Request("house_harvest", { plotIndex = i }, function(ok, msg)
                                        HouseScene.ShowToast(msg, ok and "success" or "error")
                                        if ok then HouseScene.RebuildUI() end
                                    end)
                                end,
                                children={ UI.Label { text="收获", fontSize=FONT_TINY, fontColor=TEXT_LIGHT } },
                            } or nil,
                        },
                    },
                },
            })
        end

        local tabContent = {}
        table.insert(tabContent, UI.Panel { width="100%", padding=8, backgroundColor=CONTENT_BG, children=infoChildren })
        table.insert(tabContent, UI.Label { text="--- 家具购买 ---", fontSize=FONT_SMALL, fontColor=TEXT_BROWN, marginTop=6 })
        for _, c in ipairs(furnCards) do table.insert(tabContent, c) end
        table.insert(tabContent, UI.Label { text="--- 花园 ---", fontSize=FONT_SMALL, fontColor=TEXT_BROWN, marginTop=6 })
        table.insert(tabContent, UI.Panel { flexDirection="row", flexWrap="wrap", children=gardenPlots })

        contentChildren = tabContent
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
                    UI.Label { text=info.hasHouse and "居所管理" or "购买住房（30级开启）", fontSize=FONT_TITLE, fontColor=TITLE_TEXT, fontWeight="bold" },
                    UI.Label { text="✦", fontSize=FONT_SUBTITLE, fontColor={215,185,110,180}, marginLeft=8 },
                },
            },
            UI.Panel { flex=1, flexBasis=0, width="100%", marginHorizontal=8, marginBottom=8,
                backgroundColor=PANEL_BORDER, borderRadius=8, borderWidth=2, borderColor=CONTENT_BORDER,
                children={
                    UI.ScrollView { flex=1, flexBasis=0, width="100%",
                        children={ UI.Panel { width="100%", padding=8, gap=3, backgroundColor=CONTENT_BG, children=contentChildren } },
                    },
                },
            },
        }},
    }}
end
return HouseScene

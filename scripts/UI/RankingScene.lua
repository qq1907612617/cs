-- RankingScene.lua - 百晓通排行榜界面（仙侠古卷风格）
local UI = require("urhox-libs/UI")
local GameState = require "Core.GameState"
local PlayerData = require "Core.PlayerData"
local RankingManager = require "Systems.RankingManager"

local RankingScene = {}
local root_ = nil
local currentTab_ = "level"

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

local function getRankColor(rank)
    if rank == 1 then return {255,200,50,255}
    elseif rank == 2 then return {200,180,160,255}
    elseif rank == 3 then return {180,120,60,255}
    end
    return TEXT_DARK
end

local function getRankIcon(rank)
    if rank == 1 then return "🥇"
    elseif rank == 2 then return "🥈"
    elseif rank == 3 then return "🥉"
    end
    return "#" .. rank
end

function RankingScene.ShowToast(m,v) if UI.ShowToast then UI.ShowToast(m,v or "info") end end

function RankingScene.OnEnter()
    currentTab_ = "level"
    RankingManager.BuildAllRankings()
    RankingScene.RebuildUI()
end

function RankingScene.OnExit()
    if root_ then root_:Destroy() end
    root_ = nil
end

function RankingScene.OnUpdate(dt) end

function RankingScene.RebuildUI()
    if root_ then root_:Destroy() end
    local p = PlayerData.GetPlayer()
    local categories = RankingManager.RankingCategories
    local children = {}

    -- 顶部描述
    table.insert(children, UI.Panel { width="100%", padding=8, marginBottom=5,
        backgroundColor=CONTENT_BG, borderRadius=6, borderWidth=1, borderColor=CONTENT_BORDER,
        children={
            UI.Label { text="百晓通·修仙排行榜", fontSize=FONT_SECTION, fontColor=TEXT_DARK, fontWeight="bold", textAlign="center" },
            UI.Label { text="知晓天下事，通晓百家名", fontSize=FONT_SMALL, fontColor=TEXT_BROWN, textAlign="center" },
        }
    })

    -- 标签栏
    local tabChildren = {}
    for _, cat in ipairs(categories) do
        local isActive = cat.id == currentTab_
        table.insert(tabChildren, UI.Panel { flex=1, height=38, marginHorizontal=2,
            backgroundColor=isActive and BTN_GOLD_BG or {200,185,160,255}, borderRadius=6,
            justifyContent="center", alignItems="center",
            onClick=function()
                currentTab_ = cat.id
                RankingScene.RebuildUI()
            end,
            children={ UI.Label { text=cat.name, fontSize=FONT_SMALL, fontColor=isActive and BTN_TEXT or TEXT_BROWN, fontWeight=isActive and "bold" or "normal" } }
        })
    end
    table.insert(children, UI.Panel { width="100%", flexDirection="row", marginBottom=5, gap=3, children=tabChildren })

    -- 前三名展示
    local topThree = RankingManager.GetTopThree(currentTab_)
    if #topThree > 0 then
        table.insert(children, UI.Panel { width="100%", padding=8, marginBottom=5,
            backgroundColor=CONTENT_BG, borderRadius=8, borderWidth=1.5, borderColor=BTN_GOLD_BORDER,
            flexDirection="row", justifyContent="space-around", alignItems="center",
            children=(function()
                local podium = {}
                for i, entry in ipairs(topThree) do
                    local medalSize = i == 1 and 44 or 38
                    local medalFont = i == 1 and 20 or 16
                    table.insert(podium, UI.Panel { flex=1, alignItems="center", gap=3,
                        children={
                            UI.Panel { width=medalSize, height=medalSize, borderRadius=medalSize/2,
                                backgroundColor=getRankColor(i),
                                justifyContent="center", alignItems="center",
                                children={ UI.Label { text=getRankIcon(i), fontSize=medalFont } }
                            },
                            UI.Label { text=entry.name, fontSize=FONT_SMALL, fontColor=TEXT_DARK, fontWeight="bold", textAlign="center" },
                            UI.Label { text=entry.extra or "", fontSize=FONT_TINY, fontColor=TEXT_BROWN, textAlign="center" },
                        }
                    })
                end
                return podium
            end)()
        })
    end

    -- 排行榜列表
    local rankList = RankingManager.GetRanking(currentTab_)
    if #rankList > 0 then
        local myName = p.name
        for i, entry in ipairs(rankList) do
            if i > 20 then break end
            local rankNo = entry.rank or i
            local isMe = entry.name == myName
            local rowColor = isMe and {255,245,220,255} or (i % 2 == 0 and {245,238,225,255} or CONTENT_BG)
            table.insert(children, UI.Panel { width="100%", padding=6, marginBottom=2,
                backgroundColor=rowColor, borderRadius=6,
                borderWidth=isMe and 1.5 or 0.5, borderColor=isMe and BTN_GOLD_BORDER or CONTENT_BORDER,
                flexDirection="row", alignItems="center", gap=6,
                children={
                    UI.Panel { width=32, alignItems="center",
                        children={ UI.Label { text=getRankIcon(rankNo), fontSize=(rankNo <= 3) and 14 or FONT_SMALL, fontColor=getRankColor(rankNo), fontWeight=(rankNo<=3) and "bold" or "normal" } }
                    },
                    UI.Panel { flex=1, children={
                        UI.Label { text=entry.name..(isMe and " (我)" or ""), fontSize=FONT_SMALL, fontColor=TEXT_DARK, fontWeight=isMe and "bold" or "normal" },
                        entry.title and entry.title ~= "" and UI.Label { text=entry.title, fontSize=FONT_TINY, fontColor=TEXT_BROWN } or nil,
                    }},
                    UI.Panel { alignItems="flex-end", children={
                        UI.Label { text=tostring(entry.value or 0), fontSize=FONT_SMALL, fontColor=TEXT_DARK, fontWeight="bold" },
                        UI.Label { text=entry.extra or "", fontSize=FONT_TINY, fontColor=TEXT_BROWN },
                    }},
                }
            })
        end
    else
        table.insert(children, UI.Panel { width="100%", padding=20, alignItems="center",
            children={ UI.Label { text="暂无排行数据", fontSize=FONT_BODY, fontColor=TEXT_BROWN } }
        })
    end

    -- 我的排名
    local myRank, myEntry = RankingManager.GetMyRank(currentTab_)
    table.insert(children, UI.Panel { width="100%", padding=8, marginTop=3,
        backgroundColor=CONTENT_BG, borderRadius=6, borderWidth=1, borderColor=CONTENT_BORDER,
        flexDirection="row", justifyContent="space-between", alignItems="center",
        children={
            UI.Label { text="我的排名：", fontSize=FONT_SMALL, fontColor=TEXT_DARK },
            UI.Label { text=myEntry and ("第" .. myRank .. "名 " .. (myEntry.extra or "")) or "未上榜", fontSize=FONT_SMALL, fontColor=myRank and myRank <= 3 and BTN_GOLD_BG or TEXT_BROWN, fontWeight="bold" },
        }
    })

    table.insert(children, UI.Panel { width="100%", height=38, marginTop=6,
        backgroundColor=BTN_BROWN_BG, borderRadius=6, borderWidth=1.5, borderColor=BTN_BROWN_BORDER,
        justifyContent="center", alignItems="center",
        onClick=function() GameState.ChangeState("MAIN_SCENE") end,
        children={ UI.Label { text="返回", fontSize=FONT_SECTION, fontColor=TEXT_LIGHT, fontWeight="bold" } }
    })

    root_ = UI.Panel { width="100%", height="100%", justifyContent="center", alignItems="center", backgroundColor=OVERLAY_BG,
        children={ UI.Panel { width="96%", maxWidth=420, height="96%", backgroundColor=PANEL_BG, borderRadius=12, borderWidth=2.5, borderColor=PANEL_BORDER, overflow="hidden",
            children={
                UI.Panel { width="100%", height=48, backgroundColor=TITLE_BG, justifyContent="center", alignItems="center",
                    children={ UI.Label { text="百晓通·排行榜", fontSize=FONT_TITLE, fontColor=TITLE_TEXT, fontWeight="bold" } }
                },
                UI.ScrollView { width="100%", flex=1, scrollDirection="vertical",
                    children={ UI.Panel { width="100%", padding=10, children=children } }
                },
            }
        }}
    }
    UI.SetRoot(root_, true)
end

return RankingScene

-- ============================================================================
-- DaoxingScene.lua - 刷道系统界面（竖屏适配 + DaoxingSystem对接）
-- 刷道任务领取、怪物指引、自动刷道控制、修行（在线/离线）
-- ============================================================================

local UI = require("urhox-libs/UI")
local GameConfig = require "Config.GameConfig"
local GameState = require "Core.GameState"
local PlayerData = require "Core.PlayerData"
local DaoxingSystem = require "Systems.DaoxingSystem"
local ActionClient = require "network.ActionClient"

local C = GameConfig.Colors
local S = GameConfig.Sizes

DaoxingScene = {}

local root_ = nil
local isAutoDao_ = false

local PANEL_BG        = {228, 215, 188, 255}
local PANEL_BORDER    = {135, 95, 48, 255}
local TITLE_BG        = {118, 78, 35, 255}
local TITLE_BORDER    = {90, 58, 25, 255}
local TITLE_TEXT      = {255, 245, 218, 255}
local CLOSE_BG        = {195, 55, 35, 255}
local CLOSE_BORDER    = {220, 80, 50, 255}
local TEXT_DARK       = {42, 28, 15, 255}
local TEXT_BROWN      = {88, 58, 32, 255}
local TEXT_LIGHT      = {255, 248, 228, 255}
local TEXT_GREEN      = {50, 180, 50, 255}
local TEXT_GOLD       = {195, 150, 55, 255}
local TEXT_RED        = {200, 50, 50, 255}
local CARD_BG         = {245, 238, 222, 255}
local CARD_BORDER     = {205, 185, 148, 255}
local SECTION_BG      = {238, 228, 208, 255}
local SECTION_BORDER  = {195, 172, 130, 255}
local BTN_GOLD_BG     = {215, 170, 55, 255}
local BTN_GOLD_BORDER = {185, 142, 35, 255}
local BTN_GREEN_BG    = {60, 160, 60, 255}
local BTN_GREEN_BORDER = {45, 130, 45, 255}
local BTN_RED_BG      = {195, 55, 35, 255}
local BTN_RED_BORDER  = {160, 40, 25, 255}
local BTN_GRAY_BG     = {150, 150, 150, 255}
local BTN_GRAY_BORDER = {120, 120, 120, 255}
local PROGRESS_FILL   = {215, 170, 55, 255}
local PROGRESS_BG     = {100, 75, 48, 255}
local TAB_ACTIVE_BG   = {180, 140, 60, 255}
local TAB_INACTIVE_BG = {160, 135, 95, 255}

local FONT_TITLE   = 20
local FONT_SECTION = 16
local FONT_BODY    = 14
local FONT_SMALL   = 12
local FONT_BTN     = 14
local FONT_BTN_BIG = 16
local TITLE_H      = 42
local TAB_H        = 38

local currentTab_ = "dao"

local function ShowToast(msg, variant)
    UI.Toast.Show(msg, { variant = variant or "info" })
end

-- ============================================================================
-- 标题栏
-- ============================================================================
local function CreateTitleBar()
    return UI.Panel {
        width = "100%", height = TITLE_H,
        flexDirection = "row", alignItems = "center", justifyContent = "center",
        backgroundColor = TITLE_BG, borderBottomWidth = 2, borderColor = TITLE_BORDER,
        borderTopLeftRadius = 10, borderTopRightRadius = 10,
        children = {
            UI.Label { text = "道行修行", fontSize = FONT_TITLE, color = TITLE_TEXT, fontWeight = "bold" },
            UI.Panel {
                position = "absolute", right = 6, top = 5,
                width = 32, height = 32, justifyContent = "center", alignItems = "center",
                borderRadius = 16, backgroundColor = CLOSE_BG, borderWidth = 2, borderColor = CLOSE_BORDER,
                onClick = function() GameState.ChangeState("MAIN_SCENE") end,
                children = { UI.Label { text = "X", fontSize = 14, color = {255,255,255,255}, fontWeight = "bold" } },
            },
        },
    }
end

-- ============================================================================
-- TAB页切换
-- ============================================================================
local function CreateTabs()
    local tabs = {
        { key = "dao", label = "刷道" },
        { key = "xiuxing", label = "修行" },
        { key = "info", label = "信息" },
    }
    local children = {}
    for i, tab in ipairs(tabs) do
        local isActive = currentTab_ == tab.key
        table.insert(children, UI.Panel {
            flex = 1, height = TAB_H,
            justifyContent = "center", alignItems = "center",
            backgroundColor = isActive and TAB_ACTIVE_BG or TAB_INACTIVE_BG,
            borderBottomWidth = isActive and 2 or 1,
            borderBottomColor = isActive and {220, 180, 80, 255} or SECTION_BORDER,
            borderRadius = i == 1 and {topLeft = 6} or (i == #tabs and {topRight = 6} or nil),
            onClick = function()
                if currentTab_ ~= tab.key then
                    currentTab_ = tab.key
                    DaoxingScene.RebuildUI()
                end
            end,
            children = {
                UI.Label {
                    text = tab.label,
                    fontSize = FONT_BODY,
                    color = isActive and TEXT_DARK or {200, 190, 170, 255},
                    fontWeight = isActive and "bold" or "normal",
                },
            },
        })
    end
    return UI.Panel {
        width = "100%", height = TAB_H, flexDirection = "row",
        backgroundColor = {200, 180, 150, 255},
    }
end

-- ============================================================================
-- TAB1: 刷道面板
-- ============================================================================
local function CreateDaoInfoCard()
    local info = DaoxingSystem.GetDailyDaoInfo()
    return UI.Panel {
        width = "100%", backgroundColor = CARD_BG, borderRadius = 8, borderWidth = 1.5, borderColor = CARD_BORDER,
        padding = 12, gap = 6,
        children = {
            UI.Panel {
                width = "100%", flexDirection = "row", justifyContent = "space-between",
                children = {
                    UI.Label { text = "当前道行", fontSize = FONT_BODY, color = TEXT_BROWN, fontWeight = "bold" },
                    UI.Label { text = tostring(info.currentDao), fontSize = FONT_BODY, color = TEXT_GOLD, fontWeight = "bold" },
                },
            },
            UI.Panel {
                width = "100%", flexDirection = "row", justifyContent = "space-between",
                children = {
                    UI.Label { text = "道行等级", fontSize = FONT_BODY, color = TEXT_BROWN, fontWeight = "bold" },
                    UI.Label { text = tostring(info.daoLevel) .. "级", fontSize = FONT_BODY, color = TEXT_GREEN, fontWeight = "bold" },
                },
            },
            UI.Panel {
                width = "100%", height = 10, backgroundColor = PROGRESS_BG, borderRadius = 5, overflow = "hidden",
                children = {
                    UI.Panel {
                        width = tostring(math.min(100, (info.currentDao % 100) / 100 * 100)) .. "%",
                        height = "100%", backgroundColor = PROGRESS_FILL, borderRadius = 5,
                    },
                },
            },
            UI.Panel {
                width = "100%", flexDirection = "row", justifyContent = "space-between",
                children = {
                    UI.Label { text = "今日已刷", fontSize = FONT_SMALL, color = TEXT_BROWN },
                    UI.Label { text = info.todayCount .. "/" .. info.dailyLimit, fontSize = FONT_SMALL, color = info.todayCount >= info.dailyLimit and TEXT_GREEN or TEXT_GOLD, fontWeight = "bold" },
                },
            },
            UI.Panel {
                width = "100%", flexDirection = "row", justifyContent = "space-between",
                children = {
                    UI.Label { text = "当前活力", fontSize = FONT_SMALL, color = TEXT_BROWN },
                    UI.Label { text = info.vitality .. "/" .. info.maxVitality, fontSize = FONT_SMALL, color = TEXT_DARK, fontWeight = "bold" },
                },
            },
        },
    }
end

local function CreateDaoQuestPanel()
    local quest = DaoxingSystem.GetDaoQuestInfo()
    local hasQuest = quest ~= nil

    if not hasQuest then
        local tokenCount = DaoxingSystem.GetAutoDaoTokenCount()
        return UI.Panel {
            width = "100%", backgroundColor = SECTION_BG, borderRadius = 8, borderWidth = 1, borderColor = SECTION_BORDER,
            padding = 12, gap = 8, alignItems = "center",
            children = {
                UI.Label { text = "当前无刷道任务", fontSize = FONT_BODY, color = TEXT_BROWN, textAlign = "center" },
                UI.Panel {
                    width = "100%", flexDirection = "row", justifyContent = "space-between",
                    children = {
                        UI.Label { text = "刷道令数量", fontSize = FONT_SMALL, color = TEXT_BROWN },
                        UI.Label { text = tostring(tokenCount), fontSize = FONT_SMALL, color = TEXT_GOLD, fontWeight = "bold" },
                    },
                },
                UI.Label { text = "领取任务后前往目标地图，刷道妖兵会出现在固定位置", fontSize = FONT_SMALL, color = TEXT_BROWN, textAlign = "center" },
                UI.Panel {
                    width = "70%", height = 40, justifyContent = "center", alignItems = "center",
                    backgroundColor = BTN_GOLD_BG, borderRadius = 8, borderWidth = 2, borderColor = BTN_GOLD_BORDER,
                    marginBottom = 4,
                    onClick = function()
                        ActionClient.DaoxingAcceptQuest(function(ok, msg)
                            if ok then ShowToast(msg, "success") else ShowToast(msg, "error") end
                            DaoxingScene.RebuildUI()
                        end)
                    end,
                    children = { UI.Label { text = "领取刷道任务", fontSize = FONT_BTN, color = TEXT_DARK, fontWeight = "bold" } },
                },
            },
        }
    end

    local targetMapName = quest.mapName or "未知"
    local targetMapId = quest.mapId or ""
    local playerMap = PlayerData.GetPlayer() and PlayerData.GetPlayer().location and PlayerData.GetPlayer().location.map
    local onTargetMap = playerMap == targetMapId
    local posX = quest.posX or 0.5
    local posY = quest.posY or 0.5

    return UI.Panel {
        width = "100%", backgroundColor = CARD_BG, borderRadius = 8, borderWidth = 1.5, borderColor = CARD_BORDER,
        padding = 12, gap = 6,
        children = {
            UI.Label { text = "当前刷道任务", fontSize = FONT_SECTION, color = TEXT_GOLD, fontWeight = "bold", textAlign = "center" },
            UI.Panel {
                width = "100%", flexDirection = "row", justifyContent = "space-between",
                children = {
                    UI.Label { text = "目标地图", fontSize = FONT_BODY, color = TEXT_BROWN, fontWeight = "bold" },
                    UI.Label { text = targetMapName, fontSize = FONT_BODY, color = onTargetMap and TEXT_GREEN or TEXT_GOLD, fontWeight = "bold" },
                },
            },
            UI.Panel {
                width = "100%", flexDirection = "row", justifyContent = "space-between",
                children = {
                    UI.Label { text = "怪物坐标", fontSize = FONT_BODY, color = TEXT_BROWN, fontWeight = "bold" },
                    UI.Label { text = string.format("(%.2f, %.2f)", posX, posY), fontSize = FONT_BODY, color = TEXT_DARK, fontWeight = "bold" },
                },
            },
            UI.Panel {
                width = "100%", flexDirection = "row", justifyContent = "space-between",
                children = {
                    UI.Label { text = "怪物名称", fontSize = FONT_BODY, color = TEXT_BROWN, fontWeight = "bold" },
                    UI.Label { text = "刷道妖兵", fontSize = FONT_BODY, color = TEXT_RED, fontWeight = "bold" },
                },
            },
            UI.Panel {
                width = "100%", flexDirection = "row", gap = 6, marginTop = 4,
                children = {
                    UI.Panel {
                        flex = 1, height = 38, justifyContent = "center", alignItems = "center",
                        backgroundColor = onTargetMap and BTN_GRAY_BG or BTN_GREEN_BG,
                        borderRadius = 6, borderWidth = 1.5,
                        borderColor = onTargetMap and BTN_GRAY_BORDER or BTN_GREEN_BORDER,
                        onClick = function()
                            if not onTargetMap then
                                GameState.ChangeState("MAIN_SCENE")
                                local MapMainScene = require "UI.MainScene"
                                if MapMainScene.TeleportTo then
                                    MapMainScene.TeleportTo(targetMapId)
                                end
                            else
                                ShowToast("已到达目标地图", "info")
                            end
                        end,
                        children = { UI.Label { text = onTargetMap and "已到达" or "前往地图", fontSize = FONT_BTN, color = TEXT_LIGHT, fontWeight = "bold" } },
                    },
                    UI.Panel {
                        flex = 1, height = 38, justifyContent = "center", alignItems = "center",
                        backgroundColor = onTargetMap and BTN_RED_BG or BTN_GRAY_BG,
                        borderRadius = 6, borderWidth = 1.5,
                        borderColor = onTargetMap and BTN_RED_BORDER or BTN_GRAY_BORDER,
                        onClick = function()
                            if onTargetMap then
                                -- 手动刷道战斗
                                ActionClient.DaoxingDoBattle(function(ok, msg)
                                    if ok then GameState.ChangeState("BATTLE") end
                                    ShowToast(msg, ok and "success" or "error")
                                end)
                            else
                                ShowToast("请先前往目标地图", "info")
                            end
                        end,
                        children = { UI.Label { text = onTargetMap and "前往击杀" or "未到达", fontSize = FONT_SMALL, color = TEXT_LIGHT, fontWeight = "bold" } },
                    },
                },
            },
        },
    }
end

local function CreateAutoDaoPanel()
    return UI.Panel {
        width = "100%", backgroundColor = SECTION_BG, borderRadius = 8, borderWidth = 1, borderColor = SECTION_BORDER,
        padding = 12, gap = 8, alignItems = "center",
        children = {
            UI.Label { text = "自动刷道", fontSize = FONT_SECTION, color = TEXT_DARK, fontWeight = "bold" },
            UI.Label { text = "自动领取任务→传送→寻路→战斗→下一轮，每次消耗1个「刷道令」", fontSize = FONT_SMALL, color = TEXT_BROWN, textAlign = "center" },
            UI.Panel {
                width = "100%", flexDirection = "row", justifyContent = "space-between",
                children = {
                    UI.Label { text = "刷道令", fontSize = FONT_SMALL, color = TEXT_BROWN },
                    UI.Label { text = tostring(DaoxingSystem.GetAutoDaoTokenCount()) .. "个", fontSize = FONT_SMALL, color = TEXT_GOLD, fontWeight = "bold" },
                },
            },
            UI.Panel {
                width = "70%", height = 44, justifyContent = "center", alignItems = "center",
                backgroundColor = isAutoDao_ and BTN_RED_BG or BTN_GREEN_BG,
                borderRadius = 8, borderWidth = 2,
                borderColor = isAutoDao_ and BTN_RED_BORDER or BTN_GREEN_BORDER,
                onClick = function()
                    isAutoDao_ = not isAutoDao_
                    if isAutoDao_ then
                        GameState.ChangeState("MAIN_SCENE")
                        local MainScene = require "UI.MainScene"
                        if MainScene.StartAutoDao then MainScene.StartAutoDao() end
                        ShowToast("开始自动刷道", "success")
                    else
                        local MainScene = require "UI.MainScene"
                        if MainScene.StopAutoDao then MainScene.StopAutoDao() end
                        ShowToast("停止自动刷道", "info")
                    end
                    DaoxingScene.RebuildUI()
                end,
                children = {
                    UI.Label { text = isAutoDao_ and "停止自动刷道" or "开始自动刷道", fontSize = FONT_BTN_BIG, color = TEXT_LIGHT, fontWeight = "bold" },
                },
            },
        },
    }
end

-- ============================================================================
-- TAB2: 修行面板
-- ============================================================================
local function CreateXiuXingPanel()
    local xiuInfo = DaoxingSystem.GetXiuXingInfo()
    local canClaimOffline = xiuInfo.offlinePendingExp > 0

    return UI.Panel {
        width = "100%", gap = 10,
        children = {
            UI.Panel {
                width = "100%", backgroundColor = CARD_BG, borderRadius = 8, borderWidth = 1.5, borderColor = CARD_BORDER,
                padding = 12, gap = 6,
                children = {
                    UI.Label { text = "在线修行", fontSize = FONT_SECTION, color = TEXT_GOLD, fontWeight = "bold", textAlign = "center" },
                    UI.Label { text = "在线时自动获得经验和道行，恢复活力", fontSize = FONT_SMALL, color = TEXT_BROWN, textAlign = "center" },
                    UI.Panel {
                        width = "100%", flexDirection = "row", justifyContent = "space-between",
                        children = {
                            UI.Label { text = "状态", fontSize = FONT_BODY, color = TEXT_BROWN, fontWeight = "bold" },
                            UI.Label { text = xiuInfo.onlineActive and "修行中" or "未修行", fontSize = FONT_BODY, color = xiuInfo.onlineActive and TEXT_GREEN or TEXT_DARK, fontWeight = "bold" },
                        },
                    },
                    UI.Panel {
                        width = "100%", alignItems = "center", marginTop = 4,
                        children = {
                            UI.Panel {
                                width = "60%", height = 40, justifyContent = "center", alignItems = "center",
                                backgroundColor = xiuInfo.onlineActive and BTN_RED_BG or BTN_GREEN_BG,
                                borderRadius = 8, borderWidth = 1.5,
                                borderColor = xiuInfo.onlineActive and BTN_RED_BORDER or BTN_GREEN_BORDER,
                                onClick = function()
                                    local cb = function(ok, msg)
                                        if ok then ShowToast(msg, "success") else ShowToast(msg, "error") end
                                        DaoxingScene.RebuildUI()
                                    end
                                    if xiuInfo.onlineActive then
                                        ActionClient.DaoxingStopXiuXing(cb)
                                    else
                                        ActionClient.DaoxingStartXiuXing(cb)
                                    end
                                end,
                                children = {
                                    UI.Label { text = xiuInfo.onlineActive and "结束修行" or "开始修行", fontSize = FONT_BTN_BIG, color = TEXT_LIGHT, fontWeight = "bold" },
                                },
                            },
                        },
                    },
                },
            },
            UI.Panel {
                width = "100%", backgroundColor = CARD_BG, borderRadius = 8, borderWidth = 1.5, borderColor = CARD_BORDER,
                padding = 12, gap = 6,
                children = {
                    UI.Label { text = "离线修行", fontSize = FONT_SECTION, color = TEXT_GOLD, fontWeight = "bold", textAlign = "center" },
                    UI.Label { text = "离线期间累积获得经验和道行（最多24小时）", fontSize = FONT_SMALL, color = TEXT_BROWN, textAlign = "center" },
                    UI.Panel {
                        width = "100%", flexDirection = "row", justifyContent = "space-between",
                        children = {
                            UI.Label { text = "离线时间", fontSize = FONT_BODY, color = TEXT_BROWN },
                            UI.Label { text = xiuInfo.offlineMinutes > 0 and xiuInfo.offlineMinutes .. "分钟" or "无", fontSize = FONT_BODY, color = TEXT_DARK, fontWeight = "bold" },
                        },
                    },
                    UI.Panel {
                        width = "100%", flexDirection = "row", justifyContent = "space-between",
                        children = {
                            UI.Label { text = "待领经验", fontSize = FONT_BODY, color = TEXT_BROWN },
                            UI.Label { text = tostring(xiuInfo.offlinePendingExp), fontSize = FONT_BODY, color = TEXT_GOLD, fontWeight = "bold" },
                        },
                    },
                    UI.Panel {
                        width = "100%", flexDirection = "row", justifyContent = "space-between",
                        children = {
                            UI.Label { text = "待领道行", fontSize = FONT_BODY, color = TEXT_BROWN },
                            UI.Label { text = tostring(xiuInfo.offlinePendingDao), fontSize = FONT_BODY, color = TEXT_GOLD, fontWeight = "bold" },
                        },
                    },
                    UI.Panel {
                        width = "100%", alignItems = "center", marginTop = 4,
                        children = {
                            UI.Panel {
                                width = "60%", height = 40, justifyContent = "center", alignItems = "center",
                                backgroundColor = canClaimOffline and BTN_GOLD_BG or BTN_GRAY_BG,
                                borderRadius = 8, borderWidth = 1.5,
                                borderColor = canClaimOffline and BTN_GOLD_BORDER or BTN_GRAY_BORDER,
                                onClick = function()
                                    ActionClient.DaoxingClaimOffline(function(ok, msg)
                                        if ok then ShowToast(msg, "success") else ShowToast(msg, "error") end
                                        DaoxingScene.RebuildUI()
                                    end)
                                end,
                                children = {
                                    UI.Label { text = canClaimOffline and "领取奖励" or "无奖励可领", fontSize = FONT_BTN_BIG, color = canClaimOffline and TEXT_DARK or {100,80,60,255}, fontWeight = "bold" },
                                },
                            },
                        },
                    },
                },
            },
        },
    }
end

-- ============================================================================
-- TAB3: 信息面板（道行属性加成）
-- ============================================================================
local function CreateInfoPanel()
    local info = DaoxingSystem.GetDailyDaoInfo()
    return UI.Panel {
        width = "100%", gap = 10,
        children = {
            UI.Panel {
                width = "100%", backgroundColor = CARD_BG, borderRadius = 8, borderWidth = 1.5, borderColor = CARD_BORDER,
                padding = 12, gap = 6,
                children = {
                    UI.Label { text = "道行属性加成", fontSize = FONT_SECTION, color = TEXT_GOLD, fontWeight = "bold", textAlign = "center" },
                    UI.Label { text = "每点道行提供以下属性加成", fontSize = FONT_SMALL, color = TEXT_BROWN, textAlign = "center" },
                    UI.Panel {
                        width = "100%", flexDirection = "row", flexWrap = "wrap", gap = 4,
                        children = {
                            UI.Label { text = "生命: +" .. (info.statBonus.maxHp or 0), fontSize = FONT_BODY, color = TEXT_GREEN, width = "48%" },
                            UI.Label { text = "攻击: +" .. (info.statBonus.attack or 0), fontSize = FONT_BODY, color = TEXT_GREEN, width = "48%" },
                            UI.Label { text = "防御: +" .. (info.statBonus.defense or 0), fontSize = FONT_BODY, color = TEXT_GREEN, width = "48%" },
                            UI.Label { text = "速度: +" .. (info.statBonus.speed or 0), fontSize = FONT_BODY, color = TEXT_GREEN, width = "48%" },
                        },
                    },
                },
            },
            UI.Panel {
                width = "100%", backgroundColor = SECTION_BG, borderRadius = 8, borderWidth = 1, borderColor = SECTION_BORDER,
                padding = 12, gap = 4,
                children = {
                    UI.Label { text = "刷道说明", fontSize = FONT_SECTION, color = TEXT_DARK, fontWeight = "bold", textAlign = "center" },
                    UI.Label { text = "1. 在「刷道」页领取刷道任务", fontSize = FONT_SMALL, color = TEXT_BROWN },
                    UI.Label { text = "2. 前往目标地图后召唤刷道怪物", fontSize = FONT_SMALL, color = TEXT_BROWN },
                    UI.Label { text = "3. 点击怪物进入战斗，胜利后获得道行", fontSize = FONT_SMALL, color = TEXT_BROWN },
                    UI.Label { text = "4. 自动刷道可自动完成领任务→传送→召唤→战斗→下一轮", fontSize = FONT_SMALL, color = TEXT_BROWN },
                    UI.Label { text = "5. 每日刷道上限：" .. info.dailyLimit .. "轮", fontSize = FONT_SMALL, color = TEXT_BROWN },
                },
            },
        },
    }
end

-- ============================================================================
-- 场景生命周期
-- ============================================================================
function DaoxingScene.OnEnter()
    print("[DaoxingScene] Enter")
    currentTab_ = "dao"
    DaoxingScene.RebuildUI()
end

function DaoxingScene.RebuildUI()
    local tabContent
    if currentTab_ == "dao" then
        tabContent = UI.Panel {
            width = "100%", padding = 12, gap = 10,
            children = {
                CreateDaoInfoCard(),
                CreateDaoQuestPanel(),
                CreateAutoDaoPanel(),
            },
        }
    elseif currentTab_ == "xiuxing" then
        tabContent = UI.Panel {
            width = "100%", padding = 12, gap = 10,
            children = { CreateXiuXingPanel() },
        }
    else
        tabContent = UI.Panel {
            width = "100%", padding = 12, gap = 10,
            children = { CreateInfoPanel() },
        }
    end

    root_ = UI.Panel {
        width = "100%", height = "100%",
        children = {
            UI.Panel {
                position = "absolute", left = 0, top = 0, right = 0, bottom = 0,
                backgroundColor = {20, 15, 10, 200},
            },
            UI.SafeAreaView {
                width = "100%", height = "100%",
                justifyContent = "center", alignItems = "center",
                children = {
                    UI.Panel {
                        width = "88%", maxHeight = "88%",
                        backgroundColor = PANEL_BG, borderRadius = 10, borderWidth = 2.5, borderColor = PANEL_BORDER,
                        overflow = "hidden",
                        children = {
                            CreateTitleBar(),
                            CreateTabs(),
                            UI.ScrollView {
                                flex = 1, flexBasis = 0, width = "100%", scrollDirection = "vertical",
                                children = { tabContent },
                            },
                        },
                    },
                },
            },
        },
    }
    UI.SetRoot(root_, true)
end

function DaoxingScene.OnExit()
    if isAutoDao_ then
        local MainScene = require "UI.MainScene"
        if MainScene.StopAutoDao then MainScene.StopAutoDao() end
        isAutoDao_ = false
    end
    root_ = nil
end

function DaoxingScene.OnUpdate(dt) end

return DaoxingScene

-- ============================================================================
-- ArenaScene.lua - 竞技场界面（竖屏仙侠古卷风）
-- 段位展示 / 对手选择 / 挑战结果 / 战绩历史
-- 对接 ArenaManager + ArenaData
-- ============================================================================

local UI = require("urhox-libs/UI")
local GameConfig    = require "Config.GameConfig"
local ArenaData     = require "Config.ArenaData"
local ArenaManager  = require "Systems.ArenaManager"
local PlayerData    = require "Core.PlayerData"
local GameState     = require "Core.GameState"

local C = GameConfig.Colors
local S = GameConfig.Sizes

---@class ArenaScene
ArenaScene = {}

local root_ = nil
local currentTab_ = "match"          -- match / history
local matchedOpponents_ = {}
local battleResult_ = nil

-- ============================================================================
-- 辅助函数
-- ============================================================================
local function ShowToast(msg, variant)
    UI.Toast.Show(msg, { variant = variant or "info" })
end

--- 渐变横线
local function GoldLine(dir)
    local fromA, toA = dir == "to-right" and 0 or 255, dir == "to-right" and 255 or 0
    return UI.Panel {
        flex = 1, height = 1.5,
        backgroundGradient = {
            type = "linear", direction = dir,
            from = {178, 158, 120, fromA}, to = {178, 158, 120, toA},
        },
    }
end

--- 标题装饰
local function TitleDeco(title)
    return UI.Panel {
        width = "100%", flexDirection = "row", alignItems = "center",
        paddingHorizontal = 10, marginVertical = 4, gap = 6,
        children = {
            GoldLine("to-right"),
            UI.Label { text = "◆", fontSize = 9, fontColor = C.GOLD_ACCENT },
            UI.Label { text = title, fontSize = S.FONT_SUBTITLE, fontColor = C.TEXT_PRIMARY, fontWeight = "bold" },
            UI.Label { text = "◆", fontSize = 9, fontColor = C.GOLD_ACCENT },
            GoldLine("to-left"),
        },
    }
end

local function ElementName(elemId)
    local map = { gold = "金", wood = "木", water = "水", fire = "火", earth = "土" }
    return map[elemId:lower()] or "?"
end

local function ElementColor(elemId)
    local map = {
        gold  = C.ELEMENT_GOLD,  wood  = C.ELEMENT_WOOD,
        water = C.ELEMENT_WATER, fire  = C.ELEMENT_FIRE,
        earth = C.ELEMENT_EARTH,
    }
    return map[elemId:lower()] or C.TEXT_SECONDARY
end

-- ============================================================================
-- 段位信息卡
-- ============================================================================
local function CreateRankCard()
    local info = ArenaManager.GetArenaInfo()
    if not info then
        return UI.Label { text = "竞技数据异常", fontSize = S.FONT_SMALL, fontColor = C.TEXT_HINT }
    end

    local rank = info.rank
    local nextRank = info.nextRank
    local winRate = ArenaManager.GetWinRate()

    -- 段位进度条
    local progressChildren = {}
    if nextRank then
        local range = nextRank.minScore - rank.minScore
        local current = info.score - rank.minScore
        local pct = range > 0 and math.min(1.0, current / range) or 0

        progressChildren = {
            UI.Panel {
                flexDirection = "row", justifyContent = "space-between",
                children = {
                    UI.Label { text = rank.name, fontSize = S.FONT_TINY, fontColor = rank.color, fontWeight = "bold" },
                    UI.Label { text = info.score .. "/" .. nextRank.minScore, fontSize = S.FONT_TINY, fontColor = C.TEXT_SECONDARY },
                    UI.Label { text = nextRank.name, fontSize = S.FONT_TINY, fontColor = nextRank.color, fontWeight = "bold" },
                },
            },
            UI.Panel {
                width = "100%", height = 8,
                backgroundColor = {40, 30, 20, 200}, borderRadius = 4, marginTop = 4,
                overflow = "hidden",
                children = {
                    UI.Panel {
                        width = tostring(math.floor(pct * 100)) .. "%",
                        height = "100%",
                        backgroundGradient = { direction = "to-right", from = rank.color, to = nextRank.color },
                        borderRadius = 4,
                    },
                },
            },
        }
    end

    local streakText = ""
    local streakColor = C.TEXT_SECONDARY
    if info.streak > 0 then
        streakText = info.streak .. "连胜"
        streakColor = {255, 180, 50, 255}
    elseif info.streak < 0 then
        streakText = math.abs(info.streak) .. "连败"
        streakColor = {200, 80, 80, 255}
    end

    return UI.Panel {
        width = "100%", padding = 12, marginBottom = 6,
        backgroundColor = C.PANEL_BG, borderRadius = S.RADIUS_MD,
        borderWidth = 1.5, borderColor = {rank.color[1], rank.color[2], rank.color[3], 150},
        children = {
            -- 段位行
            UI.Panel {
                flexDirection = "row", alignItems = "center", gap = 10,
                children = {
                    -- 段位徽章
                    UI.Panel {
                        width = 50, height = 50, borderRadius = 25,
                        backgroundColor = {rank.color[1], rank.color[2], rank.color[3], 60},
                        borderWidth = 2, borderColor = rank.color,
                        justifyContent = "center", alignItems = "center",
                        children = {
                            UI.Label { text = string.sub(rank.name, 1, 2), fontSize = S.FONT_BODY, fontColor = rank.color, fontWeight = "bold" },
                        },
                    },
                    -- 分数与统计
                    UI.Panel {
                        flex = 1,
                        children = {
                            UI.Panel {
                                flexDirection = "row", alignItems = "center", gap = 6,
                                children = {
                                    UI.Label { text = info.score .. "分", fontSize = S.FONT_TITLE, fontColor = C.TEXT_GOLD, fontWeight = "bold" },
                                    streakText ~= "" and UI.Panel {
                                        paddingHorizontal = 5, paddingVertical = 1,
                                        backgroundColor = {streakColor[1], streakColor[2], streakColor[3], 30},
                                        borderRadius = 3,
                                        children = {
                                            UI.Label { text = streakText, fontSize = S.FONT_TINY, fontColor = streakColor, fontWeight = "bold" },
                                        },
                                    } or nil,
                                },
                            },
                            UI.Panel {
                                flexDirection = "row", gap = 12, marginTop = 2,
                                children = {
                                    UI.Label { text = info.winCount .. "胜 " .. info.loseCount .. "负", fontSize = S.FONT_TINY, fontColor = C.TEXT_SECONDARY },
                                    UI.Label { text = "胜率" .. winRate .. "%", fontSize = S.FONT_TINY, fontColor = winRate >= 50 and {100, 200, 100, 255} or {200, 100, 100, 255} },
                                },
                            },
                        },
                    },
                    -- 今日挑战
                    UI.Panel {
                        alignItems = "center",
                        children = {
                            UI.Label { text = info.dailyChallenges .. "/" .. info.maxChallenges, fontSize = S.FONT_BODY,
                                fontColor = info.dailyChallenges < info.maxChallenges and C.TEXT_PRIMARY or C.HP_RED, fontWeight = "bold" },
                            UI.Label { text = "今日挑战", fontSize = S.FONT_TINY, fontColor = C.TEXT_HINT },
                        },
                    },
                },
            },
            -- 进度条
            #progressChildren > 0 and UI.Panel { width = "100%", marginTop = 8, children = progressChildren } or nil,
        },
    }
end

-- ============================================================================
-- 对手卡片
-- ============================================================================
local function CreateOpponentCard(npc)
    local p = PlayerData.GetPlayer()
    local playerPower = p and ArenaManager.CalcPlayerPower(p) or 0
    local ratio = playerPower > 0 and npc.power / playerPower or 1.0

    local diffText, diffColor
    if ratio <= 0.7 then diffText = "容易"; diffColor = {100, 200, 100, 255}
    elseif ratio <= 1.0 then diffText = "适中"; diffColor = {200, 200, 100, 255}
    elseif ratio <= 1.4 then diffText = "困难"; diffColor = {220, 140, 60, 255}
    else diffText = "极难"; diffColor = {220, 60, 60, 255} end

    local elemColor = ElementColor(npc.element)

    return UI.Panel {
        width = "100%", padding = 10, marginBottom = 6,
        backgroundColor = C.PANEL_BG, borderRadius = S.RADIUS_MD,
        borderWidth = 1, borderColor = C.DIVIDER,
        children = {
            UI.Panel {
                flexDirection = "row", alignItems = "center", gap = 8,
                children = {
                    -- 元素徽章
                    UI.Panel {
                        width = 38, height = 38, borderRadius = 19,
                        backgroundColor = {elemColor[1], elemColor[2], elemColor[3], 50},
                        borderWidth = 1.5, borderColor = elemColor,
                        justifyContent = "center", alignItems = "center",
                        children = { UI.Label { text = ElementName(npc.element), fontSize = S.FONT_BODY, fontColor = elemColor, fontWeight = "bold" } },
                    },
                    -- 名字与等级
                    UI.Panel {
                        flex = 1,
                        children = {
                            UI.Panel {
                                flexDirection = "row", alignItems = "center", gap = 6,
                                children = {
                                    UI.Label { text = npc.name, fontSize = S.FONT_BODY, fontColor = C.TEXT_PRIMARY, fontWeight = "bold" },
                                    UI.Panel {
                                        paddingHorizontal = 4, paddingVertical = 1,
                                        backgroundColor = {diffColor[1], diffColor[2], diffColor[3], 30}, borderRadius = 3,
                                        children = { UI.Label { text = diffText, fontSize = S.FONT_TINY, fontColor = diffColor } },
                                    },
                                },
                            },
                            UI.Label { text = "Lv." .. npc.level .. "  战力" .. npc.power, fontSize = S.FONT_TINY, fontColor = C.TEXT_SECONDARY, marginTop = 2 },
                        },
                    },
                    -- 挑战按钮
                    UI.Button {
                        text = "挑战", variant = "primary", size = "sm",
                        onClick = function()
                            local canDo, reason = ArenaManager.CanChallenge()
                            if not canDo then ShowToast(reason, "warning"); return end
                            local msg, err = ArenaManager.DoChallenge(npc.id)
                            if err then
                                ShowToast(err, "error")
                                return
                            end
                            battleResult_ = nil
                            ShowToast(msg or "进入竞技场战斗！", "success")
                            GameState.ChangeState("BATTLE")
                        end,
                    },
                },
            },
            -- 属性条
            UI.Panel {
                flexDirection = "row", gap = 14, marginTop = 6,
                children = {
                    UI.Label { text = "血:" .. npc.stats.maxHp,   fontSize = S.FONT_TINY, fontColor = C.HP_GREEN },
                    UI.Label { text = "攻:" .. npc.stats.attack,  fontSize = S.FONT_TINY, fontColor = {220, 150, 80, 255} },
                    UI.Label { text = "防:" .. npc.stats.defense, fontSize = S.FONT_TINY, fontColor = {100, 160, 220, 255} },
                    UI.Label { text = "速:" .. npc.stats.speed,   fontSize = S.FONT_TINY, fontColor = {180, 200, 100, 255} },
                },
            },
        },
    }
end

-- ============================================================================
-- 赛季/每日奖励区
-- ============================================================================
local function CreateRewardSection()
    local p = PlayerData.GetPlayer()
    if not p then return nil end

    local info = ArenaManager.GetArenaInfo()
    if not info then return nil end

    local children = {}

    -- 每日奖励
    local dailyReward = ArenaData.GetDailyReward(info.rank.id)
    if dailyReward then
        table.insert(children, UI.Panel {
            width = "100%", padding = 8, marginTop = 4,
            backgroundColor = {55, 40, 25, 200}, borderRadius = S.RADIUS_SM,
            borderWidth = 1, borderColor = C.GOLD_DARK,
            children = {
                UI.Panel {
                    flexDirection = "row", alignItems = "center", justifyContent = "space-between",
                    children = {
                        UI.Label { text = "每日奖励 (" .. info.rank.name .. ")", fontSize = S.FONT_SMALL, fontColor = C.TEXT_GOLD, fontWeight = "bold" },
                        UI.Label { text = "银元宝+" .. dailyReward.silver .. "  荣誉+" .. dailyReward.honor,
                            fontSize = S.FONT_TINY, fontColor = {150, 220, 150, 255} },
                    },
                },
            },
        })
    end

    -- 赛季奖励
    if ArenaManager.CanClaimSeasonReward() then
        local seasonReward = ArenaData.GetSeasonReward(info.rank.id)
        local rewardText = "赛季奖励"
        if seasonReward then
            local parts = {}
            if seasonReward.silver then table.insert(parts, "银元宝+" .. seasonReward.silver) end
            if seasonReward.gold then table.insert(parts, "金元券+" .. seasonReward.gold) end
            rewardText = "赛季奖励: " .. table.concat(parts, " ")
        end

        table.insert(children, UI.Panel {
            width = "100%", padding = 8, marginTop = 4,
            backgroundColor = {60, 50, 20, 230}, borderRadius = S.RADIUS_SM,
            borderWidth = 1.5, borderColor = {200, 180, 50, 150},
            flexDirection = "row", alignItems = "center", justifyContent = "space-between",
            children = {
                UI.Label { text = rewardText, fontSize = S.FONT_SMALL, fontColor = {255, 220, 80, 255}, fontWeight = "bold" },
                UI.Button { text = "领取", variant = "primary", size = "sm",
                    onClick = function()
                        local ok, msg = ArenaManager.ClaimSeasonReward()
                        ShowToast(msg or (ok and "领取成功" or "领取失败"), ok and "success" or "error")
                        ArenaScene.RebuildUI()
                    end,
                },
            },
        })
    end

    return #children > 0 and UI.Panel { width = "100%", children = children } or nil
end

-- ============================================================================
-- 战斗结果弹窗
-- ============================================================================
local function CreateBattleResultPanel()
    if not battleResult_ then return nil end

    local r = battleResult_
    local isWin = r.win
    local bgColor = isWin and {40, 60, 30, 240} or {60, 30, 30, 240}
    local borderColor = isWin and {100, 200, 80, 200} or {200, 80, 80, 200}
    local titleColor = isWin and {100, 255, 100, 255} or {255, 100, 100, 255}

    local rewardParts = {}
    if r.expReward and r.expReward > 0 then table.insert(rewardParts, "经验+" .. r.expReward) end
    if r.copperReward and r.copperReward > 0 then table.insert(rewardParts, "铜钱+" .. r.copperReward) end
    local scorePrefix = r.scoreChange >= 0 and "+" or ""
    table.insert(rewardParts, "积分" .. scorePrefix .. r.scoreChange)

    local streakInfo = ""
    if r.streak and r.streak > 1 then streakInfo = r.streak .. "连胜!"
    elseif r.streak and r.streak < -1 then streakInfo = math.abs(r.streak) .. "连败" end

    return UI.Panel {
        width = "100%", padding = 12, marginBottom = 6,
        backgroundColor = bgColor, borderRadius = S.RADIUS_LG,
        borderWidth = 2, borderColor = borderColor,
        children = {
            UI.Panel {
                flexDirection = "row", alignItems = "center", justifyContent = "space-between",
                children = {
                    UI.Label { text = isWin and "挑战胜利" or "挑战失败", fontSize = S.FONT_TITLE, fontColor = titleColor, fontWeight = "bold" },
                    streakInfo ~= "" and UI.Label { text = streakInfo, fontSize = S.FONT_SMALL,
                        fontColor = isWin and {255, 220, 50, 255} or {200, 100, 100, 255}, fontWeight = "bold" } or nil,
                },
            },
            r.newRank and UI.Panel {
                flexDirection = "row", justifyContent = "space-between", marginTop = 6,
                children = {
                    UI.Label { text = "段位: " .. r.newRank.name, fontSize = S.FONT_SMALL, fontColor = r.newRank.color, fontWeight = "bold" },
                    UI.Label { text = "积分: " .. (r.newScore or 0), fontSize = S.FONT_SMALL, fontColor = C.TEXT_GOLD },
                },
            } or nil,
            UI.Label { text = "战斗" .. (r.finalRound or 1) .. "回合", fontSize = S.FONT_TINY, fontColor = C.TEXT_SECONDARY, marginTop = 4 },
            UI.Label { text = "奖励: " .. table.concat(rewardParts, "  "), fontSize = S.FONT_SMALL, fontColor = {150, 220, 150, 255}, marginTop = 4 },
            UI.Panel { width = "100%", alignItems = "center", marginTop = 8,
                children = {
                    UI.Button { text = "继续", variant = "primary", size = "sm",
                        onClick = function()
                            battleResult_ = nil
                            matchedOpponents_ = ArenaManager.GetMatchedOpponents()
                            ArenaScene.RebuildUI()
                        end,
                    },
                },
            },
        },
    }
end

-- ============================================================================
-- 对战页
-- ============================================================================
local function BuildMatchTab()
    local children = {}

    local resultPanel = CreateBattleResultPanel()
    if resultPanel then table.insert(children, resultPanel) end

    table.insert(children, CreateRankCard())

    local rewardSection = CreateRewardSection()
    if rewardSection then table.insert(children, rewardSection) end

    -- 分割 + 对手选择
    table.insert(children, TitleDeco("选择对手"))

    -- 换一批按钮
    table.insert(children, UI.Panel {
        width = "100%", alignItems = "flex-end", marginBottom = 4,
        children = {
            UI.Button { text = "🔄 换一批", variant = "text", size = "sm",
                onClick = function()
                    matchedOpponents_ = ArenaManager.GetMatchedOpponents()
                    ArenaScene.RebuildUI()
                end,
            },
        },
    })

    for _, npc in ipairs(matchedOpponents_) do
        table.insert(children, CreateOpponentCard(npc))
    end

    if #matchedOpponents_ == 0 then
        table.insert(children, UI.Label {
            text = "暂无可匹配的对手", fontSize = S.FONT_SMALL, fontColor = C.TEXT_HINT,
            textAlign = "center", marginTop = 20, width = "100%",
        })
    end

    return children
end

-- ============================================================================
-- 战绩页
-- ============================================================================
local function BuildHistoryTab()
    local history = ArenaManager.GetHistory()
    local children = {
        TitleDeco("最近战绩"),
        UI.Panel { width = "100%", paddingHorizontal = 6, children = {
            UI.Panel {
                flexDirection = "row", paddingVertical = 6,
                borderBottomWidth = 1, borderBottomColor = C.GOLD_ACCENT,
                children = {
                    UI.Label { text = "结果", fontSize = S.FONT_SMALL, fontColor = C.TEXT_HINT, width = 48 },
                    UI.Label { text = "对手", fontSize = S.FONT_SMALL, fontColor = C.TEXT_HINT, flex = 1 },
                    UI.Label { text = "积分", fontSize = S.FONT_SMALL, fontColor = C.TEXT_HINT, width = 48, textAlign = "right" },
                },
            },
        }},
    }

    if #history == 0 then
        table.insert(children, UI.Label {
            text = "暂无战斗记录", fontSize = S.FONT_SMALL, fontColor = C.TEXT_HINT,
            textAlign = "center", marginTop = 24, width = "100%",
        })
        return children
    end

    for _, rec in ipairs(history) do
        local isWin = rec.win
        local scorePrefix = rec.scoreChange >= 0 and "+" or ""
        table.insert(children, UI.Panel {
            width = "100%", paddingVertical = 8, paddingHorizontal = 10, marginBottom = 4,
            backgroundColor = isWin and {40, 55, 30, 180} or {55, 30, 30, 180},
            borderRadius = S.RADIUS_SM,
            borderWidth = 1, borderColor = isWin and {80, 140, 60, 80} or {140, 60, 60, 80},
            children = {
                UI.Panel {
                    flexDirection = "row", alignItems = "center", gap = 6,
                    children = {
                        UI.Label { text = isWin and "胜" or "败", fontSize = S.FONT_SMALL,
                            fontColor = isWin and {100, 255, 100, 255} or {255, 100, 100, 255},
                            fontWeight = "bold", width = 30, textAlign = "center" },
                        UI.Label { text = rec.opponentName .. " Lv." .. rec.opponentLevel,
                            fontSize = S.FONT_SMALL, fontColor = C.TEXT_PRIMARY, flex = 1 },
                        UI.Label { text = scorePrefix .. rec.scoreChange, fontSize = S.FONT_SMALL,
                            fontColor = rec.scoreChange >= 0 and {100, 200, 100, 255} or {200, 100, 100, 255},
                            fontWeight = "bold" },
                    },
                },
                UI.Panel {
                    flexDirection = "row", gap = 10, marginTop = 2,
                    children = {
                        rec.expReward and rec.expReward > 0 and UI.Label { text = "经验+" .. rec.expReward, fontSize = S.FONT_TINY, fontColor = C.EXP_YELLOW } or nil,
                        rec.copperReward and rec.copperReward > 0 and UI.Label { text = "铜钱+" .. rec.copperReward, fontSize = S.FONT_TINY, fontColor = {200, 170, 100, 255} } or nil,
                    },
                },
            },
        })
    end

    return children
end

-- ============================================================================
-- 标签栏
-- ============================================================================
local function CreateTabBar()
    local tabs = { { key = "match", label = "对战" }, { key = "history", label = "战绩" } }
    local items = {}
    for _, t in ipairs(tabs) do
        local isActive = t.key == currentTab_
        table.insert(items, UI.Panel {
            flex = 1, height = 42,
            justifyContent = "center", alignItems = "center",
            backgroundColor = isActive and C.GOLD_PRIMARY or C.TRANSPARENT,
            borderRadius = S.RADIUS_MD,
            onClick = function()
                if currentTab_ ~= t.key then currentTab_ = t.key; ArenaScene.RebuildUI() end
            end,
            children = {
                UI.Label {
                    text = t.label, fontSize = isActive and S.FONT_BODY or S.FONT_SMALL,
                    fontColor = isActive and C.TEXT_WHITE or C.TEXT_SECONDARY,
                    fontWeight = isActive and "bold" or "normal",
                },
            },
        })
    end
    return UI.Panel {
        width = "100%", flexDirection = "row", gap = 4,
        paddingHorizontal = 8, paddingVertical = 4,
        backgroundColor = {60, 40, 25, 200}, borderRadius = S.RADIUS_MD,
        children = items,
    }
end

-- ============================================================================
-- 场景生命周期
-- ============================================================================
function ArenaScene.OnEnter()
    print("[ArenaScene] Enter")
    currentTab_ = "match"
    battleResult_ = nil

    local p = PlayerData.GetPlayer()
    if p then
        ArenaManager.EnsureArenaData(p)
        ArenaManager.CheckDailyReset(p)
    end

    matchedOpponents_ = ArenaManager.GetMatchedOpponents()
    ArenaScene.RebuildUI()
end

function ArenaScene.RebuildUI()
    local contentChildren
    if currentTab_ == "history" then
        contentChildren = BuildHistoryTab()
    else
        contentChildren = BuildMatchTab()
    end

    root_ = UI.SafeAreaView {
        width = "100%", height = "100%",
        children = {
            UI.Panel {
                width = "100%", height = "100%",
                backgroundColor = C.RICE_PAPER,
                children = {
                    -- 顶部标题栏
                    UI.Panel {
                        width = "100%", height = S.STATUS_BAR_H + 4,
                        flexDirection = "row", alignItems = "center",
                        paddingHorizontal = 10,
                        backgroundColor = C.PANEL_HEADER,
                        borderBottomWidth = 3, borderBottomColor = C.GOLD_DARK,
                        children = {
                            UI.Button {
                                text = "< 返回", variant = "text",
                                onClick = function() GameState.ChangeState("MAIN_SCENE") end,
                            },
                            UI.Panel { flex = 1 },
                            UI.Label {
                                text = "✦ 竞技场 ✦", fontSize = S.FONT_TITLE,
                                fontColor = C.TEXT_GOLD, fontWeight = "bold",
                            },
                            UI.Panel { flex = 1 },
                            UI.Panel { width = 64 },
                        },
                    },
                    -- 标签栏
                    UI.Panel {
                        width = "100%", paddingHorizontal = 8, paddingVertical = 4,
                        children = { CreateTabBar() },
                    },
                    -- 内容区
                    UI.ScrollView {
                        flex = 1, width = "100%",
                        children = {
                            UI.Panel {
                                width = "100%", paddingHorizontal = 8, paddingVertical = 6,
                                children = contentChildren,
                            },
                        },
                    },
                },
            },
        },
    }
    UI.SetRoot(root_)
end

function ArenaScene.OnExit()
    print("[ArenaScene] Exit")
    battleResult_ = nil
    matchedOpponents_ = {}
    root_ = nil
end

function ArenaScene.OnUpdate(dt) end

return ArenaScene

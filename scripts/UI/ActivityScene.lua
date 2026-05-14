-- ============================================================================
-- ActivityScene.lua - 日常活动面板（竖屏仙侠古卷风）
-- 师门/除暴/降妖/伏魔/八仙/通天/白帮忙/十绝阵/修法界/押镖/海盗/试道
-- 对接 DailyActivitySystem + DailyActivitySystem_addon
-- ============================================================================

local UI = require("urhox-libs/UI")
local GameState   = require "Core.GameState"
local GameConfig  = require "Config.GameConfig"
local PlayerData  = require "Core.PlayerData"
local DailySys    = require "Systems.DailyActivitySystem"
local DailyAddon  = require "Systems.DailyActivitySystem_addon"
local TongtianMgr = require "Systems.TongtianManager"
local ActivityManager = require "Systems.ActivityManager"

local C = GameConfig.Colors
local S = GameConfig.Sizes

local ActivityScene = {}
local root_ = nil

-- ============================================================================
-- 辅助函数
-- ============================================================================
local function ShowToast(msg, variant)
    UI.Toast.Show(msg, { variant = variant or "info" })
end

--- 装饰分隔线 ◆
local function DecoLine()
    return UI.Panel {
        width = "60%", height = 1.5, alignSelf = "center",
        backgroundGradient = {
            type = "linear", direction = "to-right",
            from = {178, 158, 120, 0}, to = {178, 158, 120, 180},
        },
    }
end

--- 渐隐横线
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
        width = "100%", flexDirection = "row", alignItems = "center", gap = 6,
        paddingHorizontal = 12, marginVertical = 6,
        children = {
            GoldLine("to-right"),
            UI.Label { text = "◆", fontSize = 10, fontColor = C.GOLD_ACCENT },
            UI.Label { text = title, fontSize = S.FONT_SUBTITLE, fontColor = C.TEXT_PRIMARY, fontWeight = "bold" },
            UI.Label { text = "◆", fontSize = 10, fontColor = C.GOLD_ACCENT },
            GoldLine("to-left"),
        },
    }
end

--- 统一风格卡片
local function Card(children)
    return UI.Panel {
        width = "100%", padding = 10, marginBottom = 6,
        backgroundColor = {245, 238, 225, 255}, borderRadius = S.RADIUS_MD,
        borderWidth = 1.5, borderColor = {195, 172, 130, 200},
        children = children,
    }
end

--- 属性行
local function InfoRow(label, value, valueColor)
    return UI.Panel {
        width = "100%", flexDirection = "row", justifyContent = "space-between",
        paddingVertical = 3,
        children = {
            UI.Label { text = label, fontSize = S.FONT_SMALL, fontColor = C.TEXT_HINT },
            UI.Label { text = value, fontSize = S.FONT_SMALL, fontColor = valueColor or C.TEXT_PRIMARY, fontWeight = "bold" },
        },
    }
end

--- 金色按钮
local function GoldBtn(text, onClick, opts)
    opts = opts or {}
    local disabled = opts.disabled or false
    return UI.Button {
        width = opts.width or 68, height = opts.height or 34,
        backgroundGradient = not disabled and {
            type = "linear", direction = "to-bottom",
            from = {240, 220, 170, 255}, to = {210, 185, 130, 255},
        } or nil,
        backgroundColor = disabled and {195, 190, 180, 255} or nil,
        borderRadius = 6, borderWidth = 1.5,
        borderColor = disabled and {175, 170, 160, 255} or {180, 155, 90, 255},
        justifyContent = "center", alignItems = "center",
        disabled = disabled, onClick = onClick,
        children = {
            UI.Label {
                text = text, fontSize = S.FONT_TINY,
                fontColor = disabled and {140, 135, 125, 255} or {65, 38, 10, 255},
                fontWeight = "bold",
            },
        },
    }
end

-- ============================================================================
-- 活动卡片构建
-- ============================================================================

--- 活动ID兼容：UI沿用端游名称，系统内部分为基础日常/拓展日常
local BASE_ACTIVITY = {
    shimen   = { sys = DailySys.Shiji,    countKey = "dailyShiji" },
    chubao   = { sys = DailySys.Chubao,   countKey = "dailyChubao" },
    jiangyao = { sys = DailySys.Xiangyao, countKey = "dailyXiangyao" },
    fumo     = { sys = DailySys.Fumo,     countKey = "dailyFumo" },
    baxian   = { sys = DailySys.Baxian,   countKey = "dailyBaxian", once = true },
}

--- 从 DailyActivitySystem 获取活动真实进度
local function GetActivityProgress(p)
    local info = {}
    -- 基础活动（DailyActivitySystem）：修正 shimen/jiangyao 与系统 Shiji/Xiangyao 的命名差异
    info.shimen   = { count = DailySys.Shiji.GetCount(p), max = DailySys.Shiji.GetMaxCount() }
    info.chubao   = { count = p.dailyChubao or 0, max = DailySys.Chubao.GetMaxCount() }
    info.jiangyao = { count = p.dailyXiangyao or 0, max = DailySys.Xiangyao.GetMaxCount() }
    info.fumo     = { count = p.dailyFumo or 0, max = DailySys.Fumo.GetMaxCount() }
    info.baxian   = { done = p.dailyBaxian or false, max = 1 }

    local ttInfo = TongtianMgr.GetInfo and TongtianMgr.GetInfo(p) or nil
    info.tongtian = {
        done = (ttInfo and (ttInfo.dailyCleared or ttInfo.clearedToday)) or (p.dailyTongtian or false),
        max = "100层",
    }

    -- 拓展活动（DailyActivitySystem_addon）
    DailyAddon.EnsureData(p)
    for _, a in ipairs(DailyAddon.ActivityCatalog) do
        if not info[a.id] then
            local remaining = DailyAddon.GetRemaining(p, a.id)
            info[a.id] = {
                count = (a.dailyLimit or 1) - remaining,
                max = a.dailyLimit or 1,
                remaining = remaining,
            }
        end
    end
    return info
end

--- 获取活动可执行状态
local function CanDoActivity(p, key)
    local base = BASE_ACTIVITY[key]
    if base then return base.sys.CanDo(p) end
    if key == "tongtian" then
        local can, msg = TongtianMgr.CanEnter(p)
        if not can then return false, msg end
        local info = TongtianMgr.GetInfo(p)
        if info and (info.dailyCleared or info.clearedToday) then return false, "今日已通关" end
        return true
    end
    -- addon activities：UI未组队时按单人预览，组队活动会给出真实限制提示
    return DailyAddon.CanJoin(p, key)
end

--- 执行活动：优先走真实 Systems 逻辑，避免 standalone ActionClient 只回调不落盘
local function DoActivity(p, act)
    if act.key == "tongtian" then
        GameState.ChangeState("TONGTIAN")
        return
    end

    local base = BASE_ACTIVITY[act.key]
    if base then
        local ok, msg = base.sys.DoTask(p)
        ShowToast(msg or (ok and "任务已开始" or "任务失败"), ok and "success" or "error")
        if ok and (act.key == "chubao" or act.key == "jiangyao" or act.key == "fumo" or act.key == "baxian") then
            GameState.ChangeState("BATTLE")
        end
        ActivityScene.RebuildUI()
        return
    end

    local ok, msg = DailyAddon.MarkComplete(p, act.key)
    ShowToast(msg or (ok and "活动完成" or "活动失败"), ok and "success" or "error")
    ActivityScene.RebuildUI()
end

-- ============================================================================
-- 活动定义（完整列表）
-- ============================================================================
local ACTIVITIES = {
    { key = "shimen",    name = "师门任务",  icon = "📜", level = "20级",  color = {80, 200, 80, 255},
      desc = "拜见师尊，完成二十环任务", time = "全天" },
    { key = "chubao",    name = "除暴",      icon = "⚔",  level = "20-40级", color = {220, 180, 80, 255},
      desc = "组队缉拿强盗，前期道行来源", time = "全天" },
    { key = "jiangyao",  name = "降妖",      icon = "👹",  level = "41-80级", color = {180, 120, 220, 255},
      desc = "组队降服妖王，中期核心", time = "全天" },
    { key = "fumo",      name = "伏魔",      icon = "💀",  level = "81级+",   color = {220, 80, 80, 255},
      desc = "挑战高阶魔物，海量道行", time = "全天" },
    { key = "baxian",    name = "八仙梦境",  icon = "🏮",  level = "60级+",   color = {100, 200, 220, 255},
      desc = "单人剧情副本，大量道行+武学", time = "全天" },
    { key = "tongtian",  name = "通天塔",    icon = "🏯",  level = "70级+",   color = {200, 120, 200, 255},
      desc = "单人爬塔，层越高奖励越好", time = "全天" },
    { key = "baibangmang", name = "白帮忙",  icon = "🤝",  level = "30级+",   color = {150, 190, 100, 255},
      desc = "助人解难，选经验或道行奖励", time = "全天" },
    { key = "shijuezhen",  name = "十绝阵",  icon = "🌀",  level = "60级+",   color = {200, 140, 60, 255},
      desc = "十层阵法，五行克制挑战", time = "全天" },
    { key = "xiufajie",  name = "修法界",    icon = "🔮",  level = "70级+",   color = {140, 110, 200, 255},
      desc = "连续击败护法，修法奖励", time = "全天" },
    { key = "escort",    name = "押镖",      icon = "🚩",  level = "50级+",   color = {200, 170, 60, 255},
      desc = "护送镖车，得银元宝铜钱", time = "12:00-24:00" },
    { key = "haidao",    name = "海盗入侵",  icon = "🏴",  level = "40级+",   color = {180, 100, 60, 255},
      desc = "整点清剿海盗，随机道具", time = "12:30/20:30" },
    { key = "shidao",    name = "试道大会",  icon = "🏆",  level = "60级+",   color = {220, 180, 50, 255},
      desc = "跨服竞技，积分称号奖励", time = "周六20:00" },
}

-- ============================================================================
-- 构建活动卡片
-- ============================================================================
local function CreateActivityCard(act, p)
    local progress = GetActivityProgress(p)
    local pinfo = progress[act.key]
    local canDo, reason = CanDoActivity(p, act.key)

    local progressText = ""
    local btnText = "前往"
    local completed = false

    if act.key == "baxian" or act.key == "tongtian" then
        if pinfo and pinfo.done then
            progressText = "今日已完成"
            btnText = "已完成"
            completed = true
        elseif act.key == "tongtian" then
            local floor = TongtianMgr.GetFloor(p)
            progressText = "第" .. (floor or 1) .. "层"
        else
            progressText = "可挑战"
        end
    else
        local count = pinfo and pinfo.count or 0
        local maxC = pinfo and pinfo.max or 1
        if type(maxC) == "string" then
            progressText = maxC
        else
            progressText = count .. "/" .. maxC
            if count >= maxC then
                btnText = "已完成"
                completed = true
            end
        end
    end

    if not canDo and not completed then
        btnText = "锁定"
    end

    return UI.Panel {
        width = "100%", padding = 8, marginBottom = 5,
        backgroundColor = {245, 238, 225, 255},
        borderRadius = S.RADIUS_MD, borderWidth = 1.5,
        borderColor = not completed and (canDo and act.color or {195, 172, 130, 200})
                     or {180, 170, 160, 200},
        flexDirection = "row", alignItems = "center", gap = 8,
        children = {
            -- 图标
            UI.Panel {
                width = 42, height = 42,
                backgroundColor = not completed and (act.color or {140, 120, 100, 180})
                                or {180, 170, 160, 200},
                borderRadius = 8,
                justifyContent = "center", alignItems = "center",
                children = { UI.Label { text = act.icon, fontSize = 22 } },
            },
            -- 文字
            UI.Panel {
                flex = 1, gap = 2,
                children = {
                    UI.Panel {
                        flexDirection = "row", justifyContent = "space-between",
                        children = {
                            UI.Label {
                                text = act.name, fontSize = S.FONT_BODY,
                                fontColor = C.TEXT_PRIMARY, fontWeight = "bold",
                            },
                            UI.Label {
                                text = progressText, fontSize = S.FONT_SMALL,
                                fontColor = completed and {180, 170, 160, 255}
                                        or (canDo and act.color or C.TEXT_HINT),
                                fontWeight = "bold",
                            },
                        },
                    },
                    UI.Label {
                        text = act.desc, fontSize = S.FONT_TINY,
                        fontColor = C.TEXT_SECONDARY,
                    },
                    UI.Panel {
                        flexDirection = "row", justifyContent = "space-between",
                        children = {
                            UI.Label {
                                text = "等级: " .. act.level,
                                fontSize = 10, fontColor = C.TEXT_HINT,
                            },
                            UI.Label {
                                text = act.time,
                                fontSize = 10, fontColor = {140, 120, 100, 255},
                            },
                        },
                    },
                },
            },
            -- 按钮
            GoldBtn(btnText, function()
                if not canDo then
                    ShowToast(reason or "条件不满足", "warning")
                    return
                end
                DoActivity(p, act)
            end, { disabled = not canDo and not completed }),
        },
    }
end

-- ============================================================================
-- 场景生命周期
-- ============================================================================
function ActivityScene.OnEnter()
    ActivityScene.RebuildUI()
end

function ActivityScene.OnExit()
    if root_ then root_:Destroy() end
    root_ = nil
end

function ActivityScene.OnUpdate(dt) end

function ActivityScene.RebuildUI()
    if root_ then root_:Destroy() end
    local p = PlayerData.GetPlayer()
    if not p then return end

    local activityCards = {}
    for _, act in ipairs(ACTIVITIES) do
        table.insert(activityCards, CreateActivityCard(act, p))
    end

    -- 今日总结
    local totalDone, totalAll = 0, #ACTIVITIES
    local progress = GetActivityProgress(p)
    local activityScore = ActivityManager.GetTotalScore and ActivityManager.GetTotalScore() or 0
    for _, act in ipairs(ACTIVITIES) do
        local pinfo = progress[act.key]
        if act.key == "baxian" or act.key == "tongtian" then
            if pinfo and pinfo.done then totalDone = totalDone + 1 end
        else
            local count = pinfo and pinfo.count or 0
            local maxC = pinfo and pinfo.max or 1
            if type(maxC) ~= "string" and count >= maxC then totalDone = totalDone + 1 end
        end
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
                        backgroundColor = C.PANEL_HEADER,
                        borderBottomWidth = 3, borderBottomColor = C.GOLD_DARK,
                        children = {
                            UI.Button {
                                text = "< 返回", variant = "text",
                                marginLeft = 4,
                                onClick = function()
                                    GameState.ChangeState("MAIN_SCENE")
                                end,
                            },
                            UI.Panel { flex = 1 },
                            UI.Label {
                                text = "✦ 每日活动 ✦", fontSize = S.FONT_TITLE,
                                fontColor = C.TEXT_GOLD, fontWeight = "bold",
                            },
                            UI.Panel { flex = 1 },
                            UI.Panel { width = 64 },
                        },
                    },

                    -- 今日进度
                    UI.Panel {
                        width = "100%", paddingHorizontal = 10, paddingTop = 6,
                        children = {
                            Card({
                                UI.Panel {
                                    flexDirection = "row", justifyContent = "space-between",
                                    alignItems = "center",
                                    children = {
                                        UI.Label {
                                            text = "今日进度", fontSize = S.FONT_SMALL,
                                            fontColor = C.TEXT_PRIMARY, fontWeight = "bold",
                                        },
                                        UI.Label {
                                            text = totalDone .. "/" .. totalAll .. " 项完成  活跃度:" .. activityScore,
                                            fontSize = S.FONT_SMALL,
                                            fontColor = totalDone >= totalAll and {100, 200, 100, 255}
                                                    or C.TEXT_GOLD,
                                            fontWeight = "bold",
                                        },
                                    },
                                },
                            }),
                        },
                    },

                    -- 活动列表
                    TitleDeco("活动列表"),

                    UI.ScrollView {
                        flex = 1, width = "100%",
                        paddingHorizontal = 8,
                        children = {
                            UI.Panel {
                                width = "100%", paddingVertical = 4,
                                flexDirection = "column", gap = 2,
                                children = activityCards,
                            },
                        },
                    },
                },
            },
        },
    }
    UI.SetRoot(root_)
end

return ActivityScene

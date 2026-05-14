-- ============================================================================
-- TribulationScene.lua — 渡劫飞升系统 UI（竖屏仙侠古卷风）
-- 功能：渡劫状态展示、引路人之旅（8步）、元婴/血婴选择、
--       仙道难（7步）、飞升信息、仙魔属性分配
-- 框架：urhox-libs/UI（参考 WuShenShanScene / BrotherhoodScene 风格）
-- 对接：TribulationManager, PlayerData, ActionClient
-- 1:1 还原问道端游渡劫飞升界面
-- ============================================================================

local UI = require("urhox-libs/UI")
local GameState = require "Core.GameState"
local PlayerData = require "Core.PlayerData"
local TribulationManager = require "Systems.TribulationManager"
local ActionClient = require "network.ActionClient"

local TribulationScene = {}
local root_ = nil

-- ============================================================================
-- 仙侠古卷配色（统一色板）
-- ============================================================================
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
local TEXT_RED        = {190, 50, 50, 255}
local TEXT_GREEN      = {50, 140, 50, 255}
local BTN_GOLD_BG     = {215, 170, 55, 255}
local BTN_GOLD_BORDER = {185, 142, 35, 255}
local BTN_TEXT        = {65, 38, 10, 255}
local BTN_DISABLED    = {195, 190, 180, 255}
local BTN_RED         = {200, 70, 70, 255}
local BTN_RED_BORDER  = {160, 45, 45, 255}
local CARD_BG         = {215, 195, 165, 220}
local CARD_BORDER     = {170, 145, 105, 150}
local CLOSE_BG        = {180, 50, 35, 240}
local OVERLAY_BG      = {0, 0, 0, 120}
local PROGRESS_FILL   = {135, 170, 95, 255}
local PROGRESS_BG     = {190, 180, 158, 255}

-- ============================================================================
-- 字体常量
-- ============================================================================
local FONT_TITLE     = 18
local FONT_SUBTITLE  = 15
local FONT_SECTION   = 14
local FONT_BODY      = 13
local FONT_BTN       = 13
local FONT_SMALL     = 11
local FONT_TINY      = 10

-- ============================================================================
-- 辅助函数
-- ============================================================================

--- Toast 消息包装（nil 安全）
local function ShowToast(msg, variant)
    if not msg or msg == "" then return end
    if UI.Toast and UI.Toast.Show then
        UI.Toast.Show(msg, { variant = variant or "info" })
    end
end

--- 金色分隔线（从 BrotherhoodScene 移植）
local function GoldLine(dir)
    local fromA, toA = dir == "to-right" and 0 or 255, dir == "to-right" and 255 or 0
    return UI.Panel {
        flex = 1, height = 1.5,
        backgroundGradient = {
            type = "linear", direction = dir,
            from = {178, 158, 120, fromA},
            to = {178, 158, 120, toA},
        },
    }
end

--- 带装饰的分节标题
local function TitleDeco(title)
    if not title then return UI.Panel { height = 4 } end
    return UI.Panel {
        width = "100%", flexDirection = "row", alignItems = "center", gap = 6,
        paddingHorizontal = 12, marginVertical = 6,
        children = {
            GoldLine("to-right"),
            UI.Label { text = "◆", fontSize = 10, fontColor = TEXT_GOLD },
            UI.Label { text = title, fontSize = 15, fontColor = TEXT_DARK, fontWeight = "bold" },
            UI.Label { text = "◆", fontSize = 10, fontColor = TEXT_GOLD },
            GoldLine("to-left"),
        },
    }
end

--- 卡片容器（从 BrotherhoodScene 移植）
local function Card(children)
    return UI.Panel {
        width = "100%", padding = 10, marginBottom = 6,
        backgroundColor = CARD_BG, borderRadius = 8,
        borderWidth = 1.5, borderColor = CARD_BORDER,
        children = children or {},
    }
end

--- 信息行（标签 + 值）
local function InfoRow(label, value, valueColor)
    return UI.Panel {
        width = "100%", flexDirection = "row", justifyContent = "space-between",
        paddingVertical = 3,
        children = {
            UI.Label { text = label or "", fontSize = 12, fontColor = TEXT_BROWN },
            UI.Label { text = value or "", fontSize = 12, fontColor = valueColor or TEXT_DARK, fontWeight = "bold" },
        },
    }
end

--- 按钮工厂（支持禁用/销毁变体）
local function Button(text, onClick, opts)
    opts = opts or {}
    local disabled = opts.disabled or false
    local isDanger = opts.variant == "danger"
    local bgColor = isDanger and BTN_RED or BTN_GOLD_BG
    local bdColor = isDanger and BTN_RED_BORDER or BTN_GOLD_BORDER
    return UI.Button {
        width = opts.width or "100%",
        height = opts.height or 36,
        backgroundGradient = disabled and nil or {
            type = "linear", direction = "to-bottom",
            from = isDanger and {220, 100, 100, 255} or {240, 220, 170, 255},
            to   = isDanger and {190, 60, 60, 255} or {210, 185, 130, 255},
        },
        backgroundColor = disabled and BTN_DISABLED or nil,
        borderRadius = 6, borderWidth = 1.5,
        borderColor = disabled and {175, 170, 160, 255} or bdColor,
        justifyContent = "center", alignItems = "center",
        disabled = disabled, onClick = onClick,
        children = {
            UI.Label {
                text = text or "",
                fontSize = opts.fontSize or 13,
                fontColor = disabled and {140, 135, 125, 255}
                    or (isDanger and {255, 255, 255, 255} or BTN_TEXT),
                fontWeight = "bold",
            },
        },
    }
end

--- 进度条（百分宽度）
local function ProgressBar(fraction, fillColor)
    fillColor = fillColor or PROGRESS_FILL
    local pct = tostring(math.max(0, math.min(1, fraction or 0)) * 100) .. "%"
    return UI.Panel {
        width = "100%", height = 14,
        backgroundColor = PROGRESS_BG, borderRadius = 7,
        overflow = "hidden",
        children = {
            UI.Panel {
                width = pct, height = "100%",
                backgroundColor = fillColor, borderRadius = 7,
            },
        },
    }
end

--- 步骤图标文本（[√] 或 [  ]）
local function StepIcon(done)
    if done then
        return UI.Label { text = "[√]", fontSize = 13, fontColor = TEXT_GREEN, fontWeight = "bold" }
    end
    return UI.Label { text = "[  ]", fontSize = 13, fontColor = TEXT_MUTED }
end

--- 安全获取玩家对象（nil 保护）
local function safePlayer()
    local ok, p = pcall(PlayerData.GetPlayer)
    if not ok or type(p) ~= "table" then
        return nil
    end
    return p
end

--- 安全获取玩家 ID
local function safePlayerId()
    local p = safePlayer()
    if not p then return nil end
    return p.name or p.role_id or p.id or nil
end

--- 安全获取渡劫状态
local function safeState(playerId)
    if not playerId or type(playerId) ~= "string" then return nil end
    local ok, state = pcall(TribulationManager.GetAscensionState, playerId)
    if not ok or type(state) ~= "table" then return nil end
    return state
end

--- 安全获取引路人进度（尝试从 Manager 加载，失败则返回 nil）
local function safeGuideProgress(playerId)
    if not playerId or type(playerId) ~= "string" then return nil end
    if type(TribulationManager.GetGuideProgress) == "function" then
        local ok, gp = pcall(TribulationManager.GetGuideProgress, playerId)
        if ok and type(gp) == "table" then return gp end
    end
    return nil
end

--- 安全获取仙道难进度（尝试从 Manager 加载，失败则返回 nil）
local function safeTrialProgress(playerId)
    if not playerId or type(playerId) ~= "string" then return nil end
    if type(TribulationManager.GetTrialProgress) == "function" then
        local ok, tp = pcall(TribulationManager.GetTrialProgress, playerId)
        if ok and type(tp) == "table" then return tp end
    end
    return nil
end

--- 显示文本：阶段
local function stageText(stage)
    local t = {
        none = "未开启",
        guide = "引路人·结婴中",
        infant = "元婴/血婴修炼中",
        immortal_trial = "仙道难·飞升中",
        ascended = "已飞升",
    }
    return t[stage] or "未知"
end

--- 显示文本：元婴/血婴
local function infantName(tp)
    if tp == "yuan_ying" then return "元婴"
    elseif tp == "xue_ying" then return "血婴" end
    return "未选择"
end

--- 显示文本：仙魔
local function pathName(tp)
    if tp == "immortal" then return "仙"
    elseif tp == "demon" then return "魔" end
    return "未定"
end

--- 显示文本：光圈
local function auraName(color)
    if color == "gold" then return "金色光圈"
    elseif color == "purple" then return "紫色光圈" end
    return "无"
end

-- ============================================================================
-- 场景入口/退出
-- ============================================================================

function TribulationScene.OnEnter()
    TribulationScene.RebuildUI()
end

function TribulationScene.OnExit()
    if root_ then
        pcall(root_.Destroy, root_)
    end
    root_ = nil
end

function TribulationScene.OnUpdate(dt)
    -- 保留空实现，每帧可用于动画（当前无动画需求）
end

-- ============================================================================
-- 主界面构建
-- ============================================================================

function TribulationScene.RebuildUI()
    if root_ then
        pcall(root_.Destroy, root_)
    end

    local p = safePlayer()
    if not p then return end
    local playerId = safePlayerId()
    if not playerId then return end

    local state = safeState(playerId)
    local stage = (state and state.stage) or "none"

    local contentChildren = {}

    -- ─── 基本信息区 ───
    local baseInfo = buildBaseInfo(p, state)
    for _, child in ipairs(baseInfo) do
        table.insert(contentChildren, child)
    end

    -- ─── 根据阶段构建内容 ───
    local content = buildStageContent(playerId, state, stage)
    for _, child in ipairs(content) do
        table.insert(contentChildren, child)
    end

    -- ─── 关闭按钮 ───
    table.insert(contentChildren, UI.Panel { height = 8 })
    table.insert(contentChildren, Button("关闭", function()
        GameState.ChangeState("MAIN_SCENE")
    end))

    -- ─── 主面板 ───
    root_ = UI.SafeAreaView {
        width = "100%", height = "100%",
        children = {
            UI.Panel {
                width = "100%", height = "100%",
                backgroundColor = OVERLAY_BG,
                justifyContent = "center", alignItems = "center",
                children = {
                    UI.Panel {
                        width = "88%", maxWidth = 400,
                        backgroundColor = PANEL_BG,
                        borderRadius = 12, borderWidth = 2.5,
                        borderColor = PANEL_BORDER,
                        overflow = "hidden",
                        children = {
                            -- 标题
                            UI.Panel {
                                width = "100%", height = 44,
                                backgroundColor = TITLE_BG,
                                justifyContent = "center", alignItems = "center",
                                children = {
                                    UI.Label {
                                        text = "✦ 渡劫飞升 ✦",
                                        fontSize = FONT_TITLE,
                                        fontColor = TITLE_TEXT,
                                        fontWeight = "bold",
                                    },
                                },
                            },
                            -- 滚动内容
                            UI.ScrollView {
                                width = "100%", maxHeight = 540,
                                children = {
                                    UI.Panel {
                                        width = "100%", padding = 10,
                                        children = contentChildren,
                                    },
                                },
                            },
                        },
                    },
                },
            },
        },
    }
    UI.SetRoot(root_, true)
end

-- ============================================================================
-- 基本信息面板
-- ============================================================================

local function buildBaseInfo(p, state)
    local items = {}
    local level = p.level or 0
    local stage = (state and state.stage) or "none"

    -- 等级上限
    local capText = "125"
    if state then
        if state.bodyLevelLimitBroken or state.ascended then
            capText = "已突破"
        elseif state.guideCompleted then
            capText = "已突破"
        end
    end

    -- 当前形态
    local formText = "人物"
    if state and state.activeForm == "infant" then
        formText = infantName(state.infantType)
    end

    table.insert(items, Card({
        InfoRow("等级", tostring(level), TEXT_GOLD),
        InfoRow("渡劫阶段", stageText(stage), TEXT_GOLD),
        InfoRow("等级上限", capText, capText == "已突破" and TEXT_GREEN or TEXT_DARK),
        InfoRow("当前形态", formText, TEXT_GOLD),
    }))

    -- 形态切换按钮（有元婴/血婴时可用）
    if state and state.infantType then
        table.insert(items, UI.Panel {
            width = "100%", alignItems = "center", marginBottom = 6,
            children = {
                Button("切换形态", function()
                    local pid = safePlayerId()
                    if not pid then return end
                    local st = safeState(pid)
                    if not st then return end
                    local newForm = (st.activeForm == "body") and "infant" or "body"
                    local ok, msg = TribulationManager.SwitchActiveForm(pid, newForm)
                    if ok then
                        TribulationScene.RebuildUI()
                    else
                        ShowToast(msg or "切换失败", "error")
                    end
                end, { width = 120, height = 32 }),
            },
        })
    end

    return items
end

-- ============================================================================
-- 按阶段构建内容
-- ============================================================================

local function buildStageContent(playerId, state, stage)
    if not playerId then return {} end

    if stage == "none" then
        return buildNoneStage(playerId, state)
    elseif stage == "guide" then
        return buildGuideStage(playerId, state)
    elseif stage == "infant" then
        return buildInfantStage(playerId, state)
    elseif stage == "immortal_trial" then
        return buildTrialStage(playerId, state)
    elseif stage == "ascended" then
        return buildAscendedStage(playerId, state)
    end

    return {}
end

-- ============================================================================
-- 未开启阶段
-- ============================================================================

local function buildNoneStage(playerId, state)
    local children = {}
    local p = safePlayer()
    local level = (p and p.level) or 0
    local targetLevel = 110
    local progress = math.min(level / targetLevel, 1)

    table.insert(children, TitleDeco("渡劫未开启"))
    table.insert(children, Card({
        UI.Label {
            text = "达到 110 级后前往天墉城找天机老人了解飞升之路。",
            fontSize = FONT_BODY, fontColor = TEXT_BROWN, whiteSpace = "normal",
        },
    }))

    table.insert(children, Card({
        UI.Label { text = "等级进度", fontSize = FONT_SECTION, fontColor = TEXT_DARK, fontWeight = "bold", marginBottom = 4 },
        ProgressBar(progress),
        UI.Panel { height = 4 },
        InfoRow("当前等级", tostring(level) .. " / " .. tostring(targetLevel), level >= targetLevel and TEXT_GREEN or TEXT_RED),
    }))

    -- 条件检查
    table.insert(children, Card({
        UI.Label { text = "开启条件", fontSize = FONT_SECTION, fontColor = TEXT_DARK, fontWeight = "bold" },
        UI.Panel { width = "100%", height = 1, backgroundColor = {178, 158, 120, 100}, marginVertical = 4 },
        InfoRow("等级 ≥ 110", level >= targetLevel and "✓" or tostring(targetLevel - level) .. " 级不足",
            level >= targetLevel and TEXT_GREEN or TEXT_RED),
        InfoRow("100 级拜师任务", (p and p.completedClassMasterQuest) and "✓" or "未完成",
            (p and p.completedClassMasterQuest) and TEXT_GREEN or TEXT_RED),
        InfoRow("标准道行", p and p.dao and "✓" or "不足", TEXT_RED),
    }))

    return children
end

-- ============================================================================
-- 引路人阶段
-- ============================================================================

local function buildGuideStage(playerId, state)
    local children = {}
    local gp = safeGuideProgress(playerId)

    table.insert(children, TitleDeco("引路人·结婴任务"))

    table.insert(children, Card({
        UI.Label {
            text = "引路人任务进行中，按流程指引逐步完成：",
            fontSize = FONT_BODY, fontColor = TEXT_BROWN, whiteSpace = "normal",
            marginBottom = 6,
        },
    }))

    -- 步骤列表
    local steps = {
        { "与天机老人对话",       function() return gp and gp.talkedTianji or false end },
        { "寻找逍遥仙",           function() return gp and gp.talkedXiaoyao or false end },
        { "与南华真人对话",       function() return gp and gp.talkedNanhua or false end },
        { "击败真人宠物",         function() return gp and gp.petBattleWon or false end },
        { "获取无暇冰晶鳞",       function() return gp and gp.gotIceScale or false end },
        { "获取纯洁之血",         function() return gp and gp.gotFoxBlood or false end },
        { "提交最终材料",         function() return gp and gp.submittedFinalMaterial or false end },
        { "选择元婴/血婴",        function() return state and state.infantType ~= nil or false end },
    }

    for i, step in ipairs(steps) do
        local done = step[2]()
        table.insert(children, Card({
            UI.Panel {
                width = "100%", flexDirection = "row", alignItems = "center", gap = 6,
                children = {
                    StepIcon(done),
                    UI.Label {
                        text = tostring(i) .. ". " .. step[1],
                        fontSize = FONT_BODY, fontColor = done and TEXT_DARK or TEXT_BROWN,
                        fontWeight = done and "bold" or "normal",
                    },
                },
            },
        }))
    end

    -- 已选择元婴/血婴显示
    if state and state.infantType then
        table.insert(children, Card({
            InfoRow("已选择", infantName(state.infantType), TEXT_GREEN),
        }))
    end

    -- 总体进度
    local doneCount = 0
    for _, step in ipairs(steps) do
        if step[2]() then doneCount = doneCount + 1 end
    end
    table.insert(children, Card({
        InfoRow("总进度", tostring(doneCount) .. " / " .. tostring(#steps), TEXT_GOLD),
        UI.Panel { height = 4 },
        ProgressBar(doneCount / #steps),
    }))

    return children
end

-- ============================================================================
-- 元婴/血婴修炼阶段
-- ============================================================================

local function buildInfantStage(playerId, state)
    local children = {}
    local infantLevel = (state and state.infantLevel) or 0
    local targetLevel = 130
    local progress = math.min(infantLevel / targetLevel, 1)

    table.insert(children, TitleDeco("元婴/血婴修炼"))

    table.insert(children, Card({
        InfoRow("当前类型", infantName(state and state.infantType), TEXT_GOLD),
        InfoRow("元婴等级", tostring(infantLevel), TEXT_DARK),
        InfoRow("满级目标", tostring(targetLevel) .. " 级", TEXT_BROWN),
    }))

    table.insert(children, Card({
        UI.Label { text = "修炼进度", fontSize = FONT_SECTION, fontColor = TEXT_DARK, fontWeight = "bold", marginBottom = 4 },
        ProgressBar(progress, infantLevel >= targetLevel and TEXT_GREEN or PROGRESS_FILL),
        UI.Panel { height = 4 },
        InfoRow("等级", tostring(infantLevel) .. " / " .. tostring(targetLevel),
            infantLevel >= targetLevel and TEXT_GREEN or TEXT_DARK),
    }))

    -- 仙道难按钮
    local canStart = false
    local okResult, _ = pcall(TribulationManager.CanStartImmortalTrial, playerId)
    if okResult then canStart = true end
    -- 或者用更安全的判断
    if (state and state.infantLevel or 0) >= targetLevel then
        canStart = true
    end

    table.insert(children, UI.Panel {
        width = "100%", alignItems = "center", marginTop = 4,
        children = {
            Button("前往仙道难", function()
                if not playerId then return end
                local ok, msg = TribulationManager.StartImmortalTrial(playerId)
                if ok then
                    ShowToast("已开启仙道难", "success")
                    TribulationScene.RebuildUI()
                else
                    ShowToast(msg or "条件不满足", "error")
                end
            end, { disabled = not canStart, width = 160, height = 36, fontSize = 14 }),
        },
    })

    return children
end

-- ============================================================================
-- 仙道难阶段
-- ============================================================================

local function buildTrialStage(playerId, state)
    local children = {}
    local tp = safeTrialProgress(playerId)

    table.insert(children, TitleDeco("仙道难·正式飞升"))

    table.insert(children, Card({
        UI.Label {
            text = "仙道难进行中，历经考验方可飞升：",
            fontSize = FONT_BODY, fontColor = TEXT_BROWN, whiteSpace = "normal",
            marginBottom = 6,
        },
    }))

    local trialSteps = {
        { "无名小镇与南华真人对话", function()
            return tp and tp.talkedNanhuaTown or false
        end},
        { "超度绝仙阵亡魂", function()
            return tp and tp.soulsReleased or (tp and tp.perseveranceTrialDone) or false
        end},
        { "回报南华真人", function()
            return tp and tp.perseveranceTrialDone or false
        end},
        { "蓬莱岛向灵兽请教", function()
            return tp and tp.consultedSpiritBeast or false
        end},
        { "回报南华真人", function()
            return tp and tp.wisdomTrialDone or false
        end},
        { "前往昆仑云海", function()
            return tp and tp.readyForAscension or false
        end},
        { "挑战飞升仙官", function()
            return tp and tp.ascensionOfficerBattleWon or false
        end},
    }

    for i, step in ipairs(trialSteps) do
        local done = step[2]()
        table.insert(children, Card({
            UI.Panel {
                width = "100%", flexDirection = "row", alignItems = "center", gap = 6,
                children = {
                    StepIcon(done),
                    UI.Label {
                        text = tostring(i) .. ". " .. step[1],
                        fontSize = FONT_BODY,
                        fontColor = done and TEXT_DARK or TEXT_BROWN,
                        fontWeight = done and "bold" or "normal",
                    },
                },
            },
        }))
    end

    -- 总体进度
    local doneCount = 0
    for _, step in ipairs(trialSteps) do
        if step[2]() then doneCount = doneCount + 1 end
    end
    table.insert(children, Card({
        InfoRow("总进度", tostring(doneCount) .. " / " .. tostring(#trialSteps), TEXT_GOLD),
        UI.Panel { height = 4 },
        ProgressBar(doneCount / #trialSteps),
    }))

    return children
end

-- ============================================================================
-- 已飞升阶段
-- ============================================================================

local function buildAscendedStage(playerId, state)
    local children = {}

    table.insert(children, Card({
        UI.Label {
            text = "恭喜！已完成飞升！◇",
            fontSize = FONT_SUBTITLE, fontColor = TEXT_GOLD, fontWeight = "bold",
            textAlign = "center",
        },
    }))

    -- 飞升信息
    table.insert(children, TitleDeco("飞升状态"))
    table.insert(children, Card({
        InfoRow("仙魔路线", pathName(state and state.pathType), TEXT_GOLD),
        InfoRow("光圈", auraName(state and state.auraColor), TEXT_GOLD),
    }))

    -- 属性点数
    local daoPoints = (state and state.daoPoints) or 0
    local immortalPoints = (state and state.immortalPoints) or 0
    local demonPoints = (state and state.demonPoints) or 0
    local attrBonus = (state and state.attributeBonusPoints) or 0

    table.insert(children, TitleDeco("修行点数"))
    table.insert(children, Card({
        InfoRow("可分配修道点", tostring(daoPoints), daoPoints > 0 and TEXT_GREEN or TEXT_MUTED),
        InfoRow("仙道点", tostring(immortalPoints), TEXT_GOLD),
        InfoRow("魔道点", tostring(demonPoints), TEXT_GOLD),
        InfoRow("额外属性点", tostring(attrBonus), TEXT_DARK),
    }))

    -- 分配修道点按钮（有可用点数时）
    if daoPoints > 0 then
        table.insert(children, TitleDeco("分配修道点"))
        table.insert(children, UI.Panel {
            width = "100%", flexDirection = "row", gap = 10,
            children = {
                Button("加仙道 +1", function()
                    if not playerId then return end
                    local ok, msg = TribulationManager.AllocateDaoPoint(playerId, "immortal", 1)
                    if ok then
                        ShowToast("已分配 1 点到仙道", "success")
                        TribulationScene.RebuildUI()
                    else
                        ShowToast(msg or "分配失败", "error")
                    end
                end, { width = "47%" }),
                Button("加魔道 +1", function()
                    if not playerId then return end
                    local ok, msg = TribulationManager.AllocateDaoPoint(playerId, "demon", 1)
                    if ok then
                        ShowToast("已分配 1 点到魔道", "success")
                        TribulationScene.RebuildUI()
                    else
                        ShowToast(msg or "分配失败", "error")
                    end
                end, { width = "47%" }),
            },
        })
    end

    -- 宠物飞升
    table.insert(children, TitleDeco("宠物飞升"))
    table.insert(children, UI.Panel {
        width = "100%", alignItems = "center",
        children = {
            Button("宠物飞升", function()
                ShowToast("请前往东海渔村寻找灵兽异人", "info")
            end, { width = 160, height = 36 }),
        },
    })

    return children
end

return TribulationScene

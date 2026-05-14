-- ============================================================================
-- BrotherhoodScene.lua - 义结金兰结拜界面（竖屏仙侠古卷风）
-- 对接 BrotherhoodManager
-- 结拜信息展示 / 发起结拜 / 称谓设置 / 长幼顺序 / 成员管理(退结拜/开除)
-- 1:1 还原问道端游结拜系统
-- ============================================================================

local UI = require("urhox-libs/UI")
local GameState = require "Core.GameState"
local PlayerData = require "Core.PlayerData"
local BrotherhoodMgr = require "Systems.BrotherhoodManager"
local AudioManager = require("Systems.AudioManager")
local ActionClient = require("network.ActionClient")

local BrotherhoodScene = {}
local root_ = nil

-- ============================================================================
-- 配色
-- ============================================================================
local PANEL_BG     = {228, 215, 188, 255}
local PANEL_BORDER = {135, 95, 48, 255}
local TITLE_BG     = {118, 78, 35, 255}
local TITLE_TEXT   = {255, 245, 218, 255}
local TEXT_DARK    = {42, 28, 15, 255}
local TEXT_BROWN   = {88, 58, 32, 255}
local TEXT_GOLD    = {215, 185, 110, 255}
local TEXT_RED     = {190, 50, 50, 255}
local TEXT_GREEN   = {50, 140, 50, 255}
local CONTENT_BG   = {238, 228, 208, 255}
local CONTENT_BD   = {195, 172, 130, 255}
local BTN_GOLD     = {215, 170, 55, 255}
local BTN_BD       = {185, 142, 35, 255}
local BTN_DISABLED = {195, 190, 180, 255}
local BTN_RED      = {200, 70, 70, 255}
local BTN_RED_BD   = {160, 45, 45, 255}
local SEPARATOR_LINE = {178, 158, 120, 120}

-- 结拜模式状态
local EDITMODE_NONE = 0
local EDITMODE_TITLE = 1
local EDITMODE_RANK = 2
local EDITMODE_EXPEL = 3
local EDITMODE_LEAVE = 4
local EDITMODE_CREATE = 5

-- ============================================================================
-- 辅助函数
-- ============================================================================

local function ShowToast(msg, variant)
    UI.Toast.Show(msg, { variant = variant or "info" })
end

local function GoldLine(dir)
    local fromA, toA = dir == "to-right" and 0 or 255, dir == "to-right" and 255 or 0
    return UI.Panel {
        flex = 1, height = 1.5,
        backgroundGradient = { type = "linear", direction = dir, from = {178, 158, 120, fromA}, to = {178, 158, 120, toA} },
    }
end

local function TitleDeco(title)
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

local function Card(children)
    return UI.Panel {
        width = "100%", padding = 10, marginBottom = 6,
        backgroundColor = CONTENT_BG, borderRadius = 8,
        borderWidth = 1.5, borderColor = CONTENT_BD,
        children = children,
    }
end

local function InfoRow(label, value, valueColor)
    return UI.Panel {
        width = "100%", flexDirection = "row", justifyContent = "space-between",
        paddingVertical = 3,
        children = {
            UI.Label { text = label, fontSize = 12, fontColor = TEXT_BROWN },
            UI.Label { text = value, fontSize = 12, fontColor = valueColor or TEXT_DARK, fontWeight = "bold" },
        },
    }
end

local function Button(text, onClick, opts)
    opts = opts or {}
    local disabled = opts.disabled or false
    local isDanger = opts.variant == "danger"
    local bgColor = isDanger and BTN_RED or BTN_GOLD
    local bdColor = isDanger and BTN_RED_BD or BTN_BD
    return UI.Button {
        width = opts.width or "100%", height = opts.height or 36,
        backgroundGradient = not disabled and {
            type = "linear", direction = "to-bottom",
            from = isDanger and {220, 100, 100, 255} or {240, 220, 170, 255},
            to   = isDanger and {190, 60, 60, 255} or {210, 185, 130, 255},
        } or nil,
        backgroundColor = disabled and BTN_DISABLED or nil,
        borderRadius = 6, borderWidth = 1.5,
        borderColor = disabled and {175, 170, 160, 255} or bdColor,
        justifyContent = "center", alignItems = "center",
        disabled = disabled, onClick = onClick,
        children = {
            UI.Label {
                text = text, fontSize = 13,
                fontColor = disabled and {140, 135, 125, 255} or (isDanger and {255, 255, 255, 255} or {65, 38, 10, 255}),
                fontWeight = "bold",
            },
        },
    }
end

local function RunAction(fn, successMsg)
    local ok, msg = fn()
    if ok then
        ShowToast(successMsg or msg or "操作成功", "success")
        BrotherhoodScene.RebuildUI()
    else
        ShowToast(msg or "操作失败", "error")
    end
    return ok, msg
end

-- ============================================================================
-- 场景入口/退出
-- ============================================================================

function BrotherhoodScene.OnEnter()
    BrotherhoodScene.RebuildUI()
end

function BrotherhoodScene.OnExit()
    if root_ then root_:Destroy() end
    root_ = nil
end

function BrotherhoodScene.OnUpdate(dt)
    -- 每帧更新（暂不处理）
end

-- ============================================================================
-- 结拜信息面板（已有结拜时）
-- ============================================================================

local function buildBrotherhoodInfoPanel(p, info)
    local children = {}
    local brotherhoodId = info.brotherhoodId
    local members = info.members or {}
    local isLeader = (info.leaderId == p.name)

    -- 称谓卡
    table.insert(children, Card({
        UI.Panel { width = "100%", flexDirection = "row", alignItems = "center", justifyContent = "center", gap = 6,
            children = {
                UI.Label { text = "✦", fontSize = 16, fontColor = TEXT_GOLD },
                UI.Label { text = info.fullTitle or "未知称谓", fontSize = 18, fontColor = TEXT_DARK, fontWeight = "bold" },
                UI.Label { text = "✦", fontSize = 16, fontColor = TEXT_GOLD },
            },
        },
        UI.Panel { width = "100%", height = 1, backgroundColor = {178, 158, 120, 100}, marginVertical = 6 },
        InfoRow("结拜人数", tostring(info.memberCount or 0) .. "人"),
        InfoRow("成立时间", os.date and os.date("%Y-%m-%d", info.createdAt or 0) or "未知"),
        UI.Panel { height = 4 },
        isLeader and Button("修改称谓", function()
            BrotherhoodScene.ShowTitleEditDialog(brotherhoodId, info.titlePrefix or "", info.titleSuffix or "")
        end, { disabled = not isLeader }) or nil,
        isLeader and Button("调整顺序", function()
            BrotherhoodScene.ShowRankEditDialog(brotherhoodId, members)
        end, { disabled = not isLeader }) or nil,
    }))

    -- 成员列表
    table.insert(children, TitleDeco("结拜兄弟"))
    for _, m in ipairs(members) do
        local rankName = ""
        if m.orderIndex == 1 then rankName = "大哥"
        elseif m.orderIndex == 2 then rankName = "二弟"
        elseif m.orderIndex == 3 then rankName = "三弟"
        elseif m.orderIndex == 4 then rankName = "四弟"
        elseif m.orderIndex == 5 then rankName = "五弟"
        end
        local isSelf = (m.playerId == p.name)
        local isLeaderMark = (m.playerId == info.leaderId) and " (队长)" or ""

        table.insert(children, Card({
            UI.Panel {
                width = "100%", flexDirection = "row", alignItems = "center",
                justifyContent = "space-between",
                children = {
                    UI.Panel {
                        flexDirection = "row", alignItems = "center", gap = 6,
                        children = {
                            UI.Label { text = "[" .. (m.orderIndex or "?") .. "]", fontSize = 12, fontColor = TEXT_GOLD, fontWeight = "bold" },
                            UI.Label { text = m.name or "未知", fontSize = 13, fontColor = isSelf and TEXT_GOLD or TEXT_DARK, fontWeight = isSelf and "bold" or "normal" },
                            UI.Label { text = rankName, fontSize = 11, fontColor = TEXT_BROWN },
                        },
                    },
                    UI.Label {
                        text = (isSelf and "（我）" or "") .. isLeaderMark .. " Lv." .. (m.level or "?") ,
                        fontSize = 11, fontColor = TEXT_BROWN,
                    },
                },
            },
        }))
    end

    -- 操作按钮
    table.insert(children, UI.Panel { height = 8 })

    if isLeader then
        -- 队长可以开除成员
        table.insert(children, Button("开除成员", function()
            BrotherhoodScene.ShowExpelDialog(brotherhoodId, members)
        end, { variant = "danger" }))
    end

    -- 退结拜
    table.insert(children, Button("退出结拜", function()
        BrotherhoodScene.ShowConfirmDialog("确定退出结拜？", function()
            ActionClient.Request("brotherhood_leave", {}, function(ok, msg)
                ShowToast(msg or (ok and "已退出结拜" or "操作失败"), ok and "success" or "error")
                BrotherhoodScene.RebuildUI()
            end)
        end)
    end, { variant = "danger" }))

    return children
end

-- ============================================================================
-- 发起结拜面板（未结拜时）
-- ============================================================================

local function buildCreatePanel(p)
    local children = {}

    table.insert(children, Card({
        UI.Label { text = "结拜条件", fontSize = 14, fontColor = TEXT_DARK, fontWeight = "bold" },
        UI.Panel { width = "100%", height = 1, backgroundColor = SEPARATOR_LINE, marginVertical = 4 },
        InfoRow("等级要求", "≥ 40 级"),
        InfoRow("好友度要求", "> 3000"),
        InfoRow("组队人数", "2 - 5 人"),
        InfoRow("地点", "轩辕庙 · 无想僧"),
    }))

    table.insert(children, Card({
        UI.Label { text = "当前状态", fontSize = 14, fontColor = TEXT_DARK, fontWeight = "bold" },
        UI.Panel { width = "100%", height = 1, backgroundColor = SEPARATOR_LINE, marginVertical = 4 },
        InfoRow("角色等级", (p.level or 0) .. " 级", (p.level or 0) >= 40 and TEXT_GREEN or TEXT_RED),
        InfoRow("结拜状态", "无", TEXT_GREEN),
    }))

    table.insert(children, Card({
        UI.Label { text = "结拜流程", fontSize = 14, fontColor = TEXT_DARK, fontWeight = "bold" },
        UI.Panel { width = "100%", height = 1, backgroundColor = SEPARATOR_LINE, marginVertical = 4 },
        UI.Label {
            text = [[1. 组队前往轩辕庙\n2. 队长与无想僧对话\n3. 领取"帮助僧人除妖"任务\n4. 完成任务后设置称谓\n5. 义结金兰！]],
            fontSize = 12, fontColor = TEXT_BROWN, lineSpacing = 4,
        },
    }))

    table.insert(children, UI.Panel { height = 8 })
    table.insert(children, Button("发起结拜（队长）", function()
        BrotherhoodScene.ShowCreateDialog(p)
    end))

    return children
end

-- ============================================================================
-- 弹窗：称谓编辑
-- ============================================================================

function BrotherhoodScene.ShowTitleEditDialog(brotherhoodId, currentPrefix, currentSuffix)
    local prefixVal = currentPrefix or ""
    local suffixVal = currentSuffix or ""

    local dialog, prefixInput, suffixInput

    local function onSave()
        local prefix = prefixInput and prefixInput:GetText() or ""
        local suffix = suffixInput and suffixInput:GetText() or ""
        if prefix == "" or suffix == "" then
            ShowToast("称谓前缀和后缀不能为空", "error")
            return
        end
        local titleOk, titleMsg = BrotherhoodMgr.ValidateTitle(prefix, suffix)
        if not titleOk then
            ShowToast(titleMsg, "error")
            return
        end
        ActionClient.Request("brotherhood_set_title", { brotherhoodId = brotherhoodId, titlePrefix = prefix, titleSuffix = suffix }, function(ok, msg)
            ShowToast(msg or (ok and "称谓已更新" or "操作失败"), ok and "success" or "error")
            BrotherhoodScene.RebuildUI()
        end)
        if dialog then dialog:Destroy() end
    end

    local function onCancel()
        if dialog then dialog:Destroy() end
    end

    prefixInput = UI.Input {
        width = "100%", height = 34,
        placeholder = "输入称谓前缀（2-3字，如：义薄云）",
        defaultText = currentPrefix,
        maxLength = 6,
        backgroundColor = {255, 255, 255, 220},
        borderRadius = 4, borderWidth = 1, borderColor = CONTENT_BD,
        fontSize = 13, fontColor = TEXT_DARK,
        paddingHorizontal = 8,
    }

    suffixInput = UI.Input {
        width = "100%", height = 34,
        placeholder = "输入称谓后缀（1-2字，如：天）",
        defaultText = currentSuffix,
        maxLength = 4,
        backgroundColor = {255, 255, 255, 220},
        borderRadius = 4, borderWidth = 1, borderColor = CONTENT_BD,
        fontSize = 13, fontColor = TEXT_DARK,
        paddingHorizontal = 8,
    }

    -- 称谓预览
    local previewLabel = UI.Label {
        text = "称谓预览：" .. currentPrefix .. "X" .. currentSuffix,
        fontSize = 12, fontColor = TEXT_GOLD, fontWeight = "bold",
    }

    -- 实时更新预览
    prefixInput.OnTextChanged = function()
        local p = prefixInput:GetText() or ""
        local s = suffixInput and suffixInput:GetText() or currentSuffix
        if previewLabel then
            previewLabel:SetText("称谓预览：" .. p .. "X" .. s)
        end
    end
    suffixInput.OnTextChanged = function()
        local p = prefixInput and prefixInput:GetText() or currentPrefix
        local s = suffixInput:GetText() or ""
        if previewLabel then
            previewLabel:SetText("称谓预览：" .. p .. "X" .. s)
        end
    end

    dialog = UI.Dialog {
        width = 320,
        title = "修改结拜称谓",
        children = {
            UI.Panel { marginBottom = 8,
                children = {
                    UI.Label { text = "称谓前缀（2-3字）", fontSize = 12, fontColor = TEXT_BROWN, marginBottom = 4 },
                    prefixInput,
                },
            },
            UI.Panel { marginBottom = 8,
                children = {
                    UI.Label { text = "称谓后缀（1-2字）", fontSize = 12, fontColor = TEXT_BROWN, marginBottom = 4 },
                    suffixInput,
                },
            },
            UI.Panel { marginBottom = 12,
                children = { previewLabel },
            },
            UI.Panel {
                width = "100%", flexDirection = "row", gap = 10,
                children = {
                    Button("取消", onCancel, { width = "48%" }),
                    Button("保存", onSave, { width = "48%" }),
                },
            },
        },
    }
end

-- ============================================================================
-- 弹窗：排行编辑
-- ============================================================================

function BrotherhoodScene.ShowRankEditDialog(brotherhoodId, members)
    if not members or #members == 0 then return end

    -- 当前排行顺序（按orderIndex升序）
    local sorted = {}
    for _, m in ipairs(members) do
        sorted[#sorted + 1] = m
    end
    table.sort(sorted, function(a, b) return (a.orderIndex or 0) < (b.orderIndex or 0) end)

    local currentOrder = {}
    for _, m in ipairs(sorted) do
        currentOrder[#currentOrder + 1] = m.playerId
    end

    local function onSave()
        local newOrder = {}
        for _, m in ipairs(sorted) do
            newOrder[#newOrder + 1] = m.playerId
        end
        RunAction(function()
            return BrotherhoodMgr.SetRankOrder(brotherhoodId, newOrder)
        end, "长幼顺序已更新")
        if dialog_ then dialog_:Destroy() end
    end

    local function onCancel()
        if dialog_ then dialog_:Destroy() end
    end

    -- 上移/下移函数
    local function moveUp(idx)
        if idx <= 1 then return end
        sorted[idx], sorted[idx - 1] = sorted[idx - 1], sorted[idx]
        rebuildList()
    end

    local function moveDown(idx)
        if idx >= #sorted then return end
        sorted[idx], sorted[idx + 1] = sorted[idx + 1], sorted[idx]
        rebuildList()
    end

    local listItems = {}
    local dialog_

    local function rebuildList()
        for i = 1, #listItems do
            local item = listItems[i]
            if item then item:SetActive(false) end
        end
        listItems = {}

        local container = UI.Panel { width = "100%" }
        for idx, m in ipairs(sorted) do
            local rankStr = "第" .. idx
            local isUpDisabled = (idx == 1)
            local isDownDisabled = (idx == #sorted)

            local item = UI.Panel {
                width = "100%", flexDirection = "row", alignItems = "center",
                justifyContent = "space-between",
                paddingVertical = 6, paddingHorizontal = 8,
                backgroundColor = idx % 2 == 1 and {245, 238, 220, 255} or CONTENT_BG,
                borderRadius = 4,
                children = {
                    UI.Panel {
                        flexDirection = "row", alignItems = "center", gap = 6,
                        children = {
                            UI.Label { text = rankStr, fontSize = 13, fontColor = TEXT_GOLD, fontWeight = "bold" },
                            UI.Label { text = m.name or "未知", fontSize = 13, fontColor = TEXT_DARK },
                        },
                    },
                    UI.Panel {
                        flexDirection = "row", gap = 4,
                        children = {
                            UI.Button {
                                width = 28, height = 28,
                                backgroundColor = not isUpDisabled and {220, 210, 190, 255} or {200, 195, 185, 255},
                                borderRadius = 4,
                                disabled = isUpDisabled,
                                onClick = function() if not isUpDisabled then moveUp(idx) end end,
                                children = {
                                    UI.Label { text = "▲", fontSize = 11, fontColor = isUpDisabled and {160, 155, 145, 255} or TEXT_DARK },
                                },
                            },
                            UI.Button {
                                width = 28, height = 28,
                                backgroundColor = not isDownDisabled and {220, 210, 190, 255} or {200, 195, 185, 255},
                                borderRadius = 4,
                                disabled = isDownDisabled,
                                onClick = function() if not isDownDisabled then moveDown(idx) end end,
                                children = {
                                    UI.Label { text = "▼", fontSize = 11, fontColor = isDownDisabled and {160, 155, 145, 255} or TEXT_DARK },
                                },
                            },
                        },
                    },
                },
            }
            container:AddChild(item)
            listItems[#listItems + 1] = item
        end

        -- 更新dialog内容区域
        if dialog_ and dialog_.SetChildren then
            dialog_:SetChildren({
                container,
                UI.Panel { height = 8 },
                UI.Panel {
                    width = "100%", flexDirection = "row", gap = 10,
                    children = {
                        Button("取消", onCancel, { width = "48%" }),
                        Button("保存顺序", onSave, { width = "48%" }),
                    },
                },
            })
        end
    end

    dialog_ = UI.Dialog {
        width = 340,
        title = "调整长幼顺序",
        children = {
            UI.Label { text = "点击 ▲▼ 调整排行", fontSize = 12, fontColor = TEXT_BROWN, marginBottom = 6 },
            UI.Panel { id = "rankListContainer", width = "100%" },
            UI.Panel { height = 8 },
            UI.Panel {
                width = "100%", flexDirection = "row", gap = 10,
                children = {
                    Button("取消", onCancel, { width = "48%" }),
                    Button("保存顺序", onSave, { width = "48%" }),
                },
            },
        },
    }

    -- 初始构建
    rebuildList()
end

-- ============================================================================
-- 弹窗：开除成员
-- ============================================================================

function BrotherhoodScene.ShowExpelDialog(brotherhoodId, members)
    if not members or #members == 0 then return end

    local dialog_

    local function onCancel()
        if dialog_ then dialog_:Destroy() end
    end

    local memberItems = {}

    for _, m in ipairs(members) do
        local pid = m.playerId
        local isLeader = (m.orderIndex == 1)
        local item = UI.Panel {
            width = "100%", flexDirection = "row", alignItems = "center",
            justifyContent = "space-between",
            paddingVertical = 6, paddingHorizontal = 8,
            backgroundColor = CONTENT_BG,
            borderRadius = 4, marginBottom = 4,
            children = {
                UI.Panel {
                    flexDirection = "row", alignItems = "center", gap = 6,
                    children = {
                        UI.Label { text = "第" .. (m.orderIndex or "?") .. " - ", fontSize = 12, fontColor = TEXT_GOLD },
                        UI.Label { text = m.name or "未知", fontSize = 13, fontColor = TEXT_DARK, fontWeight = "bold" },
                    },
                },
                isLeader and UI.Label { text = "队长", fontSize = 11, fontColor = TEXT_GOLD } or
                Button("开除", function()
                    if dialog_ then dialog_:Destroy() end
                    BrotherhoodScene.ShowConfirmDialog("确定开除 " .. (m.name or "") .. "？", function()
                        ActionClient.Request("brotherhood_kick", { targetId = pid, brotherhoodId = brotherhoodId }, function(ok, msg)
                            ShowToast(msg or (ok and "已从结拜中开除" or "操作失败"), ok and "success" or "error")
                            BrotherhoodScene.RebuildUI()
                        end)
                    end)
                end, { width = 60, height = 28, variant = "danger" }),
            },
        }
        memberItems[#memberItems + 1] = item
    end

    dialog_ = UI.Dialog {
        width = 320,
        title = "开除成员",
        children = {
            UI.Label { text = "选择要开除的成员", fontSize = 12, fontColor = TEXT_BROWN, marginBottom = 6 },
            UI.Panel {
                width = "100%", maxHeight = 300,
                children = memberItems,
            },
            UI.Panel { height = 8 },
            Button("关闭", onCancel, { variant = "danger" }),
        },
    }
end

-- ============================================================================
-- 弹窗：发起结拜
-- ============================================================================

function BrotherhoodScene.ShowCreateDialog(p)
    local teamId = p.teamData and p.teamData.teamId
    if not teamId then
        ShowToast("请先组队", "error")
        return
    end

    local team = TeamManager and TeamManager.TeamList and TeamManager.TeamList[teamId]
    if not team then
        ShowToast("队伍不存在", "error")
        return
    end
    if not p.teamData.isLeader then
        ShowToast("只有队长可以发起结拜", "error")
        return
    end

    local prefixVal = ""
    local suffixVal = ""
    local inputPrefix, inputSuffix, previewLabel

    local function onStart()
        local prefix = inputPrefix and inputPrefix:GetText() or ""
        local suffix = inputSuffix and inputSuffix:GetText() or ""
        if prefix == "" or suffix == "" then
            ShowToast("请输入称谓前缀和后缀", "error")
            return
        end
        local titleOk, titleMsg = BrotherhoodMgr.ValidateTitle(prefix, suffix)
        if not titleOk then
            ShowToast(titleMsg, "error")
            return
        end

        -- 先发起结拜任务
        local questOk, questMsg = BrotherhoodMgr.StartBrotherhoodQuest(teamId, "wuxiangseng")
        if not questOk then
            ShowToast(questMsg, "error")
            return
        end

        -- 任务成功后创建结拜
        local rankOrder = {}
        for _, m in ipairs(team.members) do
            local pid = m.name or m.playerId
            if pid then rankOrder[#rankOrder + 1] = pid end
        end

        -- 模拟完成任务（实际由战斗完成触发）
        BrotherhoodMgr.CompleteBrotherhoodQuest(teamId, "brotherhood_exorcise")
        ActionClient.Request("brotherhood_create", { teamId = teamId, titlePrefix = prefix, titleSuffix = suffix, rankOrder = rankOrder }, function(ok, msg)
            ShowToast(msg or (ok and "义结金兰！" or "操作失败"), ok and "success" or "error")
            BrotherhoodScene.RebuildUI()
        end)
    end

    local function onCancel()
        if dialog_ then dialog_:Destroy() end
    end

    inputPrefix = UI.Input {
        width = "100%", height = 34,
        placeholder = "称谓前缀（2-3字，如：义薄云）",
        maxLength = 6,
        backgroundColor = {255, 255, 255, 220},
        borderRadius = 4, borderWidth = 1, borderColor = CONTENT_BD,
        fontSize = 13, fontColor = TEXT_DARK,
        paddingHorizontal = 8,
    }

    inputSuffix = UI.Input {
        width = "100%", height = 34,
        placeholder = "称谓后缀（1-2字，如：天）",
        maxLength = 4,
        backgroundColor = {255, 255, 255, 220},
        borderRadius = 4, borderWidth = 1, borderColor = CONTENT_BD,
        fontSize = 13, fontColor = TEXT_DARK,
        paddingHorizontal = 8,
    }

    previewLabel = UI.Label {
        text = "称谓预览：义薄云X天",
        fontSize = 12, fontColor = TEXT_GOLD, fontWeight = "bold",
    }

    inputPrefix.OnTextChanged = function()
        local p = inputPrefix:GetText() or ""
        local s = inputSuffix and inputSuffix:GetText() or ""
        local memberCount = team.members and #team.members or 0
        local numMap = { [2] = "二", [3] = "三", [4] = "四", [5] = "五" }
        local numStr = numMap[memberCount] or tostring(memberCount)
        previewLabel:SetText("称谓预览：" .. (p ~= "" and p or "义薄云") .. numStr .. (s ~= "" and s or "天"))
    end
    inputSuffix.OnTextChanged = function()
        local p = inputPrefix and inputPrefix:GetText() or ""
        local s = inputSuffix:GetText() or ""
        local memberCount = team.members and #team.members or 0
        local numMap = { [2] = "二", [3] = "三", [4] = "四", [5] = "五" }
        local numStr = numMap[memberCount] or tostring(memberCount)
        previewLabel:SetText("称谓预览：" .. (p ~= "" and p or "义薄云") .. numStr .. (s ~= "" and s or "天"))
    end

    -- 队伍成员预览
    local memberLabels = {}
    for _, m in ipairs(team.members) do
        memberLabels[#memberLabels + 1] = UI.Label {
            text = "  • " .. (m.name or "") .. " Lv." .. (m.level or "?"),
            fontSize = 12, fontColor = TEXT_BROWN,
        }
    end

    local dialog_ = UI.Dialog {
        width = 340,
        title = "义结金兰",
        children = {
            UI.Panel { marginBottom = 8,
                children = {
                    UI.Label { text = "队伍成员（" .. (#team.members or 0) .. "人）", fontSize = 13, fontColor = TEXT_DARK, fontWeight = "bold", marginBottom = 4 },
                    UI.Panel { children = memberLabels },
                },
            },
            UI.Panel { marginBottom = 8,
                children = {
                    UI.Label { text = "称谓前缀（2-3字）", fontSize = 12, fontColor = TEXT_BROWN, marginBottom = 4 },
                    inputPrefix,
                },
            },
            UI.Panel { marginBottom = 8,
                children = {
                    UI.Label { text = "称谓后缀（1-2字）", fontSize = 12, fontColor = TEXT_BROWN, marginBottom = 4 },
                    inputSuffix,
                },
            },
            UI.Panel { marginBottom = 12,
                children = { previewLabel },
            },
            UI.Panel {
                width = "100%", flexDirection = "row", gap = 10,
                children = {
                    Button("取消", onCancel, { width = "48%" }),
                    Button("结拜", onStart, { width = "48%" }),
                },
            },
        },
    }
end

-- ============================================================================
-- 弹窗：确认对话框
-- ============================================================================

function BrotherhoodScene.ShowConfirmDialog(message, onConfirm)
    local dialog_ = UI.Dialog {
        width = 300,
        title = "确认操作",
        children = {
            UI.Label { text = message, fontSize = 13, fontColor = TEXT_DARK, marginBottom = 12, textAlign = "center" },
            UI.Panel {
                width = "100%", flexDirection = "row", gap = 10,
                children = {
                    Button("取消", function()
                        if dialog_ then dialog_:Destroy() end
                    end, { width = "48%" }),
                    Button("确认", function()
                        if dialog_ then dialog_:Destroy() end
                        if onConfirm then onConfirm() end
                    end, { width = "48%", variant = "danger" }),
                },
            },
        },
    }
end

-- ============================================================================
-- 主界面构建
-- ============================================================================

function BrotherhoodScene.RebuildUI()
    if root_ then root_:Destroy() end

    local p = PlayerData.GetPlayer()
    if not p then return end

    local info = BrotherhoodMgr.GetPlayerBrotherhood(p.name)
    local hasBrotherhood = info and info.brotherhoodId ~= nil

    local contentChildren = {}

    if hasBrotherhood then
        -- 已有结拜：显示结拜信息
        local panelChildren = buildBrotherhoodInfoPanel(p, info)
        for _, child in ipairs(panelChildren) do
            table.insert(contentChildren, child)
        end
    else
        -- 未结拜：显示结拜条件和发起入口
        local panelChildren = buildCreatePanel(p)
        for _, child in ipairs(panelChildren) do
            table.insert(contentChildren, child)
        end
    end

    -- 底部返回按钮
    table.insert(contentChildren, UI.Panel { height = 8 })
    table.insert(contentChildren, Button("返回", function()
        GameState.ChangeState("MAIN_SCENE")
    end))

    -- 主面板
    root_ = UI.SafeAreaView {
        width = "100%", height = "100%",
        children = {
            UI.Panel {
                width = "100%", height = "100%",
                backgroundColor = {20, 15, 10, 200},
                justifyContent = "center", alignItems = "center",
                children = {
                    UI.Panel {
                        width = "88%", maxWidth = 380,
                        backgroundColor = PANEL_BG,
                        borderRadius = 12, borderWidth = 2.5, borderColor = PANEL_BORDER,
                        overflow = "hidden",
                        children = {
                            -- 标题
                            UI.Panel {
                                width = "100%", height = 42,
                                backgroundColor = TITLE_BG,
                                justifyContent = "center", alignItems = "center",
                                children = {
                                    UI.Label {
                                        text = hasBrotherhood and "✦ 义结金兰 ✦" or "✦ 结拜义气 ✦",
                                        fontSize = 18, fontColor = TITLE_TEXT, fontWeight = "bold",
                                    },
                                },
                            },
                            -- 内容
                            UI.ScrollView {
                                width = "100%", maxHeight = 520,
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

    -- 音效
    if AudioManager and AudioManager.PlaySound then
        AudioManager.PlaySound("ui_open")
    end
end

return BrotherhoodScene

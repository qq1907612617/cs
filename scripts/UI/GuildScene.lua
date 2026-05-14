-- ============================================================================
-- GuildScene.lua - 帮派界面（竖屏仙侠古卷风）
-- 两模式: 无帮派(帮派列表/申请) / 有帮派(信息/任务/技能/成员/捐献/巡逻/讨伐/转让)
-- 对接 GuildManager + GuildData
-- ============================================================================

local UI = require("urhox-libs/UI")
local GameConfig    = require "Config.GameConfig"
local GuildData     = require "Config.GuildData"
local GuildManager  = require "Systems.GuildManager"
local PlayerData    = require "Core.PlayerData"
local GameState     = require "Core.GameState"
local ActionClient  = require "network.ActionClient"

local C = GameConfig.Colors
local S = GameConfig.Sizes

---@class GuildScene
GuildScene = {}

local root_ = nil
local currentTab_ = "info"   -- info / task / skill / member

-- ============================================================================
-- 辅助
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
        paddingHorizontal = 10, marginVertical = 6,
        children = {
            GoldLine("to-right"),
            UI.Label { text = "◆", fontSize = 9, fontColor = C.GOLD_ACCENT },
            UI.Label { text = title, fontSize = S.FONT_SUBTITLE, fontColor = C.TEXT_PRIMARY, fontWeight = "bold" },
            UI.Label { text = "◆", fontSize = 9, fontColor = C.GOLD_ACCENT },
            GoldLine("to-left"),
        },
    }
end

local function Card(children)
    return UI.Panel {
        width = "100%", padding = 10, marginBottom = 6,
        backgroundColor = C.PANEL_BG, borderRadius = S.RADIUS_MD,
        borderWidth = 1.5, borderColor = C.GOLD_DARK,
        children = children,
    }
end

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

local function RunGuildAction(fn, successVariant)
    local ok, msg = fn()
    ShowToast(msg or (ok and "操作成功" or "操作失败"), ok and (successVariant or "success") or "error")
    GuildScene.RebuildUI()
    return ok, msg
end

local function GetGuildMemberCount(guild)
    if GuildManager.GetMemberCount then return GuildManager.GetMemberCount(guild) end
    if not guild then return 0 end
    if guild.memberCount then return guild.memberCount end
    local count = 0
    for _ in pairs(guild.members or {}) do count = count + 1 end
    return count
end

local function JoinText(parts)
    return table.concat(parts, "  ")
end

local function PlayerName()
    local p = PlayerData.GetPlayer()
    return p and p.name or ""
end

-- ============================================================================
-- 帮派列表(无帮派时)
-- ============================================================================
local function CreateGuildListCard(guild)
    local p = PlayerData.GetPlayer()
    local levelLocked = guild.requireLevel and p and p.level < guild.requireLevel
    local memberCount = GetGuildMemberCount(guild)
    local full = memberCount >= guild.maxMembers
    local levelInfo = GuildData.GetGuildLevel(guild.level)
    local memberCount = GetGuildMemberCount(guild)

    return UI.Panel {
        width = "100%", padding = 10, marginBottom = 6,
        backgroundColor = C.PANEL_BG, borderRadius = S.RADIUS_MD,
        borderWidth = 1, borderColor = C.DIVIDER,
        children = {
            UI.Panel {
                flexDirection = "row", alignItems = "center", gap = 8,
                children = {
                    UI.Label { text = guild.name, fontSize = S.FONT_SUBTITLE, fontColor = C.TEXT_GOLD, fontWeight = "bold" },
                    UI.Panel {
                        paddingHorizontal = 5, paddingVertical = 1,
                        backgroundColor = {60, 45, 30, 200}, borderRadius = 3,
                        children = { UI.Label { text = "Lv." .. guild.level, fontSize = S.FONT_TINY, fontColor = C.GOLD_LIGHT } },
                    },
                    UI.Panel { flex = 1 },
                    UI.Label { text = memberCount .. "/" .. guild.maxMembers .. "人",
                        fontSize = S.FONT_SMALL, fontColor = full and C.HP_RED or C.TEXT_SECONDARY },
                },
            },
            UI.Label { text = "帮主: " .. guild.leaderName, fontSize = S.FONT_TINY, fontColor = C.TEXT_SECONDARY, marginTop = 4 },
            UI.Label { text = guild.notice, fontSize = S.FONT_TINY, fontColor = C.TEXT_HINT, marginTop = 2 },
            UI.Panel {
                flexDirection = "row", justifyContent = "flex-end", marginTop = 8, gap = 8,
                children = {
                    levelLocked and UI.Label { text = "需要Lv." .. guild.requireLevel, fontSize = S.FONT_TINY, fontColor = C.HP_RED } or nil,
                    UI.Button {
                        text = full and "已满" or (guild.autoJoin and "加入" or "申请"),
                        variant = (full or levelLocked) and "outline" or "primary",
                        size = "sm", disabled = full or levelLocked,
                        onClick = function()
                            ActionClient.Request("guild_join", { guildId = guild.id }, function(success, message)
    ShowToast(message or (success and "加入成功" or "加入失败"), success and "success" or "error")
    GuildScene.RebuildUI()
end)
                        end,
                    },
                },
            },
        },
    }
end

local function BuildGuildList()
    local children = {
        TitleDeco("选择帮派"),
    }
    for _, guild in ipairs(GuildData.NPCGuilds) do
        table.insert(children, CreateGuildListCard(guild))
    end
    -- 创建帮派入口
    table.insert(children, UI.Panel {
        width = "100%", marginTop = 12, alignItems = "center",
        children = {
            UI.Button {
                text = "创建帮派 (需 30级 + 100000铜钱)", variant = "primary",
                onClick = function()
                    local p = PlayerData.GetPlayer()
                    if not p then ShowToast("无角色数据", "error"); return end
                    if p.level < 30 then ShowToast("需要 30 级才能创建帮派", "warning"); return end
                    if (p.money.copper or 0) < 100000 then ShowToast("铜钱不足 100000", "warning"); return end
                    ActionClient.Request("guild_create", { guildName = "道友帮" }, function(success, message)
    ShowToast(message or (success and "创建成功" or "创建失败"), success and "success" or "error")
    GuildScene.RebuildUI()
end)
                end,
            },
        },
    })
    return children
end

-- ============================================================================
-- 帮派信息页
-- ============================================================================
local function BuildInfoTab()
    local info = GuildManager.GetGuildInfo()
    if not info then return { UI.Label { text = "帮派数据异常", fontSize = S.FONT_SMALL, fontColor = C.TEXT_HINT } } end

    local guild = info.guild
    local levelInfo = GuildData.GetGuildLevel(guild.level)
    local posName = GuildData.GetPositionName(info.position)
    local posColor = GuildData.GetPositionColor(info.position)
    local p = PlayerData.GetPlayer()

    local isLeader = info.position == GuildData.Position.LEADER
    local isVice = info.position == GuildData.Position.VICE_LEADER

    local children = {}

    -- 帮派名片
    table.insert(children, Card({
        UI.Panel {
            flexDirection = "row", alignItems = "center", justifyContent = "center", gap = 8,
            children = {
                UI.Label { text = guild.name, fontSize = S.FONT_TITLE, fontColor = C.TEXT_GOLD, fontWeight = "bold" },
                UI.Panel {
                    paddingHorizontal = 8, paddingVertical = 2,
                    backgroundColor = {60, 45, 30, 200}, borderRadius = 4,
                    children = { UI.Label { text = levelInfo.name, fontSize = S.FONT_TINY, fontColor = C.GOLD_LIGHT, fontWeight = "bold" } },
                },
            },
        },
        InfoRow("帮主", guild.leaderName, C.TEXT_GOLD),
        InfoRow("我的职位", posName, posColor),
        InfoRow("成员", GetGuildMemberCount(guild) .. "/" .. guild.maxMembers),
        InfoRow("资金", tostring(guild.fund), C.TEXT_GOLD),
        InfoRow("贡献值", tostring(info.contribution), {200, 180, 100, 255}),
        InfoRow("经验加成", "+" .. math.floor((levelInfo.benefits.expBonus or 0) * 100) .. "%", {100, 200, 100, 255}),
    }))

    -- 帮派公告
    table.insert(children, UI.Panel {
        width = "100%", padding = 10, marginBottom = 6,
        backgroundColor = {45, 32, 18, 220}, borderRadius = S.RADIUS_SM,
        children = {
            UI.Label { text = "帮派公告", fontSize = S.FONT_SMALL, fontColor = C.TEXT_GOLD, fontWeight = "bold" },
            UI.Label { text = guild.notice or "暂无公告", fontSize = S.FONT_SMALL, fontColor = C.TEXT_SECONDARY, marginTop = 4 },
        },
    })

    -- 操作按钮组
    local actionButtons = {}
    table.insert(actionButtons, UI.Button {
        text = "💰 捐献铜钱", variant = "primary", size = "sm",
        onClick = function()
            ActionClient.Request("guild_donate", { amount = 500 }, function(success, message)
    ShowToast(message or (success and "捐献成功" or "捐献失败"), success and "success" or "error")
    GuildScene.RebuildUI()
end)
        end,
    })
    table.insert(actionButtons, UI.Button {
        text = "⚔ 巡逻", variant = "primary", size = "sm",
        onClick = function()
            ActionClient.Request("guild_patrol", {}, function(success, message)
    ShowToast(message or (success and "巡逻开始" or "巡逻失败"), success and "success" or "error")
    if success then GameState.ChangeState("BATTLE") end
    GuildScene.RebuildUI()
end)
        end,
    })
    table.insert(actionButtons, UI.Button {
        text = "🔥 讨伐", variant = "primary", size = "sm",
        onClick = function()
            ActionClient.Request("guild_boss", {}, function(success, message)
    ShowToast(message or (success and "讨伐开始" or "讨伐失败"), success and "success" or "error")
    if success then GameState.ChangeState("BATTLE") end
    GuildScene.RebuildUI()
end)
        end,
    })

    -- 帮主专属操作
    if isLeader then
        table.insert(actionButtons, UI.Button {
            text = "👑 转让帮主", variant = "primary", size = "sm",
            onClick = function()
                -- 简单弹窗输入
                GuildScene.ShowTransferInput()
            end,
        })
    end

    -- 帮主/副帮主操作
    if isLeader or isVice then
        table.insert(actionButtons, UI.Button {
            text = "📋 成员管理", variant = "primary", size = "sm",
            onClick = function()
                currentTab_ = "member"
                GuildScene.RebuildUI()
            end,
        })
    end

    table.insert(children, UI.Panel {
        width = "100%", marginTop = 6,
        flexWrap = "wrap", flexDirection = "row", gap = 6, justifyContent = "center",
        children = actionButtons,
    })

    -- 退出/解散帮派
    local exitButtons = {}
    table.insert(exitButtons, UI.Button {
        text = "退出帮派", variant = "text",
        onClick = function()
            ActionClient.Request("guild_leave", {}, function(success, message)
    ShowToast(message or (success and "退出成功" or "退出失败"), success and "success" or "error")
    GuildScene.RebuildUI()
end)
        end,
    })
    if isLeader and GuildManager.IsPlayerCreatedGuild and GuildManager.IsPlayerCreatedGuild(guild.id) then
        table.insert(exitButtons, UI.Button {
            text = "解散帮派", variant = "text",
            onClick = function()
                ActionClient.Request("guild_disband", {}, function(success, message)
                    ShowToast(message or (success and "帮派已解散" or "解散失败"), success and "info" or "error")
                    GuildScene.RebuildUI()
                end)
            end,
        })
    end
    table.insert(children, UI.Panel {
        width = "100%", marginTop = 12, alignItems = "center", gap = 4,
        children = exitButtons,
    })

    return children
end

-- ============================================================================
-- 帮派任务页
-- ============================================================================
local function BuildTaskTab()
    local children = { TitleDeco("帮派任务") }

    for _, taskDef in ipairs(GuildData.GuildTasks) do
        local done, limit = GuildManager.GetTaskStatus(taskDef.id)
        local canDo = done < limit

        local rewardParts = {}
        if taskDef.rewards.contribution then table.insert(rewardParts, "贡献+" .. taskDef.rewards.contribution) end
        if taskDef.rewards.exp then table.insert(rewardParts, "经验+" .. taskDef.rewards.exp) end
        if taskDef.rewards.copper then table.insert(rewardParts, "铜钱+" .. taskDef.rewards.copper) end
        if taskDef.rewards.silver then table.insert(rewardParts, "银元宝+" .. taskDef.rewards.silver) end

        table.insert(children, UI.Panel {
            width = "100%", padding = 10, marginBottom = 6,
            backgroundColor = C.PANEL_BG, borderRadius = S.RADIUS_MD,
            borderWidth = 1, borderColor = canDo and C.DIVIDER or {80, 60, 40, 80},
            opacity = canDo and 1.0 or 0.6,
            children = {
                UI.Panel {
                    flexDirection = "row", alignItems = "center", gap = 8,
                    children = {
                        UI.Label { text = taskDef.name, fontSize = S.FONT_BODY, fontColor = C.TEXT_PRIMARY, fontWeight = "bold" },
                        UI.Panel { flex = 1 },
                        UI.Label { text = done .. "/" .. limit, fontSize = S.FONT_SMALL,
                            fontColor = canDo and C.TEXT_SECONDARY or C.HP_RED },
                    },
                },
                UI.Label { text = taskDef.desc, fontSize = S.FONT_SMALL, fontColor = C.TEXT_HINT, marginTop = 2 },
                UI.Label { text = "奖励: " .. table.concat(rewardParts, "  "), fontSize = S.FONT_TINY, fontColor = {150, 210, 150, 255}, marginTop = 4 },
                taskDef.cost and taskDef.cost.copper and UI.Label {
                    text = "消耗: " .. taskDef.cost.copper .. "铜钱", fontSize = S.FONT_TINY, fontColor = {200, 160, 100, 255}, marginTop = 2,
                } or nil,
                UI.Panel {
                    flexDirection = "row", justifyContent = "flex-end", marginTop = 6,
                    children = {
                        UI.Button {
                            text = canDo and "执行" or "已完成",
                            variant = canDo and "primary" or "outline",
                            size = "sm", disabled = not canDo,
                            onClick = function()
                                if taskDef.id == "gt_donate" then
                                    ActionClient.Request("guild_donate", { amount = 500 }, function(success, message)
                                        ShowToast(message or (success and "捐献成功" or "捐献失败"), success and "success" or "error")
                                        GuildScene.RebuildUI()
                                    end)
                                elseif taskDef.id == "gt_patrol" then
                                    ActionClient.Request("guild_patrol", {}, function(success, message)
                                        ShowToast(message or (success and "巡逻开始" or "巡逻失败"), success and "success" or "error")
                                        if success then GameState.ChangeState("BATTLE") end
                                        GuildScene.RebuildUI()
                                    end)
                                elseif taskDef.id == "gt_boss" then
                                    ActionClient.Request("guild_boss", {}, function(success, message)
                                        ShowToast(message or (success and "讨伐开始" or "讨伐失败"), success and "success" or "error")
                                        if success then GameState.ChangeState("BATTLE") end
                                        GuildScene.RebuildUI()
                                    end)
                                else
                                    ShowToast("未知任务类型", "warning")
                                end
                            end,
                        },
                    },
                },
            },
        })
    end

    return children
end

-- ============================================================================
-- 帮派技能页
-- ============================================================================
local function BuildSkillTab()
    local p = PlayerData.GetPlayer()
    local info = GuildManager.GetGuildInfo()
    local children = { TitleDeco("帮派技能") }

    local skillList = GuildManager.GetGuildSkillList and GuildManager.GetGuildSkillList() or GuildData.GuildSkills
    for _, skillDef in ipairs(skillList) do
        local currentLevel = skillDef.level or (info and info.skillLevels[skillDef.id]) or 0
        local maxLevel = skillDef.maxLevel
        local isMax = currentLevel >= maxLevel
        local costData = skillDef.cost or { contribution = skillDef.costPerLevel or 0, silver = 0 }
        local cost = costData.contribution or 0
        local silverCost = costData.silver or 0
        local canLearn = not isMax and (info and info.contribution or 0) >= cost and ((p and p.money and p.money.silver) or 0) >= silverCost
        local costParts = {}
        if cost > 0 then table.insert(costParts, cost .. "帮贡") end
        if silverCost > 0 then table.insert(costParts, silverCost .. "银元宝") end

        table.insert(children, UI.Panel {
            width = "100%", padding = 10, marginBottom = 4,
            backgroundColor = C.PANEL_BG, borderRadius = S.RADIUS_SM,
            borderWidth = 1, borderColor = canLearn and C.GOLD_DARK or C.DIVIDER,
            opacity = (isMax or canLearn) and 1.0 or 0.5,
            children = {
                UI.Panel {
                    flexDirection = "row", alignItems = "center", gap = 8,
                    children = {
                        UI.Panel {
                            flex = 1,
                            children = {
                                UI.Panel {
                                    flexDirection = "row", alignItems = "center", justifyContent = "space-between",
                                    children = {
                                        UI.Label { text = skillDef.name, fontSize = S.FONT_BODY, fontColor = C.TEXT_PRIMARY, fontWeight = "bold" },
                                        UI.Label { text = "Lv." .. currentLevel .. "/" .. maxLevel, fontSize = S.FONT_SMALL,
                                            fontColor = isMax and C.HP_GREEN or C.TEXT_HINT },
                                    },
                                },
                                UI.Label { text = skillDef.desc, fontSize = S.FONT_TINY, fontColor = C.TEXT_HINT, marginTop = 2 },
                                UI.Label { text = skillDef.attrDesc, fontSize = S.FONT_TINY, fontColor = {150, 200, 150, 255}, marginTop = 1 },
                            },
                        },
                        UI.Button {
                            text = isMax and "已满" or "学习",
                            variant = canLearn and "primary" or "outline",
                            size = "sm", disabled = not canLearn,
                            onClick = function()
                                if not canLearn then
                                    ShowToast("需要 " .. JoinText(costParts), "warning")
                                    return
                                end
                                ActionClient.Request("guild_tech_upgrade", { skillId = skillDef.id }, function(success, message)
    ShowToast(message or (success and "学习成功" or "学习失败"), success and "success" or "error")
    GuildScene.RebuildUI()
end)
                            end,
                        },
                    },
                },
                not isMax and UI.Label {
                    text = "消耗: " .. JoinText(costParts),
                    fontSize = 10, fontColor = {200, 160, 100, 255}, marginTop = 2,
                } or nil,
            },
        })
    end

    return children
end

-- ============================================================================
-- 成员管理页
-- ============================================================================
local function BuildMemberTab()
    local info = GuildManager.GetGuildInfo()
    local children = { TitleDeco("成员列表") }

    if not info then
        table.insert(children, UI.Label { text = "数据异常", fontSize = S.FONT_SMALL, fontColor = C.TEXT_HINT })
        return children
    end

    local guild = info.guild
    local isLeader = info.position == GuildData.Position.LEADER
    local isVice = info.position == GuildData.Position.VICE_LEADER

    -- 模拟成员列表（NPC guilds 使用固定数据 + 当前玩家）
    local members = {}
    if guild.id and string.sub(guild.id, 1, 5) == "guild" then
        -- NPC帮派
        members = {
            { name = guild.leaderName, pos = GuildData.Position.LEADER, online = true },
            { name = "道友A", pos = GuildData.Position.VICE_LEADER, online = true },
            { name = "道友B", pos = GuildData.Position.ELDER, online = false },
            { name = "道友C", pos = GuildData.Position.ELITE, online = true },
        }
        for i = 1, math.max(0, math.min(GetGuildMemberCount(guild) - 4, 6)) do
            table.insert(members, { name = "帮众" .. i, pos = GuildData.Position.MEMBER, online = math.random() > 0.3 })
        end
    else
        -- 玩家创建帮派
        for name, pos in pairs(guild.members or {}) do
            table.insert(members, { name = name, pos = pos, online = name == PlayerName() })
        end
        table.sort(members, function(a, b)
            return (GuildData.PositionRank[a.pos] or 0) > (GuildData.PositionRank[b.pos] or 0)
        end)
    end

    for _, member in ipairs(members) do
        local posName = GuildData.GetPositionName(member.pos)
        local posColor = GuildData.GetPositionColor(member.pos)
        local onlineColor = member.online and C.HP_GREEN or C.TEXT_HINT

        table.insert(children, UI.Panel {
            width = "100%", padding = 8, marginBottom = 4,
            backgroundColor = {50, 35, 20, 200}, borderRadius = S.RADIUS_SM,
            borderWidth = 1, borderColor = C.DIVIDER,
            children = {
                UI.Panel {
                    flexDirection = "row", alignItems = "center", gap = 8,
                    children = {
                        -- 在线状态
                        UI.Panel {
                            width = 8, height = 8, borderRadius = 4,
                            backgroundColor = onlineColor,
                        },
                        UI.Label { text = member.name, fontSize = S.FONT_SMALL, fontColor = C.TEXT_PRIMARY, fontWeight = "bold", flex = 1 },
                        UI.Label { text = posName, fontSize = S.FONT_TINY, fontColor = posColor },
                        -- 管理操作(帮主/副帮主)
                        (isLeader or isVice) and member.name ~= PlayerName() and UI.Button {
                            text = "管理", variant = "text", size = "sm",
                            onClick = function()
                                GuildScene.ShowMemberManage(member.name, member.pos)
                            end,
                        } or nil,
                    },
                },
            },
        })
    end

    return children
end

-- ============================================================================
-- 标签栏(有帮派时)
-- ============================================================================
local function CreateTabBar()
    local tabs = {
        { key = "info",   label = "帮派" },
        { key = "task",   label = "任务" },
        { key = "skill",  label = "技能" },
        { key = "member", label = "成员" },
    }

    local items = {}
    for _, t in ipairs(tabs) do
        local isActive = t.key == currentTab_
        table.insert(items, UI.Panel {
            flex = 1, height = 42,
            justifyContent = "center", alignItems = "center",
            backgroundColor = isActive and C.GOLD_PRIMARY or C.TRANSPARENT,
            borderRadius = S.RADIUS_MD,
            onClick = function()
                if currentTab_ ~= t.key then currentTab_ = t.key; GuildScene.RebuildUI() end
            end,
            children = {
                UI.Label {
                    text = t.label,
                    fontSize = isActive and S.FONT_SMALL or S.FONT_TINY,
                    fontColor = isActive and C.TEXT_WHITE or C.TEXT_SECONDARY,
                    fontWeight = isActive and "bold" or "normal",
                },
            },
        })
    end

    return UI.Panel {
        width = "100%", flexDirection = "row", gap = 4,
        paddingHorizontal = 6, paddingVertical = 4,
        backgroundColor = {60, 40, 25, 200}, borderRadius = S.RADIUS_MD,
        children = items,
    }
end

-- ============================================================================
-- 弹窗辅助：转让帮主输入
-- ============================================================================
local transferModal_ = nil
function GuildScene.ShowTransferInput()
    transferModal_ = UI.Modal {
        title = "转让帮主",
        size = "sm", showCloseButton = true, closeOnOverlay = true,
    }
    local inputName = ""
    transferModal_:AddContent(UI.Panel {
        width = "100%", gap = 10,
        children = {
            UI.Label { text = "输入目标成员名称：", fontSize = S.FONT_SMALL, fontColor = C.TEXT_PRIMARY },
            UI.Input {
                width = "100%", height = 36,
                placeholder = "成员名称",
                onChange = function(v) inputName = v end,
                backgroundColor = {255, 250, 235, 255},
                borderColor = {170, 145, 100, 255}, borderRadius = 4,
            },
            UI.Button {
                text = "确认转让", variant = "primary", width = "100%",
                onClick = function()
                    if not inputName or #inputName < 1 then
                        ShowToast("请输入成员名称", "warning"); return
                    end
                    ActionClient.Request("guild_transfer_leader", { targetName = inputName }, function(success, message)
                        ShowToast(message or (success and "转让成功" or "转让失败"), success and "success" or "error")
                        if transferModal_ then transferModal_:Close(); transferModal_ = nil end
                        GuildScene.RebuildUI()
                    end)
                end,
            },
        },
    })
    transferModal_:Open()
end

-- ============================================================================
-- 弹窗辅助：成员管理（提拔/降职）
-- ============================================================================
local memberModal_ = nil
function GuildScene.ShowMemberManage(memberName, curPos)
    memberModal_ = UI.Modal {
        title = "管理 - " .. memberName,
        size = "sm", showCloseButton = true, closeOnOverlay = true,
    }

    local posOptions = {
        { key = GuildData.Position.VICE_LEADER, label = "副帮主" },
        { key = GuildData.Position.ELDER, label = "长老" },
        { key = GuildData.Position.ELITE, label = "精英" },
        { key = GuildData.Position.MEMBER, label = "帮众" },
    }

    local buttons = {}
    for _, opt in ipairs(posOptions) do
        if opt.key ~= curPos then
            table.insert(buttons, UI.Button {
                text = "设为" .. opt.label, variant = "primary", width = "100%",
                marginBottom = 4,
                onClick = function()
                    ActionClient.Request("guild_promote_member", { targetName = memberName, position = opt.key }, function(success, message)
                        ShowToast(message or (success and "操作成功" or "操作失败"), success and "success" or "error")
                        if memberModal_ then memberModal_:Close(); memberModal_ = nil end
                        GuildScene.RebuildUI()
                    end)
                end,
            })
        end
    end

    if #buttons == 0 then
        table.insert(buttons, UI.Label {
            text = "无可操作选项", fontSize = S.FONT_SMALL, fontColor = C.TEXT_HINT,
            textAlign = "center", width = "100%",
        })
    end

    memberModal_:AddContent(UI.Panel {
        width = "100%", gap = 6,
        children = {
            UI.Label { text = "当前职位: " .. (GuildData.GetPositionName(curPos) or "未知"),
                fontSize = S.FONT_SMALL, fontColor = C.TEXT_SECONDARY },
            UI.Panel { width = "100%", gap = 4, children = buttons },
        },
    })
    memberModal_:Open()
end

-- ============================================================================
-- 场景生命周期
-- ============================================================================
function GuildScene.OnEnter()
    print("[GuildScene] Enter")
    currentTab_ = "info"

    local p = PlayerData.GetPlayer()
    if p then
        GuildManager.EnsureGuildData(p)
        GuildManager.CheckDailyReset(p)
    end

    GuildScene.RebuildUI()
end

function GuildScene.RebuildUI()
    local inGuild = GuildManager.IsInGuild()
    local contentChildren

    if inGuild then
        if currentTab_ == "task" then
            contentChildren = BuildTaskTab()
        elseif currentTab_ == "skill" then
            contentChildren = BuildSkillTab()
        elseif currentTab_ == "member" then
            contentChildren = BuildMemberTab()
        else
            contentChildren = BuildInfoTab()
        end
    else
        contentChildren = BuildGuildList()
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
                                onClick = function() GameState.ChangeState("SOCIAL") end,
                            },
                            UI.Panel { flex = 1 },
                            UI.Label {
                                text = "✦ 帮派 ✦", fontSize = S.FONT_TITLE,
                                fontColor = C.TEXT_GOLD, fontWeight = "bold",
                            },
                            UI.Panel { flex = 1 },
                            UI.Panel { width = 64 },
                        },
                    },

                    -- 标签栏（有帮派时显示）
                    inGuild and UI.Panel {
                        width = "100%", paddingHorizontal = 6, paddingVertical = 4,
                        children = { CreateTabBar() },
                    } or nil,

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

function GuildScene.OnExit()
    print("[GuildScene] Exit")
    if transferModal_ then transferModal_:Close(); transferModal_ = nil end
    if memberModal_ then memberModal_:Close(); memberModal_ = nil end
    root_ = nil
end

function GuildScene.OnUpdate(dt) end

return GuildScene

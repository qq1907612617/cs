-- ============================================================================
-- AchievementScene.lua - 成就界面
-- 左侧分类Tab + 右侧成就列表 + 进度条 + 奖励领取
-- ============================================================================

local UI = require("urhox-libs/UI")
local GameConfig          = require "Config.GameConfig"
local AchievementData     = require "Config.AchievementData"
local AchievementManager  = require "Systems.AchievementManager"
local PlayerData          = require "Core.PlayerData"
local AssetHelper         = require "Core.AssetHelper"
local ActionClient        = require "network.ActionClient"

local C = GameConfig.Colors
local S = GameConfig.Sizes

---@class AchievementScene
AchievementScene = {}

local root_ = nil
local currentCategory_ = "BATTLE"

-- ============================================================================
-- 辅助
-- ============================================================================
local function ShowToast(msg, variant)
    UI.Toast.Show(msg, { variant = variant or "info" })
end

local function FormatNumber(n)
    if n >= 10000 then return string.format("%.1f万", n / 10000) end
    return tostring(n)
end

-- ============================================================================
-- 分类侧栏
-- ============================================================================
local function CreateCategorySidebar()
    local tabs = {}
    local unlockedCount = AchievementManager.GetUnlockedCount()
    local totalCount = AchievementManager.GetTotalCount()
    local totalPoints = AchievementManager.GetPoints()
    local p = PlayerData.GetPlayer()
    local categoryPoints = (p and p.achievementData and p.achievementData.categoryPoints) or {}

    -- 总计
    table.insert(tabs, UI.Panel {
        width = "100%", paddingLeft = 6, paddingRight = 6, paddingTop = 8, paddingBottom = 8,
        backgroundColor = {50, 38, 25, 200},
        marginBottom = 4,
        children = {
            UI.Label { text = "总进度", fontSize = S.FONT_TINY, fontColor = C.TEXT_HINT, textAlign = "center", width = "100%" },
            UI.Label {
                text = unlockedCount .. "/" .. totalCount,
                fontSize = S.FONT_SMALL, fontColor = C.TEXT_GOLD, fontWeight = "bold",
                textAlign = "center", width = "100%", marginTop = 2,
            },
            UI.Label {
                text = totalPoints .. "点",
                fontSize = S.FONT_TINY, fontColor = C.TEXT_HINT,
                textAlign = "center", width = "100%", marginTop = 2,
            },
        },
    })

    for _, cat in ipairs(AchievementData.Categories) do
        local isActive = (currentCategory_ == cat.id)
        -- 统计该分类已解锁数
        local catAchs = AchievementManager.GetAchievementsByCategory(cat.id)
        local catUnlocked = 0
        for _, ach in ipairs(catAchs) do
            if AchievementManager.IsUnlocked(ach.id) then catUnlocked = catUnlocked + 1 end
        end

        table.insert(tabs, UI.Button {
            width = "100%",
            paddingTop = 10, paddingBottom = 10,
            paddingLeft = 6, paddingRight = 6,
            backgroundColor = isActive and C.GOLD_PRIMARY or C.TRANSPARENT,
            borderRadius = S.RADIUS_SM,
            marginBottom = 2,
            onClick = function()
                currentCategory_ = cat.id
                AchievementScene.RebuildUI()
            end,
            children = {
                UI.Label {
                    text = cat.name,
                    fontSize = S.FONT_SMALL,
                    fontWeight = isActive and "bold" or "normal",
                    fontColor = isActive and C.TEXT_WHITE or C.TEXT_SECONDARY,
                    textAlign = "center", width = "100%",
                },
                UI.Label {
                    text = catUnlocked .. "/" .. #catAchs,
                    fontSize = S.FONT_TINY,
                    fontColor = isActive and {255, 240, 210, 200} or C.TEXT_HINT,
                    textAlign = "center", width = "100%", marginTop = 2,
                },
                UI.Label {
                    text = (categoryPoints[cat.id] or 0) .. "点",
                    fontSize = S.FONT_TINY,
                    fontColor = isActive and {255, 240, 210, 180} or C.TEXT_HINT,
                    textAlign = "center", width = "100%", marginTop = 1,
                },
            },
        })
    end

    return UI.Panel {
        width = 70,
        height = "100%",
        backgroundColor = {40, 30, 20, 240},
        paddingTop = S.PAD_XS,
        paddingLeft = 2, paddingRight = 2,
        children = tabs,
    }
end

-- ============================================================================
-- 成就卡片
-- ============================================================================
local function CreateAchievementCard(ach)
    local isUnlocked = AchievementManager.IsUnlocked(ach.id)
    local current = AchievementManager.GetProgress(ach)
    local target = ach.target
    local progress = math.min(current / math.max(target, 1), 1.0)

    local borderCol = isUnlocked and C.GOLD_ACCENT or {60, 50, 35, 100}
    local bgCol = isUnlocked and {55, 45, 25, 220} or {45, 35, 22, 200}

    -- 奖励文字
    local rewardParts = {}
    if ach.rewardSilver and ach.rewardSilver > 0 then
        table.insert(rewardParts, "银元宝+" .. FormatNumber(ach.rewardSilver))
    end
    if ach.rewardTitle then
        table.insert(rewardParts, "称号[" .. ach.rewardTitle .. "]")
    end
    if ach.rewardItems then
        for _, ri in ipairs(ach.rewardItems) do
            table.insert(rewardParts, ri.id .. "x" .. ri.count)
        end
    end
    local rewardStr = #rewardParts > 0 and table.concat(rewardParts, " ") or "无"

    return UI.Panel {
        width = "100%",
        backgroundColor = bgCol,
        borderRadius = S.RADIUS_MD,
        borderWidth = isUnlocked and 2 or 1,
        borderColor = borderCol,
        padding = S.PAD_SM,
        marginBottom = S.PAD_SM,
        children = {
            -- 第一行: 名称 + 稀有标记
            UI.Panel {
                width = "100%", flexDirection = "row", alignItems = "center",
                marginBottom = 4,
                children = {
                    -- 状态图标
                    UI.Panel {
                        width = 22, height = 22,
                        borderRadius = 11,
                        backgroundColor = isUnlocked and C.GOLD_PRIMARY or {80, 60, 40, 200},
                        justifyContent = "center", alignItems = "center",
                        marginRight = S.PAD_SM,
                        children = {
                            UI.Label {
                                text = isUnlocked and "V" or "?",
                                fontSize = S.FONT_TINY,
                                fontColor = C.TEXT_WHITE,
                                fontWeight = "bold",
                            },
                        },
                    },
                    UI.Label {
                        text = ach.name,
                        fontSize = S.FONT_BODY,
                        fontColor = isUnlocked and C.TEXT_GOLD or C.TEXT_PRIMARY,
                        fontWeight = "bold",
                        flex = 1,
                    },
                    ach.isRare and UI.Panel {
                        backgroundColor = {180, 50, 50, 220},
                        borderRadius = S.RADIUS_SM,
                        paddingLeft = 6, paddingRight = 6, paddingTop = 2, paddingBottom = 2,
                        children = {
                            UI.Label { text = "稀有", fontSize = S.FONT_TINY, fontColor = C.TEXT_WHITE, fontWeight = "bold" },
                        },
                    } or nil,
                },
            },
            -- 描述
            UI.Label {
                text = ach.desc,
                fontSize = S.FONT_SMALL,
                fontColor = C.TEXT_SECONDARY,
                marginBottom = 6,
            },
            -- 进度条
            UI.Panel {
                width = "100%", flexDirection = "row", alignItems = "center",
                marginBottom = 4,
                children = {
                    UI.Panel {
                        flex = 1, height = 10,
                        backgroundColor = {30, 22, 15, 200},
                        borderRadius = 5,
                        overflow = "hidden",
                        children = {
                            UI.Panel {
                                width = (progress * 100) .. "%",
                                height = "100%",
                                backgroundColor = isUnlocked and C.GOLD_ACCENT or C.EXP_YELLOW,
                                borderRadius = 5,
                            },
                        },
                    },
                    UI.Label {
                        text = FormatNumber(current) .. "/" .. FormatNumber(target),
                        fontSize = S.FONT_TINY,
                        fontColor = isUnlocked and C.TEXT_GOLD or C.TEXT_HINT,
                        marginLeft = S.PAD_SM,
                        width = 70, textAlign = "right",
                    },
                },
            },
            -- 奖励
            UI.Panel {
                width = "100%", flexDirection = "row", alignItems = "center",
                children = {
                    UI.Label { text = "奖励: ", fontSize = S.FONT_TINY, fontColor = C.TEXT_HINT },
                    UI.Label {
                        text = rewardStr,
                        fontSize = S.FONT_TINY,
                        fontColor = isUnlocked and C.TEXT_GOLD or C.TEXT_SECONDARY,
                        flex = 1,
                    },
                    UI.Label {
                        text = (ach.points or (ach.isRare and 20 or 10)) .. "点",
                        fontSize = S.FONT_TINY,
                        fontColor = C.TEXT_HINT,
                        marginRight = 8,
                    },
                    isUnlocked and UI.Label {
                        text = "已达成",
                        fontSize = S.FONT_TINY,
                        fontColor = C.GOLD_PRIMARY,
                        fontWeight = "bold",
                    } or nil,
                },
            },
        },
    }
end

-- ============================================================================
-- 成就列表
-- ============================================================================
local function BuildAchievementList()
    local achs = AchievementManager.GetAchievementsByCategory(currentCategory_)

    -- 排序: 未解锁在前(按进度降序), 已解锁在后
    table.sort(achs, function(a, b)
        local aUnlock = AchievementManager.IsUnlocked(a.id)
        local bUnlock = AchievementManager.IsUnlocked(b.id)
        if aUnlock ~= bUnlock then return not aUnlock end
        local aProg = AchievementManager.GetProgress(a) / math.max(a.target, 1)
        local bProg = AchievementManager.GetProgress(b) / math.max(b.target, 1)
        return aProg > bProg
    end)

    local cards = {}
    for _, ach in ipairs(achs) do
        table.insert(cards, CreateAchievementCard(ach))
    end

    if #cards == 0 then
        table.insert(cards, UI.Panel {
            width = "100%", height = 100,
            justifyContent = "center", alignItems = "center",
            children = { UI.Label { text = "暂无成就", fontSize = S.FONT_BODY, fontColor = C.TEXT_HINT } },
        })
    end

    return UI.ScrollView {
        flex = 1, height = "100%",
        paddingLeft = S.PAD_SM, paddingRight = S.PAD_SM,
        paddingTop = S.PAD_SM,
        children = cards,
    }
end

-- ============================================================================
-- 待领取奖励通知栏
-- ============================================================================
local function CreatePendingBar()
    local pending = AchievementManager.GetPendingRewards()
    if #pending == 0 then return nil end

    return UI.Panel {
        width = "100%",
        backgroundColor = {80, 55, 20, 230},
        paddingLeft = S.PAD_MD, paddingRight = S.PAD_MD,
        paddingTop = 6, paddingBottom = 6,
        flexDirection = "row", alignItems = "center",
        children = {
            UI.Label {
                text = "有 " .. #pending .. " 个新成就奖励已发放",
                fontSize = S.FONT_SMALL, fontColor = C.TEXT_GOLD,
                flex = 1,
            },
            UI.Button {
                text = "知道了",
                fontSize = S.FONT_TINY,
                fontColor = C.TEXT_WHITE,
                backgroundColor = C.GOLD_PRIMARY,
                borderRadius = S.RADIUS_SM,
                paddingLeft = 8, paddingRight = 8, paddingTop = 3, paddingBottom = 3,
                onClick = function()
                    ActionClient.Request("achievement_claim", {}, function(ok, msg)
                        if ok then AchievementManager.ClearPendingRewards() end
                        ShowToast(msg or (ok and "奖励已领取" or "领取失败"), ok and "success" or "error")
                        AchievementScene.RebuildUI()
                    end)
                end,
            },
        },
    }
end

-- ============================================================================
-- RebuildUI
-- ============================================================================
function AchievementScene.RebuildUI()
    if not root_ then return end
    root_:RemoveAllChildren()

    local layout = UI.Panel {
        width = "100%", flex = 1,
        children = {
            AssetHelper.CreateHeaderBar("成就", function()
                local GameState = require "Core.GameState"
                GameState.ChangeState("MAIN_SCENE")
            end),
            CreatePendingBar(),
            -- 主体: 左分类 + 右列表
            UI.Panel {
                width = "100%", flex = 1,
                flexDirection = "row",
                children = {
                    CreateCategorySidebar(),
                    BuildAchievementList(),
                },
            },
        },
    }

    root_:AddChild(layout)
end

-- ============================================================================
-- 场景入口
-- ============================================================================
function AchievementScene.OnEnter()
    currentCategory_ = "BATTLE"

    local p = PlayerData.GetPlayer()
    AchievementManager.EnsureData(p)

    root_ = UI.SafeAreaView {
        width = "100%", height = "100%",
        backgroundColor = {30, 22, 15, 255},
    }
    UI.SetRoot(root_)
    AchievementScene.RebuildUI()
    print("[AchievementScene] OnEnter")
end

function AchievementScene.OnExit()
    if root_ then root_:RemoveAllChildren() end
    root_ = nil
    print("[AchievementScene] OnExit")
end

function AchievementScene.OnUpdate(dt)
end

return AchievementScene

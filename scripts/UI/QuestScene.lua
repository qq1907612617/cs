-- ============================================================================
-- QuestScene.lua - 任务界面（仿问道手游卷轴宣纸风格）
-- 三标签: 主线支线 / 日常任务 / 活跃奖励
-- ============================================================================

local UI = require("urhox-libs/UI")
local GameConfig   = require "Config.GameConfig"
local QuestData    = require "Config.QuestData"
local QuestManager = require "Systems.QuestManager"
local PlayerData   = require "Core.PlayerData"
local ActionClient = require "network.ActionClient"
local C = GameConfig.Colors
local S = GameConfig.Sizes

---@class QuestScene
QuestScene = {}

local root_ = nil
local currentTab_ = "active"   -- active / daily / score
local detailQuest_ = nil       -- 当前展示的任务详情（nil=列表模式）

-- ============================================================================
-- 宣纸卷轴风格常量（加深配色 - 仿古卷轴茶色）
-- ============================================================================
local PARCHMENT     = {225, 210, 180, 255}
local PARCHMENT_DK  = {200, 182, 150, 255}
local FRAME_BROWN   = {140, 100, 50, 255}
local FRAME_DARK    = {100, 65, 30, 255}
local FRAME_LIGHT   = {185, 150, 95, 255}
local ROW_BG        = {212, 198, 168, 230}
local ROW_BG_ALT    = {200, 186, 156, 220}
local TITLE_BAR_BG  = {145, 105, 50, 255}
local TEXT_DARK      = {45, 30, 18, 255}
local TEXT_MID       = {80, 58, 35, 255}
local TEXT_LABEL     = {70, 50, 30, 255}
local CORNER_DECO    = {160, 115, 60, 200}
local SECTION_BG     = {175, 140, 85, 255}
local DIVIDER_COLOR  = {160, 125, 70, 150}
local CARD_BG        = {218, 205, 178, 250}
local CARD_BORDER    = {165, 130, 75, 210}
local BTN_GOLD_BG    = {175, 128, 45, 255}
local BTN_GOLD_DK    = {135, 95, 30, 255}
local BTN_BROWN_BG   = {120, 78, 35, 255}
local BTN_BROWN_DK   = {90, 55, 25, 255}

-- 图标资源路径（高清大图 256x256）
local ICON_QUEST_MAIN  = "image/quest_main_lg_20260429112643.png"
local ICON_QUEST_SIDE  = "image/quest_side_lg_20260429112623.png"
local ICON_QUEST_DAILY = "image/quest_daily_lg_20260429112637.png"
local ICON_REWARD_EXP    = "image/reward_exp_lg_20260429112624.png"
local ICON_REWARD_SILVER = "image/reward_silver_lg_20260429112837.png"
local ICON_REWARD_COPPER = "image/reward_copper_lg_20260429112844.png"
local ICON_REWARD_COIN   = "image/reward_coin_lg_20260429112636.png"
local ICON_OBJ_COMBAT  = "image/obj_combat_lg_20260429112850.png"
local ICON_OBJ_TALK    = "image/obj_talk_lg_20260429112647.png"
local ICON_OBJ_COLLECT = "image/obj_collect_lg_20260429112646.png"

-- 日常任务独立图标（每种任务类型不同图案）
local DAILY_ICONS = {
    daily_login   = "image/daily_login_20260429114226.png",
    daily_battle1 = "image/daily_slay_20260429114244.png",
    daily_battle2 = "image/daily_battle_20260429114236.png",
    daily_skill   = "image/daily_train_20260429114249.png",
    daily_pet     = "image/daily_pet_20260429114223.png",
    daily_arena   = "image/daily_arena_20260429114225.png",
    daily_gather  = "image/daily_gather_20260429114220.png",
    daily_guild   = "image/daily_guild_20260429114228.png",
}

-- 活跃奖励分级图标（铜→银→金→紫金）
local SCORE_ICONS = {
    [30]  = "image/score_t1_20260429114408.png",
    [60]  = "image/score_t2_20260429114432.png",
    [100] = "image/score_t3_20260429114400.png",
    [150] = "image/score_t4_20260429114503.png",
}

-- 图标槽位样式（深金色边框 - 仿古铜质感）
local ICON_SLOT_BORDER   = {145, 110, 40, 255}
local ICON_SLOT_BG       = {220, 205, 170, 255}
local ICON_SLOT_SHADOW   = {80, 55, 15, 100}

-- 根据任务类型获取图标
local function QuestTypeIcon(qtype)
    if qtype == "main" then return ICON_QUEST_MAIN end
    if qtype == "side" then return ICON_QUEST_SIDE end
    return ICON_QUEST_DAILY
end

-- 根据目标类型获取图标
local function ObjTypeIcon(objType)
    if objType == "talk_npc" then return ICON_OBJ_TALK end
    if objType == "kill_monster" or objType == "win_battle" or objType == "catch_pet" then return ICON_OBJ_COMBAT end
    if objType == "collect_item" then return ICON_OBJ_COLLECT end
    return ICON_OBJ_COMBAT
end

-- ============================================================================
-- 辅助: 角落 L 型装饰
-- ============================================================================
local function CreateCornerDeco(top, left, right, bottom, rotH, rotV)
    return UI.Panel {
        position = "absolute",
        top = top, left = left, right = right, bottom = bottom,
        width = 28, height = 28,
        children = {
            UI.Panel {
                position = "absolute",
                top = rotV and nil or 0, bottom = rotV and 0 or nil,
                left = rotH and nil or 0, right = rotH and 0 or nil,
                width = 28, height = 2,
                backgroundColor = CORNER_DECO,
            },
            UI.Panel {
                position = "absolute",
                top = rotV and nil or 0, bottom = rotV and 0 or nil,
                left = rotH and nil or 0, right = rotH and 0 or nil,
                width = 2, height = 28,
                backgroundColor = CORNER_DECO,
            },
            UI.Panel {
                position = "absolute",
                top = rotV and nil or 0, bottom = rotV and 0 or nil,
                left = rotH and nil or 0, right = rotH and 0 or nil,
                width = 6, height = 6,
                borderRadius = 3,
                backgroundColor = CORNER_DECO,
            },
        },
    }
end

-- ============================================================================
-- 辅助: 装饰分隔线 ──◆──
-- ============================================================================
local function DecoLine()
    return UI.Panel {
        width = "100%",
        flexDirection = "row",
        alignItems = "center",
        paddingHorizontal = 20,
        marginVertical = 2,
        children = {
            UI.Panel { flex = 1, height = 1, backgroundColor = DIVIDER_COLOR },
            UI.Panel { width = 6, height = 6, borderRadius = 3, backgroundColor = {180, 150, 100, 100}, marginHorizontal = 8 },
            UI.Panel { flex = 1, height = 1, backgroundColor = DIVIDER_COLOR },
        },
    }
end

-- ============================================================================
-- 辅助: 宣纸风格胶囊按钮
-- ============================================================================
local function ParchmentBtn(text, opts)
    opts = opts or {}
    local bg = opts.bg or BTN_GOLD_BG
    local border = opts.border or BTN_GOLD_DK
    local w = opts.width or 150
    local h = opts.height or 44
    local fontSize = opts.fontSize or S.FONT_SUBTITLE
    local fontColor = opts.fontColor or PARCHMENT
    return UI.Panel {
        width = w, height = h,
        borderRadius = h / 2,
        backgroundColor = bg,
        borderWidth = 2,
        borderColor = border,
        justifyContent = "center",
        alignItems = "center",
        boxShadow = {
            { x = 0, y = 2, blur = 6, spread = 0, color = {0, 0, 0, 60} },
            { x = 0, y = 0, blur = 4, spread = 0, color = {bg[1], bg[2], bg[3], 40} },
        },
        onClick = opts.onClick,
        children = {
            UI.Label {
                text = text,
                fontSize = fontSize,
                fontColor = fontColor,
                fontWeight = "bold",
                textShadow = { offsetX = 1, offsetY = 1, blur = 2, color = {0, 0, 0, 60} },
            },
        },
    }
end

-- ============================================================================
-- 辅助: 宣纸风格标签按钮
-- ============================================================================
local function TabBtn(text, isActive, onClick)
    local bg = isActive and BTN_GOLD_BG or PARCHMENT_DK
    local border = isActive and BTN_GOLD_DK or CARD_BORDER
    local fontColor = isActive and PARCHMENT or TEXT_DARK
    return UI.Panel {
        flex = 1, height = 34,
        borderRadius = 6,
        backgroundColor = bg,
        borderWidth = 1.5,
        borderColor = border,
        justifyContent = "center",
        alignItems = "center",
        onClick = onClick,
        boxShadow = isActive and {
            { x = 0, y = 2, blur = 4, spread = 0, color = {0, 0, 0, 50} },
        } or nil,
        children = {
            UI.Label {
                text = text,
                fontSize = S.FONT_BODY - 1,
                fontColor = fontColor,
                fontWeight = isActive and "bold" or "normal",
                textShadow = isActive and { offsetX = 0, offsetY = 1, blur = 2, color = {0, 0, 0, 40} } or nil,
            },
        },
    }
end

-- ============================================================================
-- 辅助: 任务类型
-- ============================================================================
local function QuestTypeColor(qtype)
    if qtype == "main" then return {200, 160, 60, 255} end
    if qtype == "side" then return {100, 180, 120, 255} end
    return C.TEXT_SECONDARY
end

local function QuestTypeBadge(qtype)
    if qtype == "main" then return "\xe4\xb8\xbb\xe7\xba\xbf" end
    if qtype == "side" then return "\xe6\x94\xaf\xe7\xba\xbf" end
    return ""
end

local function StatusText(status)
    if status == QuestData.QuestStatus.ACTIVE then return "\xe8\xbf\x9b\xe8\xa1\x8c\xe4\xb8\xad" end
    if status == QuestData.QuestStatus.COMPLETED then return "\xe5\x8f\xaf\xe9\xa2\x86\xe5\x8f\x96" end
    return ""
end

local function StatusColor(status)
    if status == QuestData.QuestStatus.ACTIVE then return TEXT_MID end
    if status == QuestData.QuestStatus.COMPLETED then return {80, 170, 60, 255} end
    return C.TEXT_HINT
end

-- ============================================================================
-- 宣纸风格标题横幅
-- ============================================================================
local function CreateTitleBanner(title, onBack)
    return UI.Panel {
        width = "100%",
        height = 44,
        justifyContent = "center",
        alignItems = "center",
        backgroundColor = TITLE_BAR_BG,
        borderBottomWidth = 3,
        borderBottomColor = FRAME_DARK,
        borderTopWidth = 1,
        borderTopColor = FRAME_LIGHT,
        children = {
            -- 左装饰
            UI.Panel {
                position = "absolute",
                left = 50, top = 0, bottom = 0,
                flexDirection = "row", alignItems = "center", gap = 6,
                children = {
                    UI.Panel { width = 30, height = 1.5, backgroundColor = PARCHMENT_DK, borderRadius = 1 },
                    UI.Panel { width = 5, height = 5, borderRadius = 3, backgroundColor = PARCHMENT },
                },
            },
            -- 标题
            UI.Label {
                text = title,
                fontSize = S.FONT_TITLE + 2,
                fontColor = PARCHMENT,
                fontWeight = "bold",
                textShadow = { offsetX = 1, offsetY = 1, blur = 2, color = {0, 0, 0, 80} },
            },
            -- 右装饰
            UI.Panel {
                position = "absolute",
                right = 20, top = 0, bottom = 0,
                flexDirection = "row", alignItems = "center", gap = 6,
                children = {
                    UI.Panel { width = 5, height = 5, borderRadius = 3, backgroundColor = PARCHMENT },
                    UI.Panel { width = 30, height = 1.5, backgroundColor = PARCHMENT_DK, borderRadius = 1 },
                },
            },
            -- 返回按钮
            UI.Panel {
                position = "absolute",
                left = 6, top = 7,
                width = 34, height = 34,
                borderRadius = 17,
                backgroundColor = {100, 70, 35, 200},
                borderWidth = 1,
                borderColor = FRAME_LIGHT,
                justifyContent = "center",
                alignItems = "center",
                onClick = onBack,
                children = {
                    UI.Label {
                        text = "<",
                        fontSize = 22,
                        fontColor = PARCHMENT,
                        fontWeight = "bold",
                    },
                },
            },
        },
    }
end

-- ============================================================================
-- 标签栏
-- ============================================================================
local function CreateTabBar()
    return UI.Panel {
        width = "100%",
        flexDirection = "row",
        paddingHorizontal = 12,
        paddingVertical = 6,
        gap = 6,
        children = {
            TabBtn("\xe4\xbb\xbb\xe5\x8a\xa1", currentTab_ == "active", function()
                if currentTab_ ~= "active" then
                    currentTab_ = "active"
                    detailQuest_ = nil
                    QuestScene.RebuildUI()
                end
            end),
            TabBtn("\xe6\x97\xa5\xe5\xb8\xb8", currentTab_ == "daily", function()
                if currentTab_ ~= "daily" then
                    currentTab_ = "daily"
                    detailQuest_ = nil
                    QuestScene.RebuildUI()
                end
            end),
            TabBtn("\xe6\xb4\xbb\xe8\xb7\x83", currentTab_ == "score", function()
                if currentTab_ ~= "score" then
                    currentTab_ = "score"
                    detailQuest_ = nil
                    QuestScene.RebuildUI()
                end
            end),
        },
    }
end

-- ============================================================================
-- 图标槽位组件（仿参考图金色边框方形槽）
-- ============================================================================
local function IconSlot(iconPath, size, opts)
    opts = opts or {}
    local s = size or 72
    local r = opts.borderRadius or 12
    local gray = opts.gray
    return UI.Panel {
        width = s, height = s,
        borderRadius = r,
        backgroundColor = gray and {220, 210, 195, 200} or ICON_SLOT_BG,
        borderWidth = 2.5,
        borderColor = gray and {170, 160, 140, 180} or ICON_SLOT_BORDER,
        justifyContent = "center",
        alignItems = "center",
        overflow = "hidden",
        boxShadow = not gray and {
            { x = 0, y = 2, blur = 8, spread = 1, color = ICON_SLOT_SHADOW },
            { x = 0, y = 0, blur = 4, spread = 0, color = {255, 220, 140, 60} },
        } or nil,
        children = {
            -- 内边框（双层边框效果 - 加深）
            UI.Panel {
                position = "absolute",
                top = 2, left = 2, right = 2, bottom = 2,
                borderRadius = r - 3,
                borderWidth = 1.5,
                borderColor = gray and {170, 160, 145, 120} or {185, 155, 85, 160},
                pointerEvents = "none",
            },
            UI.Panel {
                width = s - 14, height = s - 14,
                backgroundImage = iconPath,
                backgroundFit = "contain",
                imageTint = gray and {140, 140, 140, 180} or nil,
            },
        },
    }
end

-- ============================================================================
-- 奖励图标行（带图标+文字）
-- ============================================================================
local function RewardRow(rewards)
    local widgets = {}
    if not rewards then return widgets end
    if rewards.exp then
        table.insert(widgets, UI.Panel {
            flexDirection = "row", alignItems = "center", gap = 4,
            children = {
                UI.Panel { width = 30, height = 30, backgroundImage = ICON_REWARD_EXP, backgroundFit = "contain" },
                UI.Label { text = "x" .. rewards.exp, fontSize = S.FONT_BODY, fontColor = {70, 150, 55, 255}, fontWeight = "bold" },
            },
        })
    end
    if rewards.silver then
        table.insert(widgets, UI.Panel {
            flexDirection = "row", alignItems = "center", gap = 4,
            children = {
                UI.Panel { width = 30, height = 30, backgroundImage = ICON_REWARD_SILVER, backgroundFit = "contain" },
                UI.Label { text = "x" .. rewards.silver, fontSize = S.FONT_BODY, fontColor = {180, 155, 60, 255}, fontWeight = "bold" },
            },
        })
    end
    if rewards.copper then
        table.insert(widgets, UI.Panel {
            flexDirection = "row", alignItems = "center", gap = 4,
            children = {
                UI.Panel { width = 30, height = 30, backgroundImage = ICON_REWARD_COPPER, backgroundFit = "contain" },
                UI.Label { text = "x" .. rewards.copper, fontSize = S.FONT_BODY, fontColor = {165, 120, 60, 255}, fontWeight = "bold" },
            },
        })
    end
    return widgets
end

-- ============================================================================
-- 任务卡片（仿参考图 - 大图标+进度条+双层边框）
-- ============================================================================
local function CreateQuestCard(quest)
    local isCompleted = quest.status == QuestData.QuestStatus.COMPLETED

    -- 计算总进度
    local totalDone, totalAll = 0, 0
    for _, obj in ipairs(quest.objectives) do
        totalDone = totalDone + math.min(obj.current, obj.target)
        totalAll = totalAll + obj.target
    end
    local progFrac = totalAll > 0 and (totalDone / totalAll) or 0

    -- 目标行
    local objChildren = {}
    for _, obj in ipairs(quest.objectives) do
        local isDone = obj.done
        table.insert(objChildren, UI.Panel {
            width = "100%",
            flexDirection = "row",
            alignItems = "center",
            gap = 8,
            paddingVertical = 3,
            children = {
                -- 目标图标（圆形槽）
                UI.Panel {
                    width = 32, height = 32,
                    borderRadius = 16,
                    backgroundColor = isDone and {220, 240, 210, 255} or ICON_SLOT_BG,
                    borderWidth = 2,
                    borderColor = isDone and {100, 180, 70, 200} or ICON_SLOT_BORDER,
                    justifyContent = "center", alignItems = "center",
                    overflow = "hidden",
                    children = {
                        UI.Panel {
                            width = 22, height = 22,
                            backgroundImage = ObjTypeIcon(obj.type),
                            backgroundFit = "contain",
                            imageTint = isDone and {80, 170, 60, 255} or nil,
                        },
                    },
                },
                UI.Label {
                    text = obj.targetName,
                    fontSize = S.FONT_BODY,
                    fontColor = isDone and {80, 160, 55, 255} or TEXT_DARK,
                    flex = 1,
                },
                UI.Label {
                    text = obj.current .. "/" .. obj.target,
                    fontSize = S.FONT_BODY,
                    fontColor = isDone and {80, 160, 55, 255} or TEXT_MID,
                    fontWeight = "bold",
                },
            },
        })
    end

    -- 操作按钮
    local actionBtn = nil
    if isCompleted then
        actionBtn = ParchmentBtn("领取奖励", {
            width = 120, height = 38,
            fontSize = S.FONT_BODY + 1,
            bg = {195, 130, 25, 255},
            border = {155, 100, 15, 255},
            onClick = function()
                ActionClient.QuestComplete(quest.id, function(ok, result)
                    if ok then
                        local msg = "任务完成"
                        if result and result.exp then msg = msg .. " 经验+" .. result.exp end
                        if result and result.silver then msg = msg .. " 银两+" .. result.silver end
                        UI.Toast.Show(msg, { variant = "success" })
                        QuestScene.RebuildUI()
                    else
                        UI.Toast.Show(result or "领取失败", { variant = "error" })
                    end
                end)
            end,
        })
    end

    local rewardWidgets = RewardRow(quest.rewards)

    return UI.Panel {
        width = "100%",
        backgroundColor = PARCHMENT,
        borderRadius = 12,
        borderWidth = 2.5,
        borderColor = isCompleted and {200, 165, 55, 230} or ICON_SLOT_BORDER,
        overflow = "hidden",
        marginBottom = 8,
        boxShadow = {
            { x = 0, y = 3, blur = 10, spread = 0, color = {100, 70, 30, 50} },
            isCompleted and { x = 0, y = 0, blur = 8, spread = 1, color = {220, 180, 60, 35} } or nil,
        },
        children = {
            -- 内边框（双层效果）
            UI.Panel {
                position = "absolute",
                top = 3, left = 3, right = 3, bottom = 3,
                borderRadius = 9,
                borderWidth = 1,
                borderColor = {185, 155, 85, 140},
                pointerEvents = "none",
            },

            -- 主内容: 大图标 + 右侧信息
            UI.Panel {
                width = "100%",
                flexDirection = "row",
                padding = 14,
                gap = 14,
                children = {
                    -- 左侧大图标槽
                    IconSlot(QuestTypeIcon(quest.type), 76),

                    -- 右侧信息
                    UI.Panel {
                        flex = 1,
                        gap = 4,
                        children = {
                            -- 任务名 + 类型标签
                            UI.Panel {
                                width = "100%",
                                flexDirection = "row",
                                alignItems = "center",
                                gap = 8,
                                children = {
                                    UI.Label {
                                        text = quest.name,
                                        fontSize = S.FONT_SUBTITLE + 1,
                                        fontColor = TEXT_DARK,
                                        fontWeight = "bold",
                                        flex = 1,
                                    },
                                    -- 状态标签
                                    isCompleted and UI.Panel {
                                        paddingHorizontal = 8, paddingVertical = 3,
                                        borderRadius = 10,
                                        backgroundColor = {80, 170, 50, 230},
                                        children = {
                                            UI.Label {
                                                text = "可领取",
                                                fontSize = 13,
                                                fontColor = {255, 255, 255, 255},
                                                fontWeight = "bold",
                                            },
                                        },
                                    } or nil,
                                },
                            },
                            -- 描述
                            quest.desc and UI.Label {
                                text = quest.desc,
                                fontSize = S.FONT_SMALL,
                                fontColor = TEXT_MID,
                                whiteSpace = "normal",
                                lineHeight = 1.4,
                                numberOfLines = 2,
                            } or nil,
                            -- 进度条
                            UI.Panel {
                                width = "100%", height = 20,
                                borderRadius = 10,
                                backgroundColor = {195, 178, 148, 230},
                                borderWidth = 1,
                                borderColor = {170, 150, 118, 200},
                                overflow = "hidden",
                                marginTop = 4,
                                children = {
                                    UI.Panel {
                                        width = math.max(progFrac * 100, 2) .. "%",
                                        height = "100%",
                                        borderRadius = 8,
                                        backgroundColor = isCompleted and {100, 185, 60, 255} or {195, 155, 70, 255},
                                    },
                                    -- 进度文字（居中叠加）
                                    UI.Panel {
                                        position = "absolute",
                                        top = 0, left = 0, right = 0, bottom = 0,
                                        justifyContent = "center", alignItems = "center",
                                        pointerEvents = "none",
                                        children = {
                                            UI.Label {
                                                text = totalDone .. "/" .. totalAll,
                                                fontSize = 13,
                                                fontColor = {80, 60, 30, 255},
                                                fontWeight = "bold",
                                            },
                                        },
                                    },
                                },
                            },
                        },
                    },
                },
            },

            -- 分隔线
            UI.Panel {
                width = "100%", height = 1,
                backgroundColor = {200, 180, 140, 120},
                marginHorizontal = 14,
            },

            -- 目标详情区
            UI.Panel {
                width = "100%",
                paddingHorizontal = 14,
                paddingVertical = 8,
                gap = 2,
                children = objChildren,
            },

            -- 底部: 奖励 + 按钮
            UI.Panel {
                width = "100%", height = 1,
                backgroundColor = {200, 180, 140, 120},
                marginHorizontal = 14,
            },
            UI.Panel {
                width = "100%",
                flexDirection = "row",
                alignItems = "center",
                paddingHorizontal = 14,
                paddingVertical = 10,
                children = {
                    UI.Panel {
                        flex = 1,
                        flexDirection = "row",
                        alignItems = "center",
                        gap = 12,
                        children = rewardWidgets,
                    },
                    actionBtn,
                },
            },
        },
    }
end

-- ============================================================================
-- 可接取任务卡片（仿参考图1 - 大图标槽 + 双层边框）
-- ============================================================================
local function CreateAvailableQuestCard(quest, qtype)
    local rewardWidgets = RewardRow(quest.rewards)

    return UI.Panel {
        width = "100%",
        backgroundColor = PARCHMENT,
        borderRadius = 12,
        borderWidth = 2.5,
        borderColor = ICON_SLOT_BORDER,
        overflow = "hidden",
        marginBottom = 8,
        boxShadow = {
            { x = 0, y = 3, blur = 10, spread = 0, color = {100, 70, 30, 50} },
        },
        children = {
            -- 内边框
            UI.Panel {
                position = "absolute",
                top = 3, left = 3, right = 3, bottom = 3,
                borderRadius = 9,
                borderWidth = 1,
                borderColor = {185, 155, 85, 140},
                pointerEvents = "none",
            },

            -- 主内容: 大图标 + 信息
            UI.Panel {
                width = "100%",
                flexDirection = "row",
                alignItems = "center",
                padding = 14,
                gap = 14,
                children = {
                    -- 大图标槽
                    IconSlot(QuestTypeIcon(qtype), 76),
                    -- 右侧信息
                    UI.Panel {
                        flex = 1,
                        gap = 4,
                        children = {
                            UI.Label {
                                text = quest.name,
                                fontSize = S.FONT_SUBTITLE + 1,
                                fontColor = TEXT_DARK,
                                fontWeight = "bold",
                            },
                            quest.desc and UI.Label {
                                text = quest.desc,
                                fontSize = S.FONT_SMALL,
                                fontColor = TEXT_MID,
                                whiteSpace = "normal",
                                lineHeight = 1.4,
                                numberOfLines = 3,
                            } or nil,
                        },
                    },
                },
            },

            -- 分隔线
            UI.Panel {
                width = "100%", height = 1,
                backgroundColor = {200, 180, 140, 120},
                marginHorizontal = 14,
            },

            -- 底部: 奖励 + 接取按钮
            UI.Panel {
                width = "100%",
                flexDirection = "row",
                alignItems = "center",
                paddingHorizontal = 14,
                paddingVertical = 10,
                children = {
                    UI.Panel {
                        flex = 1,
                        flexDirection = "row",
                        alignItems = "center",
                        gap = 12,
                        children = rewardWidgets,
                    },
                    ParchmentBtn("接取", {
                        width = 100, height = 38,
                        fontSize = S.FONT_BODY + 1,
                        bg = {100, 165, 75, 245},
                        border = {70, 135, 50, 255},
                        onClick = function()
                            ActionClient.QuestAccept(quest.id, qtype, function(ok, err)
                                if ok then
                                    UI.Toast.Show("已接取: " .. quest.name, { variant = "success" })
                                    QuestScene.RebuildUI()
                                else
                                    UI.Toast.Show(err or "接取失败", { variant = "error" })
                                end
                            end)
                        end,
                    }),
                },
            },
        },
    }
end

-- ============================================================================
-- 日常任务卡片（大图标+进度条+金色按钮 仿参考图）
-- ============================================================================
local function CreateDailyCard(daily)
    local done = daily.done
    local claimed = daily.claimed
    local progValue = daily.target > 0 and (daily.current / daily.target) or 0
    local progPct = math.floor(progValue * 100)

    -- 底部按钮区
    local btnWidget = nil
    if claimed then
        btnWidget = UI.Panel {
            width = 90, height = 34,
            borderRadius = 17,
            backgroundColor = {200, 190, 170, 180},
            borderWidth = 1.5,
            borderColor = {180, 170, 150, 160},
            justifyContent = "center",
            alignItems = "center",
            children = {
                UI.Label {
                    text = "\xe5\xb7\xb2\xe9\xa2\x86\xe5\x8f\x96",
                    fontSize = S.FONT_BODY,
                    fontColor = {160, 145, 120, 200},
                },
            },
        }
    elseif done then
        btnWidget = ParchmentBtn("\xe9\xa2\x86\xe5\x8f\x96\xe5\xa5\x96\xe5\x8a\xb1", {
            width = 100, height = 36,
            fontSize = S.FONT_BODY,
            bg = {200, 145, 30, 255},
            border = {165, 115, 20, 255},
            onClick = function()
                ActionClient.QuestClaimDailyReward(daily.id, function(ok, rewards)
                    if ok then
                        UI.Toast.Show(daily.name .. " +" .. daily.score .. "活跃", { variant = "success" })
                        QuestScene.RebuildUI()
                    else
                        UI.Toast.Show(rewards or "领取失败", { variant = "error" })
                    end
                end)
            end,
        })
    else
        btnWidget = UI.Panel {
            width = 90, height = 34,
            borderRadius = 17,
            backgroundColor = {225, 215, 195, 200},
            borderWidth = 1.5,
            borderColor = CARD_BORDER,
            justifyContent = "center",
            alignItems = "center",
            children = {
                UI.Label {
                    text = daily.current .. "/" .. daily.target,
                    fontSize = S.FONT_BODY,
                    fontColor = TEXT_DARK,
                    fontWeight = "bold",
                },
            },
        }
    end

    return UI.Panel {
        width = "100%",
        backgroundColor = claimed and {228, 218, 198, 180} or CARD_BG,
        borderRadius = 12,
        borderWidth = 2,
        borderColor = done and not claimed and {200, 165, 60, 220} or CARD_BORDER,
        marginBottom = 6,
        overflow = "hidden",
        boxShadow = (done and not claimed) and {
            { x = 0, y = 2, blur = 8, spread = 0, color = {200, 160, 50, 35} },
        } or {
            { x = 0, y = 1, blur = 4, spread = 0, color = {0, 0, 0, 20} },
        },
        children = {
            -- 内边框（双层边框效果）
            UI.Panel {
                position = "absolute",
                top = 3, left = 3, right = 3, bottom = 3,
                borderRadius = 9,
                borderWidth = 1,
                borderColor = claimed and {190, 175, 155, 100} or {185, 155, 85, 140},
                pointerEvents = "none",
            },

            -- 上部: 图标 + 任务信息 + 进度条
            UI.Panel {
                width = "100%",
                flexDirection = "row",
                alignItems = "center",
                padding = 12,
                gap = 12,
                children = {
                    -- 大图标槽位（每种日常任务独立图标）
                    IconSlot(DAILY_ICONS[daily.id] or ICON_QUEST_DAILY, 64, { gray = claimed, borderRadius = 14 }),

                    -- 右侧: 名称 + 描述 + 进度条
                    UI.Panel {
                        flex = 1,
                        gap = 4,
                        children = {
                            -- 名称行: 任务名 + 积分角标
                            UI.Panel {
                                flexDirection = "row",
                                alignItems = "center",
                                gap = 8,
                                children = {
                                    UI.Label {
                                        text = daily.name,
                                        fontSize = S.FONT_SUBTITLE,
                                        fontColor = claimed and TEXT_MID or TEXT_DARK,
                                        fontWeight = "bold",
                                        flex = 1,
                                    },
                                    -- 积分角标
                                    UI.Panel {
                                        paddingHorizontal = 8, paddingVertical = 2,
                                        borderRadius = 10,
                                        backgroundColor = claimed and {180, 170, 150, 180} or {190, 145, 40, 240},
                                        borderWidth = 1,
                                        borderColor = claimed and {160, 150, 130, 160} or {220, 175, 60, 255},
                                        children = {
                                            UI.Label {
                                                text = "+" .. daily.score .. "\xe6\xb4\xbb\xe8\xb7\x83",
                                                fontSize = S.FONT_TINY,
                                                fontColor = {255, 255, 255, 255},
                                                fontWeight = "bold",
                                            },
                                        },
                                    },
                                },
                            },
                            -- 描述
                            UI.Label {
                                text = daily.desc,
                                fontSize = S.FONT_SMALL,
                                fontColor = TEXT_MID,
                                numberOfLines = 2,
                            },
                            -- 进度条（带文字叠加）
                            not claimed and UI.Panel {
                                width = "100%", height = 20,
                                borderRadius = 10,
                                backgroundColor = {195, 178, 148, 230},
                                borderWidth = 1,
                                borderColor = {170, 150, 118, 200},
                                marginTop = 2,
                                overflow = "hidden",
                                children = {
                                    -- 填充条
                                    UI.Panel {
                                        width = math.max(progPct, 2) .. "%",
                                        height = "100%",
                                        borderRadius = 8,
                                        backgroundColor = done and {100, 180, 70, 255} or {195, 155, 70, 255},
                                        boxShadow = {
                                            { x = 0, y = 0, blur = 4, spread = 0, color = done and {100, 180, 70, 40} or {195, 155, 70, 30} },
                                        },
                                    },
                                    -- 进度文字
                                    UI.Panel {
                                        position = "absolute",
                                        top = 0, left = 0, right = 0, bottom = 0,
                                        justifyContent = "center",
                                        alignItems = "center",
                                        children = {
                                            UI.Label {
                                                text = daily.current .. "/" .. daily.target,
                                                fontSize = 13,
                                                fontColor = {80, 60, 30, 255},
                                                fontWeight = "bold",
                                            },
                                        },
                                    },
                                },
                            } or nil,
                        },
                    },
                },
            },

            -- 分隔线
            UI.Panel {
                width = "100%", height = 1,
                backgroundColor = {200, 180, 140, 100},
                marginHorizontal = 14,
            },

            -- 底部: 奖励图标 + 按钮
            UI.Panel {
                width = "100%",
                flexDirection = "row",
                alignItems = "center",
                paddingHorizontal = 14,
                paddingVertical = 8,
                children = {
                    -- 奖励信息
                    UI.Panel {
                        flex = 1,
                        flexDirection = "row",
                        alignItems = "center",
                        gap = 10,
                        children = RewardRow(daily.rewards),
                    },
                    btnWidget,
                },
            },
        },
    }
end

-- ============================================================================
-- 活跃奖励卡片（大图标+奖励图标行+双层边框 仿参考图）
-- ============================================================================
local function CreateScoreRewardCard(item, currentScore)
    local reached = item.reached
    local claimed = item.claimed
    local canClaim = reached and not claimed
    local scoreProg = item.score > 0 and math.min(currentScore / item.score, 1.0) or 0
    local scorePct = math.floor(scoreProg * 100)

    -- 奖励图标组
    local rewardWidgets = RewardRow(item.rewards)

    -- 按钮区
    local btnWidget = nil
    if claimed then
        btnWidget = UI.Panel {
            width = 90, height = 34,
            borderRadius = 17,
            backgroundColor = {200, 190, 170, 180},
            borderWidth = 1.5,
            borderColor = {180, 170, 150, 160},
            justifyContent = "center",
            alignItems = "center",
            children = {
                UI.Label {
                    text = "\xe5\xb7\xb2\xe9\xa2\x86\xe5\x8f\x96",
                    fontSize = S.FONT_BODY,
                    fontColor = {160, 145, 120, 200},
                },
            },
        }
    elseif canClaim then
        btnWidget = ParchmentBtn("\xe9\xa2\x86\xe5\x8f\x96\xe5\xa5\x96\xe5\x8a\xb1", {
            width = 100, height = 36,
            fontSize = S.FONT_BODY,
            bg = {200, 145, 30, 255},
            border = {165, 115, 20, 255},
            onClick = function()
                ActionClient.QuestClaimScoreReward(item.score, function(ok, rewards)
                    if ok then
                        UI.Toast.Show(item.name .. " 奖励已领取", { variant = "success" })
                        QuestScene.RebuildUI()
                    else
                        UI.Toast.Show(rewards or "领取失败", { variant = "error" })
                    end
                end)
            end,
        })
    else
        btnWidget = UI.Panel {
            width = 90, height = 34,
            borderRadius = 17,
            backgroundColor = {225, 215, 195, 200},
            borderWidth = 1.5,
            borderColor = CARD_BORDER,
            justifyContent = "center",
            alignItems = "center",
            children = {
                UI.Label {
                    text = currentScore .. "/" .. item.score,
                    fontSize = S.FONT_BODY,
                    fontColor = TEXT_DARK,
                    fontWeight = "bold",
                },
            },
        }
    end

    -- 根据活跃分数选对应等级图标（铜→银→金→紫金）
    local slotIcon = SCORE_ICONS[item.score] or ICON_REWARD_COIN

    return UI.Panel {
        width = "100%",
        backgroundColor = canClaim and {242, 235, 215, 255} or CARD_BG,
        borderRadius = 12,
        borderWidth = 2,
        borderColor = canClaim and {205, 170, 60, 230} or CARD_BORDER,
        marginBottom = 6,
        overflow = "hidden",
        boxShadow = canClaim and {
            { x = 0, y = 2, blur = 10, spread = 0, color = {200, 160, 50, 40} },
        } or {
            { x = 0, y = 1, blur = 4, spread = 0, color = {0, 0, 0, 20} },
        },
        children = {
            -- 内边框（双层边框效果）
            UI.Panel {
                position = "absolute",
                top = 3, left = 3, right = 3, bottom = 3,
                borderRadius = 9,
                borderWidth = 1,
                borderColor = canClaim and {195, 160, 70, 160} or {185, 155, 85, 120},
                pointerEvents = "none",
            },

            -- 上部: 图标 + 任务信息 + 进度条
            UI.Panel {
                width = "100%",
                flexDirection = "row",
                alignItems = "center",
                padding = 12,
                gap = 12,
                children = {
                    -- 大图标槽位（带分数角标）
                    UI.Panel {
                        children = {
                            IconSlot(slotIcon, 64, { gray = claimed, borderRadius = 14 }),
                            -- 分数角标
                            UI.Panel {
                                position = "absolute",
                                right = -8, bottom = -4,
                                paddingHorizontal = 6, paddingVertical = 2,
                                borderRadius = 10,
                                backgroundColor = reached and {185, 145, 55, 245} or {170, 160, 140, 220},
                                borderWidth = 1,
                                borderColor = reached and {220, 180, 70, 255} or {150, 140, 120, 200},
                                children = {
                                    UI.Label {
                                        text = tostring(item.score),
                                        fontSize = S.FONT_TINY,
                                        fontColor = {255, 255, 255, 255},
                                        fontWeight = "bold",
                                    },
                                },
                            },
                        },
                    },

                    -- 右侧: 名称 + 进度条
                    UI.Panel {
                        flex = 1,
                        gap = 4,
                        children = {
                            UI.Label {
                                text = item.name,
                                fontSize = S.FONT_SUBTITLE,
                                fontColor = claimed and TEXT_MID or TEXT_DARK,
                                fontWeight = "bold",
                            },
                            -- 进度条（带文字叠加）
                            UI.Panel {
                                width = "100%", height = 20,
                                borderRadius = 10,
                                backgroundColor = {195, 178, 148, 230},
                                borderWidth = 1,
                                borderColor = {170, 150, 118, 200},
                                marginTop = 2,
                                overflow = "hidden",
                                children = {
                                    -- 填充条
                                    UI.Panel {
                                        width = math.max(scorePct, 2) .. "%",
                                        height = "100%",
                                        borderRadius = 8,
                                        backgroundColor = claimed and {170, 160, 140, 200} or (reached and {100, 180, 70, 255} or {195, 155, 70, 255}),
                                        boxShadow = not claimed and {
                                            { x = 0, y = 0, blur = 4, spread = 0, color = reached and {100, 180, 70, 40} or {195, 155, 70, 30} },
                                        } or nil,
                                    },
                                    -- 进度文字
                                    UI.Panel {
                                        position = "absolute",
                                        top = 0, left = 0, right = 0, bottom = 0,
                                        justifyContent = "center",
                                        alignItems = "center",
                                        children = {
                                            UI.Label {
                                                text = math.min(currentScore, item.score) .. "/" .. item.score,
                                                fontSize = 13,
                                                fontColor = {80, 60, 30, 255},
                                                fontWeight = "bold",
                                            },
                                        },
                                    },
                                },
                            },
                        },
                    },
                },
            },

            -- 分隔线
            UI.Panel {
                width = "100%", height = 1,
                backgroundColor = {200, 180, 140, 100},
                marginHorizontal = 14,
            },

            -- 底部: 奖励图标 + 按钮
            UI.Panel {
                width = "100%",
                flexDirection = "row",
                alignItems = "center",
                paddingHorizontal = 14,
                paddingVertical = 8,
                children = {
                    -- 奖励图标行
                    UI.Panel {
                        flex = 1,
                        flexDirection = "row",
                        alignItems = "center",
                        gap = 10,
                        children = rewardWidgets,
                    },
                    btnWidget,
                },
            },
        },
    }
end

-- ============================================================================
-- 构建: 主线/支线标签
-- ============================================================================
local function BuildActiveTab()
    local activeQuests = QuestManager.GetActiveQuests()
    local mainAvail, sideAvail = QuestManager.GetAvailableQuests()

    local children = {}

    -- 主线进度横条
    local mainProgress = QuestManager.GetMainQuestProgress()
    table.insert(children, UI.Panel {
        width = "100%",
        padding = 12,
        backgroundColor = ROW_BG,
        borderRadius = 8,
        borderWidth = 1,
        borderColor = CARD_BORDER,
        flexDirection = "row",
        alignItems = "center",
        children = {
            UI.Label {
                text = "\xe4\xb8\xbb\xe7\xba\xbf\xe8\xbf\x9b\xe5\xba\xa6: ",
                fontSize = S.FONT_BODY,
                fontColor = TEXT_LABEL,
                fontWeight = "bold",
            },
            UI.Label {
                text = mainProgress,
                fontSize = S.FONT_BODY,
                fontColor = TEXT_DARK,
                fontWeight = "bold",
                flex = 1,
            },
            UI.Label {
                text = "\xe5\xb7\xb2\xe5\xae\x8c\xe6\x88\x90 " .. QuestManager.GetCompletedCount() .. " \xe4\xb8\xaa",
                fontSize = S.FONT_TINY,
                fontColor = TEXT_MID,
            },
        },
    })

    -- 装饰分隔
    table.insert(children, DecoLine())

    -- 活跃任务
    if #activeQuests > 0 then
        table.insert(children, UI.Panel {
            width = "100%",
            flexDirection = "row",
            alignItems = "center",
            paddingHorizontal = 4,
            marginBottom = 4,
            children = {
                UI.Panel { width = 4, height = 18, borderRadius = 2, backgroundColor = BTN_GOLD_BG },
                UI.Label {
                    text = " \xe5\xbd\x93\xe5\x89\x8d\xe4\xbb\xbb\xe5\x8a\xa1",
                    fontSize = S.FONT_BODY,
                    fontColor = TEXT_DARK,
                    fontWeight = "bold",
                },
            },
        })
        for _, q in ipairs(activeQuests) do
            table.insert(children, CreateQuestCard(q))
        end
    end

    -- 可接取主线
    if #mainAvail > 0 then
        table.insert(children, DecoLine())
        table.insert(children, UI.Panel {
            width = "100%",
            flexDirection = "row",
            alignItems = "center",
            paddingHorizontal = 4,
            marginBottom = 4,
            children = {
                UI.Panel { width = 4, height = 18, borderRadius = 2, backgroundColor = {200, 160, 60, 255} },
                UI.Label {
                    text = " \xe5\x8f\xaf\xe6\x8e\xa5\xe5\x8f\x96\xe4\xb8\xbb\xe7\xba\xbf",
                    fontSize = S.FONT_BODY,
                    fontColor = TEXT_DARK,
                    fontWeight = "bold",
                },
            },
        })
        for _, q in ipairs(mainAvail) do
            table.insert(children, CreateAvailableQuestCard(q, "main"))
        end
    end

    -- 可接取支线
    if #sideAvail > 0 then
        table.insert(children, DecoLine())
        table.insert(children, UI.Panel {
            width = "100%",
            flexDirection = "row",
            alignItems = "center",
            paddingHorizontal = 4,
            marginBottom = 4,
            children = {
                UI.Panel { width = 4, height = 18, borderRadius = 2, backgroundColor = {100, 180, 120, 255} },
                UI.Label {
                    text = " \xe5\x8f\xaf\xe6\x8e\xa5\xe5\x8f\x96\xe6\x94\xaf\xe7\xba\xbf",
                    fontSize = S.FONT_BODY,
                    fontColor = TEXT_DARK,
                    fontWeight = "bold",
                },
            },
        })
        for _, q in ipairs(sideAvail) do
            table.insert(children, CreateAvailableQuestCard(q, "side"))
        end
    end

    -- 空状态
    if #activeQuests == 0 and #mainAvail == 0 and #sideAvail == 0 then
        table.insert(children, UI.Panel {
            width = "100%", height = 120,
            justifyContent = "center",
            alignItems = "center",
            children = {
                UI.Label {
                    text = "\xe6\x9a\x82\xe6\x97\xa0\xe5\x8f\xaf\xe7\x94\xa8\xe4\xbb\xbb\xe5\x8a\xa1",
                    fontSize = S.FONT_BODY,
                    fontColor = TEXT_MID,
                },
            },
        })
    end

    return UI.Panel {
        width = "100%",
        gap = 6,
        children = children,
    }
end

-- ============================================================================
-- 构建: 日常标签
-- ============================================================================
local function BuildDailyTab()
    local dailyList, dailyScore = QuestManager.GetDailyQuestStatus()
    local maxScore = 100

    local progValue = dailyScore / maxScore

    local children = {
        -- 活跃度总览
        UI.Panel {
            width = "100%",
            padding = 14,
            backgroundColor = ROW_BG,
            borderRadius = 8,
            borderWidth = 1,
            borderColor = CARD_BORDER,
            gap = 8,
            children = {
                UI.Panel {
                    width = "100%",
                    flexDirection = "row",
                    alignItems = "center",
                    children = {
                        UI.Label {
                            text = "\xe4\xbb\x8a\xe6\x97\xa5\xe6\xb4\xbb\xe8\xb7\x83\xe5\xba\xa6",
                            fontSize = S.FONT_BODY,
                            fontColor = TEXT_DARK,
                            fontWeight = "bold",
                            flex = 1,
                        },
                        UI.Label {
                            text = dailyScore .. "/" .. maxScore,
                            fontSize = S.FONT_BODY,
                            fontColor = TEXT_DARK,
                            fontWeight = "bold",
                        },
                    },
                },
                -- 进度条
                UI.Panel {
                    width = "100%", height = 14,
                    borderRadius = 7,
                    backgroundColor = {200, 185, 160, 200},
                    borderWidth = 1,
                    borderColor = DIVIDER_COLOR,
                    overflow = "hidden",
                    children = {
                        UI.Panel {
                            width = math.max(progValue * 100, 0) .. "%",
                            height = "100%",
                            borderRadius = 7,
                            backgroundColor = BTN_GOLD_BG,
                        },
                    },
                },
            },
        },

        DecoLine(),
    }

    -- 日常任务列表
    for _, daily in ipairs(dailyList) do
        table.insert(children, CreateDailyCard(daily))
    end

    return UI.Panel {
        width = "100%",
        gap = 6,
        children = children,
    }
end

-- ============================================================================
-- 构建: 活跃标签
-- ============================================================================
local function BuildScoreTab()
    local scoreList, currentScore = QuestManager.GetDailyScoreStatus()

    local children = {
        -- 当前分数
        UI.Panel {
            width = "100%",
            padding = 20,
            backgroundColor = ROW_BG,
            borderRadius = 8,
            borderWidth = 1,
            borderColor = CARD_BORDER,
            alignItems = "center",
            gap = 6,
            children = {
                UI.Label {
                    text = "\xe4\xbb\x8a\xe6\x97\xa5\xe6\xb4\xbb\xe8\xb7\x83\xe5\xba\xa6",
                    fontSize = S.FONT_BODY,
                    fontColor = TEXT_LABEL,
                },
                UI.Label {
                    text = tostring(currentScore),
                    fontSize = 36,
                    fontColor = TEXT_DARK,
                    fontWeight = "bold",
                },
                UI.Label {
                    text = "\xe5\xae\x8c\xe6\x88\x90\xe6\x97\xa5\xe5\xb8\xb8\xe4\xbb\xbb\xe5\x8a\xa1\xe8\x8e\xb7\xe5\x8f\x96\xe6\xb4\xbb\xe8\xb7\x83\xe5\xba\xa6\xef\xbc\x8c\xe8\xa7\xa3\xe9\x94\x81\xe4\xb8\xb0\xe5\x8e\x9a\xe5\xa5\x96\xe5\x8a\xb1",
                    fontSize = S.FONT_TINY,
                    fontColor = TEXT_MID,
                    textAlign = "center",
                },
            },
        },

        DecoLine(),

        -- 标题
        UI.Panel {
            width = "100%",
            flexDirection = "row",
            alignItems = "center",
            paddingHorizontal = 4,
            marginBottom = 4,
            children = {
                UI.Panel { width = 4, height = 18, borderRadius = 2, backgroundColor = BTN_GOLD_BG },
                UI.Label {
                    text = " \xe6\xb4\xbb\xe8\xb7\x83\xe5\xa5\x96\xe5\x8a\xb1",
                    fontSize = S.FONT_BODY,
                    fontColor = TEXT_DARK,
                    fontWeight = "bold",
                },
            },
        },
    }

    for _, item in ipairs(scoreList) do
        table.insert(children, CreateScoreRewardCard(item, currentScore))
    end

    return UI.Panel {
        width = "100%",
        gap = 6,
        children = children,
    }
end

-- ============================================================================
-- 构建/重建 UI
-- ============================================================================
function QuestScene.RebuildUI()
    local contentWidget = nil
    if currentTab_ == "active" then
        contentWidget = BuildActiveTab()
    elseif currentTab_ == "daily" then
        contentWidget = BuildDailyTab()
    elseif currentTab_ == "score" then
        contentWidget = BuildScoreTab()
    end

    root_ = UI.Panel {
        width = "100%", height = "100%",
        backgroundColor = PARCHMENT,
        children = {
            -- 宣纸底
            UI.Panel {
                position = "absolute",
                top = 0, left = 0, right = 0, bottom = 0,
                backgroundColor = {240, 228, 205, 255},
                pointerEvents = "none",
            },

            -- 四角装饰
            CreateCornerDeco(12, 12, nil, nil, false, false),
            CreateCornerDeco(12, nil, 12, nil, true, false),
            CreateCornerDeco(nil, 12, nil, 12, false, true),
            CreateCornerDeco(nil, nil, 12, 12, true, true),

            -- 内框
            UI.Panel {
                position = "absolute",
                top = 20, left = 20, right = 20, bottom = 20,
                borderWidth = 2,
                borderColor = FRAME_BROWN,
                borderRadius = 4,
                pointerEvents = "none",
                children = {
                    UI.Panel {
                        position = "absolute",
                        top = 4, left = 4, right = 4, bottom = 4,
                        borderWidth = 1,
                        borderColor = DIVIDER_COLOR,
                        borderRadius = 2,
                        pointerEvents = "none",
                    },
                },
            },

            UI.SafeAreaView {
                width = "100%", height = "100%",
                flexDirection = "column",
                children = {
                    -- 标题横幅
                    CreateTitleBanner("\xe4\xbb\xbb\xe5\x8a\xa1", function()
                        GameState.ChangeState("MAIN_SCENE")
                    end),

                    -- 标签栏
                    CreateTabBar(),

                    -- 内容滚动区
                    UI.ScrollView {
                        width = "100%",
                        flex = 1, flexBasis = 0,
                        scrollDirection = "vertical",
                        paddingHorizontal = 12,
                        paddingTop = 2,
                        paddingBottom = 24,
                        children = { contentWidget },
                    },
                },
            },
        },
    }

    UI.SetRoot(root_, true)
end

-- ============================================================================
-- 生命周期
-- ============================================================================
function QuestScene.OnEnter()
    print("[QuestScene] Enter")
    currentTab_ = "active"
    detailQuest_ = nil

    ActionClient.QuestDailyLogin(function() end)
    QuestScene.RebuildUI()
end

function QuestScene.OnExit()
    print("[QuestScene] Exit")
    root_ = nil
end

function QuestScene.OnUpdate(dt)
end

return QuestScene

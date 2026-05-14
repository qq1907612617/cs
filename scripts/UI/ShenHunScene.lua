-- ============================================================================
-- ShenHunScene.lua - 神魂系统UI（地府角色成长线）
-- 竖屏适配 + 问道端游UI风格
-- 对接 ShenHunManager：突破/魂窍/引魂/太阴之气
-- ============================================================================
local UI = require("urhox-libs/UI")
local GameState = require "Core.GameState"
local PlayerData = require "Core.PlayerData"
local ShenHunManager = require "Systems.ShenHunManager"
local ActionClient = require("network.ActionClient")

local ShenHunScene = {}
local root_ = nil
local activeTab_ = "break" -- "break" | "slot" | "summon" | "bag"
local selectedPlan_ = 1
local selectedSlotForInject_ = nil
local selectedBagTaiyinUid_ = nil

-- ==============================
-- 地府幽冥配色
-- ==============================
local PANEL_BG        = {28, 22, 40, 255}
local PANEL_BORDER    = {80, 55, 120, 255}
local TITLE_BG        = {42, 30, 65, 255}
local TITLE_BORDER    = {90, 65, 140, 255}
local TITLE_TEXT      = {220, 200, 255, 255}
local CONTENT_BG      = {38, 30, 52, 255}
local CONTENT_BORDER  = {100, 75, 150, 255}
local TEXT_DARK       = {200, 185, 220, 255}
local TEXT_BROWN      = {168, 148, 195, 255}
local TEXT_LIGHT      = {230, 220, 245, 255}
local TEXT_GOLD       = {235, 195, 100, 255}
local TEXT_MUTED      = {120, 105, 150, 255}
local TAB_INACTIVE_BG = {55, 42, 80, 255}
local TAB_INACTIVE_BORDER = {80, 60, 120, 255}
local TAB_ACTIVE_BG   = {90, 65, 140, 255}
local TAB_TEXT_ACTIVE = {220, 200, 255, 255}
local BTN_GOLD_BG     = {180, 148, 55, 255}
local BTN_GOLD_BORDER = {150, 120, 35, 255}
local BTN_PURPLE_BG   = {130, 80, 185, 255}
local BTN_PURPLE_BORDER = {100, 55, 155, 255}
local BTN_BROWN_BG    = {80, 55, 105, 255}
local BTN_BROWN_BORDER= {60, 35, 85, 255}
local BTN_TEXT        = {230, 210, 240, 255}
local CARD_BG         = {48, 38, 65, 230}
local CARD_BORDER     = {110, 85, 160, 180}
local CARD_SEL_BG     = {70, 55, 95, 255}
local CARD_SEL_BORDER = {140, 105, 200, 255}
local DETAIL_BG       = {42, 32, 60, 240}
local RED_TEXT        = {220, 80, 80, 255}
local GREEN_TEXT      = {80, 200, 120, 255}
local BLUE_GRADE      = {80, 150, 220, 255}
local PINK_GRADE      = {220, 120, 180, 255}
local GOLD_GRADE      = {235, 195, 100, 255}
local LOCK_BG         = {55, 45, 70, 255}
local LOCK_BORDER     = {80, 65, 100, 255}
local STAR_GOLD       = {235, 195, 100, 255}
local PROGRESS_BG     = {35, 28, 50, 255}
local PROGRESS_FILL   = {140, 95, 200, 255}
local SLOT_EMPTY_BG   = {40, 32, 58, 255}
local SLOT_EMPTY_BORDER = {75, 55, 110, 255}
local SLOT_FILLED_BG  = {55, 42, 80, 255}
local SLOT_FILLED_BORDER = {130, 80, 185, 255}

local FONT_TITLE     = 19
local FONT_SUBTITLE  = 15
local FONT_SECTION   = 14
local FONT_BODY      = 13
local FONT_BTN       = 14
local FONT_SMALL     = 11
local FONT_TINY      = 10
local FONT_ICON_TXT  = 18

-- ==============================
-- Helper 函数
-- ==============================
local function Toast(m, v)
    if UI.Toast and UI.Toast.Show then UI.Toast.Show(m, { variant = v or "info" })
    elseif UI.ShowToast then UI.ShowToast(m, v or "info")
    else print("[ShenHunScene] " .. tostring(m)) end
end

local function DestroyRoot()
    if root_ and root_.Destroy then root_:Destroy() end
    root_ = nil
end

local function Button(label, bg, bd, cb, fontColor, opts)
    opts = opts or {}
    return UI.Panel {
        flex = opts.flex or 1,
        height = opts.height or 40,
        minHeight = 36,
        justifyContent = "center",
        alignItems = "center",
        backgroundColor = bg,
        borderRadius = 7,
        borderWidth = 1.5,
        borderColor = bd,
        opacity = opts.disabled and 0.5 or 1,
        onClick = (opts.disabled and nil) or cb,
        children = {
            UI.Label {
                text = label,
                fontSize = opts.fontSize or FONT_BTN,
                fontColor = fontColor or TEXT_LIGHT,
                fontWeight = "bold",
                textAlign = "center",
                maxLines = 1,
            }
        }
    }
end

local function Num(n)
    n = tonumber(n) or 0
    if n >= 10000 then return string.format("%.1f万", n / 10000) end
    return tostring(math.floor(n))
end

local function GradeColor(grade)
    if grade == 1 then return GOLD_GRADE
    elseif grade == 2 then return PINK_GRADE
    elseif grade == 3 then return BLUE_GRADE
    end
    return TEXT_MUTED
end

local function GradeName(grade)
    if grade == 1 then return "一等"
    elseif grade == 2 then return "二等"
    elseif grade == 3 then return "三等"
    end
    return "未知"
end

local function SafeGetData()
    local p = PlayerData.GetPlayer()
    if not p then return nil end
    return p.shenhunData
end

local function SafeGetViewData()
    return ShenHunManager.GetViewData(PlayerData.GetPlayer() and PlayerData.GetPlayer().role_id)
end

-- ==============================
-- 顶部栏
-- ==============================
local function Header()
    return UI.Panel {
        width = "100%", height = 48,
        flexDirection = "row",
        justifyContent = "center",
        alignItems = "center",
        backgroundColor = TITLE_BG,
        borderBottomWidth = 2,
        borderColor = TITLE_BORDER,
        children = {
            UI.Panel {
                position = "absolute", left = 8, top = 6,
                width = 36, height = 36,
                borderRadius = 18,
                backgroundColor = TAB_INACTIVE_BG,
                borderWidth = 1.5,
                borderColor = TAB_INACTIVE_BORDER,
                justifyContent = "center",
                alignItems = "center",
                onClick = function()
                    if GameState then GameState.ChangeState("MAIN_SCENE") end
                end,
                children = {
                    UI.Label { text = "←", fontSize = 18, fontColor = TAB_TEXT_ACTIVE, fontWeight = "bold" }
                }
            },
            UI.Label { text = "神魂·地府", fontSize = FONT_TITLE, fontColor = TITLE_TEXT, fontWeight = "bold" }
        }
    }
end

-- ==============================
-- Tab 切换
-- ==============================
local function TabBar()
    local tabs = {
        { key = "break",  label = "突破" },
        { key = "slot",   label = "魂窍" },
        { key = "summon", label = "引魂" },
        { key = "bag",    label = "太阴" },
    }
    local nodes = {}
    for _, t in ipairs(tabs) do
        local active = activeTab_ == t.key
        table.insert(nodes, UI.Panel {
            flex = 1, height = 42,
            justifyContent = "center",
            alignItems = "center",
            backgroundColor = active and TAB_ACTIVE_BG or TAB_INACTIVE_BG,
            borderBottomWidth = active and 2.5 or 1,
            borderColor = active and TEXT_GOLD or TAB_INACTIVE_BORDER,
            onClick = function()
                activeTab_ = t.key
                ShenHunScene.RebuildUI()
            end,
            children = {
                UI.Label {
                    text = t.label,
                    fontSize = FONT_SECTION,
                    fontColor = active and TEXT_GOLD or TEXT_MUTED,
                    fontWeight = active and "bold" or "normal",
                }
            }
        })
    end
    return UI.Panel {
        width = "100%", height = 42,
        flexDirection = "row",
        children = nodes
    }
end

-- ==============================
-- Tab 1: 神魂突破
-- ==============================
local function BreakTab()
    local d = SafeGetData()
    if not d then
        return UI.Panel { width = "100%", padding = 20, children = {
            UI.Label { text = "神魂系统未开放", fontSize = FONT_BODY, fontColor = TEXT_MUTED, textAlign = "center" }
        } }
    end

    if not d.open then
        return UI.Panel { width = "100%", padding = 20, children = {
            UI.Label { text = "请完成地府主线任务以开放神魂", fontSize = FONT_BODY, fontColor = TEXT_MUTED, textAlign = "center" }
        } }
    end

    local stage = d.stage or 1
    local level = d.level or 0
    local maxed = d.maxed or false
    local stageCfg = ShenHunManager.STAGE_CFG[stage]
    local stageName = (stageCfg and stageCfg.name) or tostring(stage) .. "阶"
    local progress = level / ShenHunManager.CONST.STAGE_LEVEL_COUNT
    local canBreak, breakMsg = ShenHunManager.CanBreak(PlayerData.GetPlayer() and PlayerData.GetPlayer().role_id)

    return UI.ScrollView {
        flex = 1, flexBasis = 0, width = "100%",
        scrollDirection = "vertical",
        children = {
            UI.Panel {
                width = "100%", padding = 16, gap = 12,
                children = {
                    -- 当前阶位信息
                    UI.Panel {
                        width = "100%", padding = 16,
                        backgroundColor = CARD_BG,
                        borderRadius = 10,
                        borderWidth = 1.5,
                        borderColor = CARD_BORDER,
                        gap = 8,
                        children = {
                            UI.Label {
                                text = maxed and "神魂已满级 · 圆满" or stageName,
                                fontSize = FONT_SECTION,
                                fontColor = maxed and TEXT_GOLD or TITLE_TEXT,
                                fontWeight = "bold",
                                textAlign = "center",
                            },
                            UI.Label {
                                text = maxed and "阴德商店已开放" or ("第 " .. tostring(level) .. " / " .. tostring(ShenHunManager.CONST.STAGE_LEVEL_COUNT) .. " 层"),
                                fontSize = FONT_BODY,
                                fontColor = maxed and GREEN_TEXT or TEXT_BROWN,
                                textAlign = "center",
                            },
                        }
                    },
                    -- 进度条
                    UI.Panel {
                        width = "100%", height = 16,
                        backgroundColor = PROGRESS_BG,
                        borderRadius = 8,
                        borderWidth = 1,
                        borderColor = CARD_BORDER,
                        children = {
                            UI.Panel {
                                width = maxed and "100%" or (tostring(math.floor(progress * 100)) .. "%"),
                                height = "100%",
                                backgroundColor = maxed and GOLD_GRADE or PROGRESS_FILL,
                                borderRadius = 8,
                            }
                        }
                    },
                    -- 属性预览
                    UI.Panel {
                        width = "100%", padding = 12,
                        backgroundColor = DETAIL_BG,
                        borderRadius = 8,
                        borderWidth = 1,
                        borderColor = CONTENT_BORDER,
                        children = {
                            UI.Label {
                                text = "神魂属性（仅地府生效）",
                                fontSize = FONT_SMALL,
                                fontColor = TEXT_GOLD,
                                fontWeight = "bold",
                            },
                        }
                    },
                    -- 阶位与魂器联动信息
                    UI.Panel {
                        width = "100%", padding = 12,
                        backgroundColor = DETAIL_BG,
                        borderRadius = 8,
                        borderWidth = 1,
                        borderColor = CONTENT_BORDER,
                        gap = 4,
                        children = {
                            UI.Label {
                                text = "魂器属性解锁: " .. tostring(ShenHunManager.GetSoulItemValidAttrCount(PlayerData.GetPlayer() and PlayerData.GetPlayer().role_id)) .. " 条",
                                fontSize = FONT_SMALL,
                                fontColor = TEXT_BROWN,
                            },
                            UI.Label {
                                text = "魂器技能上限: " .. tostring(ShenHunManager.GetSoulItemSkillLevelLimit(PlayerData.GetPlayer() and PlayerData.GetPlayer().role_id)) .. " 级",
                                fontSize = FONT_SMALL,
                                fontColor = TEXT_BROWN,
                            },
                        }
                    },
                    -- 突破按钮
                    Button(
                        maxed and "神魂圆满" or (canBreak and "突 破" or breakMsg or "不可突破"),
                        maxed and BTN_BROWN_BG or (canBreak and BTN_GOLD_BG or LOCK_BG),
                        maxed and BTN_BROWN_BORDER or (canBreak and BTN_GOLD_BORDER or LOCK_BORDER),
                        function()
                            if maxed then
                                Toast("神魂已满级", "info")
                                return
                            end
                            ActionClient.Request("shenhun_break", {}, function(ok, msg)
                                Toast(msg or (ok and "突破成功" or "突破失败"), ok and "success" or "error")
                                if ok then ShenHunScene.RebuildUI() end
                            end)
                        end,
                        maxed and TEXT_MUTED or (canBreak and BTN_TEXT or TEXT_MUTED),
                        { disabled = (maxed or not canBreak), height = 48 }
                    ),
                }
            }
        }
    }
end

-- ==============================
-- Tab 2: 魂窍方案
-- ==============================
local function SlotTab()
    local d = SafeGetData()
    if not d or not d.open then
        return UI.Panel { width = "100%", padding = 20, children = {
            UI.Label { text = "神魂未开放", fontSize = FONT_BODY, fontColor = TEXT_MUTED, textAlign = "center" }
        } }
    end

    local activePlan = d.active_plan_index or 1
    local bag = d.taiyin_bag or {}

    -- 方案选择按钮
    local planTabs = {}
    for pi = 1, ShenHunManager.CONST.PLAN_COUNT do
        local isActive = selectedPlan_ == pi
        table.insert(planTabs, UI.Panel {
            flex = 1, height = 38,
            justifyContent = "center",
            alignItems = "center",
            backgroundColor = isActive and TAB_ACTIVE_BG or TAB_INACTIVE_BG,
            borderWidth = 1,
            borderColor = isActive and TEXT_GOLD or TAB_INACTIVE_BORDER,
            onClick = function()
                selectedPlan_ = pi
                ShenHunScene.RebuildUI()
            end,
            children = {
                UI.Label {
                    text = "方案 " .. tostring(pi) .. (pi == activePlan and " ✓" or ""),
                    fontSize = FONT_BODY,
                    fontColor = isActive and TEXT_GOLD or TEXT_MUTED,
                    fontWeight = isActive and "bold" or "normal",
                }
            }
        })
    end

    -- 魂窍列表
    local slotNodes = {}
    local plan = d.plans and d.plans[selectedPlan_]
    for slotId = 1, ShenHunManager.CONST.SLOT_COUNT do
        local slotCfg = ShenHunManager.SLOT_CFG[slotId]
        if not slotCfg then slotCfg = { name = "未知魂窍", unlock_stage = 99 } end
        local unlocked = ShenHunManager.IsSlotUnlocked(PlayerData.GetPlayer() and PlayerData.GetPlayer().role_id, slotId)
        local slotData = plan and plan.slots and plan.slots[slotId]
        local taiyinUid = slotData and slotData.taiyin_uid or 0
        local taiyin = (taiyinUid > 0) and bag[taiyinUid] or nil
        local isSelected = selectedSlotForInject_ == slotId

        local slotPanel = UI.Panel {
            width = "100%",
            padding = 10,
            marginBottom = 8,
            backgroundColor = isSelected and CARD_SEL_BG or (taiyin and SLOT_FILLED_BG or SLOT_EMPTY_BG),
            borderRadius = 8,
            borderWidth = isSelected and 2 or 1.5,
            borderColor = isSelected and CARD_SEL_BORDER or (taiyin and SLOT_FILLED_BORDER or SLOT_EMPTY_BORDER),
            opacity = unlocked and 1 or 0.55,
            flexDirection = "row",
            alignItems = "center",
            gap = 8,
            onClick = function()
                if not unlocked then
                    Toast(slotCfg.name .. " 未解锁", "warning")
                    return
                end
                selectedSlotForInject_ = slotId
                if taiyin then
                    -- 已注入：显示卸下选项
                    ActionClient.Request("shenhun_remove_taiyin", { planIndex = selectedPlan_, slotId = slotId }, function(ok, msg)
                        Toast(msg or (ok and "卸下成功" or "卸下失败"), ok and "success" or "error")
                        ShenHunScene.RebuildUI()
                    end)
                end
            end,
            children = {
                -- 魂窍图标
                UI.Panel {
                    width = 48, height = 48, minWidth = 48,
                    borderRadius = 24,
                    backgroundColor = unlocked and (taiyin and GradeColor(taiyin.grade) or BTN_PURPLE_BG) or LOCK_BG,
                    borderWidth = 1.5,
                    borderColor = unlocked and (taiyin and SLOT_FILLED_BORDER or CARD_BORDER) or LOCK_BORDER,
                    justifyContent = "center",
                    alignItems = "center",
                    children = {
                        UI.Label {
                            text = unlocked and (taiyin and "魂" or tostring(slotId)) or "锁",
                            fontSize = FONT_ICON_TXT,
                            fontColor = { 255, 255, 255, 255 },
                            fontWeight = "bold",
                        }
                    }
                },
                -- 魂窍信息
                UI.Panel {
                    flex = 1, gap = 3,
                    children = {
                        UI.Panel {
                            flexDirection = "row", justifyContent = "space-between",
                            children = {
                                UI.Label {
                                    text = slotCfg.name or ("魂窍" .. tostring(slotId)),
                                    fontSize = FONT_SECTION,
                                    fontColor = unlocked and TEXT_DARK or TEXT_MUTED,
                                    fontWeight = "bold",
                                    maxLines = 1,
                                },
                                UI.Label {
                                    text = unlocked and ("解锁") or ("阶" .. tostring(slotCfg.unlock_stage or 99) .. "开启"),
                                    fontSize = FONT_SMALL,
                                    fontColor = unlocked and GREEN_TEXT or RED_TEXT,
                                }
                            }
                        },
                        UI.Label {
                            text = taiyin and (GradeName(taiyin.grade) .. "太阴之气") or "空",
                            fontSize = FONT_SMALL,
                            fontColor = taiyin and GradeColor(taiyin.grade) or TEXT_MUTED,
                        },
                    }
                }
            }
        }
        table.insert(slotNodes, slotPanel)
    end

    -- 切换生效方案按钮
    local switchBtn = Button(
        (selectedPlan_ == activePlan) and "当前生效" or "切换至此方案",
        (selectedPlan_ ~= activePlan) and BTN_GOLD_BG or BTN_BROWN_BG,
        (selectedPlan_ ~= activePlan) and BTN_GOLD_BORDER or BTN_BROWN_BORDER,
        function()
            if selectedPlan_ == activePlan then
                Toast("已是当前方案", "info")
                return
            end
            ActionClient.Request("shenhun_switch_plan", { planIndex = selectedPlan_ }, function(ok, msg)
                Toast(msg or (ok and "切换成功" or "切换失败"), ok and "success" or "error")
                if ok then ShenHunScene.RebuildUI() end
            end)
        end,
        (selectedPlan_ ~= activePlan) and BTN_TEXT or TEXT_MUTED,
        { disabled = (selectedPlan_ == activePlan) }
    )

    -- 底部注入选择提示
    local injectHint = nil
    if selectedSlotForInject_ then
        local slotCfg = ShenHunManager.SLOT_CFG[selectedSlotForInject_]
        local slotName = (slotCfg and slotCfg.name) or ("魂窍" .. tostring(selectedSlotForInject_))
        injectHint = UI.Panel {
            width = "100%", padding = 10,
            backgroundColor = DETAIL_BG,
            borderRadius = 6,
            borderWidth = 1,
            borderColor = CONTENT_BORDER,
            children = {
                UI.Label {
                    text = "点击太阴之气背包中的太阴之气可注入「" .. slotName .. "」",
                    fontSize = FONT_SMALL,
                    fontColor = TEXT_GOLD,
                    textAlign = "center",
                }
            }
        }
    end

    return UI.ScrollView {
        flex = 1, flexBasis = 0, width = "100%",
        scrollDirection = "vertical",
        children = {
            UI.Panel {
                width = "100%", padding = 12, gap = 8,
                children = {
                    -- 方案切换
                    UI.Panel {
                        width = "100%",
                        flexDirection = "row",
                        gap = 4,
                        children = planTabs,
                    },
                    -- 魂窍卡片
                    unpack(slotNodes),
                    -- 切换方案按钮
                    switchBtn,
                    -- 注入提示
                    injectHint or UI.Panel {},
                }
            }
        }
    }
end

-- ==============================
-- Tab 3: 冥海引魂
-- ==============================
local function SummonTab()
    local d = SafeGetData()
    if not d or not d.open then
        return UI.Panel { width = "100%", padding = 20, children = {
            UI.Label { text = "神魂未开放", fontSize = FONT_BODY, fontColor = TEXT_MUTED, textAlign = "center" }
        } }
    end

    local summonStage = d.summon_stage or 1
    local preview = ShenHunManager.GetSummonPreview(PlayerData.GetPlayer() and PlayerData.GetPlayer().role_id)
    local canSummon, summonMsg = ShenHunManager.CanSummon(PlayerData.GetPlayer() and PlayerData.GetPlayer().role_id)
    local stageCfg = ShenHunManager.SUMMON_STAGE_CFG[summonStage]

    -- 概率展示
    local gradeNodes = {}
    for grade = 1, 3 do
        local weight = (preview.grade_weight and preview.grade_weight[grade]) or 0
        local gradeName = GradeName(grade)
        local color = GradeColor(grade)
        table.insert(gradeNodes, UI.Panel {
            flex = 1, padding = 8,
            backgroundColor = DETAIL_BG,
            borderRadius = 6,
            borderWidth = 1,
            borderColor = color,
            alignItems = "center",
            gap = 4,
            children = {
                UI.Label {
                    text = gradeName,
                    fontSize = FONT_SMALL,
                    fontColor = color,
                    fontWeight = "bold",
                },
                UI.Label {
                    text = tostring(weight) .. "%",
                    fontSize = FONT_SUBTITLE,
                    fontColor = color,
                    fontWeight = "bold",
                }
            }
        })
    end

    return UI.ScrollView {
        flex = 1, flexBasis = 0, width = "100%",
        scrollDirection = "vertical",
        children = {
            UI.Panel {
                width = "100%", padding = 16, gap = 12,
                children = {
                    -- 引魂阶段信息
                    UI.Panel {
                        width = "100%", padding = 16,
                        backgroundColor = CARD_BG,
                        borderRadius = 10,
                        borderWidth = 1.5,
                        borderColor = (preview.is_max and TEXT_GOLD or CARD_BORDER),
                        gap = 8,
                        children = {
                            UI.Label {
                                text = "冥海引魂",
                                fontSize = FONT_SECTION,
                                fontColor = TITLE_TEXT,
                                fontWeight = "bold",
                                textAlign = "center",
                            },
                            UI.Label {
                                text = "当前阶段: " .. (preview.name or "未知"),
                                fontSize = FONT_SUBTITLE,
                                fontColor = preview.is_max and TEXT_GOLD or TEXT_BROWN,
                                textAlign = "center",
                            },
                            UI.Label {
                                text = "消耗: 冥海霞光 x1",
                                fontSize = FONT_SMALL,
                                fontColor = TEXT_MUTED,
                                textAlign = "center",
                            },
                        }
                    },
                    -- 概率
                    UI.Panel {
                        width = "100%",
                        flexDirection = "row",
                        gap = 8,
                        children = gradeNodes,
                    },
                    -- 普通引魂按钮
                    Button(
                        canSummon and "冥海引魂" or (summonMsg or "不可引魂"),
                        canSummon and BTN_PURPLE_BG or LOCK_BG,
                        canSummon and BTN_PURPLE_BORDER or LOCK_BORDER,
                        function()
                            ActionClient.Request("shenhun_summon", {}, function(ok, msg, taiyin)
                                if ok and taiyin then
                                    local gradeStr = GradeName(taiyin.grade)
                                    Toast("引魂成功！获得" .. gradeStr .. "太阴之气", "success")
                                else
                                    Toast(msg or "引魂失败", "error")
                                end
                                if ok then ShenHunScene.RebuildUI() end
                            end)
                        end,
                        canSummon and BTN_TEXT or TEXT_MUTED,
                        { disabled = not canSummon, height = 48 }
                    ),
                    -- 升至最高阶
                    Button(
                        preview.is_max and "已是祥云瑞彩" or "冥海神光·升至最高阶",
                        (not preview.is_max) and BTN_GOLD_BG or BTN_BROWN_BG,
                        (not preview.is_max) and BTN_GOLD_BORDER or BTN_BROWN_BORDER,
                        function()
                            local p = PlayerData.GetPlayer()
                            if not p then return end
                            local ok, msg = ShenHunManager.UpgradeSummonStageToMax(p.role_id)
                            Toast(msg, ok and "success" or "error")
                            if ok then ShenHunScene.RebuildUI() end
                        end,
                        (not preview.is_max) and BTN_TEXT or TEXT_MUTED,
                        { disabled = preview.is_max }
                    ),
                    -- 升阶说明
                    UI.Panel {
                        width = "100%", padding = 10,
                        backgroundColor = DETAIL_BG,
                        borderRadius = 6,
                        borderWidth = 1,
                        borderColor = CONTENT_BORDER,
                        children = {
                            UI.Label {
                                text = "每次引魂后，引魂阶段可能提升、降低或保持。阶段越高，高品质太阴之气概率越高。",
                                fontSize = FONT_TINY,
                                fontColor = TEXT_MUTED,
                                maxLines = 3,
                            }
                        }
                    },
                }
            }
        }
    }
end

-- ==============================
-- Tab 4: 太阴之气背包
-- ==============================
local function BagTab()
    local d = SafeGetData()
    if not d or not d.open then
        return UI.Panel { width = "100%", padding = 20, children = {
            UI.Label { text = "神魂未开放", fontSize = FONT_BODY, fontColor = TEXT_MUTED, textAlign = "center" }
        } }
    end

    local bag = d.taiyin_bag or {}
    local bagList = {}
    for uid, taiyin in pairs(bag) do
        table.insert(bagList, { uid = uid, data = taiyin })
    end
    table.sort(bagList, function(a, b)
        return (a.data.grade or 99) < (b.data.grade or 99)
    end)

    if #bagList <= 0 then
        return UI.ScrollView {
            flex = 1, flexBasis = 0, width = "100%",
            scrollDirection = "vertical",
            children = {
                UI.Panel { width = "100%", padding = 40, children = {
                    UI.Label {
                        text = "太阴之气背包空空如也\n前往「引魂」获取",
                        fontSize = FONT_BODY,
                        fontColor = TEXT_MUTED,
                        textAlign = "center",
                        maxLines = 2,
                    }
                } }
            }
        }
    end

    local cardNodes = {}
    for _, entry in ipairs(bagList) do
        local taiyin = entry.data
        local uid = entry.uid
        local grade = taiyin.grade or 3
        local color = GradeColor(grade)
        local gradeStr = GradeName(grade)
        local isSelected = selectedBagTaiyinUid_ == uid
        local attrText = ""
        if taiyin.attrs and #taiyin.attrs > 0 then
            local parts = {}
            for _, a in ipairs(taiyin.attrs) do
                table.insert(parts, a.attr or "?")
            end
            attrText = table.concat(parts, ", ")
        else
            attrText = "无属性"
        end

        table.insert(cardNodes, UI.Panel {
            width = "100%", padding = 10, marginBottom = 6,
            backgroundColor = isSelected and CARD_SEL_BG or CARD_BG,
            borderRadius = 8,
            borderWidth = isSelected and 2 or 1.5,
            borderColor = isSelected and color or CARD_BORDER,
            flexDirection = "row",
            alignItems = "center",
            gap = 8,
            onClick = function()
                selectedBagTaiyinUid_ = uid
                -- 如果有选中的魂窍槽位，自动注入
                if selectedSlotForInject_ then
                    ActionClient.Request("shenhun_inject_taiyin", { planIndex = selectedPlan_, slotId = selectedSlotForInject_, taiyinUid = uid }, function(ok, msg)
                        if ok then
                            Toast("注入成功", "success")
                            selectedBagTaiyinUid_ = nil
                            selectedSlotForInject_ = nil
                        else
                            Toast(msg or "注入失败", "error")
                        end
                        ShenHunScene.RebuildUI()
                    end)
                end
            end,
            children = {
                -- 品质标识
                UI.Panel {
                    width = 44, height = 44, minWidth = 44,
                    borderRadius = 22,
                    backgroundColor = color,
                    borderWidth = 1.5,
                    borderColor = { 255, 255, 255, 180 },
                    justifyContent = "center",
                    alignItems = "center",
                    children = {
                        UI.Label {
                            text = string.sub(gradeStr, 1, 1),
                            fontSize = FONT_ICON_TXT,
                            fontColor = { 255, 255, 255, 255 },
                            fontWeight = "bold",
                        }
                    }
                },
                -- 详细信息
                UI.Panel {
                    flex = 1, gap = 3,
                    children = {
                        UI.Panel {
                            flexDirection = "row", justifyContent = "space-between",
                            children = {
                                UI.Label {
                                    text = gradeStr .. "太阴之气",
                                    fontSize = FONT_SECTION,
                                    fontColor = color,
                                    fontWeight = "bold",
                                    maxLines = 1,
                                },
                                UI.Label {
                                    text = "#" .. tostring(uid),
                                    fontSize = FONT_TINY,
                                    fontColor = TEXT_MUTED,
                                }
                            }
                        },
                        UI.Label {
                            text = attrText,
                            fontSize = FONT_SMALL,
                            fontColor = TEXT_BROWN,
                            maxLines = 2,
                        }
                    }
                }
            }
        })
    end

    return UI.ScrollView {
        flex = 1, flexBasis = 0, width = "100%",
        scrollDirection = "vertical",
        children = {
            UI.Panel {
                width = "100%", padding = 12,
                children = {
                    UI.Label {
                        text = "太阴之气背包 (" .. tostring(#bagList) .. ")",
                        fontSize = FONT_SMALL,
                        fontColor = TEXT_GOLD,
                        fontWeight = "bold",
                    },
                    unpack(cardNodes),
                }
            }
        }
    }
end

-- ==============================
-- Scene API
-- ==============================
function ShenHunScene.OnEnter()
    local p = PlayerData.GetPlayer()
    if p and not p.shenhunData then
        ShenHunManager.InitNewCharacter(p)
    end
    selectedSlotForInject_ = nil
    selectedBagTaiyinUid_ = nil
    ShenHunScene.RebuildUI()
end

function ShenHunScene.OnExit()
    DestroyRoot()
end

function ShenHunScene.OnUpdate(dt)
    -- 无动态刷新需求
end

function ShenHunScene.RebuildUI()
    DestroyRoot()

    root_ = UI.Panel {
        width = "100%",
        height = "100%",
        backgroundColor = PANEL_BG,
        children = {
            UI.SafeAreaView {
                width = "100%",
                height = "100%",
                flexDirection = "column",
                children = {
                    Header(),
                    TabBar(),
                    -- 当前Tab内容
                    (activeTab_ == "break" and BreakTab()
                        or activeTab_ == "slot" and SlotTab()
                        or activeTab_ == "summon" and SummonTab()
                        or activeTab_ == "bag" and BagTab()
                    ),
                }
            }
        }
    }
    UI.SetRoot(root_, true)
end

return ShenHunScene

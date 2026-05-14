-- ============================================================================
-- MarriageScene.lua - 月老红娘结婚界面（竖屏仙侠古卷风）
-- 对接 MarriageManager
-- 伴侣信息 / 亲密度 / 亲密任务(送礼/组队/谈心) / 夫妻技能 / 结婚/离婚
-- ============================================================================

local UI = require("urhox-libs/UI")
local GameState     = require "Core.GameState"
local PlayerData    = require "Core.PlayerData"
local MarriageMgr   = require "Systems.MarriageManager"

local MarriageScene = {}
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
local CONTENT_BG   = {238, 228, 208, 255}
local CONTENT_BD   = {195, 172, 130, 255}
local HEART_RED    = {200, 60, 80, 255}
local BTN_GOLD     = {215, 170, 55, 255}
local BTN_BD       = {185, 142, 35, 255}
local BTN_DISABLED = {195, 190, 180, 255}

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

local function GoldBtn(text, onClick, opts)
    opts = opts or {}
    local disabled = opts.disabled or false
    return UI.Button {
        width = opts.width or "100%", height = opts.height or 38,
        backgroundGradient = not disabled and {
            type = "linear", direction = "to-bottom",
            from = {240, 220, 170, 255}, to = {210, 185, 130, 255},
        } or nil,
        backgroundColor = disabled and BTN_DISABLED or nil,
        borderRadius = 6, borderWidth = 1.5,
        borderColor = disabled and {175, 170, 160, 255} or BTN_BD,
        justifyContent = "center", alignItems = "center",
        disabled = disabled, onClick = onClick,
        children = {
            UI.Label {
                text = text, fontSize = 13,
                fontColor = disabled and {140, 135, 125, 255} or {65, 38, 10, 255},
                fontWeight = "bold",
            },
        },
    }
end

local function RunMarriageAction(fn)
    local ok, msg = fn()
    ShowToast(msg or (ok and "操作成功" or "操作失败"), ok and "success" or "error")
    if ok then MarriageScene.RebuildUI() end
    return ok, msg
end

-- ============================================================================
-- 场景构建
-- ============================================================================
function MarriageScene.OnEnter()
    MarriageScene.RebuildUI()
end

function MarriageScene.OnExit()
    if root_ then root_:Destroy() end
    root_ = nil
end

function MarriageScene.OnUpdate(dt) end

function MarriageScene.RebuildUI()
    if root_ then root_:Destroy() end
    local p = PlayerData.GetPlayer()
    if not p then return end

    local info = MarriageMgr.GetInfo(p)
    local married = info and info.married

    local contentChildren = {}

    if married then
        -- ===================== 已婚状态 =====================
        local intimacy = info.intimacy or 0
        local intimacyTier = MarriageMgr.GetIntimacyTier(intimacy)
        local skillLv = info.coupleSkillLevel or 1
        local daily = info.dailyIntimacyProgress or {}

        -- 伴侣信息卡
        table.insert(contentChildren, Card({
            UI.Panel {
                flexDirection = "row", alignItems = "center", gap = 10,
                children = {
                    -- 爱心图标
                    UI.Panel {
                        width = 50, height = 50, borderRadius = 25,
                        backgroundColor = {180, 80, 100, 60},
                        borderWidth = 2, borderColor = HEART_RED,
                        justifyContent = "center", alignItems = "center",
                        children = { UI.Label { text = "❤", fontSize = 24, fontColor = HEART_RED } },
                    },
                    -- 伴侣信息
                    UI.Panel {
                        flex = 1, gap = 2,
                        children = {
                            UI.Label {
                                text = "道侣：" .. (info.spouseName or "未知"),
                                fontSize = 15, fontColor = TEXT_DARK, fontWeight = "bold",
                            },
                            UI.Label {
                                text = "结婚时间：" .. (info.marriedDate > 0 and os.date("%Y-%m-%d", info.marriedDate) or "未知"),
                                fontSize = 11, fontColor = TEXT_BROWN,
                            },
                        },
                    },
                },
            },
            InfoRow("亲密度", tostring(intimacy) .. "/" .. MarriageMgr.INTIMACY_MAX, HEART_RED),
            InfoRow("亲密等级", tostring(intimacyTier) .. "/10", TEXT_GOLD),
            InfoRow("双修等级", "Lv." .. skillLv .. "/5", {150, 200, 150, 255}),

            -- 亲密度进度条
            UI.Panel {
                width = "100%", height = 8, marginTop = 6,
                backgroundColor = {200, 180, 160, 200}, borderRadius = 4,
                overflow = "hidden",
                children = {
                    UI.Panel {
                        width = tostring(math.min(100, math.floor(intimacy / MarriageMgr.INTIMACY_MAX * 100))) .. "%",
                        height = "100%",
                        backgroundGradient = { direction = "to-right", from = {230, 150, 180, 255}, to = HEART_RED },
                        borderRadius = 4,
                    },
                },
            },
        }))

        -- 亲密任务
        table.insert(contentChildren, TitleDeco("亲密任务"))

        local giftDone = daily.gift or 0
        local giftMax = MarriageMgr.DAILY_INTIMACY_RULE.gift.max
        local battleDone = daily.teamBattle or 0
        local battleMax = MarriageMgr.DAILY_INTIMACY_RULE.teamBattle.max
        local battleWins = daily.teamBattleWins or 0
        local battleNeed = MarriageMgr.DAILY_INTIMACY_RULE.teamBattle.needBattle
        local chatDone = daily.chat or 0
        local chatMax = MarriageMgr.DAILY_INTIMACY_RULE.chat.max

        local intimacyTasks = {
            { icon = "🎁", name = "赠送礼物", progress = giftDone .. "/" .. giftMax,
              canDo = giftDone < giftMax, id = "gift", intimacyBonus = MarriageMgr.DAILY_INTIMACY_RULE.gift.intimacy },
            { icon = "⚔", name = "组队战斗", progress = battleWins .. "/" .. battleNeed .. "场",
              detail = "已领" .. battleDone .. "/" .. battleMax,
              canDo = battleWins >= battleNeed and battleDone < battleMax, id = "team_battle", intimacyBonus = MarriageMgr.DAILY_INTIMACY_RULE.teamBattle.intimacy },
            { icon = "💬", name = "互诉衷肠", progress = chatDone .. "/" .. chatMax,
              canDo = chatDone < chatMax, id = "chat", intimacyBonus = MarriageMgr.DAILY_INTIMACY_RULE.chat.intimacy },
        }

        for _, task in ipairs(intimacyTasks) do
            table.insert(contentChildren, UI.Panel {
                width = "100%", padding = 8, marginBottom = 4,
                backgroundColor = CONTENT_BG, borderRadius = 6,
                borderWidth = 1, borderColor = task.canDo and CONTENT_BD or {190, 180, 170, 200},
                flexDirection = "row", alignItems = "center", gap = 8,
                children = {
                    UI.Label { text = task.icon, fontSize = 20 },
                    UI.Panel {
                        flex = 1,
                        children = {
                            UI.Label { text = task.name, fontSize = 13, fontColor = TEXT_DARK, fontWeight = "bold" },
                            UI.Label { text = task.progress .. (task.detail and (" " .. task.detail) or ""),
                                fontSize = 11, fontColor = TEXT_BROWN },
                            UI.Label { text = "亲密度+" .. task.intimacyBonus, fontSize = 10, fontColor = HEART_RED },
                        },
                    },
                    GoldBtn(task.canDo and "执行" or "已满", function()
                        if not task.canDo then
                            ShowToast("今日已完成", "info")
                            return
                        end
                        if task.id == "gift" then
                            RunMarriageAction(function() return MarriageMgr.GiveIntimacyGift(p) end)
                        elseif task.id == "team_battle" then
                            RunMarriageAction(function() return MarriageMgr.TeamBattleIntimacyTask(p, MarriageMgr.DAILY_INTIMACY_RULE.teamBattle.needBattle) end)
                        elseif task.id == "chat" then
                            RunMarriageAction(function() return MarriageMgr.HeartTalk(p) end)
                        end
                    end, { disabled = not task.canDo, width = 58, height = 32 }),
                },
            })
        end

        -- 夫妻技能展示
        table.insert(contentChildren, TitleDeco("夫妻技能"))

        local skillChildren = {}
        for _, sk in ipairs(MarriageMgr.CoupleSkill) do
            table.insert(skillChildren, UI.Panel {
                width = "100%", padding = 8, marginBottom = 4,
                backgroundColor = {245, 238, 225, 255}, borderRadius = 6,
                borderWidth = 1, borderColor = {200, 180, 150, 150},
                children = {
                    UI.Label { text = "❤ " .. sk.name, fontSize = 13, fontColor = TEXT_DARK, fontWeight = "bold" },
                    UI.Label { text = sk.desc, fontSize = 11, fontColor = TEXT_BROWN, marginTop = 2 },
                },
            })
        end
        table.insert(contentChildren, UI.Panel {
            width = "100%", children = skillChildren,
        })

        -- 升级技能按钮（非满级时）
        if skillLv < MarriageMgr.COUPLE_SKILL_MAX_LEVEL then
            local nextCfg = MarriageMgr.COUPLE_SKILL_UPGRADE[skillLv + 1]
            if nextCfg then
                table.insert(contentChildren, UI.Panel {
                    width = "100%", marginTop = 6,
                    children = {
                        GoldBtn("升级双修 (需求: 亲密" .. nextCfg.intimacy .. " 贡献" .. nextCfg.contribution .. " 银元宝" .. nextCfg.silver .. ")", function()
                            RunMarriageAction(function() return MarriageMgr.UpgradeCoupleSkill(p) end)
                        end),
                    },
                })
            end
        end

        -- 离婚按钮
        table.insert(contentChildren, UI.Panel {
            width = "100%", marginTop = 12, alignItems = "center",
            children = {
                UI.Button {
                    text = "解除道侣关系 (铜钱" .. MarriageMgr.DIVORCE_COST_COPPER .. " 银元宝" .. MarriageMgr.DIVORCE_COST_SILVER .. ")",
                    variant = "text",
                    fontColor = {200, 60, 60, 255},
                    onClick = function()
                        RunMarriageAction(function() return MarriageMgr.Divorce(p) end)
                    end,
                },
            },
        })

    else
        -- ===================== 未婚状态 =====================
        table.insert(contentChildren, Card({
            UI.Label {
                text = "月老红娘", fontSize = 16, fontColor = TEXT_DARK,
                fontWeight = "bold", textAlign = "center", marginBottom = 6,
            },
            UI.Label {
                text = "愿天下有情人终成眷属",
                fontSize = 11, fontColor = TEXT_BROWN, textAlign = "center", marginBottom = 4,
            },
            InfoRow("需要等级", MarriageMgr.MARRIAGE_LEVEL_REQ .. "级"),
            InfoRow("费用", "铜钱" .. MarriageMgr.MARRIAGE_COST_COPPER .. " 银元宝" .. MarriageMgr.MARRIAGE_COST_SILVER, TEXT_GOLD),
        }))

        -- 伴侣名称输入
        local inputName = ""
        table.insert(contentChildren, UI.Panel {
            width = "100%", padding = 8, marginBottom = 6,
            backgroundColor = CONTENT_BG, borderRadius = 6,
            borderWidth = 1, borderColor = CONTENT_BD,
            children = {
                UI.Label { text = "道侣名称：", fontSize = 12, fontColor = TEXT_DARK, marginBottom = 4 },
                UI.Input {
                    width = "100%", height = 34,
                    placeholder = "输入道侣名称",
                    onChange = function(v) inputName = v end,
                    backgroundColor = {255, 250, 235, 255},
                    borderColor = {170, 145, 100, 255}, borderRadius = 4,
                },
            },
        })

        -- 缔结婚姻按钮
        table.insert(contentChildren, UI.Panel {
            width = "100%",
            children = {
                GoldBtn("缔结良缘", function()
                    if not inputName or #inputName < 1 then
                        ShowToast("请输入道侣名称", "warning"); return
                    end
                    RunMarriageAction(function() return MarriageMgr.Marry(p, inputName, "local_" .. inputName) end)
                end),
            },
        })
    end

    -- 返回按钮
    table.insert(contentChildren, UI.Panel {
        width = "100%", marginTop = 10, alignItems = "center",
        children = {
            UI.Button {
                text = "返回", variant = "text",
                onClick = function() GameState.ChangeState("MAIN_SCENE") end,
            },
        },
    })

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
                                        text = married and "❤ 月老红娘 ❤" or "✦ 缔结良缘 ✦",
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
end

return MarriageScene

-- ============================================================================
-- BabyScene.lua - 育儿界面（竖屏仙侠古卷风）
-- 怀孕/出生/婴儿培养/少年出战/成年加成
-- 对接 BabyManager
-- ============================================================================

local UI = require("urhox-libs/UI")
local GameConfig = require "Config.GameConfig"
local PlayerData = require "Core.PlayerData"
local BabyManager = require "Systems.BabyManager"
local GameState = require "Core.GameState"
local ActionClient = require "network.ActionClient"

local C = GameConfig.Colors
local S = GameConfig.Sizes

local BabyScene = {}
local root_ = nil

-- ============================================================================
-- 辅助
-- ============================================================================
local function ShowToast(msg, variant)
    if UI.Toast and UI.Toast.Show then
        UI.Toast.Show(msg, { variant = variant or "info" })
    end
end

--- 渐变横线
local function GoldLine(dir)
    local fromA, toA = dir == "to-right" and 0 or 255, dir == "to-right" and 255 or 0
    return UI.Panel {
        flex = 1, height = 1.5,
        backgroundGradient = { type = "linear", direction = dir,
            from = {178, 158, 120, fromA}, to = {178, 158, 120, toA} },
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

-- ============================================================================
-- 品质颜色
-- ============================================================================
local function BabyQualityColor(quality)
    local qc = BabyManager.BabyQualityColor or {}
    return qc[quality] or C.QUALITY_WHITE
end

-- ============================================================================
-- 怀孕卡
-- ============================================================================
local function CreatePregnancyCard(p)
    local bd = p.babyData
    local dueAt = bd and bd.dueAt or 0
    local remaining = math.max(0, dueAt - (os.time() or 0))
    local remainingHours = math.floor(remaining / 3600)
    local pct = dueAt > 0 and math.max(0, 1 - remaining / (BabyManager.PREGNANCY_DAYS * 86400)) or 0

    return UI.Panel {
        width = "100%", padding = 12, marginBottom = 6,
        backgroundColor = C.PANEL_BG, borderRadius = S.RADIUS_MD,
        borderWidth = 1.5, borderColor = C.GOLD_DARK,
        children = {
            UI.Label { text = "🤰 正在孕育", fontSize = S.FONT_BODY, fontColor = C.TEXT_GOLD, fontWeight = "bold", textAlign = "center", marginBottom = 4 },
            UI.Label { text = "剩余约 " .. remainingHours .. " 小时出生", fontSize = S.FONT_SMALL, fontColor = C.TEXT_SECONDARY, textAlign = "center" },
            UI.Panel {
                width = "100%", height = 6, marginVertical = 4,
                backgroundColor = {40, 30, 20, 200}, borderRadius = 3,
                overflow = "hidden",
                children = {
                    UI.Panel { width = tostring(math.floor(pct * 100)) .. "%", height = "100%",
                        backgroundGradient = { direction = "to-right", from = {180, 80, 180, 255}, to = {255, 180, 50, 255} },
                        borderRadius = 3 },
                },
            },
            UI.Panel { width = "100%", height = S.BTN_HEIGHT_SM, marginTop = 6,
                justifyContent = "center", alignItems = "center",
                backgroundColor = pct >= 1 and C.GOLD_PRIMARY or {80, 60, 40, 200},
                borderRadius = S.RADIUS_SM,
                enabled = pct >= 1,
                onClick = function()
                    if pct < 1 then ShowToast("尚未到出生时间", "info"); return end
                    ActionClient.Request("baby_give_birth", {}, function(ok, msg)
                        ShowToast(msg or (ok and "娃娃出生！" or "出生失败"), ok and "success" or "error")
                        BabyScene.RebuildUI()
                    end)
                end,
                children = { UI.Label { text = pct >= 1 and "迎接出生" or "孕育中...", fontSize = S.FONT_SMALL,
                    fontColor = pct >= 1 and C.TEXT_WHITE or C.TEXT_HINT, fontWeight = "bold" } },
            },
        },
    }
end

-- ============================================================================
-- 娃娃信息卡
-- ============================================================================
local function CreateBabyInfoCard(bd)
    local stageName = BabyManager.StageName and BabyManager.StageName[bd.stage] or bd.stage or "未知"
    local qColor = BabyQualityColor(bd.quality)
    local qName = BabyManager.BabyQuality and BabyManager.BabyQuality[bd.quality] or bd.quality or "普通"

    return UI.Panel {
        width = "100%", padding = 12, marginBottom = 6,
        backgroundColor = C.PANEL_BG, borderRadius = S.RADIUS_MD,
        borderWidth = 1.5, borderColor = {qColor[1], qColor[2], qColor[3], 150},
        children = {
            -- 头部：姓名+品质
            UI.Panel {
                flexDirection = "row", alignItems = "center", gap = 10,
                children = {
                    UI.Panel {
                        width = 48, height = 48, borderRadius = 24,
                        backgroundColor = {qColor[1], qColor[2], qColor[3], 50},
                        borderWidth = 2, borderColor = qColor,
                        justifyContent = "center", alignItems = "center",
                        children = { UI.Label { text = bd.isActive and "⚔" or "👶", fontSize = S.FONT_BODY } },
                    },
                    UI.Panel { flex = 1, children = {
                        UI.Panel {
                            flexDirection = "row", alignItems = "center", gap = 6,
                            children = {
                                UI.Label { text = bd.babyName or "娃娃", fontSize = S.FONT_BODY, fontColor = C.TEXT_PRIMARY, fontWeight = "bold" },
                                UI.Label { text = qName, fontSize = S.FONT_TINY, fontColor = qColor, fontWeight = "bold" },
                            },
                        },
                        UI.Label { text = stageName .. "  Lv." .. (bd.level or 1) .. "  亲密度:" .. (bd.intimacy or 0),
                            fontSize = S.FONT_TINY, fontColor = C.TEXT_SECONDARY, marginTop = 2 },
                        UI.Panel {
                            flexDirection = "row", gap = 6, marginTop = 2,
                            children = {
                                UI.Panel {
                                    paddingHorizontal = 4, paddingVertical = 1,
                                    backgroundColor = bd.isActive and {80, 200, 80, 40} or {140, 120, 100, 40},
                                    borderRadius = 3,
                                    children = { UI.Label { text = bd.isActive and "出战" or "休息", fontSize = S.FONT_TINY,
                                        fontColor = bd.isActive and C.HP_GREEN or C.TEXT_HINT, fontWeight = "bold" } },
                                },
                                UI.Panel {
                                    paddingHorizontal = 4, paddingVertical = 1,
                                    backgroundColor = {100, 160, 220, 30}, borderRadius = 3,
                                    children = { UI.Label { text = "经验:" .. (bd.exp or 0) .. "/" .. (bd.expToNext or 100),
                                        fontSize = S.FONT_TINY, fontColor = {100, 160, 220, 255} } },
                                },
                            },
                        },
                    }},
                },
            },
            -- 天赋属性
            UI.Panel { width = "100%", marginTop = 8, gap = 2, children = {
                UI.Label { text = "天赋属性", fontSize = S.FONT_TINY, fontColor = C.TEXT_GOLD, fontWeight = "bold" },
                UI.Panel {
                    flexDirection = "row", justifyContent = "space-between",
                    children = {
                        UI.Label { text = "攻:" .. (bd.talent.attack or 0), fontSize = S.FONT_TINY, fontColor = {220, 150, 80, 255} },
                        UI.Label { text = "法攻:" .. (bd.talent.magicAtk or 0), fontSize = S.FONT_TINY, fontColor = {100, 160, 220, 255} },
                        UI.Label { text = "防:" .. (bd.talent.defense or 0), fontSize = S.FONT_TINY, fontColor = {100, 200, 100, 255} },
                    },
                },
                UI.Panel {
                    flexDirection = "row", justifyContent = "space-between",
                    children = {
                        UI.Label { text = "血:" .. (bd.talent.maxHp or 0), fontSize = S.FONT_TINY, fontColor = C.HP_GREEN },
                        UI.Label { text = "速:" .. (bd.talent.speed or 0), fontSize = S.FONT_TINY, fontColor = {180, 200, 100, 255} },
                    },
                },
            }},
            -- 资质（可培养）
            UI.Panel { width = "100%", marginTop = 6, gap = 2, children = {
                UI.Panel {
                    flexDirection = "row", justifyContent = "space-between",
                    children = {
                        UI.Label { text = "资质", fontSize = S.FONT_TINY, fontColor = C.TEXT_GOLD, fontWeight = "bold" },
                        UI.Label { text = "培养:" .. (bd.cultivateCount or 0) .. "次", fontSize = S.FONT_TINY, fontColor = C.TEXT_SECONDARY },
                    },
                },
                UI.Panel { flexDirection = "row", justifyContent = "space-between", children = {
                    UI.Label { text = "物攻:" .. (bd.aptitude.attack or 1000), fontSize = S.FONT_TINY, fontColor = C.TEXT_SECONDARY },
                    UI.Label { text = "法攻:" .. (bd.aptitude.magicAtk or 1000), fontSize = S.FONT_TINY, fontColor = C.TEXT_SECONDARY },
                    UI.Label { text = "防御:" .. (bd.aptitude.defense or 1000), fontSize = S.FONT_TINY, fontColor = C.TEXT_SECONDARY },
                }},
                UI.Panel { flexDirection = "row", justifyContent = "space-between", children = {
                    UI.Label { text = "血量:" .. (bd.aptitude.maxHp or 1000), fontSize = S.FONT_TINY, fontColor = C.TEXT_SECONDARY },
                    UI.Label { text = "速度:" .. (bd.aptitude.speed or 1000), fontSize = S.FONT_TINY, fontColor = C.TEXT_SECONDARY },
                }},
            }},
            -- 天赋技能
            (function()
                if bd.talentSkills and #bd.talentSkills > 0 then
                    return UI.Panel { width = "100%", marginTop = 6, gap = 2, children = {
                        UI.Label { text = "天赋技能", fontSize = S.FONT_TINY, fontColor = C.TEXT_GOLD, fontWeight = "bold" },
                        UI.Panel { flexDirection = "row", flexWrap = "wrap", gap = 4, children = (function()
                            local items = {}
                            for _, sk in ipairs(bd.talentSkills) do
                                table.insert(items, UI.Panel {
                                    paddingHorizontal = 6, paddingVertical = 2,
                                    backgroundColor = {180, 120, 220, 60}, borderRadius = 3,
                                    children = { UI.Label { text = sk.name or sk.id, fontSize = S.FONT_TINY, fontColor = {180, 120, 220, 255} } },
                                })
                            end
                            return items
                        end)() } } }
                end
                return nil
            end)(),
            -- 操作按钮
            UI.Panel { width = "100%", flexDirection = "row", gap = 4, marginTop = 8, children = {
                -- 出战/休息
                UI.Panel {
                    flex = 1, height = S.BTN_HEIGHT_SM,
                    justifyContent = "center", alignItems = "center",
                    backgroundColor = bd.isActive and {180, 80, 80, 255} or C.GOLD_PRIMARY,
                    borderRadius = S.RADIUS_SM, borderWidth = 1, borderColor = C.GOLD_DARK,
                    enabled = bd.stage ~= BabyManager.Stage.INFANT,
                    onClick = function()
                        if bd.stage == BabyManager.Stage.INFANT then ShowToast("婴儿期不能出战", "info"); return end
                        ActionClient.Request("baby_toggle_active", { active = not bd.isActive }, function(ok, msg)
                            ShowToast(msg or (ok and (not bd.isActive and "已出战" or "已休息") or "操作失败"), ok and "success" or "error")
                            BabyScene.RebuildUI()
                        end)
                    end,
                    children = { UI.Label { text = bd.stage == BabyManager.Stage.INFANT and "婴儿期" or (bd.isActive and "休息" or "出战"),
                        fontSize = S.FONT_SMALL, fontColor = bd.stage == BabyManager.Stage.INFANT and C.TEXT_HINT or C.TEXT_WHITE, fontWeight = "bold" } },
                },
                -- 培养
                UI.Panel {
                    flex = 1, height = S.BTN_HEIGHT_SM,
                    justifyContent = "center", alignItems = "center",
                    backgroundColor = {80, 160, 220, 255}, borderRadius = S.RADIUS_SM,
                    onClick = function()
                        local cost = BabyManager.BIRTH_CULTIVATE_COST or { copper = 50000, silver = 200 }
                        ActionClient.Request("baby_cultivate", { mode = nil }, function(ok, msg)
                            ShowToast(msg or (ok and "培养成功" or "培养失败"), ok and "success" or "error")
                            if ok then BabyScene.RebuildUI() end
                        end)
                    end,
                    children = { UI.Label { text = "培养", fontSize = S.FONT_SMALL, fontColor = C.TEXT_WHITE, fontWeight = "bold" } },
                },
            }},
        },
    }
end

-- ============================================================================
-- 领养卡
-- ============================================================================
local function CreateAdoptCard(p)
    return UI.Panel {
        width = "100%", padding = 12, marginBottom = 6,
        backgroundColor = C.PANEL_BG, borderRadius = S.RADIUS_MD,
        borderWidth = 1.5, borderColor = C.GOLD_DARK,
        children = {
            UI.Label { text = "👶 领养娃娃", fontSize = S.FONT_BODY, fontColor = C.TEXT_GOLD, fontWeight = "bold", textAlign = "center" },
            UI.Label { text = "领养娃娃陪伴修仙之路", fontSize = S.FONT_SMALL, fontColor = C.TEXT_SECONDARY, textAlign = "center", marginTop = 4 },
            UI.Panel { width = "100%", padding = 8, marginTop = 6,
                backgroundColor = {40, 30, 20, 180}, borderRadius = S.RADIUS_SM,
                children = {
                    UI.Label { text = "需要等级：" .. (BabyManager.BABY_LEVEL_REQ or 70), fontSize = S.FONT_TINY, fontColor = C.TEXT_HINT },
                    UI.Label { text = "消耗铜钱" .. (BabyManager.ADOPT_COST_COPPER or 200000) .. " 银元宝" .. (BabyManager.ADOPT_COST_SILVER or 1000),
                        fontSize = S.FONT_TINY, fontColor = C.TEXT_HINT },
                    UI.Label { text = "当前持有铜钱:" .. (p.money.copper or 0) .. " 银元宝:" .. (p.money.silver or 0),
                        fontSize = S.FONT_TINY, fontColor = C.TEXT_GOLD },
                },
            },
            UI.Panel { width = "100%", height = S.BTN_HEIGHT_SM, marginTop = 8,
                justifyContent = "center", alignItems = "center",
                backgroundColor = C.GOLD_PRIMARY, borderRadius = S.RADIUS_SM,
                borderWidth = 1, borderColor = C.GOLD_DARK,
                onClick = function()
                    local can, reason = BabyManager.CanAdopt(p)
                    if not can then ShowToast(reason or "条件不足", "error"); return end
                    ActionClient.Request("baby_adopt", { name = "小灵儿" }, function(ok, msg)
                        ShowToast(msg or (ok and "领养成功" or "领养失败"), ok and "success" or "error")
                        BabyScene.RebuildUI()
                    end)
                end,
                children = { UI.Label { text = "领养娃娃", fontSize = S.FONT_SMALL, fontColor = C.TEXT_WHITE, fontWeight = "bold" } },
            },
        },
    }
end

-- ============================================================================
-- 孕期领养（当没有娃娃但可怀孕的婚姻状态）
-- ============================================================================
local function CreatePregnancyOption(p)
    if p.babyData and p.babyData.hasBaby then return nil end
    if p.babyData and p.babyData.stage == BabyManager.Stage.PREGNANT then return nil end
    local can, reason = BabyManager.CanPregnant(p)
    if not can and reason ~= "已有娃娃或正在孕育" then return nil end
    if can == true then
        return UI.Panel {
            width = "100%", padding = 8, marginBottom = 6,
            backgroundColor = C.PANEL_BG, borderRadius = S.RADIUS_SM,
            borderWidth = 1, borderColor = C.DIVIDER,
            flexDirection = "row", alignItems = "center", justifyContent = "space-between",
            children = {
                UI.Label { text = "💑 与道侣孕育娃娃", fontSize = S.FONT_SMALL, fontColor = C.TEXT_GOLD, fontWeight = "bold" },
                UI.Panel {
                    width = 60, height = S.BTN_HEIGHT_SM,
                    justifyContent = "center", alignItems = "center",
                    backgroundColor = {180, 80, 180, 255}, borderRadius = S.RADIUS_SM,
                    onClick = function()
                        ActionClient.Request("baby_start_pregnancy", {}, function(ok, msg)
                            ShowToast(msg or (ok and "孕育请求已发送" or "失败"), ok and "success" or "error")
                            BabyScene.RebuildUI()
                        end)
                    end,
                    children = { UI.Label { text = "孕育", fontSize = S.FONT_TINY, fontColor = C.TEXT_WHITE, fontWeight = "bold" } },
                },
            },
        }
    end
    return nil
end

-- ============================================================================
-- 场景构建
-- ============================================================================
function BabyScene.OnEnter()
    BabyScene.RebuildUI()
end

function BabyScene.OnExit()
    root_ = nil
end

function BabyScene.OnUpdate(dt) end

function BabyScene.RebuildUI()
    if root_ and root_.Destroy then root_:Destroy() end
    local p = PlayerData.GetPlayer()
    if not p then
        root_ = UI.Panel { width = "100%", height = "100%", backgroundColor = C.RICE_PAPER }
        UI.SetRoot(root_)
        return
    end

    BabyManager.InitNewCharacter(p)
    BabyManager.RefreshStage(p)
    local bd = p.babyData or {}
    local hasBaby = bd.hasBaby or false
    local isPregnant = bd.stage == BabyManager.Stage.PREGNANT

    local contentChildren = {}

    if isPregnant then
        table.insert(contentChildren, CreatePregnancyCard(p))
    elseif hasBaby then
        table.insert(contentChildren, CreateBabyInfoCard(bd))
    else
        table.insert(contentChildren, CreateAdoptCard(p))
        local pregCard = CreatePregnancyOption(p)
        if pregCard then table.insert(contentChildren, pregCard) end
    end

    -- 亲密度提示
    if hasBaby then
        table.insert(contentChildren, UI.Panel {
            width = "100%", padding = 8, marginBottom = 6,
            backgroundColor = {40, 30, 20, 180}, borderRadius = S.RADIUS_SM,
            children = {
                UI.Label { text = "💡 带着娃娃出战可获得亲密度提升", fontSize = S.FONT_TINY, fontColor = C.TEXT_HINT },
                UI.Label { text = "亲密度越高，出战加成越大", fontSize = S.FONT_TINY, fontColor = C.TEXT_HINT },
            },
        })
    end

    root_ = UI.SafeAreaView {
        width = "100%", height = "100%",
        children = {
            UI.Panel { width = "100%", height = "100%", backgroundColor = C.RICE_PAPER,
                children = {
                    -- 顶栏
                    UI.Panel {
                        width = "100%", height = S.STATUS_BAR_H + 4,
                        flexDirection = "row", alignItems = "center", paddingHorizontal = 10,
                        backgroundColor = C.PANEL_HEADER,
                        borderBottomWidth = 3, borderBottomColor = C.GOLD_DARK,
                        children = {
                            UI.Button { text = "< 返回", variant = "text",
                                onClick = function() GameState.ChangeState("MAIN_SCENE") end },
                            UI.Panel { flex = 1 },
                            UI.Label { text = "✦ 娃娃系统 ✦", fontSize = S.FONT_TITLE, fontColor = C.TEXT_GOLD, fontWeight = "bold" },
                            UI.Panel { flex = 1 },
                            UI.Panel { width = 64 },
                        },
                    },
                    -- 提示条
                    UI.Panel {
                        width = "100%", padding = 8,
                        backgroundColor = {60, 45, 28, 220},
                        children = {
                            UI.Label { text = hasBaby
                                and ("娃娃出战可提升主人属性 " .. (bd.stage == BabyManager.Stage.ADULT and "成年后加成翻倍" or ""))
                                or "领养或孕育娃娃一同修炼",
                                fontSize = S.FONT_TINY, fontColor = C.TEXT_GOLD_LIGHT or C.TEXT_HINT },
                        },
                    },
                    -- 内容
                    UI.ScrollView { flex = 1, width = "100%",
                        children = {
                            UI.Panel { width = "100%", paddingHorizontal = 8, paddingVertical = 6,
                                children = contentChildren },
                        },
                    },
                },
            },
        },
    }
    UI.SetRoot(root_)
end

return BabyScene

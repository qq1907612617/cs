-- ============================================================================
-- SkillScene.lua - 技能升级界面
-- 参考问道手游: 左侧技能列表(图标+等级+消耗) + 右侧技能预览 + 底部按钮
-- ============================================================================

local UI = require("urhox-libs/UI")
local GameState = require "Core.GameState"
local GameConfig    = require "Config.GameConfig"
local ElementConfig = require "Config.ElementConfig"
local PlayerData    = require "Core.PlayerData"
local SkillData     = require "Battle.SkillData"
local SkillManager  = require "Systems.SkillManager"
local AssetHelper   = require "Core.AssetHelper"
local ActionClient  = require "network.ActionClient"

local C = GameConfig.Colors
local S = GameConfig.Sizes

---@class SkillScene
SkillScene = {}

local root_ = nil
local player_ = nil
local selectedIdx_ = 1

-- ============================================================================
-- 配色（杂货商人风格）
-- ============================================================================
local BG_MAIN       = {228, 215, 188, 255}
local BG_INNER      = {238, 228, 208, 255}
local FRAME_BORDER  = {135, 95, 48, 255}
local FRAME_INNER   = {195, 172, 130, 200}
local TITLE_BG      = {118, 78, 35, 245}
local TITLE_COLOR   = {255, 245, 218, 255}
local CLOSE_BG      = {180, 50, 35, 240}
local CARD_BG       = {240, 235, 220, 255}
local CARD_BORDER   = {195, 172, 130, 255}
local CARD_SEL      = {255, 248, 225, 255}
local CARD_SEL_BD   = {215, 170, 55, 255}
local TEXT_DARK      = {42, 28, 15, 255}
local TEXT_MID       = {88, 58, 32, 255}
local TEXT_LIGHT     = {140, 120, 90, 255}
local TEXT_GOLD      = {215, 170, 55, 255}
local TEXT_RED       = {200, 65, 50, 255}
local PREVIEW_BG     = {238, 228, 208, 255}
local PREVIEW_BORDER = {195, 172, 130, 255}
local BTN_GOLD_FROM  = {215, 170, 55, 255}
local BTN_GOLD_TO    = {185, 142, 35, 255}
local BTN_BORDER     = {165, 142, 95, 255}
local BTN_TEXT       = {65, 38, 10, 255}
local DIVIDER_GOLD   = {215, 170, 55, 255}

-- 元素对应颜色
local ELEM_COLORS = {
    GOLD  = {195, 155, 50, 255},
    WOOD  = {55, 145, 100, 255},
    WATER = {60, 130, 200, 255},
    FIRE  = {210, 80, 50, 255},
    EARTH = {160, 130, 70, 255},
}

-- ============================================================================
-- 获取玩家可显示的技能列表(排除普攻和防御)
-- ============================================================================
local function GetDisplaySkills()
    local allProgress = SkillManager.GetAllSkillProgress()
    local result = {}
    for _, info in ipairs(allProgress) do
        if info.skillId ~= "skill_normal_atk" and info.skillId ~= "skill_defend" then
            table.insert(result, info)
        end
    end
    return result
end

-- ============================================================================
-- 顶部标题横幅（仿卷轴标牌）
-- ============================================================================
local function CreateTitleBanner()
    return UI.Panel {
        width = "100%",
        alignItems = "center",
        marginBottom = 4,
        children = {
            -- 标牌
            UI.Panel {
                width = "80%",
                height = 52,
                justifyContent = "center",
                alignItems = "center",
                backgroundGradient = {
                    type = "linear", direction = "to-bottom",
                    from = {110, 72, 35, 250}, to = {75, 48, 22, 250},
                },
                borderRadius = 6,
                borderWidth = 3,
                borderColor = {195, 165, 100, 255},
                boxShadow = {
                    { x = 0, y = 3, blur = 8, spread = 1, color = {0, 0, 0, 50} },
                    { x = 0, y = 1, blur = 2, spread = 0, color = {255, 240, 200, 40}, inset = true },
                },
                children = {
                    UI.Label {
                        text = "技能升级",
                        fontSize = 28,
                        fontColor = TITLE_COLOR,
                        fontWeight = "bold",
                        textShadow = { offsetX = 1, offsetY = 2, blur = 3, color = {0, 0, 0, 150} },
                    },
                },
            },
            -- 关闭按钮
            UI.Panel {
                position = "absolute",
                right = 10, top = 6,
                width = 36, height = 36,
                borderRadius = 18,
                backgroundColor = CLOSE_BG,
                justifyContent = "center",
                alignItems = "center",
                boxShadow = {{ x = 0, y = 2, blur = 4, spread = 0, color = {0, 0, 0, 60} }},
                onClick = function()
                    GameState.ChangeState("CHAR_INFO")
                end,
                children = {
                    UI.Label { text = "X", fontSize = 18, fontColor = {255, 255, 255, 255}, fontWeight = "bold", textAlign = "center" },
                },
            },
        },
    }
end

-- ============================================================================
-- 左侧: 技能卡片列表
-- ============================================================================
local function CreateSkillCard(info, idx)
    local isSel = (idx == selectedIdx_)
    local skillDef = SkillData.Skills[info.skillId]
    local elemColor = ELEM_COLORS[info.element] or CARD_BORDER
    local skillIcon = AssetHelper.GetSkillIcon(info.skillId)

    -- 升级消耗
    local upgradeInfo = nil
    local costLabel = ""
    local costColor = TEXT_MID
    if info.owned then
        upgradeInfo = SkillManager.GetSkillUpgradeInfo(info.skillId)
        if upgradeInfo and not upgradeInfo.maxed and upgradeInfo.cost then
            costLabel = "银元宝: " .. (upgradeInfo.cost.silver or 0)
            if not upgradeInfo.canAfford then costColor = TEXT_RED end
        elseif upgradeInfo and upgradeInfo.maxed then
            costLabel = "已满级"
            costColor = TEXT_GOLD
        end
    else
        if info.canUnlock then
            costLabel = "可解锁"
            costColor = {50, 150, 80, 255}
        else
            costLabel = "需等级" .. (info.requireLevel or "?")
            costColor = TEXT_LIGHT
        end
    end

    -- 等级显示
    local levelStr = info.owned and (info.level .. "级") or "未学"
    local levelColor = info.owned and TEXT_DARK or TEXT_LIGHT

    return UI.Panel {
        width = "100%",
        flexDirection = "row",
        alignItems = "center",
        backgroundColor = isSel and CARD_SEL or CARD_BG,
        borderRadius = 10,
        borderWidth = isSel and 2.5 or 1.5,
        borderColor = isSel and CARD_SEL_BD or CARD_BORDER,
        padding = 8,
        marginBottom = 8,
        gap = 10,
        boxShadow = isSel and {
            { x = 0, y = 2, blur = 6, spread = 1, color = {195, 155, 55, 40} },
        } or {},
        onClick = function()
            if info.owned then
                selectedIdx_ = idx
                SkillScene.RebuildUI()
            elseif info.canUnlock then
                ActionClient.LearnSkill(info.skillId, function(ok, msg)
                    UI.Toast.Show(msg, { variant = ok and "success" or "error" })
                    if ok then
                        selectedIdx_ = idx
                        SkillScene.RebuildUI()
                    end
                end)
            else
                UI.Toast.Show("需要等级" .. (info.requireLevel or "?"), { variant = "info" })
            end
        end,
        children = {
            -- 技能图标
            UI.Panel {
                width = 64, height = 64,
                borderRadius = 10,
                borderWidth = 3,
                borderColor = elemColor,
                backgroundGradient = {
                    type = "linear", direction = "to-bottom",
                    from = {60, 48, 35, 240}, to = {40, 30, 20, 250},
                },
                justifyContent = "center",
                alignItems = "center",
                overflow = "hidden",
                boxShadow = {
                    { x = 0, y = 2, blur = 5, spread = 0, color = {0, 0, 0, 60} },
                },
                children = {
                    UI.Panel {
                        width = 50, height = 50,
                        backgroundImage = skillIcon,
                        backgroundFit = "contain",
                        pointerEvents = "none",
                    },
                },
            },
            -- 右侧信息
            UI.Panel {
                flex = 1,
                gap = 2,
                children = {
                    -- 技能名
                    UI.Label {
                        text = info.name,
                        fontSize = 18,
                        fontColor = TEXT_DARK,
                        fontWeight = "bold",
                    },
                    -- 等级 + 消耗
                    UI.Panel {
                        flexDirection = "row",
                        alignItems = "center",
                        gap = 12,
                        children = {
                            UI.Label {
                                text = levelStr,
                                fontSize = 16,
                                fontColor = levelColor,
                                fontWeight = "bold",
                            },
                        },
                    },
                    UI.Label {
                        text = costLabel,
                        fontSize = 14,
                        fontColor = costColor,
                    },
                },
            },
        },
    }
end

-- ============================================================================
-- 右侧: 技能预览区
-- ============================================================================
local function CreatePreviewPanel(skills)
    local sk = skills[selectedIdx_]
    if not sk then
        return UI.Panel {
            flex = 1,
            backgroundColor = PREVIEW_BG,
            borderRadius = 10,
            borderWidth = 2,
            borderColor = PREVIEW_BORDER,
            justifyContent = "center",
            alignItems = "center",
            children = {
                UI.Label { text = "选择技能", fontSize = 20, fontColor = TEXT_LIGHT },
            },
        }
    end

    local skillDef = SkillData.Skills[sk.skillId]
    local elemColor = ELEM_COLORS[sk.element] or {150, 150, 150, 255}
    local skillIcon = AssetHelper.GetSkillIcon(sk.skillId)
    local elem = ElementConfig.GetElement(sk.element or "")

    -- 技能详情
    local powerStr = skillDef and string.format("%.1f", skillDef.power) or "?"
    local mpStr = skillDef and tostring(skillDef.mpCost) or "?"

    -- 目标
    local targetNames = {
        single_enemy = "单体攻击",
        all_enemy    = "群体攻击",
        single_ally  = "单体辅助",
        all_ally     = "群体辅助",
        self         = "自身",
    }
    local targetStr = targetNames[skillDef and skillDef.target or ""] or "?"
    local forgetCost = sk.owned and SkillManager.GetForgetCost and SkillManager.GetForgetCost(sk.skillId) or nil

    return UI.Panel {
        flex = 1,
        backgroundColor = PREVIEW_BG,
        borderRadius = 10,
        borderWidth = 2,
        borderColor = PREVIEW_BORDER,
        overflow = "hidden",
        children = {
            -- 技能效果展示区（大图标 + 光效背景）
            UI.Panel {
                width = "100%",
                flex = 1,
                justifyContent = "center",
                alignItems = "center",
                backgroundGradient = {
                    type = "linear", direction = "to-bottom",
                    from = {elemColor[1], elemColor[2], elemColor[3], 30},
                    to   = {elemColor[1], elemColor[2], elemColor[3], 80},
                },
                children = {
                    -- 光晕圈
                    UI.Panel {
                        width = 120, height = 120,
                        borderRadius = 60,
                        backgroundColor = {elemColor[1], elemColor[2], elemColor[3], 40},
                        justifyContent = "center",
                        alignItems = "center",
                        boxShadow = {
                            { x = 0, y = 0, blur = 30, spread = 10, color = {elemColor[1], elemColor[2], elemColor[3], 50} },
                        },
                        children = {
                            UI.Panel {
                                width = 80, height = 80,
                                borderRadius = 14,
                                borderWidth = 3,
                                borderColor = elemColor,
                                backgroundGradient = {
                                    type = "linear", direction = "to-bottom",
                                    from = {60, 48, 35, 240}, to = {40, 30, 20, 250},
                                },
                                justifyContent = "center",
                                alignItems = "center",
                                overflow = "hidden",
                                boxShadow = {
                                    { x = 0, y = 3, blur = 10, spread = 2, color = {0, 0, 0, 80} },
                                },
                                children = {
                                    UI.Panel {
                                        width = 60, height = 60,
                                        backgroundImage = skillIcon,
                                        backgroundFit = "contain",
                                        pointerEvents = "none",
                                    },
                                },
                            },
                        },
                    },
                    -- 技能名称
                    UI.Label {
                        text = sk.name,
                        fontSize = 20,
                        fontColor = TEXT_DARK,
                        fontWeight = "bold",
                        marginTop = 10,
                    },
                    -- 属性信息
                    UI.Panel {
                        flexDirection = "row",
                        gap = 16,
                        marginTop = 6,
                        children = {
                            UI.Label { text = "威力 " .. powerStr, fontSize = 14, fontColor = TEXT_MID },
                            UI.Label { text = "消耗 " .. mpStr .. "MP", fontSize = 14, fontColor = {80, 120, 200, 255} },
                        },
                    },
                    UI.Label {
                        text = targetStr,
                        fontSize = 13,
                        fontColor = TEXT_LIGHT,
                        marginTop = 4,
                    },
                    -- 技能描述
                    UI.Label {
                        text = skillDef and skillDef.desc or "",
                        fontSize = 13,
                        fontColor = TEXT_MID,
                        marginTop = 8,
                        textAlign = "center",
                        paddingHorizontal = 10,
                    },
                    sk.owned and UI.Panel {
                        width = 96, height = 30, marginTop = 10,
                        justifyContent = "center", alignItems = "center",
                        backgroundColor = {150, 70, 55, 230},
                        borderRadius = 15,
                        borderWidth = 1.5, borderColor = {110, 45, 35, 220},
                        onClick = function()
                            ActionClient.ForgetSkill(sk.skillId, function(ok, msg)
                                UI.Toast.Show(msg or (ok and "已遗忘" or "遗忘失败"), { variant = ok and "success" or "error" })
                                if ok then selectedIdx_ = 1; SkillScene.RebuildUI() end
                            end)
                        end,
                        children = { UI.Label { text = "遗忘" .. (forgetCost and ("(" .. forgetCost.silver .. ")") or ""), fontSize = 11, fontColor = {255, 245, 230, 255}, fontWeight = "bold" } },
                    } or nil,
                },
            },
        },
    }
end

-- ============================================================================
-- 底部按钮: 提升境界
-- ============================================================================
local function CreateBottomButton(skills)
    local sk = skills[selectedIdx_]
    local canUpgrade = false
    local btnText = "升级技能"
    local btnSub = ""

    if sk and sk.owned then
        local info = SkillManager.GetSkillUpgradeInfo(sk.skillId)
        if info and not info.maxed then
            canUpgrade = info.canAfford
            btnSub = info.cost and ("银元宝 " .. info.cost.silver .. " + 经验 " .. info.cost.exp) or ""
        elseif info and info.maxed then
            btnText = "已满级"
        end
    elseif sk and sk.canUnlock then
        canUpgrade = true
        btnText = "解锁技能"
    end

    return UI.Panel {
        width = "100%",
        alignItems = "center",
        paddingVertical = 10,
        paddingHorizontal = 20,
        gap = 6,
        children = {
            btnSub ~= "" and UI.Label {
                text = btnSub,
                fontSize = 12,
                fontColor = canUpgrade and TEXT_MID or TEXT_RED,
            } or UI.Panel { height = 0 },
            UI.Panel {
                width = "70%",
                height = 50,
                justifyContent = "center",
                alignItems = "center",
                backgroundGradient = {
                    type = "linear", direction = "to-bottom",
                    from = canUpgrade and BTN_GOLD_FROM or {180, 175, 165, 255},
                    to   = canUpgrade and BTN_GOLD_TO or {160, 155, 145, 255},
                },
                borderRadius = 25,
                borderWidth = 2.5,
                borderColor = canUpgrade and BTN_BORDER or {140, 135, 125, 255},
                boxShadow = {
                    { x = 0, y = 3, blur = 6, spread = 1, color = {0, 0, 0, 50} },
                    { x = 0, y = 1, blur = 3, spread = 0, color = {255, 255, 220, 50}, inset = true },
                },
                onClick = function()
                    if not sk then return end
                    if sk.owned then
                        ActionClient.UpgradeSkill(sk.skillId, function(ok, msg)
                            UI.Toast.Show(msg, { variant = ok and "success" or "error" })
                            if ok then SkillScene.RebuildUI() end
                        end)
                    elseif sk.canUnlock then
                        ActionClient.LearnSkill(sk.skillId, function(ok, msg)
                            UI.Toast.Show(msg, { variant = ok and "success" or "error" })
                            if ok then SkillScene.RebuildUI() end
                        end)
                    else
                        UI.Toast.Show("条件不足", { variant = "info" })
                    end
                end,
                children = {
                    UI.Label {
                        text = btnText,
                        fontSize = 22,
                        fontColor = canUpgrade and BTN_TEXT or TEXT_LIGHT,
                        fontWeight = "bold",
                        textShadow = canUpgrade and { offsetX = 0, offsetY = 1, blur = 2, color = {255, 255, 240, 80} } or nil,
                    },
                },
            },
        },
    }
end

-- ============================================================================
-- 构建完整 UI
-- ============================================================================
function SkillScene.RebuildUI()
    player_ = PlayerData.GetPlayer()
    if not player_ then return end

    local skills = GetDisplaySkills()
    if selectedIdx_ > #skills then selectedIdx_ = 1 end

    -- 技能卡片列表
    local cardChildren = {}
    for i, info in ipairs(skills) do
        table.insert(cardChildren, CreateSkillCard(info, i))
    end

    root_ = UI.Panel {
        width = "100%", height = "100%",
        backgroundColor = {30, 20, 15, 255},
        children = {
            -- 背景
            UI.Panel {
                position = "absolute",
                top = 0, left = 0, right = 0, bottom = 0,
                backgroundImage = "image/bag_bg_20260429021556.png",
                backgroundFit = "cover",
                pointerEvents = "none",
            },
            UI.SafeAreaView {
                width = "100%", height = "100%",
                children = {
                    UI.Panel {
                        width = "100%", height = "100%",
                        padding = 8,
                        children = {
                            -- 内框
                            UI.Panel {
                                width = "100%", height = "100%",
                                backgroundColor = BG_MAIN,
                                borderRadius = 10,
                                borderWidth = 3,
                                borderColor = FRAME_BORDER,
                                overflow = "hidden",
                                boxShadow = {{ x = 0, y = 0, blur = 8, spread = 2, color = {0, 0, 0, 40} }},
                                children = {
                                    UI.Panel {
                                        width = "100%", height = "100%",
                                        backgroundColor = BG_INNER,
                                        borderRadius = 6,
                                        margin = 4,
                                        borderWidth = 1,
                                        borderColor = FRAME_INNER,
                                        children = {
                                            -- 标题
                                            CreateTitleBanner(),
                                            -- 主内容: 左列表 + 右预览
                                            UI.Panel {
                                                width = "100%",
                                                flex = 1,
                                                flexDirection = "row",
                                                padding = 8,
                                                gap = 8,
                                                children = {
                                                    -- 左: 技能列表
                                                    UI.ScrollView {
                                                        width = "48%",
                                                        flex = 1,
                                                        scrollDirection = "vertical",
                                                        children = {
                                                            UI.Panel {
                                                                width = "100%",
                                                                children = cardChildren,
                                                            },
                                                        },
                                                    },
                                                    -- 右: 预览
                                                    CreatePreviewPanel(skills),
                                                },
                                            },
                                            -- 底部按钮
                                            CreateBottomButton(skills),
                                        },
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
-- 生命周期
-- ============================================================================
function SkillScene.OnEnter()
    print("[SkillScene] Enter")
    player_ = PlayerData.GetPlayer()
    if not player_ then
        GameState.ChangeState("LOGIN")
        return
    end
    selectedIdx_ = 1
    SkillScene.RebuildUI()
end

function SkillScene.OnExit()
    print("[SkillScene] Exit")
    root_ = nil
end

function SkillScene.OnUpdate(dt) end

return SkillScene

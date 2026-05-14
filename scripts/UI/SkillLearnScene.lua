-- ============================================================================
-- SkillLearnScene.lua - 师门技能学习界面（杂货商人仙侠风）
-- 5大门派4阶技能学习/展示
-- ============================================================================

local UI = require("urhox-libs/UI")
local GameState = require "Core.GameState"
local PlayerData = require "Core.PlayerData"
local SkillSystem = require "Systems.SkillSystem"
local ActionClient = require "network.ActionClient"

local SkillLearnScene = {}

local root_ = nil

local PANEL_BG       = {228, 215, 188, 255}
local PANEL_BORDER   = {135, 95, 48, 255}
local TITLE_BG       = {118, 78, 35, 255}
local TITLE_TEXT     = {255, 245, 218, 255}
local TEXT_DARK      = {42, 28, 15, 255}
local TEXT_BROWN     = {88, 58, 32, 255}
local TEXT_GOLD      = {215, 185, 110, 255}
local CONTENT_BG     = {238, 228, 208, 255}
local CONTENT_BORDER = {195, 172, 130, 255}
local CARD_BG        = {215, 195, 165, 220}
local CARD_BORDER    = {170, 145, 105, 150}
local BTN_GOLD       = {215, 170, 55, 255}
local BTN_DISABLED   = {140, 120, 100, 200}

local FONT_TITLE = 20
local FONT_BODY  = 12
local FONT_SMALL = 11

local ELEMENT_NAMES = { GOLD = "金行门", WOOD = "木行门", WATER = "水行门", FIRE = "火行门", EARTH = "土行门" }
local ELEMENT_COLORS = { GOLD = {255, 215, 0, 255}, WOOD = {100, 200, 100, 255}, WATER = {80, 160, 240, 255}, FIRE = {240, 120, 80, 255}, EARTH = {180, 140, 80, 255} }

function SkillLearnScene.ShowToast(msg, variant)
    if UI.ShowToast then UI.ShowToast(msg, variant or "info") end
end

function SkillLearnScene.OnEnter()
    SkillLearnScene.RebuildUI()
end

function SkillLearnScene.OnExit()
    if root_ then root_:Destroy() end
end

function SkillLearnScene.OnUpdate(dt) end

function SkillLearnScene.RebuildUI()
    if root_ then root_:Destroy() end

    local p = PlayerData.GetPlayer()
    local elem = p and p.element or "GOLD"
    local allSkills = SkillSystem.GetSchoolSkills(elem)
    local available = SkillSystem.GetAvailableSkills(p, elem)
    local availableMap = {}
    for _, sk in ipairs(available) do availableMap[sk.id] = true end
    local learned = {}
    for _, entry in ipairs(p.skills or {}) do
        local sid = type(entry) == "table" and entry.id or entry
        learned[sid] = true
    end

    local function TargetName(t)
        local names = { single = "敌方单体", single_enemy = "敌方单体", all_enemy = "敌方全体", single_ally = "友方单体", all_ally = "友方全体", self = "自身" }
        return names[t] or tostring(t or "-")
    end

    local skillCards = {}
    for i, sk in ipairs(allSkills) do
        local isLearned = learned[sk.id]
        local canLearn = availableMap[sk.id] == true and not isLearned
        local learnCost = (sk.tier or 1) * 5000
        local hasMoney = ((p.money or {}).silver or 0) >= learnCost
        local costStr = "银元宝" .. learnCost
        local conditionText = isLearned and "已习得，可在技能界面升级/装备"
                           or (p.level >= sk.levelReq and (hasMoney and "条件满足" or "银元宝不足")
                               or ("需要角色" .. sk.levelReq .. "级"))

        local tierNames = { "1阶·基础", "2阶·进阶", "3阶·高阶", "4阶·终极" }

        table.insert(skillCards, UI.Panel {
            width = "100%",
            padding = 8,
            marginBottom = 4,
            backgroundColor = CARD_BG,
            borderRadius = 8,
            borderWidth = 1.5,
            borderColor = isLearned and {100, 200, 100, 180} or CARD_BORDER,
            flexDirection = "row",
            alignItems = "center",
            gap = 8,
            children = {
                -- 技能等级标识
                UI.Panel {
                    width = 36, height = 36,
                    backgroundColor = ELEMENT_COLORS[elem] or {180, 150, 100, 255},
                    borderRadius = 8,
                    justifyContent = "center", alignItems = "center",
                    children = {
                        UI.Label { text = "Lv." .. sk.levelReq, fontSize = 9, fontColor = {255,255,255,255}, fontWeight = "bold" },
                    },
                },
                -- 技能信息
                UI.Panel {
                    flex = 1, gap = 2,
                    children = {
                        UI.Panel {
                            flexDirection = "row", justifyContent = "space-between",
                            children = {
                                UI.Label { text = sk.name, fontSize = 13, fontColor = TEXT_DARK, fontWeight = "bold" },
                                UI.Label { text = tierNames[sk.tier] or (sk.tier .. "阶"), fontSize = 11, fontColor = TEXT_BROWN },
                            },
                        },
                        UI.Label { text = sk.desc, fontSize = 11, fontColor = TEXT_BROWN },
                        UI.Label { text = "消耗MP:" .. sk.mpCost .. " 目标:" .. TargetName(sk.target) .. " " .. costStr, fontSize = 10, fontColor = {140, 120, 100, 255} },
                        UI.Label { text = conditionText, fontSize = 10, fontColor = canLearn and {55, 145, 80, 255} or {140, 120, 100, 255} },
                    },
                },
                -- 学习按钮
                UI.Panel {
                    width = 60, height = 32,
                    justifyContent = "center", alignItems = "center",
                    backgroundColor = canLearn and BTN_GOLD or (isLearned and {100, 180, 100, 255} or BTN_DISABLED),
                    borderRadius = 6,
                    borderWidth = 1.5,
                    borderColor = {185, 142, 35, 200},
                    enabled = canLearn,
                    onClick = function()
                        if isLearned then
                            SkillLearnScene.ShowToast("已学会", "info")
                            return
                        end
                        if p.level < sk.levelReq then
                            SkillLearnScene.ShowToast("需要" .. sk.levelReq .. "级", "error")
                            return
                        end
                        if not hasMoney then
                            SkillLearnScene.ShowToast("银元宝不足，需要" .. learnCost, "error")
                            return
                        end
                        ActionClient.LearnSkill(sk.id, function(ok, msg)
                            if ok then SkillLearnScene.ShowToast(msg or "学习成功", "success") else SkillLearnScene.ShowToast(msg or "学习失败", "error") end
                            SkillLearnScene.RebuildUI()
                        end)
                    end,
                    children = {
                        UI.Label { text = isLearned and "已学" or "学习", fontSize = 11,
                            fontColor = isLearned and {255,255,255,255} or {255,255,255,255}, fontWeight = "bold" },
                    },
                },
            },
        })
    end

    -- 无技能
    if #skillCards == 0 then
        table.insert(skillCards, UI.Panel {
            width = "100%", padding = 20, alignItems = "center",
            children = { UI.Label { text = "暂无师门技能", fontSize = FONT_BODY, fontColor = TEXT_BROWN } },
        })
    end

    -- 门派标识
    local elemName = ELEMENT_NAMES[elem] or "未知门派"
    local elemColor = ELEMENT_COLORS[elem] or TEXT_GOLD

    root_ = UI.Panel {
        width = "100%", height = "100%",
        backgroundColor = PANEL_BG,
        children = {
            UI.SafeAreaView {
                width = "100%", height = "100%", flexDirection = "column",
                children = {
                    -- 标题
                    UI.Panel {
                        width = "100%", height = 44,
                        flexDirection = "row", alignItems = "center", justifyContent = "center",
                        backgroundGradient = { type = "linear", direction = "to-bottom",
                            from = {145, 100, 45, 255}, to = {90, 58, 25, 255} },
                        borderBottomWidth = 3, borderColor = {195, 155, 75, 255},
                        children = {
                            UI.Panel {
                                position = "absolute", left = 6, top = 6,
                                width = 34, height = 34,
                                justifyContent = "center", alignItems = "center",
                                borderRadius = 17,
                                backgroundColor = {178, 155, 115, 255},
                                borderWidth = 1.5, borderColor = {148, 125, 85, 255},
                                onClick = function() GameState.ChangeState("MAIN_SCENE") end,
                                children = { UI.Label { text = "←", fontSize = 18, fontColor = {70, 48, 22, 255}, fontWeight = "bold" } },
                            },
                            UI.Label { text = "✦", fontSize = 14, fontColor = {215, 185, 110, 180}, marginRight = 6 },
                            UI.Label { text = "师门技能 · " .. elemName, fontSize = FONT_TITLE, fontColor = TITLE_TEXT, fontWeight = "bold" },
                            UI.Label { text = "✦", fontSize = 14, fontColor = {215, 185, 110, 180}, marginLeft = 6 },
                        },
                    },
                    -- 已学计数
                    UI.Panel {
                        width = "100%", paddingHorizontal = 10, paddingVertical = 6,
                        backgroundColor = CONTENT_BG,
                        children = {
                            UI.Panel {
                                width = "100%", padding = 6,
                                backgroundColor = {215, 195, 165, 200}, borderRadius = 6,
                                flexDirection = "row", justifyContent = "space-between",
                                children = {
                                    UI.Label { text = "已学技能: " .. (#(p.skills or {})) .. "个", fontSize = 12, fontColor = TEXT_BROWN },
                                    UI.Label { text = "等级: Lv." .. p.level, fontSize = 12, fontColor = elemColor, fontWeight = "bold" },
                                },
                            },
                        },
                    },
                    -- 技能列
                    UI.Panel {
                        flex = 1, flexBasis = 0, width = "100%",
                        marginHorizontal = 6, marginBottom = 6,
                        backgroundColor = PANEL_BORDER,
                        borderRadius = 8, borderWidth = 2, borderColor = CONTENT_BORDER,
                        children = {
                            UI.ScrollView {
                                flex = 1, flexBasis = 0, width = "100%", scrollDirection = "vertical",
                                children = {
                                    UI.Panel { width = "100%", padding = 6, gap = 2, backgroundColor = CONTENT_BG, children = skillCards },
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

return SkillLearnScene

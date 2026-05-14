-- ============================================================================
-- CharInfoScene.lua - 角色属性界面
-- 参考问道手游竖屏布局: 标题 → 立绘+属性 → 技能栏 → 按钮
-- ============================================================================

local UI = require("urhox-libs/UI")
local GameState = require "Core.GameState"
local GameConfig = require "Config.GameConfig"
local ElementConfig = require "Config.ElementConfig"
local SkillManager = require "Systems.SkillManager"
local PhaseSystem = require "Systems.PhaseSystem"
local SkillData = require "Battle.SkillData"
local PlayerData = require "Core.PlayerData"
local AssetHelper = require "Core.AssetHelper"

local C = GameConfig.Colors
local S = GameConfig.Sizes

---@class CharInfoScene
CharInfoScene = {}

local root_ = nil
local player_ = nil

-- ============================================================================
-- 配色（杂货商人风格）
-- ============================================================================
local BG_MAIN        = {228, 215, 188, 255}     -- 主背景 米色
local BG_INNER       = {238, 228, 208, 255}     -- 内框背景
local FRAME_BORDER   = {135, 95, 48, 255}       -- 外框棕色边框
local FRAME_INNER_BD = {195, 172, 130, 200}     -- 内框浅边框
local TITLE_COLOR    = {42, 28, 15, 255}        -- 标题深棕
local STAT_LABEL     = {88, 58, 32, 255}        -- 属性标签深色
local STAT_VALUE     = {35, 28, 20, 255}        -- 属性值深色
local DIVIDER_GOLD   = {215, 170, 55, 255}      -- 分隔线金色
local SKILL_BG       = {238, 228, 208, 255}     -- 技能区背景
local SKILL_BORDER   = {195, 172, 130, 255}     -- 技能框边框
local BTN_BG_FROM    = {215, 170, 55, 255}      -- 按钮金色
local BTN_BG_TO      = {185, 142, 35, 255}      -- 按钮金色深
local BTN_BORDER     = {165, 142, 95, 255}      -- 按钮边框
local BTN_TEXT       = {65, 38, 10, 255}        -- 按钮文字
local CLOSE_BG       = {180, 50, 35, 240}

-- 属性图标颜色映射
local STAT_ICON_COLORS = {
    hp   = {195, 175, 130, 255},  -- 金色勾
    mp   = {180, 160, 90, 255},   -- 金色菱
    atk  = {210, 80, 80, 255},    -- 红心
    def  = {80, 140, 200, 255},   -- 蓝盾
    spd  = {70, 130, 190, 255},   -- 蓝水滴
}

local STAT_ICONS = {
    hp  = "✓",
    mp  = "◆",
    atk = "♥",
    def = "●",
    spd = "●",
}

-- ============================================================================
-- 顶部标题
-- ============================================================================
local function CreateTitle()
    return UI.Panel {
        width = "100%",
        paddingVertical = 14,
        paddingHorizontal = 20,
        alignItems = "center",
        children = {
            -- 装饰横条
            UI.Panel {
                width = "70%", height = 2,
                backgroundGradient = {
                    type = "linear", direction = "to-right",
                    from = {178, 158, 120, 0}, to = {178, 158, 120, 255},
                },
                marginBottom = 6,
            },
            UI.Label {
                text = "问道·角色属性",
                fontSize = 30,
                fontColor = TITLE_COLOR,
                fontWeight = "bold",
                textShadow = { offsetX = 1, offsetY = 2, blur = 3, color = {255, 255, 240, 120} },
            },
            UI.Panel {
                width = "70%", height = 2,
                backgroundGradient = {
                    type = "linear", direction = "to-right",
                    from = {178, 158, 120, 255}, to = {178, 158, 120, 0},
                },
                marginTop = 6,
            },
            -- 关闭按钮
            UI.Panel {
                position = "absolute",
                right = 10, top = 10,
                width = 36, height = 36,
                borderRadius = 18,
                backgroundColor = CLOSE_BG,
                justifyContent = "center",
                alignItems = "center",
                boxShadow = {
                    { x = 0, y = 2, blur = 4, spread = 0, color = {0, 0, 0, 60} },
                },
                onClick = function()
                    GameState.ChangeState("MAIN_SCENE")
                end,
                children = {
                    UI.Label {
                        text = "X",
                        fontSize = 18,
                        fontColor = {255, 255, 255, 255},
                        fontWeight = "bold",
                        textAlign = "center",
                    },
                },
            },
        },
    }
end

-- ============================================================================
-- 角色立绘 + 属性面板（横排）
-- ============================================================================
local function CreateCharAndStats()
    local p = player_
    local elem = ElementConfig.GetElement(p.element)
    local charImg = (p.gender == "female") and GameConfig.Assets.CHAR_FEMALE or GameConfig.Assets.CHAR_MALE
    local phaseInfo = PhaseSystem.GetInfo(p)
    local realmName = (phaseInfo.realm and phaseInfo.realm.name) or "炼气"
    local titleName = p.title or (p.achievementData and p.achievementData.activeTitle) or "无"
    local totalMaxHp = p.maxHp or 0
    local totalMaxMp = p.maxMp or 0
    local totalAtk   = p.attack or 0
    local totalDef   = p.defense or 0
    local totalSpd   = p.speed or 0

    -- 单行属性
    local function StatRow(label, value, iconKey)
        local iconColor = STAT_ICON_COLORS[iconKey] or {150, 150, 150, 255}
        local iconText = STAT_ICONS[iconKey] or "●"
        return UI.Panel {
            width = "100%",
            flexDirection = "row",
            alignItems = "center",
            justifyContent = "space-between",
            paddingVertical = 6,
            children = {
                UI.Label {
                    text = label,
                    fontSize = 17,
                    fontColor = STAT_LABEL,
                },
                UI.Panel {
                    flexDirection = "row",
                    alignItems = "center",
                    gap = 8,
                    children = {
                        UI.Label {
                            text = tostring(value),
                            fontSize = 17,
                            fontColor = STAT_VALUE,
                            fontWeight = "bold",
                        },
                        -- 属性图标
                        UI.Panel {
                            width = 28, height = 28,
                            borderRadius = 14,
                            backgroundColor = iconColor,
                            justifyContent = "center",
                            alignItems = "center",
                            boxShadow = {
                                { x = 0, y = 1, blur = 3, spread = 0, color = {0, 0, 0, 40} },
                            },
                            children = {
                                UI.Label {
                                    text = iconText,
                                    fontSize = 15,
                                    fontColor = {255, 255, 255, 255},
                                    fontWeight = "bold",
                                    textAlign = "center",
                                },
                            },
                        },
                    },
                },
            },
        }
    end

    return UI.Panel {
        width = "100%",
        flexDirection = "row",
        alignItems = "flex-start",
        paddingHorizontal = 10,
        gap = 8,
        children = {
            -- 左：角色立绘
            UI.Panel {
                width = "34%",
                aspectRatio = 0.65,
                justifyContent = "center",
                alignItems = "center",
                children = {
                    UI.Panel {
                        width = "100%", height = "100%",
                        backgroundImage = charImg,
                        backgroundFit = "contain",
                        pointerEvents = "none",
                    },
                },
            },

            -- 右：属性列表
            UI.Panel {
                flex = 1,
                paddingTop = 6,
                paddingRight = 4,
                gap = 2,
                children = {
                    StatRow("门派：" .. (elem and elem.fullName or ""), "", nil),
                    StatRow("等级：" .. (p.level or 1) .. "级", "", nil),
                    StatRow("境界：" .. realmName, "", nil),
                    StatRow("称号：" .. titleName, "", nil),
                    StatRow("道行：" .. (p.daoXing or 0) .. "年", "", nil),
                    StatRow("气血：" .. (p.hp or 0) .. "/" .. totalMaxHp, "", "hp"),
                    StatRow("法力：" .. (p.mp or 0) .. "/" .. totalMaxMp, "", "mp"),
                    StatRow("攻击：" .. totalAtk, "", "atk"),
                    StatRow("防御：" .. totalDef, "", "def"),
                    StatRow("法攻：" .. (p.magicAtk or 0), "", "atk"),
                    StatRow("速度：" .. totalSpd, "", "spd"),
                },
            },
        },
    }
end

-- ============================================================================
-- 装饰分隔线 ──── 技能栏 ────
-- ============================================================================
local function CreateDivider(title)
    return UI.Panel {
        width = "100%",
        flexDirection = "row",
        alignItems = "center",
        paddingHorizontal = 16,
        marginVertical = 12,
        gap = 10,
        children = {
            UI.Panel { flex = 1, height = 1.5, backgroundGradient = {
                type = "linear", direction = "to-right",
                from = {178, 158, 120, 0}, to = {178, 158, 120, 255},
            }},
            UI.Panel {
                flexDirection = "row", alignItems = "center", gap = 6,
                children = {
                    UI.Label { text = "◆", fontSize = 10, fontColor = DIVIDER_GOLD },
                    UI.Label {
                        text = title,
                        fontSize = 18,
                        fontColor = STAT_LABEL,
                        fontWeight = "bold",
                    },
                    UI.Label { text = "◆", fontSize = 10, fontColor = DIVIDER_GOLD },
                },
            },
            UI.Panel { flex = 1, height = 1.5, backgroundGradient = {
                type = "linear", direction = "to-right",
                from = {178, 158, 120, 255}, to = {178, 158, 120, 0},
            }},
        },
    }
end

-- ============================================================================
-- 技能栏（横排5个图标 + 名称等级）
-- ============================================================================
local function CreateSkillBar()
    local p = player_
    local playerSkills = SkillManager.GetSkills()

    -- 收集前5个技能（含普攻）
    local displaySkills = {}
    -- 先加普攻
    table.insert(displaySkills, { id = "skill_normal_atk", level = 1 })
    -- 再加玩家已学技能
    for _, s in ipairs(playerSkills) do
        if s.id ~= "skill_normal_atk" and s.id ~= "skill_defend" then
            table.insert(displaySkills, s)
        end
        if #displaySkills >= 5 then break end
    end

    -- 技能格子边框颜色（模拟品质）
    local slotColors = {
        {165, 90, 30, 255},   -- 橙金
        {55, 145, 100, 255},  -- 翠绿
        {140, 80, 170, 255},  -- 紫色
        {60, 120, 180, 255},  -- 蓝色
        {70, 140, 160, 255},  -- 青色
    }

    local skillChildren = {}
    for i = 1, 5 do
        local sk = displaySkills[i]
        local skillDef = sk and SkillData.Skills[sk.id] or nil
        local skillName = skillDef and skillDef.name or "未学习"
        local skillLevel = sk and sk.level or 0
        local skillIcon = sk and AssetHelper.GetSkillIcon(sk.id) or ""
        local borderCol = slotColors[i] or slotColors[1]

        -- 名称截取（最多4个字 = 12字节UTF8）
        local displayName = skillName
        if #displayName > 12 then
            displayName = string.sub(displayName, 1, 12)
        end

        local levelText = sk and (skillLevel .. "级") or ""

        table.insert(skillChildren, UI.Panel {
            flex = 1,
            alignItems = "center",
            gap = 3,
            onClick = function()
                if skillDef then
                    local desc = skillDef.desc or ""
                    local targetNames = {
                        single_enemy = "单体攻击",
                        all_enemy    = "群体攻击",
                        single_ally  = "单体辅助",
                        all_ally     = "群体辅助",
                        self         = "自身",
                    }
                    local target = targetNames[skillDef.target or ""] or ""
                    local titleStr = skillName
                    if levelText ~= "" then titleStr = titleStr .. "  " .. levelText end

                    local modal = UI.Modal {
                        title = titleStr,
                        size = "md",
                        showCloseButton = true,
                        closeOnOverlay = true,
                    }

                    -- 属性行辅助
                    local function InfoRow(label, value, valueColor)
                        return UI.Panel {
                            flexDirection = "row",
                            justifyContent = "space-between",
                            alignItems = "center",
                            paddingVertical = 4,
                            children = {
                                UI.Label { text = label, fontSize = 14, fontColor = {100, 80, 55, 255} },
                                UI.Label { text = value, fontSize = 15, fontColor = valueColor or {55, 40, 25, 255}, fontWeight = "bold" },
                            },
                        }
                    end

                    local infoChildren = {}
                    if target ~= "" then
                        table.insert(infoChildren, InfoRow("类型", target))
                    end
                    if skillDef.power then
                        table.insert(infoChildren, InfoRow("威力", string.format("%.0f", skillDef.power), {210, 80, 50, 255}))
                    end
                    if skillDef.mpCost then
                        table.insert(infoChildren, InfoRow("消耗", skillDef.mpCost .. " MP", {60, 120, 200, 255}))
                    end

                    modal:AddContent(UI.Panel {
                        width = "100%",
                        alignItems = "center",
                        gap = 14,
                        paddingVertical = 12,
                        paddingBottom = 16,
                        children = {
                            -- 技能图标
                            UI.Panel {
                                width = 72, height = 72,
                                borderRadius = 12,
                                borderWidth = 3,
                                borderColor = borderCol,
                                backgroundGradient = {
                                    type = "linear", direction = "to-bottom",
                                    from = {60, 48, 35, 240}, to = {40, 30, 20, 250},
                                },
                                justifyContent = "center",
                                alignItems = "center",
                                overflow = "hidden",
                                boxShadow = {
                                    { x = 0, y = 2, blur = 8, spread = 1, color = {0, 0, 0, 70} },
                                    { x = 0, y = 0, blur = 6, spread = 2, color = {borderCol[1], borderCol[2], borderCol[3], 60} },
                                },
                                children = skillIcon ~= "" and {
                                    UI.Panel {
                                        width = 56, height = 56,
                                        backgroundImage = skillIcon,
                                        backgroundFit = "contain",
                                    },
                                } or {},
                            },
                            -- 属性信息
                            UI.Panel {
                                width = "100%",
                                backgroundColor = {240, 235, 220, 255},
                                borderRadius = 8,
                                borderWidth = 1,
                                borderColor = {200, 185, 150, 255},
                                padding = 10,
                                gap = 2,
                                children = infoChildren,
                            },
                            -- 技能描述
                            desc ~= "" and UI.Panel {
                                width = "100%",
                                backgroundColor = {235, 230, 215, 255},
                                borderRadius = 8,
                                padding = 10,
                                children = {
                                    UI.Label {
                                        text = desc,
                                        fontSize = 14,
                                        fontColor = {80, 65, 45, 255},
                                        lineHeight = 1.5,
                                    },
                                },
                            } or UI.Panel { height = 0 },
                        },
                    })

                    modal:Open()
                end
            end,
            children = {
                -- 技能图标框
                UI.Panel {
                    width = 60, height = 60,
                    borderRadius = 10,
                    borderWidth = 3,
                    borderColor = borderCol,
                    backgroundGradient = {
                        type = "linear", direction = "to-bottom",
                        from = {60, 48, 35, 240}, to = {40, 30, 20, 250},
                    },
                    justifyContent = "center",
                    alignItems = "center",
                    boxShadow = {
                        { x = 0, y = 2, blur = 6, spread = 1, color = {0, 0, 0, 70} },
                        { x = 0, y = 1, blur = 3, spread = 0, color = {borderCol[1], borderCol[2], borderCol[3], 80} },
                    },
                    overflow = "hidden",
                    pointerEvents = "none",
                    children = skillIcon ~= "" and {
                        UI.Panel {
                            width = 48, height = 48,
                            backgroundImage = skillIcon,
                            backgroundFit = "contain",
                            pointerEvents = "none",
                        },
                    } or {
                        UI.Label {
                            text = "?",
                            fontSize = 24,
                            fontColor = {120, 100, 80, 150},
                            textAlign = "center",
                        },
                    },
                },
                -- 技能名称
                UI.Label {
                    text = displayName,
                    fontSize = 11,
                    fontColor = STAT_LABEL,
                    fontWeight = "bold",
                    textAlign = "center",
                },
                -- 技能等级
                levelText ~= "" and UI.Label {
                    text = levelText,
                    fontSize = 10,
                    fontColor = {140, 120, 90, 255},
                    textAlign = "center",
                } or UI.Panel { height = 0 },
            },
        })
    end

    return UI.Panel {
        width = "100%",
        paddingHorizontal = 10,
        paddingVertical = 10,
        backgroundColor = SKILL_BG,
        borderRadius = 8,
        borderWidth = 1.5,
        borderColor = SKILL_BORDER,
        marginHorizontal = 12,
        children = {
            UI.Panel {
                width = "100%",
                flexDirection = "row",
                gap = 6,
                children = skillChildren,
            },
        },
    }
end


-- ============================================================================
-- 成长总览：道行/境界/称号/相性
-- ============================================================================
local function CreateOverviewPanel()
    local p = player_
    local phaseInfo = PhaseSystem.GetInfo(p)
    local pa = phaseInfo.allocated or {}
    local titles = (p.achievementData and p.achievementData.titles) or {}
    local titleCount = 0
    for _, has in pairs(titles) do if has then titleCount = titleCount + 1 end end
    local realmName = (phaseInfo.realm and phaseInfo.realm.name) or "炼气"
    local nextRealm = phaseInfo.nextRealm
    local phaseText = string.format("金%d 木%d 水%d 火%d 土%d / 剩余%d", pa.gold or 0, pa.wood or 0, pa.water or 0, pa.fire or 0, pa.earth or 0, phaseInfo.points or 0)
    local nextText = nextRealm and ("下阶: " .. nextRealm.name .. " Lv." .. nextRealm.levelReq .. " 道行" .. nextRealm.daoReq) or "已达最高境界"

    local function Mini(label, value, color)
        return UI.Panel {
            flex = 1,
            paddingVertical = 6,
            paddingHorizontal = 6,
            backgroundColor = {238, 228, 208, 255},
            borderRadius = 8,
            borderWidth = 1,
            borderColor = {195, 172, 130, 255},
            children = {
                UI.Label { text = label, fontSize = 11, fontColor = STAT_LABEL, textAlign = "center", width = "100%" },
                UI.Label { text = tostring(value), fontSize = 13, fontColor = color or STAT_VALUE, fontWeight = "bold", textAlign = "center", width = "100%", marginTop = 2 },
            },
        }
    end

    return UI.Panel {
        width = "100%",
        paddingHorizontal = 14,
        gap = 6,
        children = {
            UI.Panel { width = "100%", flexDirection = "row", gap = 6, children = {
                Mini("道行", (p.daoXing or 0) .. "年", {120, 80, 35, 255}),
                Mini("境界", realmName, {170, 105, 35, 255}),
                Mini("称号", (p.title and p.title ~= "" and p.title or "无") .. "(" .. titleCount .. ")", {180, 120, 40, 255}),
            }},
            UI.Panel { width = "100%", padding = 8, backgroundColor = {215, 195, 165, 160}, borderRadius = 8, borderWidth = 1, borderColor = {195, 172, 130, 220}, children = {
                UI.Label { text = "相性: " .. phaseText, fontSize = 12, fontColor = STAT_LABEL, fontWeight = "bold", textAlign = "center", width = "100%" },
                UI.Label { text = nextText, fontSize = 11, fontColor = STAT_LABEL, textAlign = "center", width = "100%", marginTop = 2 },
            }},
        },
    }
end

-- ============================================================================
-- 底部按钮
-- ============================================================================
local function CreateBottomButtons()
    local function GoldButton(text, onClickFn)
        return UI.Panel {
            flex = 1,
            height = 44,
            justifyContent = "center",
            alignItems = "center",
            backgroundGradient = {
                type = "linear", direction = "to-bottom",
                from = {240, 220, 170, 255}, to = {210, 185, 130, 255},
            },
            borderRadius = 25,
            borderWidth = 2.5,
            borderColor = {180, 155, 90, 255},
            boxShadow = {
                { x = 0, y = 3, blur = 6, spread = 1, color = {0, 0, 0, 50} },
                { x = 0, y = 1, blur = 3, spread = 0, color = {255, 255, 220, 60}, inset = true },
            },
            onClick = onClickFn,
            children = {
                UI.Label {
                    text = text,
                    fontSize = 16,
                    fontColor = BTN_TEXT,
                    fontWeight = "bold",
                    textAlign = "center",
                    textShadow = { offsetX = 0, offsetY = 1, blur = 2, color = {255, 255, 240, 80} },
                },
            },
        }
    end

    return UI.Panel {
        width = "100%",
        flexDirection = "row",
        paddingHorizontal = 18,
        gap = 10,
        marginTop = 10,
        marginBottom = 8,
        children = {
            GoldButton("加点", function()
                GameState.ChangeState("STAT_POINT")
            end),
            GoldButton("相性", function()
                GameState.ChangeState("PHASE")
            end),
            GoldButton("升级技能", function()
                GameState.ChangeState("SKILL")
            end),
        },
    }
end

-- ============================================================================
-- 构建完整UI
-- ============================================================================
function CharInfoScene.RebuildUI()
    player_ = PlayerData.GetPlayer()
    if not player_ then return end

    root_ = UI.Panel {
        width = "100%", height = "100%",
        backgroundColor = {30, 20, 15, 255},
        children = {
            -- 全屏背景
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
                    -- 外框
                    UI.Panel {
                        width = "100%", height = "100%",
                        padding = 8,
                        children = {
                            -- 内框（青绿底色）
                            UI.Panel {
                                width = "100%", height = "100%",
                                backgroundColor = BG_MAIN,
                                borderRadius = 10,
                                borderWidth = 3,
                                borderColor = FRAME_BORDER,
                                overflow = "hidden",
                                boxShadow = {
                                    { x = 0, y = 0, blur = 8, spread = 2, color = {0, 0, 0, 40} },
                                },
                                children = {
                                    -- 内部白底区域
                                    UI.Panel {
                                        width = "100%", height = "100%",
                                        backgroundColor = BG_INNER,
                                        borderRadius = 6,
                                        margin = 4,
                                        borderWidth = 1,
                                        borderColor = FRAME_INNER_BD,
                                        children = {
                                            -- 标题
                                            CreateTitle(),
                                            -- 角色立绘 + 属性
                                            CreateCharAndStats(),
                                            -- 分隔线
                                            CreateDivider("技能栏"),
                                            -- 技能图标行
                                            CreateSkillBar(),
                                            -- 分隔线
                                            CreateDivider("成长总览"),
                                            CreateOverviewPanel(),
                                            -- 弹性填充
                                            UI.Panel { flex = 1 },
                                            -- 底部按钮
                                            CreateBottomButtons(),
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
function CharInfoScene.OnEnter()
    print("[CharInfoScene] Enter")
    player_ = PlayerData.GetPlayer()
    if not player_ then
        GameState.ChangeState("LOGIN")
        return
    end
    CharInfoScene.RebuildUI()
end

function CharInfoScene.OnExit()
    print("[CharInfoScene] Exit")
    root_ = nil
end

function CharInfoScene.OnUpdate(dt)
end

return CharInfoScene

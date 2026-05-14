-- ============================================================================
-- StatPointScene.lua - 经典属性加点界面
-- 参考问道手游: 角色头像 + 属性点总数 + 5个属性加减按钮
-- ============================================================================

local UI = require("urhox-libs/UI")
local GameConfig    = require "Config.GameConfig"
local ElementConfig = require "Config.ElementConfig"
local PlayerData    = require "Core.PlayerData"
local ActionClient  = require "network.ActionClient"

local C = GameConfig.Colors
local G = GameConfig.Game

---@class StatPointScene
StatPointScene = {}

local root_ = nil
local player_ = nil

-- 临时加点缓存 (未确认前可撤销)
local tempAdded_ = {
    vitality     = 0,
    intelligence = 0,
    strength     = 0,
    agility      = 0,
    endurance    = 0,
}
local tempUsed_ = 0

-- ============================================================================
-- 配色（杂货商人风格）
-- ============================================================================
local BG_MAIN       = {228, 215, 188, 255}
local BG_INNER      = {238, 228, 208, 255}
local FRAME_BORDER  = {135, 95, 48, 255}
local FRAME_INNER   = {195, 172, 130, 200}
local TITLE_BG_FROM = {118, 78, 35, 250}
local TITLE_BG_TO   = {90, 55, 20, 250}
local TITLE_COLOR   = {255, 245, 218, 255}
local TITLE_BORDER  = {195, 165, 100, 255}
local CLOSE_BG      = {180, 50, 35, 240}
local TEXT_DARK      = {42, 28, 15, 255}
local TEXT_MID       = {88, 58, 32, 255}
local TEXT_LIGHT     = {140, 120, 90, 255}
local TEXT_GOLD      = {215, 170, 55, 255}
local DIVIDER_GOLD   = {215, 170, 55, 255}
local BTN_GOLD_FROM  = {215, 170, 55, 255}
local BTN_GOLD_TO    = {185, 142, 35, 255}
local BTN_BORDER     = {165, 142, 95, 255}
local BTN_TEXT       = {65, 38, 10, 255}
local ROW_BG         = {238, 228, 208, 255}
local ROW_BORDER     = {195, 172, 130, 255}
local LABEL_BG_FROM  = {135, 95, 48, 255}
local LABEL_BG_TO    = {105, 68, 30, 255}
local LABEL_TEXT     = {255, 245, 215, 255}
local PLUS_BG        = {215, 170, 55, 255}
local PLUS_TEXT      = {255, 250, 220, 255}
local MINUS_BG       = {140, 120, 90, 255}
local MINUS_TEXT     = {255, 250, 220, 255}
local ADDED_COLOR    = {50, 160, 80, 255}
local PORTRAIT_BG    = {238, 228, 208, 255}
local PORTRAIT_BD    = {195, 172, 130, 255}

-- 属性定义
local STAT_DEFS = {
    { key = "vitality",     label = "体质", desc = "增加气血上限", icon = "♥" },
    { key = "intelligence", label = "灵力", desc = "增加法力和法攻", icon = "◆" },
    { key = "strength",     label = "力量", desc = "增加物理攻击", icon = "⚔" },
    { key = "agility",      label = "敏捷", desc = "增加速度", icon = "✧" },
    { key = "endurance",    label = "根骨", desc = "增加防御", icon = "●" },
}

-- ============================================================================
-- 获取剩余可分配点数
-- ============================================================================
local function GetFreePoints()
    return (player_.freePoints or 0) - tempUsed_
end

-- ============================================================================
-- 顶部标题横幅
-- ============================================================================
local function CreateTitleBanner()
    return UI.Panel {
        width = "100%",
        alignItems = "center",
        marginBottom = 6,
        children = {
            UI.Panel {
                width = "80%",
                height = 52,
                justifyContent = "center",
                alignItems = "center",
                backgroundGradient = {
                    type = "linear", direction = "to-bottom",
                    from = TITLE_BG_FROM, to = TITLE_BG_TO,
                },
                borderRadius = 6,
                borderWidth = 3,
                borderColor = TITLE_BORDER,
                boxShadow = {
                    { x = 0, y = 3, blur = 8, spread = 1, color = {0, 0, 0, 50} },
                    { x = 0, y = 1, blur = 2, spread = 0, color = {255, 240, 200, 40}, inset = true },
                },
                children = {
                    UI.Label {
                        text = "经典属性加点",
                        fontSize = 26,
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
                    -- 放弃未确认的加点
                    tempAdded_ = { vitality = 0, intelligence = 0, strength = 0, agility = 0, endurance = 0 }
                    tempUsed_ = 0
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
-- 角色头像 + 属性点总数
-- ============================================================================
local function CreateCharHeader()
    local elem = ElementConfig.GetElement(player_.element)
    local charImg = (player_.gender == "female") and GameConfig.Assets.CHAR_FEMALE or GameConfig.Assets.CHAR_MALE
    local freePoints = GetFreePoints()

    return UI.Panel {
        width = "100%",
        flexDirection = "row",
        alignItems = "center",
        paddingHorizontal = 16,
        paddingVertical = 10,
        gap = 14,
        children = {
            -- 角色头像
            UI.Panel {
                width = 80, height = 80,
                borderRadius = 12,
                borderWidth = 3,
                borderColor = PORTRAIT_BD,
                backgroundColor = PORTRAIT_BG,
                overflow = "hidden",
                boxShadow = {
                    { x = 0, y = 2, blur = 6, spread = 1, color = {0, 0, 0, 50} },
                },
                children = {
                    UI.Panel {
                        width = "100%", height = "100%",
                        backgroundImage = charImg,
                        backgroundFit = "cover",
                        pointerEvents = "none",
                    },
                },
            },
            -- 右侧信息
            UI.Panel {
                flex = 1,
                gap = 6,
                children = {
                    -- 名字 + 等级
                    UI.Panel {
                        flexDirection = "row",
                        alignItems = "center",
                        gap = 8,
                        children = {
                            UI.Label {
                                text = player_.name,
                                fontSize = 20,
                                fontColor = TEXT_DARK,
                                fontWeight = "bold",
                            },
                            UI.Label {
                                text = "Lv." .. player_.level,
                                fontSize = 16,
                                fontColor = TEXT_MID,
                            },
                        },
                    },
                    -- 门派
                    UI.Label {
                        text = elem and elem.fullName or "",
                        fontSize = 14,
                        fontColor = TEXT_LIGHT,
                    },
                    -- 可分配属性点
                    UI.Panel {
                        flexDirection = "row",
                        alignItems = "center",
                        gap = 8,
                        children = {
                            UI.Label {
                                text = "属性点:",
                                fontSize = 18,
                                fontColor = TEXT_DARK,
                                fontWeight = "bold",
                            },
                            UI.Label {
                                text = tostring(freePoints),
                                fontSize = 24,
                                fontColor = freePoints > 0 and TEXT_GOLD or TEXT_LIGHT,
                                fontWeight = "bold",
                            },
                        },
                    },
                },
            },
        },
    }
end

-- ============================================================================
-- 分隔线
-- ============================================================================
local function CreateDivider()
    return UI.Panel {
        width = "100%",
        flexDirection = "row",
        alignItems = "center",
        paddingHorizontal = 16,
        marginVertical = 8,
        gap = 10,
        children = {
            UI.Panel { flex = 1, height = 1.5, backgroundGradient = {
                type = "linear", direction = "to-right",
                from = {178, 158, 120, 0}, to = {178, 158, 120, 255},
            }},
            UI.Label { text = "◆", fontSize = 10, fontColor = DIVIDER_GOLD },
            UI.Label {
                text = "属性分配",
                fontSize = 16,
                fontColor = TEXT_MID,
                fontWeight = "bold",
            },
            UI.Label { text = "◆", fontSize = 10, fontColor = DIVIDER_GOLD },
            UI.Panel { flex = 1, height = 1.5, backgroundGradient = {
                type = "linear", direction = "to-right",
                from = {178, 158, 120, 255}, to = {178, 158, 120, 0},
            }},
        },
    }
end

-- ============================================================================
-- 单行属性加减
-- ============================================================================
local function CreateStatRow(def)
    local baseVal = player_[def.key] or 0
    local added = tempAdded_[def.key] or 0
    local freePoints = GetFreePoints()

    -- 加点按钮
    local function PlusButton()
        return UI.Panel {
            width = 40, height = 40,
            borderRadius = 20,
            backgroundColor = freePoints > 0 and PLUS_BG or {160, 155, 145, 255},
            justifyContent = "center",
            alignItems = "center",
            borderWidth = 2,
            borderColor = freePoints > 0 and {200, 175, 90, 255} or {140, 135, 125, 255},
            boxShadow = {
                { x = 0, y = 2, blur = 4, spread = 0, color = {0, 0, 0, 40} },
            },
            onClick = function()
                if GetFreePoints() > 0 then
                    tempAdded_[def.key] = (tempAdded_[def.key] or 0) + 1
                    tempUsed_ = tempUsed_ + 1
                    StatPointScene.RebuildUI()
                else
                    UI.Toast.Show("属性点不足", { variant = "info" })
                end
            end,
            children = {
                UI.Label {
                    text = "+",
                    fontSize = 22,
                    fontColor = freePoints > 0 and PLUS_TEXT or TEXT_LIGHT,
                    fontWeight = "bold",
                    textAlign = "center",
                },
            },
        }
    end

    -- 减点按钮
    local function MinusButton()
        local canMinus = added > 0
        return UI.Panel {
            width = 40, height = 40,
            borderRadius = 20,
            backgroundColor = canMinus and MINUS_BG or {160, 155, 145, 255},
            justifyContent = "center",
            alignItems = "center",
            borderWidth = 2,
            borderColor = canMinus and {160, 140, 110, 255} or {140, 135, 125, 255},
            boxShadow = {
                { x = 0, y = 2, blur = 4, spread = 0, color = {0, 0, 0, 40} },
            },
            onClick = function()
                if (tempAdded_[def.key] or 0) > 0 then
                    tempAdded_[def.key] = tempAdded_[def.key] - 1
                    tempUsed_ = tempUsed_ - 1
                    StatPointScene.RebuildUI()
                end
            end,
            children = {
                UI.Label {
                    text = "-",
                    fontSize = 22,
                    fontColor = canMinus and MINUS_TEXT or TEXT_LIGHT,
                    fontWeight = "bold",
                    textAlign = "center",
                },
            },
        }
    end

    return UI.Panel {
        width = "100%",
        flexDirection = "row",
        alignItems = "center",
        backgroundColor = ROW_BG,
        borderRadius = 10,
        borderWidth = 1.5,
        borderColor = ROW_BORDER,
        paddingVertical = 10,
        paddingLeft = 10,
        paddingRight = 18,
        marginBottom = 10,
        marginHorizontal = 14,
        gap = 8,
        children = {
            -- 属性名标牌 (仿古风卷轴标签)
            UI.Panel {
                width = 70, height = 40,
                justifyContent = "center",
                alignItems = "center",
                backgroundGradient = {
                    type = "linear", direction = "to-bottom",
                    from = LABEL_BG_FROM, to = LABEL_BG_TO,
                },
                borderRadius = 6,
                borderWidth = 1.5,
                borderColor = {195, 165, 100, 255},
                boxShadow = {
                    { x = 0, y = 1, blur = 3, spread = 0, color = {0, 0, 0, 30} },
                },
                children = {
                    UI.Label {
                        text = def.label,
                        fontSize = 18,
                        fontColor = LABEL_TEXT,
                        fontWeight = "bold",
                        textAlign = "center",
                        textShadow = { offsetX = 0, offsetY = 1, blur = 2, color = {0, 0, 0, 100} },
                    },
                },
            },
            -- 当前属性值
            UI.Panel {
                flex = 1,
                alignItems = "center",
                gap = 2,
                children = {
                    UI.Panel {
                        flexDirection = "row",
                        alignItems = "center",
                        gap = 4,
                        children = {
                            UI.Label {
                                text = tostring(baseVal),
                                fontSize = 20,
                                fontColor = TEXT_DARK,
                                fontWeight = "bold",
                            },
                            added > 0 and UI.Label {
                                text = "+" .. added,
                                fontSize = 16,
                                fontColor = ADDED_COLOR,
                                fontWeight = "bold",
                            } or UI.Panel { width = 0, height = 0 },
                        },
                    },
                    UI.Label {
                        text = def.desc,
                        fontSize = 11,
                        fontColor = TEXT_LIGHT,
                    },
                },
            },
            -- 加减按钮
            MinusButton(),
            PlusButton(),
        },
    }
end

-- ============================================================================
-- 底部确认/重置按钮
-- ============================================================================
local function CreateBottomButtons()
    local hasChanges = tempUsed_ > 0

    local function ActionButton(text, isPrimary, onClickFn)
        return UI.Panel {
            flex = 1,
            height = 48,
            justifyContent = "center",
            alignItems = "center",
            backgroundGradient = {
                type = "linear", direction = "to-bottom",
                from = isPrimary and BTN_GOLD_FROM or {200, 195, 185, 255},
                to   = isPrimary and BTN_GOLD_TO or {175, 170, 160, 255},
            },
            borderRadius = 24,
            borderWidth = 2.5,
            borderColor = isPrimary and BTN_BORDER or {155, 150, 140, 255},
            boxShadow = {
                { x = 0, y = 3, blur = 6, spread = 1, color = {0, 0, 0, 50} },
                { x = 0, y = 1, blur = 3, spread = 0, color = {255, 255, 220, isPrimary and 60 or 20}, inset = true },
            },
            onClick = onClickFn,
            children = {
                UI.Label {
                    text = text,
                    fontSize = 20,
                    fontColor = isPrimary and BTN_TEXT or TEXT_MID,
                    fontWeight = "bold",
                    textShadow = isPrimary and { offsetX = 0, offsetY = 1, blur = 2, color = {255, 255, 240, 80} } or nil,
                },
            },
        }
    end

    return UI.Panel {
        width = "100%",
        flexDirection = "row",
        paddingHorizontal = 20,
        gap = 16,
        marginTop = 14,
        marginBottom = 12,
        children = {
            ActionButton("重置", false, function()
                tempAdded_ = { vitality = 0, intelligence = 0, strength = 0, agility = 0, endurance = 0 }
                tempUsed_ = 0
                StatPointScene.RebuildUI()
                UI.Toast.Show("已重置加点", { variant = "info" })
            end),
            ActionButton("确认加点", hasChanges, function()
                if tempUsed_ <= 0 then
                    UI.Toast.Show("还没有分配属性点", { variant = "info" })
                    return
                end
                -- 收集非零加点
                local stats = {}
                for _, def in ipairs(STAT_DEFS) do
                    local add = tempAdded_[def.key] or 0
                    if add > 0 then stats[def.key] = add end
                end
                ActionClient.StatAllocate(stats, function(ok, msg)
                    if ok then
                        -- 清空临时缓存
                        tempAdded_ = { vitality = 0, intelligence = 0, strength = 0, agility = 0, endurance = 0 }
                        tempUsed_ = 0
                        StatPointScene.RebuildUI()
                        UI.Toast.Show("加点成功！属性已提升", { variant = "success" })
                    else
                        UI.Toast.Show(msg or "加点失败", { variant = "error" })
                    end
                end)
            end),
        },
    }
end

-- ============================================================================
-- 构建完整 UI
-- ============================================================================
function StatPointScene.RebuildUI()
    player_ = PlayerData.GetPlayer()
    if not player_ then return end

    -- 属性行
    local statRows = {}
    for _, def in ipairs(STAT_DEFS) do
        table.insert(statRows, CreateStatRow(def))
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
                                            -- 标题横幅
                                            CreateTitleBanner(),
                                            -- 角色头像 + 属性点
                                            CreateCharHeader(),
                                            -- 分隔线
                                            CreateDivider(),
                                            -- 属性加点列表
                                            UI.Panel {
                                                width = "100%",
                                                flex = 1,
                                                justifyContent = "center",
                                                paddingTop = 4,
                                                children = statRows,
                                            },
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
function StatPointScene.OnEnter()
    print("[StatPointScene] Enter")
    player_ = PlayerData.GetPlayer()
    if not player_ then
        GameState.ChangeState("LOGIN")
        return
    end
    -- 重置临时加点
    tempAdded_ = { vitality = 0, intelligence = 0, strength = 0, agility = 0, endurance = 0 }
    tempUsed_ = 0
    StatPointScene.RebuildUI()
end

function StatPointScene.OnExit()
    print("[StatPointScene] Exit")
    root_ = nil
end

function StatPointScene.OnUpdate(dt) end

return StatPointScene

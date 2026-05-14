-- ============================================================================
-- BagScene.lua - 背包界面（弹窗风格）
-- 布局: 标题栏 → 装备穿戴(装备环绕角色) → 背包区域(5列网格+分页) → 底栏
-- 参考: 问道风格 装备围绕角色立绘，下方背包网格
-- ============================================================================

local UI = require("urhox-libs/UI")
local GameConfig = require "Config.GameConfig"
local ElementConfig = require "Config.ElementConfig"
local ItemData = require "Systems.ItemData"
local InventoryManager = require "Systems.InventoryManager"
local PlayerData = require "Core.PlayerData"
local AssetHelper = require "Core.AssetHelper"
local ActionClient = require "network.ActionClient"
local PetManager = require "Systems.PetManager"

local C = GameConfig.Colors
local S = GameConfig.Sizes

---@class BagScene
BagScene = {}

local root_ = nil
local player_ = nil
local detailModal_ = nil

-- 背包分页: 1~3
local bagPage_ = 1
local CELLS_PER_PAGE = 15
local BAG_COLS = 5

-- ============================================================================
-- 配色（深棕仙侠风 弹窗）
-- ============================================================================
local PANEL_BG        = {228, 215, 188, 255}
local PANEL_BORDER    = {135, 95, 48, 255}
local TITLE_BG        = {118, 78, 35, 255}
local TITLE_BORDER    = {90, 58, 25, 255}
local TITLE_TEXT      = {255, 245, 218, 255}
local CLOSE_BG        = {195, 55, 35, 255}
local CLOSE_BORDER    = {220, 80, 50, 255}
local TEXT_DARK       = {42, 28, 15, 255}
local TEXT_BROWN      = {88, 58, 32, 255}
local TEXT_LIGHT      = {255, 248, 228, 255}
local TEXT_GREEN      = {50, 180, 50, 255}
local DIVIDER_COLOR   = {195, 172, 130, 255}

-- 装备区
local EQUIP_AREA_BG      = {85, 58, 28, 255}
local EQUIP_AREA_BORDER  = {155, 115, 55, 255}
local EQUIP_SLOT_BG      = {155, 115, 65, 255}
local EQUIP_SLOT_BORDER  = {195, 155, 85, 255}
local EQUIP_SLOT_EMPTY   = {120, 85, 45, 200}
local EQUIP_LABEL_COLOR  = {225, 205, 165, 255}
local AVATAR_FRAME_BG    = {65, 42, 22, 220}
local AVATAR_FRAME_BORDER= {165, 130, 70, 255}

-- 背包区
local BAG_AREA_BG        = {105, 72, 38, 255}
local BAG_AREA_BORDER    = {145, 105, 55, 255}
local BAG_SLOT_BG        = {155, 115, 65, 255}
local BAG_SLOT_EMPTY_BG  = {125, 88, 48, 180}
local PAGE_TAB_BG        = {80, 55, 30, 220}
local PAGE_TAB_ACT       = {160, 110, 40, 255}
local CURRENCY_BG        = {75, 52, 28, 240}

-- 按钮
local BTN_GOLD_BG     = {215, 170, 55, 255}
local BTN_GOLD_BORDER = {185, 142, 35, 255}
local BTN_BROWN_BG    = {135, 92, 50, 255}
local BTN_BROWN_BORDER= {105, 68, 32, 255}

-- 统一尺寸
local FONT_TITLE   = 18
local FONT_SECTION = 12
local FONT_BODY    = 11
local FONT_SMALL   = 10
local TITLE_H      = 36
local EQUIP_ICON   = 72  -- 竖屏适配：缩小
local BAG_CELL     = 48  -- 竖屏适配：缩小

-- 公用阴影 & 渐变
local GOLD_GLOW = { x = 0, y = 0, blur = 6, spread = 1, color = {195, 155, 55, 60} }
local INSET_SHADOW = { x = 0, y = 2, blur = 4, spread = 0, color = {0, 0, 0, 60}, inset = true }
local INSET_HIGHLIGHT = { x = 0, y = -1, blur = 3, spread = 0, color = {255, 240, 200, 40}, inset = true }

-- ============================================================================
-- 辅助
-- ============================================================================
local function GetCurrentMapBg()
    local MapConfig = require "Config.MapConfig"
    local p = PlayerData.GetPlayer()
    local mapId = (p and p.location and p.location.map) or "starter_village"
    local mapData = MapConfig.GetMap(mapId)
    if mapData and mapData.bg then return mapData.bg end
    return GameConfig.Assets.SCENE_VILLAGE
end

local function ShowToast(msg, variant)
    UI.Toast.Show(msg, { variant = variant or "info" })
end

-- ============================================================================
-- 装饰分隔线（◇ 标题 ◇）
-- ============================================================================
local function CreateSectionHeader(title)
    -- 精致木质横幅（仙侠风，双层边框 + 渐变 + 内阴影）
    local lineColor = {165, 130, 65, 160}
    return UI.Panel {
        width = "100%",
        flexDirection = "row",
        alignItems = "center",
        justifyContent = "center",
        marginVertical = 1,
        children = {
            -- 左装饰线（双线 + 渐变淡化）
            UI.Panel {
                flex = 1, height = 3,
                backgroundGradient = {
                    type = "linear", direction = "to-right",
                    from = {165, 130, 65, 0}, to = {165, 130, 65, 180},
                },
                borderRadius = 1.5,
            },
            -- 小菱形装饰
            UI.Label { text = "\u{25C6}", fontSize = 8, fontColor = {195, 160, 80, 200}, marginHorizontal = 2 },
            -- 中间横幅（渐变背景 + 双层边框感）
            UI.Panel {
                paddingHorizontal = 16,
                paddingVertical = 4,
                backgroundGradient = {
                    type = "linear", direction = "to-bottom",
                    from = {120, 85, 40, 255}, to = {75, 50, 22, 255},
                },
                borderRadius = 5,
                borderWidth = 1.5,
                borderColor = {195, 160, 80, 255},
                boxShadow = {
                    { x = 0, y = 1, blur = 4, spread = 0, color = {0, 0, 0, 80} },
                    { x = 0, y = -1, blur = 2, spread = 0, color = {255, 230, 180, 50}, inset = true },
                },
                children = {
                    UI.Label {
                        text = title,
                        fontSize = FONT_SECTION,
                        fontColor = {255, 240, 200, 255},
                        fontWeight = "bold",
                    },
                },
            },
            -- 小菱形装饰
            UI.Label { text = "\u{25C6}", fontSize = 8, fontColor = {195, 160, 80, 200}, marginHorizontal = 2 },
            -- 右装饰线（双线 + 渐变淡化）
            UI.Panel {
                flex = 1, height = 3,
                backgroundGradient = {
                    type = "linear", direction = "to-left",
                    from = {165, 130, 65, 0}, to = {165, 130, 65, 180},
                },
                borderRadius = 1.5,
            },
        },
    }
end

-- ============================================================================
-- 标题栏
-- ============================================================================
local function CreateTitleBar()
    return UI.Panel {
        width = "100%",
        height = TITLE_H,
        flexDirection = "row",
        alignItems = "center",
        justifyContent = "center",
        backgroundGradient = {
            type = "linear", direction = "to-bottom",
            from = {145, 100, 45, 255}, to = {90, 58, 25, 255},
        },
        borderBottomWidth = 3,
        borderColor = {195, 155, 75, 255},
        borderTopLeftRadius = 12,
        borderTopRightRadius = 12,
        boxShadow = {
            { x = 0, y = 2, blur = 6, spread = 0, color = {0, 0, 0, 60} },
            { x = 0, y = -1, blur = 2, spread = 0, color = {255, 230, 170, 40}, inset = true },
        },
        children = {
            -- 左装饰
            UI.Label { text = "\u{2726}", fontSize = 12, fontColor = {215, 185, 110, 180}, marginRight = 8 },
            UI.Label {
                text = "装备穿戴",
                fontSize = FONT_TITLE,
                fontColor = TITLE_TEXT,
                fontWeight = "bold",
            },
            -- 右装饰
            UI.Label { text = "\u{2726}", fontSize = 12, fontColor = {215, 185, 110, 180}, marginLeft = 8 },
            -- 关闭按钮
            UI.Panel {
                position = "absolute",
                right = 6, top = 6,
                width = 32, height = 32,
                justifyContent = "center",
                alignItems = "center",
                borderRadius = 16,
                backgroundGradient = {
                    type = "linear", direction = "to-bottom",
                    from = {215, 65, 40, 255}, to = {165, 35, 20, 255},
                },
                borderWidth = 1.5,
                borderColor = {240, 100, 70, 200},
                boxShadow = {
                    { x = 0, y = 1, blur = 3, spread = 0, color = {0, 0, 0, 60} },
                },
                onClick = function()
                    GameState.ChangeState("MAIN_SCENE")
                end,
                children = {
                    UI.Label { text = "X", fontSize = 14, fontColor = {255,255,255,255}, fontWeight = "bold" },
                },
            },
        },
    }
end

-- ============================================================================
-- 单个装备槽
-- ============================================================================
local function CreateEquipSlot(slotKey, size)
    size = size or EQUIP_ICON
    local equipment = InventoryManager.GetEquipment() or {}
    local equip = equipment[slotKey]
    local slotName = ItemData.SlotNames[slotKey] or slotKey

    local hasEquip = equip ~= nil
    local qualityColor = hasEquip and ItemData.GetQualityColor(equip.quality or 1) or EQUIP_SLOT_BORDER
    local displayIcon = hasEquip and (equip.icon or "") or (ItemData.SlotIcons[slotKey] or "")

    -- 装备槽边框颜色（有装备用品质色，无装备用深金边框）
    local borderCol = hasEquip and qualityColor or {165, 125, 60, 255}

    return UI.Panel {
        alignItems = "center",
        gap = 2,
        children = {
            -- 装备槽（厚边框 + 深底色 + 内凹阴影）
            UI.Panel {
                width = size, height = size,
                borderRadius = 10,
                borderWidth = 3,
                borderColor = borderCol,
                backgroundGradient = hasEquip and {
                    type = "linear", direction = "to-bottom",
                    from = {160, 120, 65, 255}, to = {110, 78, 38, 255},
                } or {
                    type = "linear", direction = "to-bottom",
                    from = {120, 88, 48, 240}, to = {80, 55, 28, 240},
                },
                justifyContent = "center",
                alignItems = "center",
                overflow = "hidden",
                boxShadow = {
                    { x = 0, y = 2, blur = 4, spread = 1, color = {0, 0, 0, 70} },
                    { x = 0, y = 2, blur = 5, spread = 0, color = {0, 0, 0, 60}, inset = true },
                    { x = 0, y = -1, blur = 3, spread = 0, color = {255, 230, 180, 35}, inset = true },
                },
                onClick = function()
                    if hasEquip then
                        BagScene.ShowEquipDetail(slotKey)
                    else
                        ShowToast(slotName .. "：未装备", "info")
                    end
                end,
                children = {
                    UI.Panel {
                        width = size - 12, height = size - 12,
                        backgroundImage = displayIcon,
                        backgroundFit = "contain",
                        opacity = hasEquip and 1.0 or 0.35,
                    },
                },
            },
            -- 名称标签
            UI.Label {
                text = hasEquip and (equip.name or slotName) or slotName,
                fontSize = FONT_SMALL,
                fontColor = hasEquip and qualityColor or EQUIP_LABEL_COLOR,
                fontWeight = "bold",
                textAlign = "center",
                numberOfLines = 1,
            },
        },
    }
end

-- ============================================================================
-- 装备穿戴区域（角色居中，装备环绕）
-- ============================================================================
local function CreateEquipArea()
    local p = player_
    local charImg = (p.gender == "female") and GameConfig.Assets.CHAR_FEMALE or GameConfig.Assets.CHAR_MALE
    local elem = ElementConfig.GetElement(p.element)

    return UI.Panel {
        width = "100%",
        backgroundGradient = {
            type = "linear", direction = "to-bottom",
            from = {115, 82, 42, 255}, to = {78, 52, 25, 255},
        },
        borderRadius = 10,
        borderWidth = 3,
        borderColor = {175, 135, 65, 255},
        marginHorizontal = 4,
        marginTop = 2,
        paddingHorizontal = 5,
        paddingVertical = 4,
        gap = 2,
        boxShadow = {
            { x = 0, y = 2, blur = 8, spread = 1, color = {0, 0, 0, 60} },
            { x = 0, y = 2, blur = 5, spread = 0, color = {0, 0, 0, 40}, inset = true },
            { x = 0, y = -1, blur = 3, spread = 0, color = {255, 230, 170, 25}, inset = true },
        },
        children = {
            -- 装备网格内框
            UI.Panel {
                width = "100%",
                backgroundColor = {55, 38, 18, 160},
                borderRadius = 8,
                borderWidth = 2,
                borderColor = {120, 88, 42, 220},
                padding = 6,
                gap = 4,
                boxShadow = {
                    { x = 0, y = 3, blur = 6, spread = 0, color = {0, 0, 0, 60}, inset = true },
                    { x = 0, y = -1, blur = 2, spread = 0, color = {255, 230, 180, 15}, inset = true },
                },
                children = {
                    -- 上部：左(头盔,武器) | 立绘 | 右(衣服,腰带)
                    UI.Panel {
                        width = "100%",
                        flexDirection = "row",
                        alignItems = "flex-start",
                        justifyContent = "space-between",
                        paddingHorizontal = 4,
                        children = {
                            -- 左列
                            UI.Panel {
                                gap = 4,
                                alignItems = "center",
                                children = {
                                    CreateEquipSlot("helmet"),
                                    CreateEquipSlot("weapon"),
                                },
                            },
                            -- 中间角色立绘
                            UI.Panel {
                                alignItems = "center",
                                justifyContent = "center",
                                gap = 0,
                                children = {
                                    UI.Panel {
                                        marginTop = -6,
                                        paddingHorizontal = 14,
                                        paddingVertical = 3,
                                        backgroundGradient = {
                                            type = "linear", direction = "to-bottom",
                                            from = {110, 80, 38, 240}, to = {70, 48, 22, 240},
                                        },
                                        borderRadius = 4,
                                        borderWidth = 1,
                                        borderColor = {175, 140, 75, 200},
                                        children = {
                                            UI.Label {
                                                text = p.name .. "  Lv." .. p.level,
                                                fontSize = FONT_SMALL,
                                                fontColor = {255, 240, 200, 255},
                                                fontWeight = "bold",
                                                textAlign = "center",
                                            },
                                        },
                                    },
                                    UI.Panel {
                                        width = 130,
                                        height = 160,
                                        marginHorizontal = -10,
                                        marginBottom = -12,
                                        justifyContent = "center",
                                        alignItems = "center",
                                        children = {
                                            UI.Panel {
                                                width = "100%", height = "100%",
                                                backgroundImage = charImg,
                                                backgroundFit = "contain",
                                            },
                                        },
                                    },
                                },
                            },
                            -- 右列
                            UI.Panel {
                                gap = 4,
                                alignItems = "center",
                                children = {
                                    CreateEquipSlot("armor"),
                                    CreateEquipSlot("waist"),
                                },
                            },
                        },
                    },
                    -- 下部：项链 玉佩 鞋子 手镯 一整行
                    UI.Panel {
                        width = "100%",
                        flexDirection = "row",
                        justifyContent = "space-between",
                        paddingHorizontal = 4,
                        marginTop = 2,
                        children = {
                            CreateEquipSlot("necklace"),
                            CreateEquipSlot("jade_pendant"),
                            CreateEquipSlot("shoes"),
                            CreateEquipSlot("bracelet"),
                        },
                    },
                },
            },
        },
    }
end

-- ============================================================================
-- 背包区域 - 分页标签 + 网格
-- ============================================================================

local function CreatePageTabs()
    local p = PlayerData.GetPlayer()
    local totalSlots = (GameConfig.Game.BAG_SLOTS or 50) + (p and p.extraBagSlots or 0)
    local totalPages = math.max(1, math.ceil(totalSlots / CELLS_PER_PAGE))
    local labels = { "一", "二", "三", "四", "五" }
    local children = {}
    for i = 1, totalPages do
        local isActive = (bagPage_ == i)
        table.insert(children, UI.Panel {
            flex = 1, height = 28,
            justifyContent = "center",
            alignItems = "center",
            backgroundGradient = isActive and {
                type = "linear", direction = "to-bottom",
                from = {200, 155, 60, 255}, to = {155, 110, 35, 255},
            } or {
                type = "linear", direction = "to-bottom",
                from = {90, 62, 32, 200}, to = {65, 45, 22, 220},
            },
            borderRadius = 6,
            borderWidth = isActive and 2 or 1.5,
            borderColor = isActive and {220, 180, 80, 255} or {110, 78, 40, 180},
            boxShadow = isActive and {
                { x = 0, y = 1, blur = 4, spread = 0, color = {0, 0, 0, 50} },
                { x = 0, y = -1, blur = 2, spread = 0, color = {255, 240, 200, 40}, inset = true },
            } or {
                { x = 0, y = 1, blur = 3, spread = 0, color = {0, 0, 0, 40}, inset = true },
            },
            onClick = function()
                bagPage_ = i
                BagScene.RebuildUI()
            end,
            children = {
                UI.Label {
                    text = labels[i] or tostring(i),
                    fontSize = FONT_BODY,
                    fontColor = isActive and {255, 248, 220, 255} or {160, 135, 95, 200},
                    fontWeight = isActive and "bold" or "normal",
                },
            },
        })
    end

    return UI.Panel {
        width = "100%",
        flexDirection = "row",
        backgroundGradient = {
            type = "linear", direction = "to-bottom",
            from = {65, 45, 22, 240}, to = {48, 32, 15, 250},
        },
        borderRadius = 8,
        borderWidth = 2,
        borderColor = {120, 88, 42, 220},
        padding = 4,
        gap = 3,
        boxShadow = {
            { x = 0, y = 2, blur = 4, spread = 0, color = {0, 0, 0, 50}, inset = true },
        },
        children = children,
    }
end

local function CreateBagGrid()
    local bagItems = InventoryManager.GetBagItems() or {}
    local startIdx = (bagPage_ - 1) * CELLS_PER_PAGE + 1

    -- 构建网格行（4行 × 5列）
    local rowCount = math.ceil(CELLS_PER_PAGE / BAG_COLS)
    local rows = {}

    for r = 0, rowCount - 1 do
        local rowChildren = {}
        for c = 1, BAG_COLS do
            local bagIdx = startIdx + r * BAG_COLS + (c - 1)
            local slot = bagItems[bagIdx]

            if slot then
                local item = InventoryManager.GetSlotItem(slot)
                local qty = slot.qty or 1
                local qualityColor = ItemData.GetQualityColor(item.quality or 1)

                local qtyBadge = nil
                if qty > 1 then
                    qtyBadge = UI.Panel {
                        position = "absolute",
                        right = 1, bottom = 1,
                        paddingHorizontal = 4,
                        paddingVertical = 1,
                        borderRadius = 4,
                        backgroundGradient = {
                            type = "linear", direction = "to-bottom",
                            from = {0, 0, 0, 140}, to = {0, 0, 0, 200},
                        },
                        children = {
                            UI.Label {
                                text = tostring(qty),
                                fontSize = 10,
                                fontColor = {255, 255, 255, 255},
                                fontWeight = "bold",
                            },
                        },
                    }
                end

                table.insert(rowChildren, UI.Panel {
                    flex = 1,
                    aspectRatio = 1,
                    borderRadius = 8,
                    borderWidth = 3,
                    borderColor = qualityColor,
                    backgroundGradient = {
                        type = "linear", direction = "to-bottom",
                        from = {155, 115, 62, 255}, to = {105, 72, 35, 255},
                    },
                    justifyContent = "center",
                    alignItems = "center",
                    overflow = "hidden",
                    boxShadow = {
                        { x = 0, y = 2, blur = 4, spread = 1, color = {0, 0, 0, 60} },
                        { x = 0, y = 2, blur = 4, spread = 0, color = {0, 0, 0, 50}, inset = true },
                        { x = 0, y = -1, blur = 2, spread = 0, color = {255, 230, 180, 30}, inset = true },
                    },
                    onClick = function()
                        BagScene.ShowItemDetail(bagIdx)
                    end,
                    children = {
                        UI.Panel {
                            width = "75%", height = "75%",
                            backgroundImage = item.icon or "",
                            backgroundFit = "contain",
                        },
                        qtyBadge,
                    },
                })
            else
                -- 空格子（正方形，凹陷效果）
                table.insert(rowChildren, UI.Panel {
                    flex = 1,
                    aspectRatio = 1,
                    borderRadius = 8,
                    borderWidth = 2.5,
                    borderColor = {140, 100, 50, 200},
                    backgroundGradient = {
                        type = "linear", direction = "to-bottom",
                        from = {95, 65, 32, 220}, to = {70, 48, 25, 240},
                    },
                    boxShadow = {
                        { x = 0, y = 2, blur = 5, spread = 0, color = {0, 0, 0, 70}, inset = true },
                        { x = 0, y = -1, blur = 2, spread = 0, color = {255, 230, 180, 15}, inset = true },
                    },
                })
            end
        end

        table.insert(rows, UI.Panel {
            width = "100%",
            flexDirection = "row",
            gap = 4,
            children = rowChildren,
        })
    end

    local gridChildren = {}
    for _, row in ipairs(rows) do
        table.insert(gridChildren, row)
    end

    return UI.Panel {
        width = "100%",
        gap = 3,
        children = gridChildren,
    }
end

local function CreateBottomBar()
    local p = player_
    local used, total = InventoryManager.GetBagUsage()
    -- total 来自 GetBagUsage 已包含 extraBagSlots
    local totalSlots = total

    local children = {
        -- 金币
        AssetHelper.CreateCurrencyLabel("gold", p.money.gold, { fontSize = FONT_SMALL, iconSize = 16 }),
        -- 银币
        AssetHelper.CreateCurrencyLabel("silver", p.money.silver, { fontSize = FONT_SMALL, iconSize = 16 }),
        -- 铜币
        AssetHelper.CreateCurrencyLabel("copper", p.money.copper, { fontSize = FONT_SMALL, iconSize = 16 }),

        -- 弹性空间
        UI.Panel { flex = 1 },

        -- 容量
        UI.Label {
            text = used .. "/" .. totalSlots,
            fontSize = FONT_SMALL,
            fontColor = {175, 150, 110, 200},
        },

        -- 扩容按钮
        UI.Panel {
            paddingHorizontal = 10,
            paddingVertical = 5,
            backgroundGradient = {
                type = "linear", direction = "to-bottom",
                from = {200, 160, 80, 240}, to = {170, 130, 60, 240},
            },
            borderRadius = 6,
            borderWidth = 1,
            borderColor = {200, 180, 100, 200},
            boxShadow = {
                { x = 0, y = 1, blur = 3, spread = 0, color = {0, 0, 0, 40} },
            },
            onClick = function()
                ActionClient.ExpandBag(function(ok, msg)
                    ShowToast(msg, ok and "success" or "error")
                    if ok then BagScene.RebuildUI() end
                end)
            end,
            children = {
                UI.Label {
                    text = "扩容",
                    fontSize = FONT_BODY,
                    fontColor = TEXT_DARK,
                    fontWeight = "bold",
                },
            },
        },

        -- 整理按钮
        UI.Panel {
            paddingHorizontal = 14,
            paddingVertical = 5,
            backgroundGradient = {
                type = "linear", direction = "to-bottom",
                from = {100, 155, 145, 240}, to = {60, 115, 110, 240},
            },
            borderRadius = 6,
            borderWidth = 1,
            borderColor = {130, 185, 175, 200},
            boxShadow = {
                { x = 0, y = 1, blur = 3, spread = 0, color = {0, 0, 0, 40} },
            },
            onClick = function()
                ActionClient.SortBag(function(ok, msg)
                    ShowToast(ok and "背包已整理" or (msg or "整理失败"), ok and "success" or "error")
                    BagScene.RebuildUI()
                end)
            end,
            children = {
                UI.Label {
                    text = "整理",
                    fontSize = FONT_BODY,
                    fontColor = TEXT_LIGHT,
                    fontWeight = "bold",
                },
            },
        },
    }

    return UI.Panel {
        width = "100%",
        height = 36,
        flexDirection = "row",
        alignItems = "center",
        backgroundGradient = {
            type = "linear", direction = "to-bottom",
            from = {85, 60, 30, 250}, to = {60, 40, 20, 255},
        },
        borderBottomLeftRadius = 8,
        borderBottomRightRadius = 8,
        borderTopWidth = 1.5,
        borderColor = {135, 100, 50, 200},
        paddingHorizontal = 10,
        gap = 8,
        children = children,
    }
end

local function CreateBackpackSection()
    local used, total = InventoryManager.GetBagUsage()

    return UI.Panel {
        width = "100%",
        flex = 1,
        backgroundGradient = {
            type = "linear", direction = "to-bottom",
            from = {115, 82, 42, 255}, to = {78, 52, 25, 255},
        },
        borderRadius = 10,
        borderWidth = 3,
        borderColor = {175, 135, 65, 255},
        marginHorizontal = 4,
        marginTop = 2,
        marginBottom = 2,
        paddingHorizontal = 5,
        paddingVertical = 4,
        gap = 3,
        boxShadow = {
            { x = 0, y = 2, blur = 8, spread = 1, color = {0, 0, 0, 60} },
            { x = 0, y = 2, blur = 5, spread = 0, color = {0, 0, 0, 40}, inset = true },
            { x = 0, y = -1, blur = 3, spread = 0, color = {255, 230, 170, 25}, inset = true },
        },
        children = {
            -- 标题
            CreateSectionHeader("背包区域"),
            -- 背包网格内框
            UI.Panel {
                width = "100%",
                backgroundColor = {55, 38, 18, 160},
                borderRadius = 8,
                borderWidth = 2,
                borderColor = {120, 88, 42, 220},
                padding = 5,
                gap = 4,
                boxShadow = {
                    { x = 0, y = 3, blur = 6, spread = 0, color = {0, 0, 0, 60}, inset = true },
                    { x = 0, y = -1, blur = 2, spread = 0, color = {255, 230, 180, 15}, inset = true },
                },
                children = {
                    -- 分页标签
                    CreatePageTabs(),
                    -- 网格
                    CreateBagGrid(),
                },
            },
        },
    }
end

-- ============================================================================
-- 物品详情弹窗
-- ============================================================================

local function FormatStatValue(statKey, value)
    if statKey == "critRate" then
        return string.format("%.1f%%", value * 100)
    elseif statKey == "critDmg" then
        return string.format("%.0f%%", value * 100)
    else
        return tostring(math.floor(value))
    end
end

local function CreateStatSectionTitle(title)
    return UI.Panel {
        width = "100%",
        flexDirection = "row",
        alignItems = "center",
        marginTop = 8,
        marginBottom = 2,
        paddingHorizontal = 6,
        gap = 6,
        children = {
            UI.Panel { width = 3, height = 14, backgroundColor = C.GOLD_PRIMARY, borderRadius = 2 },
            UI.Label {
                text = title,
                fontSize = FONT_BODY,
                fontColor = C.TEXT_GOLD,
                fontWeight = "bold",
            },
        },
    }
end

local function CreateStatRow(label, value, opts)
    opts = opts or {}
    return UI.Panel {
        width = "100%",
        flexDirection = "row",
        justifyContent = "space-between",
        alignItems = "center",
        paddingVertical = 4,
        paddingHorizontal = 10,
        borderBottomWidth = 1,
        borderColor = {80, 60, 40, 40},
        children = {
            UI.Label {
                text = label,
                fontSize = FONT_BODY,
                fontColor = opts.labelColor or {180, 160, 130, 255},
            },
            UI.Label {
                text = tostring(value),
                fontSize = FONT_BODY,
                fontColor = opts.valueColor or {240, 220, 180, 255},
                fontWeight = "bold",
            },
        },
    }
end

local function CreateQualityStars(quality)
    local starCount = math.min(quality or 1, 6)
    local stars = {}
    local starColor = quality >= 5 and {255, 120, 40, 255} or {255, 210, 80, 255}
    for _ = 1, starCount do
        table.insert(stars, UI.Label { text = "\u{2605}", fontSize = 18, fontColor = starColor })
    end
    for _ = starCount + 1, 6 do
        table.insert(stars, UI.Label { text = "\u{2606}", fontSize = 18, fontColor = {120, 100, 70, 100} })
    end
    return UI.Panel {
        width = "100%",
        flexDirection = "row",
        justifyContent = "center",
        gap = 3,
        paddingVertical = 4,
        backgroundColor = {50, 35, 20, 60},
        borderRadius = 4,
        children = stars,
    }
end

local function BuildEquipStatPanel(equip)
    local rows = {}

    -- 基础属性
    local hasBase = false
    for _ in pairs(equip.stats or {}) do hasBase = true; break end

    if hasBase then
        table.insert(rows, CreateStatSectionTitle("基础属性"))
        for k, v in pairs(equip.stats or {}) do
            local statName = ItemData.StatNames[k] or k
            local bonusVal = 0
            for _, b in ipairs(equip.bonusStats or {}) do
                if b.stat == k then bonusVal = bonusVal + b.value end
            end
            local totalVal = v + bonusVal
            if bonusVal > 0 then
                local valStr = FormatStatValue(k, totalVal)
                table.insert(rows, CreateStatRow(
                    statName, valStr .. " (+" .. math.floor(bonusVal) .. ")",
                    { valueColor = {120, 240, 120, 255} }
                ))
            else
                table.insert(rows, CreateStatRow(statName, FormatStatValue(k, v)))
            end
        end
    end

    -- 附加词条
    local extraBonus = {}
    for _, b in ipairs(equip.bonusStats or {}) do
        local inBase = false
        for k in pairs(equip.stats or {}) do
            if k == b.stat then inBase = true; break end
        end
        if not inBase then table.insert(extraBonus, b) end
    end

    if #extraBonus > 0 then
        table.insert(rows, CreateStatSectionTitle("附加属性"))
        for _, b in ipairs(extraBonus) do
            local statName = ItemData.StatNames[b.stat] or b.stat
            table.insert(rows, CreateStatRow(
                statName, "+" .. FormatStatValue(b.stat, b.value),
                { valueColor = {120, 240, 120, 255} }
            ))
        end
    end

    -- 元素
    if equip.element then
        local elem = ElementConfig.GetElement(equip.element)
        if elem then
            table.insert(rows, CreateStatSectionTitle("元素相性"))
            table.insert(rows, CreateStatRow("元素属性", elem.fullName, { valueColor = elem.color }))
        end
    end

    -- 强化等级
    if (equip.enhanceLevel or 0) > 0 then
        table.insert(rows, CreateStatSectionTitle("强化信息"))
        table.insert(rows, CreateStatRow("强化等级", "+" .. equip.enhanceLevel, { valueColor = {255, 210, 80, 255} }))
    end

    return UI.Panel {
        width = "100%",
        backgroundColor = {45, 32, 20, 200},
        borderRadius = 6,
        paddingVertical = 4,
        paddingHorizontal = 2,
        children = rows,
    }
end

function BagScene.ShowItemDetail(bagIndex)
    local p = PlayerData.GetPlayer()
    if not p then return end
    local slot = p.bag[bagIndex]
    if not slot then return end

    local item = InventoryManager.GetSlotItem(slot)
    local qty = slot.qty or 1

    -- 兼容旧数据：如果 type/effect 缺失，尝试从模板推断
    if item.id then
        local tmpl = ItemData.GetItemTemplate(item.id)
        if tmpl then
            if not item.type then item.type = tmpl.type end
            if not item.effect then item.effect = tmpl.effect end
            if not item.sellPrice then item.sellPrice = tmpl.sellPrice end
            if not item.levelReq then item.levelReq = tmpl.levelReq end
        end
    end

    local qualityColor = ItemData.GetQualityColor(item.quality or 1)
    local qualityInfo = ItemData.GetQuality(item.quality or 1)

    local statChildren = {}
    if item.type == ItemData.Type.EQUIP then
        table.insert(statChildren, CreateQualityStars(item.quality or 1))
        table.insert(statChildren, BuildEquipStatPanel(item))
        -- 装备描述（放在 statChildren 里，避免 children 数组中出现 nil）
        if item.desc then
            table.insert(statChildren, UI.Panel {
                width = "100%",
                backgroundColor = {40, 30, 18, 120},
                borderRadius = 4,
                padding = S.PAD_SM,
                marginTop = 4,
                children = {
                    UI.Label {
                        text = item.desc,
                        fontSize = FONT_SMALL,
                        fontColor = {160, 140, 110, 255},
                        whiteSpace = "normal",
                        lineHeight = 1.5,
                    },
                },
            })
        end
    else
        table.insert(statChildren, UI.Label {
            text = item.desc or "",
            fontSize = FONT_SMALL,
            fontColor = C.TEXT_SECONDARY,
            whiteSpace = "normal",
            lineHeight = 1.4,
        })
    end

    local actionButtons = {}
    if item.type == ItemData.Type.EQUIP then
        table.insert(actionButtons, UI.Button {
            text = "装备",
            fontSize = FONT_SMALL,
            textColor = TEXT_DARK,
            backgroundColor = BTN_GOLD_BG,
            borderRadius = 6,
            width = 80, height = 34,
            onClick = function()
                if detailModal_ then detailModal_:Close() end
                ActionClient.EquipItem(bagIndex, function(ok, msg)
                    ShowToast(msg, ok and "success" or "error")
                    BagScene.RebuildUI()
                end)
            end,
        })
    elseif item.type == ItemData.Type.CONSUMABLE or (item.effect and item.type ~= ItemData.Type.EQUIP) then
        -- 有 effect 的非装备物品都视为可使用
        local eff = item.effect or {}
        -- 只有纯捕捉道具才是战斗专用
        local hasOutBattleEffect = eff.hp or eff.mp or eff.exp or eff.petExp
            or eff.petLifespan or eff.petWash or eff.petWashSuper
            or eff.type == "heal_hp" or eff.type == "heal_mp"
            or eff.type == "stat_permanent" or eff.type == "currency"
        local battleOnly = eff.capture and not hasOutBattleEffect
        if battleOnly then
            table.insert(actionButtons, UI.Button {
                text = "战斗中使用",
                fontSize = FONT_SMALL,
                textColor = {180, 160, 130, 255},
                backgroundColor = {80, 70, 55, 200},
                borderRadius = 6,
                width = 100, height = 34,
                onClick = function()
                    ShowToast("该物品只能在战斗中使用", "warning")
                end,
            })
        else
            table.insert(actionButtons, UI.Button {
                text = "使用",
                fontSize = FONT_SMALL,
                textColor = TEXT_LIGHT,
                backgroundColor = {60, 140, 60, 255},
                borderRadius = 6,
                width = 80, height = 34,
                onClick = function()
                    if detailModal_ then detailModal_:Close() end
                    BagScene.ShowUseTargetSelect(bagIndex)
                end,
            })
        end
    end
    if item.type ~= ItemData.Type.QUEST then
        table.insert(actionButtons, UI.Button {
            text = "出售(" .. (item.sellPrice or 0) .. ")",
            fontSize = FONT_SMALL,
            textColor = TEXT_LIGHT,
            backgroundColor = BTN_BROWN_BG,
            borderRadius = 6,
            width = 100, height = 34,
            onClick = function()
                if detailModal_ then detailModal_:Close() end
                ActionClient.SellItem(bagIndex, 1, function(ok, msg)
                    ShowToast(msg, ok and "success" or "warning")
                    BagScene.RebuildUI()
                end)
            end,
        })
        -- 丢弃按钮（堆叠物品弹出数量选择）
        local qty = slot.qty or 1
        table.insert(actionButtons, UI.Button {
            text = "丢弃",
            fontSize = FONT_SMALL,
            textColor = {255, 200, 200, 255},
            backgroundColor = {140, 50, 40, 255},
            borderRadius = 6,
            width = 72, height = 34,
            onClick = function()
                if detailModal_ then detailModal_:Close() end
                if qty > 1 then
                    BagScene.ShowDiscardQtySelect(bagIndex, qty)
                else
                    ActionClient.DiscardItem(bagIndex, 1, function(ok, msg)
                        ShowToast(msg, ok and "info" or "error")
                        BagScene.RebuildUI()
                    end)
                end
            end,
        })
    end
    -- 拆分按钮（仅堆叠物品）
    local qty = slot.qty or 1
    if qty > 1 then
        table.insert(actionButtons, UI.Button {
            text = "拆分",
            fontSize = FONT_SMALL,
            textColor = TEXT_LIGHT,
            backgroundColor = {100, 120, 160, 255},
            borderRadius = 6,
            width = 72, height = 34,
            onClick = function()
                if detailModal_ then detailModal_:Close() end
                BagScene.ShowSplitQtySelect(bagIndex, qty)
            end,
        })
    end
    -- 装备对比（仅装备）
    if item.type == ItemData.Type.EQUIP then
        table.insert(actionButtons, UI.Button {
            text = "对比",
            fontSize = FONT_SMALL,
            textColor = TEXT_LIGHT,
            backgroundColor = {50, 100, 140, 255},
            borderRadius = 6,
            width = 72, height = 34,
            onClick = function()
                if detailModal_ then detailModal_:Close() end
                BagScene.ShowEquipCompare(bagIndex)
            end,
        })
    end
    table.insert(actionButtons, UI.Button {
        text = "关闭",
        fontSize = FONT_SMALL,
        textColor = {180, 160, 130, 255},
        backgroundColor = {80, 60, 40, 200},
        borderRadius = 6,
        width = 72, height = 34,
        onClick = function()
            if detailModal_ then detailModal_:Close() end
        end,
    })

    -- 名称
    local displayName = item.name
    if item.type == ItemData.Type.EQUIP and (item.enhanceLevel or 0) > 0 then
        displayName = displayName .. " +" .. item.enhanceLevel
    end
    if qty > 1 then
        displayName = displayName .. " x" .. qty
    end

    detailModal_ = UI.Modal {
        size = "md",
        showCloseButton = false,
        closeOnOverlay = true,
        closeOnEscape = true,
        contentBgColor = {60, 42, 28, 255},
    }

    detailModal_:AddContent(UI.Panel {
        width = "100%",
        children = {
            UI.Panel { width = "100%", height = 3, backgroundColor = qualityColor },
            UI.Panel {
                width = "100%",
                padding = S.PAD_LG,
                gap = 10,
                children = {
                    -- 头部
                    UI.Panel {
                        width = "100%",
                        flexDirection = "row",
                        alignItems = "center",
                        gap = 12,
                        paddingBottom = S.PAD_SM,
                        borderBottomWidth = 1,
                        borderColor = {120, 90, 50, 80},
                        children = {
                            AssetHelper.CreateQualityIcon(item.icon, 52, qualityColor),
                            UI.Panel {
                                flex = 1, gap = 4,
                                children = {
                                    UI.Label {
                                        text = displayName,
                                        fontSize = S.FONT_SUBTITLE,
                                        fontColor = qualityColor,
                                        fontWeight = "bold",
                                    },
                                    UI.Panel {
                                        flexDirection = "row", gap = 8, alignItems = "center",
                                        children = {
                                            UI.Panel {
                                                backgroundColor = qualityColor,
                                                borderRadius = 3,
                                                paddingHorizontal = 6,
                                                paddingVertical = 2,
                                                children = {
                                                    UI.Label {
                                                        text = qualityInfo.name,
                                                        fontSize = S.FONT_TINY,
                                                        fontColor = {255, 255, 255, 255},
                                                        fontWeight = "bold",
                                                    },
                                                },
                                            },
                                            item.levelReq and UI.Label {
                                                text = "Lv." .. item.levelReq,
                                                fontSize = FONT_SMALL,
                                                fontColor = {180, 160, 130, 255},
                                            } or nil,
                                            item.slot and UI.Label {
                                                text = ItemData.SlotNames[item.slot] or "",
                                                fontSize = FONT_SMALL,
                                                fontColor = {180, 160, 130, 255},
                                            } or nil,
                                        },
                                    },
                                },
                            },
                        },
                    },
                    -- 属性区
                    UI.Panel { width = "100%", gap = 4, children = statChildren },
                    -- 按钮
                    UI.Panel {
                        width = "100%",
                        flexDirection = "row",
                        justifyContent = "flex-end",
                        gap = 8,
                        marginTop = 6,
                        children = actionButtons,
                    },
                },
            },
        },
    })

    detailModal_:Open()
end

-- ============================================================================
-- 装备详情弹窗（点击已穿戴装备 → 含卸下）
-- ============================================================================
function BagScene.ShowEquipDetail(slotKey)
    local p = PlayerData.GetPlayer()
    if not p then return end
    local equip = p.equipment[slotKey]
    if not equip then return end

    local qualityColor = ItemData.GetQualityColor(equip.quality or 1)
    local qualityInfo = ItemData.GetQuality(equip.quality or 1)

    local statChildren = {}
    table.insert(statChildren, CreateQualityStars(equip.quality or 1))
    table.insert(statChildren, BuildEquipStatPanel(equip))
    -- 装备描述（放在 statChildren 里，避免 children 数组中出现 nil 导致按钮不渲染）
    if equip.desc then
        table.insert(statChildren, UI.Panel {
            width = "100%",
            backgroundColor = {40, 30, 18, 120},
            borderRadius = 4,
            padding = S.PAD_SM,
            marginTop = 4,
            children = {
                UI.Label {
                    text = equip.desc,
                    fontSize = FONT_SMALL,
                    fontColor = {160, 140, 110, 255},
                    whiteSpace = "normal",
                    lineHeight = 1.5,
                },
            },
        })
    end

    local displayName = equip.name
    if (equip.enhanceLevel or 0) > 0 then
        displayName = displayName .. " +" .. equip.enhanceLevel
    end

    detailModal_ = UI.Modal {
        size = "md",
        showCloseButton = false,
        closeOnOverlay = true,
        closeOnEscape = true,
        contentBgColor = {60, 42, 28, 255},
    }

    detailModal_:AddContent(UI.Panel {
        width = "100%",
        children = {
            UI.Panel { width = "100%", height = 3, backgroundColor = qualityColor },
            UI.Panel {
                width = "100%",
                padding = S.PAD_LG,
                gap = 10,
                children = {
                    -- 头部
                    UI.Panel {
                        width = "100%",
                        flexDirection = "row",
                        alignItems = "center",
                        gap = 12,
                        paddingBottom = S.PAD_SM,
                        borderBottomWidth = 1,
                        borderColor = {120, 90, 50, 80},
                        children = {
                            AssetHelper.CreateQualityIcon(equip.icon, 52, qualityColor),
                            UI.Panel {
                                flex = 1, gap = 4,
                                children = {
                                    UI.Label {
                                        text = displayName,
                                        fontSize = S.FONT_SUBTITLE,
                                        fontColor = qualityColor,
                                        fontWeight = "bold",
                                    },
                                    UI.Panel {
                                        flexDirection = "row", gap = 8, alignItems = "center",
                                        children = {
                                            UI.Panel {
                                                backgroundColor = qualityColor,
                                                borderRadius = 3,
                                                paddingHorizontal = 6,
                                                paddingVertical = 2,
                                                children = {
                                                    UI.Label {
                                                        text = qualityInfo.name,
                                                        fontSize = S.FONT_TINY,
                                                        fontColor = {255, 255, 255, 255},
                                                        fontWeight = "bold",
                                                    },
                                                },
                                            },
                                            equip.slot and UI.Label {
                                                text = ItemData.SlotNames[equip.slot] or "",
                                                fontSize = FONT_SMALL,
                                                fontColor = {180, 160, 130, 255},
                                            } or nil,
                                            UI.Panel {
                                                backgroundColor = {60, 140, 60, 200},
                                                borderRadius = 3,
                                                paddingHorizontal = 6,
                                                paddingVertical = 2,
                                                children = {
                                                    UI.Label {
                                                        text = "已装备",
                                                        fontSize = S.FONT_TINY,
                                                        fontColor = {255, 255, 255, 255},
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
                    -- 属性
                    UI.Panel { width = "100%", gap = 4, children = statChildren },
                    -- 按钮
                    UI.Panel {
                        width = "100%",
                        flexDirection = "row",
                        justifyContent = "flex-end",
                        gap = 8,
                        marginTop = 6,
                        children = {
                            UI.Button {
                                text = "卸下",
                                fontSize = FONT_SMALL,
                                textColor = TEXT_LIGHT,
                                backgroundColor = {160, 80, 40, 255},
                                borderRadius = 6,
                                width = 80, height = 34,
                                onClick = function()
                                    if detailModal_ then detailModal_:Close() end
                                    ActionClient.UnequipItem(slotKey, function(ok, msg)
                                        ShowToast(msg, ok and "success" or "error")
                                        BagScene.RebuildUI()
                                    end)
                                end,
                            },
                            UI.Button {
                                text = "关闭",
                                fontSize = FONT_SMALL,
                                textColor = {180, 160, 130, 255},
                                backgroundColor = {80, 60, 40, 200},
                                borderRadius = 6,
                                width = 72, height = 34,
                                onClick = function()
                                    if detailModal_ then detailModal_:Close() end
                                end,
                            },
                        },
                    },
                },
            },
        },
    })

    detailModal_:Open()
end

-- ============================================================================
-- 使用物品目标选择弹窗
-- ============================================================================
function BagScene.ShowUseTargetSelect(bagIndex)
    local p = PlayerData.GetPlayer()
    if not p then return end
    local slot = p.bag[bagIndex]
    if not slot then
        ShowToast("物品不存在", "error")
        return
    end
    local item = InventoryManager.GetSlotItem(slot)
    -- 兼容旧数据：从模板补全缺失字段
    if not item.effect and item.id then
        local tmpl = ItemData.GetItemTemplate(item.id)
        if tmpl then
            item.effect = tmpl.effect
            item.type = item.type or tmpl.type
        end
    end
    local eff = item.effect or {}

    -- GetSlotItem 已经标准化了 effect 格式（eff.hp/eff.mp 已填充）
    -- 判断物品可作用对象
    local hasHeal = eff.hp or eff.mp
    local canUseOnPlayer = (hasHeal or eff.exp) and true or false
    local canUseOnPet = (hasHeal or eff.petExp or eff.petLifespan or eff.petWash or eff.petWashSuper) and true or false

    -- 执行使用逻辑
    -- 多人模式下，服务器已在 inventory_use handler 中完成效果执行和物品扣除
    -- 客户端通过 delta 同步数据，不再重复调用 InventoryManager.UseItem
    local function doUse(targetType, petIndex)
        ActionClient.UseItem(bagIndex, targetType, petIndex, function(ok, msg)
            ShowToast(msg or (ok and "使用成功" or "使用失败"), ok and "success" or "error")
            BagScene.RebuildUI()
        end)
    end

    -- 获取宠物列表
    local pets = PetManager.GetPets()

    -- 如果只能给角色用（没有宠物效果），直接使用
    if canUseOnPlayer and not canUseOnPet then
        doUse("player", nil)
        return
    end

    -- 如果只能给宠物用且只有一只宠物，直接使用
    if canUseOnPet and not canUseOnPlayer and #pets == 1 then
        doUse("pet", 1)
        return
    end

    -- 如果只能给宠物用但没有宠物
    if canUseOnPet and not canUseOnPlayer and #pets == 0 then
        ShowToast("你还没有宠物", "warning")
        return
    end

    -- 需要选择目标：构建弹窗
    local targetButtons = {}

    -- 角色按钮
    if canUseOnPlayer then
        local hpText = ""
        if eff.hp then hpText = hpText .. " HP+" .. eff.hp end
        if eff.mp then hpText = hpText .. " MP+" .. eff.mp end
        if eff.exp then hpText = hpText .. " 经验+" .. eff.exp end
        table.insert(targetButtons, UI.Button {
            width = "100%",
            height = 44,
            borderRadius = 8,
            backgroundColor = {60, 100, 60, 255},
            flexDirection = "row",
            alignItems = "center",
            justifyContent = "center",
            gap = 8,
            children = {
                UI.Label {
                    text = "角色 · " .. (p.name or "玩家"),
                    fontSize = FONT_BODY,
                    fontColor = TEXT_LIGHT,
                    fontWeight = "bold",
                },
                UI.Label {
                    text = "Lv." .. (p.level or 1) .. "  HP:" .. (p.hp or 0) .. "/" .. (p.maxHp or 0),
                    fontSize = FONT_SMALL,
                    fontColor = {200, 240, 200, 200},
                },
            },
            onClick = function()
                if detailModal_ then detailModal_:Close() end
                doUse("player", nil)
            end,
        })
    end

    -- 宠物按钮
    if canUseOnPet then
        for i, pet in ipairs(pets) do
            local petName = pet.nickname or pet.name or ("宠物" .. i)
            local infoText = "Lv." .. (pet.level or 1)
            if eff.hp or eff.mp then
                infoText = infoText .. "  HP:" .. (pet.hp or 0) .. "/" .. (pet.maxHp or 0)
            end
            if eff.petLifespan then
                infoText = infoText .. "  寿命:" .. (pet.lifespan or 0)
            end
            local isActive = pet.isActive
            table.insert(targetButtons, UI.Button {
                width = "100%",
                height = 44,
                borderRadius = 8,
                backgroundColor = isActive and {50, 70, 120, 255} or {70, 55, 40, 255},
                borderWidth = isActive and 1 or 0,
                borderColor = {120, 160, 220, 180},
                flexDirection = "row",
                alignItems = "center",
                justifyContent = "center",
                gap = 8,
                children = {
                    UI.Label {
                        text = petName .. (isActive and " (出战)" or ""),
                        fontSize = FONT_BODY,
                        fontColor = TEXT_LIGHT,
                        fontWeight = "bold",
                    },
                    UI.Label {
                        text = infoText,
                        fontSize = FONT_SMALL,
                        fontColor = {200, 210, 230, 200},
                    },
                },
                onClick = function()
                    if detailModal_ then detailModal_:Close() end
                    doUse("pet", i)
                end,
            })
        end
    end

    -- 取消按钮
    table.insert(targetButtons, UI.Button {
        width = "100%",
        height = 36,
        borderRadius = 6,
        backgroundColor = {80, 60, 40, 200},
        children = {
            UI.Label {
                text = "取消",
                fontSize = FONT_SMALL,
                fontColor = {180, 160, 130, 255},
            },
        },
        justifyContent = "center",
        alignItems = "center",
        onClick = function()
            if detailModal_ then detailModal_:Close() end
        end,
    })

    detailModal_ = UI.Modal {
        size = "sm",
        showCloseButton = false,
        closeOnOverlay = true,
        closeOnEscape = true,
        contentBgColor = {60, 42, 28, 255},
    }

    detailModal_:AddContent(UI.Panel {
        width = "100%",
        children = {
            -- 标题
            UI.Panel {
                width = "100%",
                backgroundColor = {118, 78, 35, 255},
                padding = 8,
                alignItems = "center",
                children = {
                    UI.Label {
                        text = "使用 " .. item.name .. " - 选择对象",
                        fontSize = FONT_BODY,
                        fontColor = TITLE_TEXT,
                        fontWeight = "bold",
                    },
                },
            },
            -- 按钮列表
            UI.Panel {
                width = "100%",
                padding = 12,
                gap = 8,
                children = targetButtons,
            },
        },
    })

    detailModal_:Open()
end

-- ============================================================================
-- 丢弃数量选择弹窗（堆叠物品）
-- ============================================================================
function BagScene.ShowDiscardQtySelect(bagIndex, maxQty)
    local p = PlayerData.GetPlayer()
    if not p then return end
    local slot = p.bag[bagIndex]
    if not slot then return end
    local item = InventoryManager.GetSlotItem(slot)

    local modal = UI.Modal {
        size = "sm",
        showCloseButton = false,
        closeOnOverlay = true,
        closeOnEscape = true,
        contentBgColor = {60, 42, 28, 255},
    }

    local qty = maxQty

    local function rebuildQtyPanel()
        modal:ClearContent()
        modal:AddContent(UI.Panel {
            width = "100%",
            children = {
                UI.Panel {
                    width = "100%",
                    backgroundColor = {118, 78, 35, 255},
                    padding = 8,
                    alignItems = "center",
                    children = {
                        UI.Label {
                            text = "丢弃 " .. (item.name or "") .. " - 选择数量",
                            fontSize = FONT_BODY,
                            fontColor = TITLE_TEXT,
                            fontWeight = "bold",
                        },
                    },
                },
                UI.Panel {
                    width = "100%",
                    padding = 12,
                    gap = 10,
                    children = {
                        UI.Panel {
                            width = "100%",
                            flexDirection = "row",
                            alignItems = "center",
                            justifyContent = "center",
                            gap = 8,
                            children = {
                                UI.Panel { width = 40, height = 40, borderRadius = 6, backgroundColor = {90, 70, 50, 200}, justifyContent = "center", alignItems = "center",
                                    onClick = function() qty = math.max(1, qty - 1); rebuildQtyPanel() end,
                                    children = { UI.Label { text = "-", fontSize = 20, fontColor = TEXT_LIGHT, fontWeight = "bold" } } },
                                UI.Panel { width = 80, height = 44, borderRadius = 6, backgroundColor = CONTENT_BG, borderWidth = 1, borderColor = CONTENT_BORDER, justifyContent = "center", alignItems = "center",
                                    children = { UI.Label { text = tostring(qty), fontSize = FONT_SUBTITLE or 16, fontColor = TEXT_DARK, fontWeight = "bold" } } },
                                UI.Panel { width = 40, height = 40, borderRadius = 6, backgroundColor = {90, 70, 50, 200}, justifyContent = "center", alignItems = "center",
                                    onClick = function() qty = math.min(maxQty, qty + 1); rebuildQtyPanel() end,
                                    children = { UI.Label { text = "+", fontSize = 20, fontColor = TEXT_LIGHT, fontWeight = "bold" } } },
                            },
                        },
                        UI.Panel { width = "100%", flexDirection = "row", gap = 6,
                            children = {
                                UI.Panel { flex = 1, height = 32, borderRadius = 6, backgroundColor = {100, 80, 60, 200}, justifyContent = "center", alignItems = "center",
                                    onClick = function() qty = math.ceil(maxQty / 2); rebuildQtyPanel() end,
                                    children = { UI.Label { text = "一半", fontSize = FONT_SMALL, fontColor = TEXT_LIGHT } } },
                                UI.Panel { flex = 1, height = 32, borderRadius = 6, backgroundColor = {100, 80, 60, 200}, justifyContent = "center", alignItems = "center",
                                    onClick = function() qty = maxQty; rebuildQtyPanel() end,
                                    children = { UI.Label { text = "全部", fontSize = FONT_SMALL, fontColor = TEXT_LIGHT } } },
                            },
                        },
                        UI.Panel { width = "100%", flexDirection = "row", gap = 8,
                            children = {
                                UI.Panel { flex = 1, height = 40, borderRadius = 6, backgroundColor = {140, 50, 40, 255}, justifyContent = "center", alignItems = "center",
                                    onClick = function() modal:Close(); ActionClient.DiscardItem(bagIndex, qty, function(ok, msg) ShowToast(msg, ok and "info" or "error"); BagScene.RebuildUI() end) end,
                                    children = { UI.Label { text = "确认丢弃", fontSize = FONT_BODY, fontColor = TEXT_LIGHT, fontWeight = "bold" } } },
                                UI.Panel { flex = 1, height = 40, borderRadius = 6, backgroundColor = {80, 60, 40, 200}, justifyContent = "center", alignItems = "center",
                                    onClick = function() modal:Close() end,
                                    children = { UI.Label { text = "取消", fontSize = FONT_BODY, fontColor = {180, 160, 130, 255}, fontWeight = "bold" } } },
                            },
                        },
                    },
                },
            },
        })
    end

    rebuildQtyPanel()
    modal:Open()
    detailModal_ = modal
end

-- ============================================================================
-- 拆分数量选择弹窗
-- ============================================================================
function BagScene.ShowSplitQtySelect(bagIndex, maxQty)
    local p = PlayerData.GetPlayer()
    if not p then return end
    local slot = p.bag[bagIndex]
    if not slot then return end
    local item = InventoryManager.GetSlotItem(slot)

    local modal = UI.Modal { size = "sm", showCloseButton = false, closeOnOverlay = true, closeOnEscape = true, contentBgColor = {60, 42, 28, 255} }

    local qty = math.max(1, math.floor(maxQty / 2))

    local function rebuildQtyPanel()
        modal:ClearContent()
        modal:AddContent(UI.Panel {
            width = "100%",
            children = {
                UI.Panel { width = "100%", backgroundColor = {118, 78, 35, 255}, padding = 8, alignItems = "center",
                    children = { UI.Label { text = "拆分 " .. (item.name or "") .. " - 选择数量", fontSize = FONT_BODY, fontColor = TITLE_TEXT, fontWeight = "bold" } } },
                UI.Panel { width = "100%", padding = 12, gap = 10, children = {
                    UI.Panel { width = "100%", flexDirection = "row", alignItems = "center", justifyContent = "center", gap = 8,
                        children = {
                            UI.Panel { width = 40, height = 40, borderRadius = 6, backgroundColor = {90, 70, 50, 200}, justifyContent = "center", alignItems = "center",
                                onClick = function() if qty > 1 then qty = qty - 1; rebuildQtyPanel() end end,
                                children = { UI.Label { text = "-", fontSize = 20, fontColor = TEXT_LIGHT, fontWeight = "bold" } } },
                            UI.Panel { width = 80, height = 44, borderRadius = 6, backgroundColor = CONTENT_BG, borderWidth = 1, borderColor = CONTENT_BORDER, justifyContent = "center", alignItems = "center",
                                children = { UI.Label { text = tostring(qty), fontSize = FONT_SUBTITLE or 16, fontColor = TEXT_DARK, fontWeight = "bold" } } },
                            UI.Panel { width = 40, height = 40, borderRadius = 6, backgroundColor = {90, 70, 50, 200}, justifyContent = "center", alignItems = "center",
                                onClick = function() if qty < maxQty - 1 then qty = qty + 1; rebuildQtyPanel() end end,
                                children = { UI.Label { text = "+", fontSize = 20, fontColor = TEXT_LIGHT, fontWeight = "bold" } } },
                        }
                    },
                    UI.Panel { width = "100%", flexDirection = "row", gap = 6,
                        children = {
                            UI.Panel { flex = 1, height = 32, borderRadius = 6, backgroundColor = {100, 80, 60, 200}, justifyContent = "center", alignItems = "center",
                                onClick = function() qty = math.floor(maxQty / 2); rebuildQtyPanel() end,
                                children = { UI.Label { text = "一半", fontSize = FONT_SMALL, fontColor = TEXT_LIGHT } } },
                            UI.Panel { flex = 1, height = 32, borderRadius = 6, backgroundColor = {100, 80, 60, 200}, justifyContent = "center", alignItems = "center",
                                onClick = function() qty = 1; rebuildQtyPanel() end,
                                children = { UI.Label { text = "最少(1)", fontSize = FONT_SMALL, fontColor = TEXT_LIGHT } } },
                            UI.Panel { flex = 1, height = 32, borderRadius = 6, backgroundColor = {100, 80, 60, 200}, justifyContent = "center", alignItems = "center",
                                onClick = function() qty = maxQty - 1; rebuildQtyPanel() end,
                                children = { UI.Label { text = "最多(" .. (maxQty - 1) .. ")", fontSize = FONT_SMALL, fontColor = TEXT_LIGHT } } },
                        }
                    },
                    UI.Panel { width = "100%", flexDirection = "row", gap = 8,
                        children = {
                            UI.Panel { flex = 1, height = 40, borderRadius = 6, backgroundColor = {100, 120, 160, 255}, justifyContent = "center", alignItems = "center",
                                onClick = function() modal:Close(); ActionClient.SplitStack(bagIndex, qty, function(ok, msg) ShowToast(msg, ok and "success" or "error"); BagScene.RebuildUI() end) end,
                                children = { UI.Label { text = "确认拆分", fontSize = FONT_BODY, fontColor = TEXT_LIGHT, fontWeight = "bold" } } },
                            UI.Panel { flex = 1, height = 40, borderRadius = 6, backgroundColor = {80, 60, 40, 200}, justifyContent = "center", alignItems = "center",
                                onClick = function() modal:Close() end,
                                children = { UI.Label { text = "取消", fontSize = FONT_BODY, fontColor = {180, 160, 130, 255}, fontWeight = "bold" } } },
                        }
                    },
                } },
            },
        })
    end

    rebuildQtyPanel()
    modal:Open()
    detailModal_ = modal
end

-- ============================================================================
-- 装备对比弹窗
-- ============================================================================
function BagScene.ShowEquipCompare(bagIndex)
    local p = PlayerData.GetPlayer()
    if not p then return end

    local result = InventoryManager.CompareEquipment(bagIndex)
    if not result then ShowToast("无法对比：非装备物品", "warning"); return end

    local bagEquip = result.bagEquip
    local wornEquip = result.wornEquip
    local betterStats = result.betterStats or {}
    local worseStats = result.worseStats or {}

    local modal = UI.Modal { size = "md", showCloseButton = false, closeOnOverlay = true, closeOnEscape = true, contentBgColor = {60, 42, 28, 255} }
    local children = {}

    table.insert(children, UI.Panel { width = "100%", backgroundColor = {55, 38, 20, 255}, padding = 8, alignItems = "center",
        children = { UI.Label { text = "装备对比 - " .. (bagEquip.name or "") .. " vs " .. (wornEquip and wornEquip.name or "空"), fontSize = FONT_BODY, fontColor = TITLE_TEXT, fontWeight = "bold" } } })

    table.insert(children, UI.Panel { width = "100%", padding = 10, gap = 6,
        children = {
            UI.Panel { width = "100%", flexDirection = "row", gap = 4,
                children = {
                    UI.Panel { flex = 1, padding = 6, backgroundColor = {110, 84, 52, 200}, borderRadius = 4,
                        children = { UI.Label { text = bagEquip.name or "", fontSize = FONT_SMALL, fontColor = TEXT_LIGHT, fontWeight = "bold" } } },
                    UI.Panel { width = 60, alignItems = "center", justifyContent = "center",
                        children = { UI.Label { text = "VS", fontSize = FONT_BODY, fontColor = TEXT_GOLD or {215, 185, 110, 255}, fontWeight = "bold" } } },
                    UI.Panel { flex = 1, padding = 6, backgroundColor = {110, 84, 52, 200}, borderRadius = 4,
                        children = { UI.Label { text = wornEquip and wornEquip.name or "无", fontSize = FONT_SMALL, fontColor = TEXT_LIGHT, fontWeight = "bold" } } },
                }
            },
            UI.Panel { width = "100%", borderRadius = 4, backgroundColor = {40, 30, 18, 180}, padding = 8, gap = 4,
                children = (function()
                    local rows = {}
                    if #betterStats > 0 then
                        table.insert(rows, UI.Label { text = "↑ 提升属性", fontSize = FONT_SMALL, fontColor = {100, 200, 100, 255}, fontWeight = "bold" })
                        for _, s in ipairs(betterStats) do
                            table.insert(rows, UI.Panel { width = "100%", flexDirection = "row", justifyContent = "space-between",
                                children = {
                                    UI.Label { text = s.stat, fontSize = FONT_SMALL, fontColor = {200, 220, 200, 255} },
                                    UI.Label { text = tostring(s.wornVal or 0) .. " → " .. tostring(s.bagVal or 0) .. " (+" .. s.diff .. ")", fontSize = FONT_SMALL, fontColor = {100, 200, 100, 255} },
                                } })
                        end
                    end
                    if #worseStats > 0 then
                        table.insert(rows, UI.Label { text = "↓ 降低属性", fontSize = FONT_SMALL, fontColor = {210, 100, 100, 255}, fontWeight = "bold" })
                        for _, s in ipairs(worseStats) do
                            table.insert(rows, UI.Panel { width = "100%", flexDirection = "row", justifyContent = "space-between",
                                children = {
                                    UI.Label { text = s.stat, fontSize = FONT_SMALL, fontColor = {200, 200, 200, 255} },
                                    UI.Label { text = tostring(s.wornVal or 0) .. " → " .. tostring(s.bagVal or 0) .. " (-" .. s.diff .. ")", fontSize = FONT_SMALL, fontColor = {210, 100, 100, 255} },
                                } })
                        end
                    end
                    if #betterStats == 0 and #worseStats == 0 then
                        table.insert(rows, UI.Label { text = "属性完全相同", fontSize = FONT_SMALL, fontColor = {180, 160, 130, 255} })
                    end
                    return rows
                end)(),
            },
        }
    })

    table.insert(children, UI.Panel { width = "100%", flexDirection = "row", justifyContent = "flex-end", gap = 8, paddingHorizontal = 10, paddingBottom = 10,
        children = {
            UI.Panel { flex = not wornEquip and 1 or nil, width = wornEquip and 80 or nil, height = 36, borderRadius = 6, backgroundColor = BTN_GOLD_BG, borderWidth = 1, borderColor = BTN_GOLD_BORDER, justifyContent = "center", alignItems = "center",
                onClick = function() modal:Close(); if detailModal_ then detailModal_:Close() end; ActionClient.EquipItem(bagIndex, function(ok, msg) ShowToast(msg, ok and "success" or "error"); BagScene.RebuildUI() end) end,
                children = { UI.Label { text = "装备", fontSize = FONT_BODY, fontColor = BTN_TEXT, fontWeight = "bold" } } },
            UI.Panel { width = 80, height = 36, borderRadius = 6, backgroundColor = {80, 60, 40, 200}, justifyContent = "center", alignItems = "center",
                onClick = function() modal:Close() end,
                children = { UI.Label { text = "关闭", fontSize = FONT_BODY, fontColor = {180, 160, 130, 255}, fontWeight = "bold" } } },
        }
    })

    modal:AddContent(UI.Panel { width = "100%", children = children })
    modal:Open()
    detailModal_ = modal
end

-- ============================================================================
-- 构建完整 UI
-- ============================================================================
function BagScene.RebuildUI()
    player_ = PlayerData.GetPlayer()
    if not player_ then return end

    local mapBg = GetCurrentMapBg()

    root_ = UI.Panel {
        width = "100%", height = "100%",
        children = {
            -- 地图背景
            UI.Panel {
                position = "absolute",
                left = 0, top = 0, right = 0, bottom = 0,
                backgroundImage = mapBg,
                backgroundFit = "cover",
            },
            -- 半透明遮罩
            UI.Panel {
                position = "absolute",
                left = 0, top = 0, right = 0, bottom = 0,
                backgroundColor = {20, 15, 10, 160},
            },
            -- 弹窗
            UI.SafeAreaView {
                width = "100%", height = "100%",
                justifyContent = "center",
                alignItems = "center",
                children = {
                    UI.Panel {
                        width = "96%",
                        height = "95%",
                        maxWidth = 480,
                        backgroundGradient = {
                            type = "linear", direction = "to-bottom",
                            from = {238, 225, 198, 255}, to = {218, 200, 170, 255},
                        },
                        borderRadius = 10,
                        borderWidth = 3,
                        borderColor = {155, 110, 50, 255},
                        overflow = "hidden",
                        boxShadow = {
                            { x = 0, y = 4, blur = 16, spread = 2, color = {0, 0, 0, 120} },
                            { x = 0, y = 0, blur = 1, spread = 0, color = {215, 185, 120, 180} },
                        },
                        children = {
                            -- 标题栏
                            CreateTitleBar(),
                            -- 固定内容区（不滚动）
                            UI.Panel {
                                flex = 1, flexBasis = 0,
                                width = "100%",
                                paddingBottom = 4,
                                gap = 2,
                                children = {
                                    -- 装备穿戴区
                                    CreateEquipArea(),
                                    -- 背包区
                                    CreateBackpackSection(),
                                },
                            },
                            -- 底部货币栏
                            CreateBottomBar(),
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
function BagScene.OnEnter()
    print("[BagScene] Enter")
    player_ = PlayerData.GetPlayer()
    if not player_ then
        GameState.ChangeState("LOGIN")
        return
    end
    bagPage_ = 1
    BagScene.RebuildUI()
end

function BagScene.OnExit()
    print("[BagScene] Exit")
    if detailModal_ then
        detailModal_:Close()
        detailModal_ = nil
    end
    root_ = nil
end

function BagScene.OnUpdate(dt)
end

return BagScene

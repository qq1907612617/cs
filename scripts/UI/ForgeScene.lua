-- ============================================================================
-- ForgeScene.lua - 锻造界面（一比一问道风格）
-- 9标签：打造 / 炼化 / 拆分 / 重组 / 属性转换 / 改造 / 强化 / 分解 / 共鸣
-- 完整还原问道装备养成链：打造→炼化(蓝粉金绿)→拆分→重组→改造(+12)→强化附加→分解→共鸣
-- ============================================================================

local UI = require("urhox-libs/UI")
local GameConfig       = require "Config.GameConfig"
local ForgeData        = require "Config.ForgeData"
local ForgeManager     = require "Systems.ForgeManager"
local PlayerData       = require "Core.PlayerData"
local InventoryManager = require "Systems.InventoryManager"
local ItemData         = require "Systems.ItemData"
local SuitSystem       = require "Systems.SuitSystem"
local ActionClient     = require "Core.ActionClient"
local AssetHelper      = require "Core.AssetHelper"

local C = GameConfig.Colors
local S = GameConfig.Sizes

ForgeScene = {}

local root_ = nil
local currentTab_ = "craft"
local selectedRecipe_ = nil
local selectedBagIndex_ = nil
local selectedAttrIndex_ = nil
local selectedPhase_ = nil
local selectedBaseIndex_ = nil  -- 重组标签：已选白色装备背包索引
local selectedCrystalIndex_ = nil  -- 强化标签：已选黑水晶背包索引

-- ============================================================================
-- 仙侠风配色（与PetScene/ShopScene统一）
-- ============================================================================
local PANEL_BG        = {228, 215, 188, 255}
local PANEL_BORDER    = {135, 95, 48, 255}
local TITLE_BG        = {118, 78, 35, 255}
local TITLE_BORDER    = {90, 58, 25, 255}
local TITLE_TEXT      = {255, 245, 218, 255}
local TEXT_DARK       = {42, 28, 15, 255}
local TEXT_BROWN      = {88, 58, 32, 255}
local TEXT_LIGHT      = {255, 248, 228, 255}
local TEXT_GOLD       = {215, 185, 110, 255}
local TAB_ACTIVE_BG   = {215, 195, 155, 255}
local TAB_ACTIVE_BORDER = {165, 130, 70, 255}
local TAB_INACTIVE_BG = {178, 155, 115, 255}
local TAB_INACTIVE_BORDER = {148, 125, 85, 255}
local TAB_TEXT_ACTIVE = {55, 32, 12, 255}
local TAB_TEXT_INACT = {85, 65, 40, 255}
local CONTENT_BG      = {238, 228, 208, 255}
local CONTENT_BORDER  = {195, 172, 130, 255}
local SECTION_TITLE   = {200, 175, 130, 255}
local BTN_GOLD_BG     = {215, 170, 55, 255}
local BTN_GOLD_BORDER = {185, 142, 35, 255}
local ITEM_ROW_BG     = {215, 195, 165, 220}
local ITEM_ROW_SEL_BG = {200, 175, 140, 240}
local ITEM_ROW_BORDER = {170, 145, 105, 150}
local ITEM_ROW_SEL_BORDER = {195, 160, 80, 255}
local DETAIL_BG       = {225, 210, 185, 240}
local DETAIL_BORDER   = {180, 155, 115, 160}

local FONT_TITLE   = 18
local FONT_SECTION = 12
local FONT_BODY    = 11
local FONT_SMALL   = 10

-- ============================================================================
-- 标签配置（9标签：打造/炼化/拆分/重组/属性转换/改造/强化/分解/共鸣）

-- 属性转换状态变量
local attrConvertSelectedEquip_ = nil
local attrConvertSelectedCrystal_ = nil
-- ============================================================================
local TabList = {
    { key = "craft",    label = "打  造" },
    { key = "refine",   label = "炼  化" },
    { key = "split",    label = "拆  分" },
    { key = "recombine",label = "重  组" },
    { key = "attr_convert", label = "属性转换" },
    { key = "upgrade",  label = "改  造" },
    { key = "enhance",  label = "强  化" },
    { key = "decomp",   label = "分  解" },
    { key = "resonance",label = "共  鸣" },
}

-- ============================================================================
-- 辅助函数
-- ============================================================================
local function ShowToast(msg, variant)
    UI.Toast.Show(msg, { variant = variant or "info" })
end

-- 问道品质颜色映射
local Q_COLORS = {
    [1] = {200,200,200,255},
    [2] = {65,105,225,255},
    [3] = {200,120,200,255},
    [4] = {255,200,50,255},
    [5] = {50,200,80,255},
}
local function QColor(q) return Q_COLORS[q] or C.TEXT_SECONDARY end
local function QName(q) local d=ItemData.GetQuality(q); return d and d.name or "未知" end

local function SlotName(slot)
    return ItemData.SlotNames[slot] or slot or ""
end

local function StatName(stat)
    return ItemData.StatNames[stat] or stat or ""
end

local function StatValueStr(stat, val)
    if stat == "criticalRate" or stat == "comboRate" or stat == "dodgeRate" or stat == "allResistAbnormal" or stat == "allResist" or string.find(stat, "ignoreResist") then
        return val .. "%"
    end
    return tostring(math.floor(val))
end

local function CanRefineQuality(q)
    return q and q >= 2 and q < 5
end

-- 获取炼化下一级配置
local function GetNextRefineCraft(q)
    for _, cfg in ipairs(ForgeData.RefineCraft) do
        if cfg.fromQuality == q then return cfg end
    end
    return nil
end

-- ============================================================================
-- 标签栏
-- ============================================================================
local function CreateTabBar()
    local tabs = {}
    for _, t in ipairs(TabList) do
        local isActive = t.key == currentTab_
        table.insert(tabs, UI.Panel {
            flex = 1, flexBasis = 0,
            minWidth = 44,
            height = 32,
            justifyContent = "center", alignItems = "center",
            backgroundColor = isActive and TAB_ACTIVE_BG or TAB_INACTIVE_BG,
            borderRadius = 4,
            borderWidth = 1,
            borderColor = isActive and TAB_ACTIVE_BORDER or TAB_INACTIVE_BORDER,
            onClick = function()
                if currentTab_ ~= t.key then
                    currentTab_ = t.key
                    selectedRecipe_ = nil; selectedBagIndex_ = nil
                    selectedAttrIndex_ = nil; selectedPhase_ = nil
                    selectedBaseIndex_ = nil; selectedCrystalIndex_ = nil
                    ForgeScene.RebuildUI()
                end
            end,
            children = {
                UI.Label { text = t.label, fontSize = 11, fontColor = isActive and TAB_TEXT_ACTIVE or TAB_TEXT_INACT, fontWeight = isActive and "bold" or "normal" },
            },
        })
    end
    return UI.Panel {
        width = "100%", flexDirection = "row", flexWrap = "wrap", gap = 2, padding = 4,
        backgroundColor = {155, 130, 90, 220}, borderRadius = 6,
        borderWidth = 1.5, borderColor = CONTENT_BORDER,
        children = tabs,
    }
end

-- ============================================================================
-- 通用：创建装备条目行
-- ============================================================================
local function CreateEquipRow(item, index, isSelected, onClick, rightElement)
    local refine = item.refine or 0
    local refineName = ""
    for _, lv in ipairs(ForgeData.RefineLevels) do
        if lv.level == refine then refineName = lv.name; break end
    end
    local quality = item.quality or 1

    local row = {
        width = "100%", padding = 8, marginBottom = 3,
        backgroundColor = isSelected and ITEM_ROW_SEL_BG or ITEM_ROW_BG,
        borderRadius = 8, borderWidth = isSelected and 2 or 1.5,
        borderColor = isSelected and ITEM_ROW_SEL_BORDER or ITEM_ROW_BORDER,
        onClick = onClick,
        flexDirection = "row", alignItems = "center", gap = 8,
        boxShadow = isSelected and {
            { x = 0, y = 1, blur = 4, spread = 0, color = {0, 0, 0, 30} },
        } or nil,
    }

    local statText = ""
    if item.stats then
        local parts = {}
        for k, v in pairs(item.stats) do
            table.insert(parts, StatName(k) .. "+" .. StatValueStr(k, v))
            if #parts >= 2 then break end
        end
        statText = table.concat(parts, " ")
    end

    row.children = {
        -- 品质色块+图标
        UI.Panel {
            width = 40, height = 40,
            backgroundColor = QColor(quality), borderRadius = 4,
            justifyContent = "center", alignItems = "center",
            children = { UI.Label { text = SlotName(item.slot):sub(1,1), fontSize = 18, fontColor = {255,255,255,255}, fontWeight = "bold" } },
        },
        -- 名称+属性
        UI.Panel {
            flex = 1, gap = 2,
            children = {
                UI.Panel {
                    flexDirection = "row", alignItems = "center", gap = 4,
                    children = {
                        UI.Label { text = item.name or "未知", fontSize = 14, fontColor = QColor(quality), fontWeight = "bold" },
                        refine > 0 and UI.Label { text = refineName, fontSize = 12, fontColor = {255,200,50,255}, fontWeight = "bold" } or nil,
                    },
                },
                UI.Label { text = QName(quality) .. " " .. SlotName(item.slot) .. "  " .. statText, fontSize = 11, fontColor = {180,160,140,255} },
            },
        },
    }
    if rightElement then
        table.insert(row.children, rightElement)
    end
    return row
end

-- ============================================================================
-- 标签1：装备打造
-- ============================================================================
local function BuildCraftTab()
    local p = PlayerData.GetPlayer()
    local playerLevel = p and p.level or 1
    local items = {}

    table.insert(items, UI.Panel {
        flexDirection = "row", alignItems = "center", gap = 6, marginBottom = 6,
        children = {
            UI.Panel { width = 4, height = 16, backgroundColor = {220,180,80,255}, borderRadius = 2 },
            UI.Label { text = "锻造配方", fontSize = 16, fontColor = TEXT_DARK, fontWeight = "bold" },
        },
    })

    for _, recipe in ipairs(ForgeData.CraftRecipes) do
        local isSelected = selectedRecipe_ and selectedRecipe_.id == recipe.id
        local locked = playerLevel < recipe.level
        local matParts = {}
        for matId, count in pairs(recipe.materials) do
            local has = InventoryManager.CountItem(matId)
            table.insert(matParts, StatName(matId) .. " " .. has .. "/" .. count)
        end

        table.insert(items, UI.Panel {
            width = "100%", padding = 8, marginBottom = 3,
            backgroundColor = isSelected and {80,60,35,240} or {50,35,20,220},
            borderRadius = 6, borderWidth = isSelected and 2 or 1,
            borderColor = isSelected and {220,180,80,255} or {100,80,60,100},
            opacity = locked and 0.5 or 1.0,
            onClick = function()
                if locked then ShowToast("需要"..recipe.level.."级", "warning") else selectedRecipe_=recipe; ForgeScene.RebuildUI() end
            end,
            flexDirection = "row", alignItems = "center", gap = 8,
            children = {
                UI.Panel {
                    width = 40, height = 40,
                    backgroundColor = {180,140,80,255}, borderRadius = 4,
                    justifyContent = "center", alignItems = "center",
                    children = { UI.Label { text = SlotName(recipe.slot):sub(1,1), fontSize = 18, fontColor = {255,255,255,255}, fontWeight = "bold" } },
                },
                UI.Panel {
                    flex = 1, gap = 2,
                    children = {
                        UI.Label { text = recipe.name, fontSize = 14, fontColor = {220,200,170,255}, fontWeight = "bold" },
                        UI.Label { text = "Lv."..recipe.level.." "..SlotName(recipe.slot).." | "..table.concat(matParts," "), fontSize = 11, fontColor = {180,160,140,255} },
                    },
                },
            },
        })
    end

    if selectedRecipe_ then
        local r = selectedRecipe_
        table.insert(items, UI.Divider { color = {100,80,60,80}, spacing = 6 })
        local detail = {
            UI.Label { text = r.name.." 打造详情", fontSize = 15, fontColor = {255,200,50,255}, fontWeight = "bold" },
            UI.Label { text = "打造后随机生成品质（白→蓝→粉→金→绿）", fontSize = 11, fontColor = {180,160,140,255}, marginTop = 4 },
        }
        -- 材料
        local matRows = {}
        for matId, count in pairs(r.materials) do
            local has = InventoryManager.CountItem(matId)
            table.insert(matRows, UI.Panel {
                flexDirection = "row", justifyContent = "space-between", marginBottom = 2,
                children = {
                    UI.Label { text = StatName(matId), fontSize = 12, fontColor = {200,180,160,255} },
                    UI.Label { text = has.."/"..count, fontSize = 12, fontColor = has>=count and {100,200,100,255} or {200,80,80,255}, fontWeight = "bold" },
                },
            })
        end
        table.insert(detail, UI.Panel {
            width = "100%", marginTop = 8, padding = 8,
            backgroundColor = {40,28,15,180}, borderRadius = 4, children = matRows,
        })
        table.insert(detail, UI.Panel {
            flexDirection = "row", justifyContent = "space-between", marginTop = 4,
            children = {
                UI.Label { text = "银元宝消耗", fontSize = 12, fontColor = {200,180,160,255} },
                UI.Label { text = tostring(r.costSilver), fontSize = 12, fontColor = {180,200,220,255}, fontWeight = "bold" },
            },
        })
        table.insert(detail, UI.Panel {
            width = "100%", alignItems = "center", marginTop = 10,
            children = {
                UI.Panel {
                    width = "60%", height = 42, justifyContent = "center", alignItems = "center",
                    backgroundColor = {215,170,55,255}, borderRadius = 6, borderWidth = 2, borderColor = {185,142,35,255},
                    onClick = function()
                        ActionClient.Request("forge_craft", { recipeId = r.id }, function(success, message, delta)
                            ShowToast(message or (success and "锻造成功" or "操作失败"), success and "success" or "error")
                            ForgeScene.RebuildUI()
                        end)
                    end,
                    children = { UI.Label { text = "开始打造", fontSize = 16, fontColor = {50,35,15,255}, fontWeight = "bold" } },
                },
            },
        })
        table.insert(items, UI.Panel {
            width = "100%", padding = 12,
            backgroundColor = DETAIL_BG, borderRadius = 8, borderWidth = 1.5, borderColor = DETAIL_BORDER,
            boxShadow = { { x = 0, y = 1, blur = 4, spread = 0, color = {0, 0, 0, 20} } },
            children = detail,
        })
    end

    return items
end

-- ============================================================================
-- 标签2：炼化（蓝→粉→金→绿，完整炼化链）
-- ============================================================================
local function BuildRefineTab()
    local p = PlayerData.GetPlayer()
    if not p then return {} end
    local items = {}

    -- 炼化说明
    table.insert(items, UI.Panel {
        padding = 8, marginBottom = 6,
        backgroundColor = {215, 195, 165, 200}, borderRadius = 6,
        borderWidth = 1, borderColor = CONTENT_BORDER,
        children = {
            UI.Label { text = "炼化链: 蓝色→粉色(粉水晶) → 金色(黄水晶) → 绿色套装(超级绿水晶+选五行)", fontSize = 11, fontColor = TEXT_BROWN, textAlign = "center" },
        },
    })

    table.insert(items, UI.Panel {
        flexDirection = "row", alignItems = "center", gap = 6, marginBottom = 6,
        children = {
            UI.Panel { width = 4, height = 16, backgroundColor = {200,120,200,255}, borderRadius = 2 },
            UI.Label { text = "选择装备炼化", fontSize = 16, fontColor = TEXT_DARK, fontWeight = "bold" },
        },
    })

    local equipCount = 0
    for i, item in ipairs(p.bag or {}) do
        if item.type == "equip" and CanRefineQuality(item.quality) then
            equipCount = equipCount + 1
            local isSelected = selectedBagIndex_ == i
            local cfg = GetNextRefineCraft(item.quality)
            local nextName = cfg and ItemData.GetQuality(cfg.toQuality).name or "最高"

            table.insert(items, CreateEquipRow(item, i, isSelected,
                function() selectedBagIndex_=i; selectedPhase_=nil; ForgeScene.RebuildUI() end,
                UI.Label { text = "→"..nextName, fontSize = 12, fontColor = QColor(cfg and cfg.toQuality or 5), fontWeight = "bold" }
            ))
        end
    end

    if equipCount == 0 then
        table.insert(items, UI.Label { text = "没有可炼化的装备", fontSize = 14, fontColor = {180,160,140,255}, textAlign = "center", marginTop = 20 })
    end

    -- 炼化详情
    if selectedBagIndex_ then
        local item = p.bag[selectedBagIndex_]
        if item and item.type == "equip" then
            local cfg = GetNextRefineCraft(item.quality)
            if cfg then
                local hasMat = InventoryManager.CountItem(cfg.needItem)
                -- 检查装备是否已有该品质属性（再次炼化提示）
                local hasPhaseAttr = false
                if item.quality == 3 and item.bonusStats and #item.bonusStats > 0 then hasPhaseAttr = true end  -- 粉已有粉属性
                if item.quality == 4 and item.goldAttr then hasPhaseAttr = true end  -- 金已有黄属性

                local detail = {
                    UI.Label { text = item.name.." → "..ItemData.GetQuality(cfg.toQuality).name, fontSize = 15, fontColor = QColor(cfg.toQuality), fontWeight = "bold" },
                    UI.Label { text = cfg.desc, fontSize = 11, fontColor = {180,160,140,255}, marginTop = 2 },
                }

                -- 再次炼化警告
                if hasPhaseAttr then
                    table.insert(detail, UI.Panel {
                        width = "100%", padding = 6, marginBottom = 4,
                        backgroundColor = {80,30,20,220}, borderRadius = 4,
                        borderWidth = 1, borderColor = {200,80,40,255},
                        children = {
                            UI.Label { text = "⚠ 再次炼化将替换原有属性！", fontSize = 12, fontColor = {255,180,160,255}, fontWeight = "bold", textAlign = "center" },
                        },
                    })
                end

                -- 材料消耗列表
                local matRows = {}
                table.insert(matRows, UI.Panel {
                    flexDirection = "row", justifyContent = "space-between",
                    children = {
                        UI.Label { text = cfg.needItem.." x"..cfg.needCount, fontSize = 12, fontColor = {200,180,160,255} },
                        UI.Label { text = ""..hasMat, fontSize = 12, fontColor = hasMat>=cfg.needCount and {100,200,100,255} or {200,80,80,255}, fontWeight = "bold" },
                    },
                })

                -- 金色粉材显示
                if cfg.needGoldDust and cfg.needGoldDust > 0 then
                    local dustId = ItemData.GetGoldDustLevel(item.level)
                    local dustName = "金色粉材"
                    local hasDust = 0
                    if dustId then
                        local dustTemplate = ItemData.GetMaterialTemplate(dustId)
                        dustName = dustTemplate and dustTemplate.name or "金色粉材"
                        hasDust = InventoryManager.CountItem(dustId)
                    end
                    table.insert(matRows, UI.Panel {
                        flexDirection = "row", justifyContent = "space-between",
                        children = {
                            UI.Label { text = "金色粉材（"..dustName.."） x"..cfg.needGoldDust, fontSize = 12, fontColor = {200,180,160,255} },
                            UI.Label { text = ""..hasDust, fontSize = 12, fontColor = hasDust>=cfg.needGoldDust and {100,200,100,255} or {200,80,80,255}, fontWeight = "bold" },
                        },
                    })
                end

                table.insert(detail, UI.Panel {
                    width = "100%", marginTop = 6, padding = 8,
                    backgroundColor = {40,28,15,180}, borderRadius = 4, gap = 3,
                    children = matRows,
                })

                -- 银元宝
                table.insert(detail, UI.Panel {
                    flexDirection = "row", justifyContent = "space-between", marginTop = 3,
                    children = {
                        UI.Label { text = "银元宝", fontSize = 12, fontColor = {200,180,160,255} },
                        UI.Label { text = tostring(cfg.needSilver), fontSize = 12, fontColor = {180,200,220,255}, fontWeight = "bold" },
                    },
                })

                -- 粉→金特殊：黄水晶数量选择器（1-6颗）
                local crystalCount = selectedPhase_ and tonumber(selectedPhase_) or cfg.needCount
                if cfg.needItem == "gold_crystal" then
                    crystalCount = math.max(1, math.min(6, crystalCount or 1))
                    local crystalBtns = {}
                    for s = 1, 6 do
                        local isSel = crystalCount == s
                        local rateText = ""
                        if s < (cfg.minCrystalForAttr or 3) then
                            rateText = "100%"
                        else
                            local rate = ForgeData.CalcRefineQualitySuccessRate(cfg, s)
                            rateText = math.floor((rate or 0) * 100) .. "%"
                        end
                        table.insert(crystalBtns, UI.Panel {
                            flex = 1, height = 38,
                            justifyContent = "center", alignItems = "center",
                            backgroundColor = isSel and {220,180,80,255} or {100,80,60,200},
                            borderRadius = 4, borderWidth = 1,
                            borderColor = isSel and {255,200,50,255} or {80,60,40,100},
                            onClick = function() selectedPhase_=tostring(s); ForgeScene.RebuildUI() end,
                            gap = 2,
                            children = {
                                UI.Label { text = s.."颗", fontSize = 12, fontColor = isSel and {50,35,15,255} or {200,180,160,255}, fontWeight = isSel and "bold" or "normal" },
                                UI.Label { text = rateText, fontSize = 9, fontColor = isSel and {80,60,20,255} or {160,140,120,255} },
                            },
                        })
                    end
                    table.insert(detail, UI.Panel {
                        width = "100%", marginTop = 6,
                        children = {
                            UI.Label { text = "选择黄水晶数量：", fontSize = 11, fontColor = {180,160,140,255}, marginBottom = 3 },
                            UI.Panel { width = "100%", flexDirection = "row", gap = 2, children = crystalBtns },
                            crystalCount < (cfg.minCrystalForAttr or 3) and UI.Label { text = "1-2颗：只升级品质，不加黄属性，100%成功", fontSize = 10, fontColor = {200,180,80,255}, marginTop = 2 } or nil,
                            crystalCount >= (cfg.minCrystalForAttr or 3) and UI.Label { text = "3-6颗：有概率附加黄属性，越多概率越高", fontSize = 10, fontColor = {150,200,150,255}, marginTop = 2 } or nil,
                        },
                    })
                end

                -- 如果是金→绿（套装），显示五行选择
                if cfg.isSuit then
                    local phaseMap = { GOLD="金", WOOD="木", WATER="水", FIRE="火", EARTH="土" }
                    local phaseBtns = {}
                    for pKey, pName in pairs(phaseMap) do
                        local isPhaseSel = selectedPhase_ == pKey
                        table.insert(phaseBtns, UI.Panel {
                            flex = 1, height = 32, justifyContent = "center", alignItems = "center",
                            backgroundColor = isPhaseSel and {220,180,80,255} or {100,80,60,200},
                            borderRadius = 4, borderWidth = 1,
                            borderColor = isPhaseSel and {255,200,50,255} or {80,60,40,100},
                            onClick = function() selectedPhase_=pKey; ForgeScene.RebuildUI() end,
                            children = { UI.Label { text = pName, fontSize = 13, fontColor = isPhaseSel and {50,35,15,255} or {200,180,160,255}, fontWeight = isPhaseSel and "bold" or "normal" } },
                        })
                    end
                    table.insert(detail, UI.Panel {
                        width = "100%", marginTop = 6,
                        children = {
                            UI.Label { text = "选择五行相性（套装属性）：", fontSize = 11, fontColor = {180,160,140,255}, marginBottom = 4 },
                            UI.Panel { width = "100%", flexDirection = "row", gap = 4, children = phaseBtns },
                            not selectedPhase_ and UI.Label { text = "请选择五行相性", fontSize = 11, fontColor = {200,80,80,255}, marginTop = 2 } or nil,
                        },
                    })
                end
                table.insert(detail, UI.Panel {
                    width = "100%", alignItems = "center", marginTop = 10,
                    children = {
                        UI.Panel {
                            width = "60%", height = 42, justifyContent = "center", alignItems = "center",
                            backgroundColor = (cfg.isSuit and not selectedPhase_) and {150,150,150,255} or {215,170,55,255},
                            borderRadius = 6, borderWidth = 2,
                            borderColor = (cfg.isSuit and not selectedPhase_) and {120,120,120,255} or {185,142,35,255},
                            onClick = function()
                                if cfg.isSuit and not selectedPhase_ then ShowToast("请选择五行相性", "info"); return end
                                ActionClient.Request("forge_refine", { bagIndex = selectedBagIndex_, phase = selectedPhase_, crystalCount = crystalCount }, function(success, message, delta)
                                    ShowToast(message or (success and "炼化成功" or "操作失败"), success and "success" or "error")
                                    selectedBagIndex_ = nil; selectedPhase_ = nil
                                    ForgeScene.RebuildUI()
                                end)
                            end,
                            children = { UI.Label { text = "开始炼化", fontSize = 16, fontColor = (cfg.isSuit and not selectedPhase_) and {180,180,180,255} or {50,35,15,255}, fontWeight = "bold" } },
                        },
                    },
                })
                table.insert(items, UI.Divider { color = {100,80,60,80}, spacing = 6 })
            table.insert(items, UI.Panel {
                width = "100%", padding = 12,
                backgroundColor = DETAIL_BG, borderRadius = 8, borderWidth = 1.5, borderColor = DETAIL_BORDER,
                boxShadow = { { x = 0, y = 1, blur = 4, spread = 0, color = {0, 0, 0, 20} } },
                children = detail,
            })
            end
        end
    end

    return items
end

-- ============================================================================
-- 标签3：拆分（超级黑水晶拆出属性）
-- ============================================================================
local function BuildSplitTab()
    local p = PlayerData.GetPlayer()
    if not p then return {} end
    local items = {}

    table.insert(items, UI.Panel { padding = 8, marginBottom = 6,
        backgroundColor = {215, 195, 165, 200}, borderRadius = 6, borderWidth = 1, borderColor = CONTENT_BORDER,
        children = {
            UI.Label { text = "拆分50级以上改造≤4的蓝/粉/金装备，≤60级消耗黑水晶，>60级消耗超级黑水晶", fontSize = 11, fontColor = TEXT_BROWN, textAlign = "center" },
            UI.Label { text = "使用混沌玉可100%成功，否则有50%失败概率", fontSize = 10, fontColor = {180,160,140,255}, textAlign = "center", marginTop = 2 },
        }
    })

    local splitCount = 0
    for i, item in ipairs(p.bag or {}) do
        if item.type == "equip" then
            local q = item.quality or 1
            local canSplit = (item.level or 1) >= 50 and (item.refine or 0) <= 4 and q >= 2 and q <= 4 and item.bonusStats and #item.bonusStats > 0
            if canSplit then
                splitCount = splitCount + 1
                local isSelected = selectedBagIndex_ == i
                table.insert(items, CreateEquipRow(item, i, isSelected,
                    function() selectedBagIndex_ = i; ForgeScene.RebuildUI() end,
                    isSelected and UI.Panel { gap = 3, flexDirection = "row",
                        children = {
                            UI.Panel { width = 56, height = 28, justifyContent = "center", alignItems = "center",
                                backgroundColor = {215,170,55,255}, borderRadius = 4, borderWidth = 1, borderColor = {185,142,35,255},
                                onClick = function()
                                    ActionClient.Request("forge_split", { bagIndex = i, useChaosJade = false }, function(success, message, delta)
                                        ShowToast(message or (success and "拆分成功" or "操作失败"), success and "success" or "error")
                                        selectedBagIndex_ = nil; ForgeScene.RebuildUI()
                                    end)
                                end,
                                children = { UI.Label { text = "拆分", fontSize = 11, fontColor = {65,38,10,255}, fontWeight = "bold" } }
                            },
                            UI.Panel { width = 56, height = 28, justifyContent = "center", alignItems = "center",
                                backgroundColor = {60,160,60,255}, borderRadius = 4, borderWidth = 1, borderColor = {45,130,45,255},
                                onClick = function()
                                    ActionClient.Request("forge_split", { bagIndex = i, useChaosJade = true }, function(success, message, delta)
                                        ShowToast(message or (success and "拆分成功" or "操作失败"), success and "success" or "error")
                                        selectedBagIndex_ = nil; ForgeScene.RebuildUI()
                                    end)
                                end,
                                children = { UI.Label { text = "混沌", fontSize = 11, fontColor = {255,255,255,255}, fontWeight = "bold" } }
                            },
                        }
                    } or nil
                ))
            end
        end
    end
    if splitCount == 0 then
        table.insert(items, UI.Label { text = "没有可拆分的装备（需要50级以上改造≤4的蓝/粉/金）", fontSize = 13, fontColor = {180,160,140,255}, textAlign = "center", marginTop = 20 })
    end
    return items
end

-- ============================================================================
-- 标签4：重组（白色装备 + 3颗黑水晶 → 蓝色装备）
-- ============================================================================
local function BuildRecombineTab()
    local p = PlayerData.GetPlayer()
    if not p then return {} end
    local items = {}

    table.insert(items, UI.Panel { padding = 8, marginBottom = 6,
        backgroundColor = {215, 195, 165, 200}, borderRadius = 6, borderWidth = 1, borderColor = CONTENT_BORDER,
        children = {
            UI.Label { text = "选择白色装备基底 + 3颗同等级同部位不同属性的黑水晶 → 蓝色装备", fontSize = 11, fontColor = TEXT_BROWN, textAlign = "center" },
        }
    })

    -- 白色装备选择区
    table.insert(items, UI.Panel {
        flexDirection = "row", alignItems = "center", gap = 6, marginBottom = 4,
        children = {
            UI.Panel { width = 4, height = 14, backgroundColor = {200,200,200,255}, borderRadius = 2 },
            UI.Label { text = "选择白色装备基底", fontSize = 14, fontColor = TEXT_DARK, fontWeight = "bold" },
        },
    })

    local whiteEquips = {}
    for i, item in ipairs(p.bag or {}) do
        local realItem = item.item or item
        if realItem.type == "equip" and (realItem.quality or 1) == 1 then
            table.insert(whiteEquips, { index = i, item = realItem })
        end
    end

    if #whiteEquips == 0 then
        table.insert(items, UI.Label { text = "背包中没有白色品质装备", fontSize = 12, fontColor = {180,160,140,255}, textAlign = "center", marginTop = 2, marginBottom = 6 })
    else
        for _, entry in ipairs(whiteEquips) do
            local isSelected = selectedBaseIndex_ == entry.index
            table.insert(items, CreateEquipRow(entry.item, entry.index, isSelected,
                function() selectedBaseIndex_ = entry.index; ForgeScene.RebuildUI() end
            ))
        end
    end

    if selectedBaseIndex_ then
        local baseItem = p.bag[selectedBaseIndex_]
        local baseEquip = baseItem.item or baseItem
        table.insert(items, UI.Panel {
            width = "100%", padding = 4, marginBottom = 4,
            backgroundColor = {50,60,30,200}, borderRadius = 4,
            children = {
                UI.Label { text = "已选择基底：" .. (baseEquip.name or "未知装备"), fontSize = 12, fontColor = {150,220,150,255}, fontWeight = "bold", textAlign = "center" },
            },
        })
    end

    -- 黑水晶列表（基于当前选中基底的部位过滤）
    table.insert(items, UI.Panel {
        flexDirection = "row", alignItems = "center", gap = 6, marginBottom = 4, marginTop = 4,
        children = {
            UI.Panel { width = 4, height = 14, backgroundColor = {65,105,225,255}, borderRadius = 2 },
            UI.Label { text = "选择3颗黑水晶（同部位同等级不同属性）", fontSize = 14, fontColor = TEXT_DARK, fontWeight = "bold" },
        },
    })

    local crystalList = {}
    local targetSlot = nil
    if selectedBaseIndex_ then
        local baseItem = p.bag[selectedBaseIndex_]
        local baseEquip = baseItem.item or baseItem
        targetSlot = baseEquip.slot
    end

    for i, item in ipairs(p.bag or {}) do
        if i ~= selectedBaseIndex_ then
            local realItem = item.item or item
            if realItem.extractAttr and realItem.extractSlot then
                if not targetSlot or realItem.extractSlot == targetSlot then
                    table.insert(crystalList, { index = i, item = realItem })
                end
            end
        end
    end

    if #crystalList == 0 then
        table.insert(items, UI.Label { text = "没有匹配部位的黑水晶", fontSize = 12, fontColor = {180,160,140,255}, textAlign = "center", marginTop = 4 })
    else
        -- 按部位分组
        local slotGroups = {}
        for _, entry in ipairs(crystalList) do
            local slot = entry.item.extractSlot
            if not slotGroups[slot] then slotGroups[slot] = {} end
            table.insert(slotGroups[slot], entry)
        end

        for slot, crystals in pairs(slotGroups) do
            if #crystals >= 3 then
                local slotName = ItemData.SlotNames[slot] or slot
                table.insert(items, UI.Panel { width = "100%", padding = 6, marginBottom = 4,
                    backgroundColor = {215, 195, 165, 200}, borderRadius = 6, borderWidth = 1, borderColor = CONTENT_BORDER,
                    flexDirection = "row", justifyContent = "space-between", alignItems = "center",
                    children = {
                        UI.Label { text = slotName .. " (" .. #crystals .. "颗)", fontSize = 12, fontColor = TEXT_DARK, fontWeight = "bold" },
                        UI.Panel { width = 64, height = 28, justifyContent = "center", alignItems = "center",
                            backgroundColor = selectedBaseIndex_ and {215,170,55,255} or {150,150,150,255},
                            borderRadius = 4, borderWidth = 1, borderColor = selectedBaseIndex_ and {185,142,35,255} or {120,120,120,255},
                            onClick = function()
                                if not selectedBaseIndex_ then ShowToast("请先选择白色装备基底", "info"); return end
                                local indices = {}
                                for i = 1, 3 do table.insert(indices, crystals[i].index) end
                                ActionClient.Request("forge_recombine", { slot = slot, crystalIndices = indices, baseIndex = selectedBaseIndex_ }, function(success, message, delta)
                                    ShowToast(message or (success and "重组成功" or "操作失败"), success and "success" or "error")
                                    selectedBaseIndex_ = nil
                                    ForgeScene.RebuildUI()
                                end)
                            end,
                            children = { UI.Label { text = "重组", fontSize = 11, fontColor = selectedBaseIndex_ and {65,38,10,255} or {180,180,180,255}, fontWeight = "bold" } }
                        },
                    }
                })
                for _, entry in ipairs(crystals) do
                    local attr = entry.item.extractAttr
                    table.insert(items, UI.Panel { width = "100%", padding = 4, marginBottom = 1,
                        backgroundColor = {205, 190, 165, 180}, borderRadius = 4,
                        flexDirection = "row", justifyContent = "space-between",
                        children = {
                            UI.Label { text = "  " .. (ItemData.StatNames[attr.stat] or attr.stat) .. "+" .. math.floor(attr.value), fontSize = 10, fontColor = TEXT_BROWN },
                            UI.Label { text = "Lv." .. (entry.item.extractLevel or 1), fontSize = 10, fontColor = {140,120,100,255} },
                        }
                    })
                end
            end
        end

        -- 检查是否有部位满足3颗条件
        local hasUsable = false
        for _, crystals in pairs(slotGroups) do
            if #crystals >= 3 then hasUsable = true; break end
        end
        if not hasUsable then
            table.insert(items, UI.Label { text = "没有部位同时拥有3颗以上同部位黑水晶", fontSize = 12, fontColor = {180,160,140,255}, textAlign = "center", marginTop = 4 })
        end
    end

    return items
end

-- ============================================================================
-- 标签5：属性转换（天换石 + 黑水晶 → 改变装备需求属性）
-- ============================================================================
local function BuildAttrConvertTab()
    local p = PlayerData.GetPlayer()
    if not p then return {} end
    local items = {}

    table.insert(items, UI.Panel {
        padding = 8, marginBottom = 6,
        backgroundColor = {215, 195, 165, 200}, borderRadius = 6,
        borderWidth = 1, borderColor = CONTENT_BORDER,
        children = {
            UI.Label { text = "属性转换：使用1颗天换石 + 1颗带属性黑水晶，随机改变装备需求属性类型", fontSize = 11, fontColor = TEXT_BROWN, textAlign = "center" },
        },
    })

    -- 天换石数量显示
    local tianhuanCount = InventoryManager.CountItem("tianhuan_stone")
    table.insert(items, UI.Panel {
        width = "100%", padding = 8, marginBottom = 6,
        backgroundColor = {205, 190, 165, 180}, borderRadius = 6,
        flexDirection = "row", justifyContent = "space-between",
        children = {
            UI.Label { text = "天换石数量", fontSize = 13, fontColor = TEXT_DARK, fontWeight = "bold" },
            UI.Label { text = tostring(tianhuanCount), fontSize = 13, fontColor = tianhuanCount > 0 and {100,200,100,255} or {200,80,80,255}, fontWeight = "bold" },
        },
    })

    -- 选择装备
    table.insert(items, UI.Panel {
        flexDirection = "row", alignItems = "center", gap = 6, marginBottom = 4, marginTop = 4,
        children = {
            UI.Panel { width = 4, height = 14, backgroundColor = {215,185,110,255}, borderRadius = 2 },
            UI.Label { text = "选择要转换的装备", fontSize = 14, fontColor = TEXT_DARK, fontWeight = "bold" },
        },
    })

    local equipCount = 0
    for i, item in ipairs(p.bag or {}) do
        if item.type == "equip" and (item.quality or 1) >= 2 then  -- 蓝品及以上
            equipCount = equipCount + 1
            local isSelected = attrConvertSelectedEquip_ == i
            table.insert(items, CreateEquipRow(item, i, isSelected,
                function() attrConvertSelectedEquip_=i; attrConvertSelectedCrystal_=nil; ForgeScene.RebuildUI() end
            ))
        end
    end
    if equipCount == 0 then
        table.insert(items, UI.Label { text = "没有可转换的装备（需要蓝色及以上品质）", fontSize = 12, fontColor = {180,160,140,255}, textAlign = "center", marginTop = 4 })
    end

    -- 选择黑水晶
    if attrConvertSelectedEquip_ then
        table.insert(items, UI.Divider { color = {100,80,60,80}, spacing = 4 })
        table.insert(items, UI.Panel {
            flexDirection = "row", alignItems = "center", gap = 6, marginBottom = 4,
            children = {
                UI.Panel { width = 4, height = 14, backgroundColor = {65,105,225,255}, borderRadius = 2 },
                UI.Label { text = "选择带属性的黑水晶", fontSize = 14, fontColor = TEXT_DARK, fontWeight = "bold" },
            },
        })

        local crystalCount = 0
        for i, item in ipairs(p.bag or {}) do
            if item.extractAttr and item.extractAttr.stat then
                crystalCount = crystalCount + 1
                local isSelected = attrConvertSelectedCrystal_ == i
                local attr = item.extractAttr
                table.insert(items, UI.Panel {
                    width = "100%", padding = 6, marginBottom = 2,
                    backgroundColor = isSelected and ITEM_ROW_SEL_BG or {40,28,15,180},
                    borderRadius = 4, borderWidth = isSelected and 2 or 1,
                    borderColor = isSelected and ITEM_ROW_SEL_BORDER or {80,60,40,80},
                    onClick = function() attrConvertSelectedCrystal_=i; ForgeScene.RebuildUI() end,
                    children = {
                        UI.Label { text = (ItemData.StatNames[attr.stat] or attr.stat) .. "+" .. math.floor(attr.value), fontSize = 12, fontColor = {220,200,170,255} },
                    },
                })
            end
        end
        if crystalCount == 0 then
            table.insert(items, UI.Label { text = "背包中没有带属性的黑水晶", fontSize = 12, fontColor = {180,160,140,255}, textAlign = "center", marginTop = 4 })
        end
    end

    -- 执行按钮
    if attrConvertSelectedEquip_ and attrConvertSelectedCrystal_ then
        local canConvert = tianhuanCount > 0
        table.insert(items, UI.Panel {
            width = "100%", alignItems = "center", marginTop = 10,
            children = {
                UI.Panel {
                    width = "60%", height = 42, justifyContent = "center", alignItems = "center",
                    backgroundColor = canConvert and {215,170,55,255} or {150,150,150,255},
                    borderRadius = 6, borderWidth = 2,
                    borderColor = canConvert and {185,142,35,255} or {120,120,120,255},
                    onClick = function()
                        if not canConvert then ShowToast("天换石不足", "error"); return end
                        ActionClient.Request("forge_convert_attr", { equipIndex = attrConvertSelectedEquip_, crystalIndex = attrConvertSelectedCrystal_ }, function(success, message, delta)
                            ShowToast(message or (success and "转换成功" or "操作失败"), success and "success" or "error")
                            if success then
                                attrConvertSelectedEquip_ = nil
                                attrConvertSelectedCrystal_ = nil
                            end
                            ForgeScene.RebuildUI()
                        end)
                    end,
                    children = { UI.Label { text = "转换属性", fontSize = 16, fontColor = canConvert and {50,35,15,255} or {180,180,180,255}, fontWeight = "bold" } },
                },
            },
        })
    end

    return items
end

-- ============================================================================
-- 标签6：改造（强化+1到+12）
-- ============================================================================
local function BuildUpgradeTab()
    local p = PlayerData.GetPlayer()
    if not p then return {} end
    local items = {}

    table.insert(items, UI.Panel {
        flexDirection = "row", alignItems = "center", gap = 6, marginBottom = 6,
        children = {
            UI.Panel { width = 4, height = 16, backgroundColor = {255,200,50,255}, borderRadius = 2 },
            UI.Label { text = "装备改造（改一到改十二）", fontSize = 16, fontColor = TEXT_DARK, fontWeight = "bold" },
        },
    })
    table.insert(items, UI.Panel {
        padding = 6, marginBottom = 6,
        backgroundColor = {215, 195, 165, 200}, borderRadius = 6, borderWidth = 1, borderColor = CONTENT_BORDER,
        children = {
            UI.Label { text = "武器用超级灵石，防具用超级晶石 | 1-3级100%成功，4级+累计完成度到100%必成", fontSize = 11, fontColor = TEXT_BROWN, textAlign = "center" },
            UI.Label { text = "每次消耗2-6颗，放越多成功率越高 | 改5以上额外增加所有属性", fontSize = 10, fontColor = {180,160,140,255}, textAlign = "center", marginTop = 2 },
        },
    })

    local equipCount = 0
    for i, item in ipairs(p.bag or {}) do
        if item.type == "equip" then
            equipCount = equipCount + 1
            local isSelected = selectedBagIndex_ == i
            local refine = item.refine or 0
            table.insert(items, CreateEquipRow(item, i, isSelected,
                function() selectedBagIndex_=i; ForgeScene.RebuildUI() end,
                UI.Label { text = "+"..refine, fontSize = 13, fontColor = refine>0 and {255,200,50,255} or {180,160,140,255}, fontWeight = "bold" }
            ))
        end
    end

    if equipCount == 0 then
        table.insert(items, UI.Label { text = "背包中暂无装备", fontSize = 14, fontColor = {180,160,140,255}, textAlign = "center", marginTop = 20 })
    end

    if selectedBagIndex_ then
        local item = p.bag[selectedBagIndex_]
        if item and item.type == "equip" then
            local refine = item.refine or 0
            local nextLevel = nil
            for _, lv in ipairs(ForgeData.RefineLevels) do
                if lv.level == refine + 1 then nextLevel = lv; break end
            end

            table.insert(items, UI.Divider { color = {100,80,60,80}, spacing = 6 })
            local detail = {
                UI.Label { text = (item.name or "装备").." +"..refine.." 改造", fontSize = 15, fontColor = {255,200,50,255}, fontWeight = "bold" },
            }

            if nextLevel then
                local stoneId = ForgeData.GetRefineStoneId(item.slot)
                local stoneName = stoneId == "super_ling_shi" and "超级灵石" or "超级晶石"
                local stoneCount = InventoryManager.CountItem(stoneId)
                local hasProtect = InventoryManager.CountItem("item_talisman")
                local completion = item.refineCompletion or 0

                -- 降级警告（改4以上通过完成度系统累积，改5+失败掉级）
                if refine >= 3 then  -- 问道: 改4(即当前+3升到+4)及以上失败用完成度系统
                    local dropWarn = refine >= 5 and "改5及以上失败将降低1级！" or "改4失败不降级，只累计完成度"
                    table.insert(detail, UI.Panel {
                        width = "100%", padding = 6, marginBottom = 6,
                        backgroundColor = {80,20,20,220}, borderRadius = 4,
                        borderWidth = 1, borderColor = {200,40,40,255},
                        children = {
                            UI.Label { text = "⚠ 注意：改造4级以上失败，将通过完成度系统累计进度！", fontSize = 12, fontColor = {255,180,180,255}, fontWeight = "bold", textAlign = "center" },
                            refine >= 5 and UI.Label { text = dropWarn, fontSize = 11, fontColor = {255,150,100,255}, textAlign = "center" } or nil,
                            hasProtect > 0 and UI.Label { text = "使用保护符可增加完成度，且不降级", fontSize = 11, fontColor = {150,200,150,255}, textAlign = "center" } or nil,
                        },
                    })
                end

                local bonus = ForgeData.GetRefineBonus(nextLevel.level, item.slot)
                local statInfo = {}
                for k, v in pairs(bonus) do
                    table.insert(statInfo, StatName(k).."+"..v)
                end

                table.insert(detail, UI.Panel {
                    width = "100%", marginTop = 8, padding = 8,
                    backgroundColor = {40,28,15,180}, borderRadius = 4, gap = 3,
                    children = {
                        UI.Panel { flexDirection = "row", justifyContent = "space-between",
                            children = { UI.Label { text = "目标", fontSize = 12, fontColor = {200,180,160,255} }, UI.Label { text = nextLevel.name, fontSize = 12, fontColor = {255,200,50,255}, fontWeight = "bold" } } },
                        UI.Label { text = "属性加成: "..table.concat(statInfo, " "), fontSize = 11, fontColor = {150,200,150,255}, marginTop = 2 },
                    },
                })

                -- 改造完成度进度条
                if nextLevel.baseSuccess < 1.0 then
                    table.insert(detail, UI.Panel {
                        width = "100%", marginTop = 6, padding = 6,
                        backgroundColor = {40,28,15,180}, borderRadius = 4,
                        children = {
                            UI.Panel { flexDirection = "row", justifyContent = "space-between",
                                children = {
                                    UI.Label { text = "改造完成度", fontSize = 12, fontColor = {200,180,160,255} },
                                    UI.Label { text = completion.."%", fontSize = 12, fontColor = completion >= 100 and {100,200,100,255} or {255,200,50,255}, fontWeight = "bold" },
                                },
                            },
                            UI.Panel {
                                width = "100%", height = 12, marginTop = 3,
                                backgroundColor = {60,45,25,200}, borderRadius = 6,
                                children = {
                                    UI.Panel {
                                        width = math.floor(completion * 0.8) .. "%", height = 12,
                                        backgroundColor = completion >= 100 and {100,200,100,255} or {255,200,50,255}, borderRadius = 6,
                                    },
                                },
                            },
                        },
                    })
                end

                -- 石头数量选择器（2-6颗）
                local selectedStoneCount = selectedPhase_ and tonumber(selectedPhase_) or nextLevel.minStone
                selectedStoneCount = math.max(nextLevel.minStone, math.min(nextLevel.maxStone, selectedStoneCount))
                if nextLevel.maxStone > nextLevel.minStone then
                    local stoneBtns = {}
                    for s = nextLevel.minStone, nextLevel.maxStone do
                        local isSel = selectedStoneCount == s
                        local rate = ForgeData.CalcRefineSuccessRate(nextLevel, s)
                        table.insert(stoneBtns, UI.Panel {
                            flex = 1, height = 38,
                            justifyContent = "center", alignItems = "center",
                            backgroundColor = isSel and {220,180,80,255} or {100,80,60,200},
                            borderRadius = 4, borderWidth = 1,
                            borderColor = isSel and {255,200,50,255} or {80,60,40,100},
                            onClick = function() selectedPhase_=tostring(s); ForgeScene.RebuildUI() end,
                            gap = 2,
                            children = {
                                UI.Label { text = s.."颗", fontSize = 12, fontColor = isSel and {50,35,15,255} or {200,180,160,255}, fontWeight = isSel and "bold" or "normal" },
                                UI.Label { text = math.floor(rate*100).."%", fontSize = 9, fontColor = isSel and {80,60,20,255} or {160,140,120,255} },
                            },
                        })
                    end
                    table.insert(detail, UI.Panel {
                        width = "100%", marginTop = 6,
                        children = {
                            UI.Label { text = "选择"..stoneName.."数量：", fontSize = 11, fontColor = {180,160,140,255}, marginBottom = 3 },
                            UI.Panel { width = "100%", flexDirection = "row", gap = 3, children = stoneBtns },
                        },
                    })
                end

                table.insert(detail, UI.Panel {
                    width = "100%", padding = 8, marginTop = 6,
                    backgroundColor = {40,28,15,180}, borderRadius = 4, gap = 3,
                    children = {
                        UI.Panel { flexDirection = "row", justifyContent = "space-between",
                            children = { UI.Label { text = stoneName, fontSize = 12, fontColor = {200,180,160,255} }, UI.Label { text = stoneCount.."/"..selectedStoneCount, fontSize = 12, fontColor = stoneCount>=selectedStoneCount and {100,200,100,255} or {200,80,80,255}, fontWeight = "bold" } } },
                        UI.Panel { flexDirection = "row", justifyContent = "space-between",
                            children = { UI.Label { text = "银元宝", fontSize = 12, fontColor = {200,180,160,255} }, UI.Label { text = tostring(nextLevel.costSilver), fontSize = 12, fontColor = {180,200,220,255}, fontWeight = "bold" } } },
                    },
                })
                table.insert(detail, UI.Panel {
                    flexDirection = "row", alignItems = "center", gap = 6, marginTop = 6,
                    children = {
                        UI.Label { text = "保护符: "..hasProtect.."个", fontSize = 11, fontColor = hasProtect>0 and {150,200,150,255} or {180,160,140,255} },
                    },
                })
                table.insert(detail, UI.Panel {
                    width = "100%", flexDirection = "row", gap = 8, marginTop = 10, justifyContent = "center",
                    children = {
                        UI.Panel {
                            width = 100, height = 38, justifyContent = "center", alignItems = "center",
                            backgroundColor = {215,170,55,255}, borderRadius = 6, borderWidth = 2, borderColor = {185,142,35,255},
                            onClick = function()
                                ActionClient.Request("forge_upgrade_quality", { bagIndex = selectedBagIndex_, useProtect = false, stoneCount = selectedStoneCount }, function(success, message, delta)
                                    ShowToast(message or (success and "改造成功" or "操作失败"), success and "success" or "error"); ForgeScene.RebuildUI()
                                end)
                            end,
                            children = { UI.Label { text = "普通改造", fontSize = 13, fontColor = {50,35,15,255}, fontWeight = "bold" } },
                        },
                        hasProtect > 0 and UI.Panel {
                            width = 100, height = 38, justifyContent = "center", alignItems = "center",
                            backgroundColor = {60,160,60,255}, borderRadius = 6, borderWidth = 2, borderColor = {45,130,45,255},
                            onClick = function()
                                ActionClient.Request("forge_upgrade_quality", { bagIndex = selectedBagIndex_, useProtect = true, stoneCount = selectedStoneCount }, function(success, message, delta)
                                    ShowToast(message or (success and "改造成功" or "操作失败"), success and "success" or "error"); ForgeScene.RebuildUI()
                                end)
                            end,
                            children = { UI.Label { text = "保护改造", fontSize = 13, fontColor = {255,255,255,255}, fontWeight = "bold" } },
                        } or nil,
                    },
                })
            else
                table.insert(detail, UI.Label { text = "已达最高改造等级（改十二）！", fontSize = 14, fontColor = {255,200,50,255}, marginTop = 8, textAlign = "center" })
            end

            table.insert(items, UI.Panel {
                width = "100%", padding = 12,
                backgroundColor = DETAIL_BG, borderRadius = 8, borderWidth = 1.5, borderColor = DETAIL_BORDER,
                boxShadow = { { x = 0, y = 1, blur = 4, spread = 0, color = {0, 0, 0, 20} } },
                children = detail,
            })
        end
    end

    return items
end

-- ============================================================================
-- 标签4：强化（超级圣水晶强化附加属性数值至满值）
-- ============================================================================
local function BuildEnhanceTab()
    local p = PlayerData.GetPlayer()
    if not p then return {} end
    local items = {}

    table.insert(items, UI.Panel {
        flexDirection = "row", alignItems = "center", gap = 6, marginBottom = 6,
        children = {
            UI.Panel { width = 4, height = 16, backgroundColor = {200,120,200,255}, borderRadius = 2 },
            UI.Label { text = "强化附加属性（圣水晶）", fontSize = 16, fontColor = TEXT_DARK, fontWeight = "bold" },
        },
    })
    table.insert(items, UI.Panel {
        padding = 6, marginBottom = 6,
        backgroundColor = {215, 195, 165, 200}, borderRadius = 6, borderWidth = 1, borderColor = CONTENT_BORDER,
        children = {
            UI.Label { text = "使用圣水晶提升装备附加属性数值，<60级消耗圣水晶，≥60级消耗超级圣水晶。失败不降级，材料不消失。", fontSize = 11, fontColor = TEXT_BROWN },
        },
    })

    local equipCount = 0
    for i, item in ipairs(p.bag or {}) do
        if item.type == "equip" and item.bonusStats and #item.bonusStats > 0 then
            equipCount = equipCount + 1
            local isSelected = selectedBagIndex_ == i
            table.insert(items, CreateEquipRow(item, i, isSelected,
                function() selectedBagIndex_=i; selectedAttrIndex_=nil; ForgeScene.RebuildUI() end,
                UI.Label { text = #item.bonusStats.."条属性", fontSize = 12, fontColor = {200,180,160,255} }
            ))
        end
    end

    if equipCount == 0 then
        table.insert(items, UI.Label { text = "没有可强化附加属性的装备", fontSize = 14, fontColor = {180,160,140,255}, textAlign = "center", marginTop = 20 })
    end

    if selectedBagIndex_ then
        local item = p.bag[selectedBagIndex_]
        if item and item.bonusStats and #item.bonusStats > 0 then
            table.insert(items, UI.Divider { color = {100,80,60,80}, spacing = 6 })
            local detail = {
                UI.Label { text = item.name.." 附加属性", fontSize = 15, fontColor = {255,200,50,255}, fontWeight = "bold" },
            }
            for ai, attr in ipairs(item.bonusStats) do
                local isAttrSel = selectedAttrIndex_ == ai
                local progress = attr.maxValue > 0 and math.floor(attr.value / attr.maxValue * 100) or 0
                local isMax = attr.value >= attr.maxValue
                table.insert(detail, UI.Panel {
                    width = "100%", padding = 6, marginTop = 4,
                    backgroundColor = isAttrSel and {80,60,35,240} or {40,28,15,180},
                    borderRadius = 4, borderWidth = isAttrSel and 2 or 1,
                    borderColor = isAttrSel and {220,180,80,255} or {80,60,40,80},
                    onClick = function() selectedAttrIndex_=ai; ForgeScene.RebuildUI() end,
                    gap = 3,
                    children = {
                        UI.Panel {
                            flexDirection = "row", justifyContent = "space-between",
                            children = {
                                UI.Label { text = StatName(attr.stat), fontSize = 13, fontColor = {220,200,170,255}, fontWeight = "bold" },
                                UI.Label { text = StatValueStr(attr.stat, attr.value).." / "..StatValueStr(attr.stat, attr.maxValue), fontSize = 12, fontColor = isMax and {100,200,100,255} or {200,180,160,255} },
                            },
                        },
                        isMax and UI.Label { text = "已达满值！", fontSize = 11, fontColor = {100,200,100,255} } or nil,
                    },
                })
            end

            if selectedAttrIndex_ then
                local attr = item.bonusStats[selectedAttrIndex_]
                if attr and attr.value < attr.maxValue then
                    local currentEnhance = attr.enhancedLevel or 0
                    local nextCfg = nil
                    for _, cfg in ipairs(ForgeData.BonusEnhance) do
                        if cfg.enhanceLevel == currentEnhance + 1 then nextCfg = cfg; break end
                    end
                    if nextCfg then
                        local itemLevel = item.level or 0
                        local saintCrystalName = "圣水晶"
                        local saintCrystalId = "saint_crystal"
                        if itemLevel >= 60 then
                            saintCrystalName = "超级圣水晶"
                            saintCrystalId = "super_saint_crystal"
                        end
                        local hasCrystal = InventoryManager.CountItem(saintCrystalId)
                        table.insert(detail, UI.Panel {
                            width = "100%", padding = 8, marginTop = 6,
                            backgroundColor = {40,28,15,180}, borderRadius = 4, gap = 3,
                            children = {
                                UI.Panel { flexDirection="row", justifyContent="space-between",
                                    children = { UI.Label{text=saintCrystalName,fontSize=12,fontColor={200,180,160,255}}, UI.Label{text=hasCrystal.."/"..nextCfg.costSaintCrystal,fontSize=12,fontColor=hasCrystal>=nextCfg.costSaintCrystal and {100,200,100,255} or {200,80,80,255},fontWeight="bold"} } },
                                UI.Panel { flexDirection="row", justifyContent="space-between",
                                    children = { UI.Label{text="成功率",fontSize=12,fontColor={200,180,160,255}}, UI.Label{text=math.floor(nextCfg.successRate*100).."%",fontSize=12,fontColor={100,200,100,255},fontWeight="bold"} } },
                                UI.Panel { flexDirection="row", justifyContent="space-between",
                                    children = { UI.Label{text="银元宝",fontSize=12,fontColor={200,180,160,255}}, UI.Label{text=tostring(nextCfg.costSilver),fontSize=12,fontColor={180,200,220,255},fontWeight="bold"} } },
                            },
                        })

                        -- 强化完成度进度条
                        local enhanceCompletion = attr.enhanceCompletion or 0
                        if enhanceCompletion > 0 then
                            table.insert(detail, UI.Panel {
                                width = "100%", marginTop = 4, padding = 6,
                                backgroundColor = {40,28,15,180}, borderRadius = 4,
                                children = {
                                    UI.Panel { flexDirection = "row", justifyContent = "space-between",
                                        children = {
                                            UI.Label { text = "强化完成度", fontSize = 12, fontColor = {200,180,160,255} },
                                            UI.Label { text = enhanceCompletion.."%", fontSize = 12, fontColor = enhanceCompletion >= 100 and {100,200,100,255} or {255,200,50,255}, fontWeight = "bold" },
                                        },
                                    },
                                    UI.Panel {
                                        width = "100%", height = 12, marginTop = 3,
                                        backgroundColor = {60,45,25,200}, borderRadius = 6,
                                        children = {
                                            UI.Panel {
                                                width = math.floor(enhanceCompletion * 0.8) .. "%", height = 12,
                                                backgroundColor = enhanceCompletion >= 100 and {100,200,100,255} or {255,200,50,255}, borderRadius = 6,
                                            },
                                        },
                                    },
                                },
                            })
                        end

                        -- 同属性黑水晶选择区
                        table.insert(detail, UI.Panel {
                            width = "100%", marginTop = 6, padding = 6,
                            backgroundColor = {40,28,15,180}, borderRadius = 4,
                            children = {
                                UI.Label { text = "选择同属性黑水晶（同属性，等级≥装备等级-9）：", fontSize = 11, fontColor = {200,180,160,255}, marginBottom = 3 },
                            },
                        })

                        local hasMatchingCrystal = false
                        for ci, cslot in ipairs(p.bag or {}) do
                            local cItem = cslot.item or cslot
                            if cItem.extractAttr and cItem.extractAttr.stat == attr.stat then
                                local bcLevel = cItem.extractLevel or 0
                                local bcName = cItem.name or "黑水晶"
                                if bcLevel >= (item.level or 0) - 9 then
                                    hasMatchingCrystal = true
                                    local isCrySel = selectedCrystalIndex_ == ci
                                    table.insert(detail, UI.Panel {
                                        width = "100%", padding = 5, marginTop = 2,
                                        backgroundColor = isCrySel and {80,60,35,240} or {40,28,15,180},
                                        borderRadius = 4, borderWidth = isCrySel and 2 or 1,
                                        borderColor = isCrySel and {220,180,80,255} or {80,60,40,80},
                                        onClick = function() selectedCrystalIndex_ = ci; ForgeScene.RebuildUI() end,
                                        flexDirection = "row", justifyContent = "space-between",
                                        children = {
                                            UI.Label { text = (ItemData.StatNames[attr.stat] or attr.stat) .. "+" .. math.floor(cItem.extractAttr.value), fontSize = 11, fontColor = {220,200,170,255} },
                                            UI.Label { text = "Lv." .. bcLevel, fontSize = 10, fontColor = {140,120,100,255} },
                                        },
                                    })
                                end
                            end
                        end

                        if not hasMatchingCrystal then
                            table.insert(detail, UI.Label { text = "背包中没有匹配的同属性黑水晶", fontSize = 11, fontColor = {200,140,140,255}, marginTop = 2, marginBottom = 2 })
                        end

                        table.insert(detail, UI.Panel {
                            width = "100%", alignItems = "center", marginTop = 8,
                            children = {
                                UI.Panel {
                                    width = "60%", height = 38, justifyContent = "center", alignItems = "center",
                                    backgroundColor = selectedCrystalIndex_ and {215,170,55,255} or {150,150,150,255},
                                    borderRadius = 6, borderWidth = 2,
                                    borderColor = selectedCrystalIndex_ and {185,142,35,255} or {120,120,120,255},
                                    onClick = function()
                                        if not selectedCrystalIndex_ then ShowToast("请选择同属性黑水晶", "info"); return end
                                        ActionClient.Request("forge_enhance_bonus", { bagIndex = selectedBagIndex_, attrIndex = selectedAttrIndex_, crystalIndex = selectedCrystalIndex_ }, function(success, message, delta)
                                            ShowToast(message or (success and "强化成功" or "操作失败"), success and "success" or "error")
                                            selectedCrystalIndex_ = nil
                                            ForgeScene.RebuildUI()
                                        end)
                                    end,
                                    children = { UI.Label { text = "强化属性", fontSize = 14, fontColor = selectedCrystalIndex_ and {50,35,15,255} or {180,180,180,255}, fontWeight = "bold" } },
                                },
                            },
                        })
                    end
                end
            end

            table.insert(items, UI.Panel {
                width = "100%", padding = 12,
                backgroundColor = DETAIL_BG, borderRadius = 8, borderWidth = 1.5, borderColor = DETAIL_BORDER,
                boxShadow = { { x = 0, y = 1, blur = 4, spread = 0, color = {0, 0, 0, 20} } },
                children = detail,
            })
        end
    end

    return items
end

-- ============================================================================
-- 标签5：分解（装备分解回收材料）
-- ============================================================================
local function BuildDecompTab()
    local p = PlayerData.GetPlayer()
    if not p then return {} end
    local items = {}

    table.insert(items, UI.Panel {
        flexDirection = "row", alignItems = "center", gap = 6, marginBottom = 6,
        children = {
            UI.Panel { width = 4, height = 16, backgroundColor = {200,80,80,255}, borderRadius = 2 },
            UI.Label { text = "装备分解", fontSize = 16, fontColor = TEXT_DARK, fontWeight = "bold" },
        },
    })
    table.insert(items, UI.Panel {
        padding = 6, marginBottom = 6,
        backgroundColor = {215, 195, 165, 200}, borderRadius = 6, borderWidth = 1, borderColor = CONTENT_BORDER,
        children = {
            UI.Label { text = "分解装备可回收部分材料，品质越高返还越多", fontSize = 11, fontColor = TEXT_BROWN },
        },
    })

    local equipCount = 0
    for i, item in ipairs(p.bag or {}) do
        if item.type == "equip" then
            equipCount = equipCount + 1
            local isSelected = selectedBagIndex_ == i
            table.insert(items, CreateEquipRow(item, i, isSelected,
                function() selectedBagIndex_=i; ForgeScene.RebuildUI() end,
                isSelected and UI.Panel {
                    width = 56, height = 30, justifyContent = "center", alignItems = "center",
                    backgroundColor = {195,55,35,255}, borderRadius = 4, borderWidth = 1, borderColor = {160,40,25,255},
                    onClick = function()
                        ActionClient.Request("forge_decompose", { bagIndex = selectedBagIndex_ }, function(success, message, delta)
                            ShowToast(message or (success and "分解成功" or "操作失败"), success and "success" or "error")
                            selectedBagIndex_ = nil; ForgeScene.RebuildUI()
                        end)
                    end,
                    children = { UI.Label { text = "分解", fontSize = 12, fontColor = {255,255,255,255}, fontWeight = "bold" } },
                } or nil
            ))
        end
    end

    if equipCount == 0 then
        table.insert(items, UI.Label { text = "没有可分解的装备", fontSize = 14, fontColor = {180,160,140,255}, textAlign = "center", marginTop = 20 })
    end

    return items
end

-- ============================================================================
-- 标签6：共鸣（五行套装检测与激活）
-- ============================================================================
local function BuildResonanceTab()
    local p = PlayerData.GetPlayer()
    if not p then return {} end
    local items = {}

    table.insert(items, UI.Panel {
        flexDirection = "row", alignItems = "center", gap = 6, marginBottom = 6,
        children = {
            UI.Panel { width = 4, height = 16, backgroundColor = {50,200,80,255}, borderRadius = 2 },
            UI.Label { text = "套装共鸣", fontSize = 16, fontColor = TEXT_DARK, fontWeight = "bold" },
        },
    })

    local greenInfo = SuitSystem.CheckGreenEquipStats(p)
    local suitInfo = SuitSystem.GetActiveSuitInfo()

    -- 当前激活状态
    table.insert(items, UI.Panel {
        width = "100%", padding = 10,
        backgroundColor = {215, 195, 165, 200}, borderRadius = 6, marginBottom = 6,
        borderWidth = 1, borderColor = CONTENT_BORDER,
        children = {
            UI.Panel { flexDirection = "row", justifyContent = "space-between",
                children = {
                    UI.Label { text = "当前套装", fontSize = 14, fontColor = TEXT_BROWN, fontWeight = "bold" },
                    UI.Label { text = suitInfo.phaseName or "无", fontSize = 14, fontColor = suitInfo.phase and {50,200,80,255} or {140,120,100,255}, fontWeight = "bold" },
                },
            },
            greenInfo.totalGreen > 0 and UI.Panel { flexDirection = "row", justifyContent = "space-between", marginTop = 4,
                children = {
                    UI.Label { text = "绿装数量", fontSize = 12, fontColor = TEXT_BROWN },
                    UI.Label { text = greenInfo.totalGreen.."件", fontSize = 12, fontColor = {50,180,50,255}, fontWeight = "bold" },
                },
            } or nil,
            suitInfo.resonance and next(suitInfo.resonance) and UI.Panel { flexDirection = "row", justifyContent = "space-between", marginTop = 4,
                children = {
                    UI.Label { text = "共鸣状态", fontSize = 12, fontColor = TEXT_BROWN },
                    UI.Label { text = "已激活 ✦", fontSize = 12, fontColor = {215,180,60,255}, fontWeight = "bold" },
                },
            } or nil,
        },
    })

    -- 五行套装说明
    table.insert(items, UI.Panel {
        padding = 8, marginBottom = 6,
        backgroundColor = {215, 195, 165, 200}, borderRadius = 6, borderWidth = 1, borderColor = CONTENT_BORDER,
        children = {
            UI.Label { text = "集齐4件以上同等级同相性绿装，激活五行套装效果", fontSize = 11, fontColor = TEXT_BROWN },
            UI.Label { text = "4件同等级+同相性→共鸣额外属性", fontSize = 11, fontColor = {140,120,100,255}, marginTop = 2 },
        },
    })

    -- 五行套装配表明细
    local phaseMap = { GOLD="金套·加法攻", WOOD="木套·加气血", WATER="水套·加防御", FIRE="火套·加速度", EARTH="土套·加物攻" }
    local phaseRows = {}
    for pKey, pDesc in pairs(phaseMap) do
        local cfg = ForgeData.GetResonanceConfig(pKey)
        if cfg then
            local bonusTexts = {}
            for k, v in pairs(cfg.bonus) do
                table.insert(bonusTexts, StatName(k).."+"..v)
            end
            table.insert(phaseRows, UI.Panel {
                flexDirection = "row", justifyContent = "space-between", marginBottom = 2,
                children = {
                    UI.Label { text = pDesc, fontSize = 11, fontColor = TEXT_BROWN },
                    UI.Label { text = table.concat(bonusTexts, " "), fontSize = 10, fontColor = {140,120,100,255} },
                },
            })
        end
    end
    table.insert(items, UI.Panel {
        width = "100%", padding = 8,
        backgroundColor = {205, 190, 165, 180}, borderRadius = 6, marginBottom = 6,
        borderWidth = 1, borderColor = CONTENT_BORDER,
        children = phaseRows,
    })

    -- 已穿戴绿装列表
    if #greenInfo.greenList > 0 then
        table.insert(items, UI.Label { text = "已穿戴绿装（"..#greenInfo.greenList.."件）：", fontSize = 12, fontColor = TEXT_BROWN, fontWeight = "bold", marginBottom = 4 })
        for _, g in ipairs(greenInfo.greenList) do
            table.insert(items, UI.Panel {
                flexDirection = "row", justifyContent = "space-between", padding = 6, marginBottom = 2,
                backgroundColor = {205, 190, 165, 180}, borderRadius = 6,
                children = {
                    UI.Label { text = g.name, fontSize = 12, fontColor = {50,180,50,255} },
                    UI.Label { text = g.phaseName.." Lv."..g.level, fontSize = 11, fontColor = {140,120,100,255} },
                },
            })
        end
    end

    -- 激活按钮
    table.insert(items, UI.Panel {
        width = "100%", alignItems = "center", marginTop = 10,
        children = {
            UI.Panel {
                width = "60%", height = 44, justifyContent = "center", alignItems = "center",
                backgroundColor = {50,200,80,255}, borderRadius = 6, borderWidth = 2, borderColor = {40,160,60,255},
                boxShadow = { { x = 0, y = 1, blur = 4, spread = 0, color = {0, 0, 0, 30} } },
                onClick = function()
                    ActionClient.Request("forge_resonance", {}, function(success, message, delta)
                        ShowToast(message or (success and "套装激活成功" or "操作失败"), success and "success" or "error")
                        ForgeScene.RebuildUI()
                    end)
                end,
                children = { UI.Label { text = "激活套装检测", fontSize = 15, fontColor = {255,255,255,255}, fontWeight = "bold" } },
            },
        },
    })

    return items
end

-- ============================================================================
-- 场景生命周期
-- ============================================================================
function ForgeScene.OnEnter()
    print("[ForgeScene] Enter")
    currentTab_ = "craft"
    selectedRecipe_ = nil; selectedBagIndex_ = nil
    selectedAttrIndex_ = nil; selectedPhase_ = nil; selectedBaseIndex_ = nil; selectedCrystalIndex_ = nil
    local p = PlayerData.GetPlayer()
    if p then ForgeManager.EnsureData(p); ForgeManager.CheckDailyReset(p) end
    ForgeScene.RebuildUI()
end

function ForgeScene.RebuildUI()
    local contentChildren
    if currentTab_ == "craft" then
        contentChildren = BuildCraftTab()
    elseif currentTab_ == "refine" then
        contentChildren = BuildRefineTab()
    elseif currentTab_ == "split" then
        contentChildren = BuildSplitTab()
    elseif currentTab_ == "recombine" then
        contentChildren = BuildRecombineTab()
    elseif currentTab_ == "attr_convert" then
        contentChildren = BuildAttrConvertTab()
    elseif currentTab_ == "upgrade" then
        contentChildren = BuildUpgradeTab()
    elseif currentTab_ == "enhance" then
        contentChildren = BuildEnhanceTab()
    elseif currentTab_ == "decomp" then
        contentChildren = BuildDecompTab()
    elseif currentTab_ == "resonance" then
        contentChildren = BuildResonanceTab()
    else
        contentChildren = {}
    end

    root_ = UI.Panel {
        width = "100%", height = "100%",
        backgroundColor = PANEL_BG,
        children = {
            UI.SafeAreaView {
                width = "100%", height = "100%", flexDirection = "column",
                children = {
                    -- 顶部导航（使用BagScene风格的标题栏）
                    UI.Panel {
                        width = "100%",
                        height = 44,
                        flexDirection = "row",
                        alignItems = "center",
                        justifyContent = "center",
                        backgroundGradient = {
                            type = "linear", direction = "to-bottom",
                            from = {145, 100, 45, 255}, to = {90, 58, 25, 255},
                        },
                        borderBottomWidth = 3,
                        borderColor = {195, 155, 75, 255},
                        boxShadow = {
                            { x = 0, y = 2, blur = 6, spread = 0, color = {0, 0, 0, 60} },
                            { x = 0, y = -1, blur = 2, spread = 0, color = {255, 230, 170, 40}, inset = true },
                        },
                        children = {
                            UI.Panel {
                                position = "absolute", left = 6, top = 6,
                                width = 34, height = 34,
                                justifyContent = "center", alignItems = "center",
                                borderRadius = 17,
                                backgroundColor = {178, 155, 115, 255},
                                borderWidth = 1.5, borderColor = {148, 125, 85, 255},
                                onClick = function()
                                    if GameState then GameState.ChangeState("MAIN_SCENE") end
                                end,
                                children = {
                                    UI.Label { text = "←", fontSize = 18, fontColor = {70, 48, 22, 255}, fontWeight = "bold" },
                                },
                            },
                            UI.Label { text = "✦", fontSize = 14, fontColor = {215, 185, 110, 180}, marginRight = 6 },
                            UI.Label { text = "锻造坊", fontSize = FONT_TITLE, fontColor = TITLE_TEXT, fontWeight = "bold" },
                            UI.Label { text = "✦", fontSize = 14, fontColor = {215, 185, 110, 180}, marginLeft = 6 },
                        },
                    },
                    -- Tab栏
                    UI.Panel { width = "100%", paddingHorizontal = 8, paddingVertical = 6, children = { CreateTabBar() } },
                    -- 内容区（带内边框装饰）
                    UI.Panel {
                        flex = 1, flexBasis = 0, width = "100%",
                        marginHorizontal = 6, marginBottom = 6,
                        backgroundColor = PANEL_BORDER,
                        borderRadius = 8, borderWidth = 1.5, borderColor = CONTENT_BORDER,
                        children = {
                            UI.ScrollView {
                                flex = 1, flexBasis = 0, width = "100%", scrollDirection = "vertical",
                                children = {
                                    UI.Panel {
                                        width = "100%",
                                        paddingHorizontal = 8, paddingVertical = 8,
                                        backgroundColor = CONTENT_BG,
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

function ForgeScene.OnExit()
    print("[ForgeScene] Exit")
    selectedRecipe_ = nil; selectedBagIndex_ = nil
    selectedAttrIndex_ = nil; selectedPhase_ = nil; root_ = nil
end

function ForgeScene.OnUpdate(dt) end

return ForgeScene

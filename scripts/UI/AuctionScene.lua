-- ============================================================================
-- AuctionScene.lua - 拍卖行界面
-- 两标签: 拍卖大厅 / 我的上架
-- ============================================================================

local UI = require("urhox-libs/UI")
local GameConfig       = require "Config.GameConfig"
local AuctionData      = require "Config.AuctionData"
local AuctionManager   = require "Systems.AuctionManager"
local PlayerData       = require "Core.PlayerData"
local ActionClient     = require "network.ActionClient"
local InventoryManager = require "Systems.InventoryManager"
local AssetHelper      = require "Core.AssetHelper"

local C = GameConfig.Colors
local S = GameConfig.Sizes

---@class AuctionScene
AuctionScene = {}

local root_ = nil
local currentTab_ = "hall"
local currentCategory_ = "all"
local selectedListing_ = nil
local currentPage_ = 1
local totalPages_ = 1

-- ============================================================================
-- 标签配置
-- ============================================================================
local TabList = {
    { key = "hall",  label = "拍卖大厅" },
    { key = "mine",  label = "我的上架" },
}

-- ============================================================================
-- 辅助函数
-- ============================================================================
local function ShowToast(msg, variant)
    UI.Toast.Show(msg, { variant = variant or "info" })
end

local function QualityColor(qualityId)
    local map = {
        white  = C.QUALITY_WHITE,
        green  = C.QUALITY_GREEN,
        blue   = C.QUALITY_BLUE,
        purple = C.QUALITY_PURPLE,
        orange = C.QUALITY_ORANGE,
        red    = C.QUALITY_RED,
    }
    return map[qualityId] or C.TEXT_SECONDARY
end

local function FormatPrice(price)
    if price >= 10000 then
        return string.format("%.1f万", price / 10000)
    end
    return tostring(price)
end

local function FormatTime(seconds)
    if seconds <= 0 then return "已过期" end
    local h = math.floor(seconds / 3600)
    local m = math.floor((seconds % 3600) / 60)
    if h > 0 then return h .. "时" .. m .. "分" end
    return m .. "分"
end

-- ============================================================================
-- 分类标签栏
-- ============================================================================
local function CreateCategoryBar()
    local children = {}
    for _, cat in ipairs(AuctionData.Categories) do
        local isActive = (currentCategory_ == cat.id)
        table.insert(children, UI.Button {
            text = cat.name,
            fontSize = S.FONT_SMALL,
            fontColor = isActive and C.TEXT_WHITE or C.TEXT_HINT,
            backgroundColor = isActive and C.GOLD_PRIMARY or {50, 38, 25, 180},
            borderRadius = S.RADIUS_SM,
            paddingLeft = 10, paddingRight = 10,
            paddingTop = 4, paddingBottom = 4,
            marginRight = 4,
            onClick = function()
                currentCategory_ = cat.id
                currentPage_ = 1
                selectedListing_ = nil
                AuctionScene.RebuildUI()
            end,
        })
    end
    return UI.Panel {
        width = "100%",
        flexDirection = "row", flexWrap = "wrap",
        paddingLeft = S.PAD_SM, paddingRight = S.PAD_SM,
        paddingTop = S.PAD_XS, paddingBottom = S.PAD_XS,
        children = children,
    }
end

-- ============================================================================
-- 商品卡片
-- ============================================================================
local function CreateListingCard(listing, index)
    local isSelected = (selectedListing_ and selectedListing_.id == listing.id)
    local qColor = QualityColor(listing.quality)

    return UI.Button {
        width = "100%",
        paddingLeft = S.PAD_SM, paddingRight = S.PAD_SM,
        paddingTop = S.PAD_SM, paddingBottom = S.PAD_SM,
        marginBottom = 4,
        backgroundColor = isSelected and {80, 60, 30, 240} or {50, 38, 25, 200},
        borderRadius = S.RADIUS_SM,
        borderWidth = isSelected and 2 or 1,
        borderColor = isSelected and C.GOLD_ACCENT or {60, 50, 35, 100},
        onClick = function()
            selectedListing_ = listing
            AuctionScene.RebuildUI()
        end,
        children = {
            UI.Panel {
                width = "100%", flexDirection = "row", alignItems = "center",
                children = {
                    -- 品质标识
                    UI.Panel {
                        width = 6, height = 30,
                        backgroundColor = qColor,
                        borderRadius = 3,
                        marginRight = S.PAD_SM,
                    },
                    -- 物品信息
                    UI.Panel {
                        flex = 1,
                        children = {
                            UI.Panel {
                                flexDirection = "row", alignItems = "center",
                                children = {
                                    UI.Label {
                                        text = listing.itemName,
                                        fontSize = S.FONT_BODY,
                                        fontColor = qColor,
                                        fontWeight = "bold",
                                    },
                                    listing.level and listing.level > 1 and UI.Label {
                                        text = " Lv." .. listing.level,
                                        fontSize = S.FONT_TINY,
                                        fontColor = C.TEXT_HINT,
                                        marginLeft = 4,
                                    } or nil,
                                },
                            },
                            UI.Label {
                                text = "卖家: " .. (listing.seller or "未知"),
                                fontSize = S.FONT_TINY,
                                fontColor = C.TEXT_HINT,
                                marginTop = 2,
                            },
                        },
                    },
                    -- 价格
                    UI.Panel {
                        alignItems = "flex-end",
                        children = {
                            AssetHelper.CreateCurrencyLabel("silver", listing.price, {
                                fontSize = S.FONT_BODY,
                                iconSize = 16,
                            }),
                        },
                    },
                },
            },
        },
    }
end

-- ============================================================================
-- 详情面板
-- ============================================================================
local function CreateDetailPanel()
    if not selectedListing_ then
        return UI.Panel {
            width = "100%", height = 100,
            backgroundColor = C.PANEL_BG,
            borderRadius = S.RADIUS_MD,
            justifyContent = "center", alignItems = "center",
            children = {
                UI.Label { text = "选择物品查看详情", fontSize = S.FONT_BODY, fontColor = C.TEXT_HINT },
            },
        }
    end

    local listing = selectedListing_
    local qColor = QualityColor(listing.quality)
    local p = PlayerData.GetPlayer()
    local canBuy = p and (p.money.silver or 0) >= listing.price
    local isMine = listing.seller == (p and p.name)
    local tax = math.floor(listing.price * AuctionData.TAX_RATE)

    return UI.Panel {
        width = "100%",
        backgroundColor = C.PANEL_BG,
        borderRadius = S.RADIUS_MD,
        padding = S.PAD_MD,
        children = {
            -- 物品名
            UI.Panel {
                width = "100%", flexDirection = "row", alignItems = "center",
                marginBottom = S.PAD_SM,
                children = {
                    UI.Panel { width = 4, height = 20, backgroundColor = qColor, borderRadius = 2, marginRight = 8 },
                    UI.Label {
                        text = listing.itemName,
                        fontSize = S.FONT_SUBTITLE,
                        fontColor = qColor,
                        fontWeight = "bold",
                    },
                },
            },
            UI.Divider { color = C.DIVIDER, marginBottom = S.PAD_SM },
            -- 信息行
            UI.Panel {
                width = "100%", flexDirection = "row", justifyContent = "space-between",
                marginBottom = 4,
                children = {
                    UI.Label { text = "卖家", fontSize = S.FONT_SMALL, fontColor = C.TEXT_HINT },
                    UI.Label { text = listing.seller or "未知", fontSize = S.FONT_SMALL, fontColor = C.TEXT_PRIMARY },
                },
            },
            UI.Panel {
                width = "100%", flexDirection = "row", justifyContent = "space-between",
                marginBottom = 4,
                children = {
                    UI.Label { text = "价格", fontSize = S.FONT_SMALL, fontColor = C.TEXT_HINT },
                    AssetHelper.CreateCurrencyLabel("silver", listing.price, { fontSize = S.FONT_SMALL, iconSize = 14 }),
                },
            },
            UI.Panel {
                width = "100%", flexDirection = "row", justifyContent = "space-between",
                marginBottom = 4,
                children = {
                    UI.Label { text = "手续费(" .. (AuctionData.TAX_RATE * 100) .. "%)", fontSize = S.FONT_SMALL, fontColor = C.TEXT_HINT },
                    UI.Label { text = FormatPrice(tax), fontSize = S.FONT_SMALL, fontColor = C.TEXT_SECONDARY },
                },
            },
            UI.Divider { color = C.DIVIDER, marginTop = S.PAD_SM, marginBottom = S.PAD_SM },
            -- 按钮
            isMine and UI.Label {
                text = "这是你的上架物品",
                fontSize = S.FONT_SMALL, fontColor = C.TEXT_HINT,
                textAlign = "center", width = "100%",
            } or UI.Button {
                text = canBuy and "购买" or "银元宝不足",
                width = "100%", height = S.BTN_HEIGHT,
                variant = canBuy and "primary" or nil,
                backgroundColor = canBuy and C.GOLD_PRIMARY or C.BTN_DISABLED,
                fontColor = C.TEXT_WHITE,
                fontSize = S.FONT_BODY,
                borderRadius = S.RADIUS_MD,
                disabled = not canBuy,
                onClick = function()
                    if not canBuy then return end
                    ActionClient.AuctionBuy(selectedListing_.id, function(ok, msg)
                        ShowToast(msg or (ok and "购买成功" or "购买失败"), ok and "success" or "error")
                        if ok then
                            selectedListing_ = nil
                            AuctionScene.RebuildUI()
                        end
                    end)
                end,
            },
        },
    }
end

-- ============================================================================
-- 拍卖大厅Tab
-- ============================================================================
local function BuildHallTab()
    local listings, pages, total = AuctionManager.GetGlobalListings(currentCategory_, currentPage_, 20)
    totalPages_ = pages or 1

    local listCards = {}
    if #listings == 0 then
        table.insert(listCards, UI.Panel {
            width = "100%", height = 80,
            justifyContent = "center", alignItems = "center",
            children = { UI.Label { text = "暂无上架物品", fontSize = S.FONT_BODY, fontColor = C.TEXT_HINT } },
        })
    else
        for i, listing in ipairs(listings) do
            table.insert(listCards, CreateListingCard(listing, i))
        end
    end

    -- 分页
    local pageBar = UI.Panel {
        width = "100%", flexDirection = "row", justifyContent = "center", alignItems = "center",
        paddingTop = S.PAD_SM,
        children = {
            UI.Button {
                text = "上一页", fontSize = S.FONT_SMALL,
                paddingLeft = 12, paddingRight = 12, paddingTop = 4, paddingBottom = 4,
                backgroundColor = currentPage_ > 1 and C.PANEL_HEADER or C.BTN_DISABLED,
                fontColor = C.TEXT_WHITE, borderRadius = S.RADIUS_SM,
                disabled = currentPage_ <= 1,
                onClick = function()
                    if currentPage_ > 1 then
                        currentPage_ = currentPage_ - 1
                        selectedListing_ = nil
                        AuctionScene.RebuildUI()
                    end
                end,
            },
            UI.Label {
                text = currentPage_ .. "/" .. totalPages_,
                fontSize = S.FONT_SMALL, fontColor = C.TEXT_SECONDARY,
                marginLeft = S.PAD_MD, marginRight = S.PAD_MD,
            },
            UI.Button {
                text = "下一页", fontSize = S.FONT_SMALL,
                paddingLeft = 12, paddingRight = 12, paddingTop = 4, paddingBottom = 4,
                backgroundColor = currentPage_ < totalPages_ and C.PANEL_HEADER or C.BTN_DISABLED,
                fontColor = C.TEXT_WHITE, borderRadius = S.RADIUS_SM,
                disabled = currentPage_ >= totalPages_,
                onClick = function()
                    if currentPage_ < totalPages_ then
                        currentPage_ = currentPage_ + 1
                        selectedListing_ = nil
                        AuctionScene.RebuildUI()
                    end
                end,
            },
        },
    }

    return UI.Panel {
        width = "100%", flex = 1,
        children = {
            CreateCategoryBar(),
            -- 商品列表
            UI.ScrollView {
                width = "100%", flex = 1,
                paddingLeft = S.PAD_SM, paddingRight = S.PAD_SM,
                paddingTop = S.PAD_XS,
                children = listCards,
            },
            pageBar,
            -- 详情面板
            UI.Panel {
                width = "100%",
                paddingLeft = S.PAD_SM, paddingRight = S.PAD_SM,
                paddingTop = S.PAD_SM, paddingBottom = S.PAD_SM,
                children = { CreateDetailPanel() },
            },
        },
    }
end

-- ============================================================================
-- 我的上架Tab - 上架列表
-- ============================================================================
local function BuildMineTab()
    local p = PlayerData.GetPlayer()
    AuctionManager.EnsureData(p)

    -- 过期处理
    AuctionManager.ProcessExpired(p)

    local myListings = (p and p.auctionData and p.auctionData.listings) or {}
    local activeListings = {}
    for _, l in ipairs(myListings) do
        if not l.sold then table.insert(activeListings, l) end
    end

    local children = {}

    -- 上架计数
    table.insert(children, UI.Panel {
        width = "100%", flexDirection = "row", justifyContent = "space-between",
        paddingLeft = S.PAD_MD, paddingRight = S.PAD_MD,
        paddingTop = S.PAD_SM, paddingBottom = S.PAD_SM,
        children = {
            UI.Label {
                text = "上架中: " .. #activeListings .. "/" .. AuctionData.MAX_LISTINGS,
                fontSize = S.FONT_SMALL, fontColor = C.TEXT_SECONDARY,
            },
            UI.Button {
                text = "上架新物品",
                fontSize = S.FONT_SMALL,
                fontColor = C.TEXT_WHITE,
                backgroundColor = C.GOLD_PRIMARY,
                borderRadius = S.RADIUS_SM,
                paddingLeft = 12, paddingRight = 12, paddingTop = 4, paddingBottom = 4,
                onClick = function()
                    AuctionScene.ShowListItemModal()
                end,
            },
        },
    })

    if #activeListings == 0 then
        table.insert(children, UI.Panel {
            width = "100%", height = 120,
            justifyContent = "center", alignItems = "center",
            children = { UI.Label { text = "暂无上架物品", fontSize = S.FONT_BODY, fontColor = C.TEXT_HINT } },
        })
    else
        for _, listing in ipairs(activeListings) do
            local qColor = QualityColor(listing.quality)
            local remainTime = (listing.expireAt or 0) - os.time()
            table.insert(children, UI.Panel {
                width = "100%",
                flexDirection = "row", alignItems = "center",
                backgroundColor = {50, 38, 25, 200},
                borderRadius = S.RADIUS_SM,
                padding = S.PAD_SM,
                marginLeft = S.PAD_SM, marginRight = S.PAD_SM,
                marginBottom = 4,
                children = {
                    -- 品质条
                    UI.Panel { width = 4, height = 30, backgroundColor = qColor, borderRadius = 2, marginRight = S.PAD_SM },
                    -- 信息
                    UI.Panel {
                        flex = 1,
                        children = {
                            UI.Label { text = listing.itemName, fontSize = S.FONT_BODY, fontColor = qColor, fontWeight = "bold" },
                            UI.Panel {
                                flexDirection = "row", alignItems = "center", marginTop = 2,
                                children = {
                                    AssetHelper.CreateCurrencyLabel("silver", listing.price, { fontSize = S.FONT_TINY, iconSize = 12 }),
                                    UI.Label {
                                        text = "  剩余" .. FormatTime(remainTime),
                                        fontSize = S.FONT_TINY, fontColor = remainTime < 3600 and C.HP_RED or C.TEXT_HINT,
                                    },
                                },
                            },
                        },
                    },
                    -- 下架按钮
                    UI.Button {
                        text = "下架",
                        fontSize = S.FONT_SMALL,
                        fontColor = C.TEXT_WHITE,
                        backgroundColor = {150, 60, 40, 255},
                        borderRadius = S.RADIUS_SM,
                        paddingLeft = 10, paddingRight = 10, paddingTop = 4, paddingBottom = 4,
                        onClick = function()
                            ActionClient.AuctionUnlist(listing.id, function(ok, msg)
                                ShowToast(msg or (ok and "已下架" or "下架失败"), ok and "success" or "error")
                                AuctionScene.RebuildUI()
                            end)
                        end,
                    },
                },
            })
        end
    end

    return UI.ScrollView {
        width = "100%", flex = 1,
        children = children,
    }
end

-- ============================================================================
-- 上架物品弹窗
-- ============================================================================
function AuctionScene.ShowListItemModal()
    local p = PlayerData.GetPlayer()
    if not p or not p.bag then return end

    local sellableItems = {}
    for i, item in ipairs(p.bag) do
        if item and item.name then
            table.insert(sellableItems, { index = i, item = item })
        end
    end

    if #sellableItems == 0 then
        ShowToast("背包中没有可上架的物品", "warning")
        return
    end

    local selectedBagIdx = nil
    local priceInput = AuctionData.MIN_PRICE
    local modal = nil

    local function BuildModalContent()
        local itemCards = {}
        for _, entry in ipairs(sellableItems) do
            local isSelected = (selectedBagIdx == entry.index)
            local qColor = QualityColor(entry.item.quality or "white")
            table.insert(itemCards, UI.Button {
                width = "100%",
                flexDirection = "row", alignItems = "center",
                backgroundColor = isSelected and {80, 60, 30, 240} or {50, 38, 25, 180},
                borderWidth = isSelected and 2 or 0,
                borderColor = C.GOLD_ACCENT,
                borderRadius = S.RADIUS_SM,
                padding = S.PAD_XS,
                marginBottom = 2,
                onClick = function()
                    selectedBagIdx = entry.index
                    if modal then
                        modal:Close()
                        AuctionScene.ShowListItemModal()
                    end
                end,
                children = {
                    UI.Panel { width = 4, height = 20, backgroundColor = qColor, borderRadius = 2, marginRight = 6 },
                    UI.Label {
                        text = entry.item.name .. (entry.item.count and entry.item.count > 1 and (" x" .. entry.item.count) or ""),
                        fontSize = S.FONT_SMALL, fontColor = qColor, flex = 1,
                    },
                },
            })
        end

        return UI.Panel {
            width = "100%",
            children = {
                UI.Label { text = "选择上架物品", fontSize = S.FONT_SUBTITLE, fontColor = C.TEXT_GOLD, marginBottom = S.PAD_SM },
                UI.ScrollView {
                    width = "100%", height = 200,
                    children = itemCards,
                },
                UI.Divider { color = C.DIVIDER, marginTop = S.PAD_SM, marginBottom = S.PAD_SM },
                UI.Label { text = "最低定价: " .. AuctionData.MIN_PRICE .. " 银元宝", fontSize = S.FONT_TINY, fontColor = C.TEXT_HINT, marginBottom = S.PAD_XS },
                -- 快速定价按钮
                UI.Panel {
                    width = "100%", flexDirection = "row", flexWrap = "wrap",
                    marginBottom = S.PAD_SM,
                    children = {
                        UI.Button { text = "1000", fontSize = S.FONT_SMALL, marginRight = 4, marginBottom = 4,
                            paddingLeft = 8, paddingRight = 8, paddingTop = 4, paddingBottom = 4,
                            backgroundColor = priceInput == 1000 and C.GOLD_PRIMARY or C.PANEL_HEADER,
                            fontColor = C.TEXT_WHITE, borderRadius = S.RADIUS_SM,
                            onClick = function() priceInput = 1000; if modal then modal:Close(); AuctionScene.ShowListItemModal() end end },
                        UI.Button { text = "5000", fontSize = S.FONT_SMALL, marginRight = 4, marginBottom = 4,
                            paddingLeft = 8, paddingRight = 8, paddingTop = 4, paddingBottom = 4,
                            backgroundColor = priceInput == 5000 and C.GOLD_PRIMARY or C.PANEL_HEADER,
                            fontColor = C.TEXT_WHITE, borderRadius = S.RADIUS_SM,
                            onClick = function() priceInput = 5000; if modal then modal:Close(); AuctionScene.ShowListItemModal() end end },
                        UI.Button { text = "10000", fontSize = S.FONT_SMALL, marginRight = 4, marginBottom = 4,
                            paddingLeft = 8, paddingRight = 8, paddingTop = 4, paddingBottom = 4,
                            backgroundColor = priceInput == 10000 and C.GOLD_PRIMARY or C.PANEL_HEADER,
                            fontColor = C.TEXT_WHITE, borderRadius = S.RADIUS_SM,
                            onClick = function() priceInput = 10000; if modal then modal:Close(); AuctionScene.ShowListItemModal() end end },
                        UI.Button { text = "50000", fontSize = S.FONT_SMALL, marginRight = 4, marginBottom = 4,
                            paddingLeft = 8, paddingRight = 8, paddingTop = 4, paddingBottom = 4,
                            backgroundColor = priceInput == 50000 and C.GOLD_PRIMARY or C.PANEL_HEADER,
                            fontColor = C.TEXT_WHITE, borderRadius = S.RADIUS_SM,
                            onClick = function() priceInput = 50000; if modal then modal:Close(); AuctionScene.ShowListItemModal() end end },
                    },
                },
                -- 上架按钮
                UI.Button {
                    text = selectedBagIdx and ("确认上架 - " .. FormatPrice(priceInput) .. " 银元宝") or "请先选择物品",
                    width = "100%", height = S.BTN_HEIGHT,
                    backgroundColor = selectedBagIdx and C.GOLD_PRIMARY or C.BTN_DISABLED,
                    fontColor = C.TEXT_WHITE,
                    fontSize = S.FONT_BODY,
                    borderRadius = S.RADIUS_MD,
                    disabled = not selectedBagIdx,
                    onClick = function()
                        if not selectedBagIdx then return end
                        ActionClient.AuctionListItem(selectedBagIdx, priceInput, function(ok, msg)
                            ShowToast(msg or (ok and "上架成功" or "上架失败"), ok and "success" or "error")
                            if ok and modal then
                                modal:Close()
                                AuctionScene.RebuildUI()
                            end
                        end)
                    end,
                },
            },
        }
    end

    modal = UI.Modal {
        width = "90%",
        backgroundColor = C.PANEL_BG,
        borderRadius = S.RADIUS_LG,
        borderWidth = 2,
        borderColor = C.GOLD_DARK,
    }
    modal:AddContent(BuildModalContent())
    modal:Open()
end

-- ============================================================================
-- 主标签栏
-- ============================================================================
local function CreateTabBar()
    local tabs = {}
    for _, t in ipairs(TabList) do
        local isActive = (currentTab_ == t.key)
        table.insert(tabs, UI.Button {
            text = t.label,
            flex = 1,
            height = 36,
            fontSize = S.FONT_BODY,
            fontWeight = isActive and "bold" or "normal",
            fontColor = isActive and C.TEXT_GOLD or C.TEXT_HINT,
            backgroundColor = isActive and C.PANEL_HEADER or C.TRANSPARENT,
            borderRadius = 0,
            onClick = function()
                currentTab_ = t.key
                currentCategory_ = "all"
                currentPage_ = 1
                selectedListing_ = nil
                AuctionScene.RebuildUI()
            end,
        })
    end
    return UI.Panel {
        width = "100%", height = 36,
        flexDirection = "row",
        backgroundColor = {45, 32, 20, 240},
        children = tabs,
    }
end

-- ============================================================================
-- RebuildUI
-- ============================================================================
function AuctionScene.RebuildUI()
    if not root_ then return end
    root_:RemoveAllChildren()

    local p = PlayerData.GetPlayer()

    -- 余额栏
    local bal = p and p.money or { gold = 0, silver = 0, copper = 0 }
    local balanceBar = UI.Panel {
        width = "100%", flexDirection = "row", justifyContent = "flex-end",
        paddingRight = S.PAD_MD, paddingTop = 4, paddingBottom = 4,
        backgroundColor = {40, 28, 18, 200},
        children = {
            AssetHelper.CreateCurrencyLabel("gold",   bal.gold or 0,   { fontSize = S.FONT_SMALL, iconSize = 14 }),
            UI.Panel { width = S.PAD_MD },
            AssetHelper.CreateCurrencyLabel("silver", bal.silver or 0, { fontSize = S.FONT_SMALL, iconSize = 14 }),
        },
    }

    -- 内容
    local content
    if currentTab_ == "hall" then
        content = BuildHallTab()
    else
        content = BuildMineTab()
    end

    local layout = UI.Panel {
        width = "100%", flex = 1,
        children = {
            AssetHelper.CreateHeaderBar("拍卖行", function()
                local GameState = require "Core.GameState"
                GameState.ChangeState("MAIN_SCENE")
            end),
            balanceBar,
            CreateTabBar(),
            content,
        },
    }

    root_:AddChild(layout)
end

-- ============================================================================
-- 场景入口
-- ============================================================================
function AuctionScene.OnEnter()
    currentTab_ = "hall"
    currentCategory_ = "all"
    currentPage_ = 1
    selectedListing_ = nil

    root_ = UI.SafeAreaView {
        width = "100%", height = "100%",
        backgroundColor = {30, 22, 15, 255},
    }
    UI.SetRoot(root_)
    AuctionScene.RebuildUI()
    print("[AuctionScene] OnEnter")
end

function AuctionScene.OnExit()
    if root_ then root_:RemoveAllChildren() end
    root_ = nil
    print("[AuctionScene] OnExit")
end

function AuctionScene.OnUpdate(dt)
end

return AuctionScene

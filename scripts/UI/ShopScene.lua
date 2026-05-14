-- ============================================================================
-- ShopScene.lua - 问道端游风 NPC 商店（竖屏适配）
-- 对接 ShopManager：多分类、商品/价格/折扣/限购、三货币、购买确认
-- ============================================================================

local UI = require("urhox-libs/UI")
local GameState = require "Core.GameState"
local ShopData = require "Config.ShopData"
local ShopManager = require "Systems.ShopManager"
local PlayerData = require "Core.PlayerData"

local SC = ShopData.ShopCategory

---@class ShopScene
local ShopScene = {}

local root_ = nil
local currentTab_ = SC.GENERAL
local selectedItem_ = nil
local buyQty_ = 1
local buyModal_ = nil

-- ==============================
-- 仙侠古卷配色（完整变量命名）
-- ==============================
local PANEL_BG        = {228, 215, 188, 255}
local PANEL_BORDER    = {135, 95, 48, 255}
local TITLE_BG        = {118, 78, 35, 255}
local TITLE_BORDER    = {90, 58, 25, 255}
local TITLE_TEXT      = {255, 245, 218, 255}
local CONTENT_BG      = {238, 228, 208, 255}
local CONTENT_BORDER  = {195, 172, 130, 255}
local TEXT_DARK       = {42, 28, 15, 255}
local TEXT_BROWN      = {88, 58, 32, 255}
local TEXT_LIGHT      = {255, 248, 228, 255}
local TEXT_GOLD       = {215, 185, 110, 255}
local TEXT_MUTED      = {128, 106, 78, 255}
local TAB_ACTIVE_BG   = {215, 195, 155, 255}
local TAB_ACTIVE_BORDER = {165, 130, 70, 255}
local TAB_INACTIVE_BG = {178, 155, 115, 255}
local TAB_INACTIVE_BORDER = {148, 125, 85, 255}
local TAB_TEXT_ACTIVE = {55, 32, 12, 255}
local TAB_TEXT_INACT  = {85, 65, 40, 255}
local BTN_GOLD_BG     = {215, 170, 55, 255}
local BTN_GOLD_BORDER = {185, 142, 35, 255}
local BTN_BROWN_BG    = {135, 92, 50, 255}
local BTN_BROWN_BORDER= {105, 68, 32, 255}
local BTN_TEXT        = {65, 38, 10, 255}
local CARD_BG         = {215, 195, 165, 230}
local CARD_BORDER     = {170, 145, 105, 180}
local CARD_SEL_BG     = {235, 210, 150, 255}
local CARD_SEL_BORDER = {195, 160, 80, 255}
local ITEM_BG         = {155, 125, 82, 255}
local ITEM_BORDER     = {125, 95, 55, 255}
local DETAIL_BG       = {225, 210, 185, 240}
local DETAIL_BORDER   = {180, 155, 115, 160}
local CLOSE_BG        = {180, 50, 35, 240}
local RED_TEXT        = {190, 60, 38, 255}
local GREEN_ONLINE    = {60, 180, 60, 255}
local GRAY_OFFLINE    = {140, 125, 100, 255}
local DIVIDER_GOLD    = {215, 170, 55, 255}
local LOCK_BG         = {175, 160, 135, 255}
local LOCK_BORDER     = {155, 140, 115, 255}
local BAR_BG          = {222, 205, 172, 255}

local FONT_TITLE     = 19
local FONT_SUBTITLE  = 15
local FONT_SECTION   = 14
local FONT_BODY      = 13
local FONT_BTN       = 14
local FONT_SMALL     = 11
local FONT_TINY      = 10
local FONT_ICON_TXT  = 20
local FONT_TAB       = 15

local Tabs = {
    { key=SC.GENERAL, name="杂货", chars={"杂","货"} },
    { key=SC.EQUIP, name="装备", chars={"装","备"} },
    { key=SC.PILL, name="丹药", chars={"丹","药"} },
    { key=SC.PREMIUM, name="仙品", chars={"仙","品"} },
}

local CurrencyOrder = { "gold", "silver", "copper" }
local CurrencyColors = ShopData.CurrencyColor or {
    gold={220,170,40,255}, silver={180,200,220,255}, copper={180,140,60,255}
}

local function ShowToast(msg, variant)
    if UI.Toast and UI.Toast.Show then UI.Toast.Show(msg, { variant = variant or "info" })
    elseif UI.ShowToast then UI.ShowToast(msg, variant or "info")
    else print("[ShopScene] " .. tostring(msg)) end
end

local function DestroyRoot()
    if root_ and root_.Destroy then root_:Destroy() end
    root_ = nil
end

local function MoneyName(ct) return (ShopData.CurrencyName and ShopData.CurrencyName[ct]) or ct end
local function Num(n)
    n = tonumber(n) or 0
    if n >= 100000000 then return string.format("%.1f亿", n / 100000000) end
    if n >= 10000 then return string.format("%.1f万", n / 10000) end
    return tostring(math.floor(n))
end
local function Discount(item) return ShopManager.GetDiscount(item) end
local function FinalPrice(item, qty) return math.max(1, math.floor((item.price or 0) * Discount(item) * (qty or 1))) end
local function LimitText(item)
    local remain = ShopManager.GetRemainingBuyCount(item.id)
    if item.dailyLimit then return "今日 " .. remain .. "/" .. item.dailyLimit, remain end
    if item.buyLimit then return "限购 " .. remain .. "/" .. item.buyLimit, remain end
    return "不限购", remain
end
local function CanBuyQty(item, qty)
    local ok, msg = ShopManager.CanBuy(item.id, qty or 1)
    local _, remain = LimitText(item)
    if remain <= 0 then return false, "已达到购买上限" end
    return ok, msg
end

local function IconFor(item)
    if item.icon then return UI.Panel { width=42, height=42, backgroundImage=item.icon, backgroundFit="contain" } end
    local txt = item.slot and "装" or ((item.effect and item.effect.type == "currency") and "财" or "物")
    return UI.Label { text=txt, fontSize=FONT_ICON_TXT, fontColor=TITLE_TEXT, fontWeight="bold" }
end

local function Button(label, bg, bd, cb, color)
    return UI.Panel {
        flex=1, height=40, minHeight=38,
        justifyContent="center", alignItems="center",
        backgroundColor=bg, borderRadius=7,
        borderWidth=1.5, borderColor=bd, onClick=cb,
        children={ UI.Label { text=label, fontSize=FONT_BTN, fontColor=color or TEXT_LIGHT, fontWeight="bold" } }
    }
end

local function CreateTitleBar()
    return UI.Panel { width="100%", height=48, flexDirection="row", justifyContent="center", alignItems="center",
        backgroundColor=TITLE_BG, borderBottomWidth=2, borderColor=TITLE_BORDER,
        children={
            UI.Panel { position="absolute", left=8, top=6, width=36, height=36, borderRadius=18, backgroundColor=TAB_INACTIVE_BG,
                borderWidth=1.5, borderColor=TAB_INACTIVE_BORDER, justifyContent="center", alignItems="center",
                onClick=function() if GameState then GameState.ChangeState("MAIN_SCENE") end end,
                children={ UI.Label { text="←", fontSize=18, fontColor=TAB_TEXT_ACTIVE, fontWeight="bold" } } },
            UI.Label { text="商 城", fontSize=FONT_TITLE, fontColor=TITLE_TEXT, fontWeight="bold" },
        } }
end

local function CreateCurrencyBar()
    local bal = ShopManager.GetAllBalance()
    local nodes = {}
    for _, ct in ipairs(CurrencyOrder) do
        table.insert(nodes, UI.Panel { flex=1, flexDirection="row", justifyContent="center", alignItems="center", gap=4,
            children={
                UI.Panel { width=12, minWidth=12, aspectRatio=1, borderRadius=6, backgroundColor=CurrencyColors[ct] or BTN_GOLD_BG },
                UI.Label { text=MoneyName(ct) .. ":" .. Num(bal[ct] or 0), fontSize=FONT_SMALL, fontColor=TEXT_BROWN, maxLines=1 },
            } })
    end
    return UI.Panel { width="100%", height=36, marginBottom=8, paddingHorizontal=10, flexDirection="row", alignItems="center",
        backgroundColor=DETAIL_BG, borderRadius=7, borderWidth=1, borderColor=CONTENT_BORDER, children=nodes }
end

local function CreateTabs()
    local nodes = {}
    for _, t in ipairs(Tabs) do
        local active = currentTab_ == t.key
        local chars = {}
        for _, ch in ipairs(t.chars) do
            table.insert(chars, UI.Label { text=ch, fontSize=FONT_TAB, fontColor=active and TAB_TEXT_ACTIVE or TAB_TEXT_INACT, fontWeight="bold", textAlign="center" })
        end
        table.insert(nodes, UI.Panel { width=48, height=78, minWidth=48, justifyContent="center", alignItems="center", gap=3, paddingVertical=10,
            backgroundColor=active and TAB_ACTIVE_BG or TAB_INACTIVE_BG, borderTopLeftRadius=8, borderBottomLeftRadius=8,
            borderWidth=1.5, borderColor=active and TAB_ACTIVE_BORDER or TAB_INACTIVE_BORDER,
            onClick=function() currentTab_=t.key; selectedItem_=nil; buyQty_=1; ShopScene.RebuildUI() end,
            children=chars })
    end
    return UI.Panel { width=52, paddingTop=10, gap=10, alignItems="flex-end", children=nodes }
end

local function CreateItemCard(item)
    local selected = selectedItem_ and selectedItem_.id == item.id
    local p = PlayerData.GetPlayer()
    local locked = item.requireLevel and p and (p.level or 1) < item.requireLevel
    local limit, remain = LimitText(item)
    local sold = remain <= 0
    local ok, reason = CanBuyQty(item, 1)
    local disc = Discount(item)
    return UI.Panel { width="100%", minHeight=82, marginBottom=8, padding=10, flexDirection="row", alignItems="center", gap=10,
        backgroundColor=selected and CARD_SEL_BG or (sold and {195,180,155,180} or CARD_BG),
        borderRadius=8, borderWidth=selected and 2 or 1.5, borderColor=selected and CARD_SEL_BORDER or CARD_BORDER,
        opacity=(locked or sold) and 0.65 or 1,
        onClick=function() selectedItem_=item; buyQty_=1; ShopScene.RebuildUI() end,
        children={
            UI.Panel { width=64, height=64, minWidth=64, borderRadius=8, borderWidth=2, borderColor=ITEM_BORDER,
                backgroundColor=ITEM_BG, justifyContent="center", alignItems="center", children={ IconFor(item) } },
            UI.Panel { flex=1, flexShrink=1, gap=4, children={
                UI.Label { text=item.name or item.id, fontSize=FONT_SECTION, fontColor=TEXT_DARK, fontWeight="bold", maxLines=1 },
                UI.Label { text=(item.desc or ""), fontSize=FONT_SMALL, fontColor=TEXT_MUTED, maxLines=2 },
                UI.Panel { flexDirection="row", justifyContent="space-between", gap=8, children={
                    UI.Label { text=MoneyName(item.currency or "copper") .. " " .. Num(FinalPrice(item, 1)), fontSize=FONT_BODY, fontColor=RED_TEXT, fontWeight="bold" },
                    UI.Label { text=limit, fontSize=FONT_SMALL, fontColor=sold and RED_TEXT or TEXT_BROWN },
                } },
                disc < 1 and UI.Label { text="折扣 " .. math.floor(disc * 100) .. "%", fontSize=FONT_SMALL, fontColor=CLOSE_BG } or nil,
                (not ok) and UI.Label { text=reason, fontSize=FONT_SMALL, fontColor=RED_TEXT, maxLines=1 } or nil,
            } },
            UI.Panel { width=58, height=40, minHeight=38, justifyContent="center", alignItems="center", backgroundColor=(ok and not sold) and BTN_GOLD_BG or LOCK_BG,
                borderRadius=7, borderWidth=1.5, borderColor=(ok and not sold) and BTN_GOLD_BORDER or LOCK_BORDER,
                onClick=function()
                    if locked then ShowToast("需要Lv." .. tostring(item.requireLevel), "warning"); return end
                    if sold then ShowToast("已售罄", "warning"); return end
                    selectedItem_=item; buyQty_=1; ShopScene.ShowBuyConfirm(item)
                end,
                children={ UI.Label { text=sold and "售罄" or "购买", fontSize=FONT_BTN, fontColor=(ok and not sold) and BTN_TEXT or TEXT_MUTED, fontWeight="bold" } } },
        } }
end

local function CreateItemList()
    local cards = {}
    for _, item in ipairs(ShopManager.GetShopItems(currentTab_) or {}) do table.insert(cards, CreateItemCard(item)) end
    if #cards == 0 then cards = { UI.Panel { width="100%", padding=36, alignItems="center", children={ UI.Label { text="暂无商品", fontSize=FONT_BODY, fontColor=TEXT_BROWN } } } } end
    return UI.ScrollView { flex=1, flexBasis=0, width="100%", scrollDirection="vertical", children={ UI.Panel { width="100%", paddingBottom=10, children=cards } } }
end

local function DetailPanel()
    local item = selectedItem_
    if not item then
        local list = ShopManager.GetShopItems(currentTab_) or {}
        item = list[1]; selectedItem_ = item
    end
    if not item then return UI.Panel { width="100%", minHeight=112, padding=14, justifyContent="center", alignItems="center", children={ UI.Label { text="请选择商品", fontSize=FONT_BODY, fontColor=TEXT_BROWN } } } end
    local limit = LimitText(item)
    local can, reason = CanBuyQty(item, buyQty_)
    return UI.Panel { width="100%", padding=12, backgroundColor=BAR_BG, borderTopWidth=1.5, borderColor=CONTENT_BORDER, gap=8,
        children={
            UI.Panel { flexDirection="row", justifyContent="space-between", gap=10, children={
                UI.Label { text=item.name, fontSize=FONT_SECTION, fontColor=TEXT_DARK, fontWeight="bold", maxLines=1 },
                UI.Label { text=MoneyName(item.currency or "copper") .. " " .. Num(FinalPrice(item, buyQty_)), fontSize=FONT_BODY, fontColor=RED_TEXT, fontWeight="bold" },
            } },
            UI.Label { text=(item.desc or "") .. "  ·  " .. limit, fontSize=FONT_SMALL, fontColor=TEXT_BROWN, maxLines=2 },
            (item.requireLevel and UI.Label { text="需求等级 Lv." .. item.requireLevel, fontSize=FONT_SMALL, fontColor=TEXT_MUTED } or nil),
            UI.Panel { flexDirection="row", alignItems="center", gap=8, children={
                Button("-", BTN_BROWN_BG, BTN_BROWN_BORDER, function() buyQty_=math.max(1,buyQty_-1); ShopScene.RebuildUI() end),
                UI.Panel { flex=1.2, height=40, minHeight=38, justifyContent="center", alignItems="center", backgroundColor=CONTENT_BG, borderRadius=7, borderWidth=1, borderColor=CONTENT_BORDER,
                    children={ UI.Label { text="数量 " .. buyQty_, fontSize=FONT_BTN, fontColor=TEXT_DARK, fontWeight="bold" } } },
                Button("+", BTN_BROWN_BG, BTN_BROWN_BORDER, function() buyQty_=buyQty_+1; ShopScene.RebuildUI() end),
                Button(can and "购买" or "不可买", can and BTN_GOLD_BG or LOCK_BG, can and BTN_GOLD_BORDER or LOCK_BORDER, function()
                    if not can then ShowToast(reason or "无法购买", "warning"); return end
                    ShopScene.ShowBuyConfirm(item)
                end, can and BTN_TEXT or TEXT_MUTED),
            } },
        } }
end

function ShopScene.ShowBuyConfirm(item)
    if buyModal_ then buyModal_:Close(); buyModal_=nil end
    local qty = buyQty_ or 1
    local can, reason = CanBuyQty(item, qty)
    buyModal_ = UI.Modal { backgroundColor={20,15,10,200}, onClick=function() if buyModal_ then buyModal_:Close(); buyModal_=nil end end }
    buyModal_:AddContent(UI.Panel { width=320, padding=14, backgroundColor=PANEL_BG, borderRadius=12, borderWidth=2.5, borderColor=PANEL_BORDER, gap=10,
        children={
            UI.Label { text="购买确认", fontSize=FONT_TITLE, fontColor=TEXT_DARK, fontWeight="bold", textAlign="center" },
            UI.Label { text=item.name .. "  x" .. qty, fontSize=FONT_SUBTITLE, fontColor=TEXT_DARK, fontWeight="bold", textAlign="center" },
            UI.Label { text="合计: " .. MoneyName(item.currency or "copper") .. " " .. Num(FinalPrice(item, qty)), fontSize=FONT_BODY, fontColor=RED_TEXT, textAlign="center" },
            (not can) and UI.Label { text=reason or "无法购买", fontSize=FONT_SMALL, fontColor=RED_TEXT, textAlign="center" } or nil,
            UI.Panel { flexDirection="row", gap=8, children={
                Button("确认", can and BTN_GOLD_BG or LOCK_BG, can and BTN_GOLD_BORDER or LOCK_BORDER, function()
                    if not can then ShowToast(reason or "无法购买", "warning"); return end
                    local ok, msg = ShopManager.BuyItem(item.id, qty)
                    ShowToast(msg or (ok and "购买成功" or "购买失败"), ok and "success" or "error")
                    if buyModal_ then buyModal_:Close(); buyModal_=nil end
                    if ok then buyQty_=1; ShopScene.RebuildUI() end
                end, can and BTN_TEXT or TEXT_MUTED),
                Button("取消", BTN_BROWN_BG, BTN_BROWN_BORDER, function() if buyModal_ then buyModal_:Close(); buyModal_=nil end end),
            } },
        } })
    buyModal_:Open()
end

local function BottomBar()
    return UI.Panel { width="100%", flexDirection="row", gap=8, padding=12, backgroundColor=BAR_BG, borderTopWidth=1.5, borderColor=CONTENT_BORDER,
        children={
            Button("背包", BTN_BROWN_BG, BTN_BROWN_BORDER, function() if GameState then GameState.ChangeState("BAG") end end),
            Button("充值", BTN_GOLD_BG, BTN_GOLD_BORDER, function() ShowToast("充值功能开发中", "info") end, BTN_TEXT),
            Button("返回", BTN_BROWN_BG, BTN_BROWN_BORDER, function() if GameState then GameState.ChangeState("MAIN_SCENE") end end),
        } }
end

function ShopScene.OnEnter()
    currentTab_ = SC.GENERAL; selectedItem_ = nil; buyQty_ = 1
    local p = PlayerData.GetPlayer()
    if p then ShopManager.EnsureShopData(p); ShopManager.CheckDailyReset(p) end
    ShopScene.RebuildUI()
end

function ShopScene.RebuildUI()
    DestroyRoot()
    root_ = UI.Panel { width="100%", height="100%", backgroundColor=PANEL_BG,
        children={ UI.SafeAreaView { width="100%", height="100%", flexDirection="column", children={
            CreateTitleBar(),
            UI.Panel { flex=1, flexBasis=0, width="100%", flexDirection="row", children={
                CreateTabs(),
                UI.Panel { flex=1, marginHorizontal=8, marginVertical=8, borderRadius=8, borderWidth=1.5, borderColor=CONTENT_BORDER, backgroundColor=CONTENT_BG, overflow="hidden",
                    children={ UI.Panel { flex=1, flexBasis=0, width="100%", padding=12, children={ CreateCurrencyBar(), CreateItemList() } }, DetailPanel(), BottomBar() } },
            } },
        } } } }
    UI.SetRoot(root_, true)
end

function ShopScene.OnExit()
    if buyModal_ then buyModal_:Close(); buyModal_=nil end
    DestroyRoot()
end
function ShopScene.OnUpdate(dt) end

return ShopScene

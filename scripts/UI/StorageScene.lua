-- ============================================================================
-- StorageScene.lua - 钱大富仓库（竖屏适配 + 问道端游UI）
-- 对接 StorageManager：存入/取出/堆叠/装备物品保存
-- ============================================================================

local UI = require("urhox-libs/UI")
local GameState = require "Core.GameState"
local PlayerData = require "Core.PlayerData"
local StorageManager = require "Systems.StorageManager"
local InventoryManager = require "Systems.InventoryManager"
local ActionClient = require "network.ActionClient"

local StorageScene = {}
local root_ = nil
local selectedStorageIdx_ = nil
local selectedBagIdx_ = nil
local activePane_ = "storage"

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
local RED_TEXT        = {190, 60, 38, 255}
local GRAY_OFFLINE    = {140, 125, 100, 255}
local LOCK_BG         = {175, 160, 135, 255}
local BAR_BG          = {222, 205, 172, 255}
local EMPTY_SLOT_BG   = {200, 185, 165, 135}
local EMPTY_BORDER    = {180, 165, 145, 130}

local FONT_TITLE     = 19
local FONT_SUBTITLE  = 15
local FONT_SECTION   = 14
local FONT_BODY      = 13
local FONT_BTN       = 14
local FONT_SMALL     = 11
local FONT_TINY      = 10
local FONT_ICON_TXT  = 20

local function Toast(m,v)
    if UI.Toast and UI.Toast.Show then UI.Toast.Show(m, { variant = v or "info" })
    elseif UI.ShowToast then UI.ShowToast(m,v or "info")
    else print("[StorageScene] "..tostring(m)) end
end
local function DestroyRoot() if root_ and root_.Destroy then root_:Destroy() end; root_=nil end
local function CountOf(slot) return (slot and (slot.qty or slot.count)) or 1 end
local function ItemOfBagSlot(slot) return slot and InventoryManager.GetSlotItem(slot) or nil end
local function ItemName(item) return (item and (item.name or item.id)) or "空" end
local function TypeMark(item)
    if not item then return "" end
    if item.type == "equip" or item.slot then return "装" end
    if item.type == "material" then return "材" end
    if item.type == "consumable" then return "丹" end
    return "物"
end
local function Button(label, bg, bd, cb, color)
    return UI.Panel { flex=1, height=40, minHeight=38, justifyContent="center", alignItems="center", backgroundColor=bg, borderRadius=7, borderWidth=1.5, borderColor=bd, onClick=cb,
        children={ UI.Label { text=label, fontSize=FONT_BTN, fontColor=color or TEXT_LIGHT, fontWeight="bold" } } }
end

local function DoStore(idx, qty)
    local ok, msg = StorageManager.StoreItem(idx, qty or 1)
    Toast(msg or (ok and "存入成功" or "存入失败"), ok and "success" or "error")
    if ok then selectedBagIdx_=nil; StorageScene.RebuildUI() end
end
local function DoTake(idx, qty)
    local ok, msg = StorageManager.TakeOutItem(idx, qty or 1)
    Toast(msg or (ok and "取出成功" or "取出失败"), ok and "success" or "error")
    if ok then selectedStorageIdx_=nil; StorageScene.RebuildUI() end
end

local function TitleBar()
    return UI.Panel { width="100%", height=48, flexDirection="row", alignItems="center", justifyContent="center", backgroundColor=TITLE_BG, borderBottomWidth=2, borderColor=TITLE_BORDER,
        children={
            UI.Panel { position="absolute", left=8, top=6, width=36, height=36, borderRadius=18, backgroundColor=TAB_INACTIVE_BG, borderWidth=1.5, borderColor=TAB_INACTIVE_BORDER, justifyContent="center", alignItems="center", onClick=function() if GameState then GameState.ChangeState("MAIN_SCENE") end end, children={ UI.Label { text="←", fontSize=18, fontColor=TAB_TEXT_ACTIVE, fontWeight="bold" } } },
            UI.Label { text="钱大富仓库", fontSize=FONT_TITLE, fontColor=TITLE_TEXT, fontWeight="bold" },
        } }
end

local function StorageGrid(info)
    local nodes = {}
    for i = 1, info.maxSlots do
        local st = info.slots and info.slots[i]
        local item = st and st.item
        local selected = selectedStorageIdx_ == i
        table.insert(nodes, UI.Panel { width="25%", minWidth=64, height=70, marginBottom=8, padding=10, justifyContent="center", alignItems="center",
            backgroundColor=selected and CARD_SEL_BG or (item and CARD_BG or EMPTY_SLOT_BG), borderRadius=7, borderWidth=selected and 2 or 1.5, borderColor=selected and CARD_SEL_BORDER or (item and CARD_BORDER or EMPTY_BORDER),
            onClick=function() if item then selectedStorageIdx_=i; selectedBagIdx_=nil; activePane_="storage"; StorageScene.RebuildUI() end end,
            children={
                UI.Label { text=TypeMark(item), fontSize=FONT_ICON_TXT, fontColor=item and TEXT_DARK or TEXT_MUTED, fontWeight="bold" },
                UI.Label { text=item and ItemName(item) or "", fontSize=FONT_TINY, fontColor=TEXT_BROWN, textAlign="center", maxLines=1 },
                item and CountOf(st) > 1 and UI.Label { text="x"..CountOf(st), fontSize=FONT_TINY, fontColor=RED_TEXT } or nil,
            } })
    end
    return UI.ScrollView { flex=1, flexBasis=0, width="100%", scrollDirection="vertical", children={ UI.Panel { width="100%", padding=10, flexDirection="row", flexWrap="wrap", children=nodes } } }
end

local function BagList(p)
    local nodes = {}
    for i, slot in ipairs(p.bag or {}) do
        local item = ItemOfBagSlot(slot)
        if item then
            local selected = selectedBagIdx_ == i
            table.insert(nodes, UI.Panel { width="100%", minHeight=54, padding=10, marginBottom=8, flexDirection="row", alignItems="center", gap=10,
                backgroundColor=selected and CARD_SEL_BG or CARD_BG, borderRadius=7, borderWidth=selected and 2 or 1.5, borderColor=selected and CARD_SEL_BORDER or CARD_BORDER,
                onClick=function() selectedBagIdx_=i; selectedStorageIdx_=nil; activePane_="bag"; StorageScene.RebuildUI() end,
                children={
                    UI.Panel { width=44, height=44, minWidth=44, borderRadius=6, backgroundColor=ITEM_BG, borderWidth=1.5, borderColor=ITEM_BORDER, justifyContent="center", alignItems="center", children={ UI.Label { text=TypeMark(item), fontSize=FONT_SUBTITLE, fontColor=TITLE_TEXT, fontWeight="bold" } } },
                    UI.Panel { flex=1, gap=3, children={ UI.Label { text=ItemName(item), fontSize=FONT_BODY, fontColor=TEXT_DARK, fontWeight="bold", maxLines=1 }, UI.Label { text="数量 x"..CountOf(slot)..(item.slot and ("  部位:"..item.slot) or ""), fontSize=FONT_SMALL, fontColor=TEXT_BROWN, maxLines=1 } } },
                    UI.Panel { width=58, height=38, minHeight=38, justifyContent="center", alignItems="center", backgroundColor=BTN_GOLD_BG, borderRadius=7, borderWidth=1.5, borderColor=BTN_GOLD_BORDER, onClick=function() DoStore(i, 1) end, children={ UI.Label { text="存入", fontSize=FONT_BTN, fontColor=BTN_TEXT, fontWeight="bold" } } },
                } })
        end
    end
    if #nodes == 0 then nodes = { UI.Panel { width="100%", padding=24, alignItems="center", children={ UI.Label { text="背包空空如也", fontSize=FONT_BODY, fontColor=TEXT_MUTED } } } } end
    return UI.ScrollView { flex=1, flexBasis=0, width="100%", scrollDirection="vertical", children={ UI.Panel { width="100%", padding=10, children=nodes } } }
end

local function ActionPanel(info, p)
    local txt, sub = "请选择仓库或背包格子", "存入/取出均调用 StorageManager，自动保留装备属性并堆叠同类道具"
    local actions = {}
    if activePane_ == "storage" and selectedStorageIdx_ and info.slots[selectedStorageIdx_] then
        local st = info.slots[selectedStorageIdx_]; local item = st.item
        txt = "仓库: " .. ItemName(item); sub = "数量 x" .. CountOf(st)
        actions = { Button("取出1", BTN_GOLD_BG, BTN_GOLD_BORDER, function() DoTake(selectedStorageIdx_, 1) end, BTN_TEXT), Button("全部取出", BTN_BROWN_BG, BTN_BROWN_BORDER, function() DoTake(selectedStorageIdx_, CountOf(st)) end) }
    elseif activePane_ == "bag" and selectedBagIdx_ and p.bag and p.bag[selectedBagIdx_] then
        local slot = p.bag[selectedBagIdx_]; local item = ItemOfBagSlot(slot)
        txt = "背包: " .. ItemName(item); sub = "数量 x" .. CountOf(slot)
        actions = { Button("存入1", BTN_GOLD_BG, BTN_GOLD_BORDER, function() DoStore(selectedBagIdx_, 1) end, BTN_TEXT), Button("全部存入", BTN_BROWN_BG, BTN_BROWN_BORDER, function() DoStore(selectedBagIdx_, CountOf(slot)) end) }
    else
        actions = { Button("扩容", BTN_GOLD_BG, BTN_GOLD_BORDER, function() local ok,msg=StorageManager.UpgradeStorage(); Toast(msg, ok and "success" or "error"); if ok then StorageScene.RebuildUI() end end, BTN_TEXT), Button("整理", BTN_BROWN_BG, BTN_BROWN_BORDER, function() ActionClient.StorageSort(function(ok,msg) Toast(msg or (ok and "整理完成" or "整理失败"), ok and "success" or "error"); if ok then StorageScene.RebuildUI() end end) end, BTN_TEXT), Button("返回", BTN_BROWN_BG, BTN_BROWN_BORDER, function() if GameState then GameState.ChangeState("MAIN_SCENE") end end) }
    end
    return UI.Panel { width="100%", padding=12, backgroundColor=BAR_BG, borderTopWidth=1.5, borderColor=CONTENT_BORDER, gap=8,
        children={ UI.Label { text=txt, fontSize=FONT_BODY, fontColor=TEXT_DARK, fontWeight="bold", maxLines=1 }, UI.Label { text=sub, fontSize=FONT_SMALL, fontColor=TEXT_BROWN, maxLines=2 }, UI.Panel { flexDirection="row", gap=8, children=actions } } }
end

function StorageScene.OnEnter() StorageScene.RebuildUI() end
function StorageScene.OnExit() DestroyRoot() end
function StorageScene.OnUpdate(dt) end
function StorageScene.RebuildUI()
    DestroyRoot()
    local p = PlayerData.GetPlayer() or { bag={} }
    local info = StorageManager.GetStorageInfo()
    root_ = UI.Panel { width="100%", height="100%", backgroundColor=PANEL_BG,
        children={ UI.SafeAreaView { width="100%", height="100%", flexDirection="column", children={
            TitleBar(),
            UI.Panel { width="100%", height=40, paddingHorizontal=12, flexDirection="row", justifyContent="space-between", alignItems="center", backgroundColor=CONTENT_BG, borderBottomWidth=1, borderColor=CONTENT_BORDER,
                children={ UI.Label { text="仓库 "..(info.used or 0).."/"..(info.maxSlots or 0), fontSize=FONT_BODY, fontColor=TEXT_BROWN, fontWeight="bold" }, UI.Label { text="背包 "..#(p.bag or {}).." 件", fontSize=FONT_BODY, fontColor=TEXT_BROWN } } },
            UI.Panel { flex=1, flexBasis=0, width="100%", padding=10, gap=10, children={
                UI.Panel { flex=1.08, flexBasis=0, width="100%", backgroundColor=CONTENT_BG, borderRadius=8, borderWidth=1.5, borderColor=CONTENT_BORDER, overflow="hidden", children={ UI.Panel { width="100%", padding=10, backgroundColor=TAB_ACTIVE_BG, children={ UI.Label { text="仓库格子（点击取出）", fontSize=FONT_SECTION, fontColor=TEXT_DARK, fontWeight="bold" } } }, StorageGrid(info) } },
                UI.Panel { flex=0.92, flexBasis=0, width="100%", backgroundColor=CONTENT_BG, borderRadius=8, borderWidth=1.5, borderColor=CONTENT_BORDER, overflow="hidden", children={ UI.Panel { width="100%", padding=10, backgroundColor=TAB_ACTIVE_BG, children={ UI.Label { text="背包物品（点击存入）", fontSize=FONT_SECTION, fontColor=TEXT_DARK, fontWeight="bold" } } }, BagList(p) } },
            } },
            ActionPanel(info, p),
        } } } }
    UI.SetRoot(root_, true)
end

return StorageScene

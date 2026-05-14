-- ============================================================================
-- GemScene.lua - 宝石镶嵌/合成/摘除（竖屏适配 + 问道端游UI）
-- 对接 GemManager：列表、镶嵌、3合1合成、摘除
-- ============================================================================
local UI = require("urhox-libs/UI")
local GameState = require "Core.GameState"
local PlayerData = require "Core.PlayerData"
local GemManager = require "Systems.GemManager"

local GemScene = {}
local root_ = nil
local selectedSlot_ = "weapon"
local selectedGemKey_ = nil
local view_ = "socket"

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
local RED_TEXT        = {190, 60, 38, 255}
local PURPLE_BG       = {165, 95, 185, 255}
local PURPLE_BORDER   = {130, 70, 150, 255}
local LOCK_BG         = {175, 160, 135, 255}
local LOCK_BORDER     = {155, 140, 115, 255}

local FONT_TITLE     = 19
local FONT_SUBTITLE  = 15
local FONT_SECTION   = 14
local FONT_BODY      = 13
local FONT_BTN       = 14
local FONT_SMALL     = 11
local FONT_TINY      = 10
local FONT_ICON_TXT  = 20

local GEM_ATK_COLOR  = {210, 75, 45, 255}
local GEM_DEF_COLOR  = {80, 135, 220, 255}
local GEM_HP_COLOR   = {70, 175, 95, 255}
local GEM_SPD_COLOR  = {230, 180, 60, 255}
local GEM_MATK_COLOR = {125, 90, 220, 255}
local GEM_CRIT_COLOR = {220, 80, 150, 255}
local GemColors = { gem_atk=GEM_ATK_COLOR, gem_def=GEM_DEF_COLOR, gem_hp=GEM_HP_COLOR, gem_spd=GEM_SPD_COLOR, gem_matk=GEM_MATK_COLOR, gem_crit=GEM_CRIT_COLOR }

local function Toast(m,v)
    if UI.Toast and UI.Toast.Show then UI.Toast.Show(m, { variant = v or "info" })
    elseif UI.ShowToast then UI.ShowToast(m,v or "info")
    else print("[GemScene] "..tostring(m)) end
end
local function DestroyRoot() if root_ and root_.Destroy then root_:Destroy() end; root_=nil end
local function GemName(id) local gt=GemManager.GetGemType(id); return gt and gt.name or id end
local function StatText(id, lv) local gt=GemManager.GetGemType(id); if not gt then return "" end; local val=gt.baseValue+(lv-1)*gt.grow; return gt.stat.." +"..(gt.percent and (val.."%") or tostring(val)) end
local function Button(label,bg,bd,cb,color) return UI.Panel { flex=1, height=40, minHeight=38, justifyContent="center", alignItems="center", backgroundColor=bg, borderRadius=7, borderWidth=1.5, borderColor=bd, onClick=cb, children={ UI.Label { text=label, fontSize=FONT_BTN, fontColor=color or TEXT_LIGHT, fontWeight="bold" } } } end
local function Act(ok,msg) Toast(msg, ok and "success" or "error"); if ok then GemScene.RebuildUI() end end

local function Header()
    return UI.Panel { width="100%", height=48, flexDirection="row", justifyContent="center", alignItems="center", backgroundColor=TITLE_BG, borderBottomWidth=2, borderColor=TITLE_BORDER, children={ UI.Panel { position="absolute", left=8, top=6, width=36, height=36, borderRadius=18, backgroundColor=TAB_INACTIVE_BG, borderWidth=1.5, borderColor=TAB_INACTIVE_BORDER, justifyContent="center", alignItems="center", onClick=function() if GameState then GameState.ChangeState("MAIN_SCENE") end end, children={ UI.Label { text="←", fontSize=18, fontColor=TAB_TEXT_ACTIVE, fontWeight="bold" } } }, UI.Label { text="宝石镶嵌", fontSize=FONT_TITLE, fontColor=TITLE_TEXT, fontWeight="bold" } } }
end
local function SwitchBar()
    return UI.Panel { width="100%", padding=10, flexDirection="row", gap=8, backgroundColor=CONTENT_BG, children={ Button("镶嵌", view_=="socket" and BTN_GOLD_BG or BTN_BROWN_BG, view_=="socket" and BTN_GOLD_BORDER or BTN_BROWN_BORDER, function() view_="socket"; GemScene.RebuildUI() end, view_=="socket" and BTN_TEXT or nil), Button("合成", view_=="merge" and BTN_GOLD_BG or BTN_BROWN_BG, view_=="merge" and BTN_GOLD_BORDER or BTN_BROWN_BORDER, function() view_="merge"; GemScene.RebuildUI() end, view_=="merge" and BTN_TEXT or nil) } }
end
local function SlotTabs(info)
    local nodes={}
    for _,slot in ipairs(GemManager.EquipSlots) do local active=slot==selectedSlot_; local count=#(info.equipped[slot] or {})
        table.insert(nodes, UI.Panel { width="25%", minWidth=64, height=54, marginBottom=8, padding=10, justifyContent="center", alignItems="center", backgroundColor=active and BTN_GOLD_BG or TAB_INACTIVE_BG, borderRadius=7, borderWidth=1.5, borderColor=active and BTN_GOLD_BORDER or TAB_INACTIVE_BORDER, onClick=function() selectedSlot_=slot; GemScene.RebuildUI() end, children={ UI.Label { text=GemManager.SlotNames[slot] or slot, fontSize=FONT_BODY, fontColor=active and BTN_TEXT or TAB_TEXT_INACT, fontWeight="bold", maxLines=1 }, UI.Label { text=count.."/3", fontSize=FONT_TINY, fontColor=active and BTN_TEXT or TEXT_BROWN } } })
    end
    return UI.Panel { width="100%", padding=10, flexDirection="row", flexWrap="wrap", children=nodes }
end
local function GemIcon(label, color)
    return UI.Panel { width=64, height=64, minWidth=64, borderRadius=32, backgroundColor=color, borderWidth=2, borderColor=ITEM_BORDER, justifyContent="center", alignItems="center", children={ UI.Label { text=label, fontSize=FONT_ICON_TXT, fontColor={255,255,255,255}, fontWeight="bold" } } }
end
local function EquippedList(info)
    local nodes={}
    for i,gem in ipairs(info.equipped[selectedSlot_] or {}) do local color=GemColors[gem.id] or BTN_GOLD_BG
        table.insert(nodes, UI.Panel { width="100%", minHeight=56, padding=10, marginBottom=8, flexDirection="row", alignItems="center", gap=10, backgroundColor=CARD_BG, borderRadius=8, borderWidth=1.5, borderColor=color, children={ GemIcon("宝", color), UI.Panel { flex=1, gap=3, children={ UI.Label { text=GemName(gem.id).." Lv."..gem.level, fontSize=FONT_BODY, fontColor=TEXT_DARK, fontWeight="bold" }, UI.Label { text=StatText(gem.id, gem.level), fontSize=FONT_SMALL, fontColor=TEXT_BROWN } } }, UI.Panel { width=58, height=38, minHeight=38, justifyContent="center", alignItems="center", backgroundColor=RED_TEXT, borderRadius=7, onClick=function() local p=PlayerData.GetPlayer(); local ok,msg=GemManager.UnEquipGem(p, selectedSlot_, i); Act(ok,msg) end, children={ UI.Label { text="摘除", fontSize=FONT_BTN, fontColor={255,255,255,255}, fontWeight="bold" } } } } })
    end
    if #nodes==0 then nodes={ UI.Panel { width="100%", padding=14, alignItems="center", children={ UI.Label { text="该部位未镶嵌宝石", fontSize=FONT_BODY, fontColor=TEXT_BROWN, textAlign="center" } } } } end
    return UI.Panel { width="100%", padding=10, children=nodes }
end
local function BagGemList(info)
    local nodes={}
    for key,gem in pairs(info.bag or {}) do if (gem.count or 0)>0 then local color=GemColors[gem.id] or BTN_GOLD_BG; local can,msg=GemManager.CanEquipGem(PlayerData.GetPlayer(), gem.id, gem.level, selectedSlot_)
        table.insert(nodes, UI.Panel { width="100%", minHeight=56, padding=10, marginBottom=8, flexDirection="row", alignItems="center", gap=10, backgroundColor=CARD_BG, borderRadius=8, borderWidth=1.5, borderColor=color, children={ GemIcon("宝", color), UI.Panel { flex=1, gap=3, children={ UI.Label { text=GemName(gem.id).." Lv."..gem.level.." x"..gem.count, fontSize=FONT_BODY, fontColor=TEXT_DARK, fontWeight="bold" }, UI.Label { text=can and StatText(gem.id, gem.level) or msg, fontSize=FONT_SMALL, fontColor=can and TEXT_BROWN or RED_TEXT, maxLines=2 } } }, UI.Panel { width=58, height=38, minHeight=38, justifyContent="center", alignItems="center", backgroundColor=can and BTN_GOLD_BG or LOCK_BG, borderRadius=7, borderWidth=1.5, borderColor=can and BTN_GOLD_BORDER or LOCK_BORDER, onClick=function() if not can then Toast(msg,"warning"); return end; local ok,m=GemManager.EquipGem(PlayerData.GetPlayer(), gem.id, gem.level, selectedSlot_); Act(ok,m) end, children={ UI.Label { text="镶嵌", fontSize=FONT_BTN, fontColor=can and BTN_TEXT or TEXT_MUTED, fontWeight="bold" } } } } })
    end end
    if #nodes==0 then nodes={ UI.Panel { width="100%", padding=14, alignItems="center", children={ UI.Label { text="背包中没有宝石", fontSize=FONT_BODY, fontColor=TEXT_BROWN, textAlign="center" } } } } end
    return UI.Panel { width="100%", padding=10, children=nodes }
end
local function MergeList(info)
    local nodes={}
    for key,gem in pairs(info.bag or {}) do if (gem.count or 0)>0 then local can,msg=GemManager.CanUpgradeGem(PlayerData.GetPlayer(), gem.id, gem.level); local color=GemColors[gem.id] or PURPLE_BG; local cost=GemManager.GemUpgradeCost[(gem.level or 1)+1] or {copper=0,silver=0}
        table.insert(nodes, UI.Panel { width="100%", minHeight=58, padding=10, marginBottom=8, backgroundColor=CARD_BG, borderRadius=8, borderWidth=1.5, borderColor=color, flexDirection="row", alignItems="center", gap=10, children={
            GemIcon("合", color),
            UI.Panel { flex=1, gap=3, children={
                UI.Label { text=GemName(gem.id).." Lv."..gem.level.." x"..gem.count, fontSize=FONT_BODY, fontColor=TEXT_DARK, fontWeight="bold" },
                UI.Label { text="3合1 → Lv."..((gem.level or 1)+1).."  铜"..cost.copper.." 银"..cost.silver, fontSize=FONT_SMALL, fontColor=TEXT_BROWN, maxLines=2 },
                (not can) and UI.Label { text=msg, fontSize=FONT_SMALL, fontColor=RED_TEXT } or nil
            } },
            UI.Panel { width=58, height=38, minHeight=38, justifyContent="center", alignItems="center", backgroundColor=can and PURPLE_BG or LOCK_BG, borderRadius=7, borderWidth=1.5, borderColor=can and PURPLE_BORDER or LOCK_BORDER, onClick=function() if not can then Toast(msg,"warning"); return end; local ok,m=GemManager.UpgradeGem(PlayerData.GetPlayer(), gem.id, gem.level); Act(ok,m) end, children={ UI.Label { text="合成", fontSize=FONT_BTN, fontColor=TEXT_LIGHT, fontWeight="bold" } } }
        } })
    end end
    if #nodes==0 then nodes={ UI.Panel { width="100%", padding=18, alignItems="center", children={ UI.Label { text="暂无可合成宝石", fontSize=FONT_BODY, fontColor=TEXT_BROWN, textAlign="center" } } } } end
    return UI.ScrollView { flex=1, flexBasis=0, width="100%", scrollDirection="vertical", children={ UI.Panel { width="100%", padding=10, children=nodes } } }
end

function GemScene.OnEnter() selectedSlot_="weapon"; view_="socket"; GemScene.RebuildUI() end
function GemScene.OnExit() DestroyRoot() end
function GemScene.OnUpdate(dt) end
function GemScene.RebuildUI()
    DestroyRoot(); local p=PlayerData.GetPlayer(); local info=GemManager.GetInfo(p)
    local content
    if view_=="merge" then
        content=MergeList(info)
    else
        content=UI.ScrollView { flex=1, flexBasis=0, width="100%", scrollDirection="vertical", children={ UI.Panel { width="100%", children={
            SlotTabs(info),
            UI.Panel { width="100%", padding=10, backgroundColor=DETAIL_BG, children={ UI.Label { text="-- "..(GemManager.SlotNames[selectedSlot_] or selectedSlot_).." 已镶嵌 --", fontSize=FONT_SECTION, fontColor=TEXT_DARK, fontWeight="bold", textAlign="center" } } },
            EquippedList(info),
            UI.Panel { width="100%", padding=10, backgroundColor=DETAIL_BG, children={ UI.Label { text="-- 背包宝石 --", fontSize=FONT_SECTION, fontColor=TEXT_DARK, fontWeight="bold", textAlign="center" } } },
            BagGemList(info)
        } } } }
    end
    root_=UI.Panel { width="100%", height="100%", backgroundColor=PANEL_BG, children={ UI.SafeAreaView { width="100%", height="100%", flexDirection="column", children={
        Header(),
        UI.Panel { width="100%", padding=10, backgroundColor=CONTENT_BG, borderBottomWidth=1, borderColor=CONTENT_BORDER, children={ UI.Label { text="宝石总等级 Lv."..(info.totalLevel or 0).."  开启等级 Lv."..GemManager.GEM_LEVEL_REQ, fontSize=FONT_BODY, fontColor=TEXT_BROWN, textAlign="center" } } },
        SwitchBar(),
        content
    } } } }
    UI.SetRoot(root_, true)
end
return GemScene

-- ============================================================================
-- SoulScene.lua - 五行神魂（竖屏适配 + 问道端游UI）
-- 对接 SoulManager：列表、合成/获得、升级、升星
-- ============================================================================
local UI = require("urhox-libs/UI")
local GameState = require "Core.GameState"
local PlayerData = require "Core.PlayerData"
local SoulManager = require "Systems.SoulManager"

local SoulScene = {}
local root_ = nil
local selectedSoulId_ = nil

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
local DETAIL_BG       = {225, 210, 185, 240}
local RED_TEXT        = {190, 60, 38, 255}
local PURPLE_BG       = {165, 95, 185, 255}
local PURPLE_BORDER   = {130, 70, 150, 255}
local LOCK_BG         = {175, 160, 135, 255}
local LOCK_BORDER     = {155, 140, 115, 255}
local STAR_GOLD       = {230, 180, 45, 255}

local ELEMENT_GOLD_COLOR  = {218, 165, 32, 255}
local ELEMENT_WOOD_COLOR  = {50, 170, 70, 255}
local ELEMENT_WATER_COLOR = {65, 105, 225, 255}
local ELEMENT_FIRE_COLOR  = {220, 70, 35, 255}
local ELEMENT_EARTH_COLOR = {150, 120, 65, 255}
local ElementColors = { GOLD=ELEMENT_GOLD_COLOR, WOOD=ELEMENT_WOOD_COLOR, WATER=ELEMENT_WATER_COLOR, FIRE=ELEMENT_FIRE_COLOR, EARTH=ELEMENT_EARTH_COLOR }
local ElementChars = { GOLD="金", WOOD="木", WATER="水", FIRE="火", EARTH="土" }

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
    else print("[SoulScene] "..tostring(m)) end
end
local function DestroyRoot() if root_ and root_.Destroy then root_:Destroy() end; root_=nil end
local function Button(label,bg,bd,cb,color) return UI.Panel { flex=1, height=40, minHeight=38, justifyContent="center", alignItems="center", backgroundColor=bg, borderRadius=7, borderWidth=1.5, borderColor=bd, onClick=cb, children={ UI.Label { text=label, fontSize=FONT_BTN, fontColor=color or TEXT_LIGHT, fontWeight="bold" } } } end
local function StarText(star) local s=""; for i=1,SoulManager.MaxSoulStar do s=s..(i<=star and "★" or "☆") end; return s end
local function SoulValue(def, soul) if not soul or not soul.owned or (soul.level or 0)<=0 then return 0 end; return math.floor((def.baseValue + ((soul.level or 1)-1)*def.grow) * (1 + (soul.star or 0)*0.2)) end
local function Num(n) n=tonumber(n) or 0; if n>=10000 then return string.format("%.1f万", n/10000) end; return tostring(math.floor(n)) end
local function Act(ok,msg) Toast(msg, ok and "success" or "error"); if ok then SoulScene.RebuildUI() end end
local function CurrentInfo() return SoulManager.GetInfo(PlayerData.GetPlayer()) end
local function SoulOf(info,id) return info.souls and info.souls[id] or { level=0, star=0, owned=false } end

local function Header()
    return UI.Panel { width="100%", height=48, flexDirection="row", justifyContent="center", alignItems="center", backgroundColor=TITLE_BG, borderBottomWidth=2, borderColor=TITLE_BORDER, children={ UI.Panel { position="absolute", left=8, top=6, width=36, height=36, borderRadius=18, backgroundColor=TAB_INACTIVE_BG, borderWidth=1.5, borderColor=TAB_INACTIVE_BORDER, justifyContent="center", alignItems="center", onClick=function() if GameState then GameState.ChangeState("MAIN_SCENE") end end, children={ UI.Label { text="←", fontSize=18, fontColor=TAB_TEXT_ACTIVE, fontWeight="bold" } } }, UI.Label { text="五行神魂", fontSize=FONT_TITLE, fontColor=TITLE_TEXT, fontWeight="bold" } } }
end
local function SoulCard(def, info)
    local soul=SoulOf(info, def.id); local owned=soul.owned and (soul.level or 0)>0; local selected=selectedSoulId_==def.id; local color=ElementColors[def.element] or BTN_GOLD_BG; local lv=owned and soul.level or 0; local star=soul.star or 0
    return UI.Panel { width="100%", minHeight=62, padding=10, marginBottom=8, flexDirection="row", alignItems="center", gap=10, backgroundColor=selected and CARD_SEL_BG or CARD_BG, borderRadius=8, borderWidth=selected and 2 or 1.5, borderColor=selected and CARD_SEL_BORDER or color, opacity=owned and 1 or 0.82, onClick=function() selectedSoulId_=def.id; SoulScene.RebuildUI() end, children={
        UI.Panel { width=64, height=64, minWidth=64, borderRadius=32, backgroundColor=color, borderWidth=2, borderColor=CARD_BORDER, justifyContent="center", alignItems="center", children={ UI.Label { text=ElementChars[def.element] or "魂", fontSize=FONT_ICON_TXT, fontColor={255,255,255,255}, fontWeight="bold" } } },
        UI.Panel { flex=1, gap=3, children={
            UI.Panel { flexDirection="row", justifyContent="space-between", gap=8, children={ UI.Label { text=def.name, fontSize=FONT_SECTION, fontColor=TEXT_DARK, fontWeight="bold", maxLines=1 }, UI.Label { text=owned and ("Lv."..lv) or "未获得", fontSize=FONT_SMALL, fontColor=owned and TEXT_BROWN or RED_TEXT } } },
            UI.Label { text=StarText(star), fontSize=FONT_SMALL, fontColor=STAR_GOLD, maxLines=1 },
            UI.Label { text=def.desc, fontSize=FONT_SMALL, fontColor=TEXT_BROWN, maxLines=1 },
            UI.Label { text=def.baseStat.." +"..SoulValue(def, soul), fontSize=FONT_SMALL, fontColor=color, maxLines=1 }
        } }
    } }
end
local function ListPanel(info)
    local nodes={}; for _,def in ipairs(SoulManager.SoulTypes) do table.insert(nodes, SoulCard(def, info)) end
    return UI.ScrollView { flex=1, flexBasis=0, width="100%", scrollDirection="vertical", children={ UI.Panel { width="100%", padding=10, children=nodes } } }
end
local function DetailPanel(info)
    local def=nil; if selectedSoulId_ then def=SoulManager.GetSoulDef(selectedSoulId_) end; def=def or SoulManager.SoulTypes[1]; selectedSoulId_=def.id
    local soul=SoulOf(info, def.id); local owned=soul.owned and (soul.level or 0)>0; local p=PlayerData.GetPlayer(); local levelCost=owned and (50000 + (soul.level or 1)*2000) or 0; local nextStar=nil; for _,s in ipairs(SoulManager.SoulStarCost) do if s.star==(soul.star or 0)+1 then nextStar=s; break end end
    local canLevel,msgLevel=SoulManager.CanLevelUpSoul(p, def.id); local canStar,msgStar=SoulManager.CanStarUpSoul(p, def.id)
    local acquireText="合成 铜"..Num(def.costCopper).." 银"..Num(def.costSilver)
    return UI.Panel { width="100%", padding=12, backgroundColor=DETAIL_BG, borderTopWidth=1.5, borderColor=CONTENT_BORDER, gap=8, children={
        UI.Label { text=def.name .. (owned and ("  Lv."..soul.level.."  "..(soul.star or 0).."星") or "  未获得"), fontSize=FONT_SECTION, fontColor=TEXT_DARK, fontWeight="bold", maxLines=1 },
        UI.Label { text="效果: "..def.baseStat.." +"..SoulValue(def, soul).."  开启等级 Lv."..SoulManager.LEVEL_REQ, fontSize=FONT_SMALL, fontColor=TEXT_BROWN, maxLines=2 },
        UI.Label { text=owned and ("升级消耗 铜"..Num(levelCost).."；升星需等级"..(10+(soul.star or 0)*5)..(nextStar and (" 铜"..Num(nextStar.costCopper).." 银"..Num(nextStar.costSilver)) or "")) or acquireText, fontSize=FONT_SMALL, fontColor=TEXT_BROWN, maxLines=2 },
        UI.Panel { flexDirection="row", gap=8, children={
            Button("合成", owned and LOCK_BG or BTN_GOLD_BG, owned and LOCK_BORDER or BTN_GOLD_BORDER, function() if owned then Toast("神魂已获得", "warning"); return end; local ok,msg=SoulManager.ComposeSoul(PlayerData.GetPlayer(), def.id); Act(ok,msg) end, owned and TEXT_MUTED or BTN_TEXT),
            Button("升级", (owned and canLevel) and BTN_GOLD_BG or LOCK_BG, (owned and canLevel) and BTN_GOLD_BORDER or LOCK_BORDER, function() if not owned then Toast("请先合成神魂","warning"); return end; if not canLevel then Toast(msgLevel,"warning"); return end; local ok,msg=SoulManager.LevelUpSoul(PlayerData.GetPlayer(), def.id); Act(ok,msg) end, (owned and canLevel) and BTN_TEXT or TEXT_MUTED),
            Button("升星", (owned and canStar) and PURPLE_BG or LOCK_BG, (owned and canStar) and PURPLE_BORDER or LOCK_BORDER, function() if not owned then Toast("请先合成神魂","warning"); return end; if not canStar then Toast(msgStar,"warning"); return end; local ok,msg=SoulManager.StarUpSoul(PlayerData.GetPlayer(), def.id); Act(ok,msg) end)
        } }
    } }
end
function SoulScene.OnEnter() selectedSoulId_=selectedSoulId_ or (SoulManager.SoulTypes[1] and SoulManager.SoulTypes[1].id); SoulScene.RebuildUI() end
function SoulScene.OnExit() DestroyRoot() end
function SoulScene.OnUpdate(dt) end
function SoulScene.RebuildUI()
    DestroyRoot(); local info=CurrentInfo(); local bonus=SoulManager.GetSoulBonus(PlayerData.GetPlayer())
    root_=UI.Panel { width="100%", height="100%", backgroundColor=PANEL_BG, children={ UI.SafeAreaView { width="100%", height="100%", flexDirection="column", children={
        Header(),
        UI.Panel { width="100%", padding=10, backgroundColor=CONTENT_BG, borderBottomWidth=1, borderColor=CONTENT_BORDER, gap=4, children={ UI.Label { text="五行本源 · 合成 / 升级 / 升星", fontSize=FONT_SECTION, fontColor=TEXT_DARK, fontWeight="bold", textAlign="center" }, UI.Label { text="攻+"..bonus.attack.." 防+"..bonus.defense.." 血+"..bonus.maxHp.." 法+"..bonus.magicAtk.." 速+"..bonus.speed, fontSize=FONT_SMALL, fontColor=TEXT_BROWN, textAlign="center" } } },
        ListPanel(info),
        DetailPanel(info)
    } } } }
    UI.SetRoot(root_, true)
end
return SoulScene

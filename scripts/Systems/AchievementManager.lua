-- AchievementManager.lua - 成就系统：分类/点数/称号/永久属性
local AchievementData = require "Config.AchievementData"
local PlayerData = require "Core.PlayerData"
local InventoryManager = require "Systems.InventoryManager"

local M = {}
M.CategoryPointBonus = {
    BATTLE={ every=50, bonus={attack=5, maxHp=30}, title="战斗达人" },
    PET={ every=40, bonus={maxHp=50, defense=3}, title="御灵师" },
    EQUIP={ every=40, bonus={attack=3, defense=5}, title="炼器师" },
    SOCIAL={ every=30, bonus={speed=2, maxHp=20}, title="侠义之士" },
    EXPLORE={ every=30, bonus={speed=3}, title="逍遥行者" },
    SPECIAL={ every=60, bonus={attack=8, defense=8, maxHp=80}, title="问道名宿" },
}

function M.InitNewCharacter(p)
    if not p then return end
    p.achievementData=p.achievementData or {unlocked={},stats={},pendingRewards={},points=0,categoryPoints={},titles={},activeTitle=nil,bonus={}}
    local s=p.achievementData.stats
    for _,k in ipairs({"totalKills","totalBattles","arenaWins","arenaTier","petCount","petQuality","blueEquip","refine5","refine10","friendCount","joinGuild","mapUnlock","totalCopper","level"}) do s[k]=s[k] or (k=="level" and 1 or 0) end
    p.achievementData.categoryPoints=p.achievementData.categoryPoints or {}; p.achievementData.titles=p.achievementData.titles or {}; p.achievementData.bonus=p.achievementData.bonus or {}
end
function M.EnsureData(p) if p and not p.achievementData then M.InitNewCharacter(p) elseif p then M.InitNewCharacter(p) end end
local function unlockedMap(p) local m={}; for _,id in ipairs(p.achievementData.unlocked or {}) do m[id]=true end; return m end
local function addBonus(p,b) for k,v in pairs(b or {}) do p.achievementData.bonus[k]=(p.achievementData.bonus[k] or 0)+v; p[k]=(p[k] or 0)+v end end
function M.AddPendingReward(p,n,d) table.insert(p.achievementData.pendingRewards,{name=n,desc=d,time=os.date("%Y-%m-%d %H:%M")}) end
function M.GrantAchievement(p,ach)
    table.insert(p.achievementData.unlocked,ach.id)
    local pts=ach.points or (ach.isRare and 20 or 10); p.achievementData.points=(p.achievementData.points or 0)+pts; p.achievementData.categoryPoints[ach.category]=(p.achievementData.categoryPoints[ach.category] or 0)+pts
    local desc="成就点+"..pts.." "
    if ach.rewardSilver and ach.rewardSilver>0 then p.money=p.money or {}; p.money.silver=(p.money.silver or 0)+ach.rewardSilver; desc=desc.."银元宝+"..ach.rewardSilver.." " end
    if ach.rewardTitle then p.achievementData.titles[ach.rewardTitle]=true; p.title=ach.rewardTitle; p.achievementData.activeTitle=ach.rewardTitle; desc=desc.."称号["..ach.rewardTitle.."] " end
    if ach.rewardBonus then addBonus(p,ach.rewardBonus); desc=desc.."永久属性提升 " end
    if ach.rewardItems then for _,ri in ipairs(ach.rewardItems) do InventoryManager.AddItem({id=ri.id,type=ri.type or "material",name=ri.name or ri.id,count=ri.count or 1},ri.count or 1); desc=desc..ri.id.."x"..(ri.count or 1).." " end end
    local cb=M.CategoryPointBonus[ach.category]; if cb and math.floor((p.achievementData.categoryPoints[ach.category]-pts)/cb.every)<math.floor(p.achievementData.categoryPoints[ach.category]/cb.every) then addBonus(p,cb.bonus); p.achievementData.titles[cb.title]=true; desc=desc.."分类里程碑["..cb.title.."] " end
    M.AddPendingReward(p,ach.name,desc); if ach.isRare then print("=== 全服公告：玩家"..(p.name or "未知").."完成稀有成就【"..ach.name.."】！ ===") end
end
function M.CheckAchievements(p) if not p then return end; M.EnsureData(p); local um=unlockedMap(p); for _,ach in ipairs(AchievementData.Achievements) do if not um[ach.id] and (p.achievementData.stats[ach.condition] or 0)>=(ach.target or 1) then M.GrantAchievement(p,ach) end end; PlayerData.Save() end
function M.UpdateStat(k,v) local p=PlayerData.GetPlayer(); if not p or not k then return end; M.EnsureData(p); p.achievementData.stats[k]=(p.achievementData.stats[k] or 0)+(v or 0); M.CheckAchievements(p) end
function M.SetStat(k,v) local p=PlayerData.GetPlayer(); if not p or not k then return end; M.EnsureData(p); p.achievementData.stats[k]=v or 0; M.CheckAchievements(p) end
function M.GetPendingRewards() local p=PlayerData.GetPlayer(); if not p then return {} end; M.EnsureData(p); return p.achievementData.pendingRewards or {} end
function M.ClearPendingRewards() local p=PlayerData.GetPlayer(); if not p then return end; M.EnsureData(p); p.achievementData.pendingRewards={}; PlayerData.Save() end
function M.GetAchievementsByCategory(c) local r={}; for _,a in ipairs(AchievementData.Achievements) do if a.category==c then table.insert(r,a) end end; return r end
function M.GetAllAchievements() return AchievementData.Achievements end
function M.IsUnlocked(id) local p=PlayerData.GetPlayer(); if not p then return false end; M.EnsureData(p); return unlockedMap(p)[id] or false end
function M.GetProgress(ach) local p=PlayerData.GetPlayer(); if not p then return 0 end; M.EnsureData(p); return p.achievementData.stats[ach.condition] or 0 end
function M.GetUnlockedCount() local p=PlayerData.GetPlayer(); if not p then return 0 end; M.EnsureData(p); return #(p.achievementData.unlocked or {}) end
function M.GetTotalCount() return #AchievementData.Achievements end
function M.GetPoints() local p=PlayerData.GetPlayer(); if not p then return 0 end; M.EnsureData(p); return p.achievementData.points or 0 end
function M.GetTitles() local p=PlayerData.GetPlayer(); if not p then return {} end; M.EnsureData(p); return p.achievementData.titles or {} end
function M.SetActiveTitle(title) local p=PlayerData.GetPlayer(); if not p then return false,"无角色数据" end; M.EnsureData(p); if not p.achievementData.titles[title] then return false,"未获得称号" end; p.achievementData.activeTitle=title; p.title=title; PlayerData.Save(); return true,"称号已切换" end
function M.GetBonus() local p=PlayerData.GetPlayer(); if not p then return {} end; M.EnsureData(p); return p.achievementData.bonus or {} end
return M

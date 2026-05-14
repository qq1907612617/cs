-- ============================================================================
-- RankingManager.lua - 百晓通排行榜：多维榜单/刷新/膜拜/奖励
-- ============================================================================
local PlayerData = require "Core.PlayerData"
local M = {}
M.RankingCategories = {{id="level",name="等级排行",icon="Lv"},{id="combat",name="战力排行",icon="战"},{id="daoxing",name="道行排行",icon="道"},{id="pet",name="宠物排行",icon="宠"},{id="guild",name="帮派排行",icon="帮"},{id="arena",name="竞技排行",icon="竞"},{id="wealth",name="财富排行",icon="财"},{id="baby",name="娃娃排行",icon="娃"},{id="guardian",name="守护排行",icon="守"}}
M.MaxRankCount=50; M.RankData={}; M.LastRefresh=0; M.RefreshInterval=300
local function now() return os.time and os.time() or 0 end
local function today() return os.date and os.date("%Y%m%d") or "0" end
function M.InitNewCharacter(p) if not p then return end; p.rankingData=p.rankingData or {lastViewTime=0,claimed={},worshipDate="",worshipCount=0} end
function M.RegisterRanking(category,entries) M.RankData[category]=entries or {}; M.LastRefresh=now() end
function M.RegisterPlayerForRank(playerData) if not playerData or not playerData.name then return end; if not M._allPlayers then M._allPlayers={} end; for i,pl in ipairs(M._allPlayers) do if pl and pl.name==playerData.name then M._allPlayers[i]=playerData; return end end; table.insert(M._allPlayers,playerData) end
local function combatPower(p) return (p.combatPower or 0)+(p.attack or 0)+(p.defense or 0)+(p.magicAtk or 0)+(p.magicDef or 0)+(p.speed or 0)+math.floor((p.maxHp or 0)/5) end
local function bestPet(p) local best=0; for _,pet in ipairs(p.pets or {}) do best=math.max(best,(pet.level or 1)*100+(pet.attack or 0)+(pet.magicAtk or 0)+(pet.maxHp or 0)/10) end; return math.floor(best) end
local function guardianPower(p) local v=0; local gd=p.guardianData or {}; for _,g in ipairs(gd.guardians or {}) do v=v+(g.level or 1)*80+(g.attack or 0)+(g.magicAtk or 0)+(g.defense or 0)+(g.maxHp or 0)/10 end; return math.floor(v) end
local function babyPower(p) local b=p.babyData or {}; if not b.hasBaby then return 0 end; local t=b.talent or {}; return math.floor((b.level or 1)*120+(b.intimacy or 0)/10+(t.attack or 0)+(t.magicAtk or 0)+(t.defense or 0)+(t.speed or 0)*5+(t.maxHp or 0)/10) end
local function wealth(p) local m=p.money or {}; return (m.copper or 0)+100*(m.silver or 0)+10000*(m.gold or 0) end
local builders={
 level=function(p) return p.level or 0,"Lv."..(p.level or 0),p.title or "" end,
 combat=function(p) local v=combatPower(p); return v,"战力"..v,p.title or "" end,
 daoxing=function(p) local v=p.daoXing or 0; return v,"道行"..v.."年",p.title or "" end,
 pet=function(p) local v=bestPet(p); return v,"宠物评分"..v,"宠物"..#(p.pets or {}).."只" end,
 guild=function(p) local v=p.guildContribution or (p.guildInfo and p.guildInfo.contribution) or 0; return v,"贡献"..v,(p.guildInfo and (p.guildInfo.guildName or p.guildInfo.guildId)) or "无帮派" end,
 arena=function(p) local v=(p.arenaData and (p.arenaData.score or p.arenaData.elo)) or 0; return v,"积分"..v,p.title or "" end,
 wealth=function(p) local v=wealth(p); return v,"财富"..v,"" end,
 baby=function(p) local v=babyPower(p); return v,"娃娃评分"..v,((p.babyData or {}).babyName or "") end,
 guardian=function(p) local v=guardianPower(p); return v,"守护评分"..v,"" end,
}
function M.BuildAllRankings()
 local p=PlayerData.GetPlayer(); if not p then return end; M.InitNewCharacter(p); local players=M._allPlayers or {p}
 for _,cat in ipairs(M.RankingCategories) do local list={}; local build=builders[cat.id]; if build then for _,pl in ipairs(players) do local val,extra,title=build(pl); table.insert(list,{name=pl.name or "道友",value=val or 0,title=title or "",extra=extra or "",player=pl}) end end; table.sort(list,function(a,b) if a.value==b.value then return a.name<b.name end return a.value>b.value end); M.RankData[cat.id]={}; for i,e in ipairs(list) do if i>M.MaxRankCount then break end; e.rank=i; e.player=nil; table.insert(M.RankData[cat.id],e) end end
 for _,cat in ipairs({"level","combat"}) do local l=M.RankData[cat] or {}; if l[1] and l[1].name==p.name then p.rankingData["top"..cat]=true end end; M.LastRefresh=now(); PlayerData.Save()
end
function M.Refresh(force) if force or now()-M.LastRefresh>M.RefreshInterval then M.RankData={}; M.BuildAllRankings() end end
function M.GetRanking(category) M.Refresh(false); return M.RankData[category] or {} end
function M.GetMyRank(category) local p=PlayerData.GetPlayer(); if not p then return 0 end; local list=M.GetRanking(category); for i,e in ipairs(list) do if e.name==p.name then return i,e end end; return 0,nil end
function M.GetTopThree(category) local list=M.GetRanking(category); local r={}; for i=1,math.min(3,#list) do table.insert(r,list[i]) end; return r end
function M.GetMyRankText(category) local rank=M.GetMyRank(category); if rank and rank>0 then if rank<=3 then return ({"🥇","🥈","🥉"})[rank] end; return "第"..rank.."名" end; return "未上榜" end
function M.GetRankReward(category,rank) if rank<=0 then return nil end; if rank==1 then return {silver=200000,gold=50,title="百晓通"..category.."榜首"} elseif rank<=3 then return {silver=100000,gold=20} elseif rank<=10 then return {silver=50000,gold=5} elseif rank<=50 then return {silver=20000} end end
function M.ClaimRankReward(category)
 local p=PlayerData.GetPlayer(); if not p then return false,"无角色数据" end; M.InitNewCharacter(p); local key=category..":"..today(); if p.rankingData.claimed[key] then return false,"今日已领取" end; local rank=M.GetMyRank(category); local rew=M.GetRankReward(category,rank or 0); if not rew then return false,"未上榜或无奖励" end; p.money=p.money or {}; if rew.silver then p.money.silver=(p.money.silver or 0)+rew.silver end; if rew.gold then p.money.gold=(p.money.gold or 0)+rew.gold end; if rew.title then p.title=rew.title end; p.rankingData.claimed[key]=true; PlayerData.Save(); return true,"领取排行榜奖励成功" end
function M.Worship(category,rank)
 local p=PlayerData.GetPlayer(); if not p then return false,"无角色数据" end; M.InitNewCharacter(p); if p.rankingData.worshipDate~=today() then p.rankingData.worshipDate=today(); p.rankingData.worshipCount=0 end; if p.rankingData.worshipCount>=5 then return false,"今日膜拜次数已满" end; local list=M.GetRanking(category); local target=list[rank or 1]; if not target then return false,"膜拜目标不存在" end; p.rankingData.worshipCount=p.rankingData.worshipCount+1; PlayerData.AddExp(p,1000+(p.level or 1)*100); PlayerData.Save(); return true,"膜拜"..target.name.."，获得经验" end
function M.OnRankData(rankType,jsonStr) M.remoteData=M.remoteData or {}; M.remoteData[rankType]=jsonStr end
function M.GetInfo(p) if not p then return {} end; M.InitNewCharacter(p); return p.rankingData end
return M

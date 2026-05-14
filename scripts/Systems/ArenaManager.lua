-- ============================================================================
-- ArenaManager.lua - 竞技场：匹配/Elo积分/段位/赛季/奖励
-- ============================================================================
local ArenaData  = require "Config.ArenaData"
local PlayerData = require "Core.PlayerData"
local QuestManager = require "Systems.QuestManager"
local BattleManager = require "Battle.BattleManager"

local M = {}
M.K = 32
M.SEASON_DAYS = (ArenaData.DailyConfig and ArenaData.DailyConfig.seasonDays) or 14
M.DEFAULT_ELO = 1000

-- 模块级：储存上次战斗结果，供 ArenaScene 读取
local lastBattleResult_ = nil
local function now() return os.time and os.time() or 0 end
local function today() return os.date and os.date("%Y%m%d") or "0" end
local function seasonId() return math.floor(now() / (M.SEASON_DAYS * 86400)) + 1 end
local function ensureMoney(p) p.money=p.money or {copper=0,silver=0,gold=0} end

function M.InitNewCharacter(p)
    if not p then return end
    p.arenaData = p.arenaData or {}
    local a=p.arenaData
    a.score=a.score or 0; a.elo=a.elo or M.DEFAULT_ELO; a.winCount=a.winCount or 0; a.loseCount=a.loseCount or 0; a.drawCount=a.drawCount or 0
    a.streak=a.streak or 0; a.bestStreak=a.bestStreak or 0; a.dailyChallenges=a.dailyChallenges or 0; a.dailyBought=a.dailyBought or 0
    a.lastResetDate=a.lastResetDate or "0"; a.seasonId=a.seasonId or seasonId(); a.seasonClaimed=a.seasonClaimed or false; a.history=a.history or {}; a.honor=a.honor or 0
end
function M.EnsureArenaData(p) if p and not p.arenaData then M.InitNewCharacter(p) elseif p then M.InitNewCharacter(p) end end
function M.CheckDailyReset(p) if not p then return end; M.EnsureArenaData(p); if today()~=(p.arenaData.lastResetDate or "0") then p.arenaData.dailyChallenges=0; p.arenaData.dailyBought=0; p.arenaData.dailyRewardClaimed=false; p.arenaData.lastResetDate=today() end end
function M.CheckSeason(p)
    if not p then return end; M.EnsureArenaData(p)
    local sid=seasonId()
    if (p.arenaData.seasonId or sid) ~= sid then
        -- 保存上赛季数据用于未领奖励
        p.arenaData.lastSeason = {
            seasonId = p.arenaData.seasonId,
            score = p.arenaData.score or 0,
            elo = p.arenaData.elo or M.DEFAULT_ELO,
            rank = ArenaData.GetRankByScore(p.arenaData.score or 0),
            seasonClaimed = p.arenaData.seasonClaimed or false
        }
        p.arenaData.seasonId = sid; p.arenaData.score = 0; p.arenaData.elo = M.DEFAULT_ELO
        p.arenaData.winCount = 0; p.arenaData.loseCount = 0; p.arenaData.drawCount = 0
        p.arenaData.streak = 0; p.arenaData.seasonClaimed = false; p.arenaData.history = {}
    end
end
function M.CalcPlayerPower(p) if not p then return 0 end return (p.attack or 0)+(p.defense or 0)+(p.magicAtk or 0)+(p.magicDef or 0)+(p.speed or 0)+math.floor((p.maxHp or 0)/10)+(p.level or 1)*5 end
function M.NpcElo(npc) return 800 + math.floor((npc.power or 0)/20) + (npc.level or 1)*2 end
function M.Expected(ra, rb) return 1/(1+10^((rb-ra)/400)) end
function M.GetRankByElo(elo) return ArenaData.GetRankByScore(math.max(0, math.floor((elo or M.DEFAULT_ELO)-M.DEFAULT_ELO))) end
function M.CanChallenge()
    local p=PlayerData.GetPlayer(); if not p then return false,"无角色数据" end; M.CheckDailyReset(p); M.CheckSeason(p)
    local max=(ArenaData.DailyConfig.maxChallenges or 10)+(p.arenaData.dailyBought or 0)
    if (p.arenaData.dailyChallenges or 0)>=max then return false,"今日挑战次数已用完" end
    if (p.hp or 1)<=0 then return false,"生命值为零，请先恢复" end
    return true,nil
end
function M.GetMatchedOpponents()
    local p=PlayerData.GetPlayer(); if not p then return {} end; M.EnsureArenaData(p)
    local elo=p.arenaData.elo or M.DEFAULT_ELO; local list={}
    for _,npc in ipairs(ArenaData.NPCOpponents) do local ne=M.NpcElo(npc); if math.abs(ne-elo)<=350 then table.insert(list,npc) end end
    if #list<3 then list=ArenaData.MatchOpponents(M.CalcPlayerPower(p)) end
    table.sort(list,function(a,b) return math.abs(M.NpcElo(a)-elo)<math.abs(M.NpcElo(b)-elo) end)
    local res={}; for i=1,math.min(3,#list) do table.insert(res,list[i]) end; return res
end
function M.FindOpponent(id) for _,n in ipairs(ArenaData.NPCOpponents) do if n.id==id then return n end end return nil end
function M.BuildOpponentUnit(opponent)
    return { id="arena_"..opponent.id,name=opponent.name,level=opponent.level,element=opponent.element or "GOLD",isPlayer=false,isPet=false,maxHp=opponent.stats.maxHp or 500,hp=opponent.stats.maxHp or 500,maxMp=300,mp=300,attack=opponent.stats.attack or 50,defense=opponent.stats.defense or 20,magicAtk=opponent.stats.magicAtk or math.floor((opponent.stats.attack or 50)*0.8),magicDef=opponent.stats.magicDef or 15,speed=opponent.stats.speed or 20,daoXing=opponent.level*20,skills={{id="skill_claw",name="竞技一击",type="physical",power=1.3,mpCost=0,target="single"}},buffs={},alive=true,defending=false }
end
function M.ApplyResult(opponent, resultScore)
    local p=PlayerData.GetPlayer(); if not p then return nil end; M.CheckDailyReset(p); ensureMoney(p)
    local a=p.arenaData; local oldElo=a.elo or M.DEFAULT_ELO; local oppElo=M.NpcElo(opponent); local expected=M.Expected(oldElo,oppElo)
    local delta=math.floor(M.K*((resultScore or 0)-expected)); a.elo=math.max(100,oldElo+delta); a.score=math.max(0,(a.score or 0)+delta+(resultScore==1 and 30 or resultScore==0.5 and 5 or -10))
    local win=resultScore==1; if win then a.winCount=a.winCount+1; a.streak=math.max(0,a.streak)+1; a.bestStreak=math.max(a.bestStreak,a.streak); else a.loseCount=a.loseCount+1; a.streak=math.min(0,a.streak)-1 end
    a.dailyChallenges=(a.dailyChallenges or 0)+1; a.honor=(a.honor or 0)+(win and 20 or 5); p.honor=(p.honor or 0)+(win and 20 or 5)
    local exp=win and (20+(p.level or 1)*3) or (5+(p.level or 1)); local copper=win and (50+(p.level or 1)*5) or 0
    PlayerData.AddExp(p,exp); p.money.copper=(p.money.copper or 0)+copper
    local rec={opponentName=opponent.name,opponentLevel=opponent.level,win=win,scoreChange=delta,eloBefore=oldElo,eloAfter=a.elo,expReward=exp,copperReward=copper,streak=a.streak,timestamp=now(),newRank=ArenaData.GetRankByScore(a.score),newScore=a.score,finalRound=1}
    table.insert(a.history,1,rec); while #a.history>30 do table.remove(a.history) end
    lastBattleResult_ = rec
    QuestManager.UpdateProgress("arena_battle","any",1); PlayerData.Save()
    return rec
end
function M.DoChallenge(opponentId)
    local p=PlayerData.GetPlayer(); if not p then return nil,"无角色数据" end; M.EnsureArenaData(p)
    local ok,reason=M.CanChallenge(); if not ok then return nil,reason end
    local opponent=M.FindOpponent(opponentId); if not opponent then return nil,"对手不存在" end
    local playerUnit=PlayerData.CreatePlayerUnit(p); if not playerUnit then return nil,"无法创建战斗单位" end
    BattleManager.StartBattle({playerUnit},{M.BuildOpponentUnit(opponent)},"main_city","arena")
    BattleManager.AddOnFinish(function(isVictory) M.ApplyResult(opponent,isVictory and 1 or 0) end)
    return "进入竞技场战斗！",nil
end
function M.BuyChallengeTimes(n)
    local p=PlayerData.GetPlayer(); if not p then return false,"无角色数据" end; M.CheckDailyReset(p); ensureMoney(p); n=math.max(1,math.floor(n or 1))
    local cost=n*(ArenaData.DailyConfig.buyChallengeGold or 20); if (p.money.gold or 0)<cost then return false,"金元券不足" end
    p.money.gold=p.money.gold-cost; p.arenaData.dailyBought=(p.arenaData.dailyBought or 0)+n; PlayerData.Save(); return true,"购买竞技次数+"..n
end
function M.CanClaimDailyReward() local p=PlayerData.GetPlayer(); if not p then return false end; M.CheckDailyReset(p); return (p.arenaData.dailyChallenges or 0)>0 and not p.arenaData.dailyRewardClaimed end
function M.ClaimDailyReward()
    local p=PlayerData.GetPlayer(); if not p then return false,"无角色数据" end; M.CheckDailyReset(p); ensureMoney(p)
    if p.arenaData.dailyRewardClaimed then return false,"今日奖励已领取" end
    local rank=ArenaData.GetRankByScore(p.arenaData.score or 0); local r=ArenaData.GetDailyReward(rank.id); if not r then return false,"无奖励" end
    if r.silver then p.money.silver=(p.money.silver or 0)+r.silver end; if r.honor then p.honor=(p.honor or 0)+r.honor end
    p.arenaData.dailyRewardClaimed=true; PlayerData.Save(); return true,"领取"..rank.name.."每日竞技奖励"
end
function M.CanClaimSeasonReward() local p=PlayerData.GetPlayer(); if not p then return false end; M.CheckSeason(p); return not p.arenaData.seasonClaimed and (p.arenaData.score or 0)>0 end

-- 上一赛季未领奖励（换赛季后保留）
function M.HasUnclaimedLastSeasonReward() local p=PlayerData.GetPlayer(); if not p then return false end; M.CheckSeason(p); return p.arenaData.lastSeason and not p.arenaData.lastSeason.seasonClaimed and p.arenaData.lastSeason.score and p.arenaData.lastSeason.score > 0 end

function M.GetLastBattleResult() return lastBattleResult_ end
function M.ClaimSeasonReward()
    local p=PlayerData.GetPlayer(); if not p then return false,"无角色数据" end; M.CheckSeason(p); ensureMoney(p)
    if p.arenaData.seasonClaimed then return false,"赛季奖励已领取" end
    local rank=ArenaData.GetRankByScore(p.arenaData.score or 0); local r=ArenaData.GetSeasonReward(rank.id); if not r then return false,"无赛季奖励" end
    if r.gold then p.money.gold=(p.money.gold or 0)+r.gold end; if r.silver then p.money.silver=(p.money.silver or 0)+r.silver end; if r.copper then p.money.copper=(p.money.copper or 0)+r.copper end; if r.exp then PlayerData.AddExp(p,r.exp) end; if r.title then p.title=r.title end
    p.arenaData.seasonClaimed=true; PlayerData.Save(); return true,"恭喜获得"..rank.name.."段位奖励!"
end
function M.GetArenaInfo() local p=PlayerData.GetPlayer(); if not p then return nil end; M.CheckDailyReset(p); M.CheckSeason(p); local a=p.arenaData; local rank=ArenaData.GetRankByScore(a.score or 0); return {score=a.score,elo=a.elo,rank=rank,nextRank=ArenaData.GetNextRank(rank.id),winCount=a.winCount,loseCount=a.loseCount,drawCount=a.drawCount,streak=a.streak,bestStreak=a.bestStreak,dailyChallenges=a.dailyChallenges,maxChallenges=(ArenaData.DailyConfig.maxChallenges or 10)+(a.dailyBought or 0),seasonId=a.seasonId,seasonClaimed=a.seasonClaimed,honor=a.honor} end
function M.GetHistory() local p=PlayerData.GetPlayer(); if not p then return {} end; M.EnsureArenaData(p); return p.arenaData.history or {} end
function M.GetRemainingChallenges() local p=PlayerData.GetPlayer(); if not p then return 0 end; M.CheckDailyReset(p); return ((ArenaData.DailyConfig.maxChallenges or 10)+(p.arenaData.dailyBought or 0))-(p.arenaData.dailyChallenges or 0) end
function M.GetWinRate() local p=PlayerData.GetPlayer(); if not p then return 0 end; M.EnsureArenaData(p); local total=(p.arenaData.winCount or 0)+(p.arenaData.loseCount or 0); if total==0 then return 0 end; return math.floor((p.arenaData.winCount or 0)/total*100) end
return M

-- ============================================================================
-- ZhengDaoManager.lua - 证道殿：条件/挑战/奖励/称号
-- ============================================================================
local PlayerData = require "Core.PlayerData"
local BattleManager = require "Battle.BattleManager"
local M = {}
M.LevelTiers = {
 { id="tier1", name="初入证道", levelReq=70, levelMax=89, baseAtk=200, baseDef=120, baseHp=3000, reward={exp=30000,dao=500,silver=50000} },
 { id="tier2", name="小有所成", levelReq=90, levelMax=109, baseAtk=400, baseDef=250, baseHp=6000, reward={exp=70000,dao=900,silver=100000} },
 { id="tier3", name="道法自然", levelReq=110, levelMax=129, baseAtk=700, baseDef=400, baseHp=10000, reward={exp=140000,dao=1500,silver=200000} },
 { id="tier4", name="证道大成", levelReq=130, levelMax=150, baseAtk=1200, baseDef=700, baseHp=20000, reward={exp=300000,dao=2500,silver=500000} },
}
M.TITLE_NAMES={tier1={"初入道门","问道新秀"},tier2={"小有道行","道法小成"},tier3={"道法自然","大道初悟"},tier4={"证道真人","大道通天"}}
local function today() return os.date and os.date("%Y%m%d") or "0" end
local function find(id)
    for _,t in ipairs(M.LevelTiers) do
        if t.id==id then return t end
    end
    return nil
end
function M.InitNewCharacter(p) if not p then return end; p.zhengDaoData=p.zhengDaoData or {}; local zd=p.zhengDaoData; zd.clearedTiers=zd.clearedTiers or zd.cleared or {}; zd.cleared=nil; zd.currentTitle=zd.currentTitle or ""; zd.challengeCount=zd.challengeCount or 0; zd.lastChallengeDate=zd.lastChallengeDate or ""; zd.statueElement=zd.statueElement or ""; zd.history=zd.history or {} end
function M.ResetDaily(p) M.InitNewCharacter(p); if p.zhengDaoData.lastChallengeDate~=today() then p.zhengDaoData.lastChallengeDate=today(); p.zhengDaoData.challengeCount=0 end end
function M.CanChallenge(p,tierId) if not p then return false,"无角色数据" end; M.ResetDaily(p); local tier=find(tierId); if not tier then return false,"等级段不存在" end; if (p.level or 1)<tier.levelReq then return false,"需要"..tier.levelReq.."级" end; if (p.level or 1)>tier.levelMax then return false,"该等级段已超过上限" end; if p.zhengDaoData.clearedTiers[tierId] then return false,"已通过该等级段证道" end; if (p.zhengDaoData.challengeCount or 0)>=1 then return false,"每天只能挑战1次" end; return true,"" end
function M.BuildEnemy(p,tierId) local tier=find(tierId); if not tier then return nil end; local denom=math.max(1,tier.levelMax-tier.levelReq+1); local lvScale=1+((p.level or tier.levelReq)-tier.levelReq)/denom*0.5; return {id="zhengdao_statue_"..tierId,name="护法雕像",level=p.level,element=p.element,isPlayer=false,isPet=false,maxHp=math.floor(tier.baseHp*lvScale),hp=math.floor(tier.baseHp*lvScale),maxMp=500,mp=500,attack=math.floor(tier.baseAtk*lvScale),defense=math.floor(tier.baseDef*lvScale),magicAtk=math.floor(tier.baseAtk*0.7*lvScale),magicDef=math.floor(tier.baseDef*0.6*lvScale),speed=30+(p.level or 1),daoXing=(p.level or 1)*40,skills={{id="zhengdao_hit",name="证道一击",type="physical",power=1.5,mpCost=0,target="single"},{id="zhengdao_seal",name="大道威压",type="seal",power=0.45,mpCost=20,target="single"}},buffs={},alive=true,defending=false} end
function M.StartChallenge(p,tierId) local ok,msg=M.CanChallenge(p,tierId); if not ok then return false,msg end; local playerUnit=PlayerData.CreatePlayerUnit(p); if not playerUnit then return false,"无法创建战斗单位" end; local enemy=M.BuildEnemy(p,tierId); BattleManager.StartBattle({playerUnit},{enemy},"zhengdao","zhengdao"); BattleManager.AddOnFinish(function(win) if win then M.OnVictory(p,tierId) else M.OnDefeat(p,tierId) end end); return true,"进入证道挑战" end
function M.OnVictory(p,tierId) M.ResetDaily(p); local tier=find(tierId); if not tier then return false,"等级段不存在" end; p.zhengDaoData.clearedTiers[tierId]=true; p.zhengDaoData.challengeCount=(p.zhengDaoData.challengeCount or 0)+1; local titles=M.TITLE_NAMES[tierId] or {"证道者"}; local title=titles[math.random(#titles)]; p.zhengDaoData.currentTitle=title; p.zhengDaoData.statueElement=p.element; local r=tier.reward or {}; local exp=(r.exp or 0)+(p.level or 1)*800; local dao=(r.dao or 0)+(p.level or 1)*10; PlayerData.AddExp(p,exp); p.daoXing=(p.daoXing or 0)+dao; p.money=p.money or {}; p.money.silver=(p.money.silver or 0)+(r.silver or 0); table.insert(p.zhengDaoData.history,{type="victory",tier=tierId,title=title,date=today()}); PlayerData.RecalcCombat(p); PlayerData.Save(); return true,"证道成功！获得称号『"..title.."』经验+"..exp.." 道行+"..dao end
function M.OnDefeat(p,tierId) M.ResetDaily(p); p.zhengDaoData.challengeCount=(p.zhengDaoData.challengeCount or 0)+1; table.insert(p.zhengDaoData.history,{type="defeat",tier=tierId,date=today()}); PlayerData.Save(); return "挑战失败，明日再来！" end
function M.GetAvailableTiers(p) local r={}; if not p then return r end; M.InitNewCharacter(p); for _,t in ipairs(M.LevelTiers) do table.insert(r,{id=t.id,name=t.name,levelReq=t.levelReq,levelMax=t.levelMax,cleared=p.zhengDaoData.clearedTiers[t.id] or false,can=(p.level or 1)>=t.levelReq and (p.level or 1)<=t.levelMax}) end; return r end
function M.GetInfo(p) if not p then return {} end; M.ResetDaily(p); p.zhengDaoData.tiers=M.GetAvailableTiers(p); return p.zhengDaoData end
return M

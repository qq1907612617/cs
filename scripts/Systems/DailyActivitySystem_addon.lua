-- DailyActivitySystem_addon.lua - 日常活动补充：白帮忙/十绝阵/修法界/通天塔/押镖/八仙/海盗/试道
local PlayerData = require "Core.PlayerData"
local DailyActivitySystem = require "Systems.DailyActivitySystem"

local M = {}
M.Tongtian = {}

M.ActivityCatalog = {
    { id="shimen", name="师门任务", levelReq=20, dailyLimit=20, team=false, reward="经验、潜能、门派贡献", time="全天", desc="拜见师门师尊，完成巡逻、采买、除妖等二十环任务。" },
    { id="chubao", name="除暴", levelReq=20, dailyLimit=20, team=true, minTeam=3, reward="道行、武学、铜钱", time="全天", desc="组队缉拿强盗，队长带队连续挑战。" },
    { id="jiangyao", name="降妖", levelReq=41, dailyLimit=20, team=true, minTeam=3, reward="道行、武学、装备", time="全天", desc="前往各地降服妖王，等级越高奖励越好。" },
    { id="fumo", name="伏魔", levelReq=81, dailyLimit=20, team=true, minTeam=3, reward="高额道行、首饰材料", time="全天", desc="挑战高阶魔物，考验队伍道行与输出。" },
    { id="baibangmang", name="白帮忙", levelReq=30, dailyLimit=1, team=false, reward="经验、道行、银元宝", time="全天", desc="帮助天墉城百姓解决随机难题，可选择经验或道行奖励。" },
    { id="shijuezhen", name="十绝阵", levelReq=60, dailyLimit=1, team=true, minTeam=3, reward="道行、装备、宝石", time="全天", desc="十层阵法逐层挑战，每层有阵眼与五行克制。" },
    { id="xiufajie", name="修法界", levelReq=70, dailyLimit=1, team=true, minTeam=3, reward="法宝道法、宠物武学", time="全天", desc="修法界连续击败护法，按层数结算修法奖励。" },
    { id="tongtian", name="通天塔", levelReq=70, dailyLimit=1, team=false, reward="层数奖励、排行榜", time="全天", desc="逐层爬塔，每五层为BOSS层，每日可扫荡到历史层数。" },
    { id="baxian", name="八仙梦境", levelReq=60, dailyLimit=1, team=false, reward="铜钱、经验、道具", time="全天", desc="进入八仙梦境完成剧情挑战。" },
    { id="escort", name="押镖", levelReq=50, dailyLimit=3, team=false, reward="银元宝、铜钱", time="12:00-24:00", desc="护送镖车，途中可能触发劫镖战斗。" },
    { id="haidao", name="海盗入侵", levelReq=40, dailyLimit=10, team=true, minTeam=3, reward="经验、道行、随机道具", time="12:30/20:30", desc="整点活动，海盗出没时组队清剿。" },
    { id="shidao", name="试道大会", levelReq=60, dailyLimit=1, team=true, minTeam=3, reward="试道积分、称号、银元宝", time="周六20:00", desc="跨服式竞技活动，按胜场与积分排行。" },
}

local function todayKey() return os.date("%Y%m%d") end
function M.EnsureData(p)
    if not p then return end
    p.dailyActivityAddon = p.dailyActivityAddon or { date=todayKey(), counts={}, bestFloors={}, rewardLogs={} }
    if p.dailyActivityAddon.date ~= todayKey() then
        p.dailyActivityAddon.date = todayKey(); p.dailyActivityAddon.counts = {}; p.dailyActivityAddon.rewardLogs = {}
    end
end
function M.GetActivity(id) for _,a in ipairs(M.ActivityCatalog) do if a.id==id then return a end end end
function M.GetActivities() return M.ActivityCatalog end
function M.CanJoin(p,id,teamCount)
    if not p then return false,"无角色数据" end; M.EnsureData(p)
    local a=M.GetActivity(id); if not a then return false,"活动不存在" end
    if (p.level or 1)<a.levelReq then return false,"需要"..a.levelReq.."级" end
    if a.team and (teamCount or 1)<(a.minTeam or 1) then return false,"至少"..a.minTeam.."人组队" end
    if (p.dailyActivityAddon.counts[id] or 0)>=(a.dailyLimit or 1) then return false,"今日次数已用完" end
    return true,"可参加"
end
function M.MarkComplete(p,id,reward)
    M.EnsureData(p); local a=M.GetActivity(id); if not a then return false,"活动不存在" end
    p.dailyActivityAddon.counts[id]=(p.dailyActivityAddon.counts[id] or 0)+1
    table.insert(p.dailyActivityAddon.rewardLogs,{id=id,name=a.name,reward=reward or a.reward,time=os.time()})
    PlayerData.Save(); return true,"完成"..a.name
end
function M.GetRemaining(p,id) M.EnsureData(p); local a=M.GetActivity(id); return math.max(0,(a and a.dailyLimit or 0)-(p.dailyActivityAddon.counts[id] or 0)) end

M.TongtianRank = {}
function M.Tongtian.RegisterRank(p) if not p then return end; M.TongtianRank[p.name or "匿名"]={floor=p.tongtianFloor or 1,level=p.level or 1,time=os.time()} end
function M.Tongtian.GetRank() local list={}; for n,i in pairs(M.TongtianRank) do table.insert(list,{name=n,floor=i.floor,level=i.level,time=i.time}) end; table.sort(list,function(a,b) if a.floor~=b.floor then return a.floor>b.floor end return a.level>b.level end); return list end
function M.Tongtian.IsBossFloor(floor) return floor and floor>0 and floor%5==0 end
function M.Tongtian.BuildFloorMonsters(p,floor) floor = floor or 1
    local MonsterData=require "Battle.MonsterData"; local monsters={}; local mobLevel=math.max(1,(p.level or 1)-10+math.floor(floor/5)); local isBoss=M.Tongtian.IsBossFloor(floor)
    local ids=isBoss and {"mob_kunlun_guardian","mob_kunlun_dragon","mob_tower_guardian","mob_jiuxu_dragon"} or {"mob_rabbit","mob_fox","mob_snake","mob_wolf"}
    local count=isBoss and 1 or math.min(5,1+math.floor(floor/20))
    for i=1,count do local mob=MonsterData.CreateMonster(ids[math.random(1,#ids)],mobLevel); if mob then local mult=(1+floor*0.02)*(isBoss and 1.8 or 1); mob.maxHp=math.floor(mob.maxHp*mult); mob.hp=mob.maxHp; mob.attack=math.floor(mob.attack*mult); mob.defense=math.floor(mob.defense*mult); mob.name=(isBoss and "BOSS·" or "塔·")..floor.."层 "..mob.name; table.insert(monsters,mob) end end
    return monsters
end
function M.Tongtian.GetExtraBossReward(p,floor) if not M.Tongtian.IsBossFloor(floor) then return {} end; local tier=math.floor(floor/20)+1; return {exp=2000+tier*1000,silver=2000+tier*1000,copper=50000+tier*20000,dao=20+tier*10,gem={id="gem_atk",level=math.min(5,tier),count=1}} end
function M.Tongtian.GetFloorRewardText(p,floor) local exp=500+(p.level or 1)*20+floor*50; local dao=5+math.floor((p.level or 1)/5)+math.floor(floor/10); local silver=500+(p.level or 1)*30+floor*100; local text=string.format("经验+%d 道行+%d 银元宝+%d",exp,dao,silver); if M.Tongtian.IsBossFloor(floor) then local e=M.Tongtian.GetExtraBossReward(p,floor); text=text..string.format("\nBOSS层额外：经验+%d 银元宝+%d 铜钱+%d 道行+%d",e.exp or 0,e.silver or 0,e.copper or 0,e.dao or 0) end; return text end
function M.Tongtian.OnFloorComplete(p,floor,isVictory) if isVictory then p.money=p.money or {}; local exp=500+(p.level or 1)*20+floor*50; local dao=5+math.floor((p.level or 1)/5)+math.floor(floor/10); local silver=500+(p.level or 1)*30+floor*100; PlayerData.AddExp(p,exp); DailyActivitySystem.AddDaoXing(p,dao); p.money.silver=(p.money.silver or 0)+silver; p.tongtianFloor=math.max(p.tongtianFloor or 1,floor+1); if M.Tongtian.IsBossFloor(floor) then local e=M.Tongtian.GetExtraBossReward(p,floor); PlayerData.AddExp(p,e.exp or 0); p.money.silver=(p.money.silver or 0)+(e.silver or 0); p.money.copper=(p.money.copper or 0)+(e.copper or 0); DailyActivitySystem.AddDaoXing(p,e.dao or 0) end; if floor>=100 then M.MarkComplete(p,"tongtian",M.Tongtian.GetFloorRewardText(p,floor)) end; M.Tongtian.RegisterRank(p); PlayerData.Save() end; return isVictory end
function M.Tongtian.CompleteDaily(p) return M.MarkComplete(p,"tongtian","通天塔今日挑战完成") end
return M

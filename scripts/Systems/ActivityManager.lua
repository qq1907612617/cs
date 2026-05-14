-- ============================================================================
-- ActivityManager.lua - 活动调度/定时活动/活跃度奖励
-- 问道式日常：师门、除暴、降妖、修行、押镖、通天塔、世界BOSS、试道大会等
-- ============================================================================
local ActivityData  = require "Config.ActivityData"
local PlayerData    = require "Core.PlayerData"
local AchievementManager = require "Systems.AchievementManager"
local ItemData = require "Systems.ItemData"
local QuestManager = require "Systems.QuestManager"

local M = {}

local function nowTime() return os.date and os.date("*t") or {year=2026,month=1,day=1,hour=0,min=0,wday=2} end
local function today() return _G.SERVER_DATE or (os.date and os.date("%Y%m%d") or "0") end
local function weekKey() return os.date and os.date("%Y%W") or string.sub(today(), 1, 6) end
local function parseMin(t) local h,m=string.match(t or "00:00","(%d+):(%d+)"); return (tonumber(h) or 0)*60+(tonumber(m) or 0) end
local function weekdayCN() local n=nowTime().wday; return n==1 and 7 or n-1 end
local function ensureMoney(p) p.money=p.money or {copper=0,silver=0,gold=0} end
local function ensureTable(t) return type(t) == "table" and t or {} end
local function activityTimestamp() return os.time and os.time() or 0 end

function M.InitNewCharacter(p)
    if not p then return end
    p.activityData = ensureTable(p.activityData)
    local a = p.activityData
    a.dailyProgress = ensureTable(a.dailyProgress)
    a.weeklyProgress = ensureTable(a.weeklyProgress)
    a.timedClaims = ensureTable(a.timedClaims)
    a.claimedRewards = ensureTable(a.claimedRewards)
    a.lastDailyReset = a.lastDailyReset or "0"
    a.lastWeeklyReset = a.lastWeeklyReset or "0"
    a.todayScore = a.todayScore or 0
    a.totalScore = a.totalScore or 0
    a.running = ensureTable(a.running)
    a.history = ensureTable(a.history)
end
function M.EnsureData(p) if p then M.InitNewCharacter(p) end end

function M.CheckDailyReset(p)
    if not p then return end; M.EnsureData(p)
    local d = today()
    if d ~= (p.activityData.lastDailyReset or "0") then
        p.activityData.dailyProgress = {}
        p.activityData.timedClaims = {}
        p.activityData.claimedRewards = {}
        p.activityData.lastDailyReset = d
        p.activityData.todayScore = 0
        PlayerData.Save()
    end
end
function M.CheckWeeklyReset(p)
    if not p then return end; M.EnsureData(p)
    local w = weekKey()
    if w ~= (p.activityData.lastWeeklyReset or "0") then
        p.activityData.weeklyProgress = {}
        p.activityData.lastWeeklyReset = w
        PlayerData.Save()
    end
end

function M.IsInTimeWindow(act)
    if not act then return false end
    if not act.startTime or not act.endTime then return true end
    local st=parseMin(act.startTime); local ed=parseMin(act.endTime)
    -- 00:00-23:59 是端游常见“全天”配置；按整日开放处理，避免 23:59:30 被误判关闭。
    if st == 0 and ed >= 1439 then return true end
    local t=nowTime(); local cur=t.hour*60+t.min
    if ed >= st then return cur >= st and cur <= ed end
    return cur >= st or cur <= ed
end
function M.IsScheduledToday(act)
    if not act then return false end
    local wd = weekdayCN()
    return (act.weekday == nil) or act.weekday == 0 or act.weekday == wd
end
function M.GetActivity(activityId) return ActivityData.FindActivity(activityId) end

function M.GetActivityType(act)
    if not act then return "timed" end
    if act.reset == "daily" then return "daily" end
    if act.reset == "weekly" then return "weekly" end
    if act.reset == "timed" then return "timed" end
    if act.weekday ~= nil and act.weekday ~= 0 then return "weekly" end
    if act.weekday ~= nil then return "timed" end
    return "daily"
end

local function getProgressBucket(p, act)
    local typ = M.GetActivityType(act)
    if typ == "weekly" then return p.activityData.weeklyProgress end
    return p.activityData.dailyProgress
end

local function getProgress(p, act)
    local bucket = getProgressBucket(p, act)
    bucket[act.id] = bucket[act.id] or { rounds = 0, status = "not_started" }
    return bucket[act.id]
end

function M.GetActivityStatus(act, p)
    if not act then return "ended" end
    p = p or PlayerData.GetPlayer()
    if p then M.CheckDailyReset(p); M.CheckWeeklyReset(p) end
    local typ = M.GetActivityType(act)
    local prog = p and getProgress(p, act) or { rounds = 0 }
    local rounds = prog.rounds or 0
    local maxRounds = act.maxRounds or (typ == "timed" and 1 or 1)
    if typ ~= "daily" and not M.IsScheduledToday(act) then return "not_started" end
    if not M.IsInTimeWindow(act) then
        if rounds >= maxRounds then return "completed" end
        return "not_started"
    end
    if rounds >= maxRounds then return "completed" end
    if prog.canClaim then return "can_claim" end
    return "active"
end

function M.GetSchedule(dateTable)
    local result = {}
    local wd = dateTable and (dateTable.wday==1 and 7 or dateTable.wday-1) or weekdayCN()
    local function add(list, typ)
        for _, a in ipairs(list or {}) do
            if typ == "daily" or a.weekday == 0 or a.weekday == wd then
                local e = {}; for k,v in pairs(a) do e[k]=v end
                e.type = typ; e.isActive = M.IsInTimeWindow(a) and (typ=="daily" or M.IsScheduledToday(a))
                table.insert(result, e)
            end
        end
    end
    add(ActivityData.DailyActivities, "daily")
    add(ActivityData.WeeklyActivities, "weekly")
    add(ActivityData.TimedActivities, "timed")
    table.sort(result, function(a,b) return parseMin(a.startTime) < parseMin(b.startTime) end)
    return result
end
function M.GetActiveActivities()
    local r={}; for _,a in ipairs(M.GetSchedule()) do if a.isActive then table.insert(r,a) end end; return r
end

local function evalFormula(expr, ctx)
    if type(expr)=="number" then return expr end
    if type(expr)~="string" then return 0 end
    local env = { level=ctx.level or 1, round=ctx.round or 1, floor=ctx.floor or 1, win=ctx.win and true or false, math=math, floor=math.floor, min=math.min, max=math.max }
    local f = nil
    if loadstring then
        f = loadstring("return "..expr)
        if f and setfenv then setfenv(f, env) end
    elseif load then
        f = load("return "..expr, "rewardFormula", "t", env)
    end
    if not f then return tonumber(expr) or 0 end
    local ok, val = pcall(f)
    if ok and type(val)=="number" then return math.floor(val) end
    return 0
end
function M.CalcReward(act, round, extra)
    if not act then return {} end
    local p = PlayerData.GetPlayer() or {}
    local formula = act.rewardFormula or act.singleReward or act.rewards or {}
    if formula.join then formula = formula.join end
    local ctx = extra or {}; ctx.level=p.level or 1; ctx.round=round or 1
    ctx.floor = ctx.floor or p.tongtianFloor or 1
    local reward = {}
    for k,v in pairs(formula) do
        if type(v)=="table" then reward[k]=v else reward[k]=evalFormula(v, ctx) end
    end
    return reward
end

local function addItemReward(item, count)
    local tmpl = ItemData.GetItemTemplate(item.id) or item
    if not tmpl then return false, "道具不存在:" .. tostring(item and item.id) end
    local obj = {}
    for k,v in pairs(tmpl) do obj[k] = v end
    obj.id = obj.id or item.id
    obj.name = item.name or obj.name or obj.id
    obj.type = obj.type or item.type or "material"
    obj.count = count or item.count or 1
    local InventoryManager=require "Systems.InventoryManager"
    return InventoryManager.AddItem(obj, obj.count)
end

local function grantReward(p, reward)
    reward = reward or {}
    ensureMoney(p)
    if reward.exp and reward.exp>0 then PlayerData.AddExp(p, reward.exp) end
    if reward.silver and reward.silver>0 then p.money.silver=(p.money.silver or 0)+reward.silver end
    if reward.copper and reward.copper>0 then p.money.copper=(p.money.copper or 0)+reward.copper end
    if reward.gold and reward.gold>0 then p.money.gold=(p.money.gold or 0)+reward.gold end
    if reward.dao and reward.dao>0 then p.daoXing=(p.daoXing or 0)+reward.dao end
    local guildCoin = reward.guildCoin or reward.contribution
    if guildCoin and guildCoin>0 then p.guildContribution=(p.guildContribution or 0)+guildCoin; if p.guildInfo then p.guildInfo.contribution=(p.guildInfo.contribution or 0)+guildCoin end; AchievementManager.UpdateStat("guildContribution", guildCoin) end
    if reward.honor and reward.honor>0 then p.honor=(p.honor or 0)+reward.honor end
    if reward.arenaScore and reward.arenaScore ~= 0 then p.arenaScore=(p.arenaScore or 0)+reward.arenaScore end
    if reward.towerToken and reward.towerToken>0 then p.towerToken=(p.towerToken or 0)+reward.towerToken end
    if reward.materialBox and reward.materialBox>0 then
        addItemReward({ id="mat_core", count=reward.materialBox, type="material" }, reward.materialBox)
    end
    if reward.items then
        for _,it in ipairs(reward.items) do
            if it and it.id and (it.count or 1) > 0 then addItemReward(it, it.count or 1) end
        end
    end
end

local function updateQuestProgress(act, count)
    count = count or 1
    pcall(QuestManager.UpdateProgress, "activity", act.id, count)
    pcall(QuestManager.UpdateProgress, "activity", "any", count)
    if act.id == "daily_jingji" then pcall(QuestManager.UpdateProgress, "arena", "any", count) end
    if act.id == "daily_bangpai" then pcall(QuestManager.UpdateProgress, "guild", "any", count) end
end

function M.GetDailyActivityProgress(activityId)
    local p=PlayerData.GetPlayer(); if not p then return 0,0 end; M.CheckDailyReset(p); M.CheckWeeklyReset(p)
    local act=M.GetActivity(activityId); if not act then return 0,0 end
    local prog=getProgress(p, act)
    return prog.rounds or 0, act.maxRounds or 0
end
function M.CanJoinActivity(activityId)
    local p=PlayerData.GetPlayer(); if not p then return false,"无角色数据" end; M.CheckDailyReset(p); M.CheckWeeklyReset(p)
    local act=M.GetActivity(activityId); if not act then return false,"活动不存在" end
    if (p.level or 1) < (act.minLevel or 1) then return false,"需要"..(act.minLevel or 1).."级" end
    if act.maxLevel and (p.level or 1) > act.maxLevel then return false,"超过"..act.maxLevel.."级，请参加更高阶活动" end
    local typ = M.GetActivityType(act)
    if typ ~= "daily" and not M.IsScheduledToday(act) then return false,"活动今日未开启" end
    if not M.IsInTimeWindow(act) then return false,"不在活动时间" end
    local prog = getProgress(p, act)
    if act.maxRounds and (prog.rounds or 0) >= act.maxRounds then prog.status = "completed"; return false,"今日已完成所有轮次" end
    prog.status = "active"
    return true,""
end
function M.CompleteActivityRound(activityId, extra)
    local p=PlayerData.GetPlayer(); if not p then return false,"无角色数据" end; M.CheckDailyReset(p); M.CheckWeeklyReset(p)
    local ok,msg=M.CanJoinActivity(activityId); if not ok then return false,msg end
    local act=M.GetActivity(activityId)
    local prog=getProgress(p, act); local nextRound=(prog.rounds or 0)+1
    local reward=M.CalcReward(act,nextRound,extra); grantReward(p,reward)
    prog.rounds=nextRound; prog.lastTime=activityTimestamp(); prog.status = (act.maxRounds and nextRound >= act.maxRounds) and "completed" or "active"
    local score=act.score or 1; p.activityData.totalScore=(p.activityData.totalScore or 0)+score; p.activityData.todayScore=(p.activityData.todayScore or 0)+score
    table.insert(p.activityData.history,1,{id=activityId,name=act.name,round=nextRound,reward=reward,time=activityTimestamp()})
    while #p.activityData.history>50 do table.remove(p.activityData.history) end
    updateQuestProgress(act, 1)
    if (p.activityData.todayScore or 0) >= 100 then AchievementManager.UpdateStat("dailyScore100", 1) end
    PlayerData.Save(); return true,"完成一轮"..act.name.."！"
end
function M.AutoCompleteRounds(activityId, targetRounds)
    local p=PlayerData.GetPlayer(); if not p then return false,"无角色数据" end; M.CheckDailyReset(p); M.CheckWeeklyReset(p)
    local ok,msg=M.CanJoinActivity(activityId); if not ok then return false,msg end
    local act=M.GetActivity(activityId)
    local prog=getProgress(p, act)
    local left=(act.maxRounds or 1)-(prog.rounds or 0); local n=math.min(left, targetRounds or left)
    if n<=0 then return false,"今日已完成" end
    local total={exp=0,silver=0,copper=0,gold=0,dao=0,guildCoin=0,honor=0,arenaScore=0,towerToken=0,materialBox=0}
    for i=1,n do local r=M.CalcReward(act,(prog.rounds or 0)+i); for k,v in pairs(r) do if type(v)=="number" then total[k]=(total[k] or 0)+v end end end
    grantReward(p,total); prog.rounds=(prog.rounds or 0)+n; prog.lastTime=activityTimestamp(); prog.status = (prog.rounds >= (act.maxRounds or 1)) and "completed" or "active"
    local score=(act.score or 1)*n; p.activityData.totalScore=(p.activityData.totalScore or 0)+score; p.activityData.todayScore=(p.activityData.todayScore or 0)+score
    updateQuestProgress(act, n)
    if (p.activityData.todayScore or 0) >= 100 then AchievementManager.UpdateStat("dailyScore100", 1) end
    PlayerData.Save(); return true,"完成了"..n.."轮"..act.name
end
function M.GetActivityListWithProgress()
    local p=PlayerData.GetPlayer(); if not p then return {} end; M.CheckDailyReset(p); M.CheckWeeklyReset(p)
    local result={}
    for _,act in ipairs(M.GetSchedule()) do
        local prog=getProgress(p, act)
        local status=M.GetActivityStatus(act, p)
        local levelOk=(p.level or 1)>=(act.minLevel or 1) and (not act.maxLevel or (p.level or 1)<=act.maxLevel)
        local canDo=levelOk and status=="active"
        table.insert(result,{id=act.id,name=act.name,desc=act.desc,type=act.type or M.GetActivityType(act),icon=act.icon,isActive=status=="active",status=status,startTime=act.startTime,endTime=act.endTime,timeDesc=act.timeDesc,minLevel=act.minLevel,maxLevel=act.maxLevel,current=prog.rounds or 0,maxRounds=act.maxRounds or 1,canDo=canDo,score=act.score or 0,mode=act.mode})
    end
    return result
end
function M.JoinTimedActivity(activityId)
    local p=PlayerData.GetPlayer(); if not p then return false,"无角色数据" end; M.CheckDailyReset(p); M.CheckWeeklyReset(p)
    local ok,msg=M.CanJoinActivity(activityId); if not ok then return false,msg end
    local act=M.GetActivity(activityId); local key=activityId..":"..today()
    if p.activityData.timedClaims[key] then return false,"今日已参与" end
    p.activityData.timedClaims[key]=true
    local prog=getProgress(p, act); prog.rounds=(prog.rounds or 0)+1; prog.status="completed"; prog.lastTime=activityTimestamp()
    grantReward(p,M.CalcReward(act,1)); updateQuestProgress(act, 1); PlayerData.Save()
    return true,"参与"..act.name.."成功"
end
function M.GetTotalScore() local p=PlayerData.GetPlayer(); if not p then return 0 end; M.CheckDailyReset(p); return p.activityData.todayScore or 0 end
function M.GetLifetimeScore() local p=PlayerData.GetPlayer(); if not p then return 0 end; M.EnsureData(p); return p.activityData.totalScore or 0 end
function M.GetScoreRewards() return {{score=50,name="活跃学徒",rewards={exp=20000,silver=50000,items={{id="potion_hp_s",count=5}}},tier=1},{score=100,name="活跃弟子",rewards={exp=50000,silver=100000,items={{id="mat_iron",count=10}}},tier=2},{score=150,name="活跃高手",rewards={exp=100000,silver=200000,items={{id="mat_core",count=5}}},tier=3},{score=200,name="活跃宗师",rewards={exp=200000,silver=500000,items={{id="mat_spirit",count=3}}},tier=4},{score=300,name="活跃传说",rewards={exp=500000,silver=1000000,items={{id="mat_essence",count=2}}},tier=5}} end
function M.ClaimScoreReward(tier)
    local p=PlayerData.GetPlayer(); if not p then return false,"无角色数据" end; M.CheckDailyReset(p)
    local target=nil; for _,r in ipairs(M.GetScoreRewards()) do if r.tier==tier then target=r end end
    if not target then return false,"奖励不存在" end
    if (p.activityData.todayScore or 0)<target.score then return false,"今日活跃度不足"..target.score end
    if p.activityData.claimedRewards[tostring(tier)] then return false,"该宝箱已领取" end
    grantReward(p,target.rewards); p.activityData.claimedRewards[tostring(tier)]=true; PlayerData.Save(); return true,"领取"..target.name.."宝箱成功！"
end
function M.IsRewardClaimed(tier) local p=PlayerData.GetPlayer(); if not p then return false end; M.CheckDailyReset(p); return p.activityData.claimedRewards[tostring(tier)] or false end
return M

-- ============================================================================
-- ActivityData.lua - 活动系统数据定义（问道端游风格完整表）
-- ============================================================================

local M = {}

M.DailyActivities = {
    { id = "daily_chubao", name = "除暴任务", desc = "组队清剿城外恶霸，获得经验和道行", icon = "nav_battle.png", minLevel = 20, maxLevel = 40, maxRounds = 20, timeDesc = "全天", startTime = "00:00", endTime = "23:59", mode = "team", reset = "daily", rewardFormula = { exp = "level*level*8+round*120", silver = "level*500", dao = "2+floor(level/20)" }, score = 5 },
    { id = "daily_xiangyao", name = "降妖任务", desc = "降服妖魔，经典400轮刷道核心日常", icon = "nav_battle.png", minLevel = 40, maxLevel = 80, maxRounds = 400, timeDesc = "全天", startTime = "00:00", endTime = "23:59", mode = "team", reset = "daily", rewardFormula = { exp = "level*level*10+round*80", silver = "level*300", dao = "5+floor(level/10)" }, score = 1 },
    { id = "daily_shimen", name = "师门任务", desc = "完成师尊委托，稳定经验金钱奖励", icon = "nav_book.png", minLevel = 10, maxRounds = 20, timeDesc = "全天", startTime = "00:00", endTime = "23:59", mode = "solo", reset = "daily", rewardFormula = { exp = "level*level*12+round*200", silver = "level*800", contribution = 0 }, score = 5 },
    { id = "daily_yabiao", name = "押镖任务", desc = "护送镖车到达目标地点", icon = "nav_char.png", minLevel = 30, maxRounds = 3, timeDesc = "12:00-23:00", startTime = "12:00", endTime = "23:00", mode = "solo", reset = "daily", rewardFormula = { exp = "level*level*15", silver = "level*5000", copper = "level*20000" }, score = 5 },
    { id = "daily_xiuxing", name = "修行任务", desc = "组队静修并触发修行战斗", icon = "nav_pet.png", minLevel = 30, maxRounds = 60, timeDesc = "全天", startTime = "00:00", endTime = "23:59", mode = "team", reset = "daily", rewardFormula = { exp = "level*level*6", dao = "1+floor(level/30)" }, score = 1 },
    { id = "daily_paohuan", name = "跑环任务", desc = "连续完成寻人、收集、战斗等环任务", icon = "nav_book.png", minLevel = 60, maxRounds = 100, timeDesc = "全天", startTime = "00:00", endTime = "23:59", mode = "solo", reset = "daily", rewardFormula = { exp = "level*level*20+round*500", silver = "level*1000", itemRate = 0.05 }, score = 1 },
    { id = "daily_tongtian", name = "通天塔", desc = "逐层挑战守卫，获取装备和材料", icon = "nav_skill.png", minLevel = 50, maxRounds = 1, timeDesc = "全天", startTime = "00:00", endTime = "23:59", mode = "solo", reset = "daily", rewardFormula = { exp = "level*level*30", silver = "level*3000", towerToken = "floor/5" }, score = 5 },
    { id = "daily_fuben", name = "日常副本", desc = "兰若寺、黑风洞、烈火涧等副本挑战", icon = "nav_battle.png", minLevel = 35, maxRounds = 3, timeDesc = "全天", startTime = "00:00", endTime = "23:59", mode = "team", reset = "daily", rewardFormula = { exp = "level*level*25", silver = "level*2500", materialBox = 1 }, score = 5 },
    { id = "daily_bangpai", name = "帮派任务", desc = "完成帮派巡逻、建设、捐献与挑战", icon = "nav_friend.png", minLevel = 30, maxRounds = 10, timeDesc = "全天", startTime = "00:00", endTime = "23:59", mode = "solo", reset = "daily", rewardFormula = { exp = "level*level*10", silver = "level*1000", guildCoin = 100 }, score = 5 },
    { id = "daily_jingji", name = "竞技切磋", desc = "每日竞技场挑战", icon = "nav_battle.png", minLevel = 30, maxRounds = 10, timeDesc = "全天", startTime = "00:00", endTime = "23:59", mode = "solo", reset = "daily", rewardFormula = { exp = "level*level*5", honor = 20, arenaScore = "win and 30 or -10" }, score = 5 },
    { id = "daily_shanggu", name = "上古妖王", desc = "整点刷新妖王挑战", icon = "nav_battle.png", minLevel = 70, maxRounds = 5, timeDesc = "整点", startTime = "10:00", endTime = "23:00", mode = "team", reset = "daily", rewardFormula = { exp = "level*level*40", silver = "level*5000", equipRate = 0.10 }, score = 5 },
    { id = "daily_boss", name = "世界BOSS", desc = "定时世界BOSS挑战", icon = "nav_battle.png", minLevel = 80, maxRounds = 2, timeDesc = "20:00-22:00", startTime = "20:00", endTime = "22:00", mode = "team", reset = "daily", rewardFormula = { exp = "level*level*60", silver = "level*8000", rareDropRate = 0.03 }, score = 5 },
}

M.WeeklyActivities = {
    { id = "weekly_shidao", name = "试道大会", desc = "PVP竞技，争夺道行排名", weekday = 7, startTime = "20:00", endTime = "21:00", minLevel = 60, rewards = { join = { exp = "level*level*50", silver = "level*5000" }, rank1 = { gold = 500, title = "试道大会冠军" } } },
    { id = "weekly_guildwar", name = "帮派争霸战", desc = "帮派之间的大规模对决", weekday = 6, startTime = "20:00", endTime = "21:00", minLevel = 50, rewards = { join = { exp = "level*level*50", silver = "level*5000" }, rank1 = { gold = 500, title = "帮派争霸战冠军" } } },
    { id = "weekly_hai_dao", name = "海盗入侵", desc = "周末限时刷怪活动", weekday = 6, startTime = "14:00", endTime = "15:00", minLevel = 40, rewards = { join = { exp = "level*level*50", silver = "level*5000" }, rank1 = { gold = 500, title = "海盗入侵冠军" } } },
    { id = "weekly_qunxing", name = "群星聚会", desc = "经验翻倍活动", weekday = 5, startTime = "19:00", endTime = "20:00", minLevel = 30, rewards = { join = { exp = "level*level*50", silver = "level*5000" }, rank1 = { gold = 500, title = "群星聚会冠军" } } },
}

M.TimedActivities = {
    { id = "timed_dati", name = "答题活动", desc = "修仙知识问答", weekday = 0, startTime = "12:00", endTime = "12:30", minLevel = 10, rewards = { exp = "level*level*30", silver = "level*3000" } },
    { id = "timed_shouwei", name = "守卫天墉城", desc = "防守怪物攻城", weekday = 0, startTime = "19:00", endTime = "19:30", minLevel = 30, rewards = { exp = "level*level*30", silver = "level*3000" } },
    { id = "timed_boss_qiongqi", name = "世界BOSS-穷奇", desc = "击败穷奇获得丰厚奖励", weekday = 0, startTime = "20:00", endTime = "21:00", minLevel = 80, rewards = { exp = "level*level*30", silver = "level*3000" } },
    { id = "timed_boss_taowu", name = "世界BOSS-梼杌", desc = "击败梼杌获得稀有装备", weekday = 0, startTime = "21:00", endTime = "22:00", minLevel = 100, rewards = { exp = "level*level*30", silver = "level*3000" } },
    { id = "timed_boss_yinglong", name = "世界BOSS-应龙", desc = "周末神兽掉落", weekday = 6, startTime = "21:00", endTime = "22:00", minLevel = 120, rewards = { exp = "level*level*30", silver = "level*3000" } },
}

local function parseMin(t) local h,m = string.match(t or "00:00", "(%d+):(%d+)"); return (tonumber(h) or 0)*60+(tonumber(m) or 0) end
local function isInTime(act, currentMin)
    if not act or not act.startTime or not act.endTime then return true end
    local st, ed = parseMin(act.startTime), parseMin(act.endTime)
    if st == 0 and ed >= 1439 then return true end
    if ed >= st then return currentMin >= st and currentMin <= ed end
    return currentMin >= st or currentMin <= ed
end
function M.GetTodaysActivities()
    local now = os.date("*t"); local currentMin = now.hour * 60 + now.min; local weekday = now.wday == 1 and 7 or now.wday - 1; local result = {}
    for _, act in ipairs(M.DailyActivities) do local e={}; for k,v in pairs(act) do e[k]=v end; e.isActive=isInTime(act,currentMin); table.insert(result, e) end
    for _, list in ipairs({M.WeeklyActivities, M.TimedActivities}) do for _, act in ipairs(list) do if act.weekday == 0 or act.weekday == weekday then local e={}; for k,v in pairs(act) do e[k]=v end; e.isActive = isInTime(act,currentMin); table.insert(result, e) end end end
    return result
end
function M.FindActivity(id) for _, list in ipairs({M.DailyActivities, M.WeeklyActivities, M.TimedActivities}) do for _, a in ipairs(list) do if a.id == id then return a end end end return nil end
return M

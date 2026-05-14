-- ============================================================================
-- ArenaData.lua - 竞技场数据定义（问道端游风格）
-- ============================================================================
local M = {}
M.Ranks = {
    { id = "bronze", name = "青铜", minScore = 0, maxScore = 799, title = "初入竞技", color = {120, 110, 80, 255}, icon = "rank_bronze", dailyReward = { silver = 50000, honor = 50 }, seasonReward = { silver = 500000, gold = 0, title = "初入竞技" } },
    { id = "silver", name = "白银", minScore = 800, maxScore = 1599, title = "竞技好手", color = {145, 130, 105, 255}, icon = "rank_silver", dailyReward = { silver = 100000, honor = 100 }, seasonReward = { silver = 1000000, gold = 50, title = "竞技好手" } },
    { id = "gold", name = "黄金", minScore = 1600, maxScore = 2399, title = "黄金战将", color = {170, 150, 130, 255}, icon = "rank_gold", dailyReward = { silver = 150000, honor = 150 }, seasonReward = { silver = 1500000, gold = 100, title = "黄金战将" } },
    { id = "diamond", name = "钻石", minScore = 2400, maxScore = 3599, title = "钻石尊者", color = {195, 170, 155, 255}, icon = "rank_diamond", dailyReward = { silver = 200000, honor = 200 }, seasonReward = { silver = 2000000, gold = 150, title = "钻石尊者" } },
    { id = "king", name = "王者", minScore = 3600, maxScore = 999999, title = "竞技王者", color = {220, 190, 180, 255}, icon = "rank_king", dailyReward = { silver = 250000, honor = 250 }, seasonReward = { silver = 2500000, gold = 200, title = "竞技王者" } },
}
M.DailyConfig = { maxChallenges = 10, buyChallengeGold = 20, winScore = 30, loseScore = -10, drawScore = 5, streakBonus = 5, maxStreak = 10, seasonDays = 14 }
M.NPCOpponents = {
    { id = "arena_npc_01", name = "竞技道友1", level = 15, element = (1%5==0 and "EARTH" or 1%5==1 and "GOLD" or 1%5==2 and "WOOD" or 1%5==3 and "WATER" or "FIRE"), power = 280, stats = { maxHp = 2700, attack = 240, defense = 120, speed = 36 } },
    { id = "arena_npc_02", name = "竞技道友2", level = 25, element = (2%5==0 and "EARTH" or 2%5==1 and "GOLD" or 2%5==2 and "WOOD" or 2%5==3 and "WATER" or "FIRE"), power = 820, stats = { maxHp = 4500, attack = 400, defense = 200, speed = 42 } },
    { id = "arena_npc_03", name = "竞技道友3", level = 35, element = (3%5==0 and "EARTH" or 3%5==1 and "GOLD" or 3%5==2 and "WOOD" or 3%5==3 and "WATER" or "FIRE"), power = 1720, stats = { maxHp = 6300, attack = 560, defense = 280, speed = 48 } },
    { id = "arena_npc_04", name = "竞技道友4", level = 45, element = (4%5==0 and "EARTH" or 4%5==1 and "GOLD" or 4%5==2 and "WOOD" or 4%5==3 and "WATER" or "FIRE"), power = 2980, stats = { maxHp = 8100, attack = 720, defense = 360, speed = 54 } },
    { id = "arena_npc_05", name = "竞技道友5", level = 55, element = (5%5==0 and "EARTH" or 5%5==1 and "GOLD" or 5%5==2 and "WOOD" or 5%5==3 and "WATER" or "FIRE"), power = 4600, stats = { maxHp = 9900, attack = 880, defense = 440, speed = 60 } },
    { id = "arena_npc_06", name = "竞技道友6", level = 65, element = (6%5==0 and "EARTH" or 6%5==1 and "GOLD" or 6%5==2 and "WOOD" or 6%5==3 and "WATER" or "FIRE"), power = 6580, stats = { maxHp = 11700, attack = 1040, defense = 520, speed = 66 } },
    { id = "arena_npc_07", name = "竞技道友7", level = 75, element = (7%5==0 and "EARTH" or 7%5==1 and "GOLD" or 7%5==2 and "WOOD" or 7%5==3 and "WATER" or "FIRE"), power = 8920, stats = { maxHp = 13500, attack = 1200, defense = 600, speed = 72 } },
    { id = "arena_npc_08", name = "竞技道友8", level = 85, element = (8%5==0 and "EARTH" or 8%5==1 and "GOLD" or 8%5==2 and "WOOD" or 8%5==3 and "WATER" or "FIRE"), power = 11620, stats = { maxHp = 15300, attack = 1360, defense = 680, speed = 78 } },
    { id = "arena_npc_09", name = "竞技道友9", level = 95, element = (9%5==0 and "EARTH" or 9%5==1 and "GOLD" or 9%5==2 and "WOOD" or 9%5==3 and "WATER" or "FIRE"), power = 14680, stats = { maxHp = 17100, attack = 1520, defense = 760, speed = 84 } },
    { id = "arena_npc_10", name = "竞技道友10", level = 105, element = (10%5==0 and "EARTH" or 10%5==1 and "GOLD" or 10%5==2 and "WOOD" or 10%5==3 and "WATER" or "FIRE"), power = 18100, stats = { maxHp = 18900, attack = 1680, defense = 840, speed = 90 } },
    { id = "arena_npc_11", name = "竞技道友11", level = 115, element = (11%5==0 and "EARTH" or 11%5==1 and "GOLD" or 11%5==2 and "WOOD" or 11%5==3 and "WATER" or "FIRE"), power = 21880, stats = { maxHp = 20700, attack = 1840, defense = 920, speed = 96 } },
    { id = "arena_npc_12", name = "竞技道友12", level = 125, element = (12%5==0 and "EARTH" or 12%5==1 and "GOLD" or 12%5==2 and "WOOD" or 12%5==3 and "WATER" or "FIRE"), power = 26020, stats = { maxHp = 22500, attack = 2000, defense = 1000, speed = 102 } },
    { id = "arena_npc_13", name = "竞技道友13", level = 135, element = (13%5==0 and "EARTH" or 13%5==1 and "GOLD" or 13%5==2 and "WOOD" or 13%5==3 and "WATER" or "FIRE"), power = 30520, stats = { maxHp = 24300, attack = 2160, defense = 1080, speed = 108 } },
    { id = "arena_npc_14", name = "竞技道友14", level = 145, element = (14%5==0 and "EARTH" or 14%5==1 and "GOLD" or 14%5==2 and "WOOD" or 14%5==3 and "WATER" or "FIRE"), power = 35380, stats = { maxHp = 26100, attack = 2320, defense = 1160, speed = 114 } },
    { id = "arena_npc_15", name = "竞技道友15", level = 155, element = (15%5==0 and "EARTH" or 15%5==1 and "GOLD" or 15%5==2 and "WOOD" or 15%5==3 and "WATER" or "FIRE"), power = 40600, stats = { maxHp = 27900, attack = 2480, defense = 1240, speed = 120 } },
}
function M.GetRankByScore(score) if not score or score<0 then return M.Ranks[1] end; for _,v in ipairs(M.Ranks) do if score>=v.minScore and score<=v.maxScore then return v end end return M.Ranks[#M.Ranks] end
function M.GetNextRank(id) for i,v in ipairs(M.Ranks) do if v.id==id then return M.Ranks[i+1] end end return nil end
function M.GetDailyReward(id) for _,v in ipairs(M.Ranks) do if v.id==id then return v.dailyReward end end return nil end
function M.GetSeasonReward(id) for _,v in ipairs(M.Ranks) do if v.id==id then return v.seasonReward end end return nil end
function M.MatchOpponents(power) local res={}; for _,n in ipairs(M.NPCOpponents) do local ratio=n.power/math.max(power,1); if ratio>=0.5 and ratio<=2.0 then table.insert(res,n); if #res>=3 then return res end end end; for _,n in ipairs(M.NPCOpponents) do table.insert(res,n); if #res>=3 then break end end; return res end
return M

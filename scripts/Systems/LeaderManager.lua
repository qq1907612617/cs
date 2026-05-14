-- LeaderManager.lua - 掌门系统（全门派唯一老大）
-- 问道1:1：挑战现任掌门，真实战斗，胜者登顶
local PlayerData = require "Core.PlayerData"
local BattleManager = require "Battle.BattleManager"

local M = {}

M.CHALLENGE_LEVEL_REQ = 80
M.CHALLENGE_COST_COPPER = 100000
M.CHALLENGE_COST_SILVER = 500
M.HOLD_DAYS_MAX = 30

function M.InitNewCharacter(p)
    if not p then return end
    p.leaderData = p.leaderData or {
        challengeCount = 0,
        lastChallengeDate = "",
    }
end

M.LeaderStatues = {}

function M.RegisterStatue(element, playerName, level, combatPower, date)
    if not M.LeaderStatues[element] then
        M.LeaderStatues[element] = { playerName = playerName, level = level, combatPower = combatPower, date = date or os.time(), challengeWins = 0 }
    else
        M.LeaderStatues[element].playerName = playerName
        M.LeaderStatues[element].level = level
        M.LeaderStatues[element].combatPower = combatPower
        M.LeaderStatues[element].date = date or os.time()
    end
end

function M.GetLeader(element)
    return M.LeaderStatues[element]
end

function M.GetAllLeaders()
    return M.LeaderStatues
end

function M.CanChallenge(p, element)
    if not p then return false, "无角色数据" end
    M.InitNewCharacter(p)
    if p.level < M.CHALLENGE_LEVEL_REQ then return false, "需要" .. M.CHALLENGE_LEVEL_REQ .. "级" end
    if (p.money.copper or 0) < M.CHALLENGE_COST_COPPER then return false, "铜钱不足" end
    if (p.money.silver or 0) < M.CHALLENGE_COST_SILVER then return false, "银元宝不足" end
    local today = os.date("%Y%m%d")
    if p.leaderData.lastChallengeDate == today and (p.leaderData.challengeCount or 0) >= 1 then
        return false, "每天只能挑战1次"
    end
    return true, ""
end

function M.StartChallenge(p, element)
    local can, reason = M.CanChallenge(p, element)
    if not can then return false, reason end
    M.InitNewCharacter(p)
    p.money.copper = p.money.copper - M.CHALLENGE_COST_COPPER
    p.money.silver = p.money.silver - M.CHALLENGE_COST_SILVER
    local today = os.date("%Y%m%d")
    p.leaderData.lastChallengeDate = today
    p.leaderData.challengeCount = (p.leaderData.challengeCount or 0) + 1
    local currentLeader = M.LeaderStatues[element]
    local enemyLevel = currentLeader and currentLeader.level or math.min(p.level + 5, 150)

    -- 构建玩家战斗单位
    local SkillSystem = require "Systems.SkillSystem"
    local PetManager = require "Systems.PetManager"
    local playerUnit = {
        id = "player_" .. p.name, name = p.name, level = p.level,
        element = p.element or "GOLD", isPlayer = true, isPet = false,
        maxHp = p.maxHp or 1000, maxMp = p.maxMp or 500,
        hp = p.hp or p.maxHp or 1000, mp = p.mp or p.maxMp or 500,
        attack = p.attack or 50, defense = p.defense or 30,
        magicAtk = p.magicAtk or 50, magicDef = p.magicDef or 30,
        speed = p.speed or 30,
        critRate = p.critRate or 0.05, critDmg = p.critDmg or 1.5,
        skills = SkillSystem.BuildBattleSkills(p, p.element),
        buffs = {}, alive = true, defending = false,
    }
    local team = { playerUnit }
    local petUnit = PetManager.GetActivePetBattleUnit()
    if petUnit then table.insert(team, petUnit) end

    -- 构建掌门BOSS
    local leaderName = currentLeader and currentLeader.playerName or "前任掌门"
    local multiplier = 1.0 + (currentLeader and currentLeader.challengeWins or 0) * 0.05
    local bossUnit = {
        id = "leader_" .. element, name = leaderName, level = enemyLevel,
        element = element, isPlayer = false, isPet = false,
        maxHp = math.floor(8000 * multiplier), hp = math.floor(8000 * multiplier),
        maxMp = 1000, mp = 1000,
        attack = math.floor(150 * multiplier), defense = math.floor(80 * multiplier),
        magicAtk = math.floor(150 * multiplier), magicDef = math.floor(80 * multiplier),
        speed = math.floor(50 * multiplier),
        skills = {
            { id = "leader_skill_1", name = "掌门之力", type = "physical", power = 1.5, mpCost = 0, target = "single" },
            { id = "leader_skill_2", name = "门派绝技", type = "magic", power = 1.8, mpCost = 50, target = "single" },
        },
        buffs = {}, alive = true, defending = false,
    }

    BattleManager.StartBattle(team, {bossUnit}, "main_city", "leader_challenge")
    BattleManager.AddOnFinish(function(isVictory)
        if isVictory then
            M.OnVictory(p, element)
        else
            M.OnDefeat(p, element)
        end
        PlayerData.Save()
    end)

    return true, ""
end

function M.OnVictory(p, element)
    M.RegisterStatue(element, p.name, p.level, p.combatPower or 0, os.time())
    local expReward = 50000 + p.level * 1000
    local copperReward = 200000 + p.level * 2000
    local silverReward = 100 + p.level * 2
    p.exp = (p.exp or 0) + expReward
    p.money.copper = (p.money.copper or 0) + copperReward
    p.money.silver = (p.money.silver or 0) + silverReward
    PlayerData.RecalcCombat(p)
    PlayerData.Save()
    return "挑战掌门成功！成为" .. element .. "行门派新任掌门！获得经验+" .. expReward .. " 铜钱+" .. copperReward .. " 银元宝+" .. silverReward
end

function M.OnDefeat(p, element)
    return "挑战掌门失败，下次再来！"
end

function M.GetLeaderBonus(p)
    local bonus = { attack = 0, defense = 0, maxHp = 0, speed = 0 }
    if not p then return bonus end
    local leader = M.LeaderStatues[p.element]
    if leader and leader.playerName == p.name then
        local days = math.floor((os.time() - (leader.date or os.time())) / 86400) + 1
        local scale = math.min(1 + days * 0.02, 1.5)
        bonus.attack = math.floor(50 * scale)
        bonus.defense = math.floor(30 * scale)
        bonus.maxHp = math.floor(500 * scale)
    end
    return bonus
end

function M.GetInfo(p)
    if not p then return {} end
    M.InitNewCharacter(p)
    return p.leaderData
end

return M

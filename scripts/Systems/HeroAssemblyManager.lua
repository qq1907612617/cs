-- HeroAssemblyManager.lua - 英雄会系统（全服混合职业雕像挑战）
local PlayerData = require "Core.PlayerData"

local M = {}

M.LEVEL_REQ = 90
M.CHALLENGE_COST_COPPER = 200000
M.CHALLENGE_COST_SILVER = 1000

M.HeroTitles = {
    { id = "hero1", name = "小有名气", winReq = 1, atkBonus = 20, hpBonus = 200 },
    { id = "hero2", name = "声名远扬", winReq = 5, atkBonus = 50, hpBonus = 500 },
    { id = "hero3", name = "万人景仰", winReq = 15, atkBonus = 100, hpBonus = 1000 },
    { id = "hero4", name = "天下无双", winReq = 30, atkBonus = 200, hpBonus = 2000 },
    { id = "hero5", name = "绝世英雄", winReq = 50, atkBonus = 350, hpBonus = 3500 },
}

M.Statues = {}

function M.InitNewCharacter(p)
    if not p then return end
    p.money = p.money or { copper = 0, silver = 0 }
    p.heroData = p.heroData or {
        winCount = 0,
        currentTitle = "",
        challengeCount = 0,
        lastChallengeDate = "",
    }
end

function M.RegisterStatue(playerName, level, element, combatPower)
    local idx = #M.Statues + 1
    M.Statues[idx] = { playerName = playerName, level = level, element = element, combatPower = combatPower, date = os.time(), winCount = 0 }
    if #M.Statues > 20 then
        table.sort(M.Statues, function(a, b) return (a.combatPower or 0) > (b.combatPower or 0) end)
        M.Statues[21] = nil
    end
end

function M.GetStatues()
    table.sort(M.Statues, function(a, b) return (a.combatPower or 0) > (b.combatPower or 0) end)
    return M.Statues
end

function M.CanChallenge(p)
    if not p then return false, "无角色数据" end
    if p.level < M.LEVEL_REQ then return false, "需要" .. M.LEVEL_REQ .. "级" end
    if (p.money.copper or 0) < M.CHALLENGE_COST_COPPER then return false, "铜钱不足" end
    if (p.money.silver or 0) < M.CHALLENGE_COST_SILVER then return false, "银元宝不足" end
    local today = os.date("%Y%m%d")
    if p.heroData.lastChallengeDate == today and (p.heroData.challengeCount or 0) >= 1 then
        return false, "每天只能挑战1次"
    end
    return true, ""
end

function M.BuildEnemy(statue)
    if not statue then return nil end
    local scale = (statue.combatPower or 1000) / 1000
    return {
        id = "hero_statue_" .. statue.playerName,
        name = statue.playerName .. "的雕像",
        level = statue.level or 100,
        element = statue.element or "GOLD",
        isPlayer = false, isPet = false,
        maxHp = math.floor(5000 * scale), hp = math.floor(5000 * scale),
        maxMp = 800, mp = 800,
        attack = math.floor(300 * scale), defense = math.floor(150 * scale),
        magicAtk = math.floor(250 * scale), magicDef = math.floor(120 * scale),
        speed = 40 + (statue.level or 100),
        skills = {{ id = "skill_claw", name = "英雄一击", type = "physical", power = 1.6, mpCost = 0, target = "single" }},
        alive = true, defending = false,
    }
end

function M.OnVictory(p)
    local today = os.date("%Y%m%d")
    p.heroData.lastChallengeDate = today
    p.heroData.challengeCount = (p.heroData.challengeCount or 0) + 1
    p.money.copper = math.max(0, (p.money.copper or 0) - M.CHALLENGE_COST_COPPER)
    p.money.silver = math.max(0, (p.money.silver or 0) - M.CHALLENGE_COST_SILVER)
    p.heroData.winCount = (p.heroData.winCount or 0) + 1
    local wins = p.heroData.winCount
    local newTitle = ""
    for _, t in ipairs(M.HeroTitles) do
        if wins >= t.winReq then
            newTitle = t.name
        end
    end
    if newTitle ~= "" then
        p.heroData.currentTitle = newTitle
    end
    M.RegisterStatue(p.name, p.level, p.element, p.combatPower or 1000)
    local expReward = 80000 + p.level * 1500
    local copperReward = 300000 + p.level * 3000
    local silverReward = 200 + p.level * 3
    PlayerData.AddExp(p, expReward)
    p.money.copper = (p.money.copper or 0) + copperReward
    p.money.silver = (p.money.silver or 0) + silverReward
    PlayerData.RecalcCombat(p)
    PlayerData.Save()
    return true, "英雄会胜利！连胜" .. wins .. "场 称号:" .. (p.heroData.currentTitle or "无") .. " 经验+" .. expReward .. " 铜钱+" .. copperReward
end

function M.OnDefeat(p)
    local today = os.date("%Y%m%d")
    p.money.copper = math.max(0, (p.money.copper or 0) - M.CHALLENGE_COST_COPPER)
    p.money.silver = math.max(0, (p.money.silver or 0) - M.CHALLENGE_COST_SILVER)
    p.heroData.lastChallengeDate = today
    p.heroData.challengeCount = (p.heroData.challengeCount or 0) + 1
    PlayerData.Save()
    return "英雄会挑战失败！"
end

function M.GetHeroBonus(p)
    local bonus = { attack = 0, maxHp = 0 }
    if not p then return bonus end
    local wins = (p.heroData and p.heroData.winCount) or 0
    for _, t in ipairs(M.HeroTitles) do
        if wins >= t.winReq then
            bonus.attack = math.max(bonus.attack, t.atkBonus or 0)
            bonus.maxHp = math.max(bonus.maxHp, t.hpBonus or 0)
        end
    end
    return bonus
end

function M.GetInfo(p)
    if not p then return {} end
    M.InitNewCharacter(p)
    return p.heroData
end

return M

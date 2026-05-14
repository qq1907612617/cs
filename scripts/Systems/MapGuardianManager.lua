-- MapGuardianManager.lua - 地图守护神系统
local PlayerData = require "Core.PlayerData"

local M = {}

M.CHALLENGE_LEVEL_REQ = 60
M.CHALLENGE_COST_COPPER = 50000

M.GuardianMaps = {
    { mapId = "qingqiu_forest", mapName = "青丘森林", levelReq = 15, baseAtk = 100, baseDef = 60, baseHp = 1500 },
    { mapId = "longquan_cave", mapName = "龙泉洞窟", levelReq = 25, baseAtk = 150, baseDef = 80, baseHp = 2500 },
    { mapId = "yunmeng_swamp", mapName = "云梦沼泽", levelReq = 28, baseAtk = 200, baseDef = 100, baseHp = 3000 },
    { mapId = "jiange_falls", mapName = "剑阁瀑布", levelReq = 35, baseAtk = 250, baseDef = 120, baseHp = 4000 },
    { mapId = "poyun_temple", mapName = "破云古刹", levelReq = 42, baseAtk = 300, baseDef = 150, baseHp = 5000 },
    { mapId = "lingxu_peak", mapName = "灵虚峰", levelReq = 50, baseAtk = 350, baseDef = 180, baseHp = 6000 },
    { mapId = "minghai_coast", mapName = "鸣海海岸", levelReq = 55, baseAtk = 400, baseDef = 200, baseHp = 7000 },
    { mapId = "wangchuan_river", mapName = "忘川河", levelReq = 60, baseAtk = 500, baseDef = 250, baseHp = 9000 },
    { mapId = "yunmeng_tower", mapName = "云梦塔", levelReq = 60, baseAtk = 550, baseDef = 280, baseHp = 10000 },
    { mapId = "jiuxu_dungeon", mapName = "九虚秘境", levelReq = 80, baseAtk = 800, baseDef = 400, baseHp = 15000 },
    { mapId = "kunlun_mountain", mapName = "昆仑山脉", levelReq = 100, baseAtk = 1200, baseDef = 600, baseHp = 25000 },
}

M.Guardians = {}

function M.InitNewCharacter(p)
    if not p then return end
    p.guardianChallengeData = p.guardianChallengeData or {
        lastChallengeDate = "",
        challengeCount = 0,
        clearedMaps = {},
    }
end

function M.GetGuardian(mapId)
    return M.Guardians[mapId]
end

function M.SetGuardian(mapId, playerName, level, element, combatPower)
    M.Guardians[mapId] = { playerName = playerName, level = level, element = element, combatPower = combatPower, date = os.time() }
end

function M.CanChallenge(p, mapId)
    if not p then return false, "无角色数据" end
    M.InitNewCharacter(p)
    if p.level < M.CHALLENGE_LEVEL_REQ then return false, "需要" .. M.CHALLENGE_LEVEL_REQ .. "级" end
    if (p.money.copper or 0) < M.CHALLENGE_COST_COPPER then return false, "铜钱不足" end
    local mapCfg = nil
    for _, m in ipairs(M.GuardianMaps) do
        if m.mapId == mapId then mapCfg = m; break end
    end
    if not mapCfg then return false, "地图不存在" end
    if p.level < mapCfg.levelReq then return false, "需要" .. mapCfg.levelReq .. "级" end
    local today = os.date("%Y%m%d")
    if p.guardianChallengeData.lastChallengeDate == today and (p.guardianChallengeData.challengeCount or 0) >= 3 then
        return false, "每天最多挑战3次"
    end
    return true, ""
end

function M.BuildEnemy(p, mapId)
    local mapCfg = nil
    for _, m in ipairs(M.GuardianMaps) do
        if m.mapId == mapId then mapCfg = m; break end
    end
    if not mapCfg then return nil end
    local currentGuardian = M.Guardians[mapId]
    local lvScale
    if currentGuardian then
        lvScale = (currentGuardian.combatPower or 1000) / 1000
    else
        lvScale = 1 + (p.level - mapCfg.levelReq) * 0.02
    end
    lvScale = math.max(0.5, math.min(lvScale, 3))
    return {
        id = "guardian_spirit_" .. mapId,
        name = currentGuardian and (currentGuardian.playerName .. "的守护灵") or (mapCfg.mapName .. "守护灵"),
        level = currentGuardian and currentGuardian.level or p.level,
        element = currentGuardian and currentGuardian.element or "EARTH",
        isPlayer = false, isPet = false,
        maxHp = math.floor(mapCfg.baseHp * lvScale), hp = math.floor(mapCfg.baseHp * lvScale),
        maxMp = 500, mp = 500,
        attack = math.floor(mapCfg.baseAtk * lvScale), defense = math.floor(mapCfg.baseDef * lvScale),
        magicAtk = math.floor(mapCfg.baseAtk * 0.6 * lvScale), magicDef = math.floor(mapCfg.baseDef * 0.5 * lvScale),
        speed = 25 + p.level,
        skills = {{ id = "skill_claw", name = "守护之力", type = "physical", power = 1.4, mpCost = 0, target = "single" }},
        alive = true, defending = false,
    }
end

function M.OnVictory(p, mapId)
    local today = os.date("%Y%m%d")
    p.guardianChallengeData.lastChallengeDate = today
    p.guardianChallengeData.challengeCount = (p.guardianChallengeData.challengeCount or 0) + 1
    p.money.copper = math.max(0, (p.money.copper or 0) - M.CHALLENGE_COST_COPPER)
    M.SetGuardian(mapId, p.name, p.level, p.element, p.combatPower or 1000)
    if not p.guardianChallengeData.clearedMaps then p.guardianChallengeData.clearedMaps = {} end
    p.guardianChallengeData.clearedMaps[mapId] = true
    local expReward = 20000 + p.level * 500
    local copperReward = 100000 + p.level * 1500
    PlayerData.AddExp(p, expReward)
    p.money.copper = (p.money.copper or 0) + copperReward
    PlayerData.RecalcCombat(p)
    PlayerData.Save()
    return true, "成为" .. mapId .. "守护神！经验+" .. expReward .. " 铜钱+" .. copperReward
end

function M.OnDefeat(p)
    M.InitNewCharacter(p)
    local today = os.date("%Y%m%d")
    p.money.copper = math.max(0, (p.money.copper or 0) - M.CHALLENGE_COST_COPPER)
    p.guardianChallengeData.lastChallengeDate = today
    p.guardianChallengeData.challengeCount = (p.guardianChallengeData.challengeCount or 0) + 1
    PlayerData.Save()
    return "挑战守护神失败！"
end

function M.GetGuardianBonus(p)
    local bonus = { defense = 0, maxHp = 0 }
    if not p or not p.guardianChallengeData then return bonus end
    local clearedCount = 0
    if p.guardianChallengeData.clearedMaps then
        for _, _ in pairs(p.guardianChallengeData.clearedMaps) do
            clearedCount = clearedCount + 1
        end
    end
    bonus.defense = clearedCount * 15
    bonus.maxHp = clearedCount * 200
    return bonus
end

function M.GetInfo(p)
    if not p then return {} end
    M.InitNewCharacter(p)
    return p.guardianChallengeData
end

return M

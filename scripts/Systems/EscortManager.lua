-- ============================================================================
-- EscortManager.lua - 押镖护送系统（问道一比一）
-- 天墉城镖局接镖→护送镖车到目标地图→遭遇劫匪(真实战斗)→送达奖励
-- 每天3次，等级越高奖励越好
-- ============================================================================

local PlayerData = require "Core.PlayerData"
local BattleManager = require "Battle.BattleManager"
local MonsterData = require "Battle.MonsterData"
local PetManager = require "Systems.PetManager"
local ItemData = require "Systems.ItemData"

local M = {}

M.MAX_ESCORT_PER_DAY = 50

-- 镖车等级
M.ESCORT_LEVELS = {
    { name = "普通镖",  levelReq = 50, rewardMult = 1.0, desc = "天墉城→青丘森林", silverCost = 5000 },
    { name = "精铁镖",  levelReq = 50, rewardMult = 1.5, desc = "天墉城→灵虚峰",   silverCost = 15000 },
    { name = "黄金镖",  levelReq = 70, rewardMult = 2.5, desc = "天墉城→鸣海海岸", silverCost = 30000 },
    { name = "钻石镖",  levelReq = 90, rewardMult = 4.0, desc = "天墉城→昆仑山脉", silverCost = 60000 },
}

-- 押镖路线（目标地图）
M.ROUTES = {
    { mapId = "qingqiu_forest",  minLevel = 50 },
    { mapId = "lingxu_peak",     minLevel = 50 },
    { mapId = "minghai_coast",   minLevel = 70 },
    { mapId = "kunlun_mountain", minLevel = 90 },
}

function M.InitNewCharacter(p)
    if not p then return end
    p.escortData = p.escortData or {
        todayCount = 0,
        lastDate = "",
        totalEscorts = 0,
        inProgress = false,
        currentRoute = nil,
    }
end

function M.EnsureData(p)
    if not p then return end
    if not p.escortData then M.InitNewCharacter(p) end
    p.escortData.todayCount = p.escortData.todayCount or 0
    p.escortData.lastDate = p.escortData.lastDate or ""
    p.escortData.totalEscorts = p.escortData.totalEscorts or 0
    p.escortData.inProgress = p.escortData.inProgress or false
end

function M.CheckDailyReset(p)
    if not p then return end
    M.EnsureData(p)
    local today = os.date("%Y%m%d")
    if p.escortData.lastDate ~= today then
        p.escortData.todayCount = 0
        p.escortData.inProgress = false
        p.escortData.currentRoute = nil
        p.escortData.lastDate = today
        PlayerData.Save()
    end
end

--- 获取可接镖等级
function M.GetAvailableLevels(p)
    if not p then return {} end
    local result = {}
    for i, lvl in ipairs(M.ESCORT_LEVELS) do
        if p.level >= lvl.levelReq then
            table.insert(result, { index = i, cfg = lvl })
        end
    end
    return result
end

--- 接镖
function M.StartEscort(p, levelIdx)
    if not p then return false, "无角色数据" end
    M.EnsureData(p)
    M.CheckDailyReset(p)

    if (p.escortData.todayCount or 0) >= M.MAX_ESCORT_PER_DAY then
        return false, "今日押镖已完成（" .. M.MAX_ESCORT_PER_DAY .. "/" .. M.MAX_ESCORT_PER_DAY .. "）"
    end

    if p.escortData.inProgress then
        return false, "已有进行中的押镖"
    end

    local levelCfg = M.ESCORT_LEVELS[levelIdx]
    if not levelCfg then return false, "镖等级不存在" end
    if p.level < levelCfg.levelReq then return false, "需要" .. levelCfg.levelReq .. "级" end

    p.money = p.money or {}
    if (p.money.silver or 0) < levelCfg.silverCost then
        return false, "押金不足（需要" .. levelCfg.silverCost .. "银元宝）"
    end

    -- 选路线：镖等级与路线一一对应，避免高等级永远走第一条低级路线
    local route = M.ROUTES[levelIdx]
    if not route or p.level < (route.minLevel or levelCfg.levelReq) then return false, "没有适合的押镖路线" end

    p.money.silver = p.money.silver - levelCfg.silverCost
    p.escortData.inProgress = true
    p.escortData.currentRoute = {
        levelIdx = levelIdx,
        targetMap = route.mapId,
        banditCount = 0,
        maxBandits = math.random(2, 3),
    }

    PlayerData.Save()
    return true, "押镖开始！护送镖车前往" .. (route and route.mapId or "目标地图")
end

--- 遭遇劫匪战斗
function M.EncounterBandit(p)
    if not p then return false, "无角色数据" end
    M.EnsureData(p)
    if not p.escortData or not p.escortData.inProgress then
        return false, "没有进行中的押镖"
    end

    local route = p.escortData.currentRoute
    if not route then return false, "押镖路线异常" end
    route.banditCount = route.banditCount or 0
    route.maxBandits = route.maxBandits or 0
    if route.banditCount >= route.maxBandits then
        return M.SubmitEscort(p)
    end

    -- 生成劫匪
    local monsters = {}
    local mobCount = math.random(1, 2)
    for i = 1, mobCount do
        local mob = MonsterData.CreateMonster("mob_bandit", math.max(1, p.level + math.random(-2, 2)))
        if mob then
            mob.name = "劫匪头目"
            mob.maxHp = math.floor(mob.maxHp * 2)
            mob.hp = mob.maxHp
            table.insert(monsters, mob)
        end
    end
    if #monsters == 0 then return false, "无法生成劫匪" end

    local SkillSystem = require "Systems.SkillSystem"
    local playerUnit = {
        id = "player_" .. p.name, name = p.name, level = p.level,
        element = p.element, isPlayer = true, isPet = false,
        maxHp = p.maxHp or 1000, maxMp = p.maxMp or 500,
        hp = p.hp or p.maxHp, mp = p.mp or p.maxMp,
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

    local targetMap = route.targetMap
    BattleManager.StartBattle(team, monsters, targetMap, "escort")
    BattleManager.AddOnFinish(function(isVictory)
        if isVictory then
            route.banditCount = (route.banditCount or 0) + 1
            if route.banditCount >= route.maxBandits then
                M.SubmitEscort(p)
            else
                PlayerData.Save()
            end
        end
    end)

    return true, "遭遇劫匪！进入战斗！"
end

--- 提交镖车：击退足够劫匪后领取奖励并结束护送
function M.SubmitEscort(p)
    if not p then return false, "无角色数据" end
    M.EnsureData(p)
    if not p.escortData.inProgress or not p.escortData.currentRoute then
        return false, "没有进行中的押镖"
    end
    local route = p.escortData.currentRoute
    if (route.banditCount or 0) < (route.maxBandits or 0) then
        return false, "尚有劫匪未击退（" .. tostring(route.banditCount or 0) .. "/" .. tostring(route.maxBandits or 0) .. "）"
    end

    local levelCfg = M.ESCORT_LEVELS[route.levelIdx] or M.ESCORT_LEVELS[1]
    local exp = 1000 + (p.level or 1) * 30 * (levelCfg.rewardMult or 1)
    local silver = 2000 + (p.level or 1) * 40 * (levelCfg.rewardMult or 1)
    local dao = 3 + math.floor((p.level or 1) / 10 * (levelCfg.rewardMult or 1))

    PlayerData.AddExp(p, math.floor(exp))
    p.money = p.money or {}
    p.money.silver = (p.money.silver or 0) + math.floor(silver) + (levelCfg.silverCost or 0)
    p.daoXing = (p.daoXing or 0) + math.floor(dao)
    p.escortData.todayCount = (p.escortData.todayCount or 0) + 1
    p.escortData.totalEscorts = (p.escortData.totalEscorts or 0) + 1
    p.escortData.inProgress = false
    p.escortData.currentRoute = nil

    if math.random() < 0.15 then
        local InventoryManager = require "Systems.InventoryManager"
        local tpl = ItemData.GetItemTemplate("saint_crystal")
        InventoryManager.AddItem(tpl and {
            id = tpl.id, name = tpl.name, desc = tpl.desc, icon = tpl.icon,
            type = tpl.type or "material", quality = tpl.quality or 1,
            stackMax = tpl.stackMax or 99, sellPrice = tpl.sellPrice or 0, count = 1,
        } or { id = "saint_crystal", name = "圣水晶", type = "material", count = 1 }, 1)
    end

    PlayerData.Save()
    return true, "押镖完成！奖励已发放"
end

--- 抢劫/放弃镖车：按问道惩罚逻辑扣除押金并结束本轮
function M.RobEscort(p, robberId, robberName)
    if not p then return false, "无角色数据" end
    M.EnsureData(p)
    if not p.escortData.inProgress then return false, "没有可被抢劫的镖车" end
    p.escortData.inProgress = false
    p.escortData.currentRoute = nil
    p.escortData.todayCount = (p.escortData.todayCount or 0) + 1
    p.escortData.lastRobbedBy = { id = robberId, name = robberName, time = os.time() }
    PlayerData.Save()
    return true, "镖车被劫，押镖失败"
end

--- 获取押镖信息
function M.GetInfo(p)
    if not p then p = PlayerData.GetPlayer() end
    if not p then return {} end
    M.EnsureData(p)
    return {
        todayCount = p.escortData.todayCount or 0,
        maxPerDay = M.MAX_ESCORT_PER_DAY,
        totalEscorts = p.escortData.totalEscorts or 0,
        inProgress = p.escortData.inProgress or false,
        availableLevels = M.GetAvailableLevels(p),
        currentRoute = p.escortData.currentRoute,
    }
end

return M

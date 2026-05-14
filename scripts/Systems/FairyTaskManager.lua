-- ============================================================================
-- FairyTaskManager.lua - 仙界仙务系统（问道一比一）
-- 飞升后(130级+)在仙界接取仙务任务
-- 每日仙务：降服仙兽/采集仙草/仙宫巡查/仙界讨伐
-- 奖励：仙石(仙界货币)/仙界贡献/仙器材料
-- ============================================================================

local PlayerData = require "Core.PlayerData"
local BattleManager = require "Battle.BattleManager"
local MonsterData = require "Battle.MonsterData"
local PetManager = require "Systems.PetManager"

local M = {}

-- 仙务类型
M.FAIRY_TASKS = {
    {
        id = "fairy_beast", name = "降服仙兽", icon = "🐉",
        desc = "仙界出现狂暴仙兽，前去降服",
        levelReq = 130, mobId = "mob_wolf", mobLevelAdd = 3,
        reward = { xian_shi = 5, xian_gong = 3, exp = 50000, silver = 30000 },
    },
    {
        id = "fairy_herb", name = "采集仙草", icon = "🌿",
        desc = "去仙界采集稀有的万年仙草",
        levelReq = 132, mobId = "mob_fox", mobLevelAdd = 2,
        reward = { xian_shi = 3, xian_gong = 2, exp = 30000, silver = 20000 },
    },
    {
        id = "fairy_patrol", name = "仙宫巡查", icon = "🏛",
        desc = "巡查仙宫周边，击退入侵者",
        levelReq = 135, mobId = "mob_snake", mobLevelAdd = 4,
        reward = { xian_shi = 6, xian_gong = 4, exp = 60000, silver = 40000 },
    },
    {
        id = "fairy_crusade", name = "仙界讨伐", icon = "⚔",
        desc = "讨伐仙界叛军，维护仙界秩序",
        levelReq = 140, mobId = "mob_wolf", mobLevelAdd = 5,
        reward = { xian_shi = 10, xian_gong = 6, exp = 100000, silver = 60000 },
    },
}

M.MAX_TASKS_PER_DAY = 10

function M.InitNewCharacter(p)
    if not p then return end
    p.fairyData = p.fairyData or {
        xian_shi = 0,        -- 仙石（仙界货币）
        xian_gong = 0,       -- 仙界贡献
        tasksDone = 0,       -- 今日已做
        lastTaskDate = "",
        currentChain = 0,      -- 连续完成链数，端游仙务按轮奖励递增
        chainRound = 0,        -- 10次一轮
    }
end

function M.EnsureData(p)
    if not p then return end
    if not p.fairyData then M.InitNewCharacter(p) end
end

function M.CheckDailyReset(p)
    if not p then return end
    M.EnsureData(p)
    local today = os.date("%Y%m%d")
    if p.fairyData.lastTaskDate ~= today then
        p.fairyData.tasksDone = 0
        p.fairyData.lastTaskDate = today
        PlayerData.Save()
    end
end

--- 获取可接仙务列表
function M.GetAvailableTasks(p)
    if not p then return {} end
    M.EnsureData(p)
    M.CheckDailyReset(p)

    local result = {}
    for _, task in ipairs(M.FAIRY_TASKS) do
        if p.level >= task.levelReq then
            table.insert(result, task)
        end
    end
    return result
end

--- 接取仙务并进入战斗
function M.DoTask(p, taskId, onFinish)
    if not p then return false, "无角色数据" end
    M.EnsureData(p)
    M.CheckDailyReset(p)

    if (p.fairyData.tasksDone or 0) >= M.MAX_TASKS_PER_DAY then
        return false, "今日仙务已完成（" .. M.MAX_TASKS_PER_DAY .. "/" .. M.MAX_TASKS_PER_DAY .. "）"
    end

    local task = nil
    for _, t in ipairs(M.FAIRY_TASKS) do
        if t.id == taskId then task = t; break end
    end
    if not task then return false, "仙务不存在" end
    if p.level < task.levelReq then
        return false, "需要" .. task.levelReq .. "级"
    end

    -- 飞升检查
    if not p.ascendData or not p.ascendData.ascended then
        return false, "需要飞升后才能接取仙务"
    end

    -- 生成怪物
    local monsters = {}
    local mobLevel = math.max(1, p.level + task.mobLevelAdd)
    for i = 1, math.random(2, 3) do
        local mob = MonsterData.CreateMonster(task.mobId, mobLevel)
        if mob then
            mob.name = task.name .. "·" .. mob.name
            mob.maxHp = math.floor(mob.maxHp * 2.5)
            mob.hp = mob.maxHp
            mob.attack = math.floor(mob.attack * 1.8)
            table.insert(monsters, mob)
        end
    end
    if #monsters == 0 then return false, "无法生成仙务怪物" end

    -- 构建玩家
    local SkillSystem = require "Systems.SkillSystem"
    local playerUnit = {
        id = "player_" .. p.name, name = p.name, level = p.level,
        element = p.element, isPlayer = true, isPet = false,
        maxHp = p.maxHp or 1000, maxMp = p.maxMp or 500,
        hp = p.hp or (p.maxHp or 1000), mp = p.mp or (p.maxMp or 500),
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

    BattleManager.StartBattle(team, monsters, "fairy_realm", "fairy_task")
    BattleManager.AddOnFinish(function(isVictory)
        if isVictory then
            p.fairyData.tasksDone = (p.fairyData.tasksDone or 0) + 1
            p.fairyData.currentChain = (p.fairyData.currentChain or 0) + 1
            if p.fairyData.currentChain >= M.MAX_TASKS_PER_DAY then
                p.fairyData.chainRound = (p.fairyData.chainRound or 0) + 1
                p.fairyData.currentChain = 0
            end
            local chainBonus = 1 + math.floor(((p.fairyData.tasksDone or 1) - 1) / 2) * 0.1
            local r = task.reward
            p.fairyData.xian_shi = (p.fairyData.xian_shi or 0) + (r.xian_shi or 0)
            p.fairyData.xian_gong = (p.fairyData.xian_gong or 0) + (r.xian_gong or 0)
            PlayerData.AddExp(p, math.floor((r.exp or 0) * chainBonus))
            p.money = p.money or {}
            p.money.silver = (p.money.silver or 0) + math.floor((r.silver or 0) * chainBonus)
            if p.fairyData.tasksDone == M.MAX_TASKS_PER_DAY then
                local InventoryManager = require "Systems.InventoryManager"
                InventoryManager.AddItem({ id = "xian_ling_qi", name = "仙灵之气", type = "material", count = 5 })
            elseif math.random() < 0.25 then
                local InventoryManager = require "Systems.InventoryManager"
                InventoryManager.AddItem({ id = "xian_ling_qi", name = "仙灵之气", type = "material", count = 1 })
            end
            PlayerData.Save()
        end
    end)

    return true, "接取仙务：" .. task.name
end

--- 获取仙务信息
function M.GetInfo(p)
    if not p then p = PlayerData.GetPlayer() end
    if not p then return {} end
    M.EnsureData(p)
    return {
        xian_shi = p.fairyData.xian_shi or 0,
        xian_gong = p.fairyData.xian_gong or 0,
        tasksDone = p.fairyData.tasksDone or 0,
        currentChain = p.fairyData.currentChain or 0,
        chainRound = p.fairyData.chainRound or 0,
        maxTasks = M.MAX_TASKS_PER_DAY,
        available = M.GetAvailableTasks(p),
    }
end

return M

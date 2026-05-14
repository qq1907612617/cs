-- ============================================================================
-- DailyActivitySystem.lua - 日常活动系统（问道一比一·真实战斗）
-- 师门任务(10级起) / 除暴(20-39) / 降妖(40-80) / 伏魔(80+)
-- 八仙梦境(60+单人剧情) / 通天塔(70+单人爬塔)
-- 所有战斗走BattleManager真实战斗！不入战斗界面不结算
-- ============================================================================

local GameConfig = require "Config.GameConfig"
local PlayerData = require "Core.PlayerData"
local BattleManager = require "Battle.BattleManager"
local MonsterData = require "Battle.MonsterData"
local PetManager = require "Systems.PetManager"

local M = {}

-- ============================================================================
-- 师门任务（10级起，每天20轮）
-- ============================================================================
M.Shiji = {}

function M.Shiji.GetMaxCount()
    return 20
end

function M.Shiji.GetCount(p)
    return p.dailyShiji or 0
end

function M.Shiji.CanDo(p)
    if not p then return false end
    if p.level < 10 then return false, "10级开启师门任务" end
    local count = p.dailyShiji or 0
    if count >= 20 then return false, "今日师门已完成(20/20)" end
    return true
end

-- 师门任务类型
local SHIJI_TYPES = {
    { name = "送信", desc = "将信件送到指定NPC手中" },
    { name = "寻物", desc = "去野外收集师门所需的物品" },
    { name = "杀怪", desc = "清除师门派你消灭的怪物" },
    { name = "采集", desc = "采集师门所需的药材" },
}

-- 师门任务：随机生成，然后进入真实战斗（杀怪类型）
function M.Shiji.DoTask(p, onFinish)
    if not p then return false, "无角色数据" end
    local can, msg = M.Shiji.CanDo(p)
    if not can then return false, msg end
    p.money = p.money or {}

    p.dailyShiji = (p.dailyShiji or 0) + 1
    local taskType = SHIJI_TYPES[math.random(1, #SHIJI_TYPES)]

    if taskType.name == "杀怪" then
        -- 生成怪物，进入真实战斗
        local monsters = MonsterData.GenerateEncounter({
            { id = "mob_rabbit", rate = 0.5, level = { p.level - 2, p.level + 1 } },
            { id = "mob_fox", rate = 0.3, level = { p.level - 1, p.level + 2 } },
            { id = "mob_snake", rate = 0.2, level = { p.level, p.level + 2 } },
        }, p.level)

        if #monsters == 0 then return false, "无法生成战斗" end

        -- 构建玩家战斗单位
        local playerUnit = M.BuildPlayerBattleUnit(p)

        BattleManager.StartBattle({ playerUnit }, monsters, p.location.map or "starter_village", "shiji")
        BattleManager.AddOnFinish(function(isVictory)
            if isVictory then
                local exp = 50 + p.level * 15
                local skillExp = 2 + math.floor(p.level / 10)
                local silver = 100 + p.level * 20
                PlayerData.AddExp(p, exp)
                p.skillExp = (p.skillExp or 0) + skillExp
                p.money.silver = (p.money.silver or 0) + silver
                PlayerData.Save()
                M.OnBattleFinish("师门", string.format("经验+%d 潜能+%d 银元宝+%d (%d/20)", exp, skillExp, silver, p.dailyShiji))
            end
        end)
        return true, "师门杀怪任务开始！（" .. (p.dailyShiji or 1) .. "/20）"
    else
        -- 非战斗任务直接完成
        local exp = 40 + p.level * 12
        local skillExp = 1 + math.floor(p.level / 15)
        local silver = 80 + p.level * 15
        PlayerData.AddExp(p, exp)
        p.skillExp = (p.skillExp or 0) + skillExp
        p.money.silver = (p.money.silver or 0) + silver
        PlayerData.Save()
        return true, string.format("师门【%s】完成！经验+%d 潜能+%d 银元宝+%d (%d/20)", taskType.name, exp, skillExp, silver, p.dailyShiji)
    end
end

-- ============================================================================
-- 除暴（20-39级，20轮/天，杀强盗）
-- ============================================================================
M.Chubao = {}

function M.Chubao.GetMaxCount()
    return 20
end

function M.Chubao.CanDo(p)
    if not p then return false end
    if p.level < 20 then return false, "20级开启除暴任务" end
    if p.level > 39 then return false, "39级以上请做降妖任务" end
    local count = p.dailyChubao or 0
    if count >= 20 then return false, "今日除暴已完成(20/20)" end
    return true
end

function M.Chubao.DoTask(p, onFinish)
    if not p then return false, "无角色数据" end
    local can, msg = M.Chubao.CanDo(p)
    if not can then return false, msg end
    p.money = p.money or {}

    -- 生成强盗怪物
    local monsters = {}
    local count = math.random(1, 3)
    for i = 1, count do
        local mob = MonsterData.CreateMonster("mob_bandit", math.max(1, p.level - 2 + math.random(0, 3)))
        if mob then table.insert(monsters, mob) end
    end
    if #monsters == 0 then return false, "无法生成强盗" end

    p.dailyChubao = (p.dailyChubao or 0) + 1
    local playerUnit = M.BuildPlayerBattleUnit(p)

    BattleManager.StartBattle({ playerUnit }, monsters, p.location.map or "starter_village", "chubao")
    BattleManager.AddOnFinish(function(isVictory)
        if isVictory then
            local exp = 100 + p.level * 20
            local dao = 5 + math.floor(p.level / 5)
            local silver = 200 + p.level * 30
            PlayerData.AddExp(p, exp)
            M.AddDaoXing(p, dao)
            p.money.silver = (p.money.silver or 0) + silver
            -- 掉落道具
            if math.random() < 0.3 then
                local InventoryManager = require "Systems.InventoryManager"
                InventoryManager.AddItem({ id = "hp_potion_s", name = "小还魂丹", type = "consumable", count = 1 })
            end
            PlayerData.Save()
            M.OnBattleFinish("除暴", string.format("经验+%d 道行+%d 银元宝+%d (%d/20)", exp, dao, silver, p.dailyChubao))
        end
    end)
    return true, "除暴任务开始！消灭强盗！"
end

-- ============================================================================
-- 降妖（40-80级，20轮/天）
-- ============================================================================
M.Xiangyao = {}

function M.Xiangyao.GetMaxCount()
    return 20
end

function M.Xiangyao.CanDo(p)
    if not p then return false end
    if p.level < 40 then return false, "40级开启降妖任务" end
    if p.level > 80 then return false, "80级以上请做伏魔任务" end
    local count = p.dailyXiangyao or 0
    if count >= 20 then return false, "今日降妖已完成(20/20)" end
    return true
end

function M.Xiangyao.DoTask(p, onFinish)
    if not p then return false, "无角色数据" end
    local can, msg = M.Xiangyao.CanDo(p)
    if not can then return false, msg end
    p.money = p.money or {}

    local monsters = {}
    local count = math.random(2, 4)
    local mobIds = { "mob_wolf", "mob_snake", "mob_fox" }
    for i = 1, count do
        local id = mobIds[math.random(1, #mobIds)]
        local mob = MonsterData.CreateMonster(id, math.max(1, p.level - 1 + math.random(0, 3)))
        if mob then table.insert(monsters, mob) end
    end
    if #monsters == 0 then return false, "无法生成妖魔" end

    p.dailyXiangyao = (p.dailyXiangyao or 0) + 1
    local playerUnit = M.BuildPlayerBattleUnit(p)

    BattleManager.StartBattle({ playerUnit }, monsters, p.location.map or "main_city", "xiangyao")
    BattleManager.AddOnFinish(function(isVictory)
        if isVictory then
            local exp = 300 + p.level * 30
            local dao = 10 + math.floor(p.level / 4)
            local silver = 500 + p.level * 50
            PlayerData.AddExp(p, exp)
            M.AddDaoXing(p, dao)
            p.money.silver = (p.money.silver or 0) + silver
            if math.random() < 0.2 then
                local InventoryManager = require "Systems.InventoryManager"
                InventoryManager.AddItem({ id = "hp_potion_m", name = "中还魂丹", type = "consumable", count = 1 })
            end
            PlayerData.Save()
            M.OnBattleFinish("降妖", string.format("经验+%d 道行+%d 银元宝+%d (%d/20)", exp, dao, silver, p.dailyXiangyao))
        end
    end)
    return true, "降妖任务开始！消灭妖魔！"
end

-- ============================================================================
-- 伏魔（80级+，20轮/天）
-- ============================================================================
M.Fumo = {}

function M.Fumo.GetMaxCount()
    return 20
end

function M.Fumo.CanDo(p)
    if not p then return false end
    if p.level < 80 then return false, "80级开启伏魔任务" end
    local count = p.dailyFumo or 0
    if count >= 20 then return false, "今日伏魔已完成(20/20)" end
    return true
end

function M.Fumo.DoTask(p, onFinish)
    if not p then return false, "无角色数据" end
    local can, msg = M.Fumo.CanDo(p)
    if not can then return false, msg end
    p.money = p.money or {}

    local monsters = {}
    local count = math.random(3, 5)
    for i = 1, count do
        local mob = MonsterData.CreateMonster("mob_wolf", math.max(1, p.level + math.random(0, 4)))
        if mob then
            -- 伏魔怪物加强
            mob.attack = mob.attack * 1.3
            mob.maxHp = mob.maxHp * 1.5
            mob.hp = mob.maxHp
            table.insert(monsters, mob)
        end
    end
    if #monsters == 0 then return false, "无法生成恶鬼" end

    p.dailyFumo = (p.dailyFumo or 0) + 1
    local playerUnit = M.BuildPlayerBattleUnit(p)

    BattleManager.StartBattle({ playerUnit }, monsters, p.location.map or "main_city", "fumo")
    BattleManager.AddOnFinish(function(isVictory)
        if isVictory then
            local exp = 1000 + p.level * 50
            local dao = 20 + math.floor(p.level / 3)
            local silver = 1000 + p.level * 80
            PlayerData.AddExp(p, exp)
            M.AddDaoXing(p, dao)
            p.money.silver = (p.money.silver or 0) + silver
            if math.random() < 0.25 then
                local InventoryManager = require "Systems.InventoryManager"
                InventoryManager.AddItem({ id = "hp_potion_l", name = "大还魂丹", type = "consumable", count = 1 })
            end
            PlayerData.Save()
            M.OnBattleFinish("伏魔", string.format("经验+%d 道行+%d 银元宝+%d (%d/20)", exp, dao, silver, p.dailyFumo))
        end
    end)
    return true, "伏魔任务开始！消灭恶鬼！"
end

-- ============================================================================
-- 八仙梦境（60级+，每天1次，单人剧情）
-- ============================================================================
M.Baxian = {}

function M.Baxian.CanDo(p)
    if not p then return false end
    if p.level < 60 then return false, "60级开启八仙梦境" end
    if p.dailyBaxian then return false, "今日八仙梦境已完成" end
    return true
end

local BAXIAN_STAGES = {
    { name = "吕洞宾", desc = "帮助吕洞宾击退妖魔", bossId = "mob_wolf" },
    { name = "何仙姑", desc = "护卫何仙姑采集仙草", bossId = "mob_fox" },
    { name = "张果老", desc = "协助张果老降服灵兽", bossId = "mob_snake" },
    { name = "韩湘子", desc = "与韩湘子一起对抗魔音", bossId = "mob_wolf" },
    { name = "曹国舅", desc = "协助曹国舅守护宝库", bossId = "mob_wolf" },
    { name = "铁拐李", desc = "帮助铁拐李炼制仙丹", bossId = "mob_fox" },
    { name = "蓝采和", desc = "守护蓝采和采集百花", bossId = "mob_snake" },
    { name = "汉钟离", desc = "共同对抗最终魔头", bossId = "mob_wolf" },
}

function M.Baxian.DoTask(p, onFinish)
    if not p then return false, "无角色数据" end
    local can, msg = M.Baxian.CanDo(p)
    if not can then return false, msg end
    p.money = p.money or {}

    -- 随机选一个八仙梦境
    local stage = BAXIAN_STAGES[math.random(1, #BAXIAN_STAGES)]
    local monsters = {}

    -- 剧情怪物+最终BOSS
    for i = 1, math.random(2, 3) do
        local mob = MonsterData.CreateMonster(stage.bossId, math.max(1, p.level + math.random(0, 2)))
        if mob then
            mob.name = "梦境·" .. stage.name .. "的试炼"
            table.insert(monsters, mob)
        end
    end
    -- BOSS加强
    local boss = MonsterData.CreateMonster(stage.bossId, math.max(1, p.level + 3))
    if boss then
        boss.name = "梦境BOSS·" .. stage.name
        boss.maxHp = boss.maxHp * 2
        boss.hp = boss.maxHp
        boss.attack = boss.attack * 1.5
        table.insert(monsters, boss)
    end

    if #monsters == 0 then return false, "无法生成梦境" end

    p.dailyBaxian = true
    local playerUnit = M.BuildPlayerBattleUnit(p)
    -- 八仙允许带宠物
    local petUnit = PetManager.GetActivePetBattleUnit()
    local team = { playerUnit }
    if petUnit then table.insert(team, petUnit) end

    BattleManager.StartBattle(team, monsters, p.location.map or "main_city", "baxian")
    BattleManager.AddOnFinish(function(isVictory)
        if isVictory then
            local exp = 2000 + p.level * 60
            local dao = 30 + math.floor(p.level / 2)
            local silver = 2000 + p.level * 100
            PlayerData.AddExp(p, exp)
            M.AddDaoXing(p, dao)
            p.money.silver = (p.money.silver or 0) + silver
            -- 宠物武学奖励
            local activePet = PetManager.GetActivePet()
            if activePet then
                activePet.wuxue = (activePet.wuxue or 0) + 5
            end
            PlayerData.Save()
            M.OnBattleFinish("八仙梦境", string.format("经验+%d 道行+%d 银元宝+%d 宠物武学+5", exp, dao, silver))
        else
            p.dailyBaxian = false -- 失败可重试
            PlayerData.Save()
        end
    end)
    return true, "八仙梦境·" .. stage.name .. "开始！"
end

-- ============================================================================
-- 通天塔（70级+，已移至 TongtianManager.lua，入口在天墉城找通天塔守门人）
-- 此处保留兼容函数，委托给 TongtianManager
-- ============================================================================
M.Tongtian = {}

function M.Tongtian.CanDo(p)
    local TongtianManager = require "Systems.TongtianManager"
    local can, msg = TongtianManager.CanEnter(p)
    if not can then return false, msg end
    local info = TongtianManager.GetInfo(p)
    if info and info.dailyCleared then return false, "今日通天塔已完成" end
    return true
end

function M.Tongtian.GetFloor(p)
    local TongtianManager = require "Systems.TongtianManager"
    return TongtianManager.GetFloor(p)
end

function M.Tongtian.Reset(p)
    local TongtianManager = require "Systems.TongtianManager"
    TongtianManager.Reset(p)
end

-- ============================================================================
-- 公共辅助
-- ============================================================================

-- 构建玩家战斗单位（含师门技能+法宝）
function M.BuildPlayerBattleUnit(p)
    if not p then return nil end

    local SkillSystem = require "Systems.SkillSystem"
    local skills = SkillSystem.BuildBattleSkills(p, p.element)

    return {
        id        = "player_" .. p.name,
        name      = p.name,
        level     = p.level,
        element   = p.element,
        isPlayer  = true,
        isPet     = false,

        maxHp     = p.maxHp or 1000,
        maxMp     = p.maxMp or 500,
        hp        = p.hp or p.maxHp,
        mp        = p.mp or p.maxMp,
        attack    = p.attack or 50,
        defense   = p.defense or 30,
        magicAtk  = p.magicAtk or 50,
        magicDef  = p.magicDef or 30,
        speed     = p.speed or 30,
        critRate  = p.critRate or 0.05,
        critDmg   = p.critDmg or 1.5,
        allPhase  = p.phaseAllocated and (p.phaseAllocated.gold + p.phaseAllocated.wood + p.phaseAllocated.water + p.phaseAllocated.fire + p.phaseAllocated.earth) or 0,
        allResist = p.allResist or 0,
        allResistAbnormal = p.allResistAbnormal or 0,

        skills    = skills,
        buffs     = {},
        alive     = true,
        defending = false,
    }
end

-- 道行增加（调用DaoxingSystem）
function M.AddDaoXing(p, amount)
    local DaoxingSystem = require "Systems.DaoxingSystem"
    if DaoxingSystem.AddDaoXing then
        DaoxingSystem.AddDaoXing(p, amount)
    else
        p.daoXing = (p.daoXing or 0) + amount
    end
end

-- 战斗结束回调（设置battle_.onFinish后，由BattleManager触发）
function M.OnBattleFinish(activityName, rewardText)
    local battle = BattleManager.GetBattle()
    if battle and battle.onUpdate then
        battle.onUpdate("activity_reward", { activity = activityName, reward = rewardText })
    end
    print("[DailyActivity] " .. activityName .. "完成！" .. rewardText)
end

-- ============================================================================
-- 每日重置（放在PlayerData加载或Login时调用）
-- ============================================================================
function M.CheckDailyReset(p)
    if not p then return end
    -- 反作弊：优先使用服务端权威时间，防止客户端篡改本地时间刷每日次数
    local usingLocal = false
    local today = _G.SERVER_DATE
    if not today then
        today = os.date("%Y%m%d")
        usingLocal = true
        -- ===== P3 反作弊：Standalone 模式下 SERVER_DATE 应由 Standalone.lua 初始化 ====
        -- 如果走到这里说明 SERVER_DATE 未设置，记录警告方便排查
        print("[DailyActivity] *** WARNING: SERVER_DATE not set, falling back to local time! ***")
        local trace = debug and debug.traceback and debug.traceback("", 2)
        if trace then print(trace) end
    end
    if p.lastDailyDate ~= today then
        print("[DailyActivity] Daily reset: " .. tostring(p.lastDailyDate) .. " -> " .. today
            .. (usingLocal and " (LOCAL TIME - UNSAFE)" or " (server time)"))
        p.dailyShiji = 0
        p.dailyChubao = 0
        p.dailyXiangyao = 0
        p.dailyFumo = 0
        p.dailyBaxian = false
        p.dailyTongtian = false
        p.lastDailyDate = today
        PlayerData.Save()
    end
end

return M

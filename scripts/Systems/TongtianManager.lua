-- TongtianManager.lua - 通天塔管理器（问道官方一比一）
-- 北斗星使处接取 → 塔内挑战北斗七星君 → 修炼阶段→突破阶段
local PlayerData = require "Core.PlayerData"
local BattleManager = require "Battle.BattleManager"
local MonsterData = require "Battle.MonsterData"

local M = {}

M.LEVEL_REQ = 70
M.MAX_DAILY_FLOORS = 50

-- 北斗七星君（每层随机出现一个）
M.XINGJUN = {
    { id = "tianshu", name = "天枢星君", desc = "属性均衡，擅障碍技能" },
    { id = "tianxuan", name = "天璇星君", desc = "力法双修，自带反震" },
    { id = "tianji", name = "天玑星君", desc = "抗异常高，抗力高" },
    { id = "tianquan", name = "天权星君", desc = "纯物理攻击，伤害极高" },
    { id = "yuheng", name = "玉衡星君", desc = "最难，抗力抗法皆高" },
    { id = "kaiyang", name = "开阳星君", desc = "法伤暴高，抗异常一般" },
    { id = "yaoguang", name = "摇光星君", desc = "高速高伤，血量薄" },
}

-- 星君宠物（四神兽随机）
M.XINGJUN_PETS = {
    { id = "pet_qiongqi", name = "疆良", type = "physical", desc = "高物伤，带如意圈" },
    { id = "pet_xuanwu", name = "玄武", type = "tank", desc = "高血高抗法，带神龙罩" },
    { id = "pet_zhuque", name = "朱雀", type = "magic", desc = "高速，带如意圈" },
    { id = "pet_dongshan", name = "东山神灵", type = "hybrid", desc = "血伤均衡，带神龙罩" },
}

-- ============================================================================
-- 初始化
-- ============================================================================
function M.InitNewCharacter(p)
    if not p then return end
    p.tongtianData = p.tongtianData or {
        floor = 1,
        targetFloor = 0,
        phase = "xiulian",
        dailyAttempts = 0,
        dailyReset = "",
        clearedToday = false,
        starRecords = {},
    }
    p.money = p.money or { copper = 0, silver = 0 }
end

local function CheckDailyReset(p)
    M.InitNewCharacter(p)
    local today = os.date("%Y%m%d")
    if p.tongtianData.dailyReset ~= today then
        p.tongtianData.floor = 1
        p.tongtianData.targetFloor = 0
        p.tongtianData.phase = "xiulian"
        p.tongtianData.dailyAttempts = 0
        p.tongtianData.clearedToday = false
        p.tongtianData.dailyReset = today
        p.tongtianData.starRecords = {}
    end
end

-- ============================================================================
-- 入口检查
-- ============================================================================
function M.CanEnter(p)
    if not p then return false, "无角色数据" end
    if p.level < M.LEVEL_REQ then return false, "需要" .. M.LEVEL_REQ .. "级" end
    CheckDailyReset(p)
    if p.tongtianData.clearedToday then return false, "今日通天塔已完成" end
    return true, ""
end

function M.GetFloor(p)
    CheckDailyReset(p)
    return p.tongtianData.floor or 1
end

-- ============================================================================
-- 获取当前层星君信息
-- ============================================================================
function M.GetCurrentFloorInfo(p, floor)
    CheckDailyReset(p)
    floor = floor or p.tongtianData.floor or 1

    local seed = os.date("%Y%m%d") * 100 + floor
    math.randomseed(seed)
    local xjIdx = math.random(1, #M.XINGJUN)
    local petIdx = math.random(1, #M.XINGJUN_PETS)

    local xingjun = M.XINGJUN[xjIdx]
    local pet = M.XINGJUN_PETS[petIdx]
    local starKey = tostring(floor)
    local record = p.tongtianData.starRecords and p.tongtianData.starRecords[starKey]

    return {
        floor = floor,
        xingjun = xingjun,
        pet = pet,
        isCleared = record ~= nil,
        isTargetFloor = floor >= math.max(1, p.level - 50),
        phase = p.tongtianData.phase or "xiulian",
    }
end

-- ============================================================================
-- 进入战斗（挑战星君）
-- ============================================================================
function M.StartBattle(p, floor)
    CheckDailyReset(p)
    floor = floor or p.tongtianData.floor or 1
    if floor > M.MAX_DAILY_FLOORS then return false, "今日通天塔已登顶" end

    local starKey = tostring(floor)
    if p.tongtianData.starRecords and p.tongtianData.starRecords[starKey] then
        return false, "该层星君已被击败"
    end

    local seed = os.time() + floor
    math.randomseed(seed)
    local xjIdx = math.random(1, #M.XINGJUN)
    local petIdx = math.random(1, #M.XINGJUN_PETS)
    local xingjun = M.XINGJUN[xjIdx]
    local pet = M.XINGJUN_PETS[petIdx]

    local lvMult = 1 + math.max(0, (floor - p.level)) * 0.02
    local xjLevel = math.max(1, p.level - 10 + math.floor(floor / 5))
    local petLevel = math.max(1, p.level - 5 + math.floor(floor / 3))

    -- 星君战斗单位
    local xjUnit = {
        id = "tongtian_" .. floor .. "_" .. xingjun.id,
        name = xingjun.name,
        level = xjLevel,
        element = ({ "GOLD", "WOOD", "WATER", "FIRE", "EARTH" })[(floor + xjIdx) % 5 + 1],
        isPlayer = false, isPet = false,
        isTongtianXingjun = true,
        maxHp = math.floor((800 + floor * 100) * lvMult),
        hp = math.floor((800 + floor * 100) * lvMult),
        maxMp = 500 + floor * 10,
        mp = 500 + floor * 10,
        attack = math.floor((60 + floor * 5) * lvMult),
        defense = math.floor((30 + floor * 3) * lvMult),
        magicAtk = math.floor((50 + floor * 4) * lvMult),
        magicDef = math.floor((25 + floor * 3) * lvMult),
        speed = math.floor((25 + floor * 0.5) * lvMult),
        skills = {
            { id = "skill_fireball", name = "星君一击", type = "physical", power = 1.4 + floor * 0.005, mpCost = 0, target = "single" },
        },
        alive = true, defending = false,
    }

    -- 星君宠物战斗单位
    local petUnit = {
        id = "tongtian_pet_" .. floor,
        name = pet.name,
        level = petLevel,
        element = ({ "GOLD", "WOOD", "WATER", "FIRE", "EARTH" })[(floor + petIdx) % 5 + 1],
        isPlayer = false, isPet = true,
        isTongtianPet = true,
        maxHp = math.floor((600 + floor * 80) * lvMult),
        hp = math.floor((600 + floor * 80) * lvMult),
        maxMp = 300 + floor * 8,
        mp = 300 + floor * 8,
        attack = math.floor((50 + floor * 4) * lvMult),
        defense = math.floor((20 + floor * 2) * lvMult),
        magicAtk = math.floor((40 + floor * 3) * lvMult),
        magicDef = math.floor((15 + floor * 2) * lvMult),
        speed = math.floor((30 + floor * 0.6) * lvMult),
        skills = {
            { id = "skill_claw", name = "神兽一击", type = "physical", power = 1.2, mpCost = 0, target = "single" },
        },
        alive = true, defending = false,
    }

    local playerUnit = PlayerData.CreatePlayerUnit(p)

    BattleManager.StartBattle({playerUnit}, {xjUnit, petUnit}, "yunmeng_tower", "tongtian")
    BattleManager.AddOnFinish(function(isVictory)
        if isVictory then
            p.tongtianData.starRecords = p.tongtianData.starRecords or {}
            p.tongtianData.starRecords[tostring(floor)] = {
                xingjunId = xingjun.id,
                petId = pet.id,
                clearTime = os.time(),
            }

            -- 判断阶段切换
            local targetFloor = p.tongtianData.targetFloor
            if targetFloor == 0 then
                targetFloor = math.max(1, p.level - 50)
                p.tongtianData.targetFloor = targetFloor
            end

            local wasXiulian = p.tongtianData.phase == "xiulian"
            if wasXiulian and floor >= targetFloor then
                p.tongtianData.phase = "tupo"
            end

            -- 发放奖励
            local expMult = 1
            if p.tongtianData.phase == "tupo" then expMult = 2 end
            if wasXiulian and floor < targetFloor then expMult = 0.5 end

            local exp = math.floor((300 + p.level * 15 + floor * 30) * expMult)
            local silver = math.floor((300 + p.level * 20 + floor * 50) * expMult)

            PlayerData.AddExp(p, exp)
            p.money.silver = (p.money.silver or 0) + silver

            p.tongtianData.floor = floor + 1

            if floor >= M.MAX_DAILY_FLOORS then
                p.tongtianData.clearedToday = true
            end

            PlayerData.RecalcCombat(p)
            PlayerData.Save()
        else
            -- 突破阶段战败有2次机会
            p.tongtianData.dailyAttempts = (p.tongtianData.dailyAttempts or 0) + 1
            if p.tongtianData.phase == "tupo" and (p.tongtianData.dailyAttempts or 0) >= 3 then
                p.tongtianData.clearedToday = true
            end
            PlayerData.Save()
        end
    end)
    return true, "挑战" .. xingjun.name .. "！"
end

-- ============================================================================
-- 查询
-- ============================================================================
function M.GetInfo(p)
    if not p then return {} end
    CheckDailyReset(p)
    return {
        floor = p.tongtianData.floor or 1,
        targetFloor = p.tongtianData.targetFloor or 0,
        phase = p.tongtianData.phase or "xiulian",
        attempts = p.tongtianData.dailyAttempts or 0,
        maxAttempts = 3,
        clearedToday = p.tongtianData.clearedToday or false,
    }
end

function M.Reset(p)
    M.InitNewCharacter(p)
    p.tongtianData.floor = 1
    p.tongtianData.targetFloor = 0
    p.tongtianData.phase = "xiulian"
    p.tongtianData.dailyAttempts = 0
    p.tongtianData.clearedToday = false
    p.tongtianData.starRecords = {}
    PlayerData.Save()
end

return M

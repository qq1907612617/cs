-- ============================================================================
-- PetEnlightenSystem.lua - 宠物点化系统（问道端游1:1还原）
-- 点化：消耗点化丹提升宠物成长率，每日3次，概率递减
-- ============================================================================

local GameConfig = require "Config.GameConfig"
local PlayerData = require "Core.PlayerData"
local PetData = require "Systems.PetData"

local M = {}

local ENLIGHTEN_PILL_ID = "enlighten_pill"
local ENLIGHTEN_MAX_PROGRESS = 100
local ENLIGHTEN_PILLS_PER_ROUND = 10
local BASE_ENLIGHTEN_COST = 50000
local DAILY_LIMIT = 3

-- 概率递减：[第1次, 第2次, 第3次]
local SUCCESS_RATES = { 1.0, 0.8, 0.5 }
-- 成功时进度增加区间
local PROGRESS_GAIN = { min = 10, max = 25 }
-- 失败时进度增加（安慰奖）
local FAIL_PROGRESS = 3

-- ============================================================================
-- 初始化
-- ============================================================================
function M.InitNewCharacter(p)
    if not p then return end
    p.pets = p.pets or {}
    for _, pet in ipairs(p.pets) do
        if pet.enlightenProgress == nil then pet.enlightenProgress = 0 end
        if pet.enlightenLevel == nil then pet.enlightenLevel = 0 end
    end
    p.enlightenDaily = p.enlightenDaily or { count = 0, date = "" }
end

function M.EnsureData(p)
    if p and not p.enlightenDaily then
        p.enlightenDaily = { count = 0, date = "" }
    end
end

-- ============================================================================
-- 每日重置
-- ============================================================================
function M.CheckDailyReset(p)
    local today = os.date("%Y%m%d")
    if p.enlightenDaily.date ~= today then
        p.enlightenDaily.count = 0
        p.enlightenDaily.date = today
        return true
    end
    return false
end

-- ============================================================================
-- 信息查询
-- ============================================================================
function M.GetEnlightenInfo(petIdx)
    local p = PlayerData.GetPlayer()
    if not p then return nil end
    M.EnsureData(p)

    local pet = p.pets[petIdx or 1]
    if not pet then return nil end
    M.CheckDailyReset(p)

    local used = p.enlightenDaily.count or 0
    local progress = pet.enlightenProgress or 0
    local level = pet.enlightenLevel or 0
    local dailyInfo = {
        used = used,
        limit = DAILY_LIMIT,
        remaining = math.max(0, DAILY_LIMIT - used),
        nextRate = SUCCESS_RATES[math.min(used + 1, #SUCCESS_RATES)] * 100 .. "%",
    }

    return {
        progress = progress,
        maxProgress = ENLIGHTEN_MAX_PROGRESS,
        level = level,
        pillCount = M.GetPillCount(),
        pillsPerRound = ENLIGHTEN_PILLS_PER_ROUND,
        costPerRound = BASE_ENLIGHTEN_COST,
        bonusPercent = level * 3,
        daily = dailyInfo,
        totalPillsUsed = level * ENLIGHTEN_PILLS_PER_ROUND * ENLIGHTEN_MAX_PROGRESS / 100,
    }
end

-- ============================================================================
-- 道具管理
-- ============================================================================
function M.GetPillCount()
    local p = PlayerData.GetPlayer()
    if not p or not p.bag then return 0 end
    local count = 0
    for _, item in ipairs(p.bag) do
        if item and item.id == ENLIGHTEN_PILL_ID then
            count = count + (item.count or 1)
        end
    end
    return count
end

function M.ConsumePills(count)
    local p = PlayerData.GetPlayer()
    if not p or not p.bag then return false end
    local remain = count
    for i = #(p.bag or {}), 1, -1 do
        local item = p.bag[i]
        if item and item.id == ENLIGHTEN_PILL_ID then
            local toRemove = math.min(remain, item.count or 1)
            item.count = (item.count or 1) - toRemove
            remain = remain - toRemove
            if item.count <= 0 then table.remove(p.bag, i) end
            if remain <= 0 then break end
        end
    end
    return remain <= 0
end

-- ============================================================================
-- 点化操作
-- ============================================================================
function M.DoEnlighten(petIdx)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    M.EnsureData(p)
    M.CheckDailyReset(p)

    -- 每日次数检测
    if (p.enlightenDaily.count or 0) >= DAILY_LIMIT then
        return false, "今日点化已达上限(" .. DAILY_LIMIT .. "次)"
    end

    local pet = p.pets[petIdx]
    if not pet then return false, "宠物不存在" end

    pet.enlightenProgress = pet.enlightenProgress or 0
    pet.enlightenLevel = pet.enlightenLevel or 0

    -- 检查银元宝
    if (p.money.silver or 0) < BASE_ENLIGHTEN_COST then
        return false, "银元宝不足，需要" .. BASE_ENLIGHTEN_COST
    end

    -- 检查点化丹
    local pillHave = M.GetPillCount()
    if pillHave < ENLIGHTEN_PILLS_PER_ROUND then
        return false, "点化丹不足（需要" .. ENLIGHTEN_PILLS_PER_ROUND .. "个，拥有" .. pillHave .. "个）"
    end

    -- 扣消耗
    p.money.silver = p.money.silver - BASE_ENLIGHTEN_COST
    M.ConsumePills(ENLIGHTEN_PILLS_PER_ROUND)

    -- 计算成功率（概率递减）
    local attemptIdx = math.min((p.enlightenDaily.count or 0) + 1, #SUCCESS_RATES)
    local successRate = SUCCESS_RATES[attemptIdx]
    local isSuccess = math.random() < successRate

    -- 记录次数
    p.enlightenDaily.count = (p.enlightenDaily.count or 0) + 1

    -- 进度变化
    local gain = 0
    if isSuccess then
        gain = math.random(PROGRESS_GAIN.min, PROGRESS_GAIN.max)
    else
        gain = FAIL_PROGRESS
    end

    pet.enlightenProgress = pet.enlightenProgress + gain

    -- 突破检查
    local leveled = false
    while pet.enlightenProgress >= ENLIGHTEN_MAX_PROGRESS do
        pet.enlightenProgress = pet.enlightenProgress - ENLIGHTEN_MAX_PROGRESS
        pet.enlightenLevel = (pet.enlightenLevel or 0) + 1
        leveled = true
    end

    -- 更新宠物属性
    PetData.RecalcPetStats(pet)
    if leveled then
        pet.hp = pet.maxHp
        pet.mp = pet.maxMp
    end

    PlayerData.Save()

    local dailyRemaining = DAILY_LIMIT - (p.enlightenDaily.count or 0)
    if leveled then
        return true, "点化突破！成长率+" .. (pet.enlightenLevel or 0) * 3 .. "%（Lv." .. (pet.enlightenLevel or 0) .. "）。今日剩余" .. dailyRemaining .. "次"
    elseif isSuccess then
        return true, "点化成功！进度+" .. gain .. "（" .. pet.enlightenProgress .. "/" .. ENLIGHTEN_MAX_PROGRESS .. "）。今日剩余" .. dailyRemaining .. "次"
    else
        return true, "点化失败，进度+" .. gain .. "（" .. pet.enlightenProgress .. "/" .. ENLIGHTEN_MAX_PROGRESS .. "）。今日剩余" .. dailyRemaining .. "次"
    end
end

-- ============================================================================
-- 自动点化（最大次数内自动执行）
-- ============================================================================
function M.AutoEnlighten(petIdx, rounds)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    M.EnsureData(p)
    M.CheckDailyReset(p)

    local remaining = DAILY_LIMIT - (p.enlightenDaily.count or 0)
    if remaining <= 0 then return false, "今日点化已达上限" end

    rounds = math.min(rounds or remaining, remaining)
    if rounds <= 0 then return false, "无可用的点化次数" end

    local pillNeed = rounds * ENLIGHTEN_PILLS_PER_ROUND
    local pillHave = M.GetPillCount()
    local roundsCanDo = math.min(rounds, math.floor(pillHave / ENLIGHTEN_PILLS_PER_ROUND))

    if roundsCanDo <= 0 then return false, "点化丹不足" end

    local results = { success = 0, fail = 0, breakthroughs = 0, totalGain = 0 }
    local pet = p.pets[petIdx]
    if not pet then return false, "宠物不存在" end

    for i = 1, roundsCanDo do
        if (p.enlightenDaily.count or 0) >= DAILY_LIMIT then break end
        if (p.money.silver or 0) < BASE_ENLIGHTEN_COST then break end

        p.money.silver = p.money.silver - BASE_ENLIGHTEN_COST
        M.ConsumePills(ENLIGHTEN_PILLS_PER_ROUND)
        p.enlightenDaily.count = (p.enlightenDaily.count or 0) + 1

        local attemptIdx = math.min(p.enlightenDaily.count, #SUCCESS_RATES)
        local isSuccess = math.random() < SUCCESS_RATES[attemptIdx]

        local gain = isSuccess and math.random(PROGRESS_GAIN.min, PROGRESS_GAIN.max) or FAIL_PROGRESS
        results.totalGain = results.totalGain + gain
        pet.enlightenProgress = (pet.enlightenProgress or 0) + gain

        if isSuccess then
            results.success = results.success + 1
        else
            results.fail = results.fail + 1
        end

        while pet.enlightenProgress >= ENLIGHTEN_MAX_PROGRESS do
            pet.enlightenProgress = pet.enlightenProgress - ENLIGHTEN_MAX_PROGRESS
            pet.enlightenLevel = (pet.enlightenLevel or 0) + 1
            results.breakthroughs = results.breakthroughs + 1
        end
    end

    PetData.RecalcPetStats(pet)
    PlayerData.Save()

    local msg = "自动点化完成！成功" .. results.success .. "/失败" .. results.fail
    if results.breakthroughs > 0 then
        msg = msg .. "，突破" .. results.breakthroughs .. "次"
    end
    msg = msg .. "，总进度+" .. results.totalGain
    return true, msg
end

return M
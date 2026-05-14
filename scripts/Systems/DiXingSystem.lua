-- ============================================================================
-- DiXingSystem.lua - 地煞星系统（问道一比一）
-- 36天罡星+72地煞星，定时在野外地图刷新，击杀获得大量道行+经验+奖励
-- ============================================================================

local GameConfig = require "Config.GameConfig"
local PlayerData = require "Core.PlayerData"
local MapConfig = require "Config.MapConfig"

local M = {}

-- 24颗地煞星（代表性）
local DI_XING_LIST = {
    -- 低阶 (1-3星)
    { id = "dx_01", name = "地魁星", level = 30, map = "starter_field",    posX = 0.2, posY = 0.3, stars = 1, hpMult = 3, atkMult = 1.5 },
    { id = "dx_02", name = "地煞星", level = 35, map = "starter_field",    posX = 0.7, posY = 0.6, stars = 1, hpMult = 3, atkMult = 1.5 },
    { id = "dx_03", name = "地勇星", level = 40, map = "qingqiu_forest",   posX = 0.3, posY = 0.4, stars = 2, hpMult = 4, atkMult = 1.8 },
    { id = "dx_04", name = "地杰星", level = 42, map = "qingqiu_forest",   posX = 0.6, posY = 0.5, stars = 2, hpMult = 4, atkMult = 1.8 },
    -- 中阶 (4-6星)
    { id = "dx_05", name = "地雄星", level = 50, map = "yunmeng_swamp",    posX = 0.4, posY = 0.3, stars = 3, hpMult = 5, atkMult = 2.0 },
    { id = "dx_06", name = "地威星", level = 52, map = "yunmeng_swamp",    posX = 0.7, posY = 0.6, stars = 3, hpMult = 5, atkMult = 2.0 },
    { id = "dx_07", name = "地英星", level = 58, map = "jiange_falls",     posX = 0.2, posY = 0.5, stars = 4, hpMult = 6, atkMult = 2.2 },
    { id = "dx_08", name = "地奇星", level = 62, map = "jiange_falls",     posX = 0.5, posY = 0.3, stars = 4, hpMult = 6, atkMult = 2.2 },
    -- 高阶 (7-8星)
    { id = "dx_09", name = "地猛星", level = 70, map = "poyun_temple",     posX = 0.3, posY = 0.4, stars = 5, hpMult = 7, atkMult = 2.5 },
    { id = "dx_10", name = "地烈星", level = 72, map = "lingxu_peak",      posX = 0.6, posY = 0.5, stars = 5, hpMult = 7, atkMult = 2.5 },
    { id = "dx_11", name = "地镇星", level = 80, map = "minghai_coast",    posX = 0.4, posY = 0.3, stars = 6, hpMult = 8, atkMult = 2.8 },
    { id = "dx_12", name = "地羁星", level = 82, map = "wangchuan_river",  posX = 0.5, posY = 0.6, stars = 6, hpMult = 8, atkMult = 2.8 },
    -- 顶级 (9-10星)
    { id = "dx_13", name = "地魔星", level = 100, map = "jiuxu_dungeon",   posX = 0.3, posY = 0.4, stars = 7, hpMult = 10, atkMult = 3.0 },
    { id = "dx_14", name = "地妖星", level = 110, map = "yunmeng_tower",   posX = 0.6, posY = 0.5, stars = 8, hpMult = 12, atkMult = 3.2 },
    { id = "dx_15", name = "地幽星", level = 120, map = "kunlun_mountain", posX = 0.4, posY = 0.3, stars = 9, hpMult = 15, atkMult = 3.5 },
    { id = "dx_16", name = "地冥星", level = 130, map = "kunlun_mountain", posX = 0.6, posY = 0.6, stars = 9, hpMult = 15, atkMult = 3.5 },
    { id = "dx_17", name = "地皇星", level = 140, map = "kunlun_mountain", posX = 0.5, posY = 0.4, stars = 10, hpMult = 18, atkMult = 4.0 },
    { id = "dx_18", name = "地帝星", level = 150, map = "kunlun_mountain", posX = 0.3, posY = 0.5, stars = 10, hpMult = 20, atkMult = 4.5 },
}

M.DiXingList = DI_XING_LIST

-- 天罡星（高阶108星中的前列）
local TIAN_GANG_LIST = {
    { id = "tg_01", name = "天魁星", level = 60, map = "yunmeng_swamp",   posX = 0.5, posY = 0.5, stars = 3, hpMult = 5, atkMult = 2.0 },
    { id = "tg_02", name = "天罡星", level = 75, map = "poyun_temple",    posX = 0.4, posY = 0.3, stars = 5, hpMult = 8, atkMult = 2.5 },
    { id = "tg_03", name = "天机星", level = 90, map = "lingxu_peak",     posX = 0.6, posY = 0.5, stars = 6, hpMult = 10, atkMult = 3.0 },
    { id = "tg_04", name = "天闲星", level = 105, map = "jiuxu_dungeon",  posX = 0.5, posY = 0.4, stars = 7, hpMult = 12, atkMult = 3.2 },
    { id = "tg_05", name = "天勇星", level = 120, map = "yunmeng_tower",  posX = 0.5, posY = 0.5, stars = 8, hpMult = 15, atkMult = 3.5 },
    { id = "tg_06", name = "天雄星", level = 135, map = "kunlun_mountain",posX = 0.5, posY = 0.5, stars = 9, hpMult = 18, atkMult = 4.0 },
    { id = "tg_07", name = "天霸星", level = 150, map = "kunlun_mountain",posX = 0.7, posY = 0.5, stars = 10, hpMult = 22, atkMult = 5.0 },
}

M.TianGangList = TIAN_GANG_LIST

-- ============================================================================
-- 初始化玩家地星数据
-- ============================================================================
function M.InitNewCharacter(p)
    if not p then return end
    p.diXingData = p.diXingData or {
        killed = {},          -- 已击杀的地星ID列表
        todayKillCount = 0,   -- 今日击杀数
        lastKillDate = "",    -- 最后击杀日期
        totalKills = 0,       -- 总击杀数
    }
end

function M.EnsureData(p)
    if not p then return end
    if not p.diXingData then M.InitNewCharacter(p) end
end

-- ============================================================================
-- 地星刷新状态（按小时定时刷新）
-- ============================================================================
M.spawnedDiXing_ = {} -- { [dxId] = { alive = true, spawnedAt = time } }
-- ============================================================================
-- 地星刷新状态（全服模块级变量，重启后自然重新刷新，无需持久化到玩家存档）
-- ============================================================================
function M.LoadDiXingState()
    -- 全服模块级状态，重启后为空，CheckAndSpawnDiXing 会重新刷新
    M.spawnedDiXing_ = {}
end

function M.SaveDiXingState()
    -- 全服模块级状态，不需要持久化到玩家存档
end

function M.CheckAndSpawnDiXing()
    -- 每次检查先重置状态（如果上一轮地星全部消失或超时）
    M.LoadDiXingState()
    -- spawnedDiXing_ 已在此处被 LoadDiXingState 重置为空表，

    -- 每小时刷新一次：随机刷新3-5只地星
    local nowHour = tonumber(os.date("%H")) or 0
    local nowMin = tonumber(os.date("%M")) or 0
    local nowSec = tonumber(os.date("%S")) or 0
    local totalMinutes = nowHour * 60 + nowMin + nowSec / 60

    local needRespawn = false
    local aliveCount = 0
    for id, data in pairs(M.spawnedDiXing_ or {}) do
        if data.alive then
            aliveCount = aliveCount + 1
            local elapsed = totalMinutes - (data.spawnedAt or totalMinutes)
            if elapsed < 0 then elapsed = elapsed + 24 * 60 end
            if elapsed > 120 then
                data.alive = false
                needRespawn = true
            end
        end
    end
    if aliveCount == 0 then needRespawn = true end

    if needRespawn then
        M.spawnedDiXing_ = {}
        -- 随机选择3-5只地星刷新
        local count = math.random(3, 5)
        local available = {}
        for _, dx in ipairs(DI_XING_LIST) do
            table.insert(available, dx)
        end
        -- 打乱顺序
        for i = #available, 2, -1 do
            local j = math.random(i)
            available[i], available[j] = available[j], available[i]
        end
        for i = 1, math.min(count, #available) do
            local dx = available[i]
            M.spawnedDiXing_[dx.id] = {
                id = dx.id,
                alive = true,
                spawnedAt = totalMinutes,
            }
        end
        -- 10%概率刷新一只天罡星
        if math.random() < 0.10 then
            local tg = TIAN_GANG_LIST[math.random(1, #TIAN_GANG_LIST)]
            M.spawnedDiXing_[tg.id] = {
                id = tg.id,
                alive = true,
                spawnedAt = totalMinutes,
                isTianGang = true,
            }
        end
        -- 刷新完成后持久化
        M.SaveDiXingState()
    end

    return M.spawnedDiXing_
end

-- ============================================================================
-- 获取某张地图上的地星
-- ============================================================================
function M.GetDiXingOnMap(mapId)
    local result = {}
    for _, spawnData in pairs(M.spawnedDiXing_ or {}) do
        if spawnData.alive then
            local list = spawnData.isTianGang and TIAN_GANG_LIST or DI_XING_LIST
            for _, dx in ipairs(list) do
                if dx.id == spawnData.id and dx.map == mapId then
                    local info = {}
                    for k, v in pairs(dx) do info[k] = v end
                    info.alive = true
                    info.isTianGang = spawnData.isTianGang or false
                    table.insert(result, info)
                    break
                end
            end
        end
    end
    return result
end

-- ============================================================================
-- 击杀地星（战斗胜利后调用）
-- ============================================================================
function M.CanChallenge(dxId, p)
    if not p then p = PlayerData.GetPlayer() end
    if not p then return false, "无角色数据" end
    M.EnsureData(p)
    local spawnData = M.spawnedDiXing_[dxId]
    if not spawnData or not spawnData.alive then return false, "该地星已被击杀或已消失" end
    local list = spawnData.isTianGang and TIAN_GANG_LIST or DI_XING_LIST
    local dxInfo = nil
    for _, dx in ipairs(list) do if dx.id == dxId then dxInfo = dx; break end end
    if not dxInfo then return false, "地星数据不存在" end
    local today = os.date("%Y%m%d")
    if p.diXingData.lastKillDate ~= today then p.diXingData.todayKillCount = 0; p.diXingData.lastKillDate = today end
    local maxDaily = spawnData.isTianGang and 3 or 10
    if (p.diXingData.todayKillCount or 0) >= maxDaily then return false, "今日星宿挑战次数已满" end
    if (p.level or 1) + 10 < (dxInfo.level or 1) then return false, "等级不足，建议" .. dxInfo.level .. "级挑战" end
    return true, ""
end

function M.KillDiXing(dxId)
    local p = PlayerData.GetPlayer()
    local can, reason = M.CanChallenge(dxId, p)
    if not can then return false, reason end
    M.EnsureData(p)

    local spawnData = M.spawnedDiXing_[dxId]
    if not spawnData or not spawnData.alive then
        return false, "该地星已被击杀或已消失"
    end

    spawnData.alive = false
    M.SaveDiXingState()

    local list = spawnData.isTianGang and TIAN_GANG_LIST or DI_XING_LIST
    local dxInfo = nil
    for _, dx in ipairs(list) do
        if dx.id == dxId then dxInfo = dx; break end
    end
    if not dxInfo then return false, "地星数据不存在" end

    -- 记录击杀
    p.diXingData.killed = p.diXingData.killed or {}
    if not p.diXingData.killed[dxId] then
        p.diXingData.killed[dxId] = 0
    end
    p.diXingData.killed[dxId] = p.diXingData.killed[dxId] + 1
    p.diXingData.totalKills = (p.diXingData.totalKills or 0) + 1

    -- 今日击杀
    local today = os.date("%Y%m%d")
    if p.diXingData.lastKillDate ~= today then
        p.diXingData.todayKillCount = 0
        p.diXingData.lastKillDate = today
    end
    p.diXingData.todayKillCount = (p.diXingData.todayKillCount or 0) + 1

    -- 奖励
    local daoReward = 20 + dxInfo.stars * 10 + math.random(0, 10)
    local expReward = 500 + dxInfo.level * 20 + math.random(0, 200)
    local silverReward = 1000 + dxInfo.stars * 500 + math.random(0, 500)

    local DaoxingSystem = require "Systems.DaoxingSystem"
    if DaoxingSystem.AddDaoXing then
        DaoxingSystem.AddDaoXing(p, daoReward)
    else
        p.daoXing = (p.daoXing or 0) + daoReward
    end
    PlayerData.AddExp(p, expReward)
    p.money = p.money or {}
    p.money.silver = (p.money.silver or 0) + silverReward

    -- 随机掉落
    local InventoryManager = require "Systems.InventoryManager"
    if math.random() < 0.3 then
        InventoryManager.AddItem({ id = "star_stone", name = "天星石", type = "material", count = math.random(1, 3) })
    end
    if math.random() < 0.15 then
        InventoryManager.AddItem({ id = "hp_potion_l", name = "大还魂丹", type = "consumable", count = 1 })
    end
    if math.random() < 0.05 then
        InventoryManager.AddItem({ id = "super_guiyuan_pill", name = "超级归元露", type = "consumable", count = 1 })
    end

    PlayerData.Save()
    return true, string.format("成功击杀%s！道行+%d 经验+%d 银元宝+%d", dxInfo.name, daoReward, expReward, silverReward)
end

-- ============================================================================
-- 获取地星信息
-- ============================================================================
function M.GetDiXingInfo()
    local p = PlayerData.GetPlayer()
    if not p then return {} end
    M.EnsureData(p)
    local spawnedCount = 0
    for _, sp in pairs(M.spawnedDiXing_ or {}) do if sp.alive then spawnedCount = spawnedCount + 1 end end
    return {
        todayKillCount = p.diXingData.todayKillCount or 0,
        totalKills = p.diXingData.totalKills or 0,
        spawnedCount = spawnedCount,
        maxDaily = 10,
    }
end

-- ============================================================================
-- 构建地星战斗单位
-- ============================================================================
function M.CreateDiXingBattleUnit(dxInfo)
    if not dxInfo then return nil end

    local unit = {
        id = "dixing_" .. dxInfo.id,
        templateId = dxInfo.id,
        name = dxInfo.name,
        level = dxInfo.level,
        element = "EARTH",
        isPlayer = false,
        isPet = false,
        isDiXing = true,
        diXingId = dxInfo.id,
        isTianGang = dxInfo.isTianGang or false,

        canCapture = false,

        skills = {
            { id = "skill_normal_atk", name = "普攻", type = "physical", power = 1.0, mpCost = 0, target = "single" },
        },

        buffs = {},
        alive = true,
        defending = false,
    }

    local starMult = 1 + (dxInfo.stars or 1) * 0.3
    unit.maxHp   = math.floor(200 * dxInfo.hpMult * starMult)
    unit.hp      = unit.maxHp
    unit.maxMp   = 200
    unit.mp      = 200
    unit.attack  = math.floor(15 * dxInfo.level * (dxInfo.atkMult or 1.5))
    unit.defense = math.floor(8 * dxInfo.level * (dxInfo.atkMult or 1.5) * 0.7)
    unit.magicAtk = math.floor(10 * dxInfo.level * (dxInfo.atkMult or 1.5))
    unit.magicDef = math.floor(6 * dxInfo.level * (dxInfo.atkMult or 1.5) * 0.6)
    unit.speed    = math.floor(10 + dxInfo.level + dxInfo.stars * 5)

    return unit
end

return M

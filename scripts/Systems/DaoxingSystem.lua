-- ============================================================================
-- DaoxingSystem.lua - 刷道系统（问道一比一）
-- 除暴(20-40级) / 降妖(41-80级) / 伏魔(81级+) 三档自动匹配
-- 无限刷！无每日上限！仅受活力(每日恢复)+刷道令(道具)限制
-- 找NPC道行道人领取任务→目标地图→真实战斗→奖励
-- 自动刷道：消耗刷道令自动循环
-- 双倍点数：每天5次双倍，双倍时道行×2
-- ============================================================================

local GameConfig = require "Config.GameConfig"
local PlayerData = require "Core.PlayerData"
local MapConfig = require "Config.MapConfig"
local MonsterData = require "Battle.MonsterData"

local DC = GameConfig.DaoXing
local DX = GameConfig.XiuXing

local M = {}

-- 刷道类型定义（仅用于区分怪物难度和奖励倍率，无次数限制）
M.DAO_TYPES = {
    chubao   = { name = "除暴",  minLevel = 20, maxLevel = 40,  rewardMult = 1.0, icon = "⚔",  desc = "杀强盗，前期主要道行来源", maxCount = 400 },
    xiangyao = { name = "降妖",  minLevel = 41, maxLevel = 80,  rewardMult = 1.5, icon = "👹",  desc = "杀妖魔，中期核心道行", maxCount = 400 },
    fumo     = { name = "伏魔",  minLevel = 81, maxLevel = 150, rewardMult = 2.5, icon = "💀",  desc = "杀恶鬼，后期海量道行", maxCount = 400 },
}

-- 各刷道类型对应的怪物和地图
M.DAO_MONSTERS = {
    chubao   = { mobIds = {"mob_bandit"}, maps = {"starter_field", "qingqiu_forest"}, countRange = {1, 3} },
    xiangyao = { mobIds = {"mob_wolf", "mob_snake", "mob_fox"}, maps = {"yunmeng_swamp", "longquan_cave", "jiange_falls"}, countRange = {2, 4} },
    fumo     = { mobIds = {"mob_wolf", "mob_fox"}, maps = {"lingxu_peak", "minghai_coast", "wangchuan_river", "yunmeng_tower", "jiuxu_dungeon", "kunlun_mountain"}, countRange = {3, 5} },
}

-- ============================================================================
-- 玩家数据初始化
-- ============================================================================
function M.InitNewCharacter(p)
    if not p then return end
    p.daoXing = p.daoXing or 0
    p.daoXingLevel = p.daoXingLevel or 0
    p.todayDaoCount = p.todayDaoCount or 0
    p.lastDaoDate = p.lastDaoDate or os.date("%Y%m%d")
    p.vitality = p.vitality or 100
    p.maxVitality = p.maxVitality or 100

    p.daoQuest = p.daoQuest or nil

    -- 双倍点数
    p.doubleDaoPoints = p.doubleDaoPoints or 5
    p.doubleDaoUsedToday = p.doubleDaoUsedToday or 0

    -- 三档刷道计数
    p.chubaoCount = p.chubaoCount or 0
    p.xiangyaoCount = p.xiangyaoCount or 0
    p.fumoCount = p.fumoCount or 0

    p.xiuXing = p.xiuXing or {
        offlineStartTime = nil,
        offlineAccumExp = 0,
        offlineAccumDao = 0,
        onlineActive = false,
        onlineStartTime = nil,
    }

    print("[DaoxingSystem] InitNewCharacter done")
end

function M.EnsureData(p)
    if not p then return end
    if p.daoXing == nil then M.InitNewCharacter(p) end
    M.CheckDailyReset(p)
end

function M.CheckDailyReset(p)
    if not p then return end
    local today = os.date("%Y%m%d")
    if p.lastDaoDate ~= today then
        p.todayDaoCount = 0
        p.lastDaoDate = today
        p.vitality = math.min(p.maxVitality or 100, (p.vitality or 0) + 50)
    end
end

-- ============================================================================
-- 道行基础信息
-- ============================================================================
function M.GetDaoXing(p)
    if not p then p = PlayerData.GetPlayer() end
    if not p then return 0 end
    M.EnsureData(p)
    return p.daoXing or 0
end

function M.GetDaoXingLevel(p)
    if not p then p = PlayerData.GetPlayer() end
    if not p then return 0 end
    M.EnsureData(p)
    return p.daoXingLevel or 0
end

function M.GetStatBonus(p)
    if not p then p = PlayerData.GetPlayer() end
    if not p then return {} end
    local dao = M.GetDaoXing(p)
    local bonus = {}
    for stat, perPoint in pairs(DC.STAT_PER_DAO) do
        bonus[stat] = math.floor(dao * perPoint)
    end
    return bonus
end

function M.GetDailyDaoInfo(p)
    if not p then p = PlayerData.GetPlayer() end
    if not p then return {} end
    M.EnsureData(p)
    return {
        todayCount = p.todayDaoCount or 0,
        dailyLimit = DC.DAO_LIMIT_PER_DAY,
        currentDao = p.daoXing or 0,
        daoLevel = p.daoXingLevel or 0,
        vitality = p.vitality or 0,
        maxVitality = p.maxVitality or 100,
        statBonus = M.GetStatBonus(p),
    }
end

-- ============================================================================
-- 获取适合当前等级的刷道地图列表
-- ============================================================================
function M.GetAvailableDaoMaps(p)
    if not p then p = PlayerData.GetPlayer() end
    if not p then return {} end
    local level = p.level or 1
    for _, range in ipairs(DC.DAO_MAP_LEVEL_RANGE) do
        if level >= range.minLevel and level <= range.maxLevel then
            return range.maps
        end
    end
    local last = DC.DAO_MAP_LEVEL_RANGE[#DC.DAO_MAP_LEVEL_RANGE]
    if last then return last.maps end
    return {"starter_field"}
end

-- ============================================================================
-- 获取刷道怪物在目标地图上的固定坐标（从配置读取）
-- ============================================================================
function M.GetDaoMonsterPosition(mapId)
    local pos = DC.SPAWN_POSITIONS and DC.SPAWN_POSITIONS[mapId]
    if pos then return pos end
    return { posX = 0.5, posY = 0.5 }
end

-- ============================================================================
-- 检查背包中"刷道令"数量
-- ============================================================================
function M.GetAutoDaoTokenCount()
    local p = PlayerData.GetPlayer()
    if not p or not p.bag then return 0 end
    local total = 0
    for _, item in ipairs(p.bag) do
        if item and item.id == DC.AUTO_DAO_ITEM.id then
            total = total + (item.count or 1)
        end
    end
    return total
end

-- ============================================================================
-- 消耗刷道令
-- ============================================================================
function M.ConsumeAutoDaoToken(count)
    local p = PlayerData.GetPlayer()
    if not p or not p.bag then return false end
    local remain = count or DC.AUTO_DAO_ITEM.consumePerRound
    for i = #(p.bag or {}), 1, -1 do
        local item = p.bag[i]
        if item and item.id == DC.AUTO_DAO_ITEM.id then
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
-- 核心：领取刷道任务（根据等级自动匹配除暴/降妖/伏魔）
-- ============================================================================
function M.AcceptDaoQuest()
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    M.EnsureData(p)
    M.CheckDailyReset(p)

    -- 根据等级自动匹配刷道类型
    local daoType = M.GetDaoTypeForLevel(p.level)
    if not daoType then return false, "没有适合你等级的刷道任务" end

    local typeCfg = M.DAO_TYPES[daoType]
    local countKey = daoType .. "Count"
    local todayCount = p[countKey] or 0

    if todayCount >= typeCfg.maxCount then
        return false, "今日" .. typeCfg.name .. "已完成（" .. todayCount .. "/" .. typeCfg.maxCount .. "）"
    end

    if p.vitality and p.vitality <= 0 then
        return false, "活力不足，请休息恢复"
    end

    if p.daoQuest then
        return false, "你已有进行中的刷道任务，先去完成吧"
    end

    local daoCfg = M.DAO_MONSTERS[daoType]
    local targetMapId = daoCfg.maps[math.random(#daoCfg.maps)]
    local mapInfo = MapConfig.GetMap(targetMapId)
    local targetMapName = mapInfo and mapInfo.name or targetMapId
    local spawnPos = M.GetDaoMonsterPosition(targetMapId)

    p.daoQuest = {
        daoType = daoType,
        mapId = targetMapId,
        mapName = targetMapName,
        mobIds = daoCfg.mobIds,
        mobCountMin = daoCfg.countRange[1],
        mobCountMax = daoCfg.countRange[2],
        npcId = "dao_npc_" .. os.time(),
        npcName = typeCfg.name .. "妖兵",
        monsterAlive = true,
        monsterId = "dao_monster_" .. os.time(),
        posX = spawnPos.posX,
        posY = spawnPos.posY,
        startedAt = os.time(),
        completed = false,
    }

    PlayerData.Save()
    return true, string.format("领取%s任务成功！去【%s】消灭妖兵", typeCfg.name, targetMapName), p.daoQuest
end

--- 根据等级获取刷道类型
function M.GetDaoTypeForLevel(level)
    if not level then return nil end
    for dt, cfg in pairs(M.DAO_TYPES) do
        if level >= cfg.minLevel and level <= cfg.maxLevel then
            return dt
        end
    end
    -- 超过150级用伏魔
    if level > 150 then return "fumo" end
    return nil
end

--- 获取玩家可用的刷道类型
function M.GetAvailableDaoTypes()
    local p = PlayerData.GetPlayer()
    if not p then return {} end
    local result = {}
    for dt, cfg in pairs(M.DAO_TYPES) do
        if p.level >= cfg.minLevel then
            table.insert(result, { key = dt, cfg = cfg })
        end
    end
    return result
end

-- ============================================================================
-- 获取当前刷道任务信息
-- ============================================================================
function M.GetDaoQuestInfo()
    local p = PlayerData.GetPlayer()
    if not p then return nil end
    M.EnsureData(p)
    return p.daoQuest
end

function M.HasDaoQuest()
    local p = PlayerData.GetPlayer()
    if not p then return false end
    M.EnsureData(p)
    return p.daoQuest ~= nil
end

-- ============================================================================
-- 战斗胜利后完成刷道（按除暴/降妖/伏魔三种奖励，支持双倍点数）
-- ============================================================================
function M.CompleteDaoQuest()
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    if not p.daoQuest then return false, "没有刷道任务" end

    local daoType = p.daoQuest.daoType or "chubao"
    local typeCfg = M.DAO_TYPES[daoType]
    if not typeCfg then return false, "刷道类型错误" end

    -- 只检查活力（每日恢复），无次数限制
    if p.vitality and p.vitality < 1 then
        return false, "活力不足，请休息恢复"
    end

    -- 基础奖励
    local baseDao = 5 + typeCfg.rewardMult * 3 + math.random(0, 5)
    local baseExp = 100 + p.level * 10 * typeCfg.rewardMult + math.random(0, 50)
    local baseSilver = 100 + p.level * 15 * typeCfg.rewardMult

    -- 双倍点数（每天5次）
    local isDouble = false
    p.doubleDaoUsedToday = p.doubleDaoUsedToday or 0
    if (p.doubleDaoPoints or 0) > 0 and p.doubleDaoUsedToday < 5 then
        isDouble = true
        baseDao = baseDao * 2
        p.doubleDaoUsedToday = (p.doubleDaoUsedToday or 0) + 1
    end

    p.money.silver = (p.money.silver or 0) + math.floor(baseSilver)
    if p.vitality then p.vitality = p.vitality - 1 end

    p.daoXing = (p.daoXing or 0) + math.floor(baseDao)
    p.todayDaoCount = (p.todayDaoCount or 0) + 1

    local newLevel = math.floor(p.daoXing / 100)
    local leveledUp = newLevel > (p.daoXingLevel or 0)
    if leveledUp then p.daoXingLevel = newLevel end

    PlayerData.AddExp(p, math.floor(baseExp))

    -- 道具掉落
    local InventoryManager = require "Systems.InventoryManager"
    if math.random() < 0.1 then
        InventoryManager.AddItem({ id = "hp_potion_m", name = "中还魂丹", type = "consumable", count = 1 })
    end
    if math.random() < 0.05 then
        InventoryManager.AddItem({ id = "capture_net", name = "捕兽网", type = "consumable", count = 1 })
    end
    if daoType == "fumo" and math.random() < 0.08 then
        InventoryManager.AddItem({ id = "star_stone", name = "天星石", type = "material", count = 1 })
    end

    p.daoQuest = nil
    PlayerData.Save()

    local doubleStr = isDouble and "（双倍×2）" or ""
    local msg = string.format("%s完成！道行+%d%s，经验+%d，银元宝+%d",
        typeCfg.name, math.floor(baseDao), doubleStr, math.floor(baseExp), math.floor(baseSilver))
    if leveledUp then
        msg = msg .. string.format("，道行等级提升至%d级！", newLevel)
    end
    return true, msg
end

-- ============================================================================
-- 放弃刷道任务
-- ============================================================================
function M.AbandonDaoQuest()
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    if not p.daoQuest then return false, "没有刷道任务" end
    p.daoQuest = nil
    PlayerData.Save()
    return true, "已放弃刷道任务"
end

-- ============================================================================
-- 自动刷道检查（纯状态检查，不执行操作）
-- 返回: canAuto, reason, action
-- action: nil=不可自动, "ready"=可继续, "need_quest"=需领任务,
--         "need_teleport:mapId"=需传送, "need_walk:mx,my"=需走过去,
--         "need_battle"=可战斗, "done"=已完成
-- ============================================================================
function M.CheckAutoDao()
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据", nil end

    M.EnsureData(p)
    M.CheckDailyReset(p)

    if p.todayDaoCount >= DC.DAO_LIMIT_PER_DAY then
        return false, "今日刷道已完成", "done"
    end

    if p.vitality and p.vitality < DC.COST_PER_ROUND.vitality then
        return false, "活力不足", nil
    end

    local tokenCount = M.GetAutoDaoTokenCount()
    if tokenCount < DC.AUTO_DAO_ITEM.consumePerRound then
        return false, "刷道令不足", nil
    end

    if not p.daoQuest then
        return true, "需要领取任务", "need_quest"
    end

    local quest = p.daoQuest
    local playerMap = p.location and p.location.map
    local isOnTarget = playerMap == quest.mapId

    if not isOnTarget then
        return true, "需要传送至" .. (quest.mapName or quest.mapId), "need_teleport:" .. quest.mapId
    end

    local px = p.location.posX or 0.5
    local py = p.location.posY or 0.7
    local mx = quest.posX or 0.5
    local my = quest.posY or 0.5
    local dist = math.sqrt((px - mx)^2 + (py - my)^2)

    if dist > 0.06 then
        return true, "需要走到怪物位置", "need_walk:" .. mx .. "," .. my
    end

    return true, "可以战斗", "need_battle"
end

-- ============================================================================
-- 自动刷道消耗（每次战斗前调用）
-- ============================================================================
function M.AutoDaoConsume()
    local p = PlayerData.GetPlayer()
    if not p then return false end
    return M.ConsumeAutoDaoToken(DC.AUTO_DAO_ITEM.consumePerRound)
end

-- ============================================================================
-- 手动刷道（不消耗刷道令，直接进入战斗）
-- ============================================================================
function M.DoManualBattle()
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    if not p.daoQuest then return false, "没有刷道任务" end
    if not p.daoQuest.monsterAlive then return false, "刷道怪物已被消灭" end

    local px = p.location.posX or 0.5
    local py = p.location.posY or 0.7
    local mx = p.daoQuest.posX or 0.5
    local my = p.daoQuest.posY or 0.5
    local dist = math.sqrt((px - mx)^2 + (py - my)^2)
    if dist > 0.1 then
        return false, "请靠近刷道怪物再点击"
    end

    return true, "进入战斗"
end

-- ============================================================================
-- 修行系统
-- ============================================================================
function M.StartOnlineXiuXing()
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    p.xiuXing = p.xiuXing or {}
    if p.xiuXing.onlineActive then return false, "已在修行中" end
    p.xiuXing.onlineActive = true
    p.xiuXing.onlineStartTime = os.time()
    PlayerData.Save()
    return true, "开始在线修行"
end

function M.StopOnlineXiuXing()
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    p.xiuXing = p.xiuXing or {}
    if not p.xiuXing.onlineActive then return false, "未在修行中" end
    local elapsed = os.time() - (p.xiuXing.onlineStartTime or os.time())
    local expGain = math.floor(elapsed * DX.ONLINE_EXP_PER_SECOND)
    local daoGain = math.floor(elapsed / DX.ONLINE_CYCLE_SECONDS) * DX.ONLINE_DAO_PER_CYCLE
    local vitGain = math.floor(elapsed / 60) * DX.ONLINE_VITALITY_PER_MINUTE
    PlayerData.AddExp(p, expGain)
    p.daoXing = (p.daoXing or 0) + daoGain
    p.vitality = math.min(p.maxVitality or 100, (p.vitality or 0) + vitGain)
    p.xiuXing.onlineActive = false
    p.xiuXing.onlineStartTime = nil
    PlayerData.Save()
    return true, string.format("在线修行结束，经验+%d，道行+%d，活力恢复%d", expGain, daoGain, vitGain)
end

function M.RecordOfflineStart()
    local p = PlayerData.GetPlayer()
    if not p then return end
    p.xiuXing = p.xiuXing or {}
    p.xiuXing.offlineStartTime = os.time()
    p.xiuXing.offlineAccumExp = 0
    p.xiuXing.offlineAccumDao = 0
    PlayerData.Save()
end

function M.ClaimOfflineXiuXing()
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    p.xiuXing = p.xiuXing or {}
    local startTime = p.xiuXing.offlineStartTime
    if not startTime then return false, "没有离线修行记录" end
    local elapsed = os.time() - startTime
    local maxSeconds = DX.OFFLINE_MAX_HOURS * 3600
    if elapsed > maxSeconds then elapsed = maxSeconds end
    local minutes = math.floor(elapsed / 60)
    if minutes <= 0 then return false, "离线时间太短" end
    local expGain = minutes * DX.OFFLINE_EXP_PER_MINUTE
    local daoGain = minutes * DX.OFFLINE_DAO_PER_MINUTE
    PlayerData.AddExp(p, expGain)
    p.daoXing = (p.daoXing or 0) + daoGain
    p.xiuXing.offlineStartTime = nil
    p.xiuXing.offlineAccumExp = expGain
    p.xiuXing.offlineAccumDao = daoGain
    PlayerData.Save()
    return true, string.format("领取离线修行奖励！离线%d分钟，获得经验+%d，道行+%d", minutes, expGain, daoGain)
end

function M.GetXiuXingInfo()
    local p = PlayerData.GetPlayer()
    if not p then return {} end
    p.xiuXing = p.xiuXing or {}
    local info = {
        onlineActive = p.xiuXing.onlineActive or false,
        onlineStartTime = p.xiuXing.onlineStartTime,
        offlineAccumExp = p.xiuXing.offlineAccumExp or 0,
        offlineAccumDao = p.xiuXing.offlineAccumDao or 0,
    }
    if p.xiuXing.offlineStartTime then
        local elapsed = os.time() - p.xiuXing.offlineStartTime
        local minutes = math.floor(elapsed / 60)
        info.offlineMinutes = minutes
        info.offlinePendingExp = minutes * DX.OFFLINE_EXP_PER_MINUTE
        info.offlinePendingDao = minutes * DX.OFFLINE_DAO_PER_MINUTE
    else
        info.offlineMinutes = 0
        info.offlinePendingExp = 0
        info.offlinePendingDao = 0
    end
    return info
end

return M

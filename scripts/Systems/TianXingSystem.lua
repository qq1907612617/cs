-- ============================================================================
-- TianXingSystem.lua - 天地星系统（星辰之力）
-- 七星觉醒、星位升级、星辰属性加成
-- ============================================================================

local GameConfig = require "Config.GameConfig"
local PlayerData = require "Core.PlayerData"
local InventoryManager = require "Systems.InventoryManager"

local M = {}
local TC = GameConfig.TianXing

M.STAR_DATA = {
    TIAN_SHU = {
        name = "天枢",
        desc = "北斗第一星，主攻击",
        stat = "attack",
        icon = "Textures/Icons/star_tianshu.png",
        bonusPerLevel = { attack = 20 },
    },
    TIAN_XUAN = {
        name = "天璇",
        desc = "北斗第二星，主防御",
        stat = "defense",
        icon = "Textures/Icons/star_tianxuan.png",
        bonusPerLevel = { defense = 15 },
    },
    TIAN_JI = {
        name = "天玑",
        desc = "北斗第三星，主生命",
        stat = "maxHp",
        icon = "Textures/Icons/star_tianji.png",
        bonusPerLevel = { maxHp = 200 },
    },
    TIAN_QUAN = {
        name = "天权",
        desc = "北斗第四星，主法攻",
        stat = "magicAtk",
        icon = "Textures/Icons/star_tianquan.png",
        bonusPerLevel = { magicAtk = 15 },
    },
    YU_HENG = {
        name = "玉衡",
        desc = "北斗第五星，主速度",
        stat = "speed",
        icon = "Textures/Icons/star_yuheng.png",
        bonusPerLevel = { speed = 8 },
    },
    KAI_YANG = {
        name = "开阳",
        desc = "北斗第六星，主暴击",
        stat = "critRate",
        icon = "Textures/Icons/star_kaiyang.png",
        bonusPerLevel = { critRate = 0.005 },
    },
    YAO_GUANG = {
        name = "摇光",
        desc = "北斗第七星，主法防",
        stat = "magicDef",
        icon = "Textures/Icons/star_yaoguang.png",
        bonusPerLevel = { magicDef = 12 },
    },
}

function M.InitNewCharacter(p)
    if not p then return end
    p.tianXingData = p.tianXingData or {
        stars = {},       -- { [starType] = level }
        activatedSlots = 1,
        totalLevel = 0,
        challengeCount = 0,
        lastChallengeDate = "",
        subdued = {},
    }
    for _, starType in ipairs(TC.STAR_TYPES) do
        if not p.tianXingData.stars[starType] then
            p.tianXingData.stars[starType] = 0
        end
    end
    print("[TianXingSystem] InitNewCharacter done")
end

function M.EnsureData(p)
    if not p then return end
    if not p.tianXingData then M.InitNewCharacter(p) end
end

function M.GetStarLevel(p, starType)
    if not p then p = PlayerData.GetPlayer() end
    if not p then return 0 end
    M.EnsureData(p)
    return p.tianXingData.stars[starType] or 0
end

function M.GetTotalStarsLevel(p)
    if not p then p = PlayerData.GetPlayer() end
    if not p then return 0 end
    M.EnsureData(p)
    local total = 0
    for _, level in pairs(p.tianXingData.stars) do
        total = total + (level or 0)
    end
    return total
end

function M.GetActivatedSlots(p)
    if not p then p = PlayerData.GetPlayer() end
    if not p then return 1 end
    M.EnsureData(p)
    return p.tianXingData.activatedSlots or 1
end

function M.GetStarBonus(p)
    if not p then p = PlayerData.GetPlayer() end
    if not p then return {} end
    M.EnsureData(p)
    local bonus = {}
    for starType, level in pairs(p.tianXingData.stars) do
        local starData = M.STAR_DATA[starType]
        if starData and level > 0 then
            for stat, perLevel in pairs(starData.bonusPerLevel) do
                bonus[stat] = (bonus[stat] or 0) + perLevel * level
            end
        end
    end
    return bonus
end

function M.LevelUpStar(starType)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    M.EnsureData(p)

    local currentLevel = p.tianXingData.stars[starType] or 0
    if currentLevel >= TC.MAX_STAR_LEVEL then
        return false, "该星位已达最高等级"
    end

    local cost = TC.LEVEL_UP_COST[currentLevel + 1]
    if not cost then return false, "已达最高等级" end

    p.money = p.money or {}
    if (p.money.silver or 0) < cost.silver then
        return false, string.format("银元宝不足，需要%d", cost.silver)
    end

    local totalStones = 0
    if p.bag then
        for _, item in ipairs(p.bag) do
            if item and item.id == "star_stone" then
                totalStones = totalStones + (item.count or 1)
            end
        end
    end
    if totalStones < cost.starStone then
        return false, string.format("天星石不足，需要%d个", cost.starStone)
    end

    p.money.silver = (p.money.silver or 0) - cost.silver
    local remain = cost.starStone
    for i = #(p.bag or {}), 1, -1 do
        local item = p.bag[i]
        if item and item.id == "star_stone" then
            local toRemove = math.min(remain, item.count or 1)
            item.count = (item.count or 1) - toRemove
            remain = remain - toRemove
            if item.count <= 0 then table.remove(p.bag, i) end
            if remain <= 0 then break end
        end
    end

    p.tianXingData.stars[starType] = currentLevel + 1
    p.tianXingData.totalLevel = (p.tianXingData.totalLevel or 0) + 1

    local newSlots = math.floor(p.tianXingData.totalLevel / 10) + 1
    if newSlots > p.tianXingData.activatedSlots then
        p.tianXingData.activatedSlots = math.min(newSlots, TC.MAX_STAR_SLOTS)
    end

    PlayerData.Save()

    local starInfo = M.STAR_DATA[starType]
    return true, string.format("%s升级成功！当前等级：%d", starInfo.name, currentLevel + 1)
end

function M.GetStarInfo(starType)
    local starData = M.STAR_DATA[starType]
    if not starData then return nil end
    local p = PlayerData.GetPlayer()
    local level = 0
    if p then
        M.EnsureData(p)
        level = p.tianXingData.stars[starType] or 0
    end
    return {
        type = starType,
        name = starData.name,
        desc = starData.desc,
        icon = starData.icon,
        level = level,
        maxLevel = TC.MAX_STAR_LEVEL,
        currentBonus = {},
        nextBonus = {},
        cost = level < TC.MAX_STAR_LEVEL and TC.LEVEL_UP_COST[level + 1] or nil,
    }
end

function M.GetAllStarsInfo()
    local info = {}
    for _, starType in ipairs(TC.STAR_TYPES) do
        table.insert(info, M.GetStarInfo(starType))
    end
    return info
end

-- ============================================================================
-- 端游天星日常挑战/降伏：星官巡游、组队挑战、奖励道行/经验/天星石
-- ============================================================================
M.DAILY_CHALLENGE_LIMIT = 5
M.TIAN_XING_NPCS = {
    { id = "tx_tianshu", name = "天枢星君", level = 40,  map = "qingqiu_forest",   starType = "TIAN_SHU",   element = "GOLD",  hpMult = 3.0, atkMult = 1.5 },
    { id = "tx_tianxuan", name = "天璇星君", level = 50,  map = "yunmeng_swamp",    starType = "TIAN_XUAN",  element = "WATER", hpMult = 3.5, atkMult = 1.7 },
    { id = "tx_tianji", name = "天玑星君", level = 60,  map = "jiange_falls",     starType = "TIAN_JI",    element = "WOOD",  hpMult = 4.0, atkMult = 1.9 },
    { id = "tx_tianquan", name = "天权星君", level = 70,  map = "poyun_temple",     starType = "TIAN_QUAN",  element = "FIRE",  hpMult = 4.5, atkMult = 2.1 },
    { id = "tx_yuheng", name = "玉衡星君", level = 80,  map = "lingxu_peak",      starType = "YU_HENG",    element = "EARTH", hpMult = 5.0, atkMult = 2.3 },
    { id = "tx_kaiyang", name = "开阳星君", level = 90,  map = "minghai_coast",    starType = "KAI_YANG",   element = "GOLD",  hpMult = 5.5, atkMult = 2.5 },
    { id = "tx_yaoguang", name = "摇光星君", level = 100, map = "kunlun_mountain", starType = "YAO_GUANG",  element = "WATER", hpMult = 6.0, atkMult = 2.8 },
}
M.spawnedTianXing_ = M.spawnedTianXing_ or {}

function M.ResetDailyChallenge(p)
    if not p then return end
    M.EnsureData(p)
    local today = os.date("%Y%m%d")
    if p.tianXingData.lastChallengeDate ~= today then
        p.tianXingData.lastChallengeDate = today
        p.tianXingData.challengeCount = 0
        p.tianXingData.subdued = {}
    end
end

function M.CheckAndSpawnTianXing()
    local hourKey = os.date("%Y%m%d%H")
    local alive = false
    for _, sp in pairs(M.spawnedTianXing_ or {}) do
        if sp.alive and sp.hourKey == hourKey then alive = true; break end
    end
    if not alive then
        M.spawnedTianXing_ = {}
        local pool = {}
        for _, v in ipairs(M.TIAN_XING_NPCS) do table.insert(pool, v) end
        for i = #pool, 2, -1 do local j = math.random(i); pool[i], pool[j] = pool[j], pool[i] end
        for i = 1, math.min(3, #pool) do
            M.spawnedTianXing_[pool[i].id] = { id = pool[i].id, alive = true, hourKey = hourKey, spawnedAt = os.time() }
        end
    end
    return M.spawnedTianXing_
end

function M.GetTianXingOnMap(mapId)
    M.CheckAndSpawnTianXing()
    local result = {}
    for _, sp in pairs(M.spawnedTianXing_ or {}) do
        if sp.alive then
            for _, tx in ipairs(M.TIAN_XING_NPCS) do
                if tx.id == sp.id and (not mapId or tx.map == mapId) then
                    local info = {}; for k, v in pairs(tx) do info[k] = v end
                    info.alive = true
                    table.insert(result, info)
                    break
                end
            end
        end
    end
    return result
end

function M.CanChallenge(txId, p)
    if not p then p = PlayerData.GetPlayer() end
    if not p then return false, "无角色数据" end
    M.EnsureData(p); M.ResetDailyChallenge(p)
    local sp = M.spawnedTianXing_[txId]
    if not sp or not sp.alive then return false, "该天星已被降伏或已离开" end
    local tx
    for _, v in ipairs(M.TIAN_XING_NPCS) do if v.id == txId then tx = v; break end end
    if not tx then return false, "天星数据不存在" end
    if (p.level or 1) + 10 < tx.level then return false, "等级不足，建议" .. tx.level .. "级挑战" end
    if (p.tianXingData.challengeCount or 0) >= M.DAILY_CHALLENGE_LIMIT then return false, "今日天星挑战次数已满" end
    return true, ""
end

function M.CreateTianXingBattleUnit(txInfo)
    if not txInfo then return nil end
    local unit = {
        id = "tianxing_" .. txInfo.id, templateId = txInfo.id, name = txInfo.name, level = txInfo.level,
        element = txInfo.element or "GOLD", isPlayer = false, isPet = false, isTianXing = true, tianXingId = txInfo.id,
        canCapture = false, buffs = {}, alive = true, defending = false,
        skills = {
            { id = "skill_tianxing_light", name = "星芒斩", type = "magic", power = 1.5, mpCost = 0, target = "single" },
            { id = "skill_tianxing_seal", name = "星辰镇压", type = "magic", power = 1.1, mpCost = 20, target = "all" },
        },
    }
    unit.maxHp = math.floor(500 * (txInfo.hpMult or 3) * (1 + txInfo.level / 80)); unit.hp = unit.maxHp
    unit.maxMp = 500; unit.mp = 500
    unit.attack = math.floor(txInfo.level * 18 * (txInfo.atkMult or 1.5))
    unit.defense = math.floor(txInfo.level * 10 * (txInfo.hpMult or 3) / 3)
    unit.magicAtk = math.floor(txInfo.level * 20 * (txInfo.atkMult or 1.5))
    unit.magicDef = math.floor(txInfo.level * 8 * (txInfo.hpMult or 3) / 3)
    unit.speed = math.floor(30 + txInfo.level * 1.2)
    return unit
end

function M.SubdueTianXing(txId, p)
    if not p then p = PlayerData.GetPlayer() end
    local can, reason = M.CanChallenge(txId, p)
    if not can then return false, reason end
    local sp = M.spawnedTianXing_[txId]
    local tx
    for _, v in ipairs(M.TIAN_XING_NPCS) do if v.id == txId then tx = v; break end end
    sp.alive = false
    p.tianXingData.challengeCount = (p.tianXingData.challengeCount or 0) + 1
    p.tianXingData.subdued = p.tianXingData.subdued or {}
    p.tianXingData.subdued[txId] = (p.tianXingData.subdued[txId] or 0) + 1
    local daoReward = 30 + math.floor(tx.level * 0.8)
    local expReward = 1000 + tx.level * 80
    local silverReward = 2000 + tx.level * 100
    local ok, DaoxingSystem = pcall(require, "Systems.DaoxingSystem")
    if ok and DaoxingSystem.AddDaoXing then DaoxingSystem.AddDaoXing(p, daoReward) else p.daoXing = (p.daoXing or 0) + daoReward end
    PlayerData.AddExp(p, expReward)
    p.money = p.money or {}; p.money.silver = (p.money.silver or 0) + silverReward
    local stoneCount = 1 + math.floor(tx.level / 50)
    InventoryManager.AddItem({ id = "star_stone", name = "天星石", type = "material", count = stoneCount })
    if math.random() < 0.10 then InventoryManager.AddItem({ id = "super_guiyuan_pill", name = "超级归元露", type = "consumable", count = 1 }) end
    PlayerData.Save()
    return true, string.format("成功降伏%s！道行+%d 经验+%d 银元宝+%d 天星石+%d", tx.name, daoReward, expReward, silverReward, stoneCount)
end

return M

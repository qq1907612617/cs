-- ============================================================================
-- WuShenShanSystem.lua - 五神山修仙系统（问道一比一）
-- 金山/木山/水山/火山/土山 五张独立修炼地图
-- 进入地图后打怪自动获得修为/经验/道行
-- 每座山有独立修炼等级，升级获得五行属性加成
-- ============================================================================

local PlayerData = require "Core.PlayerData"
local BattleManager = require "Battle.BattleManager"
local MonsterData = require "Battle.MonsterData"

local M = {}

-- 五神山定义（每座山是一张独立地图）
M.MOUNTAINS = {
    gold = {
        id = "gold", name = "金山", icon = "⚡", element = "GOLD",
        mapId = "wss_gold_mountain",
        levelReq = 50, color = {255, 215, 0, 255},
        effect = "法攻提升", effKey = "magicAtk", statBonus = 3,
        desc = "金山金灵气充盈，修习可大幅提升法术攻击",
        mobIds = {"mob_wolf", "mob_fox"},
        expMult = 1.0, daoMult = 1.0,
    },
    wood = {
        id = "wood", name = "木山", icon = "🌿", element = "WOOD",
        mapId = "wss_wood_mountain",
        levelReq = 50, color = {100, 200, 100, 255},
        effect = "气血提升", effKey = "maxHp", statBonus = 40,
        desc = "木山木灵气浓郁，修习可大幅提升气血上限",
        mobIds = {"mob_fox", "mob_rabbit"},
        expMult = 1.0, daoMult = 1.0,
    },
    water = {
        id = "water", name = "水山", icon = "💧", element = "WATER",
        mapId = "wss_water_mountain",
        levelReq = 55, color = {80, 160, 240, 255},
        effect = "防御提升", effKey = "defense", statBonus = 2,
        desc = "水山水灵气汇聚，修习可大幅提升防御力",
        mobIds = {"mob_snake", "mob_turtle"},
        expMult = 1.1, daoMult = 1.1,
    },
    fire = {
        id = "fire", name = "火山", icon = "🔥", element = "FIRE",
        mapId = "wss_fire_mountain",
        levelReq = 60, color = {240, 120, 80, 255},
        effect = "速度提升", effKey = "speed", statBonus = 1.5,
        desc = "火山火灵气沸腾，修习可大幅提升速度",
        mobIds = {"mob_fox", "mob_wolf"},
        expMult = 1.2, daoMult = 1.2,
    },
    earth = {
        id = "earth", name = "土山", icon = "⛰", element = "EARTH",
        mapId = "wss_earth_mountain",
        levelReq = 60, color = {180, 140, 80, 255},
        effect = "物攻提升", effKey = "attack", statBonus = 3,
        desc = "土山土灵气浑厚，修习可大幅提升物理攻击",
        mobIds = {"mob_wolf", "mob_snake"},
        expMult = 1.3, daoMult = 1.3,
    },
}

M.MAX_MOUNT_LEVEL = 60  -- 每座山最高60级
M.TRIAL_DAILY_LIMIT = 3

-- 五神山地图ID列表
M.MAP_IDS = {}
for _, mt in pairs(M.MOUNTAINS) do
    table.insert(M.MAP_IDS, mt.mapId)
end

function M.InitNewCharacter(p)
    if not p then return end
    p.wuShenShan = p.wuShenShan or {}
    for _, mt in pairs(M.MOUNTAINS) do
        if not p.wuShenShan[mt.id] then
            p.wuShenShan[mt.id] = {
                level = 0,          -- 修炼等级
                exp = 0,            -- 当前修为
                expToNext = 100,    -- 升级所需修为
                totalKills = 0,     -- 击杀数
                trialDone = 0,      -- 今日试炼次数
                lastTrialDate = "",
            }
        end
    end
end

function M.EnsureData(p)
    if not p then return end
    if not p.wuShenShan then M.InitNewCharacter(p) end
end

--- 通过地图ID获取对应的神山定义
function M.GetMountainByMap(mapId)
    for _, mt in pairs(M.MOUNTAINS) do
        if mt.mapId == mapId then return mt end
    end
    return nil
end

--- 获取某座山的修炼状态
function M.GetMountStatus(p, mountId)
    if not p then p = PlayerData.GetPlayer() end
    if not p then return nil end
    M.EnsureData(p)
    local data = (p.wuShenShan or {})[mountId]
    if not data then return nil end
    local mt = M.MOUNTAINS[mountId]
    if not mt then return nil end
    return {
        level = data.level,
        exp = data.exp,
        expToNext = data.expToNext or 100,
        totalKills = data.totalKills or 0,
        trialDone = data.trialDone or 0,
        maxTrial = M.TRIAL_DAILY_LIMIT,
        fullLevel = data.level >= M.MAX_MOUNT_LEVEL,
        totalStatGain = mt.statBonus * data.level,
        statDesc = mt.effect .. "+" .. (mt.statBonus * data.level),
    }
end

--- 获取全部五神山状态
function M.GetAllStatus(p)
    if not p then p = PlayerData.GetPlayer() end
    if not p then return {} end
    M.EnsureData(p)
    local result = {}
    for _, mt in pairs(M.MOUNTAINS) do
        result[mt.id] = M.GetMountStatus(p, mt.id)
    end
    return result
end

--- 战斗胜利后获得修为（由BattleManager回调调用）
--- mapId - 战斗发生的地图ID
function M.OnBattleWin(mapId)
    if not mapId then return end
    local mt = M.GetMountainByMap(mapId)
    if not mt then return end

    local p = PlayerData.GetPlayer()
    if not p then return end
    M.EnsureData(p)

    local data = p.wuShenShan[mt.id]
    if not data then return end

    if data.level >= M.MAX_MOUNT_LEVEL then
        -- 已满级仍有基础经验
        PlayerData.AddExp(p, 50 + p.level * 3)
        return
    end

    -- 获得修为
    local expGain = 10 + math.random(0, 10) + math.floor(data.level * mt.expMult)
    data.exp = (data.exp or 0) + expGain
    data.totalKills = (data.totalKills or 0) + 1

    -- 同时获得经验和道行
    local playerExp = 30 + p.level * 3 * mt.expMult
    local daoGain = 1 + math.floor(mt.daoMult * 1.5)
    PlayerData.AddExp(p, math.floor(playerExp))
    p.daoXing = (p.daoXing or 0) + daoGain

    -- 检查升级
    local needExp = data.expToNext or 100
    local leveled = false
    while data.exp >= needExp and data.level < M.MAX_MOUNT_LEVEL do
        data.exp = data.exp - needExp
        data.level = data.level + 1
        needExp = math.floor(100 * math.pow(1.15, data.level))
        leveled = true
    end
    data.expToNext = needExp

    PlayerData.Save()
    return leveled, expGain, daoGain
end

--- 计算五神山属性加成（集成到RecalcCombat）
function M.CalcBonus(p)
    if not p then return {} end
    M.EnsureData(p)
    local bonus = { attack = 0, defense = 0, maxHp = 0, magicAtk = 0, speed = 0 }
    for _, mt in pairs(M.MOUNTAINS) do
        local data = (p.wuShenShan or {})[mt.id]
        if data and data.level > 0 then
            if bonus[mt.effKey] ~= nil then
                bonus[mt.effKey] = bonus[mt.effKey] + mt.statBonus * data.level
            end
        end
    end
    return bonus
end


function M.CheckTrialReset(data)
    if not data then return end
    local today = os.date("%Y%m%d")
    if data.lastTrialDate ~= today then
        data.lastTrialDate = today
        data.trialDone = 0
    end
end

function M.CanStartTrial(p, mountId)
    if not p then return false, "无角色数据" end
    M.EnsureData(p)
    local mt = M.MOUNTAINS[mountId]
    if not mt then return false, "五神山不存在" end
    if (p.level or 1) < mt.levelReq then return false, "需要" .. mt.levelReq .. "级进入" end
    local data = p.wuShenShan[mountId]
    M.CheckTrialReset(data)
    if (data.trialDone or 0) >= M.TRIAL_DAILY_LIMIT then return false, "今日试炼次数已满" end
    return true, ""
end

function M.OnTrialWin(mountId)
    local p = PlayerData.GetPlayer()
    local can, reason = M.CanStartTrial(p, mountId)
    if not can then return false, reason end
    local mt = M.MOUNTAINS[mountId]
    local data = p.wuShenShan[mountId]
    if not data then return false, "五神山修炼数据异常" end
    data.trialDone = (data.trialDone or 0) + 1
    local cultivateGain = 80 + (p.level or 1) * 2
    data.exp = (data.exp or 0) + cultivateGain
    local daoGain = math.floor(10 * (mt.daoMult or 1))
    local expGain = math.floor(2000 * (mt.expMult or 1) + (p.level or 1) * 80)
    PlayerData.AddExp(p, expGain)
    p.daoXing = (p.daoXing or 0) + daoGain
    local needExp = data.expToNext or 100
    local levelUp = 0
    while data.exp >= needExp and data.level < M.MAX_MOUNT_LEVEL do
        data.exp = data.exp - needExp
        data.level = data.level + 1
        levelUp = levelUp + 1
        needExp = math.floor(100 * math.pow(1.15, data.level))
    end
    data.expToNext = needExp
    PlayerData.RecalcCombat(p); PlayerData.Save()
    return true, string.format("%s试炼完成：修为+%d 经验+%d 道行+%d", mt.name, cultivateGain, expGain, daoGain), levelUp
end

--- 生成五神山修炼怪物（进入地图时随机遇敌调用）
function M.GenerateEncounter(mountId, playerLevel)
    if not mountId or not playerLevel then return {} end
    local mt = M.MOUNTAINS[mountId]
    if not mt then return {} end

    local mobLevel = math.max(1, playerLevel + math.random(-1, 2))
    local monsters = {}

    local mob1 = MonsterData.CreateMonster(mt.mobIds[math.random(#mt.mobIds)], mobLevel)
    if mob1 then
        mob1.name = mt.name .. "灵兽"
        table.insert(monsters, mob1)
    end
    if math.random() < 0.4 then
        local mob2 = MonsterData.CreateMonster(mt.mobIds[math.random(#mt.mobIds)], math.max(1, mobLevel - 1))
        if mob2 then
            mob2.name = "山中小妖"
            table.insert(monsters, mob2)
        end
    end
    return monsters
end

return M

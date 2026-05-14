-- ============================================================================
-- WorldBossManager.lua - 世界BOSS系统管理器
-- BOSS刷新、伤害排行、奖励结算、定时活动
-- ============================================================================

local GameConfig     = require "Config.GameConfig"
local PlayerData     = require "Core.PlayerData"
local InventoryManager = require "Systems.InventoryManager"
local AchievementManager = require "Systems.AchievementManager"
local BattleManager = require "Battle.BattleManager"

local M = {}

-- ============================================================================
-- 世界BOSS定义（3个初始 + 7个新增）
-- ============================================================================
M.Bosses = {
    -- 初始BOSS（保留并增强）
    {
        id = "boss_qiongqi",   name = "穷奇",    level = 60,  hp = 500000,  attack = 2000, defense = 500,
        skill = "烈焰风暴",    mapId = "qingqiu_forest", rewardSilver = 200000, rewardGold = 100,
        drops = { { id = "equip_sword_epic", rate = 0.2 }, { id = "mat_spirit", count = 5, rate = 0.4 } },
        spawnTime = { hour = 20, min = 0 }, isWorldBoss = true,
    },
    {
        id = "boss_taowu",     name = "梼杌",    level = 90,  hp = 1000000, attack = 3500, defense = 800,
        skill = "暗影吞噬",    mapId = "yunmeng_swamp", rewardSilver = 500000, rewardGold = 300,
        drops = { { id = "mat_essence", count = 3, rate = 0.3 } },
        spawnTime = { hour = 21, min = 0 }, isWorldBoss = true,
    },
    {
        id = "boss_yinglong",  name = "应龙",    level = 120, hp = 2000000, attack = 5000, defense = 1200,
        skill = "九天神雷",    mapId = "kunlun_mountain", rewardSilver = 1000000, rewardGold = 500,
        drops = { { id = "equip_ring_epic", rate = 0.15 }, { id = "mat_essence", count = 5, rate = 0.5 } },
        spawnTime = { hour = 22, min = 0 }, isWorldBoss = true,
    },
    -- 新增BOSS
    {
        id = "boss_xiaoyao",   name = "逍遥",    level = 30,  hp = 150000,  attack = 800,  defense = 200,
        skill = "逍遥游",      mapId = "starter_field", rewardSilver = 50000, rewardGold = 30,
        drops = { { id = "potion_hp_m", count = 3, rate = 0.5 }, { id = "mat_iron", count = 5, rate = 0.6 } },
        spawnTime = { hour = 18, min = 30 }, isWorldBoss = false,
    },
    {
        id = "boss_hundun",    name = "混沌",    level = 45,  hp = 300000,  attack = 1200, defense = 350,
        skill = "混沌之力",    mapId = "longquan_cave", rewardSilver = 100000, rewardGold = 50,
        drops = { { id = "mat_core", count = 3, rate = 0.4 }, { id = "equip_armor_rare", rate = 0.2 } },
        spawnTime = { hour = 19, min = 0 }, isWorldBoss = false,
    },
    {
        id = "boss_taotie",    name = "饕餮",    level = 75,  hp = 800000,  attack = 2800, defense = 600,
        skill = "吞噬天地",    mapId = "jiange_falls", rewardSilver = 350000, rewardGold = 200,
        drops = { { id = "mat_spirit", count = 8, rate = 0.4 }, { id = "equip_helmet_epic", rate = 0.15 } },
        spawnTime = { hour = 20, min = 30 }, isWorldBoss = true,
    },
    {
        id = "boss_baize",     name = "白泽",    level = 100, hp = 1500000, attack = 4200, defense = 1000,
        skill = "通晓万物",    mapId = "lingxu_peak", rewardSilver = 800000, rewardGold = 400,
        drops = { { id = "mat_essence", count = 4, rate = 0.4 }, { id = "equip_necklace_epic", rate = 0.12 } },
        spawnTime = { hour = 21, min = 30 }, isWorldBoss = true,
    },
    {
        id = "boss_qilin",     name = "麒麟",    level = 140, hp = 3000000, attack = 6000, defense = 1500,
        skill = "祥瑞之光",    mapId = "kunlun_mountain", rewardSilver = 2000000, rewardGold = 800,
        drops = { { id = "equip_bracelet_legendary", rate = 0.1 }, { id = "mat_essence", count = 10, rate = 0.6 } },
        spawnTime = { hour = 22, min = 30 }, isWorldBoss = true,
    },
    {
        id = "boss_phoenix",   name = "凤凰",    level = 80,  hp = 900000,  attack = 3000, defense = 700,
        skill = "涅槃之火",    mapId = "yunmeng_tower", rewardSilver = 400000, rewardGold = 250,
        drops = { { id = "potion_hp_l", count = 5, rate = 0.5 }, { id = "equip_sword_epic", rate = 0.18 } },
        spawnTime = { hour = 19, min = 30 }, isWorldBoss = false,
    },
    {
        id = "boss_dragon",    name = "神龙",    level = 150, hp = 5000000, attack = 8000, defense = 2000,
        skill = "龙神降世",    mapId = "kunlun_mountain", rewardSilver = 5000000, rewardGold = 1500,
        drops = { { id = "equip_ring_legendary", rate = 0.08 }, { id = "mat_essence", count = 20, rate = 0.7 } },
        spawnTime = { hour = 23, min = 0 }, isWorldBoss = true,
    },
}

-- ============================================================================
-- BOSS状态（单机全局）
-- ============================================================================
local bossState_ = nil

function M.InitNewCharacter(p)
    if not p then return end
    p.worldBossData = p.worldBossData or {
        damageHistory = {},
        lastKillTime = 0,
        todayBossKills = 0,
    }
    if not bossState_ then
        bossState_ = {}
        for _, boss in ipairs(M.Bosses) do
            bossState_[boss.id] = {
                isAlive = true,
                hp = boss.hp,
                maxHp = boss.hp,
                damageRank = {},
                lastRefresh = os.time(),
            }
        end
    end
end

function M.EnsureState()
    if bossState_ then return end
    bossState_ = {}
    for _, boss in ipairs(M.Bosses) do
        bossState_[boss.id] = {
            isAlive = false,
            hp = boss.hp,
            maxHp = boss.hp,
            damageRank = {},
            lastRefresh = 0,
        }
    end
    M.RefreshBosses()
end

function M.GetBossDef(bossId)
    for _, b in ipairs(M.Bosses) do
        if b.id == bossId then return b end
    end
    return nil
end

-- ============================================================================
-- 获取BOSS列表
-- ============================================================================
function M.GetBossList()
    M.EnsureState()
    local list = {}
    for _, boss in ipairs(M.Bosses) do
        local state = bossState_ and bossState_[boss.id]
        table.insert(list, {
            id = boss.id,
            name = boss.name,
            level = boss.level,
            isAlive = state and state.isAlive,
            hp = state and state.hp or boss.hp,
            maxHp = state and state.maxHp or boss.hp,
            rewardSilver = boss.rewardSilver,
            isWorldBoss = boss.isWorldBoss,
            mapId = boss.mapId,
            skill = boss.skill,
        })
    end
    return list
end

-- ============================================================================
-- 挑战BOSS（真实战斗）
-- ============================================================================
function M.ChallengeBoss(bossId)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    M.InitNewCharacter(p)
    M.EnsureState()

    local boss = M.GetBossDef(bossId)
    if not boss then return false, "BOSS不存在" end

    local state = bossState_[bossId]
    if not M.IsBossActive(bossId) then
        return false, boss.name .. "尚未到刷新活动时间"
    end
    if not state or not state.isAlive then
        return false, boss.name .. "已被击败，等待刷新"
    end

    if p.level < boss.level - 10 then
        return false, "等级过低，无法挑战"
    end

    local playerUnit = PlayerData.CreatePlayerUnit(p)
    if not playerUnit then return false, "无法创建战斗单位" end

    local lvScale = 1 + (boss.level or 60) * 0.01
    local bossUnit = {
        id = "worldboss_" .. boss.id, name = boss.name, level = boss.level,
        element = "FIRE",
        isPlayer = false, isPet = false,
        maxHp = math.floor((boss.hp or 500000) * 0.3), hp = math.floor((boss.hp or 500000) * 0.3),
        maxMp = 2000, mp = 2000,
        attack = math.floor((boss.attack or 2000) * 0.8), defense = math.floor((boss.defense or 500) * 0.8),
        magicAtk = math.floor((boss.attack or 2000) * 0.6), magicDef = math.floor((boss.defense or 500) * 0.6),
        speed = 20 + boss.level,
        skills = {{ id = "skill_fireball", name = boss.skill or "BOSS之怒", type = "physical", power = 1.8, mpCost = 0, target = "single" }},
        alive = true, defending = false,
    }

    BattleManager.StartBattle({playerUnit}, {bossUnit}, boss.mapId or "starter_field", "worldboss")
    BattleManager.AddOnFinish(function(isVictory)
        if isVictory then
            local damage = boss.hp
            p.worldBossData.damageHistory[bossId] = (p.worldBossData.damageHistory[bossId] or 0) + damage
            table.insert(state.damageRank, { name = p.name or "玩家", damage = damage, time = os.time() })
            table.sort(state.damageRank, function(a, b) return (a.damage or 0) > (b.damage or 0) end)
            state.hp = 0
            state.isAlive = false
            state.killedAt = os.time()
            local silverReward = boss.rewardSilver or 100000
            local goldReward = boss.rewardGold or 100
            p.money = p.money or {}
            p.money.silver = (p.money.silver or 0) + silverReward
            p.money.gold = (p.money.gold or 0) + goldReward
            local expReward = 10000 + boss.level * 500
            p.exp = (p.exp or 0) + expReward
            local dropMsgs = {}
            if boss.drops then
                for _, drop in ipairs(boss.drops) do
                    if math.random() < (drop.rate or 0) then
                        InventoryManager.AddItem({ id = drop.id, type = "equip", count = drop.count or 1, name = drop.id })
                        table.insert(dropMsgs, drop.id)
                    end
                end
            end
            p.worldBossData.todayBossKills = (p.worldBossData.todayBossKills or 0) + 1
            p.worldBossData.lastKillTime = os.time()
            PlayerData.RecalcCombat(p)
            PlayerData.Save()
            local dropStr = #dropMsgs > 0 and "，获得：" .. table.concat(dropMsgs, ", ") or ""
            state.lastMsg = "击败了" .. boss.name .. "！经验+"..expReward.." 银元宝+"..silverReward..dropStr
        else
            state.lastMsg = "挑战" .. boss.name .. "失败！"
        end
    end)
    return true, "进入BOSS战斗！"
end

function M.GetLastResult(bossId)
    M.EnsureState()
    local state = bossState_[bossId]
    if not state then return "" end
    local r = state.lastMsg
    state.lastMsg = nil
    return r or ""
end

-- ============================================================================
-- 刷新BOSS
-- ============================================================================
function M.RefreshBosses()
    bossState_ = bossState_ or {}
    local now = os.date("*t")
    local currentMin = now.hour * 60 + now.min
    for _, boss in ipairs(M.Bosses) do
        local shouldRefresh = true
        if boss.spawnTime then
            local spawnMin = boss.spawnTime.hour * 60 + (boss.spawnTime.min or 0)
            shouldRefresh = math.abs(currentMin - spawnMin) <= 60
        end
        if shouldRefresh then
        bossState_[boss.id] = {
            isAlive = true,
            hp = boss.hp,
            maxHp = boss.hp,
            damageRank = {},
            lastRefresh = os.time(),
        }
        end
    end
end

-- ============================================================================
-- 获取排行
-- ============================================================================
function M.GetDamageRank(bossId)
    M.EnsureState()
    if not bossState_ or not bossState_[bossId] then return {} end
    return bossState_[bossId].damageRank or {}
end

-- ============================================================================
-- 获取玩家对指定BOSS的总伤害
-- ============================================================================
function M.GetPlayerDamage(bossId)
    local p = PlayerData.GetPlayer()
    if not p then return 0 end
    M.InitNewCharacter(p)
    return p.worldBossData.damageHistory[bossId] or 0
end

-- ============================================================================
-- 检查BOSS是否正在活动时间
-- ============================================================================
function M.IsBossActive(bossId)
    local boss = M.GetBossDef(bossId)
    if not boss or not boss.spawnTime then return true end
    local now = os.date("*t")
    local currentMin = now.hour * 60 + now.min
    local spawnMin = boss.spawnTime.hour * 60 + (boss.spawnTime.min or 0)
    local diff = math.abs(currentMin - spawnMin)
    return diff <= 60
end

return M

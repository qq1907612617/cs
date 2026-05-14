-- ============================================================================
-- DungeonManager.lua - 日常副本系统（问道一比一）
-- 兰若寺(75级) / 黑风洞(85级) / 烈火涧(95级) / 镇邪冢(105级)
-- 每天1次，组队/单人，真实战斗，掉落装备/首饰/材料
-- ============================================================================

local PlayerData = require "Core.PlayerData"
local BattleManager = require "Battle.BattleManager"
local MonsterData = require "Battle.MonsterData"
local PetManager = require "Systems.PetManager"
local InventoryManager = require "Systems.InventoryManager"
local ItemData = require "Systems.ItemData"

local M = {}

M.DUNGEONS = {

    baibangmang = { id="baibangmang", name="白帮忙", icon="🤝", levelReq=30, dailyLimit=1, floors=1, team=false, desc="帮助百姓完成随机委托", mapId="dungeon_baibangmang", bosses={"mob_rabbit","mob_fox"}, bossLevelMult=0, rewardMult=0.8, drops={{id="material_box",name="材料箱",rate=0.35,type="consumable"}} },
    shijuezhen = { id="shijuezhen", name="十绝阵", icon="🔯", levelReq=60, dailyLimit=1, floors=10, team=true, minTeam=3, desc="十绝阵逐层破阵，每层五行阵眼", mapId="dungeon_shijuezhen", bosses={"mob_snake","mob_wolf","mob_fox"}, bossLevelMult=3, rewardMult=1.8, drops={{id="resonance_stone",name="共鸣石",rate=0.25,type="gem"},{id="spirit_stone",name="灵石",rate=0.45,type="material",countMin=1,countMax=3}} },
    xiufajie = { id="xiufajie", name="修法界", icon="📿", levelReq=70, dailyLimit=1, floors=9, team=true, minTeam=3, desc="修法界护法连战，奖励法宝道法", mapId="dungeon_xiufajie", bosses={"mob_kunlun_guardian","mob_tower_guardian"}, bossLevelMult=5, rewardMult=2.0, drops={{id="gold_dust_high",name="高级金色粉材",rate=0.35,type="material"},{id="pet_exp_pill_m",name="仙兽丹",rate=0.2,type="consumable"}} },
    fumo = { id="fumo", name="伏魔殿", icon="👹", levelReq=81, dailyLimit=1, floors=5, team=true, minTeam=3, desc="高阶伏魔副本，层数越高奖励越高", mapId="dungeon_fumo", bosses={"mob_wolf","mob_snake"}, bossLevelMult=8, rewardMult=2.2, drops={{id="brace_jade",name="灵玉镯",rate=0.12,type="equip"},{id="saint_crystal",name="圣水晶",rate=0.3,type="material",countMin=2,countMax=4}} },
    lanruo = {
        id = "lanruo", name = "兰若寺", icon = "🏛",
        levelReq = 75, desc = "兰若寺中妖魔横行，铲除妖孽保卫圣地",
        mapId = "dungeon_lanruo",
        bosses = {"mob_rabbit", "mob_snake"},
        bossLevelMult = 0,
        rewardMult = 1.0,
        drops = {
            { id = "equip_sword_1", name = "兰若剑", rate = 0.1 },
            { id = "hp_potion_l", name = "大还魂丹", rate = 0.3 },
            { id = "mat_spirit", name = "灵石", rate = 0.4, countMin = 1, countMax = 3 },
        },
    },
    heifeng = {
        id = "heifeng", name = "黑风洞", icon = "🕳",
        levelReq = 85, desc = "黑风洞中妖气冲天，深入洞穴剿灭妖魔",
        mapId = "dungeon_heifeng",
        bosses = {"mob_wolf", "mob_fox"},
        bossLevelMult = 2,
        rewardMult = 1.3,
        drops = {
            { id = "equip_sword_2", name = "黑风刀", rate = 0.1 },
            { id = "hp_potion_l", name = "大还魂丹", rate = 0.3 },
            { id = "star_stone", name = "天星石", rate = 0.15, countMin = 1, countMax = 2 },
        },
    },
    liehuo = {
        id = "liehuo", name = "烈火涧", icon = "🔥",
        levelReq = 95, desc = "烈火涧中熔岩滚滚，火灵肆虐需高人镇压",
        mapId = "dungeon_liehuo",
        bosses = {"mob_fox", "mob_wolf"},
        bossLevelMult = 4,
        rewardMult = 1.6,
        drops = {
            { id = "equip_ring_2", name = "烈火戒", rate = 0.1 },
            { id = "hp_potion_l", name = "大还魂丹", rate = 0.3 },
            { id = "capture_net", name = "捕兽网", rate = 0.2 },
        },
    },
    zhenxie = {
        id = "zhenxie", name = "镇邪冢", icon = "💀",
        levelReq = 105, desc = "镇邪冢封印着千年邪魔，破除封印为民除害",
        mapId = "dungeon_zhenxie",
        bosses = {"mob_wolf", "mob_snake"},
        bossLevelMult = 6,
        rewardMult = 2.0,
        drops = {
            { id = "super_guiyuan_pill", name = "超级归元露", rate = 0.08 },
            { id = "hp_potion_l", name = "大还魂丹", rate = 0.3 },
            { id = "star_stone", name = "天星石", rate = 0.2, countMin = 2, countMax = 3 },
        },
    },
}

function M.InitNewCharacter(p)
    if not p then return end
    p.dungeonData = p.dungeonData or {}
    for _, dg in pairs(M.DUNGEONS) do
        if not p.dungeonData[dg.id] then
            p.dungeonData[dg.id] = { doneToday = false, totalClears = 0, bestRound = 0, bestFloor = 0, todayFloor = 0 }
        end
    end
end

function M.EnsureData(p)
    if not p then return end
    if not p.dungeonData then M.InitNewCharacter(p) end
    for _, dg in pairs(M.DUNGEONS) do
        p.dungeonData[dg.id] = p.dungeonData[dg.id] or { doneToday = false, totalClears = 0, bestRound = 0, bestFloor = 0, todayFloor = 0 }
    end
end

local function GetTeamSize(p)
    if not p or not p.team or not p.team.members then return 1 end
    local n = 0
    for _ in pairs(p.team.members) do n = n + 1 end
    return math.max(n, 1)
end

function M.CanDo(p, dungeonId)
    if not p then return false, "无角色数据" end
    M.EnsureData(p)
    M.CheckDailyReset(p)
    local dg = M.DUNGEONS[dungeonId]
    if not dg then return false, "副本不存在" end
    if (p.level or 1) < dg.levelReq then return false, "需要" .. dg.levelReq .. "级" end
    if dg.team and GetTeamSize(p) < (dg.minTeam or 1) then return false, "需要至少" .. tostring(dg.minTeam or 1) .. "人组队" end
    local data = p.dungeonData[dungeonId] or {}
    if data.doneToday then return false, "今日次数已用完" end
    if data.inDungeon then return false, "已在副本中" end
    return true, "可进入"
end

function M.Enter(p, dungeonId)
    if not p then return false, "无角色数据" end
    local can, msg = M.CanDo(p, dungeonId)
    if not can then return false, msg end

    local dg = M.DUNGEONS[dungeonId]
    M.EnsureData(p)

    -- 生成Boss战怪物（1个Boss+2个小怪）
    local monsters = {}
    local bossLevel = math.max(1, p.level + dg.bossLevelMult)
    for _, mobId in ipairs(dg.bosses) do
        local mob = MonsterData.CreateMonster(mobId, bossLevel)
        if mob then
            mob.maxHp = math.floor(mob.maxHp * 3)
            mob.hp = mob.maxHp
            mob.attack = math.floor(mob.attack * 1.5)
            mob.defense = math.floor(mob.defense * 1.3)
            mob.name = dg.name .. "·" .. mob.name
            table.insert(monsters, mob)
        end
    end
    for i = 1, 2 do
        local mob = MonsterData.CreateMonster("mob_rabbit", math.max(1, bossLevel - 2))
        if mob then
            mob.name = dg.name .. "小妖"
            table.insert(monsters, mob)
        end
    end
    if #monsters == 0 then return false, "无法生成副本怪物" end

    local data = p.dungeonData[dungeonId]
    data.inDungeon = true
    data.currentFloor = 1
    data.enterTime = os.time()
    PlayerData.Save()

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

    BattleManager.StartBattle(team, monsters, dg.mapId or "kunlun_mountain", "dungeon")
    BattleManager.AddOnFinish(function(isVictory)
        if isVictory then
            local data = p.dungeonData[dungeonId]
            data.doneToday = true
            data.inDungeon = false
            data.rewardClaimed = true
            data.totalClears = (data.totalClears or 0) + 1

            local floors = dg.floors or 1
            data.todayFloor = floors
            data.bestFloor = math.max(data.bestFloor or 0, floors)
            local exp = (2000 + p.level * 40 * dg.rewardMult) * floors
            local dao = (15 + math.floor(p.level / 5 * dg.rewardMult)) * floors
            local silver = (3000 + p.level * 60 * dg.rewardMult) * floors

            p.money = p.money or {}
            PlayerData.AddExp(p, math.floor(exp))
            p.daoXing = (p.daoXing or 0) + math.floor(dao)
            p.money.silver = (p.money.silver or 0) + math.floor(silver)

            -- 掉落
            for _, drop in ipairs(dg.drops) do
                if math.random() < drop.rate then
                    local count = math.random(drop.countMin or 1, drop.countMax or 1)
                    local tpl = ItemData.GetItemTemplate(drop.id)
                    local itemObj = nil
                    if tpl then
                        itemObj = {
                            id = tpl.id, name = tpl.name, desc = tpl.desc, icon = tpl.icon,
                            type = tpl.type or drop.type or "consumable", quality = tpl.quality or 1,
                            stackMax = tpl.stackMax or 99, sellPrice = tpl.sellPrice or 0,
                            effect = tpl.effect, count = count,
                        }
                    else
                        itemObj = { id = drop.id, name = drop.name, type = drop.type or "consumable", count = count }
                    end
                    InventoryManager.AddItem(itemObj, count)
                end
            end

            PlayerData.Save()
        end
    end)

    return true, "进入" .. dg.name .. "！消灭副本怪物！"
end

function M.ClaimReward(p, dungeonId)
    if not p then return false, "无角色数据" end
    M.EnsureData(p)
    if dungeonId and p.dungeonData[dungeonId] then
        local data = p.dungeonData[dungeonId]
        if data.rewardClaimed then return true, "副本奖励已结算" end
    end
    for _, data in pairs(p.dungeonData or {}) do
        if type(data) == "table" and data.rewardClaimed then return true, "副本奖励已结算" end
    end
    return false, "没有可领取的副本奖励"
end

function M.Leave(p)
    if not p then return false, "无角色数据" end
    M.EnsureData(p)
    for _, data in pairs(p.dungeonData or {}) do
        if type(data) == "table" and data.inDungeon then
            data.inDungeon = false
            data.currentFloor = nil
            PlayerData.Save()
            return true, "已离开副本"
        end
    end
    return true, "已离开副本"
end

--- 每日重置所有副本
function M.CheckDailyReset(p)
    if not p then return end
    M.EnsureData(p)
    local today = os.date("%Y%m%d")
    if p.lastDungeonDate ~= today then
        p.lastDungeonDate = today
        for dgId, data in pairs(p.dungeonData or {}) do
            if type(data) == "table" then data.doneToday = false; data.todayFloor = 0; data.rewardClaimed = false; data.rewardPending = nil; data.inDungeon = false end
        end
        PlayerData.Save()
    end
end

function M.GetStatus(p)
    if not p then p = PlayerData.GetPlayer() end
    if not p then return {} end
    M.EnsureData(p)
    local result = {}
    for dgId, dg in pairs(M.DUNGEONS) do
        local data = p.dungeonData[dgId] or {}
        result[dgId] = {
            doneToday = data.doneToday or false,
            totalClears = data.totalClears or 0,
            levelReq = dg.levelReq,
            name = dg.name,
            floors = dg.floors or 1,
            bestFloor = data.bestFloor or 0,
            todayFloor = data.todayFloor or 0,
            inDungeon = data.inDungeon or false,
            rewardClaimed = data.rewardClaimed or false,
            desc = dg.desc,
        }
    end
    return result
end

function M.GetDungeonList() return M.DUNGEONS end
function M.GetFloorReward(dungeonId, floor, p)
    local dg = M.DUNGEONS[dungeonId]; if not dg then return nil end
    floor = floor or 1; p = p or PlayerData.GetPlayer() or {level=1}
    local mult = (dg.rewardMult or 1) * (1 + (floor - 1) * 0.12)
    return { exp = math.floor(800 + (p.level or 1) * 25 * mult), dao = math.floor(5 + floor * mult), silver = math.floor(1000 + (p.level or 1) * 30 * mult), boss = floor == (dg.floors or 1) }
end
function M.GetEnterConditions(dungeonId) local dg=M.DUNGEONS[dungeonId]; if not dg then return nil end; return {levelReq=dg.levelReq, dailyLimit=dg.dailyLimit or 1, team=dg.team or false, minTeam=dg.minTeam or 1, floors=dg.floors or 1} end

return M

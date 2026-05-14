-- ============================================================================
-- PlayerData.lua - 玩家数据模型
-- 创建角色、属性计算、经验等级、存档读档
-- ============================================================================

local GameConfig = require "Config.GameConfig"
local ElementConfig = require "Config.ElementConfig"
-- cjson 是引擎内置全局变量，无需 require

---@class PlayerData
PlayerData = PlayerData or {}

local G = GameConfig.Game
local player_ = nil

-- ============================================================================
-- 创建新角色
-- ============================================================================
local function InitPlayer()
    if not player_ then return end

    -- 兼容旧存档：初始化新字段
    if player_.phasePoints == nil then player_.phasePoints = 0 end
    if player_.phaseAllocated == nil then player_.phaseAllocated = { gold = 0, wood = 0, water = 0, fire = 0, earth = 0 } end
    if player_.jewelry == nil then player_.jewelry = {} end
    if player_.jewelryBonus == nil then player_.jewelryBonus = { attack = 0, defense = 0, maxHp = 0, maxMp = 0, speed = 0 } end
    if player_.daoXingEffect == nil then player_.daoXingEffect = { attack = 0, defense = 0, maxHp = 0, speed = 0 } end
    if player_.guildSkills == nil then player_.guildSkills = { qiangshen = 0, shenti = 0, jifeng = 0, fahun = 0, wupo = 0 } end
    if player_.guildContribution == nil then player_.guildContribution = 0 end

    -- 日常活动字段初始化
    if player_.dailyShiji == nil then player_.dailyShiji = 0 end
    if player_.dailyChubao == nil then player_.dailyChubao = 0 end
    if player_.dailyXiangyao == nil then player_.dailyXiangyao = 0 end
    if player_.dailyFumo == nil then player_.dailyFumo = 0 end
    if player_.dailyBaxian == nil then player_.dailyBaxian = false end
    if player_.dailyTongtian == nil then player_.dailyTongtian = false end
    if player_.tongtianFloor == nil then player_.tongtianFloor = 1 end
    if player_.lastDailyDate == nil then player_.lastDailyDate = "" end
    if player_.lastSkillLearnDate == nil then player_.lastSkillLearnDate = "" end
    if player_.activityData == nil then player_.activityData = { dailyProgress = {}, weeklyProgress = {}, timedClaims = {}, claimedRewards = {}, lastDailyReset = "0", lastWeeklyReset = "0", todayScore = 0, totalScore = 0, running = {}, history = {} } end
    if player_.dailyActivity == nil then player_.dailyActivity = { completed = {}, score = 0, date = os.date("%Y%m%d") } end
    if player_.dailyActivityAddon == nil then player_.dailyActivityAddon = { date = os.date("%Y%m%d"), counts = {}, bestFloors = {}, rewardLogs = {} } end
    if player_.honor == nil then player_.honor = 0 end
    if player_.arenaScore == nil then player_.arenaScore = 0 end
    if player_.towerToken == nil then player_.towerToken = 0 end

    -- 每日重置检查
    local DailyActivity = require "Systems.DailyActivitySystem"
    DailyActivity.CheckDailyReset(player_)

    -- 新系统兼容初始化
    if player_.marriageData == nil then player_.marriageData = { married = false, spouseName = "", spouseId = "", marriedDate = 0, intimacy = 0, coupleSkillLevel = 1 } end
    if player_.babyData == nil then player_.babyData = { hasBaby = false, babyName = "", quality = "COMMON", level = 1, exp = 0, expToNext = 100, talent = { attack = 0, defense = 0, maxHp = 0, speed = 0 }, equipSlot = {}, intimacy = 0, isActive = false } end
    if player_.houseData == nil then player_.houseData = { level = 0, furniture = {}, garden = { plots = {}, maxPlots = 2 }, totalFurniturePoints = 0 } end
    if player_.guardianData == nil then player_.guardianData = { guardians = {}, activeSlots = {}, totalSlots = 2 } end
    if player_.nascentData == nil then player_.nascentData = { opened = false, grade = 0, cultivateLevel = 1, cultivateExp = 0, cultivateExpNext = 200, attackBonus = 0, defenseBonus = 0, maxHpBonus = 0 } end
    if player_.artifactData == nil then player_.artifactData = { owned = {}, equipped = nil } end
    if player_.leaderData == nil then player_.leaderData = { challengeCount = 0, lastChallengeDate = "" } end
    if player_.zhengDaoData == nil then player_.zhengDaoData = { clearedTiers = {}, currentTitle = "", challengeCount = 0, lastChallengeDate = "", statueElement = "" } end
    if player_.heroData == nil then player_.heroData = { winCount = 0, currentTitle = "", challengeCount = 0, lastChallengeDate = "" } end
    if player_.guardianChallengeData == nil then player_.guardianChallengeData = { lastChallengeDate = "", challengeCount = 0, clearedMaps = {} } end
    if player_.wuDaoData == nil then player_.wuDaoData = { comprehendedTiers = {}, comprehensionCount = 0 } end
    if player_.fashionData == nil then
        player_.fashionData = { owned = {}, wearing = nil }
    else
        player_.fashionData.owned = player_.fashionData.owned or {}
        player_.fashionData.wearing = player_.fashionData.wearing or player_.fashionData.active
        player_.fashionData.active = nil
    end
    if player_.soulData == nil then
        player_.soulData = { souls = {}, activeSoulId = nil }
        for _, sid in ipairs({"soul_gold","soul_wood","soul_water","soul_fire","soul_earth"}) do
            if not player_.soulData.souls[sid] then player_.soulData.souls[sid] = { level = 1, star = 0, exp = 0 } end
        end
    end
    if player_.gemData == nil then player_.gemData = { bag = {}, equipped = {}, totalLevel = 0 }
        for _, slot in ipairs({"weapon","armor","helmet","waist","shoes","necklace","jade_pendant","bracelet"}) do
            if not player_.gemData.equipped[slot] then player_.gemData.equipped[slot] = {} end
        end
    end
    if player_.mountData == nil then player_.mountData = { ownedMounts = {}, activeMount = "" } end
    if player_.brotherhoodData == nil then player_.brotherhoodData = { brotherhoodId = "", title = "", joinedAt = 0 } end
    if player_.shenhunData == nil then
        player_.shenhunData = {
            open = false, stage = 1, level = 0, activated_points = {},
            unlocked_slots = { [1] = true, [2] = false, [3] = false, [4] = false, [5] = false },
            active_plan_index = 1,
            plans = {
                [1] = { plan_index = 1, slots = { [1] = { slot_id = 1, taiyin_uid = 0 }, [2] = { slot_id = 2, taiyin_uid = 0 }, [3] = { slot_id = 3, taiyin_uid = 0 }, [4] = { slot_id = 4, taiyin_uid = 0 }, [5] = { slot_id = 5, taiyin_uid = 0 } } },
                [2] = { plan_index = 2, slots = { [1] = { slot_id = 1, taiyin_uid = 0 }, [2] = { slot_id = 2, taiyin_uid = 0 }, [3] = { slot_id = 3, taiyin_uid = 0 }, [4] = { slot_id = 4, taiyin_uid = 0 }, [5] = { slot_id = 5, taiyin_uid = 0 } } },
            },
            taiyin_bag = {}, summon_stage = 1, maxed = false, update_time = 0,
        }
    end
end

function PlayerData.CreateNew(name, elementId, gender, appearance)
    local elem = ElementConfig.GetElement(elementId)
    if not elem then
        print("[PlayerData] ERROR: Invalid element: " .. tostring(elementId))
        return nil
    end

    local baseBonus = elem.bonus
    player_ = {
        -- 基础信息
        name       = name,
        element    = elementId,
        gender     = gender or "male",
        appearance = appearance or 1,
        level      = 1,
        exp        = 0,
        expToNext  = G.LEVEL_UP_BASE_EXP,
        title      = "",

        -- 基础属性
        strength     = 10 + baseBonus.strength * 2,
        intelligence = 10 + baseBonus.intelligence * 2,
        vitality     = 10 + baseBonus.vitality * 2,
        endurance    = 10 + baseBonus.endurance * 2,
        agility      = 10 + baseBonus.agility * 2,
        freePoints   = 0,

        -- 相性点 (每级1点, 最高30点)
        phasePoints = 0,
        phaseAllocated = {
            gold   = 0,
            wood   = 0,
            water  = 0,
            fire   = 0,
            earth  = 0,
        },

        -- 战斗属性 (由 RecalcCombat 计算)
        maxHp  = 0,
        maxMp  = 0,
        hp     = 0,
        mp     = 0,
        attack    = 0,
        defense   = 0,
        magicAtk  = 0,
        magicDef  = 0,
        speed     = 0,
        critRate  = 0.05,
        critDmg   = 1.5,
        -- 道行属性(由DaoxingSystem提供加成)
        daoXingEffect = {
            attack   = 0,
            defense  = 0,
            maxHp    = 0,
            speed    = 0,
        },
        -- 首饰属性加成
        jewelryBonus = {
            attack  = 0,
            defense = 0,
            maxHp   = 0,
            maxMp   = 0,
            speed   = 0,
        },

        -- 货币
        money = {
            gold   = 0,     -- 金元券 (充值)
            silver = 100,   -- 银元宝
            copper = 1000,  -- 铜钱
        },

        -- 装备栏
        equipment = {},

        -- 首饰栏 (项链/玉佩/手镯)
        jewelry = {},

        -- 背包
        bag = {},

        -- 宠物
        pets = {},
        activePet = nil,

        -- 技能 (师门技能)
        skills = {},

        -- 社交
        friends = {},
        guild   = nil,
        -- 帮派技能
        guildSkills = {
            qiangshen = 0,  -- 强身(气血)
            shenti    = 0,  -- 神体(防御)
            jifeng    = 0,  -- 疾风(速度)
            fahun     = 0,  -- 法魂(法攻)
            wupo      = 0,  -- 武魄(物攻)
        },
        guildContribution = 0,

        -- 任务
        quests = {
            active    = {},
            completed = {},
        },

        -- 当前位置
        location = {
            map  = "starter_village",
            posX = 0.5,
            posY = 0.7,
        },

        -- 统计
        stats = {
            totalBattles = 0,
            totalWins    = 0,
            totalKills   = 0,
            playTime     = 0,
            createTime   = os.time and os.time() or 0,
        },
    }

    InitPlayer()

    PlayerData.RecalcCombat(player_)
    player_.hp = player_.maxHp
    player_.mp = player_.maxMp

    print("[PlayerData] Created: " .. name .. " [" .. elem.fullName .. "]")
    return player_
end

-- ============================================================================
-- 战斗属性计算(含时装/法宝/套装加成)
-- ============================================================================
function PlayerData.RecalcCombat(p)
    if not p then return end
    p.maxHp    = 100 + (p.vitality or 0) * 8 + (p.endurance or 0) * 4 + (p.level or 1) * 15
    p.maxMp    = 50  + (p.intelligence or 0) * 6 + (p.vitality or 0) * 2 + (p.level or 1) * 8
    p.attack   = (p.strength or 0) * 3 + (p.level or 1) * 2
    p.defense  = (p.endurance or 0) * 2 + (p.vitality or 0) * 1 + (p.level or 1) * 1
    p.magicAtk = (p.intelligence or 0) * 3 + (p.level or 1) * 2
    p.magicDef = (p.intelligence or 0) * 1 + (p.endurance or 0) * 2 + (p.level or 1) * 1
    p.speed    = (p.agility or 0) * 2 + (p.level or 1) * 1

    -- 相性加成（金→法伤 / 木→气血 / 水→防御 / 火→速度 / 土→物攻）
    local pa = p.phaseAllocated or { gold = 0, wood = 0, water = 0, fire = 0, earth = 0 }
    p.magicAtk = p.magicAtk + (pa.gold or 0) * 5
    p.maxHp    = p.maxHp    + (pa.wood or 0) * 20
    p.defense  = p.defense  + (pa.water or 0) * 3
    p.speed    = p.speed    + (pa.fire or 0) * 2
    p.attack   = p.attack   + (pa.earth or 0) * 5

    -- 安全应用加成：pcall 包裹每个模块，避免单个模块崩溃导致整体退出
    local function safeApplyBonus(label, fn)
        local ok, bonus = pcall(fn)
        if not ok then
            print("[RecalcCombat] " .. label .. " error: " .. tostring(bonus))
            return
        end
        if type(bonus) ~= "table" then return end
        for k, v in pairs(bonus) do
            if p[k] and type(v) == "number" then p[k] = p[k] + v end
        end
    end

    -- 时装加成
    safeApplyBonus("FashionManager", function()
        return require("Systems.FashionManager").CalcFashionBonus(p)
    end)

    -- 法宝加成
    safeApplyBonus("ArtifactManager", function()
        return require("Systems.ArtifactManager").CalcBonus(p)
    end)

    -- 首饰加成
    safeApplyBonus("jewelryBonus", function()
        return p.jewelryBonus or {}
    end)

    -- 道行加成
    local dOk, dBonus = pcall(function()
        return require("Systems.DaoxingSystem").GetStatBonus(p)
    end)
    if dOk and type(dBonus) == "table" then
        p.daoXingEffect = dBonus
        for k, v in pairs(dBonus) do
            if p[k] and type(v) == "number" then p[k] = p[k] + v end
        end
    elseif not dOk then
        print("[RecalcCombat] DaoxingSystem error: " .. tostring(dBonus))
    end

    -- 天星加成
    safeApplyBonus("TianXingSystem", function()
        return require("Systems.TianXingSystem").GetStarBonus(p)
    end)

    -- 境界突破加成（相性基础点数已在上方直接计算）
    safeApplyBonus("PhaseSystem", function()
        return require("Systems.PhaseSystem").CalcBonus(p)
    end)

    -- 五神山修仙加成
    safeApplyBonus("WuShenShanSystem", function()
        return require("Systems.WuShenShanSystem").CalcBonus(p)
    end)

    -- 仙器加成
    safeApplyBonus("FairyWeaponManager", function()
        return require("Systems.FairyWeaponManager").CalcBonus(p)
    end)

    -- 居所家具加成
    safeApplyBonus("HouseManager", function()
        return require("Systems.HouseManager").GetFurnitureBonus(p)
    end)

    -- 装备共鸣+封印加成
    safeApplyBonus("EquipResonance", function()
        return require("Systems.EquipResonanceManager").CalcResonance(p)
    end)
    safeApplyBonus("EquipSeal", function()
        return require("Systems.EquipResonanceManager").CalcSealBonus(p)
    end)

    -- 夫妻加成
    safeApplyBonus("MarriageManager", function()
        return require("Systems.MarriageManager").GetCoupleBonus(p)
    end)

    -- 娃娃加成
    safeApplyBonus("BabyManager", function()
        return require("Systems.BabyManager").GetBabyCombatBonus(p)
    end)

    -- 守护加成
    safeApplyBonus("GuardianManager", function()
        return require("Systems.GuardianManager").GetGuardianCombatBonus(p)
    end)

    -- 元婴加成
    safeApplyBonus("NascentManager", function()
        return require("Systems.NascentManager").GetNascentBonus(p)
    end)

    -- 掌门加成
    safeApplyBonus("LeaderManager", function()
        return require("Systems.LeaderManager").GetLeaderBonus(p)
    end)

    -- 英雄会加成
    safeApplyBonus("HeroAssemblyManager", function()
        return require("Systems.HeroAssemblyManager").GetHeroBonus(p)
    end)

    -- 守护神加成
    safeApplyBonus("MapGuardianManager", function()
        return require("Systems.MapGuardianManager").GetGuardianBonus(p)
    end)

    -- 悟道加成
    safeApplyBonus("WuDaoManager", function()
        return require("Systems.WuDaoManager").GetWuDaoBonus(p)
    end)

    -- 神魂加成
    safeApplyBonus("SoulManager", function()
        return require("Systems.SoulManager").GetSoulBonus(p)
    end)

    -- 宝石加成
    safeApplyBonus("GemManager", function()
        return require("Systems.GemManager").GetGemBonus(p)
    end)

    -- 坐骑加成
    safeApplyBonus("MountManager", function()
        return require("Systems.MountManager").GetMountCombatBonus(p)
    end)

    -- 神魂加成
    safeApplyBonus("ShenHunManager", function()
        return require("Systems.ShenHunManager").GetShenhunCombatBonus(p)
    end)

    -- 帮派技能加成
    local gs = p.guildSkills or {}
    if gs.qiangshen and gs.qiangshen > 0 then p.maxHp = p.maxHp + gs.qiangshen * 30 end
    if gs.shenti and gs.shenti > 0 then p.defense = p.defense + gs.shenti * 3 end
    if gs.jifeng and gs.jifeng > 0 then p.speed = p.speed + gs.jifeng * 2 end
    if gs.fahun and gs.fahun > 0 then p.magicAtk = p.magicAtk + gs.fahun * 5 end
    if gs.wupo and gs.wupo > 0 then p.attack = p.attack + gs.wupo * 5 end

    -- 装备相性加成（展开 allPhase → 5个具体相性，allAttr → 5项属性）
    -- 注意：装备基础属性 + 词条属性 由 InventoryManager.RecalcAllStats 通过 GetEquipTotalStats 处理
    -- 此处只处理每个装备实例上的 phaseBonus 字段
    if p.equipment then
        local ItemData = require "Systems.ItemData"
        for _, slotKey in ipairs({"weapon","helmet","armor","waist","shoes","necklace","jade_pendant","bracelet"}) do
            local equip = p.equipment[slotKey]
            if equip and equip.phaseBonus then
                local expanded = ItemData.ExpandPhaseBonus(equip.phaseBonus)
                local combat = ItemData.PhaseBonusToCombatBonus(expanded)
                for k, v in pairs(combat) do
                    if p[k] and type(v) == "number" then
                        p[k] = p[k] + v
                    end
                end
            end
        end
    end

    -- 装备/套装加成由InventoryManager.RecalcAllStats处理

    if p.hp and p.maxHp and p.hp > p.maxHp then p.hp = p.maxHp end
    if p.mp and p.maxMp and p.mp > p.maxMp then p.mp = p.maxMp end
end

-- ============================================================================
-- 经验与升级
-- ============================================================================
function PlayerData.AddExp(p, amount)
    if not p then return end
    p.exp = p.exp + amount
    local leveled = false

    while p.exp >= p.expToNext and p.level < G.MAX_LEVEL do
        p.exp = p.exp - p.expToNext
        p.level = p.level + 1
        p.freePoints = p.freePoints + G.STAT_POINTS_PER_LVL
        p.phasePoints = p.phasePoints + 1  -- 每级1相性点
        p.expToNext = math.floor(G.LEVEL_UP_BASE_EXP * (G.LEVEL_UP_EXP_FACTOR ^ p.level))
        leveled = true

        -- 自动成长属性
        local elem = ElementConfig.GetElement(p.element)
        if elem then
            local b = elem.bonus
            p.strength     = p.strength     + b.strength
            p.intelligence = p.intelligence + b.intelligence
            p.vitality     = p.vitality     + b.vitality
            p.endurance    = p.endurance    + b.endurance
            p.agility      = p.agility      + b.agility
        end

        print("[PlayerData] Level Up! Lv." .. p.level)
    end

    if leveled then
        PlayerData.RecalcCombat(p)
        p.hp = p.maxHp
        p.mp = p.maxMp

        -- 升级音效
        local AudioManager = require "Systems.AudioManager"
        AudioManager.PlaySFX(AudioManager.SFX.LEVEL_UP)

        -- 任务进度
        local QuestManager = require "Systems.QuestManager"
        QuestManager.UpdateProgress("reach_level", p.level, 1)

        local AchievementManager = require "Systems.AchievementManager"
        AchievementManager.SetStat("level", p.level)
    end
end

-- ============================================================================
-- 初始化 + 属性重算（由 SaveSystem 加载后调用）
-- ============================================================================

--- 初始化兼容字段并重算战斗属性（加载存档后必调）
function PlayerData.InitAndRecalc()
    if not player_ then return end
    InitPlayer()
    PlayerData.RecalcCombat(player_)
    print("[PlayerData] InitAndRecalc done: " .. (player_.name or "???") .. " Lv." .. (player_.level or 1))
end

-- ============================================================================
-- 存档 / 读档（统一走 SaveSystem）
-- 保留 Save/Load/HasSave 接口供旧代码兼容，内部转发到 SaveSystem
-- ============================================================================

--- 兼容旧系统调用：创建玩家战斗单位
function PlayerData.CreatePlayerUnit(p)
    local BattleManager = require "Battle.BattleManager"
    return BattleManager.CreatePlayerUnit(p or player_)
end

function PlayerData.Save()
    local Save = require "Core.SaveSystem"
    if not player_ then
        print("[PlayerData] No player to save")
        return false
    end
    Save.MarkDirtyAndSync()
    return true
end

function PlayerData.Load()
    -- 本地兜底加载（同步，仅当 SaveSystem 不可用时使用）
    if not fileSystem:FileExists("player_save.json") then
        print("[PlayerData] No save file found")
        return nil
    end

    local file = File:new("player_save.json", FILE_READ)
    if file then
        local jsonStr = file:ReadLine()
        file:Close()
        file:delete()
        if jsonStr and #jsonStr > 0 then
            local ok, data = pcall(cjson.decode, jsonStr)
            if ok and data then
                player_ = data
                InitPlayer()
                PlayerData.RecalcCombat(player_)
                print("[PlayerData] Loaded (local): " .. (player_.name or "???"))
                return player_
            end
        end
    end

    print("[PlayerData] Load failed")
    return nil
end

function PlayerData.HasSave()
    local Save = require "Core.SaveSystem"
    if Save.IsLoaded() then
        return player_ ~= nil and player_.name ~= nil
    end
    return fileSystem:FileExists("player_save.json")
end

function PlayerData.GetPlayer()
    return player_
end

function PlayerData.SetPlayer(p)
    player_ = p
end

return PlayerData

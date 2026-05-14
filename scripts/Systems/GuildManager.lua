-- ============================================================================
-- GuildManager.lua - 帮派管理器
-- 创建/加入/退出帮派、捐献、帮派任务、帮派技能
-- ============================================================================

local GuildData  = require "Config.GuildData"
local PlayerData = require "Core.PlayerData"
local QuestManager = require "Systems.QuestManager"
local BattleManager = require "Battle.BattleManager"

---@class GuildManager
local M = {}

-- 玩家创建的帮派数据存储(运行时 + player.guildInfo.createdGuildData 自动持久化)
-- Structure: { [guildId] = { id, name, level, fund, members, maxMembers, notice, createTime, leaderName } }
M.Guilds = {}



local CANONICAL_GUILD_SKILL_ORDER = { "qiangshen", "shenti", "jifeng", "fahun", "wupo" }
local DEFAULT_GUILD_SKILLS = { qiangshen = 0, shenti = 0, jifeng = 0, fahun = 0, wupo = 0 }

local function CopyDefaultGuildSkills()
    local t = {}
    for k, v in pairs(DEFAULT_GUILD_SKILLS) do t[k] = v end
    return t
end

local function CountMembers(guild)
    if not guild then return 0 end
    if guild.memberCount then return guild.memberCount end
    local count = 0
    for _ in pairs(guild.members or {}) do count = count + 1 end
    return count
end

local function SafeMoney(p)
    p.money = p.money or {}
    p.money.copper = p.money.copper or 0
    p.money.silver = p.money.silver or 0
end

local function MergeGuildSkills(p)
    p.guildSkills = p.guildSkills or CopyDefaultGuildSkills()
    p.guildInfo.skillLevels = p.guildInfo.skillLevels or {}
    for skillId, level in pairs(p.guildSkills or {}) do
        if type(level) == "number" and level > 0 and (p.guildInfo.skillLevels[skillId] or 0) < level then
            p.guildInfo.skillLevels[skillId] = level
        end
    end
    for skillId, level in pairs(p.guildInfo.skillLevels or {}) do
        if type(level) == "number" and level > 0 and (p.guildSkills[skillId] or 0) < level then
            p.guildSkills[skillId] = level
        end
    end
end

local function GetUtf8Len(str)
    if not str or type(str) ~= "string" then return 0 end
    local len = 0
    local i = 1
    local bytes = #str
    while i <= bytes do
        local c = string.byte(str, i) or 0
        if c < 0x80 then
            i = i + 1
        elseif c < 0xE0 then
            i = i + 2
        elseif c < 0xF0 then
            i = i + 3
        else
            i = i + 4
        end
        len = len + 1
    end
    return len
end

local function AddGuildContribution(p, amount)
    amount = math.max(0, math.floor(amount or 0))
    if amount <= 0 then return end
    p.guildInfo.contribution = (p.guildInfo.contribution or 0) + amount
    p.guildContribution = (p.guildContribution or 0) + amount
    if type(p.guild) == "table" then
        p.guild.contribution = p.guildInfo.contribution
    end
    local ok, AchievementManager = pcall(require, "Systems.AchievementManager")
    if ok and AchievementManager and AchievementManager.UpdateStat then
        AchievementManager.UpdateStat("guildContribution", amount)
    end
end

local function SpendGuildContribution(p, amount)
    amount = math.max(0, math.floor(amount or 0))
    if (p.guildInfo.contribution or 0) < amount then return false end
    p.guildInfo.contribution = math.max(0, (p.guildInfo.contribution or 0) - amount)
    p.guildContribution = math.max(0, (p.guildContribution or 0) - amount)
    if type(p.guild) == "table" then
        p.guild.contribution = p.guildInfo.contribution
    end
    return true
end

local function GetSkillManagerGuildDef(skillId)
    local ok, SkillManager = pcall(require, "Systems.SkillManager")
    if ok and SkillManager and SkillManager.GuildSkills then
        return SkillManager.GuildSkills[skillId]
    end
    return nil
end

local function BuildGuildSkillDef(skillId, currentLevel)
    currentLevel = currentLevel or 0
    local skillDef = GetSkillManagerGuildDef(skillId)
    if skillDef then
        local contribBase = skillDef.contribution or 10
        local silverBase = skillDef.silver or 1000
        return {
            id = skillDef.id or skillId,
            name = skillDef.name or skillId,
            desc = skillDef.desc or "",
            attrDesc = skillDef.desc or "",
            maxLevel = skillDef.maxLevel or 160,
            unlockGuildLevel = skillDef.unlockGuildLevel or 1,
            cost = { contribution = (currentLevel + 1) * contribBase, silver = (currentLevel + 1) * silverBase },
        }
    end

    skillDef = GuildData.GetGuildSkill(skillId)
    if skillDef then
        local grow = skillDef.costGrow or 1
        local contributionCost = math.floor((skillDef.costPerLevel or 2000) * (grow ^ currentLevel))
        return {
            id = skillDef.id,
            name = skillDef.name,
            desc = skillDef.desc or "",
            attrDesc = skillDef.attrDesc or "",
            maxLevel = skillDef.maxLevel or 20,
            unlockGuildLevel = skillDef.unlockGuildLevel or 1,
            cost = { contribution = contributionCost, silver = 0 },
        }
    end
    return nil
end

local function GetPlayerCreatedGuildIdPrefix(guildId)
    return guildId and string.sub(tostring(guildId), 1, 7) == "player_"
end

-- ============================================================================
-- 初始化
-- ============================================================================
function M.InitNewCharacter(p)
    if not p then return end
    p.guildInfo = p.guildInfo or {
        guildId      = nil,       -- 所属帮派ID
        guildName    = nil,       -- 帮派名称(兼容持久化展示)
        position     = nil,       -- 职位
        contribution = 0,         -- 贡献值
        dailyTasks   = {},        -- 今日已完成帮派任务 { [taskId] = count }
        lastTaskReset = "0",      -- 上次任务重置日期
        skillLevels  = {},        -- 帮派技能等级 { [skillId] = level }
        createdGuildData = nil,   -- 玩家创建的帮派数据结构(自动持久化)
    }
    p.guildSkills = p.guildSkills or CopyDefaultGuildSkills()
    p.guildContribution = p.guildContribution or 0
    print("[GuildManager] InitNewCharacter done")
end

function M.SyncGuildState(p)
    if not p or not p.guildInfo then return end
    p.guildSkills = p.guildSkills or CopyDefaultGuildSkills()
    p.guildInfo.dailyTasks = p.guildInfo.dailyTasks or {}
    p.guildInfo.skillLevels = p.guildInfo.skillLevels or {}

    if not p.guildInfo.guildId then
        p.guild = nil
        return
    end

    MergeGuildSkills(p)
    p.guildContribution = p.guildInfo.contribution or p.guildContribution or 0

    local oldGuildTable = type(p.guild) == "table" and p.guild or nil
    local guild = GuildData.FindNPCGuild(p.guildInfo.guildId) or M.FindPlayerGuild(p.guildInfo.guildId)
    local guildName = (guild and guild.name) or p.guildInfo.guildName or (oldGuildTable and oldGuildTable.name) or tostring(p.guildInfo.guildId)
    p.guildInfo.guildName = guildName

    p.guild = {
        id = p.guildInfo.guildId,
        name = guildName,
        joined = true,
        joinDate = oldGuildTable and oldGuildTable.joinDate or (os.time and os.time() or 0),
        position = p.guildInfo.position or GuildData.Position.MEMBER,
        contribution = p.guildInfo.contribution or 0,
        dailyTasks = p.guildInfo.dailyTasks,
        lastTaskReset = p.guildInfo.lastTaskReset,
        skillLevels = p.guildInfo.skillLevels,
        createdGuildData = p.guildInfo.createdGuildData,
    }
end

function M.EnsureGuildData(p)
    if not p then return end
    if not p.guildInfo then
        if type(p.guild) == "table" and p.guild.id then
            p.guildInfo = {
                guildId = p.guild.id,
                guildName = p.guild.name,
                position = p.guild.position or GuildData.Position.MEMBER,
                contribution = p.guild.contribution or p.guildContribution or 0,
                dailyTasks = p.guild.dailyTasks or {},
                lastTaskReset = p.guild.lastTaskReset or "0",
                skillLevels = p.guild.skillLevels or p.guildSkills or {},
                createdGuildData = p.guild.createdGuildData,
            }
        else
            M.InitNewCharacter(p)
        end
    end
    if not p.guildInfo.dailyTasks then p.guildInfo.dailyTasks = {} end
    if not p.guildInfo.skillLevels then p.guildInfo.skillLevels = {} end
    if p.guildInfo.contribution == nil then p.guildInfo.contribution = p.guildContribution or 0 end
    if p.guildInfo.guildId and type(p.guild) == "table" and p.guild.createdGuildData and not p.guildInfo.createdGuildData then
        p.guildInfo.createdGuildData = p.guild.createdGuildData
    end
    if p.guildInfo.guildId and p.guildInfo.createdGuildData then
        M.Guilds[p.guildInfo.guildId] = p.guildInfo.createdGuildData
    end
    SafeMoney(p)
    M.SyncGuildState(p)
end

-- ============================================================================
-- 帮派每日重置
-- ============================================================================
function M.CheckDailyReset(p)
    if not p or not p.guildInfo then return end
    local today = os.date and os.date("%Y%m%d") or "0"
    if today ~= (p.guildInfo.lastTaskReset or "0") then
        p.guildInfo.dailyTasks = {}
        p.guildInfo.lastTaskReset = today
    end
end

-- ============================================================================
-- 加入帮派
-- ============================================================================
function M.JoinGuild(guildId)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    M.EnsureGuildData(p)

    if p.guildInfo.guildId then
        return false, "已有帮派，需先退出"
    end

    local guild = GuildData.FindNPCGuild(guildId) or M.FindPlayerGuild(guildId)
    if not guild then return false, "帮派不存在" end

    local memberCount = CountMembers(guild)
    local maxMembers = guild.maxMembers or 50
    if memberCount >= maxMembers then
        return false, "帮派已满"
    end

    if guild.requireLevel and (p.level or 1) < guild.requireLevel then
        return false, "需要达到" .. guild.requireLevel .. "级"
    end

    if guild.autoJoin == false then
        return false, "该帮派需要审核，已提交申请"
    end

    p.guildInfo.guildId = guildId
    p.guildInfo.guildName = guild.name
    p.guildInfo.position = GuildData.Position.MEMBER
    p.guildInfo.contribution = 0
    p.guildInfo.dailyTasks = {}
    p.guildInfo.skillLevels = p.guildInfo.skillLevels or {}
    if guild.members then guild.members[p.name or "道友"] = GuildData.Position.MEMBER end
    if guild.memberCount then guild.memberCount = math.min(maxMembers, guild.memberCount + 1) end
    M.SyncGuildState(p)

    PlayerData.Save()
    QuestManager.UpdateProgress("join_guild", "any", 1)
    QuestManager.UpdateProgress("join_guild", guildId, 1)
    print("[GuildManager] Joined guild: " .. guild.name)
    return true, "成功加入" .. guild.name
end

-- ============================================================================
-- 退出帮派
-- ============================================================================
function M.LeaveGuild()
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    M.EnsureGuildData(p)

    if not p.guildInfo.guildId then
        return false, "尚未加入帮派"
    end

    if p.guildInfo.position == GuildData.Position.LEADER then
        return false, "帮主不能直接退出，请先转让帮主"
    end

    local oldGuild = p.guildInfo.guildId
    local guild = GuildData.FindNPCGuild(oldGuild) or M.FindPlayerGuild(oldGuild)

    -- 清理成员列表/人数
    if guild and guild.members then
        guild.members[p.name or "道友"] = nil
    end
    if guild and guild.memberCount then
        guild.memberCount = math.max(0, guild.memberCount - 1)
    end

    p.guildInfo.guildId = nil
    p.guildInfo.guildName = nil
    p.guildInfo.position = nil
    p.guildInfo.contribution = 0
    p.guildInfo.dailyTasks = {}
    p.guildInfo.createdGuildData = nil
    p.guildContribution = 0
    M.SyncGuildState(p)

    PlayerData.Save()
    print("[GuildManager] Left guild: " .. tostring(oldGuild))
    return true, "已退出帮派"
end

-- ============================================================================
-- 帮派捐献
-- ============================================================================
function M.Donate(amount)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    M.EnsureGuildData(p)

    if not p.guildInfo.guildId then
        return false, "尚未加入帮派"
    end

    amount = amount or 500
    if (p.money.copper or 0) < amount then
        return false, "铜钱不足"
    end

    M.CheckDailyReset(p)
    local taskId = "gt_donate"
    local taskDef = GuildData.GetGuildTask(taskId)
    local done = p.guildInfo.dailyTasks[taskId] or 0
    if taskDef and done >= taskDef.dailyLimit then
        return false, "今日捐献次数已用完"
    end

    -- 扣铜钱，并注入帮派资金/帮贡
    p.money.copper = p.money.copper - amount

    local guild = GuildData.FindNPCGuild(p.guildInfo.guildId) or M.FindPlayerGuild(p.guildInfo.guildId)
    if guild then guild.fund = (guild.fund or 0) + amount end

    local contrib = taskDef and taskDef.rewards.contribution or 50
    AddGuildContribution(p, contrib)

    -- 增加经验
    local expReward = taskDef and taskDef.rewards.exp or 100
    PlayerData.AddExp(p, expReward)

    -- 记录次数
    p.guildInfo.dailyTasks[taskId] = done + 1
    M.SyncGuildState(p)

    PlayerData.Save()
    print("[GuildManager] Donated " .. amount .. " copper, contribution+" .. contrib)
    return true, "捐献成功! 贡献+" .. contrib .. " 经验+" .. expReward
end

-- ============================================================================
-- 帮派巡逻(战斗型任务 - 真实战斗)
-- ============================================================================
function M.DoPatrol()
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    M.EnsureGuildData(p)

    if not p.guildInfo.guildId then
        return false, "尚未加入帮派"
    end

    M.CheckDailyReset(p)
    local taskId = "gt_patrol"
    local taskDef = GuildData.GetGuildTask(taskId)
    if not taskDef then return false, "任务不存在" end

    local done = p.guildInfo.dailyTasks[taskId] or 0
    if done >= taskDef.dailyLimit then
        return false, "今日巡逻次数已用完"
    end

    local playerUnit = PlayerData.CreatePlayerUnit(p)
    if not playerUnit then return false, "无法创建战斗单位" end

    local mobLevel = p.level
    local enemyUnit = {
        id = "guild_patrol_mob", name = "帮派巡逻·山贼", level = mobLevel, element = "EARTH",
        isPlayer = false, isPet = false,
        maxHp = 800 + mobLevel * 20, hp = 800 + mobLevel * 20,
        maxMp = 100, mp = 100,
        attack = 40 + mobLevel * 4, defense = 20 + mobLevel * 2,
        magicAtk = 30 + mobLevel * 3, magicDef = 15 + mobLevel * 2,
        speed = 15 + mobLevel,
        skills = {{ id = "skill_claw", name = "山贼突袭", type = "physical", power = 1.2, mpCost = 0, target = "single" }},
        alive = true, defending = false,
    }

    BattleManager.StartBattle({playerUnit}, {enemyUnit}, p.location and p.location.map or "main_city", "guild_patrol")
    BattleManager.AddOnFinish(function(isVictory)
        if isVictory then
            local rewards = taskDef.rewards
            AddGuildContribution(p, rewards.contribution or 0)
            if rewards.exp then PlayerData.AddExp(p, rewards.exp) end
            if rewards.copper then p.money.copper = (p.money.copper or 0) + rewards.copper end
            p.guildInfo.dailyTasks[taskId] = done + 1
            M.SyncGuildState(p)
            PlayerData.Save()
        else
            p.guildInfo.dailyTasks[taskId] = done + 1
            M.SyncGuildState(p)
            PlayerData.Save()
        end
    end)
    return true, "进入帮派巡逻战斗！"
end

-- ============================================================================
-- 帮派讨伐(战斗型任务 - 真实战斗)
-- ============================================================================
function M.DoBossFight()
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    M.EnsureGuildData(p)

    if not p.guildInfo.guildId then
        return false, "尚未加入帮派"
    end

    M.CheckDailyReset(p)
    local taskId = "gt_boss"
    local taskDef = GuildData.GetGuildTask(taskId)
    if not taskDef then return false, "任务不存在" end

    local done = p.guildInfo.dailyTasks[taskId] or 0
    if done >= taskDef.dailyLimit then
        return false, "今日讨伐已完成"
    end

    -- 创建真实Boss战斗
    local bossLevel = p.level + 5
    local bossUnit = {
        id = "guild_boss", name = "帮派讨伐·妖王", level = bossLevel, element = "FIRE",
        isPlayer = false, isPet = false,
        maxHp = 3000 + bossLevel * 50, hp = 3000 + bossLevel * 50,
        maxMp = 500, mp = 500,
        attack = 100 + bossLevel * 8, defense = 50 + bossLevel * 4,
        magicAtk = 80 + bossLevel * 6, magicDef = 40 + bossLevel * 3,
        speed = 20 + bossLevel,
        skills = {{ id = "skill_fireball", name = "妖王怒吼", type = "physical", power = 1.6, mpCost = 0, target = "single" }},
        alive = true, defending = false,
    }
    local playerUnit = PlayerData.CreatePlayerUnit(p)
    if not playerUnit then return false, "无法创建战斗单位" end

    BattleManager.StartBattle({playerUnit}, {bossUnit}, p.location and p.location.map or "main_city", "guild")
    BattleManager.AddOnFinish(function(isVictory)
        if isVictory then
            local rewards = taskDef.rewards
            AddGuildContribution(p, rewards.contribution or 0)
            if rewards.exp then PlayerData.AddExp(p, rewards.exp) end
            if rewards.silver then p.money.silver = (p.money.silver or 0) + rewards.silver end
            p.guildInfo.dailyTasks[taskId] = done + 1
            M.SyncGuildState(p)
            PlayerData.Save()
            M._lastResult = "讨伐胜利! 贡献+" .. (rewards.contribution or 0) .. " 银元宝+" .. (rewards.silver or 0)
        else
            p.guildInfo.dailyTasks[taskId] = done + 1
            M.SyncGuildState(p)
            PlayerData.Save()
            M._lastResult = "讨伐失败...下次再战!"
        end
    end)
    return true, "进入帮派讨伐战斗！"
end

function M.GetLastResult()
    local r = M._lastResult
    M._lastResult = nil
    return r or ""
end

-- ============================================================================
-- 查找玩家创建的帮派
-- ============================================================================
function M.FindPlayerGuild(guildId)
    if not guildId then return nil end
    -- 优先查运行时缓存
    if M.Guilds[guildId] then
        return M.Guilds[guildId]
    end
    -- 回退: 从当前玩家存档恢复
    local p = PlayerData.GetPlayer()
    if p and p.guildInfo and p.guildInfo.guildId == guildId and p.guildInfo.createdGuildData then
        M.Guilds[guildId] = p.guildInfo.createdGuildData
        return p.guildInfo.createdGuildData
    end
    return nil
end

-- ============================================================================
-- 创建帮派
-- ============================================================================
---@param name string 帮派名(2-8字)
---@param emblemId number|nil 徽章ID(预留)
---@return boolean, string
function M.CreateGuild(name, emblemId)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    M.EnsureGuildData(p)

    -- 检查等级 >= 30
    if p.level < 30 then
        return false, "需要达到30级才能创建帮派"
    end

    -- 检查无帮派
    if p.guildInfo.guildId then
        return false, "已有帮派，需先退出"
    end

    -- 帮派名不能为空，长度2-8字
    if not name or type(name) ~= "string" then
        return false, "帮派名不能为空"
    end
    local len = GetUtf8Len(name)
    if len < 2 or len > 8 then
        return false, "帮派名需要2-8个字"
    end

    -- 检查铜钱 >= 100000
    if (p.money.copper or 0) < 100000 then
        return false, "铜钱不足，创建帮派需要100000铜钱"
    end

    -- 生成 guildId
    local now = os.time and os.time() or 0
    math.randomseed(now + (p.stats and p.stats.createTime or 0))
    local guildId = "player_" .. now .. "_" .. math.random(1000, 9999)

    -- 扣除铜钱
    p.money.copper = p.money.copper - 100000

    -- 初始化帮派数据
    local guildData = {
        id         = guildId,
        name       = name,
        level      = 1,
        fund       = 0,
        members    = { [p.name] = GuildData.Position.LEADER },
        maxMembers = (GuildData.GetGuildLevel(1) and GuildData.GetGuildLevel(1).maxMembers) or 50,
        notice     = "",
        createTime = now,
        leaderName = p.name,
    }

    -- 存储
    M.Guilds[guildId] = guildData
    p.guildInfo.guildId = guildId
    p.guildInfo.guildName = name
    p.guildInfo.position = GuildData.Position.LEADER
    p.guildInfo.contribution = 0
    p.guildInfo.dailyTasks = {}
    p.guildInfo.skillLevels = p.guildInfo.skillLevels or {}
    p.guildInfo.createdGuildData = guildData
    M.SyncGuildState(p)

    PlayerData.Save()
    print("[GuildManager] Created guild: " .. name .. " (" .. guildId .. ")")
    return true, "成功创建" .. name
end

-- ============================================================================
-- 解散帮派
-- ============================================================================
function M.DisbandGuild()
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    M.EnsureGuildData(p)

    local guildId = p.guildInfo.guildId
    if not guildId then return false, "尚未加入帮派" end
    if p.guildInfo.position ~= GuildData.Position.LEADER then return false, "只有帮主才能解散帮派" end
    if not GetPlayerCreatedGuildIdPrefix(guildId) then return false, "系统帮派不能解散" end

    local guild = M.FindPlayerGuild(guildId)
    if not guild then return false, "帮派不存在" end

    M.Guilds[guildId] = nil
    p.guildInfo.guildId = nil
    p.guildInfo.guildName = nil
    p.guildInfo.position = nil
    p.guildInfo.contribution = 0
    p.guildInfo.dailyTasks = {}
    p.guildInfo.createdGuildData = nil
    p.guildContribution = 0
    M.SyncGuildState(p)
    PlayerData.Save()
    print("[GuildManager] Disband guild: " .. tostring(guild.name))
    return true, "已解散帮派" .. tostring(guild.name or "")
end

-- ============================================================================
-- 帮主转让
-- ============================================================================
---@param targetPlayerId string 目标玩家标识(玩家名)
---@return boolean, string
function M.TransferLeader(targetPlayerId)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    M.EnsureGuildData(p)

    if not p.guildInfo.guildId then
        return false, "尚未加入帮派"
    end

    -- 检查自己是帮主
    if p.guildInfo.position ~= GuildData.Position.LEADER then
        return false, "只有帮主才能转让帮主之位"
    end

    if not targetPlayerId or type(targetPlayerId) ~= "string" then
        return false, "无效的目标玩家"
    end

    -- 不能转让给自己
    if targetPlayerId == p.name then
        return false, "不能转让给自己"
    end

    local guild = M.FindPlayerGuild(p.guildInfo.guildId)
    if not guild then
        return false, "帮派不存在"
    end

    -- 检查目标在帮派中
    local targetPosition = guild.members[targetPlayerId]
    if not targetPosition then
        return false, "目标玩家不在帮派中"
    end

    -- 交换职位
    guild.members[targetPlayerId] = GuildData.Position.LEADER
    guild.members[p.name] = GuildData.Position.MEMBER

    -- 更新玩家数据
    p.guildInfo.position = GuildData.Position.MEMBER

    -- 更新 guild leaderName
    guild.leaderName = targetPlayerId

    M.SyncGuildState(p)

    -- 帮派公告记录转让信息
    local dateStr = os.date and os.date("%Y-%m-%d") or ""
    guild.notice = "[" .. dateStr .. "] " .. targetPlayerId .. "继任帮主"

    PlayerData.Save()
    print("[GuildManager] Transfer leader to: " .. targetPlayerId)
    return true, "已转让帮主给" .. targetPlayerId
end

-- ============================================================================
-- 成员提拔/降职
-- ============================================================================
---@param targetPlayerId string 目标玩家标识(玩家名)
---@param newPosition string 目标职位, 取值 GuildData.Position.*
---@return boolean, string
function M.PromoteMember(targetPlayerId, newPosition)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    M.EnsureGuildData(p)

    if not p.guildInfo.guildId then
        return false, "尚未加入帮派"
    end

    -- 检查新职位是否合法
    if not newPosition or not GuildData.PositionRank[newPosition] then
        return false, "无效的职位"
    end

    -- 只有帮主或副帮主可以操作
    if p.guildInfo.position ~= GuildData.Position.LEADER and p.guildInfo.position ~= GuildData.Position.VICE_LEADER then
        return false, "无权操作成员职位"
    end

    if not targetPlayerId or type(targetPlayerId) ~= "string" then
        return false, "无效的目标玩家"
    end

    -- 帮主不能操作自己
    if targetPlayerId == p.name then
        return false, "不能操作自己的职位"
    end

    local guild = M.FindPlayerGuild(p.guildInfo.guildId)
    if not guild then
        return false, "帮派不存在"
    end

    -- 查找目标
    local curPosition = guild.members[targetPlayerId]
    if not curPosition then
        return false, "目标玩家不在帮派中"
    end

    local promoterRank = GuildData.PositionRank[p.guildInfo.position]
    local curRank = GuildData.PositionRank[curPosition]
    local newRank = GuildData.PositionRank[newPosition]

    -- 操作者权限必须高于目标当前职位
    if promoterRank <= curRank then
        return false, "无权操作该成员"
    end

    -- 新职位必须低于操作者
    if newRank >= promoterRank then
        return false, "无权设置该职位"
    end

    if newRank > curRank then
        -- 提拔：只能提升一级（不能连跳）
        if newRank ~= curRank + 1 then
            return false, "不能越级提拔"
        end
        -- 副帮主只能提拔到长老
        if p.guildInfo.position == GuildData.Position.VICE_LEADER and newRank > GuildData.PositionRank[GuildData.Position.ELDER] then
            return false, "副帮主无权提拔到该职位"
        end
    end
    -- 降职：任意低职位均可(不限步数)

    -- 职位数量上限检查
    local function countPosition(pos)
        local count = 0
        for _, v in pairs(guild.members) do
            if v == pos then count = count + 1 end
        end
        return count
    end

    if newPosition == GuildData.Position.VICE_LEADER then
        local current = countPosition(GuildData.Position.VICE_LEADER)
        -- 如果目标原本就是副帮主，不算新增
        if curPosition ~= GuildData.Position.VICE_LEADER and current >= 2 then
            return false, "副帮主已满(最多2名)"
        end
    elseif newPosition == GuildData.Position.ELDER then
        local current = countPosition(GuildData.Position.ELDER)
        if curPosition ~= GuildData.Position.ELDER and current >= 4 then
            return false, "长老已满(最多4名)"
        end
    end

    -- 执行职位变更
    guild.members[targetPlayerId] = newPosition
    M.SyncGuildState(p)

    PlayerData.Save()
    print("[GuildManager] Promote " .. targetPlayerId .. ": " .. curPosition .. " -> " .. newPosition)

    local posName = GuildData.GetPositionName(newPosition)
    return true, "已将" .. targetPlayerId .. "任命为" .. posName
end

-- ============================================================================
-- 学习帮派技能
-- ============================================================================
---@param skillId string 技能ID, 取值 GuildData.GuildSkills[].id
---@return boolean, string
function M.GetGuildSkillDef(skillId, currentLevel)
    return BuildGuildSkillDef(skillId, currentLevel or 0)
end

function M.GetGuildSkillList()
    local p = PlayerData.GetPlayer()
    if not p then return {} end
    M.EnsureGuildData(p)

    local list = {}
    local hasSkillManagerDefs = false
    for _, skillId in ipairs(CANONICAL_GUILD_SKILL_ORDER) do
        if GetSkillManagerGuildDef(skillId) then
            hasSkillManagerDefs = true
            local level = (p.guildSkills and p.guildSkills[skillId]) or (p.guildInfo.skillLevels and p.guildInfo.skillLevels[skillId]) or 0
            local def = BuildGuildSkillDef(skillId, level)
            if def then
                def.level = level
                table.insert(list, def)
            end
        end
    end

    if not hasSkillManagerDefs then
        for _, skillDef in ipairs(GuildData.GuildSkills or {}) do
            local level = (p.guildSkills and p.guildSkills[skillDef.id]) or (p.guildInfo.skillLevels and p.guildInfo.skillLevels[skillDef.id]) or 0
            local def = BuildGuildSkillDef(skillDef.id, level)
            if def then
                def.level = level
                table.insert(list, def)
            end
        end
    end
    return list
end

---@param skillId string 技能ID
---@return boolean, string
function M.BuyGuildSkill(skillId)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    M.EnsureGuildData(p)

    if not p.guildInfo.guildId then
        return false, "尚未加入帮派"
    end

    local currentLevel = (p.guildSkills and p.guildSkills[skillId]) or (p.guildInfo.skillLevels and p.guildInfo.skillLevels[skillId]) or 0
    local skillDef = BuildGuildSkillDef(skillId, currentLevel)
    if not skillDef then
        return false, "技能不存在"
    end

    if currentLevel >= skillDef.maxLevel then
        return false, "该技能已满级"
    end

    local info = M.GetGuildInfo()
    local guildLevel = info and info.guild and (info.guild.level or 1) or 1
    if guildLevel < (skillDef.unlockGuildLevel or 1) then
        return false, "帮派等级不足，需要" .. tostring(skillDef.unlockGuildLevel or 1) .. "级"
    end

    local cost = skillDef.cost or { contribution = 0, silver = 0 }
    if (p.guildInfo.contribution or 0) < (cost.contribution or 0) then
        return false, "帮贡不足，需要" .. tostring(cost.contribution or 0)
    end
    if (cost.silver or 0) > 0 and (p.money.silver or 0) < cost.silver then
        return false, "银元宝不足，需要" .. tostring(cost.silver)
    end

    SpendGuildContribution(p, cost.contribution or 0)
    if (cost.silver or 0) > 0 then p.money.silver = p.money.silver - cost.silver end

    local newLevel = currentLevel + 1
    p.guildSkills = p.guildSkills or CopyDefaultGuildSkills()
    p.guildInfo.skillLevels = p.guildInfo.skillLevels or {}
    p.guildSkills[skillId] = newLevel
    p.guildInfo.skillLevels[skillId] = newLevel

    PlayerData.RecalcCombat(p)
    M.SyncGuildState(p)
    PlayerData.Save()
    QuestManager.UpdateProgress("upgrade_skill", "guild", 1)
    QuestManager.UpdateProgress("upgrade_skill", skillId, 1)
    print("[GuildManager] Learned skill: " .. skillDef.name .. " Lv." .. newLevel)
    return true, "技能" .. skillDef.name .. "已升到Lv." .. newLevel
end

-- ============================================================================
-- 查询接口
-- ============================================================================

function M.GetGuildInfo()
    local p = PlayerData.GetPlayer()
    if not p then return nil end
    M.EnsureGuildData(p)

    if not p.guildInfo.guildId then return nil end

    local guild = GuildData.FindNPCGuild(p.guildInfo.guildId) or M.FindPlayerGuild(p.guildInfo.guildId)
    if not guild then return nil end

    p.guildInfo.skillLevels = p.guildInfo.skillLevels or {}
    MergeGuildSkills(p)

    return {
        guild    = guild,
        position = p.guildInfo.position or "member",
        contribution = p.guildInfo.contribution or 0,
        skillLevels = p.guildInfo.skillLevels,
        guildSkills = p.guildSkills,
        memberCount = CountMembers(guild),
    }
end

function M.IsInGuild()
    local p = PlayerData.GetPlayer()
    if not p then return false end
    M.EnsureGuildData(p)
    return p.guildInfo.guildId ~= nil
end

function M.GetContribution()
    local p = PlayerData.GetPlayer()
    if not p then return 0 end
    M.EnsureGuildData(p)
    return p.guildInfo.contribution or 0
end

function M.GetMemberCount(guild)
    return CountMembers(guild)
end

function M.IsPlayerCreatedGuild(guildId)
    return GetPlayerCreatedGuildIdPrefix(guildId)
end

function M.GetTaskStatus(taskId)
    local p = PlayerData.GetPlayer()
    if not p then return 0, 0 end
    M.EnsureGuildData(p)
    M.CheckDailyReset(p)

    local taskDef = GuildData.GetGuildTask(taskId)
    if not taskDef then return 0, 0 end

    local done = p.guildInfo.dailyTasks[taskId] or 0
    return done, taskDef.dailyLimit
end

return M

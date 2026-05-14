-- ============================================================================
-- GuildData.lua - 帮派数据定义
-- 帮派等级、职位、权限、福利、帮战配置
-- ============================================================================

local M = {}

-- ============================================================================
-- 帮派职位枚举
-- ============================================================================
M.Position = {
    LEADER       = "leader",       -- 帮主
    VICE_LEADER  = "vice_leader",  -- 副帮主
    ELDER        = "elder",        -- 长老
    ELITE        = "elite",        -- 精英
    MEMBER       = "member",       -- 帮众
}

M.PositionName = {
    leader      = "帮主",
    vice_leader = "副帮主",
    elder       = "长老",
    elite       = "精英",
    member      = "帮众",
}

M.PositionColor = {
    leader      = {255, 200, 50, 255},
    vice_leader = {220, 160, 40, 255},
    elder       = {180, 140, 220, 255},
    elite       = {100, 180, 255, 255},
    member      = {180, 170, 150, 255},
}

-- 职位排序(权限从高到低)
M.PositionRank = {
    leader      = 5,
    vice_leader = 4,
    elder       = 3,
    elite       = 2,
    member      = 1,
}

-- ============================================================================
-- 帮派等级配置
-- ============================================================================
M.GuildLevels = {
    -- 问道端游风格：等级、建设度/资金、人数、职位名额、每日维护、福利
    { level = 1, name = "初创帮派", upgradeExp = 0,       upgradeFund = 0,       maxMembers = 50,  viceLeaderLimit = 1, elderLimit = 2, eliteLimit = 5,  dailyMaintainFund = 10000,  taskExpRate = 1.00, welfare = { expBonus = 0.00, daoBonus = 0.00, shopDiscount = 1.00 } },
    { level = 2, name = "小有名气", upgradeExp = 300000,  upgradeFund = 5000000, maxMembers = 80,  viceLeaderLimit = 1, elderLimit = 3, eliteLimit = 8,  dailyMaintainFund = 30000,  taskExpRate = 1.03, welfare = { expBonus = 0.02, daoBonus = 0.01, shopDiscount = 0.98 } },
    { level = 3, name = "声名远扬", upgradeExp = 1000000, upgradeFund = 20000000,maxMembers = 120, viceLeaderLimit = 2, elderLimit = 4, eliteLimit = 12, dailyMaintainFund = 80000,  taskExpRate = 1.06, welfare = { expBonus = 0.04, daoBonus = 0.02, shopDiscount = 0.96 } },
    { level = 4, name = "名门大派", upgradeExp = 3000000, upgradeFund = 80000000,maxMembers = 180, viceLeaderLimit = 2, elderLimit = 6, eliteLimit = 18, dailyMaintainFund = 180000, taskExpRate = 1.09, welfare = { expBonus = 0.07, daoBonus = 0.03, shopDiscount = 0.94 } },
    { level = 5, name = "一方霸主", upgradeExp = 8000000, upgradeFund = 200000000,maxMembers = 250,viceLeaderLimit = 3, elderLimit = 8, eliteLimit = 25, dailyMaintainFund = 350000, taskExpRate = 1.12, welfare = { expBonus = 0.10, daoBonus = 0.05, shopDiscount = 0.92 } },
}

-- ============================================================================
-- 帮派技能
-- ============================================================================
M.GuildSkills = {
    { id = "skill_attack", name = "物攻修炼", desc = "提升帮众物理攻击", maxLevel = 20, unlockGuildLevel = 1, costPerLevel = 50000,  costGrow = 1.25, effectPerLevel = { attack = 12 }, attrDesc = "每级物理攻击+12" },
    { id = "skill_magic",  name = "法攻修炼", desc = "提升帮众法术攻击", maxLevel = 20, unlockGuildLevel = 1, costPerLevel = 50000,  costGrow = 1.25, effectPerLevel = { magicAtk = 12 }, attrDesc = "每级法术攻击+12" },
    { id = "skill_defense",name = "防御修炼", desc = "提升帮众防御能力", maxLevel = 20, unlockGuildLevel = 1, costPerLevel = 45000,  costGrow = 1.25, effectPerLevel = { defense = 10 }, attrDesc = "每级防御+10" },
    { id = "skill_hp",     name = "气血修炼", desc = "提升帮众气血上限", maxLevel = 20, unlockGuildLevel = 1, costPerLevel = 45000,  costGrow = 1.25, effectPerLevel = { maxHp = 120 }, attrDesc = "每级气血+120" },
    { id = "skill_speed",  name = "速度修炼", desc = "提升帮众出手速度", maxLevel = 20, unlockGuildLevel = 2, costPerLevel = 80000,  costGrow = 1.28, effectPerLevel = { speed = 4 }, attrDesc = "每级速度+4" },
    { id = "skill_combo",  name = "连击修炼", desc = "提升连击触发概率", maxLevel = 10, unlockGuildLevel = 2, costPerLevel = 120000, costGrow = 1.35, effectPerLevel = { comboRate = 0.003 }, attrDesc = "每级连击率+0.3%" },
    { id = "skill_counter",name = "反击修炼", desc = "提升反击触发概率", maxLevel = 10, unlockGuildLevel = 3, costPerLevel = 120000, costGrow = 1.35, effectPerLevel = { counterRate = 0.003 }, attrDesc = "每级反击率+0.3%" },
    { id = "skill_resist", name = "抗障修炼", desc = "提升抗异常能力", maxLevel = 20, unlockGuildLevel = 3, costPerLevel = 100000, costGrow = 1.30, effectPerLevel = { allResistAbnormal = 1 }, attrDesc = "每级抗异常+1" },
    { id = "skill_exp",    name = "经验加成", desc = "提升帮派任务和日常经验", maxLevel = 10, unlockGuildLevel = 4, costPerLevel = 200000, costGrow = 1.40, effectPerLevel = { expBonus = 0.01 }, attrDesc = "每级经验收益+1%" },
    { id = "skill_dao",    name = "道行加成", desc = "提升刷道收益", maxLevel = 10, unlockGuildLevel = 5, costPerLevel = 300000, costGrow = 1.45, effectPerLevel = { daoBonus = 0.01 }, attrDesc = "每级道行收益+1%" },
}

-- ============================================================================
-- 帮派任务
-- ============================================================================
M.GuildTasks = {
    {
        id = "gt_donate",
        name = "帮派捐献",
        desc = "向帮派资金捐献铜钱",
        type = "donate",
        dailyLimit = 3,
        rewards = { contribution = 50, exp = 100 },
        cost = { copper = 500 },
    },
    {
        id = "gt_patrol",
        name = "巡逻任务",
        desc = "完成帮派领地巡逻",
        type = "auto",
        dailyLimit = 5,
        rewards = { contribution = 30, exp = 80, copper = 200 },
    },
    {
        id = "gt_boss",
        name = "帮派讨伐",
        desc = "参与讨伐帮派BOSS",
        type = "battle",
        dailyLimit = 1,
        rewards = { contribution = 200, exp = 500, silver = 50 },
    },
}

-- ============================================================================
-- 模拟帮派列表(供申请/浏览)
-- ============================================================================
M.NPCGuilds = {
    {
        id = "guild_001",
        name = "逍遥派",
        level = 3,
        leaderName = "逍遥散人",
        memberCount = 38,
        maxMembers = 50,
        notice = "广收门徒，有志者皆可入",
        fund = 35000,
        autoJoin = true,
    },
    {
        id = "guild_002",
        name = "天剑门",
        level = 4,
        leaderName = "剑意无双",
        memberCount = 65,
        maxMembers = 80,
        notice = "剑道为尊，实力至上",
        fund = 120000,
        autoJoin = false,
        requireLevel = 20,
    },
    {
        id = "guild_003",
        name = "碧水宫",
        level = 2,
        leaderName = "碧落仙子",
        memberCount = 18,
        maxMembers = 30,
        notice = "以水为道，润泽万物",
        fund = 8000,
        autoJoin = true,
    },
    {
        id = "guild_004",
        name = "烈焰帮",
        level = 5,
        leaderName = "烈焰狂刀",
        memberCount = 102,
        maxMembers = 120,
        notice = "帮战冠军帮派，欢迎高手加入",
        fund = 450000,
        autoJoin = false,
        requireLevel = 35,
    },
}

-- ============================================================================
-- 查询函数
-- ============================================================================

function M.GetGuildLevel(level)
    return M.GuildLevels[level] or M.GuildLevels[1]
end

function M.GetPositionName(pos)
    return M.PositionName[pos] or "帮众"
end

function M.GetPositionColor(pos)
    return M.PositionColor[pos] or M.PositionColor.member
end

function M.GetPositionRank(pos)
    return M.PositionRank[pos] or 1
end

function M.GetGuildSkill(skillId)
    for _, gs in ipairs(M.GuildSkills) do
        if gs.id == skillId then return gs end
    end
    return nil
end

function M.GetGuildTask(taskId)
    for _, gt in ipairs(M.GuildTasks) do
        if gt.id == taskId then return gt end
    end
    return nil
end

function M.FindNPCGuild(guildId)
    for _, g in ipairs(M.NPCGuilds) do
        if g.id == guildId then return g end
    end
    return nil
end

return M

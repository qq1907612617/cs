-- ============================================================================
-- BrotherhoodManager.lua — 结拜系统（义结金兰）
-- 功能：结拜条件校验 → 帮助僧人除妖任务 → 专属称谓 → 肝胆相照战斗被动
--       退结拜、开除成员、称谓自定义
-- 关联系统：PlayerData, SaveSystem, SocialManager, TeamManager, QuestManager, BattleManager
-- 1:1 还原问道端游结拜体系
-- ============================================================================

local PlayerData = require("Core.PlayerData")
local SaveSystem = require("Core.SaveSystem")
local SocialManager = require("Systems.SocialManager")

local M = {}

-- ============================================================================
-- 配置常量
-- ============================================================================
local CONFIG = {
    -- 结拜条件
    minLevel = 40,
    minFriendDegree = 3000,
    maxMembers = 5,

    -- 称谓约束
    titlePrefixMinLen = 2,
    titlePrefixMaxLen = 3,
    titleSuffixMinLen = 1,
    titleSuffixMaxLen = 2,

    -- NPC
    npcId = "wuxiangseng",
    npcMap = "xuanyuanmiao",

    -- 肝胆相照配置
    minBrotherMembers = 2,
    triggerTiming = "round_start",
    effects = { "heal_hp", "heal_mp", "resistance_up" },
    coverSameTypeEffect = true,

    -- 好友度 → 触发概率配置（按亲密度区间）
    -- { minIntimacy, maxIntimacy, baseRate }
    friendDegreeRateConfig = {
        { min = 3000,  max = 4000,  rate = 0.15 },
        { min = 4001,  max = 6000,  rate = 0.25 },
        { min = 6001,  max = 8000,  rate = 0.35 },
        { min = 8001,  max = 10000, rate = 0.45 },
    },

    -- 肝胆相照效果基准值（按配置）
    healHpBase = 500,
    healMpBase = 300,
    resistanceUpBase = 50,
}

-- ============================================================================
-- 默认数据结构
-- ============================================================================

local function defaultBrotherhoodGroup(brotherhoodId)
    return {
        brotherhoodId = brotherhoodId or "",
        leaderId = "",
        members = {},           -- BrotherhoodMember[]
        memberCount = 0,
        titlePrefix = "",
        titleSuffix = "",
        fullTitle = "",
        npcId = CONFIG.npcId,
        createdAt = 0,
        status = "active",     -- "active" / "disbanded"
    }
end

local function defaultBrotherhoodMember(playerId)
    return {
        playerId = playerId or "",
        name = "",
        level = 0,
        orderIndex = 0,
        joinedAt = 0,
        contribution = 0,
    }
end

local function defaultBrotherhoodRelation(playerId)
    return {
        playerId = playerId or "",
        brotherhoodId = "",
        title = "",
        friendDegreeSnapshot = {},  -- playerId -> friendDegree
        active = true,
    }
end

local function defaultBrotherhoodQuest(teamId)
    return {
        questId = "brotherhood_exorcise",
        teamId = teamId or "",
        npcId = CONFIG.npcId,
        members = {},               -- 参与成员ID[]
        status = "not_started",     -- "not_started" / "in_progress" / "completed" / "failed"
        battleId = "",
        completedAt = 0,
    }
end

-- ============================================================================
-- 内部状态存储
-- ============================================================================
local _brotherhoodGroups = {}   -- brotherhoodId -> BrotherhoodGroup
local _playerRelations = {}     -- playerId -> BrotherhoodRelation

-- ============================================================================
-- 工具函数
-- ============================================================================

--- 安全读取好友度
local function getFriendDegree(playerIdA, playerIdB)
    if not playerIdA or not playerIdB then return 0 end
    local degree = SocialManager.GetIntimacy and SocialManager.GetIntimacy(playerIdA, playerIdB)
    if not degree then degree = SocialManager.GetFriendDegree and SocialManager.GetFriendDegree(playerIdA, playerIdB) end
    return degree or 0
end

--- 生成唯一结拜组ID
local function generateBrotherhoodId()
    return "brotherhood_" .. os.time() .. "_" .. math.random(10000, 99999)
end

--- 构建完整称谓
local function buildFullTitle(prefix, memberCount, suffix)
    prefix = prefix or ""
    suffix = suffix or ""
    memberCount = tonumber(memberCount) or 0
    if prefix == "" or suffix == "" or memberCount <= 0 then return "" end
    -- 中文数字映射
    local numMap = { [2] = "二", [3] = "三", [4] = "四", [5] = "五" }
    local numStr = numMap[memberCount] or tostring(memberCount)
    return prefix .. numStr .. suffix
end

-- ============================================================================
-- 数据初始化
-- ============================================================================

function M.InitNewCharacter(p)
    if not p then return end
    p.brotherhoodData = p.brotherhoodData or {
        brotherhoodId = nil,
        title = "",
        joinedAt = 0,
        orderIndex = 0,
        active = false,
    }
end

-- ============================================================================
-- 条件检查
-- ============================================================================

--- 检查玩家等级是否满足结拜条件
function M.CheckMemberLevel(playerId)
    if not playerId or type(playerId) ~= "string" then return false, "无效玩家ID" end
    local p = PlayerData.GetPlayerData and PlayerData.GetPlayerData(playerId)
    if not p then return false, "玩家数据不存在" end
    local level = tonumber(p.level) or 0
    if level < CONFIG.minLevel then
        return false, "等级不足" .. CONFIG.minLevel .. "级，当前" .. level .. "级"
    end
    return true
end

--- 检查队伍是否满足结拜数量条件（2-5人）
function M.CheckMemberCount(teamId)
    if not teamId then return false, "无效队伍ID" end
    local team = TeamManager and TeamManager.TeamList and TeamManager.TeamList[teamId]
    if not team then return false, "队伍不存在" end
    local count = team.members and #team.members or 0
    if count < 2 then return false, "结拜至少需要2人组队" end
    if count > CONFIG.maxMembers then return false, "结拜最多" .. CONFIG.maxMembers .. "人" end
    return true, count
end

--- 检查队伍成员之间好友度是否全部 > 要求
function M.CheckTeamFriendDegree(teamId)
    if not teamId then return false, "无效队伍ID" end
    local team = TeamManager and TeamManager.TeamList and TeamManager.TeamList[teamId]
    if not team or not team.members then return false, "队伍不存在" end
    local members = team.members
    for i = 1, #members do
        for j = i + 1, #members do
            local degree = getFriendDegree(members[i].name, members[j].name)
            if degree <= CONFIG.minFriendDegree then
                return false, members[i].name .. "与" .. members[j].name .. "好友度不足" .. CONFIG.minFriendDegree
            end
        end
    end
    return true
end

--- 检查玩家是否已有冲突状态（已有结拜/夫妻/师徒等不可同时存在的关系）
function M.CheckBrotherhoodConflict(playerId)
    if not playerId or type(playerId) ~= "string" then return false, "无效玩家ID" end
    local relation = _playerRelations[playerId]
    if relation and relation.active and relation.brotherhoodId ~= "" then
        return false, "已有结拜关系"
    end
    return true
end

--- 综合检查队伍是否可以发起结拜
function M.CanCreateBrotherhood(teamId, leaderId)
    if not teamId then return false, "无效队伍ID" end
    if not leaderId then return false, "无效队长ID" end

    local team = TeamManager and TeamManager.TeamList and TeamManager.TeamList[teamId]
    if not team or not team.members then return false, "队伍不存在" end

    -- 检查队长
    local leaderOk, leaderMsg = M.CheckMemberLevel(leaderId)
    if not leaderOk then return false, "队长" .. leaderMsg end
    local conflictOk, conflictMsg = M.CheckBrotherhoodConflict(leaderId)
    if not conflictOk then return false, "队长" .. conflictMsg end

    -- 检查成员数量
    local countOk, countInfo = M.CheckMemberCount(teamId)
    if not countOk then return false, countInfo end

    -- 检查每个成员
    for _, m in ipairs(team.members) do
        local pid = m.name or m.playerId
        if not pid then return false, "成员数据异常" end
        local lvOk, lvMsg = M.CheckMemberLevel(pid)
        if not lvOk then return false, "成员" .. pid .. lvMsg end
        local cfOk, cfMsg = M.CheckBrotherhoodConflict(pid)
        if not cfOk then return false, "成员" .. pid .. cfMsg end
    end

    -- 检查好友度
    local degreeOk, degreeMsg = M.CheckTeamFriendDegree(teamId)
    if not degreeOk then return false, degreeMsg end

    return true
end

-- ============================================================================
-- 结拜任务流程
-- ============================================================================

--- 发起结拜任务（队长与无想僧对话后调用）
function M.StartBrotherhoodQuest(teamId, npcId)
    if not teamId then return false, "无效队伍ID" end
    if npcId ~= CONFIG.npcId then return false, "请与无想僧对话" end

    local team = TeamManager and TeamManager.TeamList and TeamManager.TeamList[teamId]
    if not team or not team.members then return false, "队伍不存在" end

    -- 校验条件
    local leaderId = team.leader
    if not leaderId then return false, "队伍无队长" end

    local canCreate, reason = M.CanCreateBrotherhood(teamId, leaderId)
    if not canCreate then return false, reason end

    local quest = defaultBrotherhoodQuest(teamId)
    for _, m in ipairs(team.members) do
        local pid = m.name or m.playerId
        if pid then quest.members[#quest.members + 1] = pid end
    end
    quest.status = "in_progress"

    -- 存储任务
    _brotherhoodQuests = _brotherhoodQuests or {}
    _brotherhoodQuests[teamId] = quest

    -- TODO: 触发生成除妖战斗
    -- battleId = BattleManager.CreateBattle(...)
    -- quest.battleId = battleId

    return true, "结拜任务已领取，请帮助僧人除妖"
end

--- 完成结拜任务
function M.CompleteBrotherhoodQuest(teamId, questId)
    if not teamId then return false, "无效队伍ID" end
    local quests = _brotherhoodQuests or {}
    local quest = quests[teamId]
    if not quest then return false, "没有进行中的结拜任务" end
    if quest.status == "completed" then return false, "任务已完成" end
    if quest.status ~= "in_progress" then return false, "任务状态异常" end

    quest.status = "completed"
    quest.completedAt = os.time()
    return true, "除妖任务完成，可以进行结拜了"
end

--- 结拜任务失败
function M.FailBrotherhoodQuest(teamId, reason)
    if not teamId then return false, "无效队伍ID" end
    local quests = _brotherhoodQuests or {}
    local quest = quests[teamId]
    if not quest then return false, "没有进行中的结拜任务" end
    quest.status = "failed"
    return true, reason or "结拜任务失败"
end

-- ============================================================================
-- 结拜关系创建与称谓
-- ============================================================================

--- 验证称谓格式
function M.ValidateTitle(titlePrefix, titleSuffix)
    if not titlePrefix or type(titlePrefix) ~= "string" then return false, "称谓前缀不能为空" end
    if not titleSuffix or type(titleSuffix) ~= "string" then return false, "称谓后缀不能为空" end

    local prefixLen = #titlePrefix
    local suffixLen = #titleSuffix

    if prefixLen < CONFIG.titlePrefixMinLen or prefixLen > CONFIG.titlePrefixMaxLen then
        return false, "称谓前缀需" .. CONFIG.titlePrefixMinLen .. "-" .. CONFIG.titlePrefixMaxLen .. "字"
    end
    if suffixLen < CONFIG.titleSuffixMinLen or suffixLen > CONFIG.titleSuffixMaxLen then
        return false, "称谓后缀需" .. CONFIG.titleSuffixMinLen .. "-" .. CONFIG.titleSuffixMaxLen .. "字"
    end
    return true
end

--- 创建结拜关系
function M.CreateBrotherhood(teamId, titlePrefix, titleSuffix, rankOrder)
    if not teamId then return false, "无效队伍ID" end
    if not titlePrefix or not titleSuffix then return false, "称谓格式不完整" end

    local team = TeamManager and TeamManager.TeamList and TeamManager.TeamList[teamId]
    if not team or not team.members then return false, "队伍不存在" end

    local quests = _brotherhoodQuests or {}
    local quest = quests[teamId]
    if not quest or quest.status ~= "completed" then
        return false, "请先完成结拜任务"
    end

    -- 验证称谓
    local titleOk, titleMsg = M.ValidateTitle(titlePrefix, titleSuffix)
    if not titleOk then return false, titleMsg end

    local count = #team.members
    local fullTitle = buildFullTitle(titlePrefix, count, titleSuffix)
    if fullTitle == "" then return false, "称谓生成异常" end

    local brotherhoodId = generateBrotherhoodId()

    -- 创建结拜组
    local group = defaultBrotherhoodGroup(brotherhoodId)
    group.leaderId = team.leader
    group.memberCount = count
    group.titlePrefix = titlePrefix
    group.titleSuffix = titleSuffix
    group.fullTitle = fullTitle
    group.createdAt = os.time()

    local memberPlayers = {}
    for _, m in ipairs(team.members) do
        local pid = m.name or m.playerId
        if pid then
            table.insert(memberPlayers, pid)
        end
    end

    -- 应用排行顺序
    local ordered = {}
    if rankOrder and #rankOrder == count then
        for _, pid in ipairs(rankOrder) do
            for _, mp in ipairs(memberPlayers) do
                if mp == pid then
                    table.insert(ordered, mp)
                    break
                end
            end
        end
    end
    if #ordered ~= count then
        ordered = memberPlayers
    end

    -- 添加排好序的成员
    for idx, pid in ipairs(ordered) do
        local p = PlayerData.GetPlayerData and PlayerData.GetPlayerData(pid)
        local member = defaultBrotherhoodMember(pid)
        member.name = (p and p.name) or pid
        member.level = tonumber(p and p.level) or 0
        member.orderIndex = idx
        member.joinedAt = os.time()
        group.members[#group.members + 1] = member
    end

    -- 记录此结拜成员的好友度快照
    local friendSnapshots = {}
    for i = 1, #ordered do
        for j = i + 1, #ordered do
            local deg = getFriendDegree(ordered[i], ordered[j])
            friendSnapshots[ordered[i]] = friendSnapshots[ordered[i]] or {}
            friendSnapshots[ordered[i]][ordered[j]] = deg
            friendSnapshots[ordered[j]] = friendSnapshots[ordered[j]] or {}
            friendSnapshots[ordered[j]][ordered[i]] = deg
        end
    end

    -- 存储结拜组和关系
    _brotherhoodGroups[brotherhoodId] = group

    -- 为每个成员建立关系索引
    for _, pid in ipairs(ordered) do
        local rel = defaultBrotherhoodRelation(pid)
        rel.brotherhoodId = brotherhoodId
        rel.title = M.GetPlayerTitleInBrotherhood(pid, group, fullTitle)
        rel.friendDegreeSnapshot = friendSnapshots[pid] or {}
        rel.active = true
        _playerRelations[pid] = rel

        -- 写入PlayerData
        local p = PlayerData.GetPlayerData and PlayerData.GetPlayerData(pid)
        if p then
            p.brotherhoodData = p.brotherhoodData or {}
            p.brotherhoodData.brotherhoodId = brotherhoodId
            p.brotherhoodData.title = rel.title
            p.brotherhoodData.joinedAt = os.time()
            p.brotherhoodData.orderIndex = member.orderIndex
            p.brotherhoodData.active = true
        end
    end

    -- 清理任务
    quests[teamId] = nil

    -- 持久化
    PlayerData.Save()

    return true, "义结金兰！" .. fullTitle, brotherhoodId
end

--- 获取玩家在结拜组中的称谓（带排行后缀）
function M.GetPlayerTitleInBrotherhood(playerId, group, fullTitle)
    if not playerId or not group then return "" end
    local full = fullTitle or group.fullTitle or ""
    if not group.members then return full end
    for _, m in ipairs(group.members) do
        if m.playerId == playerId then
            -- 排行信息：老大/老二/老三
            local rankSuffix = ""
            if m.orderIndex == 1 then
                rankSuffix = "老大"
            elseif m.orderIndex == 2 then
                rankSuffix = "老二"
            elseif m.orderIndex == 3 then
                rankSuffix = "老三"
            elseif m.orderIndex == 4 then
                rankSuffix = "老四"
            elseif m.orderIndex == 5 then
                rankSuffix = "老五"
            end
            return full .. "." .. rankSuffix
        end
    end
    return full
end

--- 设置结拜成员长幼顺序
function M.SetRankOrder(brotherhoodId, rankOrder)
    if not brotherhoodId then return false, "无效结拜ID" end
    if not rankOrder or type(rankOrder) ~= "table" then return false, "排行顺序不能为空" end

    local group = _brotherhoodGroups[brotherhoodId]
    if not group then return false, "结拜组不存在" end
    if group.status ~= "active" then return false, "结拜组已解散" end

    if #rankOrder ~= group.memberCount then
        return false, "排行顺序数量与成员数不匹配"
    end

    -- 更新成员排行
    local updatedMembers = {}
    for idx, pid in ipairs(rankOrder) do
        for _, m in ipairs(group.members) do
            if m.playerId == pid then
                m.orderIndex = idx
                updatedMembers[#updatedMembers + 1] = m
                break
            end
        end
    end
    group.members = updatedMembers

    -- 更新每个成员的称谓
    for _, m in ipairs(group.members) do
        local rel = _playerRelations[m.playerId]
        if rel then
            rel.title = M.GetPlayerTitleInBrotherhood(m.playerId, group, group.fullTitle)
        end
        local p = PlayerData.GetPlayerData and PlayerData.GetPlayerData(m.playerId)
        if p and p.brotherhoodData then
            p.brotherhoodData.title = M.GetPlayerTitleInBrotherhood(m.playerId, group, group.fullTitle)
            p.brotherhoodData.orderIndex = m.orderIndex
        end
    end

    PlayerData.Save()
    return true, "长幼顺序已更新"
end

--- 设置结拜称谓（队长可重设前缀后缀）
function M.SetBrotherhoodTitle(brotherhoodId, newPrefix, newSuffix)
    if not brotherhoodId then return false, "无效结拜ID" end
    if not newPrefix or not newSuffix then return false, "称谓不完整" end

    local titleOk, titleMsg = M.ValidateTitle(newPrefix, newSuffix)
    if not titleOk then return false, titleMsg end

    local group = _brotherhoodGroups[brotherhoodId]
    if not group then return false, "结拜组不存在" end
    if group.status ~= "active" then return false, "结拜组已解散" end

    group.titlePrefix = newPrefix
    group.titleSuffix = newSuffix
    local count = group.memberCount
    group.fullTitle = buildFullTitle(newPrefix, count, newSuffix)

    -- 更新每个成员的称谓
    for _, m in ipairs(group.members) do
        local rel = _playerRelations[m.playerId]
        if rel then
            rel.title = M.GetPlayerTitleInBrotherhood(m.playerId, group, group.fullTitle)
        end
        local p = PlayerData.GetPlayerData and PlayerData.GetPlayerData(m.playerId)
        if p and p.brotherhoodData then
            p.brotherhoodData.title = M.GetPlayerTitleInBrotherhood(m.playerId, group, group.fullTitle)
        end
    end

    PlayerData.Save()
    return true, "结拜称谓已更新为" .. group.fullTitle
end

-- ============================================================================
-- 查询接口
-- ============================================================================

--- 获取玩家当前结拜信息
function M.GetPlayerBrotherhood(playerId)
    if not playerId then return nil end
    local rel = _playerRelations[playerId]
    if not rel or not rel.active then return nil end
    local group = _brotherhoodGroups[rel.brotherhoodId]
    if not group or group.status ~= "active" then return nil end
    return {
        brotherhoodId = group.brotherhoodId,
        leaderId = group.leaderId,
        fullTitle = group.fullTitle,
        memberCount = group.memberCount,
        members = M.GetBrotherhoodMembers(group.brotherhoodId),
        createdAt = group.createdAt,
        title = rel.title or "",
        orderIndex = 0,
    }
end

--- 获取结拜组成员列表
function M.GetBrotherhoodMembers(brotherhoodId)
    if not brotherhoodId then return {} end
    local group = _brotherhoodGroups[brotherhoodId]
    if not group then return {} end
    local result = {}
    for _, m in ipairs(group.members) do
        table.insert(result, {
            playerId = m.playerId,
            name = m.name,
            level = m.level,
            orderIndex = m.orderIndex,
            joinedAt = m.joinedAt,
        })
    end
    -- 按排行顺序
    table.sort(result, function(a, b) return (a.orderIndex or 0) < (b.orderIndex or 0) end)
    return result
end

--- 批量获取队伍中属于同一结拜关系的成员
function M.GetBattleBrotherMembers(teamMemberIds)
    if not teamMemberIds or type(teamMemberIds) ~= "table" then return {} end
    -- 找到所有玩家的结拜组ID
    local groupMap = {}
    for _, pid in ipairs(teamMemberIds) do
        local rel = _playerRelations[pid]
        if rel and rel.active and rel.brotherhoodId ~= "" then
            local gid = rel.brotherhoodId
            groupMap[gid] = groupMap[gid] or {}
            table.insert(groupMap[gid], pid)
        end
    end

    -- 返回成员数 >= minBrotherMembers 的组
    local result = {}
    for gid, pids in pairs(groupMap) do
        if #pids >= CONFIG.minBrotherMembers then
            result[gid] = pids
        end
    end
    return result
end

-- ============================================================================
-- 退结拜 & 开除
-- ============================================================================

--- 玩家主动退出结拜
function M.LeaveBrotherhood(playerId)
    if not playerId then return false, "无效玩家ID" end
    local rel = _playerRelations[playerId]
    if not rel or not rel.active then return false, "未加入任何结拜" end

    local brotherhoodId = rel.brotherhoodId
    local group = _brotherhoodGroups[brotherhoodId]
    if not group then return false, "结拜组数据异常" end

    -- 从组中移除
    local newMembers = {}
    local isLeader = false
    for _, m in ipairs(group.members) do
        if m.playerId ~= playerId then
            table.insert(newMembers, m)
        else
            isLeader = (group.leaderId == playerId)
        end
    end

    if #newMembers < 1 then
        -- 只剩一人，直接解散
        group.status = "disbanded"
        _playerRelations[playerId] = nil
    else
        group.members = newMembers
        group.memberCount = #newMembers
        if isLeader then
            -- 队长退出，自动移交队长给排行最前的成员
            group.leaderId = newMembers[1].playerId
        end
    end

    -- 清除玩家关系
    rel.active = false
    rel.brotherhoodId = ""

    local p = PlayerData.GetPlayerData and PlayerData.GetPlayerData(playerId)
    if p and p.brotherhoodData then
        p.brotherhoodData.active = false
        p.brotherhoodData.brotherhoodId = nil
        p.brotherhoodData.title = ""
    end

    PlayerData.Save()
    return true, "已退出结拜"
end

--- 队长开除成员
function M.KickBrotherhoodMember(leaderId, targetId, brotherhoodId)
    if not leaderId or not targetId then return false, "参数异常" end
    if not brotherhoodId then
        local rel = _playerRelations[leaderId]
        if not rel then return false, "玩家未加入结拜" end
        brotherhoodId = rel.brotherhoodId
    end

    local group = _brotherhoodGroups[brotherhoodId]
    if not group then return false, "结拜组不存在" end
    if group.leaderId ~= leaderId then return false, "只有队长可以开除成员" end
    if targetId == leaderId then return false, "队长不能开除自己" end

    local newMembers = {}
    local found = false
    for _, m in ipairs(group.members) do
        if m.playerId ~= targetId then
            table.insert(newMembers, m)
        else
            found = true
        end
    end
    if not found then return false, "成员不在结拜组中" end

    group.members = newMembers
    group.memberCount = #newMembers

    -- 清除被开除成员的关系
    local targetRel = _playerRelations[targetId]
    if targetRel then
        targetRel.active = false
        targetRel.brotherhoodId = ""
    end
    local tp = PlayerData.GetPlayerData and PlayerData.GetPlayerData(targetId)
    if tp and tp.brotherhoodData then
        tp.brotherhoodData.active = false
        tp.brotherhoodData.brotherhoodId = nil
        tp.brotherhoodData.title = ""
    end

    PlayerData.Save()
    return true, "已从结拜中开除"
end

-- ============================================================================
-- 肝胆相照战斗被动
-- ============================================================================

--- 计算肝胆相照触发概率（取队伍中结拜成员最低好友度）
function M.CalcGandanxiangzhaoRate(playerIds)
    if not playerIds or #playerIds < CONFIG.minBrotherMembers then return 0 end

    -- 计算这些成员之间的最低好友度
    local minDegree = 99999
    for i = 1, #playerIds do
        for j = i + 1, #playerIds do
            local deg = getFriendDegree(playerIds[i], playerIds[j])
            if deg < minDegree then minDegree = deg end
        end
    end

    if minDegree <= CONFIG.minFriendDegree then return 0 end

    -- 按配置表查找触发概率
    local rate = 0.15 -- 默认最低概率
    for _, cfg in ipairs(CONFIG.friendDegreeRateConfig) do
        if minDegree >= cfg.min and minDegree <= cfg.max then
            rate = cfg.rate
            break
        end
    end

    return rate
end

--- 判断当前回合是否可以触发肝胆相照
function M.CanTriggerGandanxiangzhao(teamMemberIds, roundIndex)
    if not teamMemberIds or not roundIndex then return false end
    roundIndex = tonumber(roundIndex) or 0
    if roundIndex < 1 then return false end

    local brotherGroups = M.GetBattleBrotherMembers(teamMemberIds)
    if not next(brotherGroups) then return false end

    -- 每回合开始时进行判定
    return true
end

--- 触发肝胆相照效果
function M.TriggerGandanxiangzhao(battleId, teamMemberIds, roundIndex)
    if not battleId or not teamMemberIds then return nil, "参数异常" end

    local canTrigger = M.CanTriggerGandanxiangzhao(teamMemberIds, roundIndex)
    if not canTrigger then return nil, "不满足触发条件" end

    local brotherGroups = M.GetBattleBrotherMembers(teamMemberIds)
    if not next(brotherGroups) then return nil, "没有符合条件的结拜成员" end

    local effects = {}
    for gid, pids in pairs(brotherGroups) do
        local rate = M.CalcGandanxiangzhaoRate(pids)
        if rate > 0 and math.random() <= rate then
            -- 触发成功：为所有成员加血、加蓝、加抗性
            for _, pid in ipairs(pids) do
                effects[#effects + 1] = {
                    targetId = pid,
                    effectType = "heal_hp",
                    value = CONFIG.healHpBase,
                }
                effects[#effects + 1] = {
                    targetId = pid,
                    effectType = "heal_mp",
                    value = CONFIG.healMpBase,
                }
                effects[#effects + 1] = {
                    targetId = pid,
                    effectType = "resistance_up",
                    value = CONFIG.resistanceUpBase,
                }
            end
        end
    end

    if #effects == 0 then return nil, "未触发" end
    return effects, "success"
end

--- 应用结拜战斗效果（供BattleManager调用）
function M.ApplyBrotherhoodBattleEffect(battleId, targetId, effectType, value)
    if not targetId or not effectType then return false end
    -- TODO: 调用BuffSystem添加Buff
    return true
end

--- 结拜技能与夫妻技能覆盖判定
function M.ResolveRelationSkillCover(oldEffect, newEffect)
    if not CONFIG.coverSameTypeEffect then return newEffect end
    if not oldEffect then return newEffect end
    if not newEffect then return oldEffect end
    if oldEffect.effectType == newEffect.effectType then
        -- 同类型效果，后触发覆盖先触发
        return newEffect
    end
    -- 不同类型，共存
    return {
        effectType = oldEffect.effectType,
        value = oldEffect.value + (newEffect.value or 0),
    }
end

-- ============================================================================
-- 持久化与同步
-- ============================================================================

--- 保存结拜组数据到持久化
function M.SaveBrotherhood(brotherhoodId)
    if not brotherhoodId then return false end
    local group = _brotherhoodGroups[brotherhoodId]
    if not group then return false end
    -- 通过SaveSystem保存
    if SaveSystem and SaveSystem.Save then
        SaveSystem.Save("brotherhood_groups", brotherhoodId, group)
    end
    return true
end

--- 从持久化加载结拜组
function M.LoadBrotherhood(brotherhoodId)
    if not brotherhoodId then return nil end
    if SaveSystem and SaveSystem.Load then
        local data = SaveSystem.Load("brotherhood_groups", brotherhoodId)
        if data then
            _brotherhoodGroups[brotherhoodId] = data
            return data
        end
    end
    return _brotherhoodGroups[brotherhoodId]
end

--- 同步结拜数据到客户端
function M.SyncBrotherhoodToClient(playerId)
    if not playerId then return nil end
    local info = M.GetPlayerBrotherhood(playerId)
    if not info then return nil end
    -- TODO: 通过ActionClient推送数据到客户端
    return info
end

--- 刷新玩家结拜称谓显示
function M.RefreshBrotherhoodTitle(playerId)
    if not playerId then return false end
    local rel = _playerRelations[playerId]
    if not rel or not rel.active then return false end
    local group = _brotherhoodGroups[rel.brotherhoodId]
    if not group then return false end
    rel.title = M.GetPlayerTitleInBrotherhood(playerId, group, group.fullTitle)
    local p = PlayerData.GetPlayerData and PlayerData.GetPlayerData(playerId)
    if p and p.brotherhoodData then
        p.brotherhoodData.title = rel.title
    end
    return true
end

-- ============================================================================
-- 获取结拜组原始数据（供内部/调试用）
-- ============================================================================

function M.GetBrotherhoodGroupRaw(brotherhoodId)
    if not brotherhoodId then return nil end
    return _brotherhoodGroups[brotherhoodId]
end

function M.GetPlayerRelationRaw(playerId)
    if not playerId then return nil end
    return _playerRelations[playerId]
end

function M.SetBrotherhoodGroupsForTest(groups)
    _brotherhoodGroups = groups or {}
end

function M.SetPlayerRelationsForTest(relations)
    _playerRelations = relations or {}
end

-- ============================================================================
-- 调试信息
-- ============================================================================

function M.DebugDump()
    print("=== BrotherhoodManager Dump ===")
    print("Groups count:", #_brotherhoodGroups)
    for gid, g in pairs(_brotherhoodGroups) do
        print("  Group:", gid, g.fullTitle, "Members:", g.memberCount, "Status:", g.status)
    end
    print("Relations count:", #_playerRelations)
    for pid, r in pairs(_playerRelations) do
        print("  Player:", pid, "Group:", r.brotherhoodId, "Active:", r.active)
    end
    print("=== End Dump ===")
end

return M

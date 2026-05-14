-- TeamManager.lua - 组队5系统（5人组队/邀请/退出/队长移交）
local PlayerData = require "Core.PlayerData"

local M = {}

M.MAX_TEAM_SIZE = 5
M.INVITE_TIMEOUT = 30

M.TeamList = {}

function M.InitNewCharacter(p)
    if not p then return end
    p.teamData = p.teamData or {
        teamId = nil,
        isLeader = false,
        invites = {},
    }
end

function M.CreateTeam(p)
    if not p then return false, "无角色数据" end
    M.InitNewCharacter(p)
    if p.teamData and p.teamData.teamId then return false, "已在队伍中" end
    local teamId = "team_" .. os.time() .. "_" .. math.random(1000, 9999)
    M.TeamList[teamId] = {
        id = teamId,
        leader = p.name,
        members = {{ name = p.name, level = p.level, element = p.element, isLeader = true, follow = true, ready = false }},
        maxSize = M.MAX_TEAM_SIZE,
        createdTime = os.time(),
    }
    p.teamData.teamId = teamId
    p.teamData.isLeader = true
    PlayerData.Save()
    return true, "创建队伍成功！"
end

function M.Invite(p, targetPlayerName)
    if not p or not p.teamData then return false, "无角色数据" end
    local teamId = p.teamData.teamId
    if not teamId then return false, "不在队伍中" end
    local team = M.TeamList[teamId]
    if not team then return false, "队伍不存在" end
    if not p.teamData.isLeader then return false, "只有队长可以邀请" end
    if #team.members >= team.maxSize then return false, "队伍已满" end
    for _, m in ipairs(team.members) do
        if m.name == targetPlayerName then return false, "该玩家已在队伍中" end
    end
    team.invites = team.invites or {}
    team.invites[targetPlayerName] = { from = p.name, teamId = teamId, expireAt = os.time() + M.INVITE_TIMEOUT }
    local msg = "已邀请" .. targetPlayerName .. "加入队伍"
    return true, msg
end

function M.AcceptInvite(p, teamId)
    if not p then return false, "无角色数据" end
    M.InitNewCharacter(p)
    if p.teamData.teamId then return false, "已在队伍中" end
    local team = M.TeamList[teamId]
    if not team then return false, "邀请队伍不存在" end
    local inv = team.invites and team.invites[p.name]
    if not inv then return false, "没有该队伍邀请" end
    if os.time() > (inv.expireAt or 0) then team.invites[p.name] = nil; return false, "邀请已过期" end
    if #team.members >= team.maxSize then return false, "队伍已满" end
    table.insert(team.members, { name = p.name, level = p.level, element = p.element, isLeader = false, follow = true, ready = false })
    team.invites[p.name] = nil
    p.teamData.teamId = teamId; p.teamData.isLeader = false; p.teamData.followLeader = true
    PlayerData.Save()
    return true, "加入队伍成功"
end

function M.DeclineInvite(p, teamId)
    if not p then return false, "无角色数据" end
    local team = M.TeamList[teamId]
    if team and team.invites then team.invites[p.name] = nil end
    return true, "已拒绝邀请"
end

function M.JoinTeam(p, teamId)
    -- 兼容旧UI/单机：无邀请时允许申请加入公开队伍
    if not p then return false, "无角色数据" end
    M.InitNewCharacter(p)
    local team = M.TeamList[teamId]
    if not team then return false, "队伍不存在" end
    if p.teamData.teamId then return false, "已在队伍中" end
    if #team.members >= team.maxSize then return false, "队伍已满" end
    table.insert(team.members, { name = p.name, level = p.level, element = p.element, isLeader = false, follow = true, ready = false })
    p.teamData.teamId = teamId; p.teamData.isLeader = false; p.teamData.followLeader = true
    PlayerData.Save()
    return true, "加入队伍成功"
end

function M.LeaveTeam(p)
    if not p or not p.teamData then return false, "无角色数据" end
    local teamId = p.teamData.teamId
    if not teamId then return false, "不在队伍中" end
    local team = M.TeamList[teamId]
    if not team then p.teamData.teamId = nil; p.teamData.isLeader = false; return true, "已退出队伍" end
    local newMembers = {}
    local wasLeader = p.teamData.isLeader
    for _, m in ipairs(team.members) do
        if m.name ~= p.name then table.insert(newMembers, m) end
    end
    if #newMembers == 0 then
        M.TeamList[teamId] = nil
    else
        team.members = newMembers
        if wasLeader then
            team.leader = newMembers[1].name
            newMembers[1].isLeader = true
        end
    end
    p.teamData.teamId = nil
    p.teamData.isLeader = false
    PlayerData.Save()
    return true, "已退出队伍"
end

function M.TransferLeader(p, targetName)
    if not p or not p.teamData then return false, "无角色数据" end
    if not p.teamData.isLeader then return false, "只有队长才能转让" end
    local team = M.TeamList[p.teamData.teamId]
    if not team then return false, "队伍不存在" end
    for _, m in ipairs(team.members) do
        if m.name == targetName then
            for _, mm in ipairs(team.members) do mm.isLeader = (mm.name == targetName) end
            team.leader = targetName
            p.teamData.isLeader = false
            PlayerData.Save()
            return true, "已将队长转让给" .. targetName
        end
    end
    return false, "找不到目标玩家"
end

function M.KickMember(p, targetName)
    if not p or not p.teamData then return false, "无角色数据" end
    if not p.teamData.isLeader then return false, "只有队长才能踢人" end
    local team = M.TeamList[p.teamData.teamId]
    if not team then return false, "队伍不存在" end
    local newMembers = {}
    for _, m in ipairs(team.members) do
        if m.name ~= targetName then table.insert(newMembers, m) end
    end
    if #newMembers == #team.members then return false, "找不到该成员" end
    team.members = newMembers
    PlayerData.Save()
    return true, "已踢出" .. targetName
end

function M.SetFollowLeader(p, enabled)
    if not p or not p.teamData or not p.teamData.teamId then return false, "不在队伍中" end
    local team = M.TeamList[p.teamData.teamId]
    if not team then return false, "队伍不存在" end
    for _, m in ipairs(team.members) do
        if m.name == p.name then m.follow = enabled and true or false; break end
    end
    p.teamData.followLeader = enabled and true or false
    PlayerData.Save()
    return true, enabled and "已开启队长跟随" or "已取消队长跟随"
end

function M.SetReady(p, ready)
    if not p or not p.teamData or not p.teamData.teamId then return false, "不在队伍中" end
    local team = M.TeamList[p.teamData.teamId]
    if not team then return false, "队伍不存在" end
    for _, m in ipairs(team.members) do if m.name == p.name then m.ready = ready and true or false end end
    return true, ready and "已准备" or "已取消准备"
end

function M.AutoMatch(p, levelMin, levelMax)
    if not p then return false, "无角色数据" end
    M.InitNewCharacter(p)
    if p.teamData.teamId then return false, "已在队伍中" end
    levelMin = levelMin or math.max(1, (p.level or 1) - 10)
    levelMax = levelMax or ((p.level or 1) + 10)
    for teamId, team in pairs(M.TeamList) do
        if #team.members < (team.maxSize or M.MAX_TEAM_SIZE) then
            local leaderLevel = team.members[1] and team.members[1].level or p.level
            if leaderLevel >= levelMin and leaderLevel <= levelMax then
                return M.JoinTeam(p, teamId)
            end
        end
    end
    return M.CreateTeam(p)
end

function M.GetLeaderPosition(p)
    local team = M.GetTeamInfo(p)
    if not team then return nil end
    return team.leaderPos or { map = team.map or "unknown", x = team.x or 0, y = team.y or 0 }
end

function M.UpdateLeaderPosition(p, map, x, y)
    if not p or not p.teamData or not p.teamData.isLeader then return false, "只有队长可同步位置" end
    local team = M.TeamList[p.teamData.teamId]
    if not team then return false, "队伍不存在" end
    team.leaderPos = { map = map, x = x, y = y, time = os.time() }
    team.map, team.x, team.y = map, x, y
    return true, "队伍位置已同步"
end

function M.GetTeamInfo(p)
    if not p or not p.teamData then return nil end
    local teamId = p.teamData.teamId
    if not teamId then return nil end
    return M.TeamList[teamId]
end

function M.GetTeamCombatBonus(p)
    local bonus = { attack = 0, defense = 0, maxHp = 0, speed = 0 }
    local team = M.GetTeamInfo(p)
    if not team then return bonus end
    local count = #team.members
    if count <= 1 then return bonus end
    local scale = 0.05 * (count - 1)
    bonus.attack = math.floor(20 * scale)
    bonus.defense = math.floor(10 * scale)
    bonus.maxHp = math.floor(200 * scale)
    bonus.speed = math.floor(5 * scale)
    return bonus
end

function M.GetTeamDamageBonus(p)
    local team = M.GetTeamInfo(p)
    if not team or #team.members <= 1 then return 1.0 end
    return 1.0 + (#team.members - 1) * 0.1
end

function M.GetInfo(p)
    if not p then return { teamId = nil } end
    M.InitNewCharacter(p)
    return p.teamData
end

return M

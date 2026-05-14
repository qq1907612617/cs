-- ============================================================================
-- SocialManager.lua - 社交管理器（问道端游1:1还原）
-- 好友系统：分组/亲密度/祝福/仇人/黑名单/在线状态/好友请求
-- ============================================================================

local GameConfig = require "Config.GameConfig"
local PlayerData = require "Core.PlayerData"

local M = {}

local G = GameConfig.Game

-- ============================================================================
-- 常量
-- ============================================================================
M.MAX_FRIENDS = 50
M.MAX_GROUPS = 10
M.INTIMACY_PER_BATTLE = 2        -- 一起战斗亲密度+2
M.INTIMACY_PER_GIFT = 10         -- 赠送礼物亲密度+10
M.INTIMACY_PER_BLESS = 5         -- 祝福亲密度+5
M.BLESS_DAILY_LIMIT = 20         -- 每日祝福上限
M.MAX_INTIMACY = 10000
M.FRIEND_REQUEST_TIMEOUT = 86400 -- 好友请求24h过期

M.FriendStatus = { ONLINE = "online", OFFLINE = "offline", BUSY = "busy", AWAY = "away" }
M.ChatChannel = { WORLD = "world", GUILD = "guild", TEAM = "team", PRIVATE = "private", SYSTEM = "system" }
M.ChannelName = { world = "世界", guild = "帮派", team = "队伍", private = "私聊", system = "系统" }

-- 亲密度等级：0/100/500/1000/2000/5000
M.INTIMACY_TIERS = { 0, 100, 500, 1000, 2000, 5000 }
M.INTIMACY_TIER_NAMES = { "素不相识", "点头之交", "把酒言欢", "肝胆相照", "生死之交", "莫逆之交" }

-- 亲密度加成（攻击/防御/气血）：每级递增
M.INTIMACY_BONUS_PER_TIER = { attack = 5, defense = 3, maxHp = 50 }

-- ============================================================================
-- 初始化
-- ============================================================================
function M.InitNewCharacter(p)
    if not p then return end
    p.social = p.social or {
        friends      = {},  -- { id, name, level, element, status, lastOnline, group, intimacy, blessToday }
        blacklist    = {},  -- { id, name }
        enemies      = {},  -- { id, name, killCount, lastKill }
        chatHistory  = {},
        friendLimit  = M.MAX_FRIENDS,
        pendingReqs  = {},  -- { fromId, fromName, time, status }
        friendGroups = { "好友", "师徒", "结拜", "固定队" },
        blessToday   = 0,
        lastBlessDate = "",
        intimacyLog  = {},
    }
    print("[SocialManager] 初始化完成")
end

function M.EnsureSocialData(p)
    if not p then return end
    if not p.social then M.InitNewCharacter(p) end
    local s = p.social
    s.friends      = s.friends      or {}
    s.blacklist    = s.blacklist    or {}
    s.enemies      = s.enemies      or {}
    s.chatHistory  = s.chatHistory  or {}
    s.pendingReqs  = s.pendingReqs  or {}
    s.friendGroups = s.friendGroups or { "好友", "师徒", "结拜", "固定队" }
    s.blessToday   = s.blessToday   or 0
    s.lastBlessDate = s.lastBlessDate or ""
    s.intimacyLog  = s.intimacyLog  or {}
    s.friendLimit  = s.friendLimit  or M.MAX_FRIENDS
end

-- ============================================================================
-- 好友亲密等级
-- ============================================================================
function M.GetIntimacyTier(intimacy)
    intimacy = intimacy or 0
    local tier = 1
    for i = #M.INTIMACY_TIERS, 1, -1 do
        if intimacy >= M.INTIMACY_TIERS[i] then tier = i; break end
    end
    return tier, M.INTIMACY_TIER_NAMES[tier] or "素不相识"
end

function M.GetIntimacyBonus(intimacy)
    local tier = M.GetIntimacyTier(intimacy)
    return {
        attack = math.floor(M.INTIMACY_BONUS_PER_TIER.attack * tier),
        defense = math.floor(M.INTIMACY_BONUS_PER_TIER.defense * tier),
        maxHp = math.floor(M.INTIMACY_BONUS_PER_TIER.maxHp * tier),
    }
end

-- ============================================================================
-- 好友请求
-- ============================================================================
function M.SendFriendRequest(fromId, fromName, targetId)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    M.EnsureSocialData(p)

    -- 检查是否已为好友
    for _, f in ipairs(p.social.friends) do
        if f.id == fromId then return false, "已经是好友了" end
    end

    -- 检查黑名单
    for _, b in ipairs(p.social.blacklist) do
        if b.id == fromId then return false, "已在黑名单中" end
    end

    -- 检查已有请求（防刷）
    for _, r in ipairs(p.social.pendingReqs) do
        if r.fromId == fromId and r.status == "pending" then
            return false, "已发送过请求，请等待回复"
        end
    end

    table.insert(p.social.pendingReqs, {
        fromId = fromId,
        fromName = fromName,
        time = os.time(),
        status = "pending",
    })

    -- 清理过期请求
    local now = os.time()
    for i = #p.social.pendingReqs, 1, -1 do
        if p.social.pendingReqs[i].time and now - p.social.pendingReqs[i].time > M.FRIEND_REQUEST_TIMEOUT then
            table.remove(p.social.pendingReqs, i)
        end
    end

    PlayerData.Save()
    return true, "好友请求已发送"
end

function M.AcceptFriendRequest(requestId)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    M.EnsureSocialData(p)

    for i, r in ipairs(p.social.pendingReqs) do
        if r.status == "pending" then
            r.status = "accepted"
            -- 添加好友（模拟对方在线）
            local friendData = { id = r.fromId, name = r.fromName, level = 1, element = "gold", status = "offline" }
            local ok, msg = M.AddFriend(friendData)
            if not ok then return false, msg end
            table.remove(p.social.pendingReqs, i)
            PlayerData.Save()
            return true, "已接受" .. r.fromName .. "的好友请求"
        end
    end
    return false, "没有找到该请求"
end

function M.DeclineFriendRequest(requestId)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    M.EnsureSocialData(p)

    for i, r in ipairs(p.social.pendingReqs) do
        if r.status == "pending" then
            r.status = "declined"
            table.remove(p.social.pendingReqs, i)
            PlayerData.Save()
            return true, "已拒绝"
        end
    end
    return false, "没有找到该请求"
end

function M.GetPendingRequests()
    local p = PlayerData.GetPlayer()
    if not p then return {} end
    M.EnsureSocialData(p)
    return p.social.pendingReqs
end

-- ============================================================================
-- 好友分组管理
-- ============================================================================
function M.GetFriendGroups()
    local p = PlayerData.GetPlayer()
    if not p then return {} end
    M.EnsureSocialData(p)
    return p.social.friendGroups
end

function M.AddFriendGroup(name)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    M.EnsureSocialData(p)

    if #p.social.friendGroups >= M.MAX_GROUPS then return false, "分组已达上限" end
    for _, g in ipairs(p.social.friendGroups) do
        if g == name then return false, "分组已存在" end
    end
    table.insert(p.social.friendGroups, name)
    PlayerData.Save()
    return true, "分组创建成功"
end

function M.RemoveFriendGroup(name)
    local p = PlayerData.GetPlayer()
    if not p then return false end
    M.EnsureSocialData(p)

    for i, g in ipairs(p.social.friendGroups) do
        if g == name then
            -- 将组内好友移回默认组
            for _, f in ipairs(p.social.friends) do
                if f.group == name then f.group = "好友" end
            end
            table.remove(p.social.friendGroups, i)
            PlayerData.Save()
            return true
        end
    end
    return false, "分组不存在"
end

function M.SetFriendGroup(friendId, groupName)
    local p = PlayerData.GetPlayer()
    if not p then return false end
    M.EnsureSocialData(p)

    for _, f in ipairs(p.social.friends) do
        if f.id == friendId then
            f.group = groupName
            PlayerData.Save()
            return true
        end
    end
    return false, "好友不存在"
end

function M.GetFriendsByGroup(groupName)
    local p = PlayerData.GetPlayer()
    if not p then return {} end
    M.EnsureSocialData(p)

    local result = {}
    for _, f in ipairs(p.social.friends) do
        if (not groupName or f.group == groupName or (groupName == "好友" and not f.group)) then
            table.insert(result, f)
        end
    end
    return result
end

-- ============================================================================
-- 好友操作
-- ============================================================================
function M.AddFriend(friendData)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    M.EnsureSocialData(p)
    friendData = friendData or {}
    if not friendData.id then return false, "好友ID不能为空" end
    friendData.id = tostring(friendData.id)
    friendData.name = tostring(friendData.name or friendData.id)

    if #p.social.friends >= (p.social.friendLimit or M.MAX_FRIENDS) then
        return false, "好友数量已达上限(" .. (p.social.friendLimit or M.MAX_FRIENDS) .. ")"
    end

    for _, f in ipairs(p.social.friends) do
        if f.id == friendData.id then return false, "已经是好友了" end
    end
    for _, b in ipairs(p.social.blacklist) do
        if b.id == friendData.id then return false, "对方在黑名单中" end
    end

    table.insert(p.social.friends, {
        id         = friendData.id,
        name       = friendData.name,
        level      = friendData.level or 1,
        element    = friendData.element or "gold",
        status     = friendData.status or "offline",
        lastOnline = friendData.lastOnline or os.date("%Y-%m-%d %H:%M"),
        group      = friendData.group or "好友",
        intimacy   = 0,
        blessToday = 0,
    })

    PlayerData.Save()
    return true, "添加成功"
end

function M.RemoveFriend(friendId)
    local p = PlayerData.GetPlayer()
    if not p then return false end
    M.EnsureSocialData(p)
    friendId = tostring(friendId or "")

    for i, f in ipairs(p.social.friends) do
        if tostring(f.id or "") == friendId then
            table.remove(p.social.friends, i)
            PlayerData.Save()
            return true, "已删除好友"
        end
    end
    return false, "好友不存在"
end

function M.GetFriends()
    local p = PlayerData.GetPlayer()
    if not p then return {} end
    M.EnsureSocialData(p)
    -- 更新在线状态（模拟）
    for _, f in ipairs(p.social.friends) do
        if type(f.id) == "string" and f.id:find("^npc_") then
            f.status = M.FriendStatus.ONLINE
            f.lastOnline = "刚刚"
        end
    end
    return p.social.friends
end

function M.GetOnlineCount()
    local count = 0
    for _, f in ipairs(M.GetFriends()) do
        if f.status == M.FriendStatus.ONLINE then count = count + 1 end
    end
    return count
end

function M.GetFriendCount()
    local p = PlayerData.GetPlayer()
    if not p then return 0, M.MAX_FRIENDS end
    M.EnsureSocialData(p)
    return #p.social.friends, p.social.friendLimit or M.MAX_FRIENDS
end

-- ============================================================================
-- 亲密度
-- ============================================================================
function M.AddIntimacy(friendId, amount)
    local p = PlayerData.GetPlayer()
    if not p then return false end
    M.EnsureSocialData(p)

    for _, f in ipairs(p.social.friends) do
        if f.id == friendId then
            f.intimacy = math.min((f.intimacy or 0) + amount, M.MAX_INTIMACY)
            table.insert(p.social.intimacyLog, {
                friendId = friendId,
                friendName = f.name,
                amount = amount,
                time = os.time(),
                total = f.intimacy,
            })
            while #p.social.intimacyLog > 200 do table.remove(p.social.intimacyLog, 1) end
            PlayerData.Save()
            return true, "亲密度+" .. amount .. "(当前:" .. f.intimacy .. ")"
        end
    end
    return false, "好友不存在"
end

function M.GetIntimacy(friendId)
    for _, f in ipairs(M.GetFriends()) do
        if f.id == friendId then return f.intimacy or 0 end
    end
    return 0
end

-- ============================================================================
-- 祝福系统
-- ============================================================================
function M.SendBless(friendId)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    M.EnsureSocialData(p)

    local today = os.date("%Y%m%d")
    if p.social.lastBlessDate ~= today then
        p.social.blessToday = 0
        p.social.lastBlessDate = today
    end

    if p.social.blessToday >= M.BLESS_DAILY_LIMIT then
        return false, "每日祝福已达上限(" .. M.BLESS_DAILY_LIMIT .. ")"
    end

    local ok, msg = M.AddIntimacy(friendId, M.INTIMACY_PER_BLESS)
    if not ok then return false, msg end

    p.social.blessToday = p.social.blessToday + 1
    PlayerData.Save()
    return true, "祝福成功！亲密度+" .. M.INTIMACY_PER_BLESS
end

function M.GetBlessStatus()
    local p = PlayerData.GetPlayer()
    if not p then return {} end
    M.EnsureSocialData(p)

    local today = os.date("%Y%m%d")
    if p.social.lastBlessDate ~= today then
        p.social.blessToday = 0
        p.social.lastBlessDate = today
    end

    return { used = p.social.blessToday, limit = M.BLESS_DAILY_LIMIT }
end

-- ============================================================================
-- 赠送礼物
-- ============================================================================
function M.SendGift(friendId, itemId, count)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    M.EnsureSocialData(p)
    if not itemId then return false, "物品不能为空" end

    count = count or 1
    local InventoryManager = require "Systems.InventoryManager"
    if (InventoryManager.CountItem(itemId) or 0) < count then
        return false, "物品不足"
    end

    if not InventoryManager.RemoveItemById(itemId, count) then
        return false, "扣除物品失败"
    end
    local ok, msg = M.AddIntimacy(friendId, M.INTIMACY_PER_GIFT * count)
    if not ok then
        InventoryManager.AddItem({ id = itemId, name = itemId, count = count }, count)
        return false, msg
    end

    PlayerData.Save()
    return true, "赠送成功！亲密度+" .. (M.INTIMACY_PER_GIFT * count)
end

-- ============================================================================
-- 仇人系统
-- ============================================================================
function M.AddEnemy(enemyId, enemyName)
    local p = PlayerData.GetPlayer()
    if not p then return end
    M.EnsureSocialData(p)

    for _, e in ipairs(p.social.enemies) do
        if e.id == enemyId then
            e.killCount = (e.killCount or 0) + 1
            e.lastKill = os.time()
            PlayerData.Save()
            return
        end
    end

    table.insert(p.social.enemies, {
        id = enemyId,
        name = enemyName,
        killCount = 1,
        lastKill = os.time(),
    })
    PlayerData.Save()
end

function M.RemoveEnemy(enemyId)
    local p = PlayerData.GetPlayer()
    if not p then return false end
    M.EnsureSocialData(p)

    for i, e in ipairs(p.social.enemies) do
        if e.id == enemyId then
            table.remove(p.social.enemies, i)
            PlayerData.Save()
            return true
        end
    end
    return false
end

function M.GetEnemies()
    local p = PlayerData.GetPlayer()
    if not p then return {} end
    M.EnsureSocialData(p)
    return p.social.enemies
end

-- ============================================================================
-- 黑名单
-- ============================================================================
function M.AddToBlacklist(id, name)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    M.EnsureSocialData(p)
    if not id then return false, "对象ID不能为空" end
    id = tostring(id)
    name = tostring(name or id)

    for _, b in ipairs(p.social.blacklist) do
        if tostring(b.id or "") == id then return false, "已在黑名单" end
    end

    table.insert(p.social.blacklist, { id = id, name = name })
    for i, f in ipairs(p.social.friends) do
        if tostring(f.id or "") == id then table.remove(p.social.friends, i); break end
    end
    PlayerData.Save()
    return true, "已加入黑名单"
end

function M.RemoveFromBlacklist(id)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    M.EnsureSocialData(p)
    id = tostring(id or "")
    for i, b in ipairs(p.social.blacklist) do
        if tostring(b.id or "") == id then table.remove(p.social.blacklist, i); PlayerData.Save(); return true, "已移出黑名单" end
    end
    return false, "黑名单中不存在"
end

function M.GetBlacklist()
    local p = PlayerData.GetPlayer() if not p then return {} end
    M.EnsureSocialData(p)
    return p.social.blacklist
end

-- ============================================================================
-- 聊天
-- ============================================================================
function M.SendChat(channel, text)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    M.EnsureSocialData(p)
    channel = channel or "world"
    text = tostring(text or "")
    if #text < 1 then return false, "消息不能为空" end

    table.insert(p.social.chatHistory, {
        channel = channel, sender = p.name, text = text,
        time = os.date("%H:%M"), isSelf = true,
    })
    while #p.social.chatHistory > 200 do table.remove(p.social.chatHistory, 1) end
    M.SimulateNPCReply(channel)
    PlayerData.Save()
    return true, "发送成功"
end

function M.SimulateNPCReply(channel)
    local p = PlayerData.GetPlayer()
    if not p then return end

    local replies = {
        world = {
            { name = "剑意无双", text = "今天终于突破金丹期了！" },
            { name = "云中仙",   text = "有队伍刷十绝阵吗？带我一个" },
            { name = "烈焰狂刀", text = "收各属性天书，有货的密" },
            { name = "逍遥散人", text = "新手求带，拜师也行" },
            { name = "碧落仙子", text = "门派贡献任务有人组吗？" },
        },
        guild = {
            { name = "【帮主】龙战天下", text = "今晚帮战8点集合，全员必须到" },
            { name = "【长老】暗夜星辰", text = "帮派技能研究到第3级了，大家快来学" },
        },
        team = {
            { name = "队员·清风", text = "队长我在天墉城了" },
            { name = "队员·明月", text = "等我换个装备" },
        },
    }

    local pool = replies[channel]
    if not pool then return end

    -- 概率回复（不是每次都回，模拟真实感）
    if math.random() < 0.6 then
        local reply = pool[math.random(#pool)]
        table.insert(p.social.chatHistory, {
            channel = channel, sender = reply.name, text = reply.text,
            time = os.date("%H:%M"), isSelf = false,
        })
    end
end

function M.GetChatHistory(channel)
    local p = PlayerData.GetPlayer()
    if not p then return {} end
    M.EnsureSocialData(p)
    if not channel then return p.social.chatHistory end
    local filtered = {}
    for _, msg in ipairs(p.social.chatHistory) do
        if msg.channel == channel then table.insert(filtered, msg) end
    end
    return filtered
end

-- ============================================================================
-- 在线状态查询
-- ============================================================================
function M.GetFriendStatus(friendId)
    for _, f in ipairs(M.GetFriends()) do
        if f.id == friendId then
            return { status = f.status, lastOnline = f.lastOnline, level = f.level }
        end
    end
    return nil
end

-- ============================================================================
-- 推荐好友（基于等级/相性）
-- ============================================================================
function M.GetRecommendedFriends()
    local p = PlayerData.GetPlayer()
    if not p then return {} end
    M.EnsureSocialData(p)

    local candidates = {
        { id = "npc_rec_1", name = "苍狼",   level = p.level + math.random(-5, 5), element = "earth" },
        { id = "npc_rec_2", name = "紫薇",   level = p.level + math.random(-3, 3), element = "water" },
        { id = "npc_rec_3", name = "天枢",   level = p.level + math.random(-2, 8), element = "fire" },
        { id = "npc_rec_4", name = "瑶光",   level = p.level + math.random(-8, 2), element = "wood" },
        { id = "npc_rec_5", name = "开阳",   level = p.level + math.random(-5, 5), element = "gold" },
    }

    -- 过滤已加好友
    local friendIds = {}
    for _, f in ipairs(p.social.friends) do friendIds[f.id] = true end

    local result = {}
    for _, c in ipairs(candidates) do
        if not friendIds[c.id] then table.insert(result, c) end
    end
    return result
end

-- ============================================================================
-- 初始NPC好友生成
-- ============================================================================
function M.GenerateNPCFriends(p)
    if not p then return end
    M.EnsureSocialData(p)
    if #p.social.friends > 0 then return end

    local npcFriends = {
        { id = "npc_001", name = "剑意无双",   level = 35, element = "gold",  status = "online",  group = "好友", intimacy = math.random(100, 500) },
        { id = "npc_002", name = "云中仙",     level = 28, element = "water", status = "online",  group = "好友", intimacy = math.random(50, 300) },
        { id = "npc_003", name = "落花流水",   level = 42, element = "wood",  status = "offline", group = "好友", intimacy = math.random(200, 800) },
        { id = "npc_004", name = "烈焰狂刀",   level = 50, element = "fire",  status = "busy",    group = "固定队", intimacy = math.random(500, 2000) },
        { id = "npc_005", name = "厚土真人",   level = 22, element = "earth", status = "online",  group = "好友", intimacy = math.random(10, 100) },
        { id = "npc_006", name = "明月清风",   level = 38, element = "water", status = "offline", group = "结拜", intimacy = math.random(1000, 3000) },
        { id = "npc_007", name = "逍遥散人",   level = 45, element = "gold",  status = "online",  group = "好友", intimacy = math.random(300, 1000) },
        { id = "npc_008", name = "碧落仙子",   level = 31, element = "wood",  status = "offline", group = "师徒", intimacy = math.random(2000, 5000) },
    }

    for _, f in ipairs(npcFriends) do
        f.lastOnline = os.date("%Y-%m-%d %H:%M")
        table.insert(p.social.friends, f)
    end
    print("[SocialManager] 生成" .. #npcFriends .. "个NPC好友")
end

-- ============================================================================
-- 私聊历史
-- ============================================================================
M.privateChats = {}  -- targetName -> { { sender, text, time, isSelf }, ... }

function M.GeneratePrivateChat(p, targetName)
    if not p or not targetName then return end
    M.EnsureSocialData(p)
    if not M.privateChats then M.privateChats = {} end
    local key = targetName
    if M.privateChats[key] and #M.privateChats[key] > 0 then return end

    M.privateChats[key] = {
        { sender = "我", text = "仙友好，最近可好？", time = os.date("%H:%M"), isSelf = true },
        { sender = targetName, text = "一切安好！有日子没见了，在哪修行？", time = os.date("%H:%M"), isSelf = false },
        { sender = "我", text = "在天墉城帮派呢，有空一起刷道", time = os.date("%H:%M"), isSelf = true },
        { sender = targetName, text = "好啊！今晚我也上线", time = os.date("%H:%M"), isSelf = false },
    }
end

function M.GetPrivateChatHistory(targetName)
    if not M.privateChats then M.privateChats = {} end
    return M.privateChats[targetName] or {}
end

-- ============================================================================
-- 系统消息 & 世界聊天模拟
-- ============================================================================
function M.GenerateSystemMessages(p)
    if not p then return end
    M.EnsureSocialData(p)

    local sysMsgs = {
        { channel = "system", sender = "系统", text = "欢迎回到问道仙境！", time = os.date("%H:%M"), isSelf = false },
        { channel = "system", sender = "系统", text = "今日活跃度任务已刷新", time = os.date("%H:%M"), isSelf = false },
    }

    for _, msg in ipairs(sysMsgs) do
        table.insert(p.social.chatHistory, msg)
    end
    while #p.social.chatHistory > 200 do table.remove(p.social.chatHistory, 1) end
end

function M.GenerateWorldChat(p)
    if not p then return end
    M.EnsureSocialData(p)

    local worldMsgs = {
        { channel = "world", sender = "剑意无双", text = "今天终于突破金丹期了！", time = os.date("%H:%M"), isSelf = false },
        { channel = "world", sender = "云中仙",   text = "有队伍刷十绝阵吗？带我一个", time = os.date("%H:%M"), isSelf = false },
        { channel = "world", sender = "烈焰狂刀", text = "收各属性天书，有货的密", time = os.date("%H:%M"), isSelf = false },
        { channel = "world", sender = "逍遥散人", text = "新手求带，拜师也行", time = os.date("%H:%M"), isSelf = false },
        { channel = "world", sender = "碧落仙子", text = "门派贡献任务有人组吗？", time = os.date("%H:%M"), isSelf = false },
    }

    for _, msg in ipairs(worldMsgs) do
        table.insert(p.social.chatHistory, msg)
    end
    while #p.social.chatHistory > 200 do table.remove(p.social.chatHistory, 1) end
end

return M
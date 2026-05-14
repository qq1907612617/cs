-- ============================================================================
-- Server.lua - 问道仙境 服务端入口（Headless 模式）
-- 完整版：连接管理 / 消息路由 / 心跳 / 房间/会话管理 / 广播 / 单发
-- ============================================================================

-- 服务端运行时注入的全局变量
---@diagnostic disable: undefined-global

local Server = {}
local Shared = require("network.Shared")
local Validation = require("network.ServerValidation")
local AntiCheat = require("network.ServerAntiCheat")
local ServerActions = require("network.ServerActions")

require "LuaScripts/Utilities/Sample"

-- ============================================================================
-- Mock graphics for headless mode
-- ============================================================================
if GetGraphics() == nil then
    local mockGraphics = {
        SetWindowIcon = function() end,
        SetWindowTitleAndIcon = function() end,
        GetWidth = function() return 1920 end,
        GetHeight = function() return 1080 end,
    }
    function GetGraphics() return mockGraphics end
    graphics = mockGraphics
    console = { background = {} }
    function GetConsole() return console end
    debugHud = {}
    function GetDebugHud() return debugHud end
end

-- ============================================================================
-- 状态变量
-- ============================================================================
local EVENTS = Shared.EVENTS

-- 连接管理
local connections_  = {}   -- connKey -> connection
local userIds_      = {}   -- connKey -> userId (int64)
local userNames_    = {}   -- connKey -> playerName
local userZones_    = {}   -- connKey -> zoneId

-- 心跳跟踪
local lastHeartbeatAck_ = {}   -- connKey -> timestamp (os.clock)
local heartbeatTimers_  = {}   -- connKey -> timer (seconds since last heartbeat)
local serverStartTime_ = 0    -- 服务端启动时间戳

-- 数据推送标记（避免重复加载）
local dataSent_     = {}   -- connKey -> true

-- 区域管理
local zones_        = {}   -- zoneId -> { connKey1, connKey2, ... }

-- 组队管理
local teams_        = {}   -- teamId -> { leader = connKey, members = { connKey, ... } }
local playerTeam_   = {}   -- connKey -> teamId
local nextTeamId_   = 1

-- 房间管理（副本/战场等独立房间）
local rooms_        = {}   -- roomId -> { type, owner, members = {}, state, data = {} }
local playerRoom_   = {}   -- connKey -> roomId
local nextRoomId_   = 1000

-- 玩家在线列表（userId -> connKey 反向索引）
local onlinePlayers_ = {}  -- userId -> connKey

-- 连接时间记录（用于会话管理）
local connectTimes_ = {}   -- connKey -> os.time()

-- 定时广播（时间同步/公告）
local timeSyncTimer_ = 0
local TIME_SYNC_INTERVAL = 60.0  -- 每 60 秒广播一次服务端时间

-- ============================================================================
-- 工具函数
-- ============================================================================

--- 获取连接唯一标识
local function ConnKey(connection)
    return tostring(connection:GetAddress()) .. ":" .. tostring(connection:GetPort())
end

--- 通过 userId 查找连接
local function FindConnectionByUserId(targetUserId)
    local connKey = onlinePlayers_[targetUserId]
    if connKey and connections_[connKey] then
        return connections_[connKey]
    end
    return nil
end

--- 通过 connKey 获取 userId
local function GetUserId(connKey)
    return userIds_[connKey]
end

--- 广播事件给所有在线玩家
local function BroadcastToAll(eventName, eventData)
    for _, conn in pairs(connections_) do
        conn:SendRemoteEvent(eventName, true, eventData)
    end
end

--- 广播事件给同区域玩家
local function BroadcastToZone(zoneId, eventName, eventData, excludeKey)
    local members = zones_[zoneId]
    if not members then return end
    for _, key in ipairs(members) do
        if key ~= excludeKey and connections_[key] then
            connections_[key]:SendRemoteEvent(eventName, true, eventData)
        end
    end
end

--- 广播事件给队伍成员
local function BroadcastToTeam(teamId, eventName, eventData, excludeKey)
    local team = teams_[teamId]
    if not team then return end
    for _, key in ipairs(team.members) do
        if key ~= excludeKey and connections_[key] then
            connections_[key]:SendRemoteEvent(eventName, true, eventData)
        end
    end
end

--- 广播事件给房间成员
local function BroadcastToRoom(roomId, eventName, eventData, excludeKey)
    local room = rooms_[roomId]
    if not room then return end
    for _, key in ipairs(room.members) do
        if key ~= excludeKey and connections_[key] then
            connections_[key]:SendRemoteEvent(eventName, true, eventData)
        end
    end
end

--- 单发事件给指定连接
local function SendToConnection(conn, eventName, eventData)
    if conn then
        conn:SendRemoteEvent(eventName, true, eventData)
    end
end

--- 单发事件给指定 connKey
local function SendToConnKey(connKey, eventName, eventData)
    local conn = connections_[connKey]
    if conn then
        conn:SendRemoteEvent(eventName, true, eventData)
    end
end

-- ============================================================================
-- 入口
-- ============================================================================

function Server.Start()
    SampleStart()
    serverStartTime_ = os.clock()

    print("[Server] =======================================")
    print("[Server] 问道仙境 服务端启动")
    print("[Server] Max players: " .. tostring(SERVER_MAX_PLAYERS or "?"))
    print("[Server] Registered players: " .. tostring(SERVER_REGISTERED_PLAYERS or "?"))
    print("[Server] serverCloud available: " .. tostring(serverCloud ~= nil))
    print("[Server] =======================================")

    -- 注册远程事件
    Shared.RegisterServerEvents()

    -- 心跳事件（框架底层自动处理，但这里注册以获取回调）
    SubscribeToEvent(EVENTS.HEARTBEAT, "HandleHeartbeat")

    -- 连接事件
    SubscribeToEvent("ClientConnected", "Server_HandleClientConnected")
    SubscribeToEvent("ClientIdentity", "Server_HandleClientIdentity")
    SubscribeToEvent("ClientDisconnected", "Server_HandleClientDisconnected")

    -- 业务事件
    SubscribeToEvent(EVENTS.CLIENT_READY, "Server_HandleClientReady")
    SubscribeToEvent(EVENTS.LOAD_REQUEST, "Server_HandleLoadRequest")
    SubscribeToEvent(EVENTS.SAVE_REQUEST, "Server_HandleSaveRequest")
    SubscribeToEvent(EVENTS.CHAT_SEND, "Server_HandleChatSend")
    SubscribeToEvent(EVENTS.CHAT_TYPING, "Server_HandleChatTyping")
    SubscribeToEvent(EVENTS.ZONE_ENTER, "Server_HandleZoneEnter")
    SubscribeToEvent(EVENTS.ZONE_LEAVE, "Server_HandleZoneLeave")
    SubscribeToEvent(EVENTS.ZONE_MOVE, "Server_HandleZoneMove")
    SubscribeToEvent(EVENTS.RANK_REQUEST, "Server_HandleRankRequest")
    SubscribeToEvent(EVENTS.RANK_SUBMIT, "Server_HandleRankSubmit")
    SubscribeToEvent(EVENTS.TEAM_ACTION, "Server_HandleTeamAction")
    SubscribeToEvent(EVENTS.BOSS_ATTACK, "Server_HandleBossAttack")
    SubscribeToEvent(EVENTS.ACTION_REQUEST, "Server_HandleActionRequest")
    SubscribeToEvent(EVENTS.FRIEND_REQUEST, "Server_HandleFriendRequest")
    SubscribeToEvent(EVENTS.FRIEND_DELETE, "Server_HandleFriendDelete")
    SubscribeToEvent(EVENTS.GUILD_ACTION, "Server_HandleGuildAction")
    SubscribeToEvent(EVENTS.TRADE_ACTION, "Server_HandleTradeAction")
    SubscribeToEvent(EVENTS.AUCTION_BID, "Server_HandleAuctionBid")

    -- 订阅 Update
    SubscribeToEvent("Update", "Server_HandleUpdate")

    print("[Server] Event handlers registered, waiting for clients...")

    -- ========================================================================
    -- persistent_world 模式：检查已有连接
    -- ========================================================================
    local existingClients = network:GetClientConnections()
    if existingClients and #existingClients > 0 then
        print("[Server] Found " .. #existingClients .. " already-connected client(s)")
        for _, conn in ipairs(existingClients) do
            local key = ConnKey(conn)
            connections_[key] = conn
            connectTimes_[key] = os.time()

            local identity = conn:GetIdentity()
            local userIdVar = identity and identity["user_id"]
            local userId = nil
            if userIdVar and not userIdVar:IsEmpty() then
                userId = userIdVar:GetInt64()
            end

            if userId and userId ~= 0 then
                userIds_[key] = userId
                onlinePlayers_[userId] = key
                print("[Server] Existing client: " .. key .. " userId=" .. tostring(userId))
                if serverCloud then
                    Server.LoadAndSendPlayerData(conn, key, userId)
                end
            end
        end
    end
end

function Server.Stop()
    print("[Server] 问道仙境 服务端关闭")

    -- 保存所有在线玩家存档
    local saveCount = 0
    for key, userId in pairs(userIds_) do
        if connections_[key] and serverCloud then
            print("[Server] Final save for userId=" .. tostring(userId))
            saveCount = saveCount + 1
        end
    end
    print("[Server] Final save attempted for " .. saveCount .. " players")
end

-- ============================================================================
-- Update 循环
-- ============================================================================

function Server_HandleUpdate(eventType, eventData)
    local dt = eventData["TimeStep"]:GetFloat()

    -- 1. 心跳超时检测
    Server.CheckHeartbeatTimeouts(dt)

    -- 2. 时间同步广播（每 60 秒）
    timeSyncTimer_ = timeSyncTimer_ + dt
    if timeSyncTimer_ >= TIME_SYNC_INTERVAL then
        timeSyncTimer_ = 0
        Server.BroadcastServerTime()
    end
end

-- ============================================================================
-- 心跳管理
-- ============================================================================

--- 处理客户端心跳
function HandleHeartbeat(eventType, eventData)
    local connection = eventData["Connection"]:GetPtr("Connection")
    local key = ConnKey(connection)

    -- 更新心跳时间
    lastHeartbeatAck_[key] = os.clock()
    heartbeatTimers_[key] = 0

    -- 回复心跳 ACK
    local ackData = VariantMap()
    ackData["ServerTime"] = Variant(os.clock())
    connection:SendRemoteEvent(EVENTS.HEARTBEAT_ACK, true, ackData)
end

--- 检查所有连接的心跳超时
function Server.CheckHeartbeatTimeouts(dt)
    local now = os.clock()
    local timeoutConnKeys = {}

    for key, timer in pairs(heartbeatTimers_) do
        heartbeatTimers_[key] = (timer or 0) + dt
        if heartbeatTimers_[key] > 30.0 then  -- 30 秒无心跳视为断线
            local elapsed = now - (lastHeartbeatAck_[key] or 0)
            if elapsed > 35.0 then  -- 给 5 秒余量
                table.insert(timeoutConnKeys, key)
            end
        end
    end

    for _, key in ipairs(timeoutConnKeys) do
        print("[Server] Heartbeat timeout for " .. key .. ", forcing disconnect")
        local conn = connections_[key]
        if conn then
            conn:Disconnect()
        end
        -- HandleClientDisconnected 会清理
    end
end

--- 初始化连接的心跳跟踪
local function InitHeartbeat(key)
    local now = os.clock()
    lastHeartbeatAck_[key] = now
    heartbeatTimers_[key] = 0
end

--- 清理连接的心跳跟踪
local function CleanupHeartbeat(key)
    lastHeartbeatAck_[key] = nil
    heartbeatTimers_[key] = nil
end

-- ============================================================================
-- 连接事件处理
-- ============================================================================

function Server_HandleClientConnected(eventType, eventData)
    local connection = eventData["Connection"]:GetPtr("Connection")
    local key = ConnKey(connection)
    connections_[key] = connection
    connectTimes_[key] = os.time()
    InitHeartbeat(key)

    print("[Server] Client connected: " .. key)
end

function Server_HandleClientIdentity(eventType, eventData)
    local connection = eventData["Connection"]:GetPtr("Connection")
    local key = ConnKey(connection)
    connections_[key] = connection

    local identity = connection:GetIdentity()
    local userIdVar = identity and identity["user_id"]
    local userId = nil
    if userIdVar and not userIdVar:IsEmpty() then
        userId = userIdVar:GetInt64()
    end

    if not userId or userId == 0 then
        print("[Server] ClientIdentity: " .. key .. " but userId is nil")
        return
    end

    -- 防止重复处理
    if userIds_[key] then
        print("[Server] ClientIdentity: " .. key .. " already has userId=" .. tostring(userIds_[key]))
        return
    end

    userIds_[key] = userId
    onlinePlayers_[userId] = key
    print("[Server] ClientIdentity: " .. key .. " userId=" .. tostring(userId))

    -- 自动加载存档
    if serverCloud then
        Server.LoadAndSendPlayerData(connection, key, userId)
    end
end

function Server_HandleClientReady(eventType, eventData)
    local connection = eventData["Connection"]:GetPtr("Connection")
    local key = ConnKey(connection)
    connections_[key] = connection

    if userIds_[key] then
        print("[Server] CLIENT_READY from " .. key .. " (userId=" .. tostring(userIds_[key]) .. ")")
        if serverCloud and not dataSent_[key] then
            Server.LoadAndSendPlayerData(connection, key, userIds_[key])
        end
        return
    end

    -- 尝试从 identity 获取
    local identity = connection:GetIdentity()
    local userIdVar = identity and identity["user_id"]
    local userId = nil
    if userIdVar and not userIdVar:IsEmpty() then
        userId = userIdVar:GetInt64()
    end

    if userId and userId ~= 0 then
        userIds_[key] = userId
        onlinePlayers_[userId] = key
        print("[Server] CLIENT_READY: " .. key .. " userId=" .. tostring(userId))
        if serverCloud then
            Server.LoadAndSendPlayerData(connection, key, userId)
        end
    else
        print("[Server] CLIENT_READY: " .. key .. " but no userId available!")
    end
end

function Server_HandleClientDisconnected(eventType, eventData)
    local connection = eventData["Connection"]:GetPtr("Connection")
    local key = ConnKey(connection)
    local uid = userIds_[key]

    -- 离开区域
    local zoneId = userZones_[key]
    if zoneId and zones_[zoneId] then
        for i, k in ipairs(zones_[zoneId]) do
            if k == key then table.remove(zones_[zoneId], i) break end
        end
        BroadcastZonePlayerList(zoneId)
    end

    -- 离开队伍
    local teamId = playerTeam_[key]
    if teamId then
        RemoveFromTeam(key, teamId)
    end

    -- 离开房间
    local roomId = playerRoom_[key]
    if roomId then
        RemoveFromRoom(key, roomId)
    end

    -- 反作弊清理
    AntiCheat.OnPlayerDisconnect(key)

    -- 清理序列化缓存
    ServerActions.ClearShardCache(key)

    -- 清理在线列表
    if uid then
        onlinePlayers_[uid] = nil
    end

    -- 清理心跳
    CleanupHeartbeat(key)

    -- 清理连接记录
    print("[Server] Client disconnected: " .. key .. " (userId=" .. tostring(uid) .. ")")
    connections_[key] = nil
    userIds_[key] = nil
    userNames_[key] = nil
    userZones_[key] = nil
    dataSent_[key] = nil
    connectTimes_[key] = nil
end

-- ============================================================================
-- 云存档
-- ============================================================================

--- 从 serverCloud 加载玩家数据并发送给客户端
function Server.LoadAndSendPlayerData(connection, connKey, userId)
    if dataSent_[connKey] then
        print("[Server] LoadAndSendPlayerData: already sent to " .. connKey)
        return
    end
    dataSent_[connKey] = true

    print("[Server] Loading player data for userId=" .. tostring(userId))

    local batch = serverCloud:BatchGet(userId)
    for _, key in ipairs(Shared.CLOUD_KEYS) do
        batch:Key(key)
    end

    batch:Fetch({
        ok = function(scores, iscores)
            local hasData = false
            local resultData = VariantMap()

            for _, key in ipairs(Shared.CLOUD_KEYS) do
                local val = scores[key]
                if val and type(val) == "string" and #val > 2 then
                    resultData[key] = Variant(val)
                    hasData = true
                end
            end

            resultData["Success"] = Variant(true)
            resultData["HasData"] = Variant(hasData)

            -- 反作弊初始快照
            if hasData then
                local snapData = {}
                for _, k2 in ipairs(Shared.CLOUD_KEYS) do
                    local v2 = scores[k2]
                    if v2 and type(v2) == "string" and #v2 > 2 then
                        snapData[k2] = v2
                    end
                end
                AntiCheat.InitSnapshotFromLoad(connKey, snapData)
            end

            if connections_[connKey] then
                connection:SendRemoteEvent(EVENTS.LOAD_RESULT, true, resultData)
                print("[Server] Sent player data, hasData=" .. tostring(hasData))
            end
        end,
        error = function(code, reason)
            print("[Server] Load failed: " .. tostring(reason))
            if connections_[connKey] then
                local errData = VariantMap()
                errData["Success"] = Variant(false)
                errData["HasData"] = Variant(false)
                errData["Error"] = Variant(tostring(reason))
                connection:SendRemoteEvent(EVENTS.LOAD_RESULT, true, errData)
            end
        end,
    })
end

--- 处理客户端主动请求加载（客户端丢失数据后请求重新推送）
function Server_HandleLoadRequest(eventType, eventData)
    local connection = eventData["Connection"]:GetPtr("Connection")
    local key = ConnKey(connection)
    local userId = userIds_[key]

    if not userId then
        print("[Server] LoadRequest from unknown client: " .. key)
        return
    end

    print("[Server] LoadRequest from userId=" .. tostring(userId))
    dataSent_[key] = false  -- 重置推送标记，允许重新推送
    Server.LoadAndSendPlayerData(connection, key, userId)
end

--- 处理客户端存档请求
function Server_HandleSaveRequest(eventType, eventData)
    local connection = eventData["Connection"]:GetPtr("Connection")
    local key = ConnKey(connection)
    local userId = userIds_[key]

    if not userId then
        print("[Server] SaveRequest from unknown client: " .. key)
        return
    end

    if not serverCloud then
        print("[Server] serverCloud not available!")
        return
    end

    -- 【反作弊】限流
    local allowed, rateLimitReason = AntiCheat.CheckRateLimit(key, "save")
    if not allowed then
        print("[Server] SaveRequest RATE LIMITED: " .. key)
        SendToConnKey(key, EVENTS.RATE_LIMITED, Shared.MakeEventData({
            Action = "save", Reason = tostring(rateLimitReason)
        }))
        return
    end

    print("[Server] SaveRequest from userId=" .. tostring(userId))

    -- 提取云端数据
    local cloudData = {}
    local hasAny = false
    for _, cloudKey in ipairs(Shared.CLOUD_KEYS) do
        local val = Shared.GetStringSafe(eventData, cloudKey, "")
        if val and #val > 2 then
            cloudData[cloudKey] = val
            hasAny = true
        end
    end

    if not hasAny then
        print("[Server] SaveRequest: no data")
        return
    end

    -- 【反作弊】diff 校验
    local newMerged = {}
    for _, cloudKey in ipairs(Shared.CLOUD_KEYS) do
        local jsonStr = cloudData[cloudKey]
        if jsonStr then
            local ok, data = pcall(cjson.decode, jsonStr)
            if ok and data then
                for k, v in pairs(data) do
                    newMerged[k] = v
                end
            end
        end
    end

    local oldSnapshot = AntiCheat.GetSnapshot(key)
    local valid, violations = Validation.ValidateSaveDiff(oldSnapshot, newMerged)

    if not valid and violations then
        local logMsg = Validation.FormatViolationLog(userId, violations)
        print(logMsg)

        SendToConnKey(key, EVENTS.SAVE_REJECTED, Shared.MakeEventData({
            Reason = "save validation failed",
            ViolationCount = #violations,
            FirstViolation = violations[1] and (violations[1].field .. ": " .. violations[1].reason) or "",
        }))

        -- 推送纠正
        if oldSnapshot then
            SendToConnKey(key, EVENTS.SAVE_CORRECTED, Shared.MakeEventData({
                Reason = "server rollback", Action = "reload"
            }))
        end
        return
    end

    -- 【反作弊】服务端重算战力
    local serverCombatPower, serverLevel = Validation.RecalcCombatPower(newMerged)

    -- 【反作弊】生成签名
    local signature = AntiCheat.SignSaveData(cloudData)

    -- 写入 serverCloud
    local batch = serverCloud:BatchSet(userId)
    for cloudKey, jsonStr in pairs(cloudData) do
        batch:Set(cloudKey, jsonStr)
    end
    if serverCombatPower > 0 then batch:SetInt("combat_power", serverCombatPower) end
    if serverLevel > 0 then batch:SetInt("player_level", serverLevel) end
    batch:Set("wd_save_signature", signature)
    batch:Save("player save (validated)", {
        ok = function()
            print("[Server] Save OK for userId=" .. tostring(userId)
                .. " combat_power=" .. serverCombatPower)
            AntiCheat.SaveSnapshot(key, cloudData)

            SendToConnKey(key, EVENTS.SAVE_RESULT, Shared.MakeEventData({
                Success = true,
                SaveSignature = signature,
                ServerCombatPower = serverCombatPower,
            }))
        end,
        error = function(code, reason)
            print("[Server] Save failed: " .. tostring(reason))
            SendToConnKey(key, EVENTS.SAVE_RESULT, Shared.MakeEventData({
                Success = false, Error = tostring(reason)
            }))
        end,
    })
end

-- ============================================================================
-- Action 请求分发
-- ============================================================================

function Server_HandleActionRequest(eventType, eventData)
    local connection = eventData["Connection"]:GetPtr("Connection")
    local key = ConnKey(connection)
    local userId = userIds_[key]

    if not userId then
        print("[Server] ActionRequest from unknown client: " .. key)
        return
    end

    local reqId  = Shared.GetIntSafe(eventData, "ReqId", 0)
    local action = Shared.GetStringSafe(eventData, "Action", "")
    local params = Shared.GetStringSafe(eventData, "Params", "{}")

    ServerActions.HandleAction(key, connection, userId, action, params,
        function(success, message, delta)
            if not connections_[key] then return end
            local result = Shared.MakeEventData({
                ReqId   = reqId,
                Success = success,
                Message = message or "",
                Action  = action,
            })
            if delta then
                local ok, jsonStr = Shared.JsonEncode(delta)
                if ok then result["Delta"] = Variant(jsonStr) end
            end
            connection:SendRemoteEvent(EVENTS.ACTION_RESULT, true, result)
        end
    )
end

-- ============================================================================
-- 聊天
-- ============================================================================

function Server_HandleChatSend(eventType, eventData)
    local connection = eventData["Connection"]:GetPtr("Connection")
    local key = ConnKey(connection)

    -- 限流
    local allowed, reason = AntiCheat.CheckRateLimit(key, "chat")
    if not allowed then
        SendToConnKey(key, EVENTS.RATE_LIMITED, Shared.MakeEventData({
            Action = "chat", Reason = tostring(reason)
        }))
        return
    end

    local channel  = Shared.GetStringSafe(eventData, "Channel", "world")
    local message  = Shared.GetStringSafe(eventData, "Message", "")
    local senderName = userNames_[key] or "???"

    local chatData = Shared.MakeEventData({
        Channel    = channel,
        Message    = message,
        SenderName = senderName,
        SenderId   = userIds_[key] or 0,
        Timestamp  = os.time(),
    })

    if channel == Shared.CHAT_CHANNEL.WORLD then
        BroadcastToAll(EVENTS.CHAT_RECEIVE, chatData)
    elseif channel == Shared.CHAT_CHANNEL.PRIVATE then
        local targetId = Shared.GetIntSafe(eventData, "TargetId", 0)
        local targetConn = FindConnectionByUserId(targetId)
        if targetConn then
            targetConn:SendRemoteEvent(EVENTS.CHAT_RECEIVE, true, chatData)
        end
        connection:SendRemoteEvent(EVENTS.CHAT_RECEIVE, true, chatData)
    elseif channel == Shared.CHAT_CHANNEL.ZONE then
        local zoneId = userZones_[key]
        if zoneId then
            BroadcastToZone(zoneId, EVENTS.CHAT_RECEIVE, chatData, nil)
        end
    elseif channel == Shared.CHAT_CHANNEL.GUILD then
        -- TODO: 帮派聊天，P6 实现
        print("[Server] Guild chat not yet implemented")
    elseif channel == Shared.CHAT_CHANNEL.TEAM then
        local teamId = playerTeam_[key]
        if teamId then
            BroadcastToTeam(teamId, EVENTS.CHAT_RECEIVE, chatData, nil)
        end
    end
end

--- 对方正在输入…
function Server_HandleChatTyping(eventType, eventData)
    local connection = eventData["Connection"]:GetPtr("Connection")
    local key = ConnKey(connection)
    local targetId = Shared.GetIntSafe(eventData, "TargetId", 0)
    local targetConn = FindConnectionByUserId(targetId)
    if targetConn then
        targetConn:SendRemoteEvent(EVENTS.CHAT_TYPING, true, Shared.MakeEventData({
            SenderName = userNames_[key] or "???",
        }))
    end
end

-- ============================================================================
-- 区域同步
-- ============================================================================

function Server_HandleZoneEnter(eventType, eventData)
    local connection = eventData["Connection"]:GetPtr("Connection")
    local key = ConnKey(connection)
    local zoneId = Shared.GetStringSafe(eventData, "ZoneId", "")

    if not zoneId or #zoneId == 0 then return end

    -- 离开旧区域
    local oldZone = userZones_[key]
    if oldZone and zones_[oldZone] then
        for i, k in ipairs(zones_[oldZone]) do
            if k == key then table.remove(zones_[oldZone], i) break end
        end
        BroadcastZonePlayerList(oldZone)
    end

    -- 加入新区域
    userZones_[key] = zoneId
    if not zones_[zoneId] then zones_[zoneId] = {} end
    table.insert(zones_[zoneId], key)

    local name = Shared.GetStringSafe(eventData, "PlayerName", "")
    if name and #name > 0 then userNames_[key] = name end

    print("[Server] " .. (userNames_[key] or key) .. " entered zone: " .. zoneId)
    BroadcastZonePlayerList(zoneId)
end

function Server_HandleZoneLeave(eventType, eventData)
    local connection = eventData["Connection"]:GetPtr("Connection")
    local key = ConnKey(connection)
    local zoneId = userZones_[key]
    if not zoneId then return end

    if zones_[zoneId] then
        for i, k in ipairs(zones_[zoneId]) do
            if k == key then table.remove(zones_[zoneId], i) break end
        end
        BroadcastZonePlayerList(zoneId)
    end
    userZones_[key] = nil
end

--- 坐标同步（区域移动）
function Server_HandleZoneMove(eventType, eventData)
    local connection = eventData["Connection"]:GetPtr("Connection")
    local key = ConnKey(connection)
    local zoneId = userZones_[key]
    if not zoneId then return end

    local x = Shared.GetIntSafe(eventData, "X", 0)
    local y = Shared.GetIntSafe(eventData, "Y", 0)
    local mapId = Shared.GetStringSafe(eventData, "MapId", "")

    -- 广播给同区域其他玩家
    local moveData = Shared.MakeEventData({
        ZoneId   = zoneId,
        UserId   = userIds_[key] or 0,
        PlayerName = userNames_[key] or "???",
        X = x, Y = y, MapId = mapId,
    })
    BroadcastToZone(zoneId, EVENTS.ZONE_MOVE, moveData, key)
end

--- 广播区域玩家列表
function BroadcastZonePlayerList(zoneId)
    local members = zones_[zoneId]
    if not members then return end

    local playerList = {}
    for _, k in ipairs(members) do
        table.insert(playerList, {
            userId = userIds_[k] or 0,
            name   = userNames_[k] or "???",
        })
    end
    local jsonStr = cjson.encode(playerList)

    local data = VariantMap()
    data["ZoneId"]  = Variant(zoneId)
    data["Players"] = Variant(jsonStr)
    BroadcastToZone(zoneId, EVENTS.ZONE_PLAYERS, data, nil)
end

-- ============================================================================
-- 排行榜
-- ============================================================================

function Server_HandleRankRequest(eventType, eventData)
    local connection = eventData["Connection"]:GetPtr("Connection")
    local key = ConnKey(connection)
    local rankType = Shared.GetStringSafe(eventData, "RankType", "combat_power")
    local start    = Shared.GetIntSafe(eventData, "Start", 0)
    local count    = Shared.GetIntSafe(eventData, "Count", 50)

    if not serverCloud then return end

    serverCloud:GetRankList(rankType, start, count, {
        ok = function(list)
            local jsonStr = cjson.encode(list)
            connection:SendRemoteEvent(EVENTS.RANK_RESULT, true,
                Shared.MakeEventData({ RankType = rankType, Data = jsonStr }))
        end,
        error = function(code, reason)
            print("[Server] Rank query failed: " .. tostring(reason))
        end,
    })
end

function Server_HandleRankSubmit(eventType, eventData)
    local connection = eventData["Connection"]:GetPtr("Connection")
    local key = ConnKey(connection)
    local userId = userIds_[key]
    if not userId then return end

    local allowed, reason = AntiCheat.CheckRateLimit(key, "rank")
    if not allowed then
        print("[Server] RankSubmit RATE LIMITED: " .. key)
        return
    end

    local playerName = Shared.GetStringSafe(eventData, "PlayerName", "")
    if playerName and #playerName > 0 then
        userNames_[key] = playerName
    end

    -- 服务端重算战力
    local snapshot = AntiCheat.GetSnapshot(key)
    if not snapshot then return end
    local serverCombatPower, serverLevel = Validation.RecalcCombatPower(snapshot)

    if serverCloud then
        serverCloud:BatchSet(userId)
            :SetInt("combat_power", serverCombatPower)
            :SetInt("player_level", serverLevel)
            :Set("player_name", playerName or "???")
            :Save("rank update (server-verified)")
        print("[Server] RankSubmit: userId=" .. tostring(userId)
            .. " combat_power=" .. serverCombatPower .. " level=" .. serverLevel)
    end
end

-- ============================================================================
-- 组队系统
-- ============================================================================

function Server_HandleTeamAction(eventType, eventData)
    local connection = eventData["Connection"]:GetPtr("Connection")
    local key = ConnKey(connection)
    local action = Shared.GetStringSafe(eventData, "Action", "")

    if action == Shared.TEAM_ACTION.CREATE then
        if playerTeam_[key] then
            SendToConnKey(key, EVENTS.TEAM_UPDATE, Shared.MakeEventData({
                Error = "already in team"
            }))
            return
        end
        local teamId = nextTeamId_
        nextTeamId_ = nextTeamId_ + 1
        teams_[teamId] = { leader = key, members = { key } }
        playerTeam_[key] = teamId
        SendTeamUpdate(teamId)

    elseif action == Shared.TEAM_ACTION.INVITE then
        local targetId = Shared.GetIntSafe(eventData, "TargetId", 0)
        local targetConn = FindConnectionByUserId(targetId)
        if targetConn then
            targetConn:SendRemoteEvent(EVENTS.TEAM_INVITE, true, Shared.MakeEventData({
                TeamId = playerTeam_[key] or 0,
                InviterName = userNames_[key] or "???",
            }))
        end

    elseif action == Shared.TEAM_ACTION.JOIN then
        local teamId = Shared.GetIntSafe(eventData, "TeamId", 0)
        local team = teams_[teamId]
        if playerTeam_[key] then
            SendToConnKey(key, EVENTS.TEAM_UPDATE, Shared.MakeEventData({
                Error = "already in team"
            }))
            return
        end
        if not team then
            SendToConnKey(key, EVENTS.TEAM_UPDATE, Shared.MakeEventData({
                Error = "team not found"
            }))
            return
        end
        if #team.members >= 5 then
            SendToConnKey(key, EVENTS.TEAM_UPDATE, Shared.MakeEventData({
                Error = "team full"
            }))
            return
        end
        table.insert(team.members, key)
        playerTeam_[key] = teamId
        SendTeamUpdate(teamId)

    elseif action == Shared.TEAM_ACTION.LEAVE then
        local teamId = playerTeam_[key]
        if teamId then RemoveFromTeam(key, teamId) end

    elseif action == Shared.TEAM_ACTION.KICK then
        local targetId = Shared.GetIntSafe(eventData, "TargetId", 0)
        local teamId = playerTeam_[key]
        local team = teamId and teams_[teamId]
        if not team or team.leader ~= key then return end  -- 只有队长可以踢
        -- 查找被踢者 connKey
        for _, mk in ipairs(team.members) do
            if userIds_[mk] == targetId then
                playerTeam_[mk] = nil
                for i, k in ipairs(team.members) do
                    if k == mk then table.remove(team.members, i) break end
                end
                -- 通知被踢者
                SendToConnKey(mk, EVENTS.TEAM_KICK, Shared.MakeEventData({
                    KickedBy = userNames_[key] or "???",
                }))
                SendTeamUpdate(teamId)
                break
            end
        end

    elseif action == Shared.TEAM_ACTION.DISBAND then
        local teamId = playerTeam_[key]
        local team = teamId and teams_[teamId]
        if not team or team.leader ~= key then return end
        -- 通知所有成员并解散
        for _, mk in ipairs(team.members) do
            playerTeam_[mk] = nil
            SendToConnKey(mk, EVENTS.TEAM_DISBAND, Shared.MakeEventData({
                DisbandedBy = userNames_[key] or "???",
            }))
        end
        teams_[teamId] = nil
    end
end

function RemoveFromTeam(connKey, teamId)
    local team = teams_[teamId]
    if not team then return end

    for i, k in ipairs(team.members) do
        if k == connKey then
            table.remove(team.members, i)
            break
        end
    end
    playerTeam_[connKey] = nil

    if #team.members == 0 then
        teams_[teamId] = nil
    else
        if team.leader == connKey then
            team.leader = team.members[1]
        end
        SendTeamUpdate(teamId)
    end
end

function SendTeamUpdate(teamId)
    local team = teams_[teamId]
    if not team then return end

    local memberList = {}
    for _, k in ipairs(team.members) do
        table.insert(memberList, {
            userId = userIds_[k] or 0,
            name   = userNames_[k] or "???",
            isLeader = (k == team.leader),
        })
    end
    local jsonStr = cjson.encode(memberList)

    local data = Shared.MakeEventData({ TeamId = teamId, Members = jsonStr })
    for _, k in ipairs(team.members) do
        if connections_[k] then
            connections_[k]:SendRemoteEvent(EVENTS.TEAM_UPDATE, true, data)
        end
    end
end

-- ============================================================================
-- 房间管理（副本/战场等独立房间）
-- ============================================================================

--- 创建房间
---@param roomType string "dungeon"/"arena"/"instance"
---@param ownerKey string
---@param maxMembers number
---@param initialData table|nil
---@return number roomId
function Server.CreateRoom(roomType, ownerKey, maxMembers, initialData)
    local roomId = nextRoomId_
    nextRoomId_ = nextRoomId_ + 1

    rooms_[roomId] = {
        type = roomType,
        owner = ownerKey,
        maxMembers = maxMembers or 8,
        members = { ownerKey },
        state = "waiting",  -- waiting / active / finished
        data = initialData or {},
    }
    playerRoom_[ownerKey] = roomId
    print("[Server] Room created: roomId=" .. roomId .. " type=" .. roomType .. " owner=" .. ownerKey)
    return roomId
end

--- 加入房间
---@param connKey string
---@param roomId number
---@return boolean
function Server.JoinRoom(connKey, roomId)
    local room = rooms_[roomId]
    if not room then return false end
    if #room.members >= room.maxMembers then return false end
    if playerRoom_[connKey] then return false end

    table.insert(room.members, connKey)
    playerRoom_[connKey] = roomId
    Server.BroadcastRoomUpdate(roomId)
    return true
end

--- 离开房间
---@param connKey string
---@param roomId number
function RemoveFromRoom(connKey, roomId)
    local room = rooms_[roomId]
    if not room then return end

    for i, k in ipairs(room.members) do
        if k == connKey then
            table.remove(room.members, i)
            break
        end
    end
    playerRoom_[connKey] = nil

    if #room.members == 0 then
        rooms_[roomId] = nil
        print("[Server] Room destroyed: roomId=" .. roomId)
    else
        if room.owner == connKey then
            room.owner = room.members[1]
        end
        Server.BroadcastRoomUpdate(roomId)
    end
end

--- 广播房间更新给所有成员
---@param roomId number
function Server.BroadcastRoomUpdate(roomId)
    local room = rooms_[roomId]
    if not room then return end

    local memberList = {}
    for _, k in ipairs(room.members) do
        table.insert(memberList, {
            userId = userIds_[k] or 0,
            name   = userNames_[k] or "???",
            isOwner = (k == room.owner),
        })
    end
    local jsonStr = cjson.encode(memberList)

    local data = Shared.MakeEventData({
        RoomId = roomId, RoomType = room.type,
        State = room.state, Members = jsonStr,
    })
    for _, k in ipairs(room.members) do
        if connections_[k] then
            connections_[k]:SendRemoteEvent(EVENTS.TRADE_UPDATE, true, data)
        end
    end
end

-- ============================================================================
-- 好友系统（占位 → P3 完善）
-- ============================================================================

function Server_HandleFriendRequest(eventType, eventData)
    -- TODO P3: 好友添加/同意/拒绝
    print("[Server] Friend request received (TODO P3)")
end

function Server_HandleFriendDelete(eventType, eventData)
    -- TODO P3: 好友删除
    print("[Server] Friend delete received (TODO P3)")
end

-- ============================================================================
-- 帮派系统（占位 → P4 完善）
-- ============================================================================

function Server_HandleGuildAction(eventType, eventData)
    -- TODO P4: 帮派创建/加入/科技/捐献
    print("[Server] Guild action received (TODO P4)")
end

-- ============================================================================
-- 交易系统（占位 → P5 完善）
-- ============================================================================

function Server_HandleTradeAction(eventType, eventData)
    -- TODO P5: 玩家间交易
    print("[Server] Trade action received (TODO P5)")
end

-- ============================================================================
-- 拍卖系统（占位 → P5 完善）
-- ============================================================================

function Server_HandleAuctionBid(eventType, eventData)
    -- TODO P5: 拍卖出价
    print("[Server] Auction bid received (TODO P5)")
end

-- ============================================================================
-- 世界 BOSS（占位 → P6 完善）
-- ============================================================================

function Server_HandleBossAttack(eventType, eventData)
    local connection = eventData["Connection"]:GetPtr("Connection")
    local key = ConnKey(connection)

    local allowed, reason = AntiCheat.CheckRateLimit(key, "boss")
    if not allowed then
        print("[Server] BossAttack RATE LIMITED: " .. key)
        return
    end

    print("[Server] Boss attack received (TODO P6)")
end

-- ============================================================================
-- 服务端时间广播
-- ============================================================================

--- 广播服务端权威时间给所有在线玩家
function Server.BroadcastServerTime()
    local timeData = Shared.MakeEventData({
        ServerDate = os.date("%Y%m%d") or "",
        ServerTime = os.time(),
    })
    BroadcastToAll(EVENTS.SERVER_TIME, timeData)
end

--- 获取服务端在线统计
---@return number 在线玩家数
function Server.GetOnlineCount()
    local count = 0
    for _ in pairs(connections_) do count = count + 1 end
    return count
end

--- 获取服务端运行时间（秒）
---@return number
function Server.GetUptime()
    return os.clock() - serverStartTime_
end

-- ============================================================================
-- 维护/管理 API
-- ============================================================================

--- 踢出玩家（管理 API）
---@param userId number
---@param reason string
function Server.KickPlayer(userId, reason)
    local connKey = onlinePlayers_[userId]
    if connKey and connections_[connKey] then
        SendToConnKey(connKey, EVENTS.RATE_LIMITED, Shared.MakeEventData({
            Action = "kick", Reason = reason or "被管理员踢出",
        }))
        connections_[connKey]:Disconnect()
    end
end

--- 发送全服公告
---@param message string
function Server.SendAnnouncement(message)
    local annData = Shared.MakeEventData({ Message = message })
    BroadcastToAll(EVENTS.SERVER_ANNOUNCEMENT, annData)
    print("[Server] 📢 Announcement: " .. message)
end

return Server

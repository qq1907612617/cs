-- ============================================================================
-- Client.lua - 客户端联网入口
-- 问道仙境 — 完整断线重连 + 心跳 + 事件分发
--
-- 职责：
--   1. WebSocket 连接管理 + 指数退避重连
--   2. 心跳保活（检测静默断线）
--   3. 消息收发/序列化
--   4. 云存档中转 + 反作弊事件
--   5. 状态管理（连接状态/加载状态）
-- ============================================================================

local Client = {}
local Shared = require("network.Shared")
local Settings = require("network.Settings")
local ActionClient = require("network.ActionClient")

require "LuaScripts/Utilities/Sample"

local UI = require("urhox-libs/UI")

-- 加载核心模块
require "Core.GameState"
require "Core.PlayerData"
local Save = require "Core.SaveSystem"
local AudioManager = require "Systems.AudioManager"

local EVENTS = Shared.EVENTS

-- ============================================================================
-- 连接状态枚举
-- ============================================================================
local CONN_STATE = {
    DISCONNECTED = 0,       -- 未连接
    CONNECTING   = 1,       -- 正在连接
    CONNECTED    = 2,       -- 已连接
    RECONNECTING = 3,       -- 正在重连
}

-- ============================================================================
-- 客户端状态
-- ============================================================================
local serverConnection_     = nil       -- 服务端连接
local isDataLoaded_          = false    -- 云端数据是否已加载
local clientReadySent_      = false    -- CLIENT_READY 是否已发送
local clientReadyDelay_     = -1       -- 延迟发送计时器
local connState_            = CONN_STATE.DISCONNECTED

-- 断线重连
local reconnectAttempts_    = 0         -- 当前重连尝试次数
local reconnectTimer_       = 0         -- 重连间隔计时器
local reconnectInterval_    = Settings.RECONNECT_BASE_INTERVAL  -- 当前退避间隔
local reconnectPending_     = false     -- 是否计划了重连

-- 心跳
local heartbeatTimer_      = 0         -- 心跳发送计时器
local heartbeatSeq_        = 0         -- 心跳序列号
local lastHeartbeatAck_    = 0         -- 上次收到心跳回复的时间
local heartbeatCheckTimer_ = 0         -- 心跳超时检测计时器

-- ============================================================================
-- 事件名称映射（回调索引）
-- ============================================================================
local eventHandlersMap_ = {
    [EVENTS.LOAD_RESULT]      = "HandleLoadResult",
    [EVENTS.SAVE_RESULT]      = "HandleSaveResult",
    [EVENTS.CHAT_RECEIVE]     = "HandleChatReceive",
    [EVENTS.ZONE_PLAYERS]     = "HandleZonePlayers",
    [EVENTS.RANK_RESULT]      = "HandleRankResult",
    [EVENTS.TEAM_UPDATE]      = "HandleTeamUpdate",
    [EVENTS.TEAM_INVITE]      = "HandleTeamInvite",
    [EVENTS.SAVE_REJECTED]    = "HandleSaveRejected",
    [EVENTS.SAVE_CORRECTED]   = "HandleSaveCorrected",
    [EVENTS.RATE_LIMITED]     = "HandleRateLimited",
    [EVENTS.SERVER_TIME]      = "HandleServerTime",
    [EVENTS.SERVER_ANNOUNCEMENT] = "HandleServerAnnouncement",
}

-- ============================================================================
-- 入口
-- ============================================================================

function Client.Start()
    SampleStart()
    graphics.windowTitle = "问道仙境 [联网]"

    -- 初始化 UI 系统
    UI.Init({
        fonts = {
            { family = "sans", weights = {
                normal = "Fonts/ChillKai.ttf",
                bold   = "Fonts/ChillKai.ttf",
            } },
        },
        scale = UI.Scale.DEFAULT,
        theme = {
            colors = {
                surface      = {235, 222, 195, 255},
                surfaceHover = {225, 210, 180, 255},
                text          = {45, 30, 18, 255},
                textSecondary = {140, 120, 90, 255},
                border      = {170, 145, 100, 255},
                borderFocus = {195, 150, 55, 255},
            },
        },
    })

    -- 注册远程事件
    Shared.RegisterClientEvents()

    -- 订阅所有服务端事件
    for eventName, handlerName in pairs(eventHandlersMap_) do
        SubscribeToEvent(eventName, handlerName)
    end

    -- 订阅连接事件
    SubscribeToEvent("ServerConnected", "Client_HandleServerConnected")
    SubscribeToEvent("ServerDisconnected", "Client_HandleServerDisconnected")

    -- 初始化 ActionClient
    ActionClient.Init()

    -- 初始化状态机
    Client.InitGameStates()

    -- 订阅 Update
    SubscribeToEvent("Update", "Client_HandleUpdate")

    -- ========================================================================
    -- persistent_world 模式：连接已建立，直接获取
    -- ========================================================================
    local existingConn = network:GetServerConnection()
    if existingConn then
        serverConnection_ = existingConn
        connState_ = CONN_STATE.CONNECTED
        print("[Client] Already connected to server (persistent_world)")
        clientReadyDelay_ = 0.5  -- 等 0.5 秒发 CLIENT_READY
    else
        print("[Client] No server connection, waiting for ServerConnected event")
    end

    -- 启动联网存档加载
    -- 联网模式下 LoadCloud 会等待 LOAD_RESULT
    Save.Load(function(player, source)
        isDataLoaded_ = true
        print("[Client] Save loaded at startup, source=" .. source)
        if GameState.GetCurrent() == "LOGIN" then
            local LoginScene = require "UI.LoginScene"
            if LoginScene.OnCloudDataReady then
                LoginScene.OnCloudDataReady()
            end
        end
    end)

    -- 初始化音频
    AudioManager.Init(scene_)

    -- 显示连接等待界面
    GameState.ChangeState("LOGIN")

    print("[Client] 问道仙境 客户端启动 (联网模式)")
end

function Client.Stop()
    Client.StopReconnect()  -- 停止重连
    GameState.Cleanup()
    UI.Shutdown()
    serverConnection_ = nil
    isDataLoaded_ = false
    connState_ = CONN_STATE.DISCONNECTED
    print("[Client] 问道仙境 客户端关闭")
end

-- ============================================================================
-- 场景状态机初始化
-- ============================================================================

function Client.InitGameStates()
    GameState.Init()

    GameState.Register("LOGIN", require "UI.LoginScene")
    GameState.Register("CHAR_CREATE", require "UI.CharCreateScene")
    GameState.Register("MAIN_SCENE", require "UI.MainScene")
    GameState.Register("BATTLE", require "UI.BattleScene")
    GameState.Register("BAG", require "UI.BagScene")
    GameState.Register("CHAR_INFO", require "UI.CharInfoScene")
    GameState.Register("PET", require "UI.PetScene")
    GameState.Register("SKILL", require "UI.SkillScene")
    GameState.Register("QUEST", require "UI.QuestScene")
    GameState.Register("SHOP", require "UI.ShopScene")
    GameState.Register("SOCIAL", require "UI.SocialScene")
    GameState.Register("GUILD", require "UI.GuildScene")
    GameState.Register("ARENA", require "UI.ArenaScene")
    GameState.Register("FORGE", require "UI.ForgeScene")
    GameState.Register("AUCTION", require "UI.AuctionScene")
    GameState.Register("ACHIEVEMENT", require "UI.AchievementScene")
    GameState.Register("WORLD_BOSS", require "UI.WorldBossScene")
    GameState.Register("PET_TRANSMUTE", require "UI.PetTransmuteScene")
    GameState.Register("PET_ENLIGHTEN", require "UI.PetEnlightenScene")
    GameState.Register("PET_EVOLVE", require "UI.PetEvolveScene")
    GameState.Register("PET_ENHANCE", require "UI.PetEnhanceScene")
    GameState.Register("STAT_POINT", require "UI.StatPointScene")
    GameState.Register("DAO_XING", require "UI.DaoxingScene")
    GameState.Register("TIAN_XING", require "UI.TianXingScene")
    GameState.Register("ACTIVITY", require "UI.ActivityScene")
    GameState.Register("SKILL_LEARN", require "UI.SkillLearnScene")
    GameState.Register("PHASE", require "UI.PhaseScene")
    GameState.Register("ARTIFACT", require "UI.ArtifactScene")
    GameState.Register("JEWELRY", require "UI.JewelryScene")
    GameState.Register("WUSHENSHAN", require "UI.WuShenShanScene")
    GameState.Register("STORAGE", require "UI.StorageScene")
    GameState.Register("DUNGEON", require "UI.DungeonScene")
    GameState.Register("ASCEND", require "UI.AscendScene")
    GameState.Register("FAIRY_TASK", require "UI.FairyTaskScene")
    GameState.Register("FAIRY_WEAPON", require "UI.FairyWeaponScene")
    GameState.Register("ESCORT", require "UI.EscortScene")
    GameState.Register("HOUSE", require "UI.HouseScene")
    GameState.Register("MARRIAGE", require "UI.MarriageScene")
    GameState.Register("BABY", require "UI.BabyScene")
    GameState.Register("GUARDIAN", require "UI.GuardianScene")
    GameState.Register("NASCENT", require "UI.NascentScene")
    GameState.Register("LEADER", require "UI.LeaderScene")
    GameState.Register("ZHENG_DAO", require "UI.ZhengDaoScene")
    GameState.Register("HERO_ASSEMBLY", require "UI.HeroAssemblyScene")
    GameState.Register("MAP_GUARDIAN", require "UI.MapGuardianScene")
    GameState.Register("TEAM", require "UI.TeamScene")
    GameState.Register("RANKING", require "UI.RankingScene")
    GameState.Register("WU_DAO", require "UI.WuDaoScene")
    GameState.Register("SOUL", require "UI.SoulScene")
    GameState.Register("GEM", require "UI.GemScene")
    GameState.Register("GUIDE", require "UI.GuideScene")
    GameState.Register("MOUNT", require "UI.MountScene")
    GameState.Register("BROTHERHOOD", require "UI.BrotherhoodScene")
    GameState.Register("TRIBULATION", require "UI.TribulationScene")
    GameState.Register("SHENHUN", require "UI.ShenHunScene")

    print("[Client] Loaded " .. GameState.CountStates() .. " scenes")
end

-- ============================================================================
-- 连接事件处理器
-- ============================================================================

function Client_HandleServerConnected(eventType, eventData)
    local prevState = connState_
    serverConnection_ = network:GetServerConnection()
    connState_ = CONN_STATE.CONNECTED

    -- 重置重连状态
    reconnectAttempts_ = 0
    reconnectInterval_ = Settings.RECONNECT_BASE_INTERVAL
    reconnectPending_ = false
    reconnectTimer_ = 0

    -- 重置心跳
    heartbeatTimer_ = 0
    heartbeatSeq_ = 0
    lastHeartbeatAck_ = os.clock()
    heartbeatCheckTimer_ = 0

    if prevState == CONN_STATE.RECONNECTING then
        print("[Client] ✅ Reconnected to server! (attempt " .. reconnectAttempts_ .. ")")
        -- 通知 ActionClient 连接恢复
        ActionClient.OnDisconnect()  -- 清理旧 pending

        -- 重新发送 CLIENT_READY 重新加载数据
        clientReadySent_ = false
        Client.SendClientReady()

        -- 如果数据已加载，刷新 UI
        if isDataLoaded_ then
            local MainScene = require "UI.MainScene"
            if MainScene and MainScene.RefreshUI then
                MainScene.RefreshUI()
            end
        end

        -- Toast 通知
        local UI = require("urhox-libs/UI")
        if UI.Toast then
            UI.Toast("已重新连接服务器", { duration = 2000 })
        end
    else
        print("[Client] ✅ Connected to server!")
        Client.SendClientReady()
    end
end

function Client_HandleServerDisconnected(eventType, eventData)
    local wasConnected = (connState_ == CONN_STATE.CONNECTED)
    serverConnection_ = nil
    isDataLoaded_ = false
    clientReadySent_ = false
    connState_ = CONN_STATE.DISCONNECTED

    print("[Client] ❌ Disconnected from server!")

    -- 通知 ActionClient
    ActionClient.OnDisconnect()

    -- 如果之前是连接状态，启动重连
    if wasConnected then
        Client.StartReconnect()
    end
end

-- ============================================================================
-- 断线重连（指数退避 + 抖动）
-- ============================================================================

--- 启动断线重连
function Client.StartReconnect()
    if reconnectPending_ then return end  -- 已在重连中

    if Settings.RECONNECT_MAX_ATTEMPTS > 0
        and reconnectAttempts_ >= Settings.RECONNECT_MAX_ATTEMPTS then
        print("[Client] Max reconnect attempts (" .. Settings.RECONNECT_MAX_ATTEMPTS .. ") reached, giving up")
        connState_ = CONN_STATE.DISCONNECTED
        return
    end

    reconnectPending_ = true
    connState_ = CONN_STATE.RECONNECTING
    reconnectTimer_ = 0

    -- 计算退避间隔
    local interval = reconnectInterval_

    -- 如果已超过最大间隔，用最大间隔
    if interval > Settings.RECONNECT_MAX_INTERVAL then
        interval = Settings.RECONNECT_MAX_INTERVAL
    end

    -- 加入抖动 (±jitter%)
    local jitter = interval * Settings.RECONNECT_JITTER
    local randomized = interval + (math.random() * 2 - 1) * jitter
    if randomized < 0.5 then randomized = 0.5 end  -- 最小间隔 0.5 秒

    reconnectInterval_ = interval
    reconnectTimer_ = randomized

    print("[Client] Will reconnect in " .. string.format("%.1f", randomized) .. "s (attempt " .. (reconnectAttempts_ + 1) .. ")")
end

--- 停止断线重连
function Client.StopReconnect()
    reconnectPending_ = false
    reconnectTimer_ = 0
end

--- 执行实际的重连（调用框架重连 API）
local function DoReconnect()
    reconnectAttempts_ = reconnectAttempts_ + 1
    reconnectPending_ = false
    connState_ = CONN_STATE.CONNECTING

    -- 指数退避
    reconnectInterval_ = reconnectInterval_ * Settings.RECONNECT_BACKOFF_MULTIPLIER

    -- 调用框架重连
    print("[Client] Reconnecting... (attempt " .. reconnectAttempts_ .. ")")
    if network and network.Reconnect then
        network:Reconnect()
    else
        -- fallback: 框架自动重连，我们只做状态跟踪
        print("[Client] No Reconnect API, relying on framework auto-reconnect")
    end
end

-- ============================================================================
-- 心跳管理
-- ============================================================================

--- 发送心跳
local function SendHeartbeat()
    if not serverConnection_ then return end
    local data = VariantMap()
    heartbeatSeq_ = heartbeatSeq_ + 1
    data["Seq"] = Variant(heartbeatSeq_)
    data["ClientTime"] = Variant(os.clock())
    serverConnection_:SendRemoteEvent(EVENTS.HEARTBEAT, true, data)
end

--- 检查心跳超时
local function CheckHeartbeatTimeout()
    local now = os.clock()
    local elapsed = now - lastHeartbeatAck_
    if elapsed > Settings.HEARTBEAT_TIMEOUT then
        print("[Client] Heartbeat timeout (" .. string.format("%.1f", elapsed) .. "s), connection lost")
        -- 标记断线（框架可能还没触发 ServerDisconnected 事件）
        if connState_ == CONN_STATE.CONNECTED then
            connState_ = CONN_STATE.DISCONNECTED
            serverConnection_ = nil
            isDataLoaded_ = false
            clientReadySent_ = false

            ActionClient.OnDisconnect()
            Client.StartReconnect()
        end
    end
end

-- ============================================================================
-- 云存档事件（服务端中转）
-- ============================================================================

--- 服务端推送加载结果
function HandleLoadResult(eventType, eventData)
    local success = Shared.GetBoolSafe(eventData, "Success", false)
    local hasData = Shared.GetBoolSafe(eventData, "HasData", false)

    print("[Client] LOAD_RESULT: success=" .. tostring(success) .. " hasData=" .. tostring(hasData))

    local cloudValues = nil
    if success and hasData then
        cloudValues = {}
        for _, key in ipairs(Shared.CLOUD_KEYS) do
            local val = Shared.GetStringSafe(eventData, key, "")
            if val and #val > 2 then
                cloudValues[key] = val
            end
        end
    end

    local errorMsg = nil
    if not success then
        errorMsg = Shared.GetStringSafe(eventData, "Error", "unknown error")
    end

    Save.OnServerLoadResult(success, cloudValues, errorMsg)

    if Save.IsLoaded() then
        isDataLoaded_ = true
        if GameState.GetCurrent() == "LOGIN" then
            local LoginScene = require "UI.LoginScene"
            if LoginScene.OnCloudDataReady then
                LoginScene.OnCloudDataReady()
            end
        end
    end
end

--- 服务端保存结果
function HandleSaveResult(eventType, eventData)
    local success = Shared.GetBoolSafe(eventData, "Success", false)
    local errorMsg = nil
    if not success then
        errorMsg = Shared.GetStringSafe(eventData, "Error", "unknown error")
    end
    local signature = Shared.GetStringSafe(eventData, "SaveSignature", "")
    print("[Client] SAVE_RESULT: success=" .. tostring(success))
    Save.OnServerSaveResult(success, errorMsg, signature)
end

-- ============================================================================
-- 反作弊事件
-- ============================================================================

function HandleSaveRejected(eventType, eventData)
    local reason = Shared.GetStringSafe(eventData, "Reason", "unknown")
    local violationCount = Shared.GetIntSafe(eventData, "ViolationCount", 0)
    local firstViolation = Shared.GetStringSafe(eventData, "FirstViolation", "")

    print("[Client] ⚠️ SAVE REJECTED: " .. reason .. " violations=" .. violationCount)

    local UI = require("urhox-libs/UI")
    if UI.Toast then
        UI.Toast("数据异常，存档被服务器拒绝", { duration = 3000 })
    end
end

function HandleSaveCorrected(eventType, eventData)
    local reason = Shared.GetStringSafe(eventData, "Reason", "unknown")
    local action = Shared.GetStringSafe(eventData, "Action", "")

    print("[Client] ⚠️ SAVE CORRECTED: " .. reason .. " action=" .. action)

    if action == "reload" then
        print("[Client] Server requested reload...")
        Save.Reset()
        isDataLoaded_ = false
        Save.Load(function(player, source)
            isDataLoaded_ = true
            print("[Client] Reload complete, source=" .. source)
            if GameState.GetCurrent() == "MAIN_SCENE" then
                local MainScene = require "UI.MainScene"
                if MainScene.RefreshUI then MainScene.RefreshUI() end
            end
        end)
        local UI = require("urhox-libs/UI")
        if UI.Toast then
            UI.Toast("数据已被服务器纠正，正在同步...", { duration = 3000 })
        end
    end
end

function HandleRateLimited(eventType, eventData)
    local action = Shared.GetStringSafe(eventData, "Action", "")
    local reason = Shared.GetStringSafe(eventData, "Reason", "")

    print("[Client] ⚠️ RATE LIMITED: action=" .. tostring(action))

    if action == "save" then return end  -- 保存限流静默处理

    local UI = require("urhox-libs/UI")
    if UI.Toast then
        local msg = "操作过于频繁，请稍后再试"
        if action == "chat" then msg = "发言过于频繁，请稍后再试" end
        UI.Toast.Show(msg, { variant = "warning", duration = 2 })
    end
end

function HandleServerTime(eventType, eventData)
    local serverDate = Shared.GetStringSafe(eventData, "ServerDate", "")
    local serverTimestamp = Shared.GetIntSafe(eventData, "ServerTime", 0)

    if serverDate and #serverDate > 0 then
        _G.SERVER_DATE = serverDate
        _G.SERVER_TIMESTAMP = serverTimestamp
    end
end

function HandleServerAnnouncement(eventType, eventData)
    local message = Shared.GetStringSafe(eventData, "Message", "")
    print("[Client] 📢 Server announcement: " .. message)
    local UI = require("urhox-libs/UI")
    if UI.Alert then
        UI.Alert(message, { title = "系统公告" })
    end
end

-- ============================================================================
-- 聊天/区域/排行/组队
-- ============================================================================

function HandleChatReceive(eventType, eventData)
    local channel    = Shared.GetStringSafe(eventData, "Channel", "")
    local message    = Shared.GetStringSafe(eventData, "Message", "")
    local senderName = Shared.GetStringSafe(eventData, "SenderName", "")

    local SocialManager = require "Systems.SocialManager"
    if SocialManager.OnChatMessage then
        SocialManager.OnChatMessage(channel, senderName, message)
    end
end

function HandleZonePlayers(eventType, eventData)
    local zoneId  = Shared.GetStringSafe(eventData, "ZoneId", "")
    local jsonStr = Shared.GetStringSafe(eventData, "Players", "[]")
    local ok, players = pcall(cjson.decode, jsonStr)
    if ok then
        print("[Client] Zone " .. zoneId .. " has " .. #players .. " players online")
    end
end

function HandleRankResult(eventType, eventData)
    local rankType = Shared.GetStringSafe(eventData, "RankType", "")
    local jsonStr  = Shared.GetStringSafe(eventData, "Data", "[]")

    local RankingManager = require "Systems.RankingManager"
    if RankingManager.OnRankData then
        RankingManager.OnRankData(rankType, jsonStr)
    end
end

function HandleTeamUpdate(eventType, eventData)
    local teamId  = Shared.GetIntSafe(eventData, "TeamId", 0)
    local jsonStr = Shared.GetStringSafe(eventData, "Members", "[]")

    local TeamManager = require "Systems.TeamManager"
    if TeamManager.OnTeamUpdate then
        TeamManager.OnTeamUpdate(teamId, jsonStr)
    end
end

function HandleTeamInvite(eventType, eventData)
    local teamId      = Shared.GetIntSafe(eventData, "TeamId", 0)
    local inviterName = Shared.GetStringSafe(eventData, "InviterName", "???")

    print("[Client] Team invite from " .. inviterName .. " (teamId=" .. teamId .. ")")
    local TeamManager = require "Systems.TeamManager"
    if TeamManager.OnTeamInvite then
        TeamManager.OnTeamInvite(teamId, inviterName)
    end
end

-- ============================================================================
-- 客户端公共 API
-- ============================================================================

--- 服务端时间同步
function Client.SyncServerTime()
    if not serverConnection_ then return end
    local data = VariantMap()
    serverConnection_:SendRemoteEvent(EVENTS.SERVER_TIME, true, data)
end

--- 发送聊天消息
function Client.SendChat(channel, message, targetId)
    if not serverConnection_ then return end
    local data = VariantMap()
    data["Channel"] = Variant(channel)
    data["Message"] = Variant(message)
    if targetId then
        data["TargetId"] = Variant(targetId)
    end
    serverConnection_:SendRemoteEvent(EVENTS.CHAT_SEND, true, data)
end

--- 请求保存
function Client.RequestSave()
    Save.MarkDirtyAndSync()
end

--- 进入区域
function Client.EnterZone(zoneId)
    if not serverConnection_ then return end
    local player = PlayerData.GetPlayer()
    local data = VariantMap()
    data["ZoneId"]     = Variant(zoneId)
    data["PlayerName"] = Variant(player and player.name or "???")
    serverConnection_:SendRemoteEvent(EVENTS.ZONE_ENTER, true, data)
end

--- 离开区域
function Client.LeaveZone()
    if not serverConnection_ then return end
    local data = VariantMap()
    serverConnection_:SendRemoteEvent(EVENTS.ZONE_LEAVE, true, data)
end

--- 请求排行榜
function Client.RequestRank(rankType, start, count)
    if not serverConnection_ then return end
    local data = VariantMap()
    data["RankType"] = Variant(rankType)
    data["Start"]    = Variant(start or 0)
    data["Count"]    = Variant(count or 50)
    serverConnection_:SendRemoteEvent(EVENTS.RANK_REQUEST, true, data)
end

--- 组队操作
function Client.TeamAction(action, params)
    if not serverConnection_ then return end
    local data = VariantMap()
    data["Action"] = Variant(action)
    if params then
        if params.targetId then data["TargetId"] = Variant(params.targetId) end
        if params.teamId   then data["TeamId"]   = Variant(params.teamId) end
    end
    serverConnection_:SendRemoteEvent(EVENTS.TEAM_ACTION, true, data)
end

--- 发送 CLIENT_READY 握手
function Client.SendClientReady()
    if clientReadySent_ then return end
    if not serverConnection_ then return end

    clientReadySent_ = true
    local data = VariantMap()
    serverConnection_:SendRemoteEvent(EVENTS.CLIENT_READY, true, data)
    print("[Client] Sent CLIENT_READY")
end

--- 发送本地坐标同步
function Client.SendPosition(x, y, mapId)
    if not serverConnection_ then return end
    local data = VariantMap()
    data["X"] = Variant(x or 0)
    data["Y"] = Variant(y or 0)
    data["MapId"] = Variant(mapId or "")
    serverConnection_:SendRemoteEvent(EVENTS.ZONE_MOVE, true, data)
end

--- 获取服务器连接
function Client.GetServerConnection()
    return serverConnection_
end

--- 是否已加载云端数据
function Client.IsDataLoaded()
    return isDataLoaded_
end

--- 当前连接状态
function Client.GetState()
    return connState_
end

-- ============================================================================
-- Update
-- ============================================================================

function Client_HandleUpdate(eventType, eventData)
    local dt = eventData["TimeStep"]:GetFloat()

    -- ============================================================
    -- 1. 延迟发送 CLIENT_READY（persistent_world 模式）
    -- ============================================================
    if clientReadyDelay_ >= 0 and not clientReadySent_ then
        clientReadyDelay_ = clientReadyDelay_ - dt
        if clientReadyDelay_ <= 0 then
            clientReadyDelay_ = -1
            Client.SendClientReady()
        end
    end

    -- ============================================================
    -- 2. 断线重连逻辑
    -- ============================================================
    if reconnectPending_ and connState_ == CONN_STATE.RECONNECTING then
        reconnectTimer_ = reconnectTimer_ - dt
        if reconnectTimer_ <= 0 then
            DoReconnect()
        end
    end

    -- ============================================================
    -- 3. 心跳发送（仅连接状态下）
    -- ============================================================
    if connState_ == CONN_STATE.CONNECTED and serverConnection_ then
        heartbeatTimer_ = heartbeatTimer_ + dt
        if heartbeatTimer_ >= Settings.HEARTBEAT_INTERVAL then
            heartbeatTimer_ = 0
            SendHeartbeat()
        end

        -- 心跳超时检测（每 2 秒检查一次即可）
        heartbeatCheckTimer_ = heartbeatCheckTimer_ + dt
        if heartbeatCheckTimer_ >= 2.0 then
            heartbeatCheckTimer_ = 0
            CheckHeartbeatTimeout()
        end
    end

    -- ============================================================
    -- 4. 游戏逻辑更新
    -- ============================================================
    GameState.Update(dt)
    AudioManager.Update(dt)

    -- ActionClient 超时检测
    ActionClient.Update(dt)

    -- SaveSystem 超时 + 自动存档
    Save.Update(dt)
end

-- 导出为全局模块
_G.NetClient = Client

return Client

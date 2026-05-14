-- ============================================================================
-- Shared.lua - 客户端/服务端共享协议层
-- 问道仙境 联网模块 — 完整协议定义 + 序列化工具
--
-- 职责：
--   1. 远程事件名枚举（客户端 ↔ 服务端通信协议）
--   2. 错误码系统
--   3. 序列化/反序列化工具
--   4. VariantMap 工厂
-- ============================================================================

local Shared = {}

-- ============================================================================
-- 远程事件名（全协议）
-- ============================================================================
Shared.EVENTS = {
    -- === 连接/认证 ===
    CLIENT_READY        = "WD_ClientReady",
    PLAYER_DATA_LOADED  = "WD_PlayerDataLoaded",

    -- === 心跳 ===
    HEARTBEAT           = "WD_Heartbeat",
    HEARTBEAT_ACK       = "WD_HeartbeatAck",

    -- === 云存档 ===
    SAVE_REQUEST        = "WD_SaveRequest",
    SAVE_RESULT         = "WD_SaveResult",
    LOAD_RESULT         = "WD_LoadResult",
    LOAD_REQUEST        = "WD_LoadRequest",

    -- === 聊天 ===
    CHAT_SEND           = "WD_ChatSend",
    CHAT_RECEIVE        = "WD_ChatReceive",
    CHAT_HISTORY        = "WD_ChatHistory",
    CHAT_TYPING         = "WD_ChatTyping",       -- 对方正在输入…

    -- === 好友 ===
    FRIEND_REQUEST      = "WD_FriendRequest",
    FRIEND_RESULT       = "WD_FriendResult",
    FRIEND_LIST         = "WD_FriendList",
    FRIEND_ONLINE       = "WD_FriendOnline",
    FRIEND_DELETE       = "WD_FriendDelete",

    -- === 组队 ===
    TEAM_ACTION         = "WD_TeamAction",
    TEAM_UPDATE         = "WD_TeamUpdate",
    TEAM_INVITE         = "WD_TeamInvite",
    TEAM_KICK           = "WD_TeamKick",
    TEAM_DISBAND        = "WD_TeamDisband",

    -- === 帮派 ===
    GUILD_ACTION        = "WD_GuildAction",
    GUILD_UPDATE        = "WD_GuildUpdate",
    GUILD_MEMBER_LIST   = "WD_GuildMemberList",

    -- === 排行榜 ===
    RANK_REQUEST        = "WD_RankRequest",
    RANK_RESULT         = "WD_RankResult",
    RANK_SUBMIT         = "WD_RankSubmit",

    -- === 区域同步 ===
    ZONE_ENTER          = "WD_ZoneEnter",
    ZONE_LEAVE          = "WD_ZoneLeave",
    ZONE_PLAYERS        = "WD_ZonePlayers",
    ZONE_MOVE           = "WD_ZoneMove",         -- 玩家坐标同步

    -- === 世界 BOSS ===
    BOSS_STATUS         = "WD_BossStatus",
    BOSS_ATTACK         = "WD_BossAttack",
    BOSS_RESULT         = "WD_BossResult",
    BOSS_RANK           = "WD_BossRank",

    -- === 交易/拍卖 ===
    TRADE_ACTION        = "WD_TradeAction",
    TRADE_UPDATE        = "WD_TradeUpdate",
    TRADE_CONFIRM       = "WD_TradeConfirm",
    AUCTION_LIST        = "WD_AuctionList",
    AUCTION_BID         = "WD_AuctionBid",

    -- === 服务端权威 Action ===
    ACTION_REQUEST      = "WD_ActionRequest",
    ACTION_RESULT       = "WD_ActionResult",

    -- === 反作弊 ===
    SAVE_REJECTED       = "WD_SaveRejected",
    SAVE_CORRECTED      = "WD_SaveCorrected",
    RATE_LIMITED        = "WD_RateLimited",
    SERVER_TIME         = "WD_ServerTime",
    SERVER_ANNOUNCEMENT = "WD_ServerAnnouncement",  -- 全服公告
}

-- ============================================================================
-- 错误码系统
-- ============================================================================

--- 错误码枚举
Shared.ERROR_CODE = {
    -- 通用（1xxx）
    OK                          = 0,
    UNKNOWN                     = 1000,
    INTERNAL_ERROR              = 1001,
    NOT_IMPLEMENTED             = 1002,

    -- 连接/认证（2xxx）
    NOT_CONNECTED               = 2000,
    AUTH_FAILED                 = 2001,
    USER_NOT_FOUND              = 2002,

    -- 云存档（3xxx）
    SAVE_FAILED                 = 3000,
    LOAD_FAILED                 = 3001,
    NO_SAVE_DATA                = 3002,
    SAVE_VALIDATION_FAILED      = 3003,

    -- 游戏操作（4xxx）
    INVALID_ACTION              = 4000,
    INVALID_PARAMS              = 4001,
    NOT_ENOUGH_ITEMS            = 4002,
    NOT_ENOUGH_CURRENCY         = 4003,
    LEVEL_TOO_LOW               = 4004,
    ITEM_NOT_FOUND              = 4005,
    SLOT_FULL                   = 4006,
    COOLDOWN_ACTIVE             = 4007,

    -- 社交（5xxx）
    FRIEND_NOT_FOUND            = 5000,
    GUILD_NOT_FOUND             = 5001,
    TEAM_FULL                   = 5002,
    ALREADY_IN_TEAM             = 5003,

    -- 限流（6xxx）
    RATE_LIMITED_SAVE           = 6000,
    RATE_LIMITED_CHAT           = 6001,
    RATE_LIMITED_ACTION         = 6002,
    RATE_LIMITED_BOSS           = 6003,
    RATE_LIMITED_RANK           = 6004,
}

--- 根据 actionType 获取对应的限流错误码
---@param actionType string
---@return number
function Shared.GetRateLimitErrorCode(actionType)
    local map = {
        save   = Shared.ERROR_CODE.RATE_LIMITED_SAVE,
        chat   = Shared.ERROR_CODE.RATE_LIMITED_CHAT,
        action = Shared.ERROR_CODE.RATE_LIMITED_ACTION,
        boss   = Shared.ERROR_CODE.RATE_LIMITED_BOSS,
        rank   = Shared.ERROR_CODE.RATE_LIMITED_RANK,
    }
    return map[actionType] or Shared.ERROR_CODE.RATE_LIMITED_SAVE
end

-- ============================================================================
-- 消息类型枚举
-- ============================================================================

--- 聊天频道
Shared.CHAT_CHANNEL = {
    WORLD   = "world",
    ZONE    = "zone",
    PRIVATE = "private",
    GUILD   = "guild",
    TEAM    = "team",
    SYSTEM  = "system",
}

--- 组队操作类型
Shared.TEAM_ACTION = {
    CREATE  = "create",
    INVITE  = "invite",
    JOIN    = "join",
    LEAVE   = "leave",
    KICK    = "kick",
    DISBAND = "disband",
}

--- 交易操作类型
Shared.TRADE_ACTION = {
    REQUEST   = "request",
    CANCEL    = "cancel",
    ACCEPT    = "accept",
    DECLINE   = "decline",
    ADD_ITEM  = "add_item",
    REMOVE_ITEM = "remove_item",
    LOCK      = "lock",
    CONFIRM   = "confirm",
}

--- 排行榜类型
Shared.RANK_TYPE = {
    COMBAT_POWER  = "combat_power",
    PLAYER_LEVEL  = "player_level",
    GUILD_POWER   = "guild_power",
    ARENA_SCORE   = "arena_score",
    BOSS_DAMAGE   = "boss_damage",
}

-- ============================================================================
-- 云存档 Key 常量（供服务端和客户端复用）
-- ============================================================================
Shared.CLOUD_KEYS = {
    "wd_player_base",       -- 基础属性（等级、经验、五维、相性、货币）
    "wd_player_equip",      -- 装备、背包、技能
    "wd_player_pet",        -- 宠物数据
    "wd_player_social",     -- 好友、帮派、婚姻、子女
    "wd_player_progress",   -- 任务进度、日常、各系统数据
}

-- ============================================================================
-- 事件注册表
-- ============================================================================

--- 服务端需接收的事件（客户端发出）
--- 注意：HEARTBEAT 由框架底层自动处理，无需此处注册
Shared.SERVER_EVENTS = {
    Shared.EVENTS.CLIENT_READY,
    Shared.EVENTS.SAVE_REQUEST,
    Shared.EVENTS.LOAD_REQUEST,
    Shared.EVENTS.CHAT_SEND,
    Shared.EVENTS.CHAT_TYPING,
    Shared.EVENTS.FRIEND_REQUEST,
    Shared.EVENTS.FRIEND_DELETE,
    Shared.EVENTS.TEAM_ACTION,
    Shared.EVENTS.GUILD_ACTION,
    Shared.EVENTS.RANK_REQUEST,
    Shared.EVENTS.ZONE_ENTER,
    Shared.EVENTS.ZONE_LEAVE,
    Shared.EVENTS.ZONE_MOVE,
    Shared.EVENTS.BOSS_ATTACK,
    Shared.EVENTS.TRADE_ACTION,
    Shared.EVENTS.RANK_SUBMIT,
    Shared.EVENTS.ACTION_REQUEST,
    Shared.EVENTS.AUCTION_BID,
}

--- 客户端需接收的事件（服务端发出）
Shared.CLIENT_EVENTS = {
    Shared.EVENTS.PLAYER_DATA_LOADED,
    Shared.EVENTS.SAVE_RESULT,
    Shared.EVENTS.LOAD_RESULT,
    Shared.EVENTS.CHAT_RECEIVE,
    Shared.EVENTS.CHAT_HISTORY,
    Shared.EVENTS.CHAT_TYPING,
    Shared.EVENTS.FRIEND_RESULT,
    Shared.EVENTS.FRIEND_LIST,
    Shared.EVENTS.FRIEND_ONLINE,
    Shared.EVENTS.TEAM_UPDATE,
    Shared.EVENTS.TEAM_INVITE,
    Shared.EVENTS.TEAM_KICK,
    Shared.EVENTS.TEAM_DISBAND,
    Shared.EVENTS.GUILD_UPDATE,
    Shared.EVENTS.GUILD_MEMBER_LIST,
    Shared.EVENTS.RANK_RESULT,
    Shared.EVENTS.ZONE_PLAYERS,
    Shared.EVENTS.BOSS_STATUS,
    Shared.EVENTS.BOSS_RESULT,
    Shared.EVENTS.BOSS_RANK,
    Shared.EVENTS.TRADE_UPDATE,
    Shared.EVENTS.AUCTION_LIST,
    Shared.EVENTS.ACTION_RESULT,
    Shared.EVENTS.SAVE_REJECTED,
    Shared.EVENTS.SAVE_CORRECTED,
    Shared.EVENTS.RATE_LIMITED,
    Shared.EVENTS.SERVER_TIME,
    Shared.EVENTS.SERVER_ANNOUNCEMENT,
}

--- 注册服务端需接收的远程事件
function Shared.RegisterServerEvents()
    for _, eventName in ipairs(Shared.SERVER_EVENTS) do
        network:RegisterRemoteEvent(eventName)
    end
    print("[Shared] Registered " .. #Shared.SERVER_EVENTS .. " server events")
end

--- 注册客户端需接收的远程事件
function Shared.RegisterClientEvents()
    for _, eventName in ipairs(Shared.CLIENT_EVENTS) do
        network:RegisterRemoteEvent(eventName)
    end
    print("[Shared] Registered " .. #Shared.CLIENT_EVENTS .. " client events")
end

-- ============================================================================
-- VariantMap 封装
-- ============================================================================

--- 创建 VariantMap 并填充键值对
--- 支持自动类型推断：number→Variant(num), string→Variant(str), boolean→Variant(bool)
---@param data table<string, any>
---@return VariantMap
function Shared.MakeEventData(data)
    local vm = VariantMap()
    if not data then return vm end
    for k, v in pairs(data) do
        vm[k] = Variant(v)
    end
    return vm
end

--- 从 VariantMap 安全读取字符串值
---@param vm VariantMap
---@param key string
---@param default string|nil
---@return string
function Shared.GetStringSafe(vm, key, default)
    local v = vm[key]
    if v and not v:IsEmpty() then
        return v:GetString() or (default or "")
    end
    return default or ""
end

--- 从 VariantMap 安全读取 int 值
---@param vm VariantMap
---@param key string
---@param default number|nil
---@return number
function Shared.GetIntSafe(vm, key, default)
    local v = vm[key]
    if v then
        return v:GetInt() or (default or 0)
    end
    return default or 0
end

--- 从 VariantMap 安全读取 bool 值
---@param vm VariantMap
---@param key string
---@param default boolean|nil
---@return boolean
function Shared.GetBoolSafe(vm, key, default)
    local v = vm[key]
    if v then
        return v:GetBool() or (default or false)
    end
    return default or false
end

-- ============================================================================
-- JSON 工具封装（cjson pcall 保护）
-- ============================================================================

--- 安全编码 JSON
---@param data any
---@return string|nil json, string|nil error
function Shared.JsonEncode(data)
    local ok, result = pcall(cjson.encode, data)
    if ok then
        return result, nil
    end
    return nil, tostring(result)
end

--- 安全解码 JSON
---@param jsonStr string
---@return any|nil data, string|nil error
function Shared.JsonDecode(jsonStr)
    if not jsonStr or #jsonStr < 2 then return nil, "empty" end
    local ok, result = pcall(cjson.decode, jsonStr)
    if ok then
        return result, nil
    end
    return nil, tostring(result)
end

-- ============================================================================
-- 时间/日期工具
-- ============================================================================

--- 获取当前 UTC Unix 时间戳
---@return number
function Shared.GetTime()
    return os.time()
end

--- 获取当前日期字符串（YYYYMMDD 格式，用于每日重置判断）
---@return string
function Shared.GetDateStr()
    return os.date("%Y%m%d") or ""
end

--- 判断两个日期字符串是否不同天（用于每日重置检测）
---@param oldDate string YYYYMMDD
---@param newDate string YYYYMMDD
---@return boolean
function Shared.IsNewDay(oldDate, newDate)
    if not oldDate or #oldDate == 0 then return true end
    return oldDate ~= newDate
end

-- ============================================================================
-- 校验/哈希工具
-- ============================================================================

--- DJB2 简易哈希（纯 Lua 实现）
---@param str string
---@return string hex hash
function Shared.SimpleHash(str)
    local hash = 5381
    for i = 1, #str do
        local c = string.byte(str, i)
        hash = ((hash * 33 + c) % 2147483648)
    end
    return string.format("%08x", hash)
end

--- 截断字符串（用于日志输出，防止过长）
---@param str string
---@param maxLen number
---@return string
function Shared.Truncate(str, maxLen)
    if not str then return "" end
    if #str <= (maxLen or 40) then return str end
    return string.sub(str, 1, (maxLen or 40)) .. "..."
end

return Shared

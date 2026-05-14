-- ============================================================================
-- Settings.lua - 网络层配置与运行模式判断
-- 问道仙境 联网模块 — 完整配置中心
-- ============================================================================

local Settings = {}

-- ============================================================================
-- 运行模式检测
-- ============================================================================

--- 是否处于多人联网模式（客户端或服务端）
function Settings.IsMultiplayer()
    if IsServerMode() then return true end
    if IsNetworkMode and IsNetworkMode() then return true end
    return false
end

--- 是否处于服务器模式（Headless）
function Settings.IsServer()
    return IsServerMode()
end

--- 是否处于客户端模式（联网）
function Settings.IsClient()
    if IsServerMode() then return false end
    if IsNetworkMode and IsNetworkMode() then return true end
    return false
end

--- 是否处于单机模式（Standalone）
function Settings.IsStandalone()
    return not Settings.IsMultiplayer()
end

-- ============================================================================
-- 服务器网络配置
-- ============================================================================

--- 服务器监听地址（persistent_world 自动绑定，此处仅用于日志/调试）
Settings.SERVER_BIND_HOST = "0.0.0.0"

--- 服务器监听端口（框架级 SERVER_PORT 变量优先）
Settings.SERVER_PORT = _G.SERVER_PORT or 27015

--- 最大同时在线人数
Settings.MAX_PLAYERS = _G.SERVER_MAX_PLAYERS or 50

-- ============================================================================
-- 客户端网络配置
-- ============================================================================

--- 连接超时（秒）
Settings.CONNECT_TIMEOUT = 10.0

--- 断线重连最大尝试次数（0 = 无限重试）
Settings.RECONNECT_MAX_ATTEMPTS = 20

--- 断线重连基础间隔（秒），指数退避从此值开始
Settings.RECONNECT_BASE_INTERVAL = 1.0

--- 断线重连最大间隔（秒）
Settings.RECONNECT_MAX_INTERVAL = 30.0

--- 重连指数退避倍数
Settings.RECONNECT_BACKOFF_MULTIPLIER = 2.0

--- 重连抖动因子（±百分比, 0.3 = ±30%）
Settings.RECONNECT_JITTER = 0.3

-- ============================================================================
-- 通讯超时配置
-- ============================================================================

--- Action 请求超时（秒）
Settings.ACTION_TIMEOUT = 15.0

--- 云存档加载超时（秒，需留足 CLIENT_READY 延迟 + serverCloud 请求）
Settings.LOAD_TIMEOUT = 12.0

--- 服务端心跳超时（秒，超过此时间未收到心跳视为断线）
Settings.HEARTBEAT_TIMEOUT = 30.0

--- 心跳发送间隔（客户端 → 服务端）
Settings.HEARTBEAT_INTERVAL = 10.0

--- 自动存档间隔（秒）
Settings.AUTO_SAVE_INTERVAL = 5.0

-- ============================================================================
-- 协议配置
-- ============================================================================

--- 消息最大长度（字节）
Settings.MAX_MESSAGE_BYTES = 65536

--- 批量事件的最大发送量（防止单帧过度拥塞）
Settings.BATCH_SEND_LIMIT = 32

-- ============================================================================
-- 游戏常量
-- ============================================================================

Settings.GAME_TITLE   = "问道仙境"
Settings.GAME_VERSION = "1.0.0"

--- 服务端 TPS 速率
Settings.TICK_RATE = 20

--- 客户端更新帧率上限
Settings.FRAME_LIMIT = 60

-- ============================================================================
-- 日志级别
-- ============================================================================

Settings.LOG_LEVELS = {
    DEBUG = 0,
    INFO  = 1,
    WARN  = 2,
    ERROR = 3,
}

Settings.LOG_LEVEL = Settings.LOG_LEVELS.INFO

--- 条件日志输出
---@param level number
---@param msg string
function Settings.Log(level, msg)
    if level >= Settings.LOG_LEVEL then
        print(msg)
    end
end

return Settings

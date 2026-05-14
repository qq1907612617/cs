-- ============================================================================
-- ServerAntiCheat.lua - 服务端反作弊模块
-- 功能：
--   1. 存档签名/校验（防篡改）
--   2. 请求限流（防刷）
--   3. 服务端权威时间（防改时间）
--   4. 玩家旧存档缓存（用于 diff 校验）
-- ============================================================================

local AntiCheat = {}

-- ============================================================================
-- 配置
-- ============================================================================

-- 签名密钥（服务端独有，客户端永远不知道）
-- 生产环境应从环境变量或安全配置读取
local SIGN_SECRET = "WD_SERVER_SECRET_2026_v1_" .. tostring(os.time and os.time() or 0)

-- 请求限流配置
local RATE_LIMITS = {
    save     = { maxPerMinute = 30,  windowSec = 60 },  -- 存档：每分钟最多 30 次
    rank     = { maxPerMinute = 5,   windowSec = 60 },  -- 排行榜：每分钟最多 5 次
    chat     = { maxPerMinute = 30,  windowSec = 60 },  -- 聊天：每分钟最多 30 次
    boss     = { maxPerMinute = 20,  windowSec = 60 },  -- BOSS 攻击：每分钟最多 20 次
    action   = { maxPerMinute = 120, windowSec = 60 },  -- 游戏操作：每分钟最多 120 次
}

-- ============================================================================
-- 状态
-- ============================================================================

-- 玩家最后一次验证通过的存档快照（用于 diff 校验）
-- connKey -> { base = {}, equip = {}, pet = {}, social = {}, progress = {} }
local playerSnapshots_ = {}

-- 请求频率记录
-- connKey -> { actionType -> { timestamps = {}, count = 0 } }
local rateLimitData_ = {}

-- 服务端每日日期缓存（每帧更新一次太频繁，每秒检查即可）
local serverDate_ = ""
local lastDateCheck_ = 0

-- ============================================================================
-- 1. 签名系统
-- ============================================================================

--- 简易哈希函数（DJB2 变种，纯 Lua 实现）
--- 用于生成存档签名，防止客户端伪造
---@param str string
---@return string hex hash
local function simpleHash(str)
    local hash = 5381
    for i = 1, #str do
        local c = string.byte(str, i)
        -- hash * 33 + c，用位运算模拟（Lua 5.4 支持）
        hash = ((hash * 33 + c) % 2147483648)
    end
    return string.format("%08x", hash)
end

--- 为存档数据生成签名
---@param cloudData table { wd_player_base = "json...", ... }
---@return string signature
function AntiCheat.SignSaveData(cloudData)
    if not cloudData then return "" end

    -- 将所有 shard 的 JSON 拼接 + 密钥
    local parts = {}
    local keys = { "wd_player_base", "wd_player_equip", "wd_player_pet",
                   "wd_player_social", "wd_player_progress" }
    for _, key in ipairs(keys) do
        local val = cloudData[key]
        if val and type(val) == "string" then
            table.insert(parts, val)
        end
    end

    local payload = table.concat(parts, "|") .. "|" .. SIGN_SECRET
    return simpleHash(payload)
end

--- 验证存档签名
---@param cloudData table { wd_player_base = "json...", ... }
---@param signature string 客户端提交的签名
---@return boolean
function AntiCheat.VerifySignature(cloudData, signature)
    if not signature or signature == "" then
        -- 无签名：首次存档（旧数据），放行但标记
        return true
    end
    local expected = AntiCheat.SignSaveData(cloudData)
    return expected == signature
end

-- ============================================================================
-- 2. 请求限流
-- ============================================================================

--- 检查请求是否超过频率限制
---@param connKey string
---@param actionType string "save"/"rank"/"chat"/"boss"
---@return boolean allowed
---@return string|nil reason
function AntiCheat.CheckRateLimit(connKey, actionType)
    local config = RATE_LIMITS[actionType]
    if not config then return true end  -- 未配置的动作不限流

    local now = os.clock()

    -- 初始化
    if not rateLimitData_[connKey] then
        rateLimitData_[connKey] = {}
    end
    if not rateLimitData_[connKey][actionType] then
        rateLimitData_[connKey][actionType] = { timestamps = {}, count = 0 }
    end

    local data = rateLimitData_[connKey][actionType]
    local windowStart = now - config.windowSec

    -- 清除过期时间戳
    local newTimestamps = {}
    for _, ts in ipairs(data.timestamps) do
        if ts > windowStart then
            table.insert(newTimestamps, ts)
        end
    end
    data.timestamps = newTimestamps

    -- 检查频率
    if #data.timestamps >= config.maxPerMinute then
        return false, string.format("%s rate limit exceeded: %d/%d per %ds",
            actionType, #data.timestamps, config.maxPerMinute, config.windowSec)
    end

    -- 记录本次请求
    table.insert(data.timestamps, now)
    return true
end

--- 清除玩家的限流数据（断线时调用）
---@param connKey string
function AntiCheat.ClearRateLimit(connKey)
    rateLimitData_[connKey] = nil
end

-- ============================================================================
-- 3. 服务端权威时间
-- ============================================================================

--- 获取服务端当前日期字符串（格式 YYYYMMDD）
--- 用于替代客户端的 os.date，防止客户端修改系统时间绕过每日限制
---@return string
function AntiCheat.GetServerDate()
    local now = os.clock()
    -- 每秒更新一次日期缓存
    if now - lastDateCheck_ > 1.0 then
        lastDateCheck_ = now
        serverDate_ = os.date("%Y%m%d") or ""
    end
    return serverDate_
end

--- 获取服务端 Unix 时间戳
---@return number
function AntiCheat.GetServerTime()
    return os.time()
end

-- ============================================================================
-- 4. 玩家存档快照管理（用于 diff 校验）
-- ============================================================================

--- 保存玩家存档快照（验证通过后调用）
---@param connKey string
---@param cloudData table { wd_player_base = "json...", ... }
function AntiCheat.SaveSnapshot(connKey, cloudData)
    if not cloudData then return end

    local snapshot = {}
    local keys = { "wd_player_base", "wd_player_equip", "wd_player_pet",
                   "wd_player_social", "wd_player_progress" }

    for _, key in ipairs(keys) do
        local jsonStr = cloudData[key]
        if jsonStr and type(jsonStr) == "string" and #jsonStr > 2 then
            local ok, data = pcall(cjson.decode, jsonStr)
            if ok and data then
                snapshot[key] = data
            end
        end
    end

    playerSnapshots_[connKey] = snapshot
    print("[AntiCheat] Snapshot saved for " .. connKey)
end

--- 获取玩家上次存档快照（合并为单个 table）
---@param connKey string
---@return table|nil
function AntiCheat.GetSnapshot(connKey)
    local snapshot = playerSnapshots_[connKey]
    if not snapshot then return nil end

    -- 合并 5 个 shard 为一个 table
    local merged = {}
    for _, data in pairs(snapshot) do
        if type(data) == "table" then
            for k, v in pairs(data) do
                merged[k] = v
            end
        end
    end

    return merged
end

--- 清除玩家存档快照（断线时调用）
---@param connKey string
function AntiCheat.ClearSnapshot(connKey)
    playerSnapshots_[connKey] = nil
end

--- 从加载结果中建立初始快照（首次连接加载时调用）
---@param connKey string
---@param cloudValues table { wd_player_base = "json...", ... }
function AntiCheat.InitSnapshotFromLoad(connKey, cloudValues)
    AntiCheat.SaveSnapshot(connKey, cloudValues)
end

-- ============================================================================
-- 5. 综合清理（断线时调用）
-- ============================================================================

--- 清理玩家所有反作弊状态
---@param connKey string
function AntiCheat.OnPlayerDisconnect(connKey)
    AntiCheat.ClearRateLimit(connKey)
    AntiCheat.ClearSnapshot(connKey)
    print("[AntiCheat] Cleaned up data for " .. connKey)
end

return AntiCheat

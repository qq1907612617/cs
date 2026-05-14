-- ============================================================================
-- SaveSystem.lua - 问道仙境 存档系统
-- 云端优先 + 本地备份 双存储策略（学习三国无处远征架构）
--
-- 云端存储（主）：通过 clientCloud API 直接读写，无需 Server 中继
-- 本地备份（副）：player_save.json，云端不可用时自动降级
--
-- 保存方式：
--   Save.MarkDirty()         — 标记脏数据（高频操作用，不立即保存）
--   Save.MarkDirtyAndSync()  — 标记并立即同步（金币消费等重要操作）
--   Save.QuickSave()         — 切场景时保存
--   Save.AutoSave()          — 自动保存（AUTO_SAVE_INTERVAL 间隔）
-- ============================================================================

local Settings = require "network.Settings"

local Save = {}

-- ============================================================================
-- 配置
-- ============================================================================
local AUTO_SAVE_INTERVAL = 5.0   -- 自动同步间隔（秒）
local SYNC_INTERVAL = 5.0           -- 强制同步间隔别名（与 AUTO_SAVE_INTERVAL 一致）
local LOAD_TIMEOUT       = 8.0    -- 云端加载超时（秒）— 需留足 CLIENT_READY 延迟 + serverCloud 请求时间
local LOCAL_FILE         = "player_save.json"

-- 云端存储 key（拆分为 5 个，避免单 key 太大）
local CLOUD_KEYS = {
    "wd_player_base",
    "wd_player_equip",
    "wd_player_pet",
    "wd_player_social",
    "wd_player_progress",
}

-- ============================================================================
-- 状态
-- ============================================================================
local dirty_         = false   -- 是否有未保存的数据
local loaded_        = false   -- 数据是否已加载完成
local loading_       = false   -- 是否正在加载中
local lastSaveTime_  = 0       -- 上次保存时间
local autoSaveTimer_ = 0       -- 自动保存计时器
local lastSaveHash_  = ""      -- 上次保存的数据 hash（脏检测）
local loadCallback_  = nil     -- 加载完成回调
local loadTimer_     = 0       -- 加载超时计时器
local lastSignature_ = ""     -- 服务端返回的存档签名（反作弊）
local batchMode_     = false   -- 批量模式：延迟所有同步直到 EndBatch

-- ============================================================================
-- 云端可用性检查
-- ============================================================================

--- 是否可以使用 clientCloud（直连）
---@return boolean
local function HasClientCloud()
    return clientCloud ~= nil and not Settings.IsServer()
end

--- 是否可以使用服务端中转（联网模式且有连接）
---@return boolean
local function HasServerRelay()
    if Settings.IsServer() or Settings.IsStandalone() then return false end
    -- 客户端联网模式：通过 network:GetServerConnection() 判断
    local conn = network:GetServerConnection()
    return conn ~= nil
end

-- 服务端中转加载的回调（由 Client.lua 的 LOAD_RESULT 处理后调用）
local serverLoadCallback_ = nil
-- 服务端中转保存的回调（由 Client.lua 的 SAVE_RESULT 处理后调用）
local serverSaveCallback_ = nil

-- ============================================================================
-- 序列化/反序列化（复用 PlayerData 的拆分逻辑）
-- ============================================================================

--- 将 player 数据拆分为 5 个 JSON 字符串
---@param player table
---@return table<string, string>
local function SerializeToCloud(player)
    if not player then return {} end
    local p = player

    local base = {
        name = p.name, element = p.element, gender = p.gender,
        appearance = p.appearance, level = p.level, exp = p.exp,
        expToNext = p.expToNext, title = p.title,
        strength = p.strength, intelligence = p.intelligence,
        vitality = p.vitality, endurance = p.endurance,
        agility = p.agility, freePoints = p.freePoints,
        phasePoints = p.phasePoints, phaseAllocated = p.phaseAllocated,
        maxHp = p.maxHp, maxMp = p.maxMp, hp = p.hp, mp = p.mp,
        attack = p.attack, defense = p.defense,
        magicAtk = p.magicAtk, magicDef = p.magicDef,
        speed = p.speed, critRate = p.critRate, critDmg = p.critDmg,
        daoXingEffect = p.daoXingEffect, jewelryBonus = p.jewelryBonus,
        money = p.money, stats = p.stats, location = p.location,
        guildSkills = p.guildSkills, guildContribution = p.guildContribution,
        guildInfo = p.guildInfo,
        fashionData = p.fashionData,
    }

    local equip = {
        equipment = p.equipment, jewelry = p.jewelry,
        bag = p.bag, skills = p.skills,
    }

    local pet = { pets = p.pets, activePet = p.activePet }

    local social = {
        social = p.social, friends = p.friends, guild = p.guild,
        marriageData = p.marriageData, babyData = p.babyData,
        houseData = p.houseData,
    }

    local progress = {
        quests = p.quests,
        dailyShiji = p.dailyShiji, dailyChubao = p.dailyChubao,
        dailyXiangyao = p.dailyXiangyao, dailyFumo = p.dailyFumo,
        dailyBaxian = p.dailyBaxian, dailyTongtian = p.dailyTongtian,
        tongtianFloor = p.tongtianFloor,
        lastDailyDate = p.lastDailyDate,
        lastSkillLearnDate = p.lastSkillLearnDate,
        activityData = p.activityData, dailyActivity = p.dailyActivity, dailyActivityAddon = p.dailyActivityAddon,
        honor = p.honor, arenaScore = p.arenaScore, towerToken = p.towerToken,
        guardianData = p.guardianData, nascentData = p.nascentData,
        leaderData = p.leaderData, zhengDaoData = p.zhengDaoData,
        escortData = p.escortData, dungeonData = p.dungeonData, lastDungeonDate = p.lastDungeonDate,
        heroData = p.heroData, guardianChallengeData = p.guardianChallengeData,
        wuDaoData = p.wuDaoData, soulData = p.soulData, gemData = p.gemData,
        houseData = p.houseData,
    }

    return {
        [CLOUD_KEYS[1]] = cjson.encode(base),
        [CLOUD_KEYS[2]] = cjson.encode(equip),
        [CLOUD_KEYS[3]] = cjson.encode(pet),
        [CLOUD_KEYS[4]] = cjson.encode(social),
        [CLOUD_KEYS[5]] = cjson.encode(progress),
    }
end

--- 从 5 个 JSON 字符串合并还原 player 数据
---@param cloudValues table { wd_player_base = "...", ... }
---@return table|nil
local function DeserializeFromCloud(cloudValues)
    if not cloudValues then return nil end

    local merged = {}
    for _, key in ipairs(CLOUD_KEYS) do
        local jsonStr = cloudValues[key]
        if jsonStr and type(jsonStr) == "string" and #jsonStr > 2 then
            local ok, data = pcall(cjson.decode, jsonStr)
            if ok and data then
                for k, v in pairs(data) do
                    merged[k] = v
                end
            end
        end
    end

    if not merged.name then return nil end
    return merged
end

-- ============================================================================
-- 本地存档
-- ============================================================================

--- 保存到本地文件
---@param player table
---@return boolean
local function SaveLocal(player)
    if not player then return false end
    local ok, jsonStr = pcall(cjson.encode, player)
    if not ok then
        print("[SaveSystem] Local encode error: " .. tostring(jsonStr))
        return false
    end
    local file = File:new(LOCAL_FILE, FILE_WRITE)
    if file then
        file:WriteLine(jsonStr)
        file:Close()
        file:delete()
        return true
    end
    return false
end

--- 从本地文件加载
---@return table|nil
local function LoadLocal()
    if not fileSystem:FileExists(LOCAL_FILE) then return nil end
    local file = File:new(LOCAL_FILE, FILE_READ)
    if not file then return nil end
    local jsonStr = file:ReadLine()
    file:Close()
    file:delete()
    if jsonStr and #jsonStr > 0 then
        local ok, data = pcall(cjson.decode, jsonStr)
        if ok and data and data.name then
            return data
        end
    end
    return nil
end

-- ============================================================================
-- 云端存档
-- ============================================================================

--- 通过服务端中转保存（发送 SAVE_REQUEST 远程事件）
---@param player table
---@param callback function|nil
local function SaveViaServer(player, callback)
    local conn = network:GetServerConnection()
    if not conn then
        print("[SaveSystem] SaveViaServer: no server connection")
        if callback then callback(false, "no connection") end
        return
    end

    local cloudData = SerializeToCloud(player)
    local data = VariantMap()

    for key, jsonStr in pairs(cloudData) do
        data[key] = Variant(jsonStr)
    end

    -- 排行榜数据
    local combatPower = (player.attack or 0) + (player.defense or 0)
        + math.floor((player.maxHp or 0) / 10)
        + (player.magicAtk or 0) + (player.speed or 0)
    data["CombatPower"] = Variant(combatPower)
    data["PlayerLevel"] = Variant(player.level or 1)

    -- 反作弊：附带上次服务端签名，服务端可验证数据链完整性
    if lastSignature_ and #lastSignature_ > 0 then
        data["SaveSignature"] = Variant(lastSignature_)
    end

    -- 注册回调（SAVE_RESULT 事件触发时调用）
    serverSaveCallback_ = callback

    conn:SendRemoteEvent("WD_SaveRequest", true, data)
    print("[SaveSystem] SaveViaServer: sent SAVE_REQUEST")
end

--- 保存到云端 + 本地备份
--- 优先 clientCloud 直连 → 服务端中转 → 仅本地
---@param player table
---@param desc string|nil 描述
---@param callback function|nil
local function SaveCloud(player, desc, callback)
    if not player then
        if callback then callback(false, "no player data") end
        return
    end

    -- 1) 先保存本地备份（同步，立即完成）
    SaveLocal(player)

    -- 2) 优先 clientCloud 直连
    if HasClientCloud() then
        local cloudData = SerializeToCloud(player)
        local batch = clientCloud:BatchSet()
        for key, jsonStr in pairs(cloudData) do
            batch:Set(key, jsonStr)
        end

        local combatPower = (player.attack or 0) + (player.defense or 0)
            + math.floor((player.maxHp or 0) / 10)
            + (player.magicAtk or 0) + (player.speed or 0)
        batch:SetInt("combat_power", combatPower)
        batch:SetInt("player_level", player.level or 1)

        batch:Save(desc or "auto save", {
            ok = function()
                print("[SaveSystem] Cloud save OK (clientCloud)")
                if callback then callback(true) end
            end,
            error = function(code, reason)
                print("[SaveSystem] Cloud save failed: " .. tostring(reason))
                if callback then callback(false, reason) end
            end,
        })
        return
    end

    -- 3) 服务端中转
    if HasServerRelay() then
        SaveViaServer(player, callback)
        return
    end

    -- 4) 都不可用，仅本地
    print("[SaveSystem] No cloud or server, local only")
    if callback then callback(true) end
end

--- 从云端加载
--- 优先 clientCloud 直连 → 等待服务端推送（LOAD_RESULT）→ 本地
---@param callback function(player: table|nil, source: string)
local function LoadCloud(callback)
    -- 1) 优先 clientCloud 直连
    if HasClientCloud() then
        local batch = clientCloud:BatchGet()
        for _, key in ipairs(CLOUD_KEYS) do
            batch:Key(key)
        end

        batch:Fetch({
            ok = function(values, iscores)
                local player = DeserializeFromCloud(values)
                if player then
                    print("[SaveSystem] Cloud load OK (clientCloud): " .. (player.name or "???"))
                    SaveLocal(player)
                    callback(player, "cloud")
                else
                    print("[SaveSystem] Cloud data empty, trying local")
                    local localPlayer = LoadLocal()
                    callback(localPlayer, "local")
                end
            end,
            error = function(code, reason)
                print("[SaveSystem] Cloud load failed: " .. tostring(reason) .. ", trying local")
                local localPlayer = LoadLocal()
                callback(localPlayer, "local")
            end,
        })
        return
    end

    -- 2) 联网模式：等待服务端主动推送 LOAD_RESULT（HandleClientConnected 触发）
    --    注册回调，由 Client.lua 收到 LOAD_RESULT 后调用 Save.OnServerLoadResult()
    if HasServerRelay() then
        print("[SaveSystem] Waiting for server to push player data (LOAD_RESULT)...")
        serverLoadCallback_ = callback
        -- 不主动发请求 —— 服务端在 HandleClientConnected 中已自动加载
        return
    end

    -- 3) 都不可用，仅本地
    print("[SaveSystem] No cloud or server, trying local")
    local player = LoadLocal()
    callback(player, "local")
end

-- ============================================================================
-- 公开 API
-- ============================================================================

--- 异步加载存档（启动时调用一次）
--- 云端优先 → 本地回退 → 超时解锁
---@param callback function(player: table|nil, source: string) source = "cloud"|"local"|"timeout"
function Save.Load(callback)
    if loaded_ then
        -- 已加载过，直接返回内存中的数据
        local PlayerData = require "Core.PlayerData"
        local p = PlayerData.GetPlayer()
        if callback then callback(p, "memory") end
        return
    end

    if loading_ then
        -- 正在加载中，替换回调
        loadCallback_ = callback
        return
    end

    loading_ = true
    loadTimer_ = 0
    loadCallback_ = callback

    LoadCloud(function(player, source)
        if not loading_ then return end  -- 可能已超时处理过
        loading_ = false
        loaded_  = true

        if player then
            local PlayerData = require "Core.PlayerData"
            PlayerData.SetPlayer(player)
            -- 确保 InitPlayer + RecalcCombat
            local InitPlayerFn = PlayerData.InitAndRecalc
            if InitPlayerFn then InitPlayerFn() end
        end

        print("[SaveSystem] Load complete, source=" .. source)
        if loadCallback_ then
            loadCallback_(player, source)
            loadCallback_ = nil
        end
    end)
end

--- 是否已加载完成
---@return boolean
function Save.IsLoaded()
    return loaded_
end

--- 是否正在加载中
---@return boolean
function Save.IsLoading()
    return loading_
end

--- 标记数据为脏（下次 AutoSave 时会保存）
function Save.MarkDirty()
    dirty_ = true
end

--- 标记脏并立即同步（重要操作如金币消费后调用）
function Save.MarkDirtyAndSync()
    dirty_ = true
    if batchMode_ then return end  -- 批量模式下延迟到 EndBatch
    Save.SyncNow()
end

--- 开启批量模式（战斗结算等多次写入场景，避免频繁云端同步）
function Save.BeginBatch()
    batchMode_ = true
end

--- 结束批量模式并统一同步一次
function Save.EndBatch()
    batchMode_ = false
    if dirty_ then
        Save.SyncNow()
    end
end

--- 立即同步到云端（不检查脏标记）
---@param callback function|nil
function Save.SyncNow(callback)
    local PlayerData = require "Core.PlayerData"
    local player = PlayerData.GetPlayer()
    if not player then
        if callback then callback(false, "no player") end
        return
    end

    dirty_ = false
    lastSaveTime_ = os.clock()

    SaveCloud(player, "sync", callback)
end

--- 快速保存（切场景时调用）
function Save.QuickSave()
    if not loaded_ then return end
    local PlayerData = require "Core.PlayerData"
    local player = PlayerData.GetPlayer()
    if not player then return end

    -- 总是保存（切场景是关键时刻）
    dirty_ = false
    lastSaveTime_ = os.clock()
    SaveCloud(player, "quick save")
    print("[SaveSystem] QuickSave")
end

--- 自动保存（由 Update 循环调用）
---@param dt number
function Save.AutoSave(dt)
    if not loaded_ then return end
    if not dirty_ then return end

    autoSaveTimer_ = autoSaveTimer_ + dt
    if autoSaveTimer_ < AUTO_SAVE_INTERVAL then return end
    autoSaveTimer_ = 0

    -- 脏检测：序列化后比较，避免无变化时重复上传
    local PlayerData = require "Core.PlayerData"
    local player = PlayerData.GetPlayer()
    if not player then return end

    local cloudData = SerializeToCloud(player)
    local hashStr = (cloudData[CLOUD_KEYS[1]] or "") .. (cloudData[CLOUD_KEYS[2]] or "")
    if hashStr == lastSaveHash_ then
        dirty_ = false  -- 数据没变，清除脏标记
        return
    end
    lastSaveHash_ = hashStr

    dirty_ = false
    lastSaveTime_ = os.clock()
    SaveCloud(player, "auto save")
    print("[SaveSystem] AutoSave")
end

--- Update 循环中调用（处理加载超时 + 自动保存）
---@param dt number
function Save.Update(dt)
    -- 加载超时处理
    if loading_ then
        loadTimer_ = loadTimer_ + dt
        if loadTimer_ >= LOAD_TIMEOUT then
            print("[SaveSystem] Load timeout (" .. LOAD_TIMEOUT .. "s), falling back to local")
            loading_ = false
            loaded_ = true

            -- 清除服务端加载回调（超时了）
            serverLoadCallback_ = nil

            -- 尝试本地存档
            local localPlayer = LoadLocal()
            if localPlayer then
                local PlayerData = require "Core.PlayerData"
                PlayerData.SetPlayer(localPlayer)
                if PlayerData.InitAndRecalc then PlayerData.InitAndRecalc() end
            end

            if loadCallback_ then
                loadCallback_(localPlayer, "timeout")
                loadCallback_ = nil
            end
        end
    end

    -- 自动保存
    Save.AutoSave(dt)
end

--- 服务端推送加载结果（由 Client.lua 在收到 LOAD_RESULT 时调用）
---@param success boolean
---@param cloudValues table|nil { wd_player_base = "...", ... }
---@param errorMsg string|nil
function Save.OnServerLoadResult(success, cloudValues, errorMsg)
    print("[SaveSystem] OnServerLoadResult: success=" .. tostring(success))

    local player = nil
    local source = "server"

    if success and cloudValues then
        player = DeserializeFromCloud(cloudValues)
        if player then
            print("[SaveSystem] Server load OK: " .. (player.name or "???"))
            SaveLocal(player)  -- 写入本地备份
        else
            print("[SaveSystem] Server data empty")
        end
    else
        print("[SaveSystem] Server load failed: " .. tostring(errorMsg))
    end

    -- 如果服务端没数据，尝试本地
    if not player then
        local localPlayer = LoadLocal()
        if localPlayer then
            player = localPlayer
            source = "local"
        end
    end

    -- 触发回调
    if player then
        local PlayerData = require "Core.PlayerData"
        PlayerData.SetPlayer(player)
        if PlayerData.InitAndRecalc then PlayerData.InitAndRecalc() end
    end

    -- 完成加载状态
    loading_ = false
    loaded_ = true

    -- 优先触发 serverLoadCallback_（LoadCloud 注册的）
    if serverLoadCallback_ then
        serverLoadCallback_(player, source)
        serverLoadCallback_ = nil
    end

    -- 也触发 loadCallback_（Save.Load 注册的）
    if loadCallback_ then
        loadCallback_(player, source)
        loadCallback_ = nil
    end
end

--- 服务端保存结果回调（由 Client.lua 在收到 SAVE_RESULT 时调用）
---@param success boolean
---@param errorMsg string|nil
---@param signature string|nil 服务端返回的存档签名
function Save.OnServerSaveResult(success, errorMsg, signature)
    if success then
        print("[SaveSystem] Server save OK")
        -- 存储服务端签名用于下次保存验证
        if signature and #signature > 0 then
            lastSignature_ = signature
        end
    else
        print("[SaveSystem] Server save failed: " .. tostring(errorMsg))
    end

    if serverSaveCallback_ then
        serverSaveCallback_(success, errorMsg)
        serverSaveCallback_ = nil
    end
end

--- 是否有本地存档文件
---@return boolean
function Save.HasLocalSave()
    return fileSystem:FileExists(LOCAL_FILE)
end

--- 重置状态（登出/切号时调用）
function Save.Reset()
    dirty_ = false
    loaded_ = false
    loading_ = false
    lastSaveHash_ = ""
    lastSignature_ = ""
    autoSaveTimer_ = 0
    loadCallback_ = nil
    loadTimer_ = 0
    serverLoadCallback_ = nil
    serverSaveCallback_ = nil
end

return Save

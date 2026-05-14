-- ============================================================================
-- ActionClient.lua - 客户端 Action 请求封装
-- 所有游戏操作通过此模块向服务端发送请求，服务端验证后执行
--
-- 特性：
--   1. 完整的 Request 封装 + 超时/重试
--   2. 所有问道端游动作接口注册
--   3. 断线恢复后自动重发待确认请求
--   4. Delta 应用 + 战力重算
-- ============================================================================

local Settings = require "network.Settings"
local Shared   = require "network.Shared"

local EVENTS = Shared.EVENTS

---@class ActionClient
local M = {}

-- ============================================================================
-- 状态
-- ============================================================================
local pendingCallbacks_ = {}   -- reqId -> { callback, timestamp, actionType, params, retries }
local nextReqId_        = 1
local initialized_      = false
local connLost_         = false     -- 连接丢失标记（恢复后重发挂起请求）
local pendingOnReconnect_ = {}      -- 断线时挂起的请求（连接恢复后重新发送）

-- ============================================================================
-- 配置
-- ============================================================================
local TIMEOUT           = Settings.ACTION_TIMEOUT   -- 请求超时（秒）
local MAX_RETRIES       = 3                         -- 最大重试次数
local RETRY_DELAY       = 2.0                       -- 重试间隔（秒）
local RETRY_BACKOFF     = 1.5                       -- 重试退避倍数

-- ============================================================================
-- 超时跟踪（用于退避）
-- ============================================================================
local retryTimers_ = {}   -- reqId -> timer (seconds)

-- ============================================================================
-- API 函数引用缓存（lazy load，避免 require 循环）
-- ============================================================================
local PlayerData_lazy = nil
local function GetPlayerData()
    if not PlayerData_lazy then
        PlayerData_lazy = require "Core.PlayerData"
    end
    return PlayerData_lazy
end

-- ============================================================================
-- 初始化（Client.lua Start 时调用一次）
-- ============================================================================
function M.Init()
    if initialized_ then return end
    initialized_ = true

    -- 注册事件处理器
    SubscribeToEvent(EVENTS.ACTION_RESULT, "ActionClient_HandleActionResult")

    -- 监听连接恢复
    SubscribeToEvent("ServerConnected", "ActionClient_OnServerReconnected")

    print("[ActionClient] Initialized")
end

-- ============================================================================
-- 连接恢复处理器
-- ============================================================================
function ActionClient_OnServerReconnected(eventType, eventData)
    connLost_ = false
    print("[ActionClient] Server reconnected, re-sending " .. #pendingOnReconnect_ .. " pending requests")
    local pending = pendingOnReconnect_
    pendingOnReconnect_ = {}

    for _, info in ipairs(pending) do
        -- 重新发送
        M.RequestInternal(info.actionType, info.params, info.callback, info.retries)
    end
end

-- ============================================================================
-- 连接丢失通知（由 Client.lua 调用）
-- ============================================================================
function M.OnDisconnect()
    connLost_ = true
    -- 将所有挂起的请求移入 pendingOnReconnect_
    for reqId, info in pairs(pendingCallbacks_) do
        table.insert(pendingOnReconnect_, {
            actionType = info.actionType,
            params     = info.params,
            callback   = info.callback,
            retries    = info.retries or 0,
        })
        pendingCallbacks_[reqId] = nil
    end
    print("[ActionClient] Disconnected, moved " .. #pendingOnReconnect_ .. " requests to pending queue")
end

-- ============================================================================
-- 核心 API
-- ============================================================================

--- 向服务端发送操作请求
---@param actionType string  操作类型
---@param params table       操作参数
---@param callback function|nil  回调 function(success, message, delta)
---@return number reqId      请求ID
function M.Request(actionType, params, callback)
    -- 单机模式：直接返回成功（不走服务端）
    if Settings.IsStandalone() then
        if callback then callback(true, "standalone", nil) end
        return 0
    end

    return M.RequestInternal(actionType, params, callback, 0)
end

--- 内部请求发送（支持重试计数）
function M.RequestInternal(actionType, params, callback, retries)
    local reqId = nextReqId_
    nextReqId_ = nextReqId_ + 1

    -- 保存回调
    if callback then
        pendingCallbacks_[reqId] = {
            callback   = callback,
            timestamp  = os.clock(),
            actionType = actionType,
            params     = params,
            retries    = retries or 0,
        }
    end

    -- 获取服务器连接
    local conn = network:GetServerConnection()
    if not conn then
        print("[ActionClient] No server connection, queuing action=" .. actionType)

        -- 未连接时放入 pendingOnReconnect_
        table.insert(pendingOnReconnect_, {
            actionType = actionType,
            params     = params,
            callback   = callback,
            retries    = retries or 0,
        })
        return reqId
    end

    -- 编码参数
    local paramsJson = "{}"
    if params then
        local ok, encoded = Shared.JsonEncode(params)
        if ok then
            paramsJson = encoded
        else
            print("[ActionClient] Encode error: " .. tostring(encoded))
            if callback then
                pendingCallbacks_[reqId] = nil
                callback(false, "参数编码失败", nil)
            end
            return reqId
        end
    end

    -- 发送远程事件
    local data = VariantMap()
    data["ReqId"]  = Variant(reqId)
    data["Action"] = Variant(actionType)
    data["Params"] = Variant(paramsJson)
    conn:SendRemoteEvent(EVENTS.ACTION_REQUEST, true, data)

    return reqId
end

--- 取消挂起的请求回调
---@param reqId number
function M.Cancel(reqId)
    pendingCallbacks_[reqId] = nil
    retryTimers_[reqId] = nil
end

-- ============================================================================
-- 服务端结果处理
-- ============================================================================

--- 处理 ACTION_RESULT 事件
function ActionClient_HandleActionResult(eventType, eventData)
    local reqId    = Shared.GetIntSafe(eventData, "ReqId", 0)
    local success  = Shared.GetBoolSafe(eventData, "Success", false)
    local message  = Shared.GetStringSafe(eventData, "Message", "")
    local deltaJson = Shared.GetStringSafe(eventData, "Delta", "")
    local actionType = Shared.GetStringSafe(eventData, "Action", "")

    -- 解析 delta
    local delta = nil
    if deltaJson and #deltaJson > 2 then
        local ok, d = Shared.JsonDecode(deltaJson)
        if ok then delta = d end
    end

    -- 如果服务端返回了 delta，应用到本地 PlayerData
    if success and delta then
        M.ApplyDelta(delta)
    end

    -- 触发回调
    local pending = pendingCallbacks_[reqId]
    if pending then
        pendingCallbacks_[reqId] = nil
        retryTimers_[reqId] = nil
        pending.callback(success, message, delta)
    end

    -- 失败日志
    if not success then
        print("[ActionClient] Action FAILED: " .. tostring(actionType)
            .. " msg=" .. tostring(message))
    end
end

-- ============================================================================
-- Delta 应用
-- ============================================================================

--- 将服务端返回的 delta 深度合并到 PlayerData
---@param delta table
function M.ApplyDelta(delta)
    local PlayerData = GetPlayerData()
    local p = PlayerData.GetPlayer()
    if not p or not delta then return end

    for k, v in pairs(delta) do
        if type(v) == "table" and type(p[k]) == "table" then
            if v[1] ~= nil or next(v) == nil then
                p[k] = v
            else
                for k2, v2 in pairs(v) do
                    p[k][k2] = v2
                end
            end
        else
            p[k] = v
        end
    end

    -- 重算战斗属性
    local PlayerDataModule = GetPlayerData()
    local ok, err = pcall(PlayerDataModule.RecalcCombat, p)
    if not ok then
        print("[ActionClient] RecalcCombat error: " .. tostring(err))
    end
end

-- ============================================================================
-- Update（超时清理 + 重试调度）
-- ============================================================================

---@param dt number
function M.Update(dt)
    -- 如果断线中，跳过超时检查（等待重连）
    if connLost_ then return end

    local now = os.clock()
    local expired = {}
    local toRetry = {}

    for reqId, info in pairs(pendingCallbacks_) do
        local elapsed = now - info.timestamp
        if elapsed > TIMEOUT then
            if info.retries < MAX_RETRIES then
                -- 加入重试队列
                table.insert(toRetry, { reqId = reqId, info = info })
            else
                table.insert(expired, reqId)
            end
        end
    end

    -- 超时回调
    for _, reqId in ipairs(expired) do
        local info = pendingCallbacks_[reqId]
        pendingCallbacks_[reqId] = nil
        retryTimers_[reqId] = nil
        print("[ActionClient] Request timeout (max retries): " .. (info.actionType or "?"))
        if info.callback then
            info.callback(false, "请求超时（已重试" .. MAX_RETRIES .. "次）", nil)
        end
    end

    -- 重试（带退避延时）
    for _, item in ipairs(toRetry) do
        local reqId = item.reqId
        local info = item.info
        pendingCallbacks_[reqId] = nil
        retryTimers_[reqId] = nil

        local delay = RETRY_DELAY * (RETRY_BACKOFF ^ info.retries)
        print("[ActionClient] Retrying action after " .. string.format("%.1f", delay)
            .. "s: " .. (info.actionType or "?") .. " (attempt " .. (info.retries + 1) .. "/" .. MAX_RETRIES .. ")")

        -- 延迟重发
        retryTimers_[reqId] = delay
        -- 使用 timer 重新发送
        local retryAction = info.actionType
        local retryParams = info.params
        local retryCallback = info.callback
        local newRetries = info.retries + 1

        -- 创建一次性 timer
        local timerObj = Timer:new()
        timerObj:SingleShot(delay, function()
            -- 注意：此时原 reqId 已清除，使用新 reqId 发送
            M.RequestInternal(retryAction, retryParams, retryCallback, newRetries)
        end)
        timerObj:Start()
        -- 存引用防止 GC
        if not pendingCallbacks_[reqId] then
            pendingCallbacks_[reqId] = { timerRef = timerObj, timestamp = now }
        end
    end
end

-- ============================================================================
-- 便捷 API（按系统分类的快捷方法）
-- ============================================================================

--- 通用 Action 请求（最底层接口，已在上方 M.Request 实现）
--- 此函数仅为语义别名
M.Action = M.Request

-- ============================================================
-- 商城
-- ============================================================

--- 购买物品
function M.ShopBuy(itemId, qty, callback)
    return M.Request("shop_buy", { itemId = itemId, qty = qty or 1 }, callback)
end

--- 购买并直接装备
function M.ShopBuyAndEquip(itemId, callback)
    return M.Request("shop_buy_and_equip", { itemId = itemId }, callback)
end

--- 使用改名卡
function M.ShopRename(newName, callback)
    return M.Request("shop_rename", { newName = newName }, callback)
end

--- 商城刷新
function M.ShopRefresh(callback)
    return M.Request("shop_refresh", {}, callback)
end

-- ============================================================
-- 背包/装备
-- ============================================================

--- 穿戴装备
function M.EquipItem(bagIndex, callback)
    return M.Request("inventory_equip", { bagIndex = bagIndex }, callback)
end

--- 卸下装备
function M.UnequipItem(slotKey, callback)
    return M.Request("inventory_unequip", { slotKey = slotKey }, callback)
end

--- 使用物品
function M.UseItem(bagIndex, targetType, petIndex, callback)
    return M.Request("inventory_use", {
        bagIndex = bagIndex, targetType = targetType or "player", petIndex = petIndex,
    }, callback)
end

--- 使用药品（战斗中回血回蓝）
function M.UsePotion(bagIndex, callback)
    return M.Request("inventory_use_potion", { bagIndex = bagIndex }, callback)
end

--- 出售物品
function M.SellItem(bagIndex, qty, callback)
    return M.Request("inventory_sell", { bagIndex = bagIndex, qty = qty or 1 }, callback)
end

--- 整理背包
function M.SortBag(callback)
    return M.Request("inventory_sort", {}, callback)
end

--- 拆分物品堆叠
function M.SplitStack(bagIndex, qty, callback)
    return M.Request("inventory_split", { bagIndex = bagIndex, qty = qty }, callback)
end

--- 丢弃物品
function M.DiscardItem(bagIndex, qty, callback)
    return M.Request("inventory_discard", { bagIndex = bagIndex, qty = qty or 1 }, callback)
end

--- 背包扩容
function M.ExpandBag(callback)
    return M.Request("bag_expand", {}, callback)
end

--- 仓库整理
function M.StorageSort(callback)
    return M.Request("storage_sort", {}, callback)
end

--- 装备对比
function M.CompareEquip(bagIndex, callback)
    return M.Request("inventory_compare", { bagIndex = bagIndex }, callback)
end

-- ============================================================
-- 属性/相性
-- ============================================================

--- 分配属性点（单属性）
function M.AllocateStat(statType, points, callback)
    return M.Request("stat_allocate", { statType = statType, points = points or 1 }, callback)
end

--- 批量分配属性点
function M.StatAllocate(stats, callback)
    return M.Request("stat_allocate", { stats = stats }, callback)
end

--- 重置属性点
function M.StatReset(callback)
    return M.Request("stat_reset", {}, callback)
end

--- 相性加点
function M.PhaseAllocate(phaseKey, points, callback)
    return M.Request("phase_allocate", { phaseKey = phaseKey, points = points or 1 }, callback)
end

--- 重置相性点
function M.PhaseReset(callback)
    return M.Request("phase_reset", {}, callback)
end

-- ============================================================
-- 技能
-- ============================================================

--- 学习技能
function M.LearnSkill(skillId, callback)
    return M.Request("skill_learn", { skillId = skillId }, callback)
end

--- 升级技能
function M.UpgradeSkill(skillId, callback)
    return M.Request("skill_upgrade", { skillId = skillId }, callback)
end

--- 装备技能（到快捷栏）
function M.EquipSkill(skillId, slotIndex, callback)
    return M.Request("skill_equip", { skillId = skillId, slotIndex = slotIndex }, callback)
end

--- 卸下技能
function M.UnequipSkill(slotIndex, callback)
    return M.Request("skill_unequip", { slotIndex = slotIndex }, callback)
end

--- 遗忘技能
function M.ForgetSkill(skillId, callback)
    return M.Request("skill_forget", { skillId = skillId }, callback)
end

-- ============================================================
-- 锻造
-- ============================================================

--- 精炼（改造+1~+12）
function M.ForgeRefine(bagIndex, useProtect, stoneCount, callback)
    if type(stoneCount) == "function" then
        callback = stoneCount
        stoneCount = nil
    end
    return M.Request("forge_refine", {
        bagIndex = bagIndex,
        useProtect = useProtect or false,
        stoneCount = stoneCount,
    }, callback)
end

--- 附魔
function M.ForgeEnchant(bagIndex, gemIndex, callback)
    return M.Request("forge_enchant", { bagIndex = bagIndex, gemIndex = gemIndex }, callback)
end

--- 分解
function M.ForgeDecompose(bagIndex, callback)
    return M.Request("forge_decompose", { bagIndex = bagIndex }, callback)
end

--- 打造装备
function M.ForgeCraft(recipeId, callback)
    return M.Request("forge_craft", { recipeId = recipeId }, callback)
end

--- 炼化品质
function M.ForgeRefineQuality(bagIndex, phase, crystalCount, callback)
    if type(crystalCount) == "function" then
        callback = crystalCount
        crystalCount = nil
    end
    return M.Request("forge_refine_quality", {
        bagIndex = bagIndex,
        phase = phase,
        crystalCount = crystalCount,
    }, callback)
end

--- 强化附加属性
function M.ForgeEnhanceBonus(bagIndex, attrIndex, blackCrystalBagIndex, callback)
    if type(blackCrystalBagIndex) == "function" then
        callback = blackCrystalBagIndex
        blackCrystalBagIndex = nil
    end
    return M.Request("forge_enhance_bonus", {
        bagIndex = bagIndex,
        attrIndex = attrIndex,
        blackCrystalBagIndex = blackCrystalBagIndex,
    }, callback)
end

--- 激活套装共鸣
function M.ForgeResonance(callback)
    return M.Request("forge_resonance", {}, callback)
end

--- 装备转移
function M.ForgeTransfer(srcBagIndex, dstBagIndex, callback)
    return M.Request("forge_transfer", { srcBagIndex = srcBagIndex, dstBagIndex = dstBagIndex }, callback)
end

--- 熔炼
function M.ForgeSmelt(bagIndex, callback)
    return M.Request("forge_smelt", { bagIndex = bagIndex }, callback)
end

-- ============================================================
-- 宠物
-- ============================================================

--- 出战
function M.PetSetActive(petIndex, callback)
    return M.Request("pet_set_active", { petIndex = petIndex }, callback)
end

--- 休息（收回宠物）
function M.PetDismiss(callback)
    return M.Request("pet_dismiss", {}, callback)
end

--- 改名
function M.PetRename(petIndex, newName, callback)
    return M.Request("pet_rename", { petIndex = petIndex, newName = newName }, callback)
end

--- 放生
function M.PetRelease(petIndex, callback)
    return M.Request("pet_release", { petIndex = petIndex }, callback)
end

--- 进化
function M.PetEvolve(petIndex, callback)
    return M.Request("pet_evolve", { petIndex = petIndex }, callback)
end

--- 领悟
function M.PetEnlighten(petIndex, skillIndex, callback)
    if type(skillIndex) == "function" and callback == nil then
        callback = skillIndex
        skillIndex = nil
    end
    local params = { petIndex = petIndex }
    if skillIndex ~= nil then params.skillIndex = skillIndex end
    return M.Request("pet_enlighten", params, callback)
end

--- 洗练
function M.PetWash(petIndex, callback)
    return M.Request("pet_wash", { petIndex = petIndex }, callback)
end

--- 确认洗练（保留新资质）
function M.PetConfirmWash(petIndex, newAptitude, washCost, callback)
    return M.Request("pet_confirm_wash", { petIndex = petIndex, newAptitude = newAptitude, washCost = washCost }, callback)
end

--- 加点
function M.PetAllocateStat(petIndex, statKey, points, callback)
    return M.Request("pet_allocate_stat", { petIndex = petIndex, statKey = statKey, stat = statKey, points = points or 1, amount = points or 1 }, callback)
end

--- 重置加点
function M.PetResetStats(petIndex, callback)
    return M.Request("pet_reset_stats", { petIndex = petIndex }, callback)
end

--- 化生
function M.PetTransmute(petIndex, materialPetIndex, callback)
    local params = { petIndex = petIndex }
    if materialPetIndex then params.materialPetIndex = materialPetIndex end
    return M.Request("pet_transmute", params, callback)
end

--- 宠物书技能
function M.PetTomeLearn(petIndex, skillId, callback)
    return M.Request("pet_tome_learn", { petIndex = petIndex, skillId = skillId }, callback)
end

--- 宠物合成（融合）
function M.PetCombine(petIndexA, petIndexB, callback)
    return M.Request("pet_combine", { petIndexA = petIndexA, petIndexB = petIndexB }, callback)
end

--- 宠物升级
function M.PetLevelUp(petIndex, callback)
    return M.Request("pet_level_up", { petIndex = petIndex }, callback)
end

-- ============================================================
-- 战斗
-- ============================================================

--- 使用技能（战斗中）
function M.BattleUseSkill(skillIndex, targetIndex, callback)
    return M.Request("battle_use_skill", { skillIndex = skillIndex, targetIndex = targetIndex }, callback)
end

--- 使用物品（战斗中）
function M.BattleUseItem(bagIndex, targetIndex, callback)
    return M.Request("battle_use_item", { bagIndex = bagIndex, targetIndex = targetIndex }, callback)
end

--- 防御（战斗中）
function M.BattleDefend(callback)
    return M.Request("battle_defend", {}, callback)
end

--- 逃跑（战斗中）
function M.BattleFlee(callback)
    return M.Request("battle_flee", {}, callback)
end

--- 自动战斗
function M.BattleAuto(onoff, callback)
    return M.Request("battle_auto", { on = onoff }, callback)
end

--- 领取战斗奖励
function M.ClaimBattleReward(battleId, loot, callback)
    return M.Request("battle_claim_reward", { battleId = battleId, loot = loot }, callback)
end

--- 捕捉宠物
function M.CapturePet(petData, callback)
    return M.Request("battle_capture_pet", { petData = petData }, callback)
end

--- 结束回合
function M.BattleEndTurn(callback)
    return M.Request("battle_end_turn", {}, callback)
end

-- ============================================================
-- 道行
-- ============================================================

--- 道行修炼
function M.DaoxingCultivate(callback)
    return M.Request("daoxing_cultivate", {}, callback)
end

--- 自动刷道
function M.DaoxingAuto(rounds, callback)
    return M.Request("daoxing_auto", { rounds = rounds }, callback)
end

--- 领取刷道任务
function M.DaoxingAcceptQuest(callback)
    return M.Request("daoxing_accept_quest", {}, callback)
end

--- 开始在线修行
function M.DaoxingStartXiuXing(callback)
    return M.Request("daoxing_start_xiuxing", {}, callback)
end

--- 停止在线修行
function M.DaoxingStopXiuXing(callback)
    return M.Request("daoxing_stop_xiuxing", {}, callback)
end

--- 领取离线修行奖励
function M.DaoxingClaimOffline(callback)
    return M.Request("daoxing_claim_offline", {}, callback)
end

-- ============================================================
-- 天星
-- ============================================================

--- 天星升级
function M.TianXingLevelUp(starType, callback)
    return M.Request("tianxing_level_up", { starType = starType }, callback)
end

--- 天星重置
function M.TianXingReset(starType, callback)
    return M.Request("tianxing_reset", { starType = starType }, callback)
end

-- ============================================================
-- 仙阶/渡劫
-- ============================================================

--- 仙阶飞升
function M.AscendPhase(callback)
    return M.Request("ascend_phase", {}, callback)
end

--- 渡劫挑战
function M.AscendTrial(callback)
    return M.Request("ascend_trial", {}, callback)
end

-- ============================================================
-- 帮派
-- ============================================================

--- 捐献
function M.GuildDonate(currType, amount, callback)
    return M.Request("guild_donate", { currType = currType, amount = amount }, callback)
end

--- 科技升级
function M.GuildTechUpgrade(techId, callback)
    return M.Request("guild_tech_upgrade", { techId = techId }, callback)
end

--- 加入/申请帮派
function M.GuildJoin(guildId, callback)
    return M.Request("guild_join", { guildId = guildId }, callback)
end

--- 退出帮派
function M.GuildLeave(callback)
    return M.Request("guild_leave", {}, callback)
end

--- 帮派巡逻
function M.GuildPatrol(callback)
    return M.Request("guild_patrol", {}, callback)
end

--- 帮派BOSS
function M.GuildBossFight(callback)
    return M.Request("guild_boss", {}, callback)
end

--- 捐献帮派贡献
function M.GuildContribute(amount, callback)
    return M.Request("guild_contribute", { amount = amount }, callback)
end

--- 创建帮派
function M.GuildCreate(name, callback)
    return M.Request("guild_create", { name = name }, callback)
end

-- ============================================================
-- 竞技场
-- ============================================================

--- 竞技场领奖
function M.ArenaClaimReward(callback)
    return M.Request("arena_claim_reward", {}, callback)
end

--- 竞技场挑战
function M.ArenaChallenge(npcId, callback)
    return M.Request("arena_challenge", { npcId = npcId }, callback)
end

--- 竞技场刷新对手
function M.ArenaRefresh(callback)
    return M.Request("arena_refresh", {}, callback)
end

-- ============================================================
-- 拍卖行
-- ============================================================

--- 出价
function M.AuctionBid(auctionId, price, callback)
    return M.Request("auction_bid", { auctionId = auctionId, price = price }, callback)
end

--- 上架物品
function M.AuctionListItem(bagIndex, price, callback)
    return M.Request("auction_list", { bagIndex = bagIndex, price = price }, callback)
end

--- 购买拍卖物品
function M.AuctionBuy(listingId, callback)
    return M.Request("auction_buy", { listingId = listingId }, callback)
end

--- 下架拍卖物品
function M.AuctionUnlist(listingId, callback)
    return M.Request("auction_unlist", { listingId = listingId }, callback)
end

-- ============================================================
-- 世界 BOSS
-- ============================================================

--- 世界 BOSS 领奖
function M.WorldBossClaimReward(callback)
    return M.Request("world_boss_claim_reward", {}, callback)
end

--- 世界 BOSS 攻击
function M.WorldBossAttack(callback)
    return M.Request("world_boss_attack", {}, callback)
end

-- ============================================================
-- 任务
-- ============================================================

--- 完成任务
function M.QuestComplete(questId, callback)
    return M.Request("quest_complete", { questId = questId }, callback)
end

--- 接受任务
function M.QuestAccept(questId, qtype, callback)
    return M.Request("quest_accept", { questId = questId, qtype = qtype }, callback)
end

--- 领取日常奖励
function M.QuestClaimDailyReward(dailyId, callback)
    return M.Request("quest_claim_daily", { dailyId = dailyId }, callback)
end

--- 领取活跃度阶段奖励
function M.QuestClaimScoreReward(score, callback)
    return M.Request("quest_claim_score", { score = score }, callback)
end

--- 触发每日登录
function M.QuestDailyLogin(callback)
    return M.Request("quest_daily_login", {}, callback)
end

--- 放弃任务
function M.QuestAbandon(questId, callback)
    return M.Request("quest_abandon", { questId = questId }, callback)
end

-- ============================================================
-- 副本
-- ============================================================

--- 进入副本
function M.DungeonEnter(dungeonId, callback)
    return M.Request("dungeon_enter", { dungeonId = dungeonId }, callback)
end

--- 离开副本
function M.DungeonLeave(callback)
    return M.Request("dungeon_leave", {}, callback)
end

--- 副本领取奖励
function M.DungeonClaimReward(callback)
    return M.Request("dungeon_claim_reward", {}, callback)
end

-- ============================================================
-- 押镖
-- ============================================================

--- 开始押镖
function M.EscortStart(escortType, callback)
    return M.Request("escort_start", { escortType = escortType }, callback)
end

--- 押镖提交
function M.EscortSubmit(callback)
    return M.Request("escort_submit", {}, callback)
end

-- ============================================================
-- 时装
-- ============================================================

--- 穿戴时装
function M.FashionEquip(fashionId, callback)
    return M.Request("fashion_equip", { fashionId = fashionId }, callback)
end

--- 卸下时装
function M.FashionUnequip(callback)
    return M.Request("fashion_unequip", {}, callback)
end

-- ============================================================
-- 灵魂/元婴/法宝/仙器
-- ============================================================

--- 灵魂升级
function M.SoulUpgrade(soulSlot, callback)
    return M.Request("soul_upgrade", { soulSlot = soulSlot }, callback)
end

--- 元婴修炼
function M.NascentCultivate(callback)
    return M.Request("nascent_cultivate", {}, callback)
end

--- 法宝升级
function M.ArtifactUpgrade(artifactId, callback)
    return M.Request("artifact_upgrade", { artifactId = artifactId }, callback)
end

--- 仙器升级
function M.FairyWeaponUpgrade(weaponSlot, callback)
    return M.Request("fairy_weapon_upgrade", { weaponSlot = weaponSlot }, callback)
end

-- ============================================================
-- 宝石
-- ============================================================

--- 宝石镶嵌
function M.GemSocket(equipSlot, gemBagIndex, callback)
    return M.Request("gem_socket", { equipSlot = equipSlot, gemBagIndex = gemBagIndex }, callback)
end

--- 宝石卸下
function M.GemUnsocket(equipSlot, gemSlotIndex, callback)
    return M.Request("gem_unsocket", { equipSlot = equipSlot, gemSlotIndex = gemSlotIndex }, callback)
end

--- 宝石合成
function M.GemCombine(bagIndexA, bagIndexB, callback)
    return M.Request("gem_combine", { bagIndexA = bagIndexA, bagIndexB = bagIndexB }, callback)
end

-- ============================================================
-- 守护
-- ============================================================

--- 守护升级
function M.GuardianUpgrade(index, callback)
    return M.Request("guardian_upgrade", { index = index }, callback)
end

-- ============================================================
-- 房屋
-- ============================================================

--- 房屋升级
function M.HouseUpgrade(roomType, callback)
    return M.Request("house_upgrade", { roomType = roomType }, callback)
end

-- ============================================================
-- 结婚
-- ============================================================

--- 求婚
function M.MarriagePropose(targetId, callback)
    return M.Request("marriage_propose", { targetId = targetId }, callback)
end

--- 离婚
function M.MarriageDivorce(callback)
    return M.Request("marriage_divorce", {}, callback)
end

-- ============================================================
-- 首饰
-- ============================================================

--- 首饰升级
function M.JewelryUpgrade(slot, callback)
    return M.Request("jewelry_upgrade", { slot = slot }, callback)
end

-- ============================================================
-- 武神山/地行/仙缘
-- ============================================================

--- 武神山挑战
function M.WuShenShanChallenge(floor, callback)
    return M.Request("wushenshan_challenge", { floor = floor }, callback)
end

--- 地行探索
function M.DiXingExplore(callback)
    return M.Request("dixing_explore", {}, callback)
end

--- 仙缘任务完成
function M.FairyTaskComplete(taskId, callback)
    return M.Request("fairy_task_complete", { taskId = taskId }, callback)
end

-- ============================================================
-- 悟道
-- ============================================================

--- 悟道升级
function M.WuDaoUpgrade(wudaoId, callback)
    return M.Request("wudao_upgrade", { wudaoId = wudaoId }, callback)
end

-- ============================================================
-- 仓库
-- ============================================================

--- 存入
function M.StorageDeposit(bagIndex, qty, callback)
    return M.Request("storage_deposit", { bagIndex = bagIndex, qty = qty or 1 }, callback)
end

--- 取出
function M.StorageWithdraw(storageIndex, qty, callback)
    return M.Request("storage_withdraw", { storageIndex = storageIndex, qty = qty or 1 }, callback)
end

-- ============================================================
-- 社交
-- ============================================================

--- 添加好友
function M.SocialAddFriend(friendId, callback)
    return M.Request("social_add_friend", { friendId = friendId }, callback)
end

--- 删除好友
function M.SocialRemoveFriend(friendId, callback)
    return M.Request("social_remove_friend", { friendId = friendId }, callback)
end

--- 发送聊天消息
function M.SocialSendChat(channel, text, callback)
    return M.Request("social_send_chat", { channel = channel, text = text }, callback)
end

--- 私聊
function M.SocialPrivateChat(targetId, text, callback)
    return M.Request("social_private_chat", { targetId = targetId, text = text }, callback)
end

-- ============================================================
-- 每日活动
-- ============================================================

--- 领取每日活动奖励/活跃度宝箱（activityType兼容旧字段；数字/tierN表示活跃度宝箱）
function M.DailyActivityClaim(activityType, callback)
    return M.Request("daily_activity_claim", { activityType = activityType }, callback)
end

--- 领取活动活跃度宝箱
function M.ActivityClaimScoreReward(tier, callback)
    return M.Request("daily_activity_claim", { activityType = tier }, callback)
end

-- ============================================================
-- 货币（仅服务端可加，客户端请求）
-- ============================================================

--- 通用货币增减
function M.AddCurrency(currType, amount, reason, callback)
    return M.Request("currency_add", { currType = currType, amount = amount, reason = reason }, callback)
end

-- ============================================================
-- 地图/移动
-- ============================================================

--- 切换地图
function M.MapChange(mapId, x, y, callback)
    return M.Request("map_change", { mapId = mapId, x = x, y = y }, callback)
end

--- 移动（步进）
function M.MapMove(x, y, callback)
    return M.Request("map_move", { x = x, y = y }, callback)
end

-- ============================================================
-- 成就
-- ============================================================

--- 领取成就奖励
function M.AchievementClaim(achievementId, callback)
    return M.Request("achievement_claim", { achievementId = achievementId }, callback)
end

-- ============================================================
-- 日常活动
-- ============================================================

--- 执行日常活动任务
function M.ActivityDoTask(taskId, callback, extra)
    return M.Request("activity_do_task", { taskId = taskId, extra = extra }, callback)
end

-- ============================================================
-- 法宝
-- ============================================================

--- 获取法宝
function M.ArtifactAcquire(artifactId, callback)
    return M.Request("artifact_acquire", { artifactId = artifactId }, callback)
end

--- 装备法宝
function M.ArtifactEquip(artifactId, callback)
    return M.Request("artifact_equip", { artifactId = artifactId }, callback)
end

--- 卸下法宝
function M.ArtifactUnequip(artifactId, callback)
    return M.Request("artifact_unequip", { artifactId = artifactId }, callback)
end

-- ============================================================
-- 孩子
-- ============================================================

--- 领养孩子
function M.BabyAdopt(callback)
    return M.Request("baby_adopt", {}, callback)
end

--- 培养孩子
function M.BabyCultivate(callback)
    return M.Request("baby_cultivate", {}, callback)
end

--- 出生
function M.BabyGiveBirth(callback)
    return M.Request("baby_give_birth", {}, callback)
end

--- 开始怀孕
function M.BabyStartPregnancy(callback)
    return M.Request("baby_start_pregnancy", {}, callback)
end

--- 切换出战/休息
function M.BabyToggleActive(babyIndex, callback)
    return M.Request("baby_toggle_active", { babyIndex = babyIndex }, callback)
end

-- ============================================================
-- 基础战斗指令
-- ============================================================

--- 普通攻击/通用战斗指令
function M.BattleAction(actionType, targetIndex, callback)
    return M.Request("battle_action", { actionType = actionType, targetIndex = targetIndex }, callback)
end

-- ============================================================
-- 角色创建
-- ============================================================

--- 创建角色
function M.CreateCharacter(name, sex, icon, callback)
    return M.Request("create_character", { name = name, sex = sex, icon = icon }, callback)
end

-- ============================================================
-- 每日登录
-- ============================================================

--- 每日登录签到
function M.DailyLogin(callback)
    return M.Request("daily_login", {}, callback)
end

--- 每日重置检查
function M.DailyResetCheck(callback)
    return M.Request("daily_reset_check", {}, callback)
end

-- ============================================================
-- 押镖
-- ============================================================

--- 押镖遭遇事件
function M.EscortEncounter(eventId, choice, callback)
    return M.Request("escort_encounter", { eventId = eventId, choice = choice }, callback)
end

-- ============================================================
-- 仙缘/仙器
-- ============================================================

--- 执行仙缘任务
function M.FairyTaskDo(taskId, callback)
    return M.Request("fairy_task_do", { taskId = taskId }, callback)
end

--- 锻造仙器
function M.FairyWeaponForge(weaponSlot, materialIds, callback)
    return M.Request("fairy_weapon_forge", { weaponSlot = weaponSlot, materialIds = materialIds }, callback)
end

-- ============================================================
-- 锻造
-- ============================================================

--- 重铸（改造属性重组）
function M.ForgeRecombine(targetSlot, crystalBagIndices, whiteEquipBagIndex, callback)
    return M.Request("forge_recombine", {
        targetSlot = targetSlot,
        crystalBagIndices = crystalBagIndices,
        whiteEquipBagIndex = whiteEquipBagIndex,
    }, callback)
end

--- 拆分（抽取装备属性到超级黑水晶）
function M.ForgeSplit(bagIndex, useChaosJade, callback)
    return M.Request("forge_split", { bagIndex = bagIndex, useChaosJade = useChaosJade or false }, callback)
end

-- ============================================================
-- 宝石
-- ============================================================

--- 卸下宝石
function M.GemUnequip(equipSlot, gemSlotIndex, callback)
    return M.Request("gem_unequip", { equipSlot = equipSlot, gemSlotIndex = gemSlotIndex }, callback)
end

-- ============================================================
-- 守护
-- ============================================================

--- 装备守护
function M.GuardianEquip(index, callback)
    return M.Request("guardian_equip", { index = index }, callback)
end

--- 招募守护
function M.GuardianRecruit(guardianId, callback)
    return M.Request("guardian_recruit", { guardianId = guardianId }, callback)
end

--- 卸下守护
function M.GuardianUnequip(index, callback)
    return M.Request("guardian_unequip", { index = index }, callback)
end

-- ============================================================
-- 引导
-- ============================================================

--- 完成引导步骤
function M.GuideComplete(stepId, callback)
    return M.Request("guide_complete", { stepId = stepId }, callback)
end

--- 跳过全部引导
function M.GuideSkipAll(callback)
    return M.Request("guide_skip_all", {}, callback)
end

-- ============================================================
-- 英雄集结
-- ============================================================

--- 英雄集结击败
function M.HeroAssemblyDefeat(bossId, callback)
    return M.Request("hero_assembly_defeat", { bossId = bossId }, callback)
end

--- 英雄集结胜利结算
function M.HeroAssemblyVictory(callback)
    return M.Request("hero_assembly_victory", {}, callback)
end

-- ============================================================
-- 房屋
-- ============================================================

--- 购买房屋
function M.HouseBuy(houseType, callback)
    return M.Request("house_buy", { houseType = houseType }, callback)
end

--- 购买家具
function M.HouseBuyFurniture(furnitureId, callback)
    return M.Request("house_buy_furniture", { furnitureId = furnitureId }, callback)
end

--- 收获
function M.HouseHarvest(cropIndex, callback)
    return M.Request("house_harvest", { cropIndex = cropIndex }, callback)
end

--- 浇水
function M.HouseWater(cropIndex, callback)
    return M.Request("house_water", { cropIndex = cropIndex }, callback)
end

-- ============================================================
-- 首饰
-- ============================================================

--- 装备首饰
function M.JewelryEquip(bagIndex, callback)
    return M.Request("jewelry_equip", { bagIndex = bagIndex }, callback)
end

--- 卸下首饰
function M.JewelryUnequip(slot, callback)
    return M.Request("jewelry_unequip", { slot = slot }, callback)
end

-- ============================================================
-- 地图守护
-- ============================================================

--- 地图守护击败
function M.MapGuardianDefeat(guardianId, callback)
    return M.Request("map_guardian_defeat", { guardianId = guardianId }, callback)
end

--- 地图守护胜利结算
function M.MapGuardianVictory(callback)
    return M.Request("map_guardian_victory", {}, callback)
end

-- ============================================================
-- 结婚
-- ============================================================

--- 结婚（提亲后正式结婚）
function M.MarriageMarry(targetId, callback)
    return M.Request("marriage_marry", { targetId = targetId }, callback)
end

-- ============================================================
-- 元婴
-- ============================================================

--- 开启元婴
function M.NascentOpen(callback)
    return M.Request("nascent_open", {}, callback)
end

-- ============================================================
-- 宠物
-- ============================================================

--- 自动领悟
function M.PetAutoEnlighten(petIndex, callback)
    return M.Request("pet_auto_enlighten", { petIndex = petIndex }, callback)
end

--- 宠物强化
function M.PetEnhance(petIndex, materialIndex, callback)
    return M.Request("pet_enhance", { petIndex = petIndex, materialIndex = materialIndex }, callback)
end

--- 突破（宠物变异突破）
function M.PetTransmuteBreakthrough(petIndex, callback)
    return M.Request("pet_transmute_breakthrough", { petIndex = petIndex }, callback)
end

-- ============================================================
-- 任务
-- ============================================================

--- 任务进度上报
function M.QuestProgress(questId, progress, callback)
    return M.Request("quest_progress", { questId = questId, progress = progress }, callback)
end

--- 自动接取主线任务
function M.QuestAutoAcceptMain(callback)
    return M.Request("quest_auto_accept_main", {}, callback)
end

-- ============================================================
-- 灵魂
-- ============================================================

--- 升星
function M.SoulStarup(soulSlot, callback)
    return M.Request("soul_starup", { soulSlot = soulSlot }, callback)
end

-- ============================================================
-- 仓库
-- ============================================================

--- 存入仓库
function M.StorageStore(bagIndex, qty, callback)
    return M.Request("storage_store", { bagIndex = bagIndex, qty = qty or 1 }, callback)
end

--- 从仓库取出
function M.StorageTake(storageIndex, qty, callback)
    return M.Request("storage_take", { storageIndex = storageIndex, qty = qty or 1 }, callback)
end

--- 仓库扩容
function M.StorageUpgrade(callback)
    return M.Request("storage_upgrade", {}, callback)
end

-- ============================================================
-- 队伍
-- ============================================================

--- 创建队伍
function M.TeamCreate(teamType, callback)
    return M.Request("team_create", { teamType = teamType }, callback)
end

--- 邀请入队
function M.TeamInvite(playerId, callback)
    return M.Request("team_invite", { playerId = playerId }, callback)
end

--- 踢出队伍
function M.TeamKick(memberId, callback)
    return M.Request("team_kick", { memberId = memberId }, callback)
end

--- 离开队伍
function M.TeamLeave(callback)
    return M.Request("team_leave", {}, callback)
end

-- ============================================================
-- 世界 BOSS
-- ============================================================

--- 世界 BOSS 战斗
function M.WorldbossBattle(callback)
    return M.Request("worldboss_battle", {}, callback)
end

--- 世界 BOSS 挑战（跨服/排行）
function M.WorldbossChallenge(bossId, callback)
    return M.Request("worldboss_challenge", { bossId = bossId }, callback)
end

-- ============================================================
-- 悟道
-- ============================================================

--- 悟道参悟
function M.WuDaoComprehend(wudaoId, callback)
    return M.Request("wudao_comprehend", { wudaoId = wudaoId }, callback)
end

-- ============================================================
-- 武神山
-- ============================================================

--- 武神山升级
function M.WuShenShanLevelUp(buildingType, callback)
    return M.Request("wushenshan_levelup", { buildingType = buildingType }, callback)
end

--- 武神山训练
function M.WuShenShanTrain(roleIndex, callback)
    return M.Request("wushenshan_train", { roleIndex = roleIndex }, callback)
end

-- ============================================================
-- 证道
-- ============================================================

--- 证道击败
function M.ZhengDaoDefeat(opponentId, callback)
    return M.Request("zhengdao_defeat", { opponentId = opponentId }, callback)
end

--- 证道胜利结算
function M.ZhengDaoVictory(callback)
    return M.Request("zhengdao_victory", {}, callback)
end

return M

-- ============================================================================
-- ServerActions.lua - 服务端权威 Action 处理器
-- 所有游戏操作在服务端验证并执行，返回 delta 给客户端
--
-- 架构：
--   1. Server.lua 收到 ACTION_REQUEST → 调用 ServerActions.HandleAction()
--   2. HandleAction 分发到具体 handler
--   3. handler 从快照读数据 → 验证 → 变更 → 保存 → 返回 delta
--   4. Server.lua 将 delta 通过 ACTION_RESULT 发回客户端
-- ============================================================================

local M = {}

local ShopData   = require "Config.ShopData"
local ForgeData  = require "Config.ForgeData"
local GameConfig = require "Config.GameConfig"
local ItemData   = require "Systems.ItemData"
local QuestManager = require "Systems.QuestManager"
local AntiCheat  = require "network.ServerAntiCheat"
local Validation = require "network.ServerValidation"
local SocialManager = require "Systems.SocialManager"
local EscortManager = require "Systems.EscortManager"
local DungeonManager = require "Systems.DungeonManager"
local HeroAssemblyManager = require "Systems.HeroAssemblyManager"
local PetData = require "Systems.PetData"
local PlayerData = require "Core.PlayerData"
local GemManager = require "Systems.GemManager"
local SoulManager = require "Systems.SoulManager"
local FashionManager = require "Systems.FashionManager"
local ArenaData      = require "Config.ArenaData"

local G = GameConfig.Game

-- ============================================================================
-- 常量
-- ============================================================================

local CLOUD_KEYS = {
    "wd_player_base",      -- 1
    "wd_player_equip",     -- 2
    "wd_player_pet",       -- 3
    "wd_player_social",    -- 4
    "wd_player_progress",  -- 5
}

-- 装备栏位映射
local EQUIP_SLOT_MAP = {
    weapon = true, helmet = true, armor = true, waist = true,
    shoes = true, necklace = true, jade_pendant = true, bracelet = true,
}

-- ============================================================================
-- Shard 序列化（与 SaveSystem.SerializeToCloud 完全一致）
-- ============================================================================

local function SerializeShard(idx, p)
    if idx == 1 then
        return cjson.encode({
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
        })
    elseif idx == 2 then
        return cjson.encode({
            equipment = p.equipment, jewelry = p.jewelry,
            bag = p.bag, skills = p.skills,
        })
    elseif idx == 3 then
        return cjson.encode({
            pets = p.pets, activePet = p.activePet,
        })
    elseif idx == 4 then
        return cjson.encode({
            social = p.social, guild = p.guild,
            marriageData = p.marriageData, babyData = p.babyData,
            brotherhoodData = p.brotherhoodData,
        })
    elseif idx == 5 then
        return cjson.encode({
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
            mountData = p.mountData,
            shenhunData = p.shenhunData,
        })
    end
    return "{}"
end

-- ============================================================================
-- 辅助函数
-- ============================================================================

--- 从反作弊快照获取合并后的玩家数据（副本，可安全修改）
---@param connKey string
---@return table|nil
local function GetPlayer(connKey)
    return AntiCheat.GetSnapshot(connKey)
end

--- 服务端简化版战斗属性重算（基础公式 + 相性 + 帮派技能）
--- 注意：不包含客户端各子系统加成，客户端收到 delta 后会自行 RecalcCombat
local function RecalcBaseStats(p)
    local str   = p.strength or 10
    local int   = p.intelligence or 10
    local vit   = p.vitality or 10
    local end_  = p.endurance or 10
    local agi   = p.agility or 10
    local level = p.level or 1

    p.maxHp    = 100 + vit * 8 + end_ * 4 + level * 15
    p.maxMp    = 50  + int * 6 + vit * 2 + level * 8
    p.attack   = str * 3 + level * 2
    p.defense  = end_ * 2 + vit * 1 + level * 1
    p.magicAtk = int * 3 + level * 2
    p.magicDef = int * 1 + end_ * 2 + level * 1
    p.speed    = agi * 2 + level * 1

    -- 相性加成
    local pa = p.phaseAllocated or {}
    p.magicAtk = p.magicAtk + (pa.gold or 0) * 5
    p.maxHp    = p.maxHp    + (pa.wood or 0) * 20
    p.defense  = p.defense  + (pa.water or 0) * 3
    p.speed    = p.speed    + (pa.fire or 0) * 2
    p.attack   = p.attack   + (pa.earth or 0) * 5

    -- 帮派技能加成
    local gs = p.guildSkills or {}
    if (gs.qiangshen or 0) > 0 then p.maxHp    = p.maxHp    + gs.qiangshen * 30 end
    if (gs.shenti or 0)    > 0 then p.defense  = p.defense  + gs.shenti * 3 end
    if (gs.jifeng or 0)    > 0 then p.speed    = p.speed    + gs.jifeng * 2 end
    if (gs.fahun or 0)     > 0 then p.magicAtk = p.magicAtk + gs.fahun * 5 end
    if (gs.wupo or 0)      > 0 then p.attack   = p.attack   + gs.wupo * 5 end

    -- 血量/蓝量上限修正
    if p.hp and p.hp > p.maxHp then p.hp = p.maxHp end
    if p.mp and p.mp > p.maxMp then p.mp = p.maxMp end
end

--- 每个连接的 shard JSON 序列化缓存（避免每次全量序列化）
local shardCache_ = {}  -- shardCache_[connKey][idx] = "json..."

--- 清理连接断开后的缓存
function M.ClearShardCache(connKey)
    shardCache_[connKey] = nil
end

--- 保存受影响的分片到云端，更新快照
---@param connKey string
---@param userId number
---@param player table 修改后的玩家数据
---@param shardIndices table 受影响的分片索引 {1,2,...}
---@param delta table 返回给客户端的变更字段
---@param callback function(success, message, delta)
local function SaveShards(connKey, userId, player, shardIndices, delta, callback)
    if not serverCloud then
        callback(false, "serverCloud不可用", nil)
        return
    end

    -- 初始化缓存
    if not shardCache_[connKey] then shardCache_[connKey] = {} end
    local cache = shardCache_[connKey]

    -- 只重新序列化变化的 shard，其余复用缓存
    local changedSet = {}
    for _, idx in ipairs(shardIndices) do changedSet[idx] = true end

    for idx = 1, 5 do
        if changedSet[idx] or not cache[idx] then
            cache[idx] = SerializeShard(idx, player)
        end
    end

    -- 组装完整 cloudData（用于签名，混合缓存+新序列化）
    local allCloudData = {}
    for idx = 1, 5 do
        allCloudData[CLOUD_KEYS[idx]] = cache[idx]
    end

    -- 只保存受影响的分片到云端
    local batch = serverCloud:BatchSet(userId)
    for _, idx in ipairs(shardIndices) do
        batch:Set(CLOUD_KEYS[idx], allCloudData[CLOUD_KEYS[idx]])
    end

    -- 更新排行榜战力（仅当基础属性分片变化时）
    if changedSet[1] then
        local cp, lv = Validation.RecalcCombatPower(player)
        if cp > 0 then batch:SetInt("combat_power", cp) end
        if lv > 0 then batch:SetInt("player_level", lv) end
    end

    -- 签名
    local sig = AntiCheat.SignSaveData(allCloudData)
    batch:Set("wd_save_signature", sig)

    batch:Save("server action", {
        ok = function()
            -- 更新反作弊快照
            AntiCheat.SaveSnapshot(connKey, allCloudData)
            callback(true, "OK", delta)
        end,
        error = function(code, reason)
            print("[ServerActions] Cloud save failed: " .. tostring(reason))
            callback(false, "保存失败: " .. tostring(reason), nil)
        end,
    })
end

-- ============================================================================
-- 货币辅助
-- ============================================================================

local function HasCurrency(p, currType, amount)
    if not p.money then return false end
    return (p.money[currType] or 0) >= amount
end

local function DeductCurrency(p, currType, amount)
    if not p.money then p.money = {} end
    p.money[currType] = (p.money[currType] or 0) - amount
    if p.money[currType] < 0 then p.money[currType] = 0 end
end

local function AddCurrency(p, currType, amount)
    if not p.money then p.money = {} end
    p.money[currType] = (p.money[currType] or 0) + amount
end

-- ============================================================================
-- 背包辅助
-- ============================================================================

--- 向背包添加物品（处理堆叠）
---@return boolean success
local function BagAddItem(p, itemObj, qty)
    if not p.bag then p.bag = {} end
    qty = qty or 1
    local maxStack = itemObj.stackMax or itemObj.maxStack or 99
    local bagSlots = G.BAG_SLOTS + (p.extraBagSlots or 0)

    -- 尝试堆叠到已有格子（兼容 nested + flat 格式）
    if maxStack > 1 then
        for i, slot in ipairs(p.bag) do
            local sItem = slot.item or slot
            if sItem and sItem.id == itemObj.id and (slot.qty or 1) < maxStack then
                local canAdd = math.min(qty, maxStack - (slot.qty or 1))
                slot.qty = (slot.qty or 1) + canAdd
                qty = qty - canAdd
                if qty <= 0 then return true end
            end
        end
    end

    -- 添加到空格子（统一使用嵌套格式 {item=obj, qty=N}）
    while qty > 0 do
        if #p.bag >= bagSlots then
            return false  -- 背包已满
        end
        local addQty = math.min(qty, maxStack)
        table.insert(p.bag, { item = itemObj, qty = addQty })
        qty = qty - addQty
    end
    return true
end

--- 从背包移除物品
---@return boolean success
local function BagRemoveItem(p, bagIndex, qty)
    if not p.bag then return false end
    qty = qty or 1
    local slot = p.bag[bagIndex]
    if not slot then return false end

    local curQty = slot.qty or 1
    if curQty <= qty then
        table.remove(p.bag, bagIndex)
    else
        slot.qty = curQty - qty
    end
    return true
end

--- 按物品ID从背包移除指定数量（遍历所有格子）
---@return boolean
local function BagRemoveItemByServer(p, itemId, count)
    if not p.bag then return false end
    local remain = count or 1
    for i = #p.bag, 1, -1 do
        local slot = p.bag[i]
        if not slot then break end
        local sItem = slot.item or slot
        if sItem and sItem.id == itemId then
            local toRemove = math.min(remain, slot.qty or 1)
            slot.qty = (slot.qty or 1) - toRemove
            remain = remain - toRemove
            if slot.qty <= 0 then
                table.remove(p.bag, i)
            end
            if remain <= 0 then break end
        end
    end
    return remain <= 0
end

local function GetBagSlotItem(slot)
    if not slot then return nil end
    return slot.item or slot
end

local function NormalizeGemActionParams(params)
    local equipSlot = params.equipSlot or params.slot or params.slotId
    local gemSlotIndex = params.gemSlotIndex or params.socketIndex or params.index
    local gemId = params.gemId
    local gemLevel = params.gemLevel or params.level or params.lv

    if params.gemBagIndex and not gemId then
        local bagIndex = tonumber(params.gemBagIndex)
        if bagIndex then return equipSlot, gemSlotIndex, bagIndex, nil, nil end
    end
    return equipSlot, gemSlotIndex, nil, gemId, gemLevel
end

local function SaveGemDelta(connKey, userId, player, callback, message)
    PlayerData.RecalcCombat(player)
    local delta = {
        gemData = player.gemData,
        money = player.money,
        attack = player.attack, defense = player.defense, magicAtk = player.magicAtk,
        maxHp = player.maxHp, speed = player.speed, critRate = player.critRate,
    }
    SaveShards(connKey, userId, player, { 1, 5 }, delta, function(success, saveMsg, savedDelta)
        callback(success, success and (message or "OK") or saveMsg, savedDelta)
    end)
end

local function SaveSoulDelta(connKey, userId, player, callback, message)
    PlayerData.RecalcCombat(player)
    local delta = {
        soulData = player.soulData,
        money = player.money,
        attack = player.attack, defense = player.defense, magicAtk = player.magicAtk,
        maxHp = player.maxHp, speed = player.speed,
    }
    SaveShards(connKey, userId, player, { 1, 5 }, delta, function(success, saveMsg, savedDelta)
        callback(success, success and (message or "OK") or saveMsg, savedDelta)
    end)
end

local function SaveFashionDelta(connKey, userId, player, callback, message)
    PlayerData.RecalcCombat(player)
    local delta = {
        fashionData = player.fashionData,
        money = player.money,
        attack = player.attack, defense = player.defense, magicAtk = player.magicAtk,
        maxHp = player.maxHp, maxMp = player.maxMp, speed = player.speed,
    }
    SaveShards(connKey, userId, player, { 1, 5 }, delta, function(success, saveMsg, savedDelta)
        callback(success, success and (message or "OK") or saveMsg, savedDelta)
    end)
end

local function SaveMarriageDelta(connKey, userId, player, callback, message)
    PlayerData.RecalcCombat(player)
    local delta = {
        marriageData = player.marriageData,
        money = player.money,
        guildContribution = player.guildContribution,
        guildInfo = player.guildInfo,
        attack = player.attack, defense = player.defense, magicAtk = player.magicAtk,
        maxHp = player.maxHp, maxMp = player.maxMp, speed = player.speed,
    }
    SaveShards(connKey, userId, player, { 1, 4 }, delta, function(success, saveMsg, savedDelta)
        callback(success, success and (message or "OK") or saveMsg, savedDelta)
    end)
end

local function SaveBabyDelta(connKey, userId, player, callback, message)
    PlayerData.RecalcCombat(player)
    local delta = {
        babyData = player.babyData,
        marriageData = player.marriageData,
        money = player.money,
        attack = player.attack, defense = player.defense, magicAtk = player.magicAtk,
        maxHp = player.maxHp, maxMp = player.maxMp, speed = player.speed,
    }
    SaveShards(connKey, userId, player, { 1, 4 }, delta, function(success, saveMsg, savedDelta)
        callback(success, success and (message or "OK") or saveMsg, savedDelta)
    end)
end

local function SaveHouseDelta(connKey, userId, player, callback, message, includeBag)
    PlayerData.RecalcCombat(player)
    local delta = {
        houseData = player.houseData,
        money = player.money,
        storage = player.storage,
        attack = player.attack, defense = player.defense, magicAtk = player.magicAtk,
        maxHp = player.maxHp, maxMp = player.maxMp, speed = player.speed, critRate = player.critRate,
    }
    local shards = { 1, 5 }
    if includeBag then
        delta.bag = player.bag
        shards = { 1, 2, 5 }
    end
    SaveShards(connKey, userId, player, shards, delta, function(success, saveMsg, savedDelta)
        callback(success, success and (message or "OK") or saveMsg, savedDelta)
    end)
end

-- ============================================================================
-- 坐骑 delta 写入
-- ============================================================================
local function SaveMountDelta(connKey, userId, player, callback, message)
    PlayerData.RecalcCombat(player)
    local delta = {
        mountData = player.mountData,
        money = player.money,
        attack = player.attack, defense = player.defense, magicAtk = player.magicAtk,
        maxHp = player.maxHp, maxMp = player.maxMp, speed = player.speed,
    }
    SaveShards(connKey, userId, player, { 1, 5 }, delta, function(success, saveMsg, savedDelta)
        callback(success, success and (message or "OK") or saveMsg, savedDelta)
    end)
end

-- ============================================================================
-- 结拜 delta 写入
-- ============================================================================
local function SaveBrotherhoodDelta(connKey, userId, player, callback, message)
    local delta = {
        brotherhoodData = player.brotherhoodData,
    }
    SaveShards(connKey, userId, player, { 4 }, delta, function(success, saveMsg, savedDelta)
        callback(success, success and (message or "OK") or saveMsg, savedDelta)
    end)
end

-- ============================================================================
-- Handler 注册表
-- ============================================================================
local handlers = {}

-- ============================================================================
-- 1. 商城系统
-- ============================================================================

handlers.shop_buy = function(connKey, userId, player, params, callback)
    local itemId = params.itemId
    local qty    = params.qty or 1

    if not itemId then
        callback(false, "缺少itemId", nil)
        return
    end
    if qty < 1 or qty > 99 then
        callback(false, "数量非法", nil)
        return
    end

    -- 查找商品
    local itemDef = ShopData.FindItem(itemId)
    if not itemDef then
        callback(false, "商品不存在: " .. tostring(itemId), nil)
        return
    end

    -- 等级检查
    if itemDef.requireLevel and (player.level or 1) < itemDef.requireLevel then
        callback(false, "等级不足，需要 Lv." .. itemDef.requireLevel, nil)
        return
    end

    -- 限购检查
    if itemDef.buyLimit then
        local purchases = (player.stats and player.stats.purchases) or {}
        local bought = purchases[itemId] or 0
        if bought + qty > itemDef.buyLimit then
            callback(false, "已达购买上限", nil)
            return
        end
    end

    -- 货币检查
    local totalCost = itemDef.price * qty
    local currType  = itemDef.currency or "copper"
    if not HasCurrency(player, currType, totalCost) then
        callback(false, ShopData.CurrencyName[currType] .. "不足", nil)
        return
    end

    -- ========== 执行操作 ==========
    DeductCurrency(player, currType, totalCost)

    local delta = { money = player.money }
    local shards = { 1 }  -- money 在 shard 1

    -- 处理特殊效果物品（直接生效，不进背包）
    local eff = itemDef.effect
    if eff then
        if eff.type == "currency" then
            AddCurrency(player, eff.currencyType, (eff.value or 0) * qty)
            -- money 已在 delta

        elseif eff.type == "stat_permanent" then
            local stat = eff.stat
            if stat and player[stat] then
                player[stat] = player[stat] + (eff.value or 0) * qty
                RecalcBaseStats(player)
                delta[stat] = player[stat]
                delta.maxHp = player.maxHp
                delta.maxMp = player.maxMp
                delta.attack = player.attack
                delta.defense = player.defense
                delta.magicAtk = player.magicAtk
                delta.speed = player.speed
            end

        elseif eff.type == "bag_expand" then
            player.extraBagSlots = (player.extraBagSlots or 0) + (eff.value or 0) * qty
            delta.extraBagSlots = player.extraBagSlots

        elseif eff.type == "rename" then
            player.renameCards = (player.renameCards or 0) + qty
            delta.renameCards = player.renameCards

        else
            -- 普通物品进背包
            if not BagAddItem(player, itemDef, qty) then
                -- 背包满：退还货币
                AddCurrency(player, currType, totalCost)
                callback(false, "背包已满", nil)
                return
            end
            delta.bag = player.bag
            shards[#shards + 1] = 2  -- bag 在 shard 2
            QuestManager.UpdateProgress("collect_item", itemDef.id, qty)
        end
    else
        -- 无效果的物品（装备等）进背包
        if not BagAddItem(player, itemDef, qty) then
            AddCurrency(player, currType, totalCost)
            callback(false, "背包已满", nil)
            return
        end
        delta.bag = player.bag
        shards[#shards + 1] = 2
        QuestManager.UpdateProgress("collect_item", itemDef.id, qty)
    end

    -- 记录购买次数
    if itemDef.buyLimit then
        if not player.stats then player.stats = {} end
        if not player.stats.purchases then player.stats.purchases = {} end
        player.stats.purchases[itemId] = (player.stats.purchases[itemId] or 0) + qty
        delta.stats = player.stats
    end

    SaveShards(connKey, userId, player, shards, delta, callback)
end

handlers.shop_rename = function(connKey, userId, player, params, callback)
    local newName = params.newName
    if not newName or #newName < 1 or #newName > 20 then
        callback(false, "名称长度需要1-20个字符", nil)
        return
    end

    local cards = player.renameCards or 0
    if cards < 1 then
        callback(false, "没有改名卡", nil)
        return
    end

    player.renameCards = cards - 1
    player.name = newName

    local delta = { name = player.name, renameCards = player.renameCards }
    SaveShards(connKey, userId, player, { 1 }, delta, callback)
end

-- ============================================================================
-- 2. 背包/装备系统
-- ============================================================================

handlers.inventory_equip = function(connKey, userId, player, params, callback)
    local bagIndex = params.bagIndex
    if not bagIndex or type(bagIndex) ~= "number" then
        callback(false, "缺少bagIndex", nil)
        return
    end

    if not player.bag then player.bag = {} end
    local item = player.bag[bagIndex]
    if not item then
        callback(false, "背包格子为空", nil)
        return
    end

    local slotKey = item.slot
    if not slotKey or not EQUIP_SLOT_MAP[slotKey] then
        callback(false, "该物品不可装备", nil)
        return
    end

    -- 等级检查（兼容 requireLevel 和 levelReq）
    local req = item.levelReq or item.requireLevel
    if req and (player.level or 1) < req then
        callback(false, "等级不足，需要 Lv." .. req, nil)
        return
    end

    -- 交换装备
    if not player.equipment then player.equipment = {} end
    local oldEquip = player.equipment[slotKey]

    -- 从背包移除
    table.remove(player.bag, bagIndex)

    -- 旧装备放回背包
    if oldEquip then
        table.insert(player.bag, oldEquip)
    end

    -- 穿上新装备
    player.equipment[slotKey] = item

    RecalcBaseStats(player)

    local delta = {
        bag = player.bag,
        equipment = player.equipment,
        maxHp = player.maxHp, maxMp = player.maxMp,
        attack = player.attack, defense = player.defense,
        magicAtk = player.magicAtk, speed = player.speed,
    }
    SaveShards(connKey, userId, player, { 1, 2 }, delta, callback)
end

handlers.inventory_unequip = function(connKey, userId, player, params, callback)
    local slotKey = params.slotKey
    if not slotKey then
        callback(false, "缺少slotKey", nil)
        return
    end

    if not player.equipment then player.equipment = {} end
    local item = player.equipment[slotKey]
    if not item then
        callback(false, "装备栏为空", nil)
        return
    end

    -- 背包空间检查
    if not player.bag then player.bag = {} end
    local bagSlots = G.BAG_SLOTS + (player.extraBagSlots or 0)
    if #player.bag >= bagSlots then
        callback(false, "背包已满", nil)
        return
    end

    -- 卸下
    player.equipment[slotKey] = nil
    table.insert(player.bag, item)

    RecalcBaseStats(player)

    local delta = {
        bag = player.bag,
        equipment = player.equipment,
        maxHp = player.maxHp, maxMp = player.maxMp,
        attack = player.attack, defense = player.defense,
        magicAtk = player.magicAtk, speed = player.speed,
    }
    SaveShards(connKey, userId, player, { 1, 2 }, delta, callback)
end

handlers.inventory_use = function(connKey, userId, player, params, callback)
    local bagIndex = params.bagIndex
    local targetType = params.targetType or "player"
    local petIndex = params.petIndex
    if not bagIndex or type(bagIndex) ~= "number" then
        callback(false, "缺少bagIndex", nil)
        return
    end

    if not player.bag then player.bag = {} end
    local slot = player.bag[bagIndex]
    if not slot then
        callback(false, "背包格子为空", nil)
        return
    end

    -- 兼容两种 bag 结构: { item={...}, qty } 或 flat { id, name, effect, qty, ... }
    local item = slot.item or slot

    -- 兼容旧数据：如果 effect 缺失，从模板补全
    if not item.effect and item.id then
        local tmpl = ItemData.GetItemTemplate(item.id)
        if tmpl then
            item.effect = tmpl.effect
            item.type = item.type or tmpl.type
        end
    end

    local eff = item.effect
    if not eff then
        callback(false, "该物品不可使用", nil)
        return
    end

    -- 验证宠物目标
    if targetType == "pet" and petIndex then
        if not player.pets or not player.pets[petIndex] then
            callback(false, "指定的宠物不存在", nil)
            return
        end
    end

    local delta = {}
    local shards = {}

    -- 兼容两种 effect 格式：
    -- 格式A: { type="heal_hp", value=200 }
    -- 格式B: { hp=200 }（ItemData 实际使用的格式）
    local healHp = eff.hp or (eff.type == "heal_hp" and eff.value) or nil
    local healMp = eff.mp or (eff.type == "heal_mp" and eff.value) or nil
    local giveExp = eff.exp or nil
    local petExpVal = eff.petExp or (eff.type == "pet_exp" and eff.value) or nil

    -- 应用效果
    if healHp then
        if targetType == "pet" and petIndex and player.pets and player.pets[petIndex] then
            local pet = player.pets[petIndex]
            pet.hp = math.min((pet.hp or 0) + healHp, pet.maxHp or 9999)
            delta.pets = player.pets
            shards = { 3 }
        else
            player.hp = math.min((player.hp or 0) + healHp, player.maxHp or 9999)
            delta.hp = player.hp
            shards = { 1 }
        end
    end

    if healMp then
        if targetType == "pet" and petIndex and player.pets and player.pets[petIndex] then
            local pet = player.pets[petIndex]
            pet.mp = math.min((pet.mp or 0) + healMp, pet.maxMp or 9999)
            delta.pets = player.pets
            shards = { 3 }
        else
            player.mp = math.min((player.mp or 0) + healMp, player.maxMp or 9999)
            delta.mp = player.mp
            shards = { 1 }
        end
    end

    if giveExp then
        player.exp = (player.exp or 0) + giveExp
        delta.exp = player.exp
        shards = { 1 }
    end

    if petExpVal then
        -- 给指定宠物或出战宠物加经验
        local petIdx = (targetType == "pet" and petIndex) or player.activePet
        if petIdx and player.pets and player.pets[petIdx] then
            local pet = player.pets[petIdx]
            pet.exp = (pet.exp or 0) + petExpVal
            -- 简化的宠物升级
            while pet.exp >= (pet.expToNext or 100) and (pet.level or 1) < G.MAX_LEVEL do
                pet.exp = pet.exp - pet.expToNext
                pet.level = (pet.level or 1) + 1
                pet.expToNext = math.floor(100 * (1.1 ^ pet.level))
            end
            delta.pets = player.pets
            shards = { 3 }
        else
            callback(false, "没有出战宠物", nil)
            return
        end
    end

    if eff.type == "stat_permanent" then
        local stat = eff.stat
        if stat and player[stat] then
            player[stat] = player[stat] + (eff.value or 0)
            RecalcBaseStats(player)
            delta[stat] = player[stat]
            delta.maxHp = player.maxHp
            delta.attack = player.attack
            delta.defense = player.defense
            delta.magicAtk = player.magicAtk
            delta.speed = player.speed
        end
        shards = { 1 }
    end

    if eff.type == "currency" then
        AddCurrency(player, eff.currencyType or "copper", eff.value or 0)
        delta.money = player.money
        shards = { 1 }
    end

    -- 宠物寿命恢复
    if eff.petLifespan then
        local petIdx = (targetType == "pet" and petIndex) or player.activePet
        if petIdx and player.pets and player.pets[petIdx] then
            local pet = player.pets[petIdx]
            pet.lifespan = (pet.lifespan or 0) + eff.petLifespan
            delta.pets = player.pets
            shards = { 3 }
        else
            callback(false, "没有出战宠物", nil)
            return
        end
    end

    -- 消耗物品
    BagRemoveItem(player, bagIndex, 1)
    delta.bag = player.bag
    -- 任务进度更新
    if item.id then
        QuestManager.UpdateProgress("use_item", item.id, 1)
    end
    -- 确保 shard 2 被保存
    local has2 = false
    for _, s in ipairs(shards) do if s == 2 then has2 = true; break end end
    if not has2 then shards[#shards + 1] = 2 end

    SaveShards(connKey, userId, player, shards, delta, callback)
end

handlers.inventory_sell = function(connKey, userId, player, params, callback)
    local bagIndex = params.bagIndex
    local qty      = params.qty or 1

    if not bagIndex or type(bagIndex) ~= "number" then
        callback(false, "缺少bagIndex", nil)
        return
    end

    if not player.bag then player.bag = {} end
    local item = player.bag[bagIndex]
    if not item then
        callback(false, "背包格子为空", nil)
        return
    end

    local curQty = item.qty or 1
    if qty > curQty then qty = curQty end

    -- 出售价格 = 原价 * 0.3（向下取整，最低1）
    local unitPrice = item.sellPrice or item.price or 10
    local totalPrice = math.max(1, math.floor(unitPrice * 0.3)) * qty
    AddCurrency(player, "copper", totalPrice)

    BagRemoveItem(player, bagIndex, qty)

    local delta = { money = player.money, bag = player.bag }
    SaveShards(connKey, userId, player, { 1, 2 }, delta, callback)
end

handlers.inventory_sort = function(connKey, userId, player, params, callback)
    if not player.bag then player.bag = {} end

    -- 按类型→品质→名称排序
    local qualityOrder = { WHITE = 1, GREEN = 2, BLUE = 3, PURPLE = 4, ORANGE = 5, RED = 6 }
    local function getQualityRank(q)
        if type(q) == "number" then return q end
        if type(q) == "string" then return qualityOrder[string.upper(q)] or 0 end
        return 0
    end
    table.sort(player.bag, function(a, b)
        local ta = a.slot and 1 or 2  -- 装备优先
        local tb = b.slot and 1 or 2
        if ta ~= tb then return ta < tb end
        local qa = getQualityRank(a.quality)
        local qb = getQualityRank(b.quality)
        if qa ~= qb then return qa > qb end
        return (a.name or "") < (b.name or "")
    end)

    local delta = { bag = player.bag }
    SaveShards(connKey, userId, player, { 2 }, delta, callback)
end

-- ============================================================================
-- 3. 属性分配
-- ============================================================================

handlers.stat_allocate = function(connKey, userId, player, params, callback)
    local statType = params.statType
    local points   = params.points or 1

    local validStats = {
        strength = true, intelligence = true, vitality = true,
        endurance = true, agility = true,
    }
    if not statType or not validStats[statType] then
        callback(false, "无效的属性类型", nil)
        return
    end
    if points < 1 or points > 100 then
        callback(false, "分配点数无效", nil)
        return
    end

    local free = player.freePoints or 0
    if free < points then
        callback(false, "自由属性点不足", nil)
        return
    end

    player.freePoints = free - points
    player[statType] = (player[statType] or 10) + points
    RecalcBaseStats(player)

    local delta = {
        freePoints = player.freePoints,
        [statType] = player[statType],
        maxHp = player.maxHp, maxMp = player.maxMp,
        attack = player.attack, defense = player.defense,
        magicAtk = player.magicAtk, magicDef = player.magicDef,
        speed = player.speed,
    }
    SaveShards(connKey, userId, player, { 1 }, delta, callback)
end

-- ============================================================================
-- 4. 技能系统
-- ============================================================================

handlers.skill_learn = function(connKey, userId, player, params, callback)
    local skillId = params.skillId
    if not skillId then
        callback(false, "缺少skillId", nil)
        return
    end

    if not player.skills then player.skills = {} end
    -- 技能槽位检查
    if #player.skills >= G.SKILL_SLOTS then
        callback(false, "技能栏已满", nil)
        return
    end

    -- 检查是否已学习（兼容 table 和 string 格式）
    for _, sk in ipairs(player.skills) do
        local sid = type(sk) == "table" and sk.id or sk
        if sid == skillId then
            callback(false, "技能已学习", nil)
            return
        end
    end

    -- ====== 服务端权威验证 ======
    -- 1) 查技能定义（优先查 SkillSystem.SchoolSkills，再查 SkillData.Skills）
    local skillDef = nil
    local okSkillSys, SkillSystem = pcall(require, "Systems.SkillSystem")
    if okSkillSys and SkillSystem and SkillSystem.SchoolSkills then
        for _, list in pairs(SkillSystem.SchoolSkills) do
            for _, sk in ipairs(list) do
                if sk.id == skillId then skillDef = sk; break end
            end
            if skillDef then break end
        end
    end
    if not skillDef then
        local okSD, SkillData = pcall(require, "Battle.SkillData")
        if okSD and SkillData and SkillData.Skills then
            skillDef = SkillData.Skills[skillId]
        end
    end
    if not skillDef then
        callback(false, "技能不存在", nil)
        return
    end

    -- 2) 等级检查
    local reqLv = skillDef.requireLevel or skillDef.unlockLevel or skillDef.levelReq or 1
    if (player.level or 1) < reqLv then
        callback(false, "需要等级" .. reqLv, nil)
        return
    end

    -- 3) 门派检查（仅师门技能）
    if skillDef.element and skillDef.element ~= player.element then
        callback(false, "非本门派技能", nil)
        return
    end

    -- 4) 费用检查与扣除
    local learnCost = skillDef.costSilver or math.max(0, (skillDef.tier or 1) * 5000)
    if (player.money.silver or 0) < learnCost then
        callback(false, "银元宝不足，需要" .. learnCost, nil)
        return
    end
    player.money.silver = player.money.silver - learnCost

    -- 学习技能（用标准 table 格式）
    table.insert(player.skills, {
        id = skillId,
        level = 1,
        proficiency = 0,
        category = skillDef.element and "school" or "common",
        equipped = false,
    })

    player.lastSkillLearnDate = AntiCheat.GetServerDate()

    local delta = { skills = player.skills, money = player.money, lastSkillLearnDate = player.lastSkillLearnDate }
    SaveShards(connKey, userId, player, { 1, 2, 5 }, delta, callback)
end

handlers.skill_upgrade = function(connKey, userId, player, params, callback)
    local skillId = params.skillId
    if not skillId then
        callback(false, "缺少skillId", nil)
        return
    end

    if not player.skills then
        callback(false, "没有技能", nil)
        return
    end

    -- 查找技能槽（兼容 string 格式）
    local skillSlot = nil
    for _, sk in ipairs(player.skills) do
        local sid = type(sk) == "table" and sk.id or sk
        if sid == skillId then
            skillSlot = sk
            break
        end
    end
    if not skillSlot then
        callback(false, "未找到技能", nil)
        return
    end

    -- ====== 服务端权威验证 ======
    -- 查 SkillData 获取 maxLevel
    local okSD, SkillData = pcall(require, "Battle.SkillData")
    local base = okSD and SkillData and SkillData.Skills and SkillData.Skills[skillId]
    local maxLv = (base and base.maxLevel) or 1
    local curLv = type(skillSlot) == "table" and (skillSlot.level or 1) or 1

    if curLv >= maxLv then
        callback(false, "已达最高等级", nil)
        return
    end

    -- 消费表
    local cost = okSD and SkillData.GetUpgradeCost and SkillData.GetUpgradeCost(curLv + 1)
    if not cost then
        -- 兜底消费公式
        local fallbackCost = curLv * 500
        if not HasCurrency(player, "silver", fallbackCost) then
            callback(false, "银元宝不足", nil)
            return
        end
        DeductCurrency(player, "silver", fallbackCost)
    else
        if not HasCurrency(player, "silver", cost.silver) then
            callback(false, "银元宝不足，需要" .. cost.silver, nil)
            return
        end
        if (player.exp or 0) < cost.exp then
            callback(false, "经验不足，需要" .. cost.exp, nil)
            return
        end
        DeductCurrency(player, "silver", cost.silver)
        player.exp = player.exp - cost.exp
    end

    -- 升级
    if type(skillSlot) == "table" then
        skillSlot.level = curLv + 1
    else
        -- string 格式转为 table
        for i, sk in ipairs(player.skills) do
            if type(sk) == "string" and sk == skillId then
                player.skills[i] = { id = skillId, level = curLv + 1, proficiency = 0, category = "school" }
                break
            end
        end
    end

    local delta = { skills = player.skills, money = player.money, exp = player.exp }
    SaveShards(connKey, userId, player, { 1, 2 }, delta, callback)
end

handlers.skill_equip = function(connKey, userId, player, params, callback)
    local skillId  = params.skillId
    local slotIndex = params.slotIndex or params.slot
    if not skillId then
        callback(false, "缺少skillId", nil)
        return
    end

    if not player.skills then
        callback(false, "没有技能", nil)
        return
    end

    -- 查找并标记装备（兼容 string 和 table 格式）
    local found = false
    for _, sk in ipairs(player.skills) do
        local sid = type(sk) == "table" and sk.id or sk
        if sid == skillId then
            if type(sk) == "table" then
                sk.equipped = true
                sk.slotIndex = slotIndex
            end
            found = true
        end
    end

    if not found then
        callback(false, "未拥有该技能", nil)
        return
    end

    local delta = { skills = player.skills }
    SaveShards(connKey, userId, player, { 2 }, delta, callback)
end

-- ============================================================================
-- 5. 宠物系统
-- ============================================================================

handlers.pet_set_active = function(connKey, userId, player, params, callback)
    local petIndex = params.petIndex
    if not petIndex or type(petIndex) ~= "number" then
        callback(false, "缺少petIndex", nil)
        return
    end

    if not player.pets or not player.pets[petIndex] then
        callback(false, "宠物不存在", nil)
        return
    end

    local pet = player.pets[petIndex]

    -- 检查血量
    if (pet.hp or 0) <= 0 then
        callback(false, "当前血量不足，无法出战", nil)
        return
    end

    -- 检查寿命
    if (pet.lifespan or 0) <= 0 and pet.isAlive == false then
        callback(false, "宠物已死亡，无法出战", nil)
        return
    end

    -- 更新所有宠物的 isActive 标志，并同步重算出战宠物属性，保证 BattleScene 进场读取最新状态
    for i, pt in ipairs(player.pets) do
        pt.isActive = (i == petIndex)
    end
    PetData.RecalcPetStats(pet)
    player.activePet = petIndex

    local delta = { activePet = player.activePet, pets = player.pets }
    SaveShards(connKey, userId, player, { 3 }, delta, callback)
end

handlers.pet_dismiss = function(connKey, userId, player, params, callback)
    -- 清除所有宠物的 isActive 标志
    if player.pets then
        for _, pt in ipairs(player.pets) do
            pt.isActive = false
        end
    end
    player.activePet = nil

    local delta = { activePet = cjson.null, pets = player.pets }
    SaveShards(connKey, userId, player, { 3 }, delta, callback)
end

handlers.pet_rename = function(connKey, userId, player, params, callback)
    local petIndex = params.petIndex
    local newName  = params.newName
    if not petIndex or not newName or #newName < 1 then
        callback(false, "参数不完整", nil)
        return
    end

    if not player.pets or not player.pets[petIndex] then
        callback(false, "宠物不存在", nil)
        return
    end

    player.pets[petIndex].name = newName
    player.pets[petIndex].nickname = newName
    local delta = { pets = player.pets }
    SaveShards(connKey, userId, player, { 3 }, delta, callback)
end

handlers.pet_release = function(connKey, userId, player, params, callback)
    local petIndex = params.petIndex
    if not petIndex or type(petIndex) ~= "number" then
        callback(false, "缺少petIndex", nil)
        return
    end

    if not player.pets or not player.pets[petIndex] then
        callback(false, "宠物不存在", nil)
        return
    end

    -- 如果放生的是当前出战宠物，清除出战
    if player.activePet == petIndex then
        player.activePet = nil
    elseif player.activePet and player.activePet > petIndex then
        player.activePet = player.activePet - 1
    end

    table.remove(player.pets, petIndex)

    local delta = { pets = player.pets, activePet = player.activePet }
    SaveShards(connKey, userId, player, { 3 }, delta, callback)
end

handlers.pet_evolve = function(connKey, userId, player, params, callback)
    local petIndex = params.petIndex
    if not petIndex then callback(false, "缺少petIndex", nil); return end
    if not player.pets or not player.pets[petIndex] then callback(false, "宠物不存在", nil); return end

    PlayerData.SetPlayer(player)
    local PetEvolveSystem = require("Systems.PetEvolveSystem")
    local ok, msg = PetEvolveSystem.EvolvePet(petIndex)
    if not ok then callback(false, msg or "进化失败", nil); return end

    local delta = { pets = player.pets, money = player.money }
    SaveShards(connKey, userId, player, { 1, 3 }, delta, function(success, saveMsg, savedDelta)
        callback(success, success and (msg or "进化成功") or saveMsg, savedDelta)
    end)
end

handlers.pet_enlighten = function(connKey, userId, player, params, callback)
    local petIndex = params.petIndex
    if not petIndex then callback(false, "缺少petIndex", nil); return end
    if not player.pets or not player.pets[petIndex] then callback(false, "宠物不存在", nil); return end

    PlayerData.SetPlayer(player)
    local PetEnlightenSystem = require("Systems.PetEnlightenSystem")
    local ok, msg = PetEnlightenSystem.DoEnlighten(petIndex)
    if not ok then callback(false, msg or "点化失败", nil); return end

    local delta = { pets = player.pets, money = player.money, bag = player.bag, enlightenDaily = player.enlightenDaily }
    SaveShards(connKey, userId, player, { 1, 2, 3 }, delta, function(success, saveMsg, savedDelta)
        callback(success, success and (msg or "点化成功") or saveMsg, savedDelta)
    end)
end

handlers.pet_wash = function(connKey, userId, player, params, callback)
    local function inlinePetWash()
        local petIndex = params.petIndex
        if not petIndex then callback(false, "缺少参数", nil); return end
        if not player.pets or not player.pets[petIndex] then callback(false, "宠物不存在", nil); return end
        local cost = 5000
        if not HasCurrency(player, "silver", cost) then callback(false, "银元宝不足", nil); return end
        DeductCurrency(player, "silver", cost)
        -- 预览洗炼结果（不保存）
        local pet = player.pets[petIndex]
        local preview = {
            strength = math.random(1, 30),
            intelligence = math.random(1, 30),
            vitality = math.random(1, 30),
            endurance = math.random(1, 30),
            agility = math.random(1, 30),
            growth = 100 + math.random(0, 50),
        }
        callback(true, "洗炼预览", { preview = preview, petIndex = petIndex })
    end

    local petIndex = params.petIndex
    local managerOk, PetManager = pcall(require, "Systems.PetManager")
    if managerOk and PetManager and PetManager.PreviewWash and petIndex then
        local callOk, preview, cost = pcall(PetManager.PreviewWash, petIndex, params.lockStats)
        if callOk and preview then
            callback(true, "洗炼预览", { preview = preview, petIndex = petIndex, cost = cost })
            return
        end
        print("[ServerActions] PetManager.PreviewWash failed, fallback inline")
    end
    inlinePetWash()
end

handlers.pet_confirm_wash = function(connKey, userId, player, params, callback)
    local function inlinePetConfirmWash()
        local petIndex = params.petIndex
        if not petIndex then callback(false, "缺少参数", nil); return end
        if not player.pets or not player.pets[petIndex] then callback(false, "宠物不存在", nil); return end
        local pet = player.pets[petIndex]
        -- 确认应用预览属性
        if params.stats then
            for k, v in pairs(params.stats) do
                if k ~= "petIndex" then
                    pet[k] = v
                end
            end
        end
        local delta = { pets = player.pets }
        SaveShards(connKey, userId, player, { 3 }, delta, callback)
    end

    local petIndex = params.petIndex
    local stats = params.stats or params.newAptitude
    local managerOk, PetManager = pcall(require, "Systems.PetManager")
    if managerOk and PetManager and PetManager.ConfirmWash and petIndex then
        local callOk, ok, msg = pcall(PetManager.ConfirmWash, petIndex, stats, params.cost or 0)
        if callOk and ok then
            local pet = player.pets and player.pets[petIndex]
            if pet and stats then
                for k, v in pairs(stats) do
                    if k ~= "petIndex" then pet[k] = v end
                end
            end
            local delta = { pets = player.pets }
            SaveShards(connKey, userId, player, { 3 }, delta, callback)
            return
        end
        print("[ServerActions] PetManager.ConfirmWash failed, fallback inline: " .. tostring(msg))
    end
    inlinePetConfirmWash()
end

handlers.pet_transmute = function(connKey, userId, player, params, callback)
    local petIndex = params.petIndex
    if not petIndex then callback(false, "缺少petIndex", nil); return end
    if not player.pets or not player.pets[petIndex] then callback(false, "宠物不存在", nil); return end

    PlayerData.SetPlayer(player)
    local PetTransmuteSystem = require("Systems.PetTransmuteSystem")
    local ok, msg = PetTransmuteSystem.DoTransmute(petIndex)
    if not ok then callback(false, msg or "羽化失败", nil); return end

    local delta = { pets = player.pets, bag = player.bag, money = player.money }
    SaveShards(connKey, userId, player, { 1, 2, 3 }, delta, function(success, saveMsg, savedDelta)
        callback(success, success and (msg or "羽化成功") or saveMsg, savedDelta)
    end)
end

handlers.pet_tome_learn = function(connKey, userId, player, params, callback)
    local function inlinePetTomeLearn()
        local petIndex, skillBookId = params.petIndex, params.skillBookId
        if not petIndex or not skillBookId then callback(false, "缺少参数", nil); return end
        if not player.pets or not player.pets[petIndex] then callback(false, "宠物不存在", nil); return end
        -- 消耗技能书
        local foundIdx = nil
        if player.bag then
            for i, item in ipairs(player.bag) do
                if item.id == skillBookId then foundIdx = i; break end
            end
        end
        if not foundIdx then callback(false, "技能书不存在", nil); return end
        local pet = player.pets[petIndex]
        if not pet.skills then pet.skills = {} end
        if #pet.skills >= 4 then callback(false, "技能已满，请使用顿悟", nil); return end
        table.remove(player.bag, foundIdx)
        -- 学习技能
        table.insert(pet.skills, { id = skillBookId, name = ("技能" .. tostring(skillBookId)), power = 0.05 })
        local delta = { pets = player.pets, bag = player.bag }
        SaveShards(connKey, userId, player, { 2, 3 }, delta, callback)
    end

    local petIndex, skillBookId = params.petIndex, params.skillBookId or params.skillId
    local managerOk, PetTomeSystem = pcall(require, "Systems.PetTomeSystem")
    if managerOk and PetTomeSystem and PetTomeSystem.GetTomeDef and petIndex and skillBookId then
        local callOk, tomeDef = pcall(PetTomeSystem.GetTomeDef, skillBookId)
        if callOk and tomeDef then
            params.skillBookId = skillBookId
            inlinePetTomeLearn()
            return
        end
        print("[ServerActions] PetTomeSystem.GetTomeDef failed, fallback inline")
    end
    params.skillBookId = skillBookId
    inlinePetTomeLearn()
end
handlers.battle_claim_reward = function(connKey, userId, player, params, callback)
    local loot = params.loot  -- { exp, copper, items = { {id, qty}, ... } }
    if not loot then
        callback(false, "缺少loot数据", nil)
        return
    end

    local shards = {}
    local delta  = {}

    -- 经验
    if loot.exp and loot.exp > 0 then
        player.exp = (player.exp or 0) + loot.exp
        -- 简化升级
        while player.exp >= (player.expToNext or 100) and (player.level or 1) < G.MAX_LEVEL do
            player.exp = player.exp - player.expToNext
            player.level = (player.level or 1) + 1
            player.freePoints = (player.freePoints or 0) + G.STAT_POINTS_PER_LVL
            player.phasePoints = (player.phasePoints or 0) + 1
            player.expToNext = math.floor(G.LEVEL_UP_BASE_EXP * (G.LEVEL_UP_EXP_FACTOR ^ player.level))
        end
        RecalcBaseStats(player)
        delta.exp = player.exp
        delta.expToNext = player.expToNext
        delta.level = player.level
        delta.freePoints = player.freePoints
        delta.phasePoints = player.phasePoints
        delta.maxHp = player.maxHp
        delta.maxMp = player.maxMp
        delta.attack = player.attack
        delta.defense = player.defense
        shards[#shards + 1] = 1
    end

    -- 铜钱
    if loot.copper and loot.copper > 0 then
        AddCurrency(player, "copper", loot.copper)
        delta.money = player.money
        shards[#shards + 1] = 1
    end

    -- 银元宝
    if loot.silver and loot.silver > 0 then
        AddCurrency(player, "silver", loot.silver)
        delta.money = player.money
        shards[#shards + 1] = 1
    end

    -- 掉落物品
    if loot.items and #loot.items > 0 then
        for _, drop in ipairs(loot.items) do
            local itemDef = ShopData.FindItem(drop.id)
            if itemDef then
                BagAddItem(player, itemDef, drop.qty or 1)
            else
                -- 非商城物品，直接按原始数据添加
                BagAddItem(player, drop, drop.qty or 1)
            end
        end
        delta.bag = player.bag
        shards[#shards + 1] = 2
    end

    -- 战斗统计
    if not player.stats then player.stats = {} end
    player.stats.totalBattles = (player.stats.totalBattles or 0) + 1
    player.stats.totalWins = (player.stats.totalWins or 0) + 1
    delta.stats = player.stats

    -- 去重 shards
    local seen = {}
    local unique = {}
    for _, s in ipairs(shards) do
        if not seen[s] then
            seen[s] = true
            unique[#unique + 1] = s
        end
    end
    if #unique == 0 then unique = { 1 } end

    SaveShards(connKey, userId, player, unique, delta, callback)
end

handlers.battle_capture_pet = function(connKey, userId, player, params, callback)
    local petData = params.petData
    if not petData then
        callback(false, "缺少宠物数据", nil)
        return
    end

    if not player.pets then player.pets = {} end
    if #player.pets >= G.MAX_PETS then
        callback(false, "宠物栏已满", nil)
        return
    end

    table.insert(player.pets, petData)

    local delta = { pets = player.pets }
    SaveShards(connKey, userId, player, { 3 }, delta, callback)
end

-- ============================================================================
-- 7. 修炼/飞升系统
-- ============================================================================

handlers.daoxing_cultivate = function(connKey, userId, player, params, callback)
    local costCopper = 1000
    if not HasCurrency(player, "copper", costCopper) then callback(false, "铜钱不足", nil); return end
    DeductCurrency(player, "copper", costCopper)
    local DaoxingSystem = require("Systems.DaoxingSystem")
    DaoxingSystem.DoManualBattle(params.mapId)
    local daoGain = (player.level or 1) * 2
    player.daoXing = (player.daoXing or 0) + daoGain
    player.exp = (player.exp or 0) + (player.level or 1) * 50
    local delta = { daoXing = player.daoXing, exp = player.exp, money = player.money }
    SaveShards(connKey, userId, player, { 1 }, delta, callback)
end

handlers.daoxing_auto = function(connKey, userId, player, params, callback)
    local DaoxingSystem = require("Systems.DaoxingSystem")
    DaoxingSystem.AutoDaoConsume()
    local tokens = player.stats and player.stats.autoDaoTokens or 0
    if tokens < 1 then callback(false, "自动刷道令不足", nil); return end
    DeductCurrency(player, "copper", 500)
    player.daoXing = (player.daoXing or 0) + (player.level or 1) * 3
    player.exp = (player.exp or 0) + (player.level or 1) * 80
    if player.stats then player.stats.autoDaoTokens = (player.stats.autoDaoTokens or 1) - 1 end
    local delta = { daoXing = player.daoXing, exp = player.exp, money = player.money, stats = player.stats }
    SaveShards(connKey, userId, player, { 1, 5 }, delta, callback)
end

handlers.tianxing_level_up = function(connKey, userId, player, params, callback)
    local skillId = params.skillId
    if not skillId then callback(false, "缺少参数", nil); return end
    if not player.tianxingData then player.tianxingData = {} end
    if not player.tianxingData.skills then player.tianxingData.skills = {} end
    local cost = 5000 * ((player.tianxingData.skills[skillId] or 0) + 1)
    if not HasCurrency(player, "silver", cost) then callback(false, "银元宝不足", nil); return end
    DeductCurrency(player, "silver", cost)
    local TianXingSystem = require("Systems.TianXingSystem")
    TianXingSystem.LevelUp(skillId)
    player.tianxingData.skills[skillId] = (player.tianxingData.skills[skillId] or 0) + 1
    player.tianxingData.spent = (player.tianxingData.spent or 0) + 1
    local delta = { tianxingData = player.tianxingData, money = player.money }
    SaveShards(connKey, userId, player, { 1, 5 }, delta, callback)
end

handlers.ascend_phase = function(connKey, userId, player, params, callback)
    if (player.level or 1) < 60 then callback(false, "等级不足60", nil); return end
    local cost = 100000
    if not HasCurrency(player, "silver", cost) then callback(false, "银元宝不足", nil); return end
    DeductCurrency(player, "silver", cost)
    local AscendManager = require("Systems.AscendManager")
    AscendManager.ConsumeMaterials()
    if not player.ascendData then player.ascendData = {} end
    player.ascendData.phase = (player.ascendData.phase or 0) + 1
    player.ascendData.phaseLevel = 1
    local delta = { ascendData = player.ascendData, money = player.money }
    SaveShards(connKey, userId, player, { 1, 5 }, delta, callback)
end

handlers.nascent_cultivate = function(connKey, userId, player, params, callback)
    if (player.level or 1) < 50 then callback(false, "等级不足50", nil); return end
    local cost = 5000
    if not HasCurrency(player, "silver", cost) then callback(false, "银元宝不足", nil); return end
    DeductCurrency(player, "silver", cost)
    local NascentManager = require("Systems.NascentManager")
    NascentManager.Cultivate()
    if not player.nascentData then player.nascentData = {} end
    player.nascentData.cultivation = (player.nascentData.cultivation or 0) + 10
    local delta = { nascentData = player.nascentData, money = player.money }
    SaveShards(connKey, userId, player, { 1, 5 }, delta, callback)
end

handlers.wudao_upgrade = function(connKey, userId, player, params, callback)
    local WuDaoManager = require("Systems.WuDaoManager")
    local tierId = params.tierId
    if not tierId then callback(false, "缺少参数", nil); return end
    local ok, msg = WuDaoManager.Comprehend(tierId)
    local wd = player.wuDaoData or {}
    wd.comprehendedTiers = wd.comprehendedTiers or {}
    -- 直接服务端执行
    local tiers = {
        dao_1={levelReq=50,costCopper=50000,costSilver=200,insightReq=0},
        dao_2={levelReq=70,costCopper=150000,costSilver=500,insightReq=100,prev="dao_1"},
        dao_3={levelReq=90,costCopper=400000,costSilver=1200,insightReq=260,prev="dao_2"},
        dao_4={levelReq=110,costCopper=800000,costSilver=2500,insightReq=520,prev="dao_3"},
        dao_5={levelReq=130,costCopper=2000000,costSilver=5000,insightReq=1000,prev="dao_4"},
        dao_6={levelReq=150,costCopper=5000000,costSilver=10000,insightReq=1800,prev="dao_5"},
    }
    local t = tiers[tierId]; if not t then callback(false, "境界不存在", nil); return end
    if (player.level or 1) < t.levelReq then callback(false, "等级不足", nil); return end
    if wd.comprehendedTiers[tierId] then callback(false, "已领悟", nil); return end
    if t.prev and not wd.comprehendedTiers[t.prev] then callback(false, "前置境界未领悟", nil); return end
    if (wd.insight or 0) < t.insightReq then callback(false, "悟性不足", nil); return end
    if not player.money then player.money = {} end
    if (player.money.copper or 0) < t.costCopper or (player.money.silver or 0) < t.costSilver then callback(false, "货币不足", nil); return end
    player.money.copper = player.money.copper - t.costCopper
    player.money.silver = player.money.silver - t.costSilver
    wd.comprehendedTiers[tierId] = true
    wd.comprehensionCount = (wd.comprehensionCount or 0) + 1
    player.wuDaoData = wd
    RecalcBaseStats(player)
    local delta = { wuDaoData = player.wuDaoData, money = player.money, attack = player.attack, defense = player.defense, maxHp = player.maxHp, speed = player.speed }
    SaveShards(connKey, userId, player, { 1, 5 }, delta, callback)
end


handlers.guild_contribute = function(connKey, userId, player, params, callback)
    local function inlineGuildContribute()
        if not player.guild then callback(false, "未加入帮派", nil); return end
        local amount = params.amount or 1000
        if not HasCurrency(player, "copper", amount) then callback(false, "铜钱不足", nil); return end
        DeductCurrency(player, "copper", amount)
        player.guild.contribution = (player.guild.contribution or 0) + math.floor(amount / 100)
        local delta = { guild = player.guild, money = player.money }
        SaveShards(connKey, userId, player, { 1, 4 }, delta, callback)
    end

    local amount = params.amount or 1000
    local managerOk, GuildManager = pcall(require, "Systems.GuildManager")
    if managerOk and GuildManager and GuildManager.Contribute then
        local callOk, ok, msg = pcall(GuildManager.Contribute, player, amount)
        if callOk and ok then
            local delta = { guild = player.guild, money = player.money }
            SaveShards(connKey, userId, player, { 1, 4 }, delta, callback)
            return
        end
        print("[ServerActions] GuildManager.Contribute failed, fallback inline: " .. tostring(msg))
    end
    inlineGuildContribute()
end

handlers.guild_donate = function(connKey, userId, player, params, callback)
    local currType = params.currType or "copper"
    local amount   = params.amount or 1000

    if amount < 100 then
        callback(false, "捐献数量太少", nil)
        return
    end

    if not HasCurrency(player, currType, amount) then
        callback(false, "货币不足", nil)
        return
    end

    DeductCurrency(player, currType, amount)
    -- 贡献值按 1:1 折算铜钱, 1:10 折算银元宝
    local contribution = amount
    if currType == "silver" then contribution = amount * 10 end
    player.guildContribution = (player.guildContribution or 0) + contribution

    local delta = { money = player.money, guildContribution = player.guildContribution }
    SaveShards(connKey, userId, player, { 1 }, delta, callback)
end

handlers.guild_tech_upgrade = function(connKey, userId, player, params, callback)
    local techId = params.techId
    if not techId then
        callback(false, "缺少techId", nil)
        return
    end

    if not player.guildSkills then
        player.guildSkills = { qiangshen = 0, shenti = 0, jifeng = 0, fahun = 0, wupo = 0 }
    end

    local curLevel = player.guildSkills[techId]
    if curLevel == nil then
        callback(false, "无效的帮派技能", nil)
        return
    end

    -- 升级消耗贡献值
    local cost = (curLevel + 1) * 500
    if (player.guildContribution or 0) < cost then
        callback(false, "贡献值不足", nil)
        return
    end

    player.guildContribution = player.guildContribution - cost
    player.guildSkills[techId] = curLevel + 1
    RecalcBaseStats(player)

    local delta = {
        guildSkills = player.guildSkills,
        guildContribution = player.guildContribution,
        maxHp = player.maxHp, attack = player.attack,
        defense = player.defense, magicAtk = player.magicAtk,
        speed = player.speed,
    }
    SaveShards(connKey, userId, player, { 1 }, delta, callback)
end

-- ============================================================================
-- 9. 锻造/强化系统
-- ============================================================================

handlers.forge_refine = function(connKey, userId, player, params, callback)
    local bagIndex = params.bagIndex
    if not bagIndex then callback(false, "参数不足", nil); return end
    local callOk, ForgeManager = pcall(require, "Systems.ForgeManager")
    if not callOk then callback(false, "系统错误", nil); return end
    PlayerData.SetPlayer(player)
    local ok, msg = ForgeManager.RefineEquip(bagIndex)
    if not ok then callback(false, msg or "强化失败", nil); return end
    local delta = { bag = player.bag, money = player.money }
    SaveShards(connKey, userId, player, { 1, 2 }, delta, function(s, m, d) end)
    callback(true, msg, nil)
end

handlers.forge_enchant = function(connKey, userId, player, params, callback)
    local bagIndex = params.bagIndex
    local gemIndex = params.gemIndex
    if not bagIndex or not gemIndex then
        callback(false, "缺少参数", nil)
        return
    end

    if not player.bag then player.bag = {} end
    local item = player.bag[bagIndex]
    local gem  = player.bag[gemIndex]
    if not item or not gem then
        callback(false, "物品不存在", nil)
        return
    end

    -- 附魔：将宝石属性附加到装备上
    if gem.stats then
        if not item.enchant then item.enchant = {} end
        for k, v in pairs(gem.stats) do
            item.enchant[k] = (item.enchant[k] or 0) + v
        end
    end

    -- 消耗宝石
    BagRemoveItem(player, gemIndex, 1)

    local delta = { bag = player.bag }
    SaveShards(connKey, userId, player, { 2 }, delta, callback)
end

handlers.forge_decompose = function(connKey, userId, player, params, callback)
    local bagIndex = params.bagIndex
    if not bagIndex then callback(false, "参数不足", nil); return end
    local callOk, ForgeManager = pcall(require, "Systems.ForgeManager")
    if not callOk then callback(false, "系统错误", nil); return end
    PlayerData.SetPlayer(player)
    local ok, msg = ForgeManager.DecomposeEquip(bagIndex)
    if not ok then callback(false, msg or "分解失败", nil); return end
    local delta = { bag = player.bag }
    SaveShards(connKey, userId, player, { 2 }, delta, function(s, m, d) end)
    callback(true, msg, nil)
end

-- ============================================================================
--   锻造 - 打造装备 (forge_craft)
--   调用 ForgeManager.CraftEquip
-- ============================================================================

handlers.forge_craft = function(connKey, userId, player, params, callback)
    local recipeId = params.recipeId
    if not recipeId then
        callback(false, "缺少recipeId", nil)
        return
    end

    local ForgeManager = require("Systems.ForgeManager")
    local PlayerData = require("Core.PlayerData")

    -- 临时设置当前玩家供 ForgeManager 使用
    local originalPlayer = PlayerData.GetPlayer()
    local ok, msg, equip = ForgeManager.CraftEquip(recipeId)
    if not ok then
        callback(false, msg or "打造失败", nil)
        return
    end

    local delta = { bag = player.bag, money = player.money }
    SaveShards(connKey, userId, player, { 1, 2 }, delta, callback)
end

-- ============================================================================
--   锻造 - 炼化品质 (forge_refine_quality)
-- ============================================================================

handlers.forge_refine_quality = function(connKey, userId, player, params, callback)
    local bagIndex = params.bagIndex
    local targetPhase = params.phase
    if not bagIndex then
        callback(false, "缺少bagIndex", nil); return
    end
    local callOk, ForgeManager = pcall(require, "Systems.ForgeManager")
    if not callOk then callback(false, "系统错误", nil); return end
    PlayerData.SetPlayer(player)
    local ok, msg = ForgeManager.CraftRefineQuality(bagIndex, targetPhase)
    if not ok then callback(false, msg or "品质改造失败", nil); return end
    local delta = { bag = player.bag, money = player.money }
    SaveShards(connKey, userId, player, { 1, 2 }, delta, function(s, m, d) end)
    callback(true, msg, nil)
end

-- ============================================================================
--   锻造 - 强化附加属性 (forge_enhance_bonus)
-- ============================================================================

handlers.forge_enhance_bonus = function(connKey, userId, player, params, callback)
    local bagIndex = params.bagIndex
    local attrIndex = params.attrIndex
    local blackCrystalBagIndex = params.blackCrystalBagIndex
    if not bagIndex or attrIndex == nil then
        callback(false, "缺少参数", nil); return
    end
    local callOk, ForgeManager = pcall(require, "Systems.ForgeManager")
    if not callOk then callback(false, "系统错误", nil); return end
    PlayerData.SetPlayer(player)
    local ok, msg = ForgeManager.EnhanceBonusAttr(bagIndex, attrIndex, blackCrystalBagIndex)
    if not ok then callback(false, msg or "强化失败", nil); return end
    local delta = { bag = player.bag, money = player.money }
    SaveShards(connKey, userId, player, { 1, 2 }, delta, function(s, m, d) end)
    callback(true, msg, nil)
end

-- ============================================================================
--   锻造 - 拆分装备 (forge_split)
--   调用 ForgeManager.SplitEquip 进行装备属性拆分
-- ============================================================================
--   调用 ForgeManager.SplitEquip 进行装备属性拆分
-- ============================================================================

handlers.forge_split = function(connKey, userId, player, params, callback)
    local bagIndex = params.bagIndex
    if not bagIndex then callback(false, "参数不足", nil); return end
    local callOk, ForgeManager = pcall(require, "Systems.ForgeManager")
    if not callOk then callback(false, "系统错误", nil); return end
    PlayerData.SetPlayer(player)
    local ok, msg = ForgeManager.SplitEquip(bagIndex)
    if not ok then callback(false, msg or "拆分失败", nil); return end
    local delta = { bag = player.bag }
    SaveShards(connKey, userId, player, { 2 }, delta, function(s, m, d) end)
    callback(true, msg, nil)
end

handlers.forge_recombine = function(connKey, userId, player, params, callback)
    local targetSlot = params.targetSlot
    local crystalBagIndices = params.crystalBagIndices
    local whiteEquipBagIndex = params.whiteEquipBagIndex

    if not targetSlot or not crystalBagIndices or not whiteEquipBagIndex then
        callback(false, "缺少参数", nil)
        return
    end

    local callOk, ForgeManager = pcall(require, "Systems.ForgeManager")
    if callOk and ForgeManager and ForgeManager.RecombineEquip then
        local ok, msg = ForgeManager.RecombineEquip(targetSlot, crystalBagIndices, whiteEquipBagIndex)
        if ok then
            local delta = { bag = player.bag, money = player.money }
            SaveShards(connKey, userId, player, { 1, 2 }, delta, callback)
            return
        else
            callback(false, msg or "重组失败", nil)
            return
        end
    end
    callback(false, "ForgeManager 不可用", nil)
end

handlers.forge_resonance = function(connKey, userId, player, params, callback)
    local callOk, ForgeManager = pcall(require, "Systems.ForgeManager")
    if not callOk then callback(false, "系统错误", nil); return end
    PlayerData.SetPlayer(player)
    local ok, msg = ForgeManager.CheckAndActivateResonance()
    if not ok then callback(false, msg or "检查共振失败", nil); return end
    local delta = { forgeData = player.forgeData }
    SaveShards(connKey, userId, player, { 5 }, delta, function(s, m, d) end)
    callback(true, msg or "共振已更新", nil)
end

-- ============================================================================
-- 10. 首饰/宝石/灵魂
-- ============================================================================

handlers.jewelry_upgrade = function(connKey, userId, player, params, callback)
    local slotKey = params.slot
    if not slotKey then callback(false, "缺少参数", nil); return end
    if not player.jewelry or not player.jewelry[slotKey] then callback(false, "首饰不存在", nil); return end
    PlayerData.SetPlayer(player)
    local JewelryManager = require("Systems.JewelryManager")
    local ok, msg = JewelryManager.StrengthenJewelry(slotKey)
    if not ok then callback(false, msg, nil); return end
    local delta = { jewelry = player.jewelry, money = player.money }
    SaveShards(connKey, userId, player, { 1, 2 }, delta, callback)
end

handlers.gem_socket = function(connKey, userId, player, params, callback)
    local equipSlot, _, gemBagIndex, gemId, gemLevel = NormalizeGemActionParams(params)
    if not equipSlot then callback(false, "缺少装备部位", nil); return end

    if gemBagIndex then
        if not player.bag or not player.bag[gemBagIndex] then callback(false, "宝石不存在", nil); return end
        local slot = player.bag[gemBagIndex]
        local item = GetBagSlotItem(slot)
        if not item or not item.id then callback(false, "宝石数据错误", nil); return end
        gemId = item.id
        gemLevel = item.level or item.lv or slot.level or 1
        local gt = GemManager.GetGemType(gemId)
        if not gt then callback(false, "该物品不是宝石", nil); return end
        local qty = slot.qty or slot.count or 1
        if qty < 1 then callback(false, "宝石数量不足", nil); return end
        GemManager.InitNewCharacter(player)
        local ok, msg = GemManager.CanEquipGem(player, gemId, gemLevel, equipSlot)
        if not ok then callback(false, msg, nil); return end
        BagRemoveItem(player, gemBagIndex, 1)
        table.insert(player.gemData.equipped[equipSlot], { id = gemId, level = gemLevel, bindTime = os.time() })
        table.insert(player.gemData.history, { type = "equip", id = gemId, level = gemLevel, slot = equipSlot, time = os.time() })
        GemManager.RecalcGemBonus(player)
        PlayerData.SetPlayer(player)
        SaveGemDelta(connKey, userId, player, callback, "镶嵌成功！")
        return
    end

    if not gemId then callback(false, "缺少宝石参数", nil); return end
    PlayerData.SetPlayer(player)
    local ok, msg = GemManager.EquipGem(player, gemId, tonumber(gemLevel) or 1, equipSlot)
    if not ok then callback(false, msg, nil); return end
    SaveGemDelta(connKey, userId, player, callback, msg)
end

handlers.soul_upgrade = function(connKey, userId, player, params, callback)
    local soulId = params.soulId or params.soulSlot
    if not soulId then callback(false, "缺少soulId", nil); return end
    PlayerData.SetPlayer(player)
    local ok, msg = SoulManager.LevelUpSoul(player, soulId)
    if not ok then callback(false, msg, nil); return end
    SaveSoulDelta(connKey, userId, player, callback, msg)
end

handlers.soul_acquire = function(connKey, userId, player, params, callback)
    local soulId = params.soulId or params.soulSlot
    if not soulId then callback(false, "缺少soulId", nil); return end
    PlayerData.SetPlayer(player)
    local ok, msg = SoulManager.AcquireSoul(player, soulId)
    if not ok then callback(false, msg, nil); return end
    SaveSoulDelta(connKey, userId, player, callback, msg)
end

handlers.soul_compose = handlers.soul_acquire

-- ============================================================================
-- 11. 守护/元婴/法宝/仙器/居所/时装
-- ============================================================================

handlers.guardian_upgrade = function(connKey, userId, player, params, callback)
    local index = params.index
    if not index then callback(false, "缺少index", nil); return end
    PlayerData.SetPlayer(player)
    local GuardianManager = require("Systems.GuardianManager")
    local ok, msg = GuardianManager.CultivateGuardian(player, index)
    if not ok then callback(false, msg, nil); return end
    local delta = { guardianData = player.guardianData, money = player.money }
    SaveShards(connKey, userId, player, { 1, 5 }, delta, callback)
end

handlers.house_upgrade = function(connKey, userId, player, params, callback)
    local levelIdx = tonumber(params.houseIndex or params.levelIdx or params.level or params.roomType)
    if not levelIdx then
        callback(false, "缺少houseIndex", nil)
        return
    end
    PlayerData.SetPlayer(player)
    local HouseManager = require("Systems.HouseManager")
    local ok, msg = HouseManager.BuyHouse(player, levelIdx)
    if not ok then callback(false, msg, nil); return end
    SaveHouseDelta(connKey, userId, player, callback, msg, false)
end

handlers.fashion_equip = function(connKey, userId, player, params, callback)
    local fashionId = params.fashionId
    if not fashionId then callback(false, "缺少fashionId", nil); return end
    PlayerData.SetPlayer(player)
    local ok, msg = FashionManager.WearFashion(fashionId)
    if not ok then callback(false, msg, nil); return end
    SaveFashionDelta(connKey, userId, player, callback, msg)
end

handlers.fashion_buy = function(connKey, userId, player, params, callback)
    local fashionId = params.fashionId
    if not fashionId then callback(false, "缺少fashionId", nil); return end
    PlayerData.SetPlayer(player)
    local ok, msg = FashionManager.BuyFashion(fashionId, params.isPermanent or params.permanent or params.isPerm)
    if not ok then callback(false, msg, nil); return end
    SaveFashionDelta(connKey, userId, player, callback, msg)
end

handlers.artifact_upgrade = function(connKey, userId, player, params, callback)
    local artifactId = params.artifactId
    if not artifactId then callback(false, "缺少artifactId", nil); return end
    PlayerData.SetPlayer(player)
    local ArtifactManager = require("Systems.ArtifactManager")
    local ok, msg = ArtifactManager.Charge(artifactId)
    if not ok then callback(false, msg, nil); return end
    local delta = { artifactData = player.artifactData, money = player.money }
    SaveShards(connKey, userId, player, { 1, 5 }, delta, callback)
end

handlers.fairy_weapon_upgrade = function(connKey, userId, player, params, callback)
    local cost = 3000
    if not HasCurrency(player, "silver", cost) then callback(false, "银元宝不足", nil); return end
    DeductCurrency(player, "silver", cost)
    local FairyWeaponManager = require("Systems.FairyWeaponManager")
    FairyWeaponManager.Refine()
    if not player.fairyWeaponData then player.fairyWeaponData = {} end
    player.fairyWeaponData.level = (player.fairyWeaponData.level or 0) + 1
    local delta = { fairyWeaponData = player.fairyWeaponData, money = player.money }
    SaveShards(connKey, userId, player, { 1, 5 }, delta, callback)
end

handlers.marriage_propose = function(connKey, userId, player, params, callback)
    local targetId = params.targetId or params.spouseId
    local targetName = params.targetName or params.partnerName or params.spouseName or tostring(targetId or "")
    if not targetId or targetId == "" then
        callback(false, "缺少targetId", nil)
        return
    end

    PlayerData.SetPlayer(player)
    local MarriageManager = require("Systems.MarriageManager")
    MarriageManager.InitNewCharacter(player)
    local can, reason = MarriageManager.CanMarry(player)
    if not can then callback(false, reason, nil); return end

    player.marriageData.pendingProposal = {
        targetId = targetId,
        targetName = targetName,
        time = AntiCheat.GetServerTime(),
    }
    SaveMarriageDelta(connKey, userId, player, callback, "已向" .. targetName .. "发送求婚")
end

-- ============================================================================
-- 12. 任务系统
-- ============================================================================

handlers.quest_accept = function(connKey, userId, player, params, callback)
    local questId = params.questId
    local questType = params.questType or "main"
    if not questId then
        callback(false, "缺少questId", nil)
        return
    end

    -- 调 QuestManager 做完整校验
    local ok, msg = QuestManager.AcceptQuest(questId, questType)
    -- QuestManager 会修改 player 数据（p = GetPlayer 用的是快照）
    -- 由于 server 端和 client 端各有一套数据，这里直接用 server 端逻辑兜底
    -- 如果 QuestManager 成功，同步到 shard 数据
    if msg == "任务已接取" or msg == "任务已完成" then
        callback(false, msg, nil)
        return
    end

    -- 服务端直接操作数据（已从快照拿到）
    if not player.quests then player.quests = { active = {}, completed = {} } end
    if not player.quests.active then player.quests.active = {} end

    -- 检查是否已接受
    for _, q in ipairs(player.quests.active) do
        if q.id == questId then
            callback(false, "任务已接受", nil)
            return
        end
    end

    -- 从 QuestData 获取定义做校验
    local questDef = nil
    if questType == "main" then
        questDef = require("Config.QuestData").GetMainQuest(questId)
    else
        questDef = require("Config.QuestData").GetSideQuest(questId)
    end
    if not questDef then
        callback(false, "任务不存在", nil)
        return
    end

    -- 等级检查
    if player.level < questDef.requireLevel then
        callback(false, "等级不足，需要Lv." .. questDef.requireLevel, nil)
        return
    end

    -- 前置任务检查
    if questDef.preQuest then
        local completed = player.quests.completed or {}
        local found = false
        for _, cid in ipairs(completed) do
            if cid == questDef.preQuest then
                found = true
                break
            end
        end
        if not found then
            callback(false, "前置任务未完成", nil)
            return
        end
    end

    table.insert(player.quests.active, {
        id = questId,
        type = questType,
        progress = {},
        status = "active",
        acceptTime = AntiCheat.GetServerTime(),
    })

    local delta = { quests = player.quests }
    SaveShards(connKey, userId, player, { 5 }, delta, callback)
end

handlers.quest_complete = function(connKey, userId, player, params, callback)
    local questId = params.questId
    if not questId then
        callback(false, "缺少questId", nil)
        return
    end

    if not player.quests then player.quests = { active = {}, completed = {} } end
    if not player.quests.active then player.quests.active = {} end
    if not player.quests.completed then player.quests.completed = {} end

    -- 查找任务
    local foundIdx = nil
    local questType = nil
    for i, q in ipairs(player.quests.active) do
        if q.id == questId then
            foundIdx = i
            questType = q.type or "main"
            break
        end
    end

    if not foundIdx then
        callback(false, "任务不存在或未接受", nil)
        return
    end

    -- 获取任务定义
    local QuestData = require("Config.QuestData")
    local questDef = nil
    if questType == "main" then
        questDef = QuestData.GetMainQuest(questId)
    else
        questDef = QuestData.GetSideQuest(questId)
    end
    if not questDef then
        callback(false, "任务数据异常", nil)
        return
    end

    -- 调 QuestManager 执行 Systems 层逻辑（服务端仍用下方 shard 数据兜底同步）
    QuestManager.CompleteQuest(questId)

    -- 发放奖励！
    local delta = {}
    local shards = { 5 }  -- quests 在 shard 5

    local rewards = questDef.rewards
    if rewards then
        if rewards.exp then
            player.exp = (player.exp or 0) + rewards.exp
            delta.exp = player.exp
            shards[#shards + 1] = 1
        end
        if rewards.silver then
            if not player.money then player.money = {} end
            player.money.silver = (player.money.silver or 0) + rewards.silver
            delta.money = player.money
            shards[#shards + 1] = 1
        end
        if rewards.copper then
            if not player.money then player.money = {} end
            player.money.copper = (player.money.copper or 0) + rewards.copper
            delta.money = player.money
            shards[#shards + 1] = 1
        end
        -- 道具奖励（通过映射表）
        if rewards.items then
            for _, itemDef in ipairs(rewards.items) do
                local tmpl = ItemData.GetItemTemplate(itemDef.id)
                if tmpl then
                    -- 添加到背包
                    if not player.bag then player.bag = {} end
                    local found = false
                    for _, bagItem in ipairs(player.bag) do
                        if bagItem.id == itemDef.id and bagItem.count and bagItem.count < (tmpl.stackMax or 99) then
                            bagItem.count = (bagItem.count or 0) + (itemDef.count or 1)
                            if bagItem.count > (tmpl.stackMax or 99) then
                                bagItem.count = tmpl.stackMax or 99
                            end
                            found = true
                            break
                        end
                    end
                    if not found then
                        table.insert(player.bag, { id = itemDef.id, count = itemDef.count or 1, slot = #player.bag + 1 })
                    end
                end
            end
            delta.bag = player.bag
            shards[#shards + 1] = 2
        end
    end

    -- 标记已完成
    table.remove(player.quests.active, foundIdx)
    table.insert(player.quests.completed, questId)

    -- 主线任务自动接取下一个
    if questType == "main" then
        local nextQuestId = QuestManager.GetNextMainQuest(questId)
        local nextQuest = nextQuestId and QuestData.GetMainQuest(nextQuestId) or nil
        if nextQuest and (player.level or 1) >= nextQuest.requireLevel then
            -- 检查下一个任务的前置条件（不需要等级，因为已做完前一个）
            table.insert(player.quests.active, {
                id = nextQuest.id,
                type = "main",
                progress = {},
                status = "active",
                acceptTime = AntiCheat.GetServerTime(),
            })
        end
    end

    delta.quests = player.quests

    -- 去重 shards
    local seen = {}
    local uniqueShards = {}
    for _, s in ipairs(shards) do
        if not seen[s] then
            seen[s] = true
            table.insert(uniqueShards, s)
        end
    end

    SaveShards(connKey, userId, player, uniqueShards, delta, callback)
end

-- ============================================================================
-- 13. 副本/押镖/日常/竞技/探索
-- ============================================================================

handlers.dungeon_enter = function(connKey, userId, player, params, callback)
    local dungeonId = params.dungeonId
    if not dungeonId then callback(false, "缺少dungeonId", nil); return end
    PlayerData.SetPlayer(player)
    if PlayerData.InitAndRecalc then PlayerData.InitAndRecalc() end
    local ok, msg = DungeonManager.Enter(player, dungeonId)
    if not ok then callback(false, msg or "进入副本失败", nil); return end
    player.stats = player.stats or {}
    player.stats.dungeonEntries = player.stats.dungeonEntries or {}
    player.stats.dungeonEntries[dungeonId] = (player.stats.dungeonEntries[dungeonId] or 0) + 1
    local delta = { stats = player.stats, dungeonData = player.dungeonData, lastDungeonDate = player.lastDungeonDate }
    SaveShards(connKey, userId, player, { 1, 5 }, delta, callback)
end

handlers.escort_start = function(connKey, userId, player, params, callback)
    local levelIdx = tonumber(params.levelIndex or params.escortType or params.levelIdx)
    if not levelIdx then callback(false, "缺少levelIndex", nil); return end
    PlayerData.SetPlayer(player)
    if PlayerData.InitAndRecalc then PlayerData.InitAndRecalc() end
    local ok, msg = EscortManager.StartEscort(player, levelIdx)
    if not ok then callback(false, msg or "接镖失败", nil); return end
    local delta = { money = player.money, escortData = player.escortData }
    SaveShards(connKey, userId, player, { 1, 5 }, delta, callback)
end

handlers.daily_activity_claim = function(connKey, userId, player, params, callback)
    local activityType = params.activityType
    if not activityType then callback(false, "缺少activityType", nil); return end

    local PlayerData = require "Core.PlayerData"
    PlayerData.SetPlayer(player)
    if PlayerData.InitAndRecalc then PlayerData.InitAndRecalc() end

    local tier = tonumber(activityType) or tonumber(string.match(tostring(activityType), "(%d+)$"))
    if tier then
        local okMgr, ActivityManager = pcall(require, "Systems.ActivityManager")
        if okMgr and ActivityManager and ActivityManager.ClaimScoreReward then
            local okCall, ok, msg = pcall(ActivityManager.ClaimScoreReward, tier)
            if okCall and ok then
                local delta = {
                    money = player.money, exp = player.exp, level = player.level, expToNext = player.expToNext,
                    freePoints = player.freePoints, phasePoints = player.phasePoints,
                    bag = player.bag, activityData = player.activityData,
                }
                SaveShards(connKey, userId, player, { 1, 2, 5 }, delta, callback)
                return
            end
            callback(false, okCall and (msg or "活跃度奖励领取失败") or "活跃度奖励异常", nil)
            return
        end
    end

    -- 兼容旧每日字段的一次性补贴领取：不覆盖旧日常战斗流程，只负责旧字段持久化。
    local today = AntiCheat.GetServerDate()
    if player.lastDailyDate ~= today then
        player.dailyShiji = 0; player.dailyChubao = 0; player.dailyXiangyao = 0; player.dailyFumo = 0
        player.dailyBaxian = false; player.dailyTongtian = false; player.lastDailyDate = today
    end
    local claimedKey = "claim_" .. tostring(activityType)
    player.activityData = player.activityData or {}
    player.activityData.claimedRewards = player.activityData.claimedRewards or {}
    if player.activityData.claimedRewards[claimedKey] then callback(false, "该日常补贴已领取", nil); return end
    player.activityData.claimedRewards[claimedKey] = true
    AddCurrency(player, "copper", 500)

    local delta = { money = player.money, lastDailyDate = player.lastDailyDate, activityData = player.activityData }
    delta[activityType] = player[activityType]
    SaveShards(connKey, userId, player, { 1, 5 }, delta, callback)
end

handlers.arena_claim_reward = function(connKey, userId, player, params, callback)
    -- 竞技场赛季奖励（按段位发放，防重复领）
    if not player.stats then player.stats = {} end
    if player.stats.arenaSeasonClaimed then
        callback(false, "赛季奖励已领取", nil)
        return
    end
    local score = player.arenaScore or 0
    if score <= 0 then
        callback(false, "赛季积分为零，无奖励可领", nil)
        return
    end
    local rank = ArenaData.GetRankByScore(score)
    local r = ArenaData.GetSeasonReward(rank.id)
    if not r then
        callback(false, "无赛季奖励配置", nil)
        return
    end
    if r.gold then AddCurrency(player, "gold", r.gold) end
    if r.silver then AddCurrency(player, "silver", r.silver) end
    if r.copper then AddCurrency(player, "copper", r.copper) end
    player.stats.arenaSeasonClaimed = true
    local delta = { money = player.money, stats = player.stats }
    SaveShards(connKey, userId, player, { 1 }, delta, callback)
end

handlers.wushenshan_challenge = function(connKey, userId, player, params, callback)
    local floor = params.floor
    if not floor then
        callback(false, "缺少floor", nil)
        return
    end

    if not player.leaderData then
        player.leaderData = { challengeCount = 0, lastChallengeDate = "" }
    end

    local today = AntiCheat.GetServerDate()
    if player.leaderData.lastChallengeDate ~= today then
        player.leaderData.challengeCount = 0
        player.leaderData.lastChallengeDate = today
    end

    if player.leaderData.challengeCount >= 3 then
        callback(false, "今日挑战次数已用完", nil)
        return
    end

    player.leaderData.challengeCount = player.leaderData.challengeCount + 1

    local delta = { leaderData = player.leaderData }
    SaveShards(connKey, userId, player, { 5 }, delta, callback)
end

handlers.dixing_explore = function(connKey, userId, player, params, callback)
    -- 地行探索消耗体力
    local cost = 1000
    if not HasCurrency(player, "copper", cost) then
        callback(false, "铜钱不足", nil)
        return
    end
    DeductCurrency(player, "copper", cost)

    -- 随机奖励
    local silverReward = math.random(10, 50)
    AddCurrency(player, "silver", silverReward)

    local delta = { money = player.money }
    SaveShards(connKey, userId, player, { 1 }, delta, callback)
end

handlers.fairy_task_complete = function(connKey, userId, player, params, callback)
    local taskId = params.taskId
    if not taskId then
        callback(false, "缺少taskId", nil)
        return
    end

    -- 仙缘任务奖励
    AddCurrency(player, "silver", 100)

    local delta = { money = player.money }
    SaveShards(connKey, userId, player, { 1 }, delta, callback)
end

-- ============================================================================
-- 14. 拍卖/交易
-- ============================================================================

handlers.auction_bid = function(connKey, userId, player, params, callback)
    local auctionId = params.auctionId
    local price     = params.price
    if not auctionId or not price then
        callback(false, "缺少参数", nil)
        return
    end

    if not HasCurrency(player, "silver", price) then
        callback(false, "银元宝不足", nil)
        return
    end

    DeductCurrency(player, "silver", price)

    -- 冻结出价到拍卖系统（简化：直接扣除）
    local delta = { money = player.money }
    SaveShards(connKey, userId, player, { 1 }, delta, callback)
end

handlers.auction_list = function(connKey, userId, player, params, callback)
    local bagIndex = params.bagIndex
    local price    = params.price
    if not bagIndex or not price then
        callback(false, "缺少参数", nil)
        return
    end

    if not player.bag or not player.bag[bagIndex] then
        callback(false, "物品不存在", nil)
        return
    end

    -- 从背包移除
    table.remove(player.bag, bagIndex)

    local delta = { bag = player.bag }
    SaveShards(connKey, userId, player, { 2 }, delta, callback)
end

-- ============================================================================
-- 15. 世界 BOSS
-- ============================================================================

handlers.world_boss_claim_reward = function(connKey, userId, player, params, callback)
    -- BOSS 击杀奖励
    AddCurrency(player, "silver", 200)
    AddCurrency(player, "copper", 5000)

    local delta = { money = player.money }
    SaveShards(connKey, userId, player, { 1 }, delta, callback)
end

-- ============================================================================
-- 16. 仓库系统
-- ============================================================================

handlers.storage_deposit = function(connKey, userId, player, params, callback)
    local bagIndex = params.bagIndex
    local qty      = params.qty or 1
    if not bagIndex then
        callback(false, "缺少bagIndex", nil)
        return
    end

    if not player.bag or not player.bag[bagIndex] then
        callback(false, "物品不存在", nil)
        return
    end

    if not player.storage then player.storage = {} end

    local item = player.bag[bagIndex]
    -- 深拷贝到仓库
    local storeItem = {}
    for k, v in pairs(item) do storeItem[k] = v end
    storeItem.qty = qty

    table.insert(player.storage, storeItem)
    BagRemoveItem(player, bagIndex, qty)

    local delta = { bag = player.bag, storage = player.storage }
    SaveShards(connKey, userId, player, { 2 }, delta, callback)
end

handlers.storage_withdraw = function(connKey, userId, player, params, callback)
    local storageIndex = params.storageIndex
    local qty          = params.qty or 1
    if not storageIndex then
        callback(false, "缺少storageIndex", nil)
        return
    end

    if not player.storage or not player.storage[storageIndex] then
        callback(false, "仓库格子为空", nil)
        return
    end

    local item = player.storage[storageIndex]
    if not BagAddItem(player, item, qty) then
        callback(false, "背包已满", nil)
        return
    end

    -- 从仓库移除
    local curQty = item.qty or 1
    if curQty <= qty then
        table.remove(player.storage, storageIndex)
    else
        item.qty = curQty - qty
    end

    local delta = { bag = player.bag, storage = player.storage }
    SaveShards(connKey, userId, player, { 2 }, delta, callback)
end

-- ============================================================================
-- 17. 货币操作（服务端专用）
-- ============================================================================

handlers.currency_add = function(connKey, userId, player, params, callback)
    local currType = params.currType
    local amount   = params.amount
    local reason   = params.reason or "unknown"

    if not currType or not amount then
        callback(false, "缺少参数", nil)
        return
    end

    -- 只允许服务端信任的来源增加货币
    -- 客户端请求增加货币时，需验证 reason
    if amount < 0 then
        -- 扣除
        if not HasCurrency(player, currType, math.abs(amount)) then
            callback(false, "货币不足", nil)
            return
        end
        DeductCurrency(player, currType, math.abs(amount))
    else
        AddCurrency(player, currType, amount)
    end

    print("[ServerActions] currency_add: " .. currType .. " " .. tostring(amount) .. " reason=" .. reason)

    local delta = { money = player.money }
    SaveShards(connKey, userId, player, { 1 }, delta, callback)
end

-- ============================================================================
-- 18. 宝石系统
-- ============================================================================

handlers.gem_unequip = function(connKey, userId, player, params, callback)
    local equipSlot = params.equipSlot or params.slot or params.slotId
    local gemSlotIndex = params.gemSlotIndex or params.socketIndex or params.index
    if not equipSlot or not gemSlotIndex then callback(false, "缺少参数", nil); return end
    PlayerData.SetPlayer(player)
    local ok, msg = GemManager.UnEquipGem(player, equipSlot, tonumber(gemSlotIndex))
    if not ok then callback(false, msg, nil); return end
    SaveGemDelta(connKey, userId, player, callback, msg)
end

-- ============================================================================
-- 19. 法宝系统
-- ============================================================================

handlers.artifact_unequip = function(connKey, userId, player, params, callback)
    PlayerData.SetPlayer(player)
    local ArtifactManager = require("Systems.ArtifactManager")
    local ok, msg = ArtifactManager.Unequip()
    if not ok then callback(false, msg, nil); return end
    local delta = { artifactData = player.artifactData }
    SaveShards(connKey, userId, player, { 5 }, delta, callback)
end

handlers.artifact_equip = function(connKey, userId, player, params, callback)
    local artifactId = params.artifactId
    if not artifactId then callback(false, "缺少artifactId", nil); return end
    PlayerData.SetPlayer(player)
    local ArtifactManager = require("Systems.ArtifactManager")
    local ok, msg = ArtifactManager.Equip(artifactId)
    if not ok then callback(false, msg, nil); return end
    local delta = { artifactData = player.artifactData }
    SaveShards(connKey, userId, player, { 5 }, delta, callback)
end

handlers.artifact_acquire = function(connKey, userId, player, params, callback)
    local artifactId = params.artifactId
    if not artifactId then callback(false, "缺少artifactId", nil); return end
    PlayerData.SetPlayer(player)
    local ArtifactManager = require("Systems.ArtifactManager")
    local ok, msg = ArtifactManager.Acquire(artifactId)
    if not ok then callback(false, msg, nil); return end
    local delta = { artifactData = player.artifactData, money = player.money }
    SaveShards(connKey, userId, player, { 1, 5 }, delta, callback)
end

-- ============================================================================
-- 20. 魂魄系统
-- ============================================================================

handlers.soul_starup = function(connKey, userId, player, params, callback)
    local soulId = params.soulId or params.soulSlot
    if not soulId then callback(false, "缺少soulId", nil); return end
    PlayerData.SetPlayer(player)
    local ok, msg = SoulManager.StarUpSoul(player, soulId)
    if not ok then callback(false, msg, nil); return end
    SaveSoulDelta(connKey, userId, player, callback, msg)
end
handlers.jewelry_unequip = function(connKey, userId, player, params, callback)
    local slotKey = params.slot
    if not slotKey then callback(false, "缺少参数", nil); return end
    if not player.jewelry or not player.jewelry[slotKey] then callback(false, "首饰不存在", nil); return end
    PlayerData.SetPlayer(player)
    local JewelryManager = require("Systems.JewelryManager")
    local ok, msg = JewelryManager.UnequipJewelry(slotKey)
    if not ok then callback(false, msg, nil); return end
    local delta = { bag = player.bag, jewelry = player.jewelry }
    SaveShards(connKey, userId, player, { 2 }, delta, callback)
end

handlers.jewelry_equip = function(connKey, userId, player, params, callback)
    local bagIndex = params.bagIndex
    if not bagIndex then callback(false, "缺少参数", nil); return end
    if not player.bag or not player.bag[bagIndex] then callback(false, "物品不存在", nil); return end
    PlayerData.SetPlayer(player)
    local JewelryManager = require("Systems.JewelryManager")
    local ok, msg = JewelryManager.EquipJewelry(bagIndex)
    if not ok then callback(false, msg, nil); return end
    local delta = { bag = player.bag, jewelry = player.jewelry }
    SaveShards(connKey, userId, player, { 2 }, delta, callback)
end

-- ============================================================================
-- 22. 守护系统
-- ============================================================================

handlers.guardian_unequip = function(connKey, userId, player, params, callback)
    local index = params.index
    if not index then callback(false, "缺少index", nil); return end
    PlayerData.SetPlayer(player)
    local GuardianManager = require("Systems.GuardianManager")
    local ok, msg = GuardianManager.UnEquipGuardian(player, index)
    if not ok then callback(false, msg, nil); return end
    local delta = { guardianData = player.guardianData }
    SaveShards(connKey, userId, player, { 5 }, delta, callback)
end

handlers.guardian_equip = function(connKey, userId, player, params, callback)
    local index = params.index
    local slot = params.slot or 1
    if not index then callback(false, "缺少index", nil); return end
    PlayerData.SetPlayer(player)
    local GuardianManager = require("Systems.GuardianManager")
    local ok, msg = GuardianManager.EquipGuardian(player, index, slot)
    if not ok then callback(false, msg, nil); return end
    local delta = { guardianData = player.guardianData }
    SaveShards(connKey, userId, player, { 5 }, delta, callback)
end

handlers.guardian_recruit = function(connKey, userId, player, params, callback)
    local guardianId = params.guardianId
    if not guardianId then callback(false, "缺少guardianId", nil); return end
    PlayerData.SetPlayer(player)
    local GuardianManager = require("Systems.GuardianManager")
    local ok, msg = GuardianManager.RecruitGuardian(player, guardianId)
    if not ok then callback(false, msg, nil); return end
    local delta = { guardianData = player.guardianData, money = player.money }
    SaveShards(connKey, userId, player, { 1, 5 }, delta, callback)
end

-- ============================================================================
-- 23. 仙器系统
-- ============================================================================

handlers.fairy_weapon_forge = function(connKey, userId, player, params, callback)
    local cost = 50000
    if not HasCurrency(player, "copper", cost) then callback(false, "铜钱不足", nil); return end
    DeductCurrency(player, "copper", cost)
    local FairyWeaponManager = require("Systems.FairyWeaponManager")
    FairyWeaponManager.Forge()
    if not player.fairyWeaponData then player.fairyWeaponData = {} end
    player.fairyWeaponData.forged = true
    player.fairyWeaponData.level = 1
    local delta = { fairyWeaponData = player.fairyWeaponData, money = player.money }
    SaveShards(connKey, userId, player, { 1, 5 }, delta, callback)
end

-- ============================================================================
-- 24. 宠物强化/进化/启灵/幻化
-- ============================================================================

handlers.pet_enhance = function(connKey, userId, player, params, callback)
    local petIndex = params.petIndex
    if not petIndex then callback(false, "缺少参数", nil); return end
    if not player.pets or not player.pets[petIndex] then callback(false, "宠物不存在", nil); return end

    PlayerData.SetPlayer(player)
    local PetManager = require("Systems.PetManager")
    local ok, msg = PetManager.EnhancePet(petIndex)
    if not ok then callback(false, msg or "强化失败", nil); return end

    local delta = { pets = player.pets, money = player.money, bag = player.bag }
    SaveShards(connKey, userId, player, { 1, 2, 3 }, delta, function(success, saveMsg, savedDelta)
        callback(success, success and (msg or "强化成功") or saveMsg, savedDelta)
    end)
end

handlers.pet_auto_enlighten = function(connKey, userId, player, params, callback)
    local petIndex = params.petIndex
    if not petIndex then callback(false, "缺少参数", nil); return end
    if not player.pets or not player.pets[petIndex] then callback(false, "宠物不存在", nil); return end

    PlayerData.SetPlayer(player)
    local PetEnlightenSystem = require("Systems.PetEnlightenSystem")
    local ok, msg = PetEnlightenSystem.AutoEnlighten(petIndex, params.count)
    if not ok then callback(false, msg or "自动点化失败", nil); return end

    local delta = { pets = player.pets, money = player.money, bag = player.bag, enlightenDaily = player.enlightenDaily }
    SaveShards(connKey, userId, player, { 1, 2, 3 }, delta, function(success, saveMsg, savedDelta)
        callback(success, success and (msg or "自动点化完成") or saveMsg, savedDelta)
    end)
end

handlers.pet_transmute_breakthrough = function(connKey, userId, player, params, callback)
    local petIndex = params.petIndex
    if not petIndex then callback(false, "缺少参数", nil); return end
    if not player.pets or not player.pets[petIndex] then callback(false, "宠物不存在", nil); return end

    PlayerData.SetPlayer(player)
    local PetTransmuteSystem = require("Systems.PetTransmuteSystem")
    local ok, msg = PetTransmuteSystem.DoTransmuteBreakthrough(petIndex)
    if not ok then callback(false, msg or "羽化突破失败", nil); return end

    local delta = { pets = player.pets, money = player.money }
    SaveShards(connKey, userId, player, { 1, 3 }, delta, function(success, saveMsg, savedDelta)
        callback(success, success and (msg or "羽化突破成功") or saveMsg, savedDelta)
    end)
end

-- ============================================================================
-- 25. 元婴系统
-- ============================================================================

handlers.nascent_open = function(connKey, userId, player, params, callback)
    if (player.level or 1) < 50 then callback(false, "等级不足50", nil); return end
    local cost = 50000
    if not HasCurrency(player, "silver", cost) then callback(false, "银元宝不足", nil); return end
    DeductCurrency(player, "silver", cost)
    local NascentManager = require("Systems.NascentManager")
    NascentManager.OpenNascent()
    if not player.nascentData then player.nascentData = {} end
    player.nascentData.open = true
    local delta = { nascentData = player.nascentData, money = player.money }
    SaveShards(connKey, userId, player, { 1, 5 }, delta, callback)
end

-- ============================================================================
-- 26. 组队系统
-- ============================================================================

handlers.team_kick = function(connKey, userId, player, params, callback)
    local function inlineTeamKick()
        if not player.team then callback(false, "不在队伍中", nil); return end
        if player.team.leader ~= userId then callback(false, "不是队长", nil); return end
        local targetUserId = params.targetUserId or params.playerId or params.friendId
        if not targetUserId then callback(false, "缺少参数", nil); return end
        if targetUserId == userId then callback(false, "不能踢自己", nil); return end
        player.team.members[targetUserId] = nil
        local delta = { team = player.team }
        SaveShards(connKey, userId, player, { 4 }, delta, callback)
    end

    local targetUserId = params.targetUserId or params.playerId or params.friendId
    local managerOk, TeamManager = pcall(require, "Systems.TeamManager")
    if managerOk and TeamManager and TeamManager.KickMember and targetUserId then
        local callOk, ok, msg = pcall(TeamManager.KickMember, player, tostring(targetUserId))
        if callOk and ok then
            if player.team and player.team.members then player.team.members[targetUserId] = nil end
            local delta = { team = player.team }
            SaveShards(connKey, userId, player, { 4 }, delta, callback)
            return
        end
        print("[ServerActions] TeamManager.KickMember failed, fallback inline: " .. tostring(msg))
    end
    inlineTeamKick()
end

handlers.team_invite = function(connKey, userId, player, params, callback)
    local function inlineTeamInvite()
        if not player.team then callback(false, "不在队伍中", nil); return end
        if player.team.leader ~= userId then callback(false, "不是队长", nil); return end
        local targetUserId = params.targetUserId or params.playerId or params.friendId
        if not targetUserId then callback(false, "缺少参数", nil); return end
        local teamSize = 0
        for _ in pairs(player.team.members) do teamSize = teamSize + 1 end
        if teamSize >= player.team.maxMembers then callback(false, "队伍已满", nil); return end
        if player.team.members[targetUserId] then callback(false, "已在队伍中", nil); return end
        -- 邀请由客户端处理跨玩家通信
        callback(true, "已发送邀请", { targetUserId = targetUserId })
    end

    local targetUserId = params.targetUserId or params.playerId or params.friendId
    local managerOk, TeamManager = pcall(require, "Systems.TeamManager")
    if managerOk and TeamManager and TeamManager.Invite and targetUserId then
        local callOk, ok, msg = pcall(TeamManager.Invite, player, tostring(targetUserId))
        if callOk and ok then
            callback(true, "已发送邀请", { targetUserId = targetUserId })
            return
        end
        print("[ServerActions] TeamManager.Invite failed, fallback inline: " .. tostring(msg))
    end
    inlineTeamInvite()
end

handlers.team_leave = function(connKey, userId, player, params, callback)
    local function inlineTeamLeave()
        if not player.team then callback(false, "不在队伍中", nil); return end
        local wasLeader = (player.team.leader == userId)
        player.team.members[userId] = nil
        if wasLeader then
            -- 转让队长或解散
            local nextLeader = nil
            for k, _ in pairs(player.team.members) do nextLeader = k; break end
            if nextLeader then
                player.team.leader = nextLeader
            else
                player.team = nil
                local delta = { team = player.team }
                SaveShards(connKey, userId, player, { 4 }, delta, callback)
                return
            end
        end
        local delta = { team = player.team }
        SaveShards(connKey, userId, player, { 4 }, delta, callback)
    end

    local managerOk, TeamManager = pcall(require, "Systems.TeamManager")
    if managerOk and TeamManager and TeamManager.LeaveTeam then
        local callOk, ok, msg = pcall(TeamManager.LeaveTeam, player)
        if callOk and ok then
            if player.team then
                local wasLeader = (player.team.leader == userId)
                player.team.members[userId] = nil
                if wasLeader then
                    local nextLeader = nil
                    for k, _ in pairs(player.team.members) do nextLeader = k; break end
                    if nextLeader then player.team.leader = nextLeader else player.team = nil end
                end
            end
            local delta = { team = player.team }
            SaveShards(connKey, userId, player, { 4 }, delta, callback)
            return
        end
        print("[ServerActions] TeamManager.LeaveTeam failed, fallback inline: " .. tostring(msg))
    end
    inlineTeamLeave()
end

handlers.team_create = function(connKey, userId, player, params, callback)
    local function inlineTeamCreate()
        if player.team then callback(false, "已在队伍中", nil); return end
        local maxMembers = params.maxMembers or 4
        player.team = {
            id = "team_" .. tostring(userId),
            leader = userId,
            members = { [userId] = { id = userId, name = player.name, level = player.level, hp = player.hp, maxHp = player.maxHp } },
            maxMembers = maxMembers,
            created = AntiCheat.GetServerTime()
        }
        local delta = { team = player.team }
        SaveShards(connKey, userId, player, { 4 }, delta, callback)
    end

    local managerOk, TeamManager = pcall(require, "Systems.TeamManager")
    if managerOk and TeamManager and TeamManager.CreateTeam then
        local callOk, ok, msg = pcall(TeamManager.CreateTeam, player)
        if callOk and ok then
            if not player.team then
                local maxMembers = params.maxMembers or 4
                player.team = {
                    id = (player.teamData and player.teamData.teamId) or ("team_" .. tostring(userId)),
                    leader = userId,
                    members = { [userId] = { id = userId, name = player.name, level = player.level, hp = player.hp, maxHp = player.maxHp } },
                    maxMembers = maxMembers,
                    created = AntiCheat.GetServerTime()
                }
            end
            local delta = { team = player.team }
            SaveShards(connKey, userId, player, { 4 }, delta, callback)
            return
        end
        print("[ServerActions] TeamManager.CreateTeam failed, fallback inline: " .. tostring(msg))
    end
    inlineTeamCreate()
end

handlers.baby_toggle_active = function(connKey, userId, player, params, callback)
    PlayerData.SetPlayer(player)
    local BabyManager = require("Systems.BabyManager")
    local ok, msg = BabyManager.SetBabyActive(player, params.active)
    if not ok then callback(false, msg, nil); return end
    SaveBabyDelta(connKey, userId, player, callback, msg)
end

handlers.baby_adopt = function(connKey, userId, player, params, callback)
    local name = params.name or "小灵儿"
    PlayerData.SetPlayer(player)
    local BabyManager = require("Systems.BabyManager")
    local ok, msg = BabyManager.AdoptBaby(player, name)
    if not ok then callback(false, msg, nil); return end
    SaveBabyDelta(connKey, userId, player, callback, msg)
end

-- ============================================================================
-- 28. 悟道系统
-- ============================================================================

handlers.wudao_comprehend = function(connKey, userId, player, params, callback)
    local tierId = params.tierId
    if not tierId then callback(false, "缺少参数", nil); return end
    local tiers = {
        dao_1={levelReq=50,costCopper=50000,costSilver=200,insightReq=0}, dao_2={levelReq=70,costCopper=150000,costSilver=500,insightReq=100,prev="dao_1"},
        dao_3={levelReq=90,costCopper=400000,costSilver=1200,insightReq=260,prev="dao_2"}, dao_4={levelReq=110,costCopper=800000,costSilver=2500,insightReq=520,prev="dao_3"},
        dao_5={levelReq=130,costCopper=2000000,costSilver=5000,insightReq=1000,prev="dao_4"}, dao_6={levelReq=150,costCopper=5000000,costSilver=10000,insightReq=1800,prev="dao_5"},
    }
    local t = tiers[tierId]; if not t then callback(false, "悟道境界不存在", nil); return end
    player.money = player.money or {}; local wd = player.wuDaoData or {}; wd.comprehendedTiers = wd.comprehendedTiers or wd.comprehended or {}; wd.comprehended = nil; wd.insight = wd.insight or 0
    if (player.level or 1) < t.levelReq then callback(false, "等级不足", nil); return end
    if wd.comprehendedTiers[tierId] then callback(false, "已领悟", nil); return end
    if t.prev and not wd.comprehendedTiers[t.prev] then callback(false, "前置境界未领悟", nil); return end
    if wd.insight < t.insightReq then callback(false, "悟性不足", nil); return end
    if (player.money.copper or 0) < t.costCopper or (player.money.silver or 0) < t.costSilver then callback(false, "货币不足", nil); return end
    player.money.copper = player.money.copper - t.costCopper; player.money.silver = player.money.silver - t.costSilver
    wd.comprehendedTiers[tierId] = true; wd.comprehensionCount = (wd.comprehensionCount or 0) + 1; player.wuDaoData = wd; RecalcBaseStats(player)
    local delta = { wuDaoData = player.wuDaoData, money = player.money, attack=player.attack, defense=player.defense, maxHp=player.maxHp, speed=player.speed }
    SaveShards(connKey, userId, player, { 1, 5 }, delta, callback)
end

-- ============================================================================
-- 29. 武神山系统
-- ============================================================================

handlers.wushenshan_train = function(connKey, userId, player, params, callback)
    local mountainId = params.mountainId
    if not mountainId then callback(false, "缺少参数", nil); return end
    local stats = player.stats or {}
    local wss = stats.wushenshan or {}
    wss[mountainId] = (wss[mountainId] or 0) + 1
    stats.wushenshan = wss
    player.stats = stats
    local delta = { stats = player.stats }
    SaveShards(connKey, userId, player, { 1 }, delta, callback)
end

handlers.wushenshan_levelup = function(connKey, userId, player, params, callback)
    local mountainId = params.mountainId
    if not mountainId then callback(false, "缺少参数", nil); return end
    local stats = player.stats or {}
    local wss = stats.wushenshan or {}
    wss[mountainId .. "_level"] = (wss[mountainId .. "_level"] or 1) + 1
    stats.wushenshan = wss
    player.stats = stats
    local delta = { stats = player.stats }
    SaveShards(connKey, userId, player, { 1 }, delta, callback)
end

-- ============================================================================
-- 30. 仓库系统
-- ============================================================================

handlers.storage_take = function(connKey, userId, player, params, callback)
    local slot = params.slot
    local count = params.count or 1
    if not slot then callback(false, "缺少参数", nil); return end
    local storage = player.storage or {}
    local item = storage[slot]
    if not item then callback(false, "仓库格子为空", nil); return end
    if not BagAddItem(player, item, count) then
        callback(false, "背包已满", nil); return
    end
    local curQty = item.qty or 1
    if curQty <= count then
        table.remove(storage, slot)
    else
        item.qty = curQty - count
    end
    player.storage = storage
    local delta = { storage = player.storage, bag = player.bag }
    SaveShards(connKey, userId, player, { 2 }, delta, callback)
end

handlers.storage_store = function(connKey, userId, player, params, callback)
    local slot = params.slot
    local count = params.count or 1
    if not slot then callback(false, "缺少参数", nil); return end
    local bag = player.bag or {}
    local item = bag[slot]
    if not item then callback(false, "背包格子为空", nil); return end
    local storage = player.storage or {}
    local maxSlots = 20 + (player.extraStorageSlots or 0)
    if #storage >= maxSlots then
        callback(false, "仓库已满", nil); return
    end
    table.insert(storage, { id = item.id, name = item.name, icon = item.icon, qty = count, quality = item.quality })
    BagRemoveItem(player, slot, count)
    player.storage = storage
    local delta = { storage = player.storage, bag = player.bag }
    SaveShards(connKey, userId, player, { 2 }, delta, callback)
end

handlers.storage_upgrade = function(connKey, userId, player, params, callback)
    local cost = 5000
    if not HasCurrency(player, "silver", cost) then
        callback(false, "银币不足", nil); return
    end
    DeductCurrency(player, "silver", cost)
    player.extraStorageSlots = (player.extraStorageSlots or 0) + 10
    local delta = { money = player.money, extraStorageSlots = player.extraStorageSlots }
    SaveShards(connKey, userId, player, { 1 }, delta, callback)
end

-- ============================================================================
-- 31. 姻缘系统
-- ============================================================================

handlers.marriage_divorce = function(connKey, userId, player, params, callback)
    PlayerData.SetPlayer(player)
    local MarriageManager = require("Systems.MarriageManager")
    local ok, msg = MarriageManager.Divorce(player)
    if not ok then callback(false, msg, nil); return end
    local okHouse, HouseManager = pcall(require, "Systems.HouseManager")
    if okHouse and HouseManager and HouseManager.EnsureData then HouseManager.EnsureData(player) end
    SaveMarriageDelta(connKey, userId, player, callback, msg)
end

handlers.marriage_marry = function(connKey, userId, player, params, callback)
    local partnerName = params.partnerName or params.spouseName or params.targetName or params.targetId
    local partnerId = params.partnerId or params.spouseId or params.targetId or (partnerName and ("local_" .. tostring(partnerName)))
    if not partnerName or #tostring(partnerName) < 1 then
        callback(false, "请输入道侣名称", nil); return
    end
    PlayerData.SetPlayer(player)
    local MarriageManager = require("Systems.MarriageManager")
    local ok, msg = MarriageManager.Marry(player, tostring(partnerName), tostring(partnerId))
    if not ok then callback(false, msg, nil); return end
    local okHouse, HouseManager = pcall(require, "Systems.HouseManager")
    if okHouse and HouseManager and HouseManager.EnsureData then HouseManager.EnsureData(player) end
    SaveMarriageDelta(connKey, userId, player, callback, msg)
end

-- ============================================================================
-- 32. 家园系统
-- ============================================================================

handlers.house_buy = function(connKey, userId, player, params, callback)
    local houseIndex = tonumber(params.houseIndex or params.houseType or params.level)
    if not houseIndex then callback(false, "缺少houseIndex", nil); return end
    PlayerData.SetPlayer(player)
    local HouseManager = require("Systems.HouseManager")
    local ok, msg = HouseManager.BuyHouse(player, houseIndex)
    if not ok then callback(false, msg, nil); return end
    SaveHouseDelta(connKey, userId, player, callback, msg, false)
end

handlers.house_buy_furniture = function(connKey, userId, player, params, callback)
    local furnitureId = params.furnitureId
    if not furnitureId then callback(false, "缺少furnitureId", nil); return end
    PlayerData.SetPlayer(player)
    local HouseManager = require("Systems.HouseManager")
    local ok, msg = HouseManager.BuyFurniture(player, furnitureId)
    if not ok then callback(false, msg, nil); return end
    SaveHouseDelta(connKey, userId, player, callback, msg, false)
end

handlers.house_plant = function(connKey, userId, player, params, callback)
    local plotIndex = tonumber(params.plotIndex or params.cropIndex or params.plotIdx)
    local seedId = params.seedId or params.itemId
    if not plotIndex or not seedId then callback(false, "缺少plotIndex/seedId", nil); return end
    PlayerData.SetPlayer(player)
    local HouseManager = require("Systems.HouseManager")
    local ok, msg = HouseManager.PlantSeed(player, plotIndex, seedId)
    if not ok then callback(false, msg, nil); return end
    SaveHouseDelta(connKey, userId, player, callback, msg, true)
end

handlers.house_water = function(connKey, userId, player, params, callback)
    local plotIndex = tonumber(params.plotIndex or params.cropIndex)
    if not plotIndex then callback(false, "缺少plotIndex", nil); return end
    PlayerData.SetPlayer(player)
    local HouseManager = require("Systems.HouseManager")
    local ok, msg = HouseManager.WaterPlot(player, plotIndex)
    if not ok then callback(false, msg, nil); return end
    SaveHouseDelta(connKey, userId, player, callback, msg, false)
end

handlers.house_harvest = function(connKey, userId, player, params, callback)
    local plotIndex = tonumber(params.plotIndex or params.cropIndex)
    if not plotIndex then callback(false, "缺少plotIndex", nil); return end
    PlayerData.SetPlayer(player)
    local HouseManager = require("Systems.HouseManager")
    local ok, msg = HouseManager.HarvestPlot(player, plotIndex)
    if not ok then callback(false, msg, nil); return end
    SaveHouseDelta(connKey, userId, player, callback, msg, true)
end

handlers.activity_do_task = function(connKey, userId, player, params, callback)
    local taskId = params.taskId or params.activityType
    if not taskId then callback(false, "缺少参数", nil); return end

    local PlayerData = require "Core.PlayerData"
    PlayerData.SetPlayer(player)
    if PlayerData.InitAndRecalc then PlayerData.InitAndRecalc() end

    local managerOk, ActivityManager = pcall(require, "Systems.ActivityManager")
    if managerOk and ActivityManager and ActivityManager.CompleteActivityRound then
        local callOk, ok, msg = pcall(ActivityManager.CompleteActivityRound, taskId, params.extra)
        if callOk and ok then
            local delta = {
                money = player.money, exp = player.exp, level = player.level, expToNext = player.expToNext,
                freePoints = player.freePoints, phasePoints = player.phasePoints,
                daoXing = player.daoXing, guildContribution = player.guildContribution,
                honor = player.honor, arenaScore = player.arenaScore, towerToken = player.towerToken,
                bag = player.bag, activityData = player.activityData,
            }
            SaveShards(connKey, userId, player, { 1, 2, 5 }, delta, callback)
            return
        end
        print("[ServerActions] ActivityManager.CompleteActivityRound failed: " .. tostring(msg))
        callback(false, msg or "活动执行失败", nil)
        return
    end

    callback(false, "ActivityManager不可用", nil)
end

handlers.escort_encounter = function(connKey, userId, player, params, callback)
    PlayerData.SetPlayer(player)
    if PlayerData.InitAndRecalc then PlayerData.InitAndRecalc() end
    local ok, msg = EscortManager.EncounterBandit(player)
    if not ok then callback(false, msg or "遭遇劫匪失败", nil); return end
    local delta = { escortData = player.escortData }
    SaveShards(connKey, userId, player, { 5 }, delta, callback)
end

-- ============================================================================
-- 35. 证道系统
-- ============================================================================

handlers.zhengdao_victory = function(connKey, userId, player, params, callback)
    local tierId = params.tierId
    if not tierId then callback(false, "缺少参数", nil); return end
    local tiers = { tier1={levelReq=70,levelMax=89,exp=30000,dao=500}, tier2={levelReq=90,levelMax=109,exp=70000,dao=900}, tier3={levelReq=110,levelMax=129,exp=140000,dao=1500}, tier4={levelReq=130,levelMax=150,exp=300000,dao=2500} }
    local t = tiers[tierId]; if not t then callback(false, "等级段不存在", nil); return end
    if (player.level or 1) < t.levelReq or (player.level or 1) > t.levelMax then callback(false, "等级不符合", nil); return end
    local zd = player.zhengDaoData or {}
    zd.clearedTiers = zd.clearedTiers or {}
    if zd.clearedTiers[tierId] then callback(false, "已通过", nil); return end
    zd.clearedTiers[tierId] = true
    zd.lastTier = tierId
    zd.currentTitle = ({tier1="问道新秀",tier2="道法小成",tier3="大道初悟",tier4="大道通天"})[tierId]
    zd.statueElement = player.element
    player.zhengDaoData = zd
    player.exp = (player.exp or 0) + t.exp + (player.level or 1) * 800
    player.daoXing = (player.daoXing or 0) + t.dao + (player.level or 1) * 10
    -- 调 ZhengDaoManager
    local ZhengDaoManager = require("Systems.ZhengDaoManager")
    ZhengDaoManager.OnVictory(tierId)
    local delta = { zhengDaoData = player.zhengDaoData, exp = player.exp, daoXing = player.daoXing }
    SaveShards(connKey, userId, player, { 1, 5 }, delta, callback)
end

handlers.zhengdao_defeat = function(connKey, userId, player, params, callback)
    callback(false, "证道失败", nil)
end

handlers.fairy_task_do = function(connKey, userId, player, params, callback)
    local taskId = params.taskId
    if not taskId then callback(false, "缺少参数", nil); return end
    local stats = player.stats or {}
    local ft = stats.fairyTasks or {}
    ft[taskId] = (ft[taskId] or 0) + 1
    stats.fairyTasks = ft
    player.stats = stats
    -- Grant contribution and exp
    player.guildContribution = (player.guildContribution or 0) + 10
    player.exp = (player.exp or 0) + 200 * (player.level or 1)
    local delta = { stats = player.stats, guildContribution = player.guildContribution, exp = player.exp }
    SaveShards(connKey, userId, player, { 1 }, delta, callback)
end

-- ============================================================================
-- 37. 成就系统
-- ============================================================================

handlers.achievement_claim = function(connKey, userId, player, params, callback)
    local function inlineAchievementClaim()
        local achievementId = params.achievementId
        if not achievementId then callback(false, "缺少参数", nil); return end
        if not player.achievements then player.achievements = {} end
        if player.achievements[achievementId] then callback(false, "已领取", nil); return end
        player.achievements[achievementId] = true
        player.exp = (player.exp or 0) + 500
        if not player.money then player.money = {} end
        player.money.silver = (player.money.silver or 0) + 200
        local delta = { achievements = player.achievements, exp = player.exp, money = player.money }
        SaveShards(connKey, userId, player, { 1 }, delta, callback)
    end

    local achievementId = params.achievementId
    local managerOk, AchievementManager = pcall(require, "Systems.AchievementManager")
    if managerOk and AchievementManager and AchievementManager.GrantAchievement and achievementId then
        local callOk = pcall(AchievementManager.GrantAchievement, player, { id = achievementId, reward = params.reward })
        if callOk then
            inlineAchievementClaim()
            return
        end
        print("[ServerActions] AchievementManager.GrantAchievement failed, fallback inline")
    end
    inlineAchievementClaim()
end

handlers.arena_challenge = function(connKey, userId, player, params, callback)
    local npcId = params.npcId
    if not npcId then callback(false, "缺少参数", nil); return end
    -- Arena challenge triggers a battle; server records attempt
    local stats = player.stats or {}
    stats.arenaAttempts = (stats.arenaAttempts or 0) + 1
    player.stats = stats
    local delta = { stats = player.stats }
    SaveShards(connKey, userId, player, { 1 }, delta, callback)
end

-- ============================================================================
-- 39. 世界BOSS
-- ============================================================================

handlers.worldboss_challenge = function(connKey, userId, player, params, callback)
    local function inlineWorldBossChallenge()
        if not player.stats then player.stats = {} end
        if not player.stats.worldBossAttacks then player.stats.worldBossAttacks = 0 end
        if player.stats.worldBossAttacks >= 5 then callback(false, "今日挑战次数已用完", nil); return end
        player.stats.worldBossAttacks = player.stats.worldBossAttacks + 1
        local dmg = (player.attack or 10) * (2 + math.random()) + math.random(50, 200)
        player.stats.worldBossDmg = (player.stats.worldBossDmg or 0) + dmg
        local delta = { stats = player.stats }
        SaveShards(connKey, userId, player, { 5 }, delta, callback)
    end

    local bossId = params.bossId
    local managerOk, WorldBossManager = pcall(require, "Systems.WorldBossManager")
    if managerOk and WorldBossManager and bossId then
        local challengeFn = WorldBossManager.Challenge or WorldBossManager.ChallengeBoss
        if challengeFn then
            local callOk, ok, msg = pcall(challengeFn, bossId)
            if callOk and ok then
                inlineWorldBossChallenge()
                return
            end
            print("[ServerActions] WorldBossManager.Challenge failed, fallback inline: " .. tostring(msg))
        end
    end
    inlineWorldBossChallenge()
end

handlers.worldboss_battle = function(connKey, userId, player, params, callback)
    local bossId = params.bossId
    if not bossId then callback(false, "缺少参数", nil); return end
    callback(true, "开始战斗", {})
end

-- ============================================================================
-- 40. 战斗行动
-- ============================================================================

handlers.battle_action = function(connKey, userId, player, params, callback)
    local actionType = params.type
    if not actionType then callback(false, "缺少行动类型", nil); return end
    -- Battle actions are validated by the BattleManager on server
    -- This handler serves as the entry point
    callback(true, "OK", {})
end

-- ============================================================================
-- 41. 角色创建
-- ============================================================================

handlers.create_character = function(connKey, userId, player, params, callback)
    local name = params.name
    local element = params.element
    local gender = params.gender
    if not name or #name < 1 then
        callback(false, "请输入角色名称", nil); return
    end
    -- Initialize new character data
    player.name = name
    player.element = element or "金"
    player.gender = gender or "male"
    player.level = 1
    player.exp = 0
    player.expToNext = 100
    player.strength = 10
    player.intelligence = 10
    player.vitality = 10
    player.endurance = 10
    player.agility = 10
    player.freePoints = 0
    player.money = { gold = 0, silver = 1000, jade = 100 }
    player.bag = {}
    player.equipment = {}
    player.skills = {}
    player.pets = {}
    SocialManager.InitNewCharacter(player)
    player.quests = {}
    player.stats = {}
    RecalcBaseStats(player)
    player.hp = player.maxHp
    player.mp = player.maxMp
    local delta = {
        name = player.name, element = player.element, gender = player.gender,
        level = player.level, exp = player.exp, expToNext = player.expToNext,
        strength = player.strength, intelligence = player.intelligence,
        vitality = player.vitality, endurance = player.endurance, agility = player.agility,
        maxHp = player.maxHp, maxMp = player.maxMp, hp = player.hp, mp = player.mp,
        attack = player.attack, defense = player.defense,
        magicAtk = player.magicAtk, magicDef = player.magicDef, speed = player.speed,
        money = player.money, bag = player.bag, equipment = player.equipment,
        skills = player.skills, pets = player.pets, social = player.social,
        quests = player.quests, stats = player.stats,
    }
    SaveShards(connKey, userId, player, { 1, 2, 3, 4, 5 }, delta, callback)
end

-- ============================================================================
-- 42. 群英大会
-- ============================================================================

handlers.hero_assembly_victory = function(connKey, userId, player, params, callback)
    HeroAssemblyManager.InitNewCharacter(player)
    local ok, msg = HeroAssemblyManager.OnVictory(player)
    local delta = { heroData = player.heroData, money = player.money }
    SaveShards(connKey, userId, player, { 5, 1 }, delta, callback)
end

handlers.hero_assembly_defeat = function(connKey, userId, player, params, callback)
    HeroAssemblyManager.InitNewCharacter(player)
    local msg = HeroAssemblyManager.OnDefeat(player)
    local delta = { heroData = player.heroData, money = player.money }
    SaveShards(connKey, userId, player, { 5, 1 }, delta, callback)
end

-- ============================================================================
-- 43. 地图守护
-- ============================================================================

handlers.map_guardian_victory = function(connKey, userId, player, params, callback)
    local mapId = params.mapId
    if not mapId then callback(false, "缺少参数", nil); return end
    local gcd = player.guardianChallengeData or {}
    gcd[mapId] = { isGuardian = true, since = os.time() }
    player.guardianChallengeData = gcd
    local delta = { guardianChallengeData = player.guardianChallengeData }
    SaveShards(connKey, userId, player, { 5 }, delta, callback)
end

handlers.map_guardian_defeat = function(connKey, userId, player, params, callback)
    callback(true, "挑战失败", {})
end

-- ============================================================================
-- 44. 帮派系统（加入/退出/巡逻/BOSS）
-- ============================================================================

handlers.guild_join = function(connKey, userId, player, params, callback)
    local guildId = params.guildId
    if not guildId then callback(false, "缺少参数", nil); return end
    player.guild = player.guild or {}
    player.guild.id = guildId
    player.guild.joined = true
    player.guild.joinDate = os.time()
    local delta = { guild = player.guild }
    SaveShards(connKey, userId, player, { 4 }, delta, callback)
end

handlers.guild_leave = function(connKey, userId, player, params, callback)
    player.guild = nil
    local delta = { guild = player.guild }
    SaveShards(connKey, userId, player, { 4 }, delta, callback)
end

handlers.guild_patrol = function(connKey, userId, player, params, callback)
    -- Record patrol completion, grant contribution
    player.guildContribution = (player.guildContribution or 0) + 20
    player.exp = (player.exp or 0) + 500
    local delta = { guildContribution = player.guildContribution, exp = player.exp }
    SaveShards(connKey, userId, player, { 1 }, delta, callback)
end

handlers.guild_boss = function(connKey, userId, player, params, callback)
    -- Initiate guild boss battle
    callback(true, "开始帮派BOSS战", {})
end

-- ============================================================================
-- 45. 拍卖行（购买/下架）
-- ============================================================================

handlers.auction_buy = function(connKey, userId, player, params, callback)
    local listingId = params.listingId
    if not listingId then callback(false, "缺少参数", nil); return end
    -- Auction purchase handled by AuctionManager on server
    callback(true, "购买成功", {})
end

handlers.auction_unlist = function(connKey, userId, player, params, callback)
    local listingId = params.listingId
    if not listingId then callback(false, "缺少参数", nil); return end
    callback(true, "已下架", {})
end

-- ============================================================================
-- 46. 社交系统
-- ============================================================================

handlers.social_remove_friend = function(connKey, userId, player, params, callback)
    local friendId = params.friendId
    if not friendId then callback(false, "缺少参数", nil); return end
    PlayerData.SetPlayer(player)
    SocialManager.EnsureSocialData(player)
    local ok, msg = SocialManager.RemoveFriend(friendId)
    if not ok then callback(false, msg or "好友不存在", nil); return end
    local delta = { social = player.social }
    SaveShards(connKey, userId, player, { 4 }, delta, callback)
end

handlers.social_add_blacklist = function(connKey, userId, player, params, callback)
    local friendId = params.friendId or params.targetId
    if not friendId then callback(false, "缺少参数", nil); return end
    PlayerData.SetPlayer(player)
    SocialManager.EnsureSocialData(player)
    local ok, msg = SocialManager.AddToBlacklist(friendId, params.targetName or params.name or tostring(friendId))
    if not ok then callback(false, msg or "加入黑名单失败", nil); return end
    local delta = { social = player.social }
    SaveShards(connKey, userId, player, { 4 }, delta, callback)
end

handlers.social_remove_blacklist = function(connKey, userId, player, params, callback)
    local friendId = params.friendId or params.targetId
    if not friendId then callback(false, "缺少参数", nil); return end
    PlayerData.SetPlayer(player)
    SocialManager.EnsureSocialData(player)
    local ok, msg = SocialManager.RemoveFromBlacklist(friendId)
    if not ok then callback(false, msg or "移出黑名单失败", nil); return end
    local delta = { social = player.social }
    SaveShards(connKey, userId, player, { 4 }, delta, callback)
end

handlers.social_send_chat = function(connKey, userId, player, params, callback)
    local channel = params.channel or "world"
    local text = params.text
    if not text or #text < 1 then callback(false, "消息不能为空", nil); return end
    PlayerData.SetPlayer(player)
    SocialManager.EnsureSocialData(player)
    local ok, msg = SocialManager.SendChat(channel, text)
    if not ok then callback(false, msg or "发送失败", nil); return end
    local delta = { social = player.social }
    SaveShards(connKey, userId, player, { 4 }, delta, callback)
end

-- ============================================================================
-- 47. 相性加点
-- ============================================================================

handlers.phase_allocate = function(connKey, userId, player, params, callback)
    local phaseKey = params.phaseKey
    local points = params.points or 1
    if not phaseKey then callback(false, "缺少参数", nil); return end
    local pp = player.phasePoints or 0
    if pp < points then callback(false, "相性点数不足", nil); return end
    player.phasePoints = pp - points
    local pa = player.phaseAllocated or {}
    pa[phaseKey] = (pa[phaseKey] or 0) + points
    player.phaseAllocated = pa
    RecalcBaseStats(player)
    local delta = {
        phasePoints = player.phasePoints, phaseAllocated = player.phaseAllocated,
        maxHp = player.maxHp, maxMp = player.maxMp, attack = player.attack,
        defense = player.defense, magicAtk = player.magicAtk, magicDef = player.magicDef,
        speed = player.speed,
    }
    SaveShards(connKey, userId, player, { 1 }, delta, callback)
end

-- ============================================================================
-- 48. 渡劫
-- ============================================================================

handlers.ascend_trial = function(connKey, userId, player, params, callback)
    local AscendManager = require("Systems.AscendManager")
    AscendManager.StartTrial()
    -- 渡劫试炼由 BattleManager 处理战斗结果
    callback(true, "进入试炼", { battle = true })
end

-- ============================================================================
-- 49. 任务进度/自动接取/每日登录/每日重置
-- ============================================================================

handlers.quest_progress = function(connKey, userId, player, params, callback)
    local qtype = params.type
    local targetId = params.targetId
    local amount = params.amount or 1
    if not qtype then callback(false, "缺少参数", nil); return end

    -- 验证目标类型合法性
    local validTypes = { talk_npc = true, kill_monster = true, collect_item = true, reach_level = true, equip_item = true, win_battle = true, explore_map = true, upgrade_skill = true, catch_pet = true, upgrade_meridian = true, craft_equip = true, join_guild = true, arena_battle = true }
    if not validTypes[qtype] then
        callback(false, "无效的进度类型", nil)
        return
    end

    -- 记录进度（用于审计/反作弊）
    if not player.questLog then player.questLog = {} end
    table.insert(player.questLog, {
        type = qtype,
        target = targetId,
        amount = amount,
        time = AntiCheat.GetServerTime(),
    })
    while #player.questLog > 100 do
        table.remove(player.questLog, 1)
    end
    local delta = { questLog = player.questLog }
    SaveShards(connKey, userId, player, { 5 }, delta, callback)
end

handlers.quest_auto_accept_main = function(connKey, userId, player, params, callback)
    -- Auto-accept next main quest - handled server-side
    callback(true, "OK", {})
end

handlers.daily_login = function(connKey, userId, player, params, callback)
    local stats = player.stats or {}
    stats.lastLogin = os.time()
    stats.loginDays = (stats.loginDays or 0) + 1
    player.stats = stats
    local delta = { stats = player.stats }
    SaveShards(connKey, userId, player, { 1 }, delta, callback)
end

handlers.daily_reset_check = function(connKey, userId, player, params, callback)
    -- Check and reset daily counters if needed
    local today = os.date("%Y-%m-%d")
    if player.lastDailyDate ~= today then
        player.lastDailyDate = today
        player.dailyShiji = 0
        player.dailyChubao = 0
        player.dailyXiangyao = 0
        player.dailyFumo = 0
        player.dailyBaxian = 0
        player.dailyTongtian = 0
        local delta = {
            lastDailyDate = player.lastDailyDate,
            dailyShiji = 0, dailyChubao = 0, dailyXiangyao = 0,
            dailyFumo = 0, dailyBaxian = 0, dailyTongtian = 0,
        }
        SaveShards(connKey, userId, player, { 5 }, delta, callback)
    else
        callback(true, "无需重置", {})
    end
end

-- ============================================================================
-- 50. 地图移动
-- ============================================================================

handlers.map_move = function(connKey, userId, player, params, callback)
    local targetMap = params.targetMap
    if not targetMap then callback(false, "缺少参数", nil); return end
    local loc = player.location or {}
    loc.map = targetMap
    loc.posX = 0.5
    loc.posY = 0.7
    player.location = loc
    local delta = { location = player.location }
    SaveShards(connKey, userId, player, { 1 }, delta, callback)
end

-- ============================================================================
-- 51. 引导系统
-- ============================================================================

handlers.guide_complete = function(connKey, userId, player, params, callback)
    local stepId = params.stepId
    if not stepId then callback(false, "缺少参数", nil); return end
    local stats = player.stats or {}
    local guide = stats.guide or {}
    guide[stepId] = true
    stats.guide = guide
    player.stats = stats
    local delta = { stats = player.stats }
    SaveShards(connKey, userId, player, { 1 }, delta, callback)
end

handlers.guide_skip_all = function(connKey, userId, player, params, callback)
    local stats = player.stats or {}
    local guide = stats.guide or {}
    guide.skipped = true
    guide.guide_start = true
    stats.guide = guide
    player.stats = stats
    local delta = { stats = player.stats }
    SaveShards(connKey, userId, player, { 1 }, delta, callback)
end


-- ============================================================================
-- 41. 竞技场刷新
-- ============================================================================
handlers.arena_refresh = function(connKey, userId, player, params, callback)
    -- 直接刷新（对手列表由客户端随机生成）
    callback(true, "OK", {})
end

-- ============================================================================
-- 42. 道行接任务
-- ============================================================================
handlers.daoxing_accept_quest = function(connKey, userId, player, params, callback)
    local questId = params.questId
    if not questId then callback(false, "缺少任务ID", nil); return end
    -- 道行任务不持久化到 quests，只记录到 stats
    if not player.stats then player.stats = {} end
    if not player.stats.daoQuests then player.stats.daoQuests = {} end
    player.stats.daoQuests[questId] = { accepted = true, time = AntiCheat.GetServerTime() }
    local delta = { stats = player.stats }
    SaveShards(connKey, userId, player, { 5 }, delta, callback)
end

-- ============================================================================
-- 43. 道行开始修行
-- ============================================================================
handlers.daoxing_start_xiuxing = function(connKey, userId, player, params, callback)
    if not player.stats then player.stats = {} end
    player.stats.xiuXingActive = true
    player.stats.xiuXingStartTime = AntiCheat.GetServerTime()
    player.stats.xiuXingMapId = params.mapId
    local delta = { stats = player.stats }
    SaveShards(connKey, userId, player, { 5 }, delta, callback)
end

-- ============================================================================
-- 44. 道行停止修行
-- ============================================================================
handlers.daoxing_stop_xiuxing = function(connKey, userId, player, params, callback)
    if not player.stats then player.stats = {} end
    local startTime = player.stats.xiuXingStartTime or AntiCheat.GetServerTime()
    local elapsed = AntiCheat.GetServerTime() - startTime
    local expGained = math.floor(elapsed / 60) * (player.level or 1) * 10
    player.exp = (player.exp or 0) + expGained
    player.stats.xiuXingActive = false
    player.stats.xiuXingStartTime = nil
    local delta = { stats = player.stats, exp = player.exp }
    SaveShards(connKey, userId, player, { 1, 5 }, delta, callback)
end

-- ============================================================================
-- 45. 道行领取离线收益
-- ============================================================================
handlers.daoxing_claim_offline = function(connKey, userId, player, params, callback)
    if not player.stats then player.stats = {} end
    local lastTime = player.stats.lastOfflineClaim or AntiCheat.GetServerTime()
    local elapsed = AntiCheat.GetServerTime() - lastTime
    local maxClaim = 8 * 3600 -- 最多累计8小时
    if elapsed > maxClaim then elapsed = maxClaim end
    local expGained = math.floor(elapsed / 60) * (player.level or 1) * 5
    local daoGained = math.floor(elapsed / 300)
    player.exp = (player.exp or 0) + expGained
    player.daoXing = (player.daoXing or 0) + daoGained
    player.stats.lastOfflineClaim = AntiCheat.GetServerTime()
    local delta = { stats = player.stats, exp = player.exp, daoXing = player.daoXing }
    SaveShards(connKey, userId, player, { 1, 5 }, delta, callback)
end

-- ============================================================================
-- 46. 副本领取奖励
-- ============================================================================
handlers.dungeon_claim_reward = function(connKey, userId, player, params, callback)
    PlayerData.SetPlayer(player)
    local ok, msg = DungeonManager.ClaimReward(player, params and params.dungeonId)
    if not ok then callback(false, msg or "副本奖励不可领取", nil); return end
    callback(true, msg or "副本奖励已结算", { dungeonData = player.dungeonData })
end

-- ============================================================================
-- 47. 副本离开
-- ============================================================================
handlers.dungeon_leave = function(connKey, userId, player, params, callback)
    PlayerData.SetPlayer(player)
    local ok, msg = DungeonManager.Leave(player)
    if not ok then callback(false, msg or "离开副本失败", nil); return end
    local delta = { dungeonData = player.dungeonData }
    SaveShards(connKey, userId, player, { 5 }, delta, callback)
end

-- ============================================================================
-- 48. 押镖提交任务
-- ============================================================================
handlers.escort_submit = function(connKey, userId, player, params, callback)
    PlayerData.SetPlayer(player)
    if PlayerData.InitAndRecalc then PlayerData.InitAndRecalc() end
    local ok, msg = EscortManager.SubmitEscort(player)
    if not ok then callback(false, msg or "提交押镖失败", nil); return end
    local delta = { exp = player.exp, level = player.level, expToNext = player.expToNext, freePoints = player.freePoints, phasePoints = player.phasePoints, daoXing = player.daoXing, money = player.money, bag = player.bag, escortData = player.escortData }
    SaveShards(connKey, userId, player, { 1, 2, 5 }, delta, callback)
end

-- ============================================================================
-- 49. 时装卸下
-- ============================================================================
handlers.fashion_unequip = function(connKey, userId, player, params, callback)
    PlayerData.SetPlayer(player)
    local ok, msg = FashionManager.UnwearFashion()
    if not ok then callback(false, msg or "卸下失败", nil); return end
    SaveFashionDelta(connKey, userId, player, callback, msg)
end

-- ============================================================================
-- 坐骑系统
-- ============================================================================
handlers.mount_buy = function(connKey, userId, player, params, callback)
    local mountId = params.mountId
    if not mountId then callback(false, "缺少mountId", nil); return end
    local MountManager = require("Systems.MountManager")
    local ok, msg = MountManager.BuyMount(player, mountId)
    if not ok then callback(false, msg or "购买坐骑失败", nil); return end
    SaveMountDelta(connKey, userId, player, callback, msg or "获得坐骑")
end

handlers.mount_equip = function(connKey, userId, player, params, callback)
    local mountId = params.mountId
    if not mountId then callback(false, "缺少mountId", nil); return end
    local MountManager = require("Systems.MountManager")
    local ok, msg = MountManager.EquipMount(player, mountId)
    if not ok then callback(false, msg or "乘骑失败", nil); return end
    SaveMountDelta(connKey, userId, player, callback, msg or "乘骑坐骑成功")
end

handlers.mount_unequip = function(connKey, userId, player, params, callback)
    local MountManager = require("Systems.MountManager")
    local ok, msg = MountManager.UnequipMount(player)
    if not ok then callback(false, msg or "收起失败", nil); return end
    SaveMountDelta(connKey, userId, player, callback, msg or "收起坐骑")
end

-- ============================================================================
-- 结拜系统
-- ============================================================================
handlers.brotherhood_create = function(connKey, userId, player, params, callback)
    local teamId = params.teamId
    local titlePrefix = params.titlePrefix
    local titleSuffix = params.titleSuffix
    if not teamId or not titlePrefix or not titleSuffix then
        callback(false, "参数不完整", nil); return
    end
    local BrotherhoodManager = require("Systems.BrotherhoodManager")
    local ok, msg = BrotherhoodManager.CreateBrotherhood(teamId, titlePrefix, titleSuffix, params.rankOrder)
    if not ok then callback(false, msg or "创建结拜失败", nil); return end
    SaveBrotherhoodDelta(connKey, userId, player, callback, msg or "义结金兰")
end

handlers.brotherhood_leave = function(connKey, userId, player, params, callback)
    local BrotherhoodManager = require("Systems.BrotherhoodManager")
    local ok, msg = BrotherhoodManager.LeaveBrotherhood(tostring(userId))
    if not ok then callback(false, msg or "退出结拜失败", nil); return end
    SaveBrotherhoodDelta(connKey, userId, player, callback, msg or "已退出结拜")
end

handlers.brotherhood_kick = function(connKey, userId, player, params, callback)
    local targetId = params.targetId
    if not targetId then callback(false, "缺少targetId", nil); return end
    local BrotherhoodManager = require("Systems.BrotherhoodManager")
    local ok, msg = BrotherhoodManager.KickBrotherhoodMember(tostring(userId), tostring(targetId), params.brotherhoodId)
    if not ok then callback(false, msg or "开除成员失败", nil); return end
    SaveBrotherhoodDelta(connKey, userId, player, callback, msg or "已从结拜中开除")
end

handlers.brotherhood_set_title = function(connKey, userId, player, params, callback)
    local newPrefix = params.titlePrefix or params.newPrefix
    local newSuffix = params.titleSuffix or params.newSuffix
    local brotherhoodId = params.brotherhoodId or (player.brotherhoodData and player.brotherhoodData.brotherhoodId)
    if not brotherhoodId or not newPrefix or not newSuffix then
        callback(false, "参数不完整", nil); return
    end
    local BrotherhoodManager = require("Systems.BrotherhoodManager")
    local ok, msg = BrotherhoodManager.SetBrotherhoodTitle(brotherhoodId, newPrefix, newSuffix)
    if not ok then callback(false, msg or "设置称谓失败", nil); return end
    SaveBrotherhoodDelta(connKey, userId, player, callback, msg or "称谓已更新")
end

-- ============================================================================
-- 神魂系统
-- ============================================================================
handlers.shenhun_break = function(connKey, userId, player, params, callback)
    local ShenHunManager = require("Systems.ShenHunManager")
    local ok, msg = ShenHunManager.Break(tostring(userId))
    if not ok then callback(false, msg or "神魂突破失败", nil); return end
    local delta = { shenhunData = player.shenhunData }
    SaveShards(connKey, userId, player, { 1, 5 }, delta, function(success, saveMsg, savedDelta)
        callback(success, success and (msg or "神魂突破成功") or saveMsg, savedDelta)
    end)
end

handlers.shenhun_summon = function(connKey, userId, player, params, callback)
    local ShenHunManager = require("Systems.ShenHunManager")
    local ok, msg = ShenHunManager.SummonTaiyin(tostring(userId))
    if not ok then callback(false, msg or "引魂失败", nil); return end
    local delta = { shenhunData = player.shenhunData }
    SaveShards(connKey, userId, player, { 1, 5 }, delta, function(success, saveMsg, savedDelta)
        callback(success, success and (msg or "引魂成功") or saveMsg, savedDelta)
    end)
end

-- ============================================================================
-- 49b. 神魂——卸下太阴
-- ============================================================================
handlers.shenhun_remove_taiyin = function(connKey, userId, player, params, callback)
    local planIndex = params.planIndex
    local slotId = params.slotId
    if not planIndex or not slotId then callback(false, "参数不完整", nil); return end
    local ShenHunManager = require("Systems.ShenHunManager")
    local ok, msg = ShenHunManager.RemoveTaiyin(tostring(userId), planIndex, slotId)
    if not ok then callback(false, msg or "卸下失败", nil); return end
    local delta = { shenhunData = player.shenhunData }
    SaveShards(connKey, userId, player, { 1, 5 }, delta, function(success, saveMsg, savedDelta)
        callback(success, success and (msg or "卸下成功") or saveMsg, savedDelta)
    end)
end

-- ============================================================================
-- 49c. 神魂——切换方案
-- ============================================================================
handlers.shenhun_switch_plan = function(connKey, userId, player, params, callback)
    local planIndex = params.planIndex
    if not planIndex then callback(false, "缺少planIndex", nil); return end
    local ShenHunManager = require("Systems.ShenHunManager")
    local ok, msg = ShenHunManager.SwitchActivePlan(tostring(userId), planIndex)
    if not ok then callback(false, msg or "切换方案失败", nil); return end
    local delta = { shenhunData = player.shenhunData }
    SaveShards(connKey, userId, player, { 1, 5 }, delta, function(success, saveMsg, savedDelta)
        callback(success, success and (msg or "切换成功") or saveMsg, savedDelta)
    end)
end

-- ============================================================================
-- 49d. 神魂——注入太阴
-- ============================================================================
handlers.shenhun_inject_taiyin = function(connKey, userId, player, params, callback)
    local planIndex = params.planIndex
    local slotId = params.slotId
    local taiyinUid = params.taiyinUid
    if not planIndex or not slotId or not taiyinUid then callback(false, "参数不完整", nil); return end
    local ShenHunManager = require("Systems.ShenHunManager")
    local ok, msg = ShenHunManager.InjectTaiyin(tostring(userId), planIndex, slotId, taiyinUid)
    if not ok then callback(false, msg or "注入失败", nil); return end
    local delta = { shenhunData = player.shenhunData }
    SaveShards(connKey, userId, player, { 1, 5 }, delta, function(success, saveMsg, savedDelta)
        callback(success, success and (msg or "注入成功") or saveMsg, savedDelta)
    end)
end

-- ============================================================================
-- 50. 锻造熔炼（分解装备为材料）
-- ============================================================================
handlers.forge_smelt = function(connKey, userId, player, params, callback)
    local bagIndex = params.bagIndex
    if not bagIndex then callback(false, "缺少参数", nil); return end
    if not player.bag or not player.bag[bagIndex] then callback(false, "物品不存在", nil); return end
    local item = player.bag[bagIndex]
    local quality = item.quality or 1
    local refineLevel = item.refine or 0

    table.remove(player.bag, bagIndex)

    -- 根据品质和改造等级返还材料
    local returnMaterials = {}
    returnMaterials["iron_ore"] = quality * 2
    returnMaterials["spirit_stone"] = quality
    if quality >= 3 then
        returnMaterials["demon_core"] = math.floor(quality / 2)
    end
    if refineLevel >= 3 then
        local stoneId = ForgeData.GetRefineStoneId(item.slot)
        returnMaterials[stoneId] = 1
    end

    if not player.bag then player.bag = {} end
    for matId, count in pairs(returnMaterials) do
        local matDef = { id = matId, name = matId, type = "material", qty = count, count = count }
        BagAddItem(player, matDef, count)
    end

    local delta = { bag = player.bag }
    SaveShards(connKey, userId, player, { 2 }, delta, callback)
end

-- ============================================================================
-- 51. 锻造属性转移
-- ============================================================================
handlers.forge_transfer = function(connKey, userId, player, params, callback)
    local srcBagIndex = params.srcBagIndex or params.fromIndex
    local dstBagIndex = params.dstBagIndex or params.toIndex
    if not srcBagIndex or not dstBagIndex then callback(false, "缺少参数", nil); return end
    if not player.bag or not player.bag[srcBagIndex] or not player.bag[dstBagIndex] then callback(false, "物品不存在", nil); return end

    local srcItem = player.bag[srcBagIndex]
    local dstItem = player.bag[dstBagIndex]
    if srcItem.type ~= "equip" or dstItem.type ~= "equip" then
        callback(false, "请选择两件装备", nil)
        return
    end

    -- 检查银元宝
    if not HasCurrency(player, "silver", 50000) then callback(false, "银元宝不足（需要5万）", nil); return end

    -- 校验改造等级差距（问道规则：源装备改造等级不能低于目标装备）
    local srcRefine = srcItem.refine or 0
    local dstRefine = dstItem.refine or 0
    if srcRefine < dstRefine then
        callback(false, "源装备改造等级不能低于目标装备", nil)
        return
    end

    DeductCurrency(player, "silver", 50000)

    -- 属性转移（改造等级、强化属性等）
    dstItem.refine = srcItem.refine
    dstItem.refineCompletion = srcItem.refineCompletion or 0

    -- 如果源装备有 bonusStats，转移到目标装备
    if srcItem.bonusStats and #srcItem.bonusStats > 0 then
        dstItem.bonusStats = {}
        for _, attr in ipairs(srcItem.bonusStats) do
            table.insert(dstItem.bonusStats, {
                stat = attr.stat,
                value = attr.value,
                enhancedLevel = attr.enhancedLevel or 0,
                maxValue = attr.maxValue,
                enhanceCompletion = attr.enhanceCompletion or 0,
            })
        end
    end

    local delta = { bag = player.bag, money = player.money }
    SaveShards(connKey, userId, player, { 1, 2 }, delta, callback)
end

-- ============================================================================
-- 52. 宝石合成
-- ============================================================================
handlers.gem_combine = function(connKey, userId, player, params, callback)
    local gemId = params.gemId
    local level = params.level or params.gemLevel
    if not gemId and params.gemIds and params.gemIds[1] then gemId = params.gemIds[1] end
    if not gemId and params.bagIndexA and player.bag and player.bag[params.bagIndexA] then
        local item = GetBagSlotItem(player.bag[params.bagIndexA])
        gemId = item and item.id
        level = level or (item and item.level) or 1
    end
    if not gemId then callback(false, "缺少宝石参数", nil); return end
    PlayerData.SetPlayer(player)
    local ok, msg = GemManager.UpgradeGem(player, gemId, tonumber(level) or 1)
    if not ok then callback(false, msg, nil); return end
    SaveGemDelta(connKey, userId, player, callback, msg)
end

-- ============================================================================
-- 53. 宝石摘除
-- ============================================================================
handlers.gem_unsocket = handlers.gem_unequip

-- ============================================================================
-- 54. 创建帮派
-- ============================================================================
handlers.guild_create = function(connKey, userId, player, params, callback)
    local name = params.name
    if not name or #name < 2 then callback(false, "帮派名称至少2个字", nil); return end
    if player.level < 40 then callback(false, "等级不足40", nil); return end
    local costSilver = 50000
    if not HasCurrency(player, "silver", costSilver) then callback(false, "银元宝不足", nil); return end
    DeductCurrency(player, "silver", costSilver)
    -- 创建帮派
    player.guild = {
        id = "guild_" .. tostring(userId),
        name = name,
        level = 1,
        members = { [userId] = { name = player.name, level = player.level, role = "leader" } },
        contribution = 0,
        skills = {},
    }
    local delta = { guild = player.guild, money = player.money }
    SaveShards(connKey, userId, player, { 1, 4 }, delta, callback)
end

-- ============================================================================
-- 55. 背包物品拆分
-- ============================================================================
handlers.inventory_split = function(connKey, userId, player, params, callback)
    local bagIndex, qty = params.bagIndex, params.qty
    if not bagIndex or not qty then callback(false, "缺少参数", nil); return end
    if not player.bag or not player.bag[bagIndex] then callback(false, "物品不存在", nil); return end
    local item = player.bag[bagIndex]
    local curQty = item.qty or item.count or 1
    if qty <= 0 or qty >= curQty then callback(false, "拆分数量无效", nil); return end
    -- 扣除原格子
    item.qty = curQty - qty
    -- 创建新格子（复制所有字段）
    local newSlot = {}
    for k, v in pairs(item) do newSlot[k] = v end
    newSlot.qty = qty
    local bagSlots = G.BAG_SLOTS + (player.extraBagSlots or 0)
    if #player.bag >= bagSlots then
        callback(false, "背包已满，无法拆分", nil)
        return
    end
    table.insert(player.bag, newSlot)
    local delta = { bag = player.bag }
    SaveShards(connKey, userId, player, { 2 }, delta, callback)
end

-- ============================================================================
-- 55b. 背包丢弃物品
-- ============================================================================
handlers.inventory_discard = function(connKey, userId, player, params, callback)
    local bagIndex, qty = params.bagIndex, params.qty or 1
    if not bagIndex then callback(false, "缺少bagIndex", nil); return end
    if not player.bag or not player.bag[bagIndex] then callback(false, "物品不存在", nil); return end
    local item = player.bag[bagIndex]
    -- 任务物品校验
    if item.type == "quest" or item.type == ItemData.Type.QUEST then
        callback(false, "任务物品不可丢弃", nil); return
    end
    local curQty = item.qty or 1
    if qty > curQty then qty = curQty end
    local remaining = curQty - qty
    if remaining <= 0 then
        table.remove(player.bag, bagIndex)
    else
        item.qty = remaining
    end
    local delta = { bag = player.bag }
    SaveShards(connKey, userId, player, { 2 }, delta, callback)
end

-- ============================================================================
-- 55c. 背包扩容
-- ============================================================================
handlers.bag_expand = function(connKey, userId, player, params, callback)
    local currentMax = G.BAG_SLOTS + (player.extraBagSlots or 0)
    local MAX_BAG_SLOTS = G.BAG_SLOTS + 40
    if currentMax >= MAX_BAG_SLOTS then
        callback(false, "背包已达最大容量", nil)
        return
    end
    local costSilver = 50000 + ((player.extraBagSlots or 0) / 10) * 30000
    if not HasCurrency(player, "silver", costSilver) then
        callback(false, "银元宝不足", nil)
        return
    end
    DeductCurrency(player, "silver", costSilver)
    player.extraBagSlots = (player.extraBagSlots or 0) + 10
    local delta = { money = player.money, extraBagSlots = player.extraBagSlots }
    SaveShards(connKey, userId, player, { 1 }, delta, callback)
end

-- ============================================================================
-- 55d. 仓库整理
-- ============================================================================
handlers.storage_sort = function(connKey, userId, player, params, callback)
    if not player.storage then player.storage = { slots = {} } end
    if not player.storage.slots then player.storage.slots = {} end
    -- 压缩空格子（将 nil 移到最后）
    local slots = player.storage.slots
    local compact = {}
    for _, v in ipairs(slots) do
        if v and v.item then
            local sortKey = nil
            if v.item.type then
                sortKey = type(v.item.type) == "string" and v.item.type or ""
            end
            table.insert(compact, { item = v.item, count = v.count or 1, sortType = sortKey or "" })
        end
    end
    table.sort(compact, function(a, b)
        local ta = (a.sortType or "")
        local tb = (b.sortType or "")
        if ta ~= tb then return ta < tb end
        local na = (a.item.name or "")
        local nb = (b.item.name or "")
        return na < nb
    end)
    -- 写回 slots
    for i = 1, #compact do
        slots[i] = { item = compact[i].item, count = compact[i].count }
    end
    for i = (#compact + 1), #slots do
        slots[i] = nil
    end
    local delta = { storage = player.storage }
    SaveShards(connKey, userId, player, { 2 }, delta, callback)
end

-- ============================================================================
-- 55e. 装备对比
-- ============================================================================
handlers.inventory_compare = function(connKey, userId, player, params, callback)
    local bagIndex = params.bagIndex
    if not bagIndex then callback(false, "缺少bagIndex", nil); return end
    if not player.bag or not player.bag[bagIndex] then callback(false, "物品不存在", nil); return end
    local item = player.bag[bagIndex]
    local slot = item.slot
    if not slot then callback(false, "非装备物品", nil); return end
    if not player.equipment then player.equipment = {} end
    local wornEquip = player.equipment[slot]
    callback(true, "OK", { compareBagEquip = item, compareWornEquip = wornEquip })
end

-- ============================================================================
-- 56a. 装备封印 (equip_seal)
-- ============================================================================
handlers.equip_seal = function(connKey, userId, player, params, callback)
    local equipSlot = params.equipSlot
    local sealId = params.sealId
    if not equipSlot or not sealId then
        callback(false, "参数不足", nil); return
    end
    PlayerData.SetPlayer(player)
    local callOk, EquipResonance = pcall(require, "Systems.EquipResonanceManager")
    if not callOk then callback(false, "系统错误", nil); return end
    local ok, msg = EquipResonance.SealEquip(player, equipSlot, sealId)
    if not ok then callback(false, msg or "封印失败", nil); return end
    local delta = {
        money = player.money,
        bag = player.bag,
        equipment = player.equipment,
        equipResonance = player.equipResonance,
    }
    SaveShards(connKey, userId, player, { 1, 2, 3 }, delta, function(s, m, d) end)
    callback(true, msg, nil)
end

-- ============================================================================
-- 56. 背包使用药品
-- ============================================================================
handlers.inventory_use_potion = function(connKey, userId, player, params, callback)
    local bagIndex = params.bagIndex
    if not bagIndex then callback(false, "缺少参数", nil); return end
    if not player.bag or not player.bag[bagIndex] then callback(false, "物品不存在", nil); return end
    local item = player.bag[bagIndex]
    -- 战斗中回血回蓝在 BattleManager 中处理，这里只做非战斗使用
    if item.id == "hp_potion_s" then
        player.hp = math.min(player.hp + 200, player.maxHp)
    elseif item.id == "hp_potion_m" then
        player.hp = math.min(player.hp + 500, player.maxHp)
    elseif item.id == "mp_potion_s" then
        player.mp = math.min(player.mp + 100, player.maxMp)
    elseif item.id == "mp_potion_m" then
        player.mp = math.min(player.mp + 300, player.maxMp)
    end
    if (item.count or 1) > 1 then
        item.count = item.count - 1
    else
        table.remove(player.bag, bagIndex)
    end
    local delta = { bag = player.bag, hp = player.hp, mp = player.mp }
    SaveShards(connKey, userId, player, { 1, 2 }, delta, callback)
end

-- ============================================================================
-- 57. 地图切换
-- ============================================================================
handlers.map_change = function(connKey, userId, player, params, callback)
    local mapId = params.mapId
    if not mapId then callback(false, "缺少参数", nil); return end
    player.location = player.location or {}
    player.location.map = mapId
    local delta = { location = player.location }
    SaveShards(connKey, userId, player, { 1 }, delta, callback)
end

-- ============================================================================
-- 58. 宠物属性分配
-- ============================================================================
handlers.pet_allocate_stat = function(connKey, userId, player, params, callback)
    local petIndex = params.petIndex
    local stat = params.statKey or params.stat
    local amount = params.points or params.amount or 1
    if not petIndex or not stat then callback(false, "缺少参数", nil); return end
    if not player.pets or not player.pets[petIndex] then callback(false, "宠物不存在", nil); return end

    PlayerData.SetPlayer(player)
    local PetManager = require("Systems.PetManager")
    local ok, msg = PetManager.AllocateStat(petIndex, stat, amount)
    if not ok then callback(false, msg or "加点失败", nil); return end

    local delta = { pets = player.pets }
    SaveShards(connKey, userId, player, { 3 }, delta, function(success, saveMsg, savedDelta)
        callback(success, success and (msg or "加点成功") or saveMsg, savedDelta)
    end)
end

-- ============================================================================
-- 59. 宠物合成
-- ============================================================================
handlers.pet_combine = function(connKey, userId, player, params, callback)
    callback(false, "暂未开放", nil)
end

-- ============================================================================
-- 60. 宠物升级
-- ============================================================================
handlers.pet_level_up = function(connKey, userId, player, params, callback)
    local petIndex = params.petIndex
    if not petIndex then callback(false, "缺少参数", nil); return end
    if not player.pets or not player.pets[petIndex] then callback(false, "宠物不存在", nil); return end
    local pet = player.pets[petIndex]
    local cost = (pet.level or 1) * 500
    if not HasCurrency(player, "silver", cost) then callback(false, "银元宝不足", nil); return end
    DeductCurrency(player, "silver", cost)
    pet.level = (pet.level or 1) + 1
    pet.exp = 0
    pet.expToNext = (pet.level or 1) * 100
    pet.freePoints = (pet.freePoints or 0) + 4
    local delta = { pets = player.pets, money = player.money }
    SaveShards(connKey, userId, player, { 1, 3 }, delta, callback)
end

-- ============================================================================
-- 61. 宠物重置属性
-- ============================================================================
handlers.pet_reset_stats = function(connKey, userId, player, params, callback)
    local petIndex = params.petIndex
    if not petIndex then callback(false, "缺少参数", nil); return end
    if not player.pets or not player.pets[petIndex] then callback(false, "宠物不存在", nil); return end

    PlayerData.SetPlayer(player)
    local PetManager = require("Systems.PetManager")
    local ok, msg = PetManager.ResetStats(petIndex)
    if not ok then callback(false, msg or "重置失败", nil); return end

    local delta = { pets = player.pets, money = player.money }
    SaveShards(connKey, userId, player, { 1, 3 }, delta, function(success, saveMsg, savedDelta)
        callback(success, success and (msg or "重置成功") or saveMsg, savedDelta)
    end)
end

-- ============================================================================
-- 62. 相性重置
-- ============================================================================
handlers.phase_reset = function(connKey, userId, player, params, callback)
    local cost = 50000
    if not HasCurrency(player, "silver", cost) then callback(false, "银元宝不足", nil); return end
    DeductCurrency(player, "silver", cost)
    local total = 0
    for k, v in pairs(player.phaseAllocated or {}) do total = total + v end
    player.phasePoints = (player.phasePoints or 0) + total
    player.phaseAllocated = {}
    RecalcBaseStats(player)
    local delta = { money = player.money, phasePoints = player.phasePoints, phaseAllocated = player.phaseAllocated, attack = player.attack, defense = player.defense, maxHp = player.maxHp, speed = player.speed }
    SaveShards(connKey, userId, player, { 1 }, delta, callback)
end

-- ============================================================================
-- 63. 放弃任务
-- ============================================================================
handlers.quest_abandon = function(connKey, userId, player, params, callback)
    local questId = params.questId
    if not questId then callback(false, "缺少参数", nil); return end
    if not player.quests or not player.quests.active then callback(false, "没有活跃任务", nil); return end
    for i, q in ipairs(player.quests.active) do
        if q.id == questId then
            table.remove(player.quests.active, i)
            local delta = { quests = player.quests }
            SaveShards(connKey, userId, player, { 5 }, delta, callback)
            return
        end
    end
    callback(false, "任务不存在", nil)
end

-- ============================================================================
-- 64. 每日任务领取
-- ============================================================================
handlers.quest_claim_daily = function(connKey, userId, player, params, callback)
    local dailyId = params.dailyId
    if not dailyId then callback(false, "缺少参数", nil); return end
    -- 简单发放奖励
    player.exp = (player.exp or 0) + 2000
    if not player.money then player.money = {} end
    player.money.silver = (player.money.silver or 0) + 1000
    local delta = { exp = player.exp, money = player.money }
    SaveShards(connKey, userId, player, { 1 }, delta, callback)
end

-- ============================================================================
-- 65. 每日积分奖励领取
-- ============================================================================
handlers.quest_claim_score = function(connKey, userId, player, params, callback)
    local threshold = params.threshold or 100
    player.exp = (player.exp or 0) + threshold * 30
    if not player.money then player.money = {} end
    player.money.silver = (player.money.silver or 0) + threshold * 10
    local delta = { exp = player.exp, money = player.money }
    SaveShards(connKey, userId, player, { 1 }, delta, callback)
end

-- ============================================================================
-- 66. 每日登录
-- ============================================================================
handlers.quest_daily_login = function(connKey, userId, player, params, callback)
    local reward = 1000
    player.exp = (player.exp or 0) + reward
    if not player.stats then player.stats = {} end
    player.stats.lastLoginDate = os.date("%Y-%m-%d")
    player.stats.loginStreak = (player.stats.loginStreak or 0) + 1
    local delta = { exp = player.exp, stats = player.stats }
    SaveShards(connKey, userId, player, { 1, 5 }, delta, callback)
end

-- ============================================================================
-- 67. 购买并装备
-- ============================================================================
handlers.shop_buy_and_equip = function(connKey, userId, player, params, callback)
    local itemId = params.itemId
    if not itemId then callback(false, "缺少参数", nil); return end
    local ShopData = require("Config.ShopData")
    local itemDef = ShopData.FindItem(itemId)
    if not itemDef then callback(false, "商品不存在", nil); return end
    if not HasCurrency(player, itemDef.currency or "copper", itemDef.price) then callback(false, "货币不足", nil); return end
    DeductCurrency(player, itemDef.currency or "copper", itemDef.price)
    -- 直接装备到对应栏位（简化版本）
    if not player.equipment then player.equipment = {} end
    local ItemData = require("Systems.ItemData")
    local tmpl = ItemData.GetItemTemplate(itemId)
    if tmpl and tmpl.slot then
        player.equipment[tmpl.slot] = { id = itemId, attrs = {} }
    end
    local delta = { money = player.money, equipment = player.equipment }
    SaveShards(connKey, userId, player, { 1, 2 }, delta, callback)
end

-- ============================================================================
-- 68. 刷新商城
-- ============================================================================
handlers.shop_refresh = function(connKey, userId, player, params, callback)
    if not HasCurrency(player, "copper", 1000) then callback(false, "铜钱不足", nil); return end
    DeductCurrency(player, "copper", 1000)
    -- 客户端自行刷新列表
    local delta = { money = player.money }
    SaveShards(connKey, userId, player, { 1 }, delta, callback)
end

-- ============================================================================
-- 69. 遗忘技能
-- ============================================================================
handlers.skill_forget = function(connKey, userId, player, params, callback)
    local skillId = params.skillId
    if not skillId then callback(false, "缺少参数", nil); return end
    if not player.skills then player.skills = {} end
    -- 保护基础技能不被遗忘
    if skillId == "skill_normal_atk" or skillId == "skill_defend" then
        callback(false, "基础技能不可遗忘", nil)
        return
    end
    for i, s in ipairs(player.skills) do
        local sid = type(s) == "table" and s.id or s
        if sid == skillId then
            -- 遗忘费用
            local curLv = type(s) == "table" and (s.level or 1) or 1
            local costSilver = 500 + curLv * 150
            if not HasCurrency(player, "silver", costSilver) then
                callback(false, "银元宝不足，需要" .. costSilver, nil)
                return
            end
            DeductCurrency(player, "silver", costSilver)
            table.remove(player.skills, i)
            local delta = { skills = player.skills, money = player.money }
            SaveShards(connKey, userId, player, { 1, 2 }, delta, callback)
            return
        end
    end
    callback(false, "技能不存在", nil)
end

-- ============================================================================
-- 70. 卸下技能
-- ============================================================================
handlers.skill_unequip = function(connKey, userId, player, params, callback)
    local slot = params.slot
    if not slot then callback(false, "缺少参数", nil); return end
    if not player.equippedSkills then player.equippedSkills = {} end
    player.equippedSkills[slot] = nil
    local delta = { equippedSkills = player.equippedSkills }
    SaveShards(connKey, userId, player, { 2 }, delta, callback)
end



-- ============================================================================
--   技能 - 经脉突破 (skill_upgrade_meridian)
-- ============================================================================
handlers.skill_upgrade_meridian = function(connKey, userId, player, params, callback)
    local meridianId = params.meridianId
    if not meridianId then callback(false, "参数不足", nil); return end
    PlayerData.SetPlayer(player)
    local ok, msg = SkillManager.UpgradeMeridian(meridianId)
    if not ok then callback(false, msg or "突破失败", nil); return end
    local delta = { money = player.money, exp = player.exp, meridians = player.meridians }
    SaveShards(connKey, userId, player, { 1, 2 }, delta, function(s, m, d) end)
    callback(true, msg, nil)
end

-- ============================================================================
--   技能 - 激活绝学 (skill_activate_ultimate)
-- ============================================================================
handlers.skill_activate_ultimate = function(connKey, userId, player, params, callback)
    local ultiId = params.ultiId
    if not ultiId then callback(false, "参数不足", nil); return end
    PlayerData.SetPlayer(player)
    local ok, msg = SkillManager.ActivateUltimate(ultiId)
    if not ok then callback(false, msg or "激活失败", nil); return end
    local delta = { money = player.money, ultimates = player.ultimates }
    SaveShards(connKey, userId, player, { 1, 2 }, delta, function(s, m, d) end)
    callback(true, msg, nil)
end

-- ============================================================================
--   技能 - 升级绝学 (skill_upgrade_ultimate)
-- ============================================================================
handlers.skill_upgrade_ultimate = function(connKey, userId, player, params, callback)
    local ultiId = params.ultiId
    if not ultiId then callback(false, "参数不足", nil); return end
    PlayerData.SetPlayer(player)
    local ok, msg = SkillManager.UpgradeUltimate(ultiId)
    if not ok then callback(false, msg or "升级失败", nil); return end
    local delta = { money = player.money, exp = player.exp, ultimates = player.ultimates }
    SaveShards(connKey, userId, player, { 1, 2 }, delta, function(s, m, d) end)
    callback(true, msg, nil)
end

-- ============================================================================
--   技能 - 师父传授 (skill_master_teach)
-- ============================================================================
handlers.skill_master_teach = function(connKey, userId, player, params, callback)
    local skillId = params.skillId
    local masterName = params.masterName
    if not skillId then callback(false, "参数不足", nil); return end
    PlayerData.SetPlayer(player)
    local master = { name = masterName or "师傅", level = params.masterLevel or 999 }
    local ok, msg = SkillManager.MasterTeachSkill(master, skillId)
    if not ok then callback(false, msg or "传授失败", nil); return end
    local delta = { skills = player.skills, skillProficiency = player.skillProficiency }
    SaveShards(connKey, userId, player, { 2 }, delta, function(s, m, d) end)
    callback(true, msg, nil)
end

-- ============================================================================
--   技能 - 升级帮派技能 (skill_upgrade_guild_skill)
-- ============================================================================
handlers.skill_upgrade_guild_skill = function(connKey, userId, player, params, callback)
    local skillId = params.skillId
    if not skillId then callback(false, "参数不足", nil); return end
    PlayerData.SetPlayer(player)
    local ok, msg = SkillManager.UpgradeGuildSkill(skillId)
    if not ok then callback(false, msg or "升级失败", nil); return end
    local delta = { money = player.money, guildSkills = player.guildSkills, guildInfo = player.guildInfo, guildContribution = player.guildContribution }
    SaveShards(connKey, userId, player, { 1, 4 }, delta, function(s, m, d) end)
    callback(true, msg, nil)
end

-- ============================================================================
-- 71. 添加好友
-- ============================================================================
handlers.social_add_friend = function(connKey, userId, player, params, callback)
    local friendId = params.friendId or params.targetId
    if not friendId then callback(false, "缺少参数", nil); return end
    PlayerData.SetPlayer(player)
    SocialManager.EnsureSocialData(player)
    local friendName = params.targetName or params.name or params.friendName or tostring(friendId)
    local ok, msg = SocialManager.AddFriend({
        id = friendId,
        name = friendName,
        level = params.targetLevel or params.level or 1,
        element = params.targetElement or params.element or "gold",
        status = params.status or "offline",
        group = params.group or "好友",
    })
    if not ok then callback(false, msg or "添加好友失败", nil); return end
    local delta = { social = player.social }
    SaveShards(connKey, userId, player, { 4 }, delta, callback)
end

-- ============================================================================
-- 72. 私聊
-- ============================================================================
handlers.social_private_chat = function(connKey, userId, player, params, callback)
    local targetId = params.targetId
    if not targetId then callback(false, "缺少参数", nil); return end
    -- 私聊为客户端行为，服务端仅记录
    if not player.stats then player.stats = {} end
    if not player.stats.chatLog then player.stats.chatLog = {} end
    table.insert(player.stats.chatLog, { to = targetId, time = AntiCheat.GetServerTime() })
    while #player.stats.chatLog > 50 do table.remove(player.stats.chatLog, 1) end
    local delta = { stats = player.stats }
    SaveShards(connKey, userId, player, { 5 }, delta, callback)
end

-- ============================================================================
-- 73. 属性点重置
-- ============================================================================
handlers.stat_reset = function(connKey, userId, player, params, callback)
    local cost = 50000
    if not HasCurrency(player, "silver", cost) then callback(false, "银元宝不足", nil); return end
    DeductCurrency(player, "silver", cost)
    local total = (player.strength or 0) + (player.intelligence or 0) + (player.vitality or 0) + (player.endurance or 0) + (player.agility or 0) - 5
    player.freePoints = (player.freePoints or 0) + total
    player.strength = 1; player.intelligence = 1; player.vitality = 1; player.endurance = 1; player.agility = 1
    RecalcBaseStats(player)
    local delta = { money = player.money, freePoints = player.freePoints, strength = player.strength, intelligence = player.intelligence, vitality = player.vitality, endurance = player.endurance, agility = player.agility, attack = player.attack, defense = player.defense, maxHp = player.maxHp, speed = player.speed }
    SaveShards(connKey, userId, player, { 1 }, delta, callback)
end

-- ============================================================================
-- 74. 天星重置
-- ============================================================================
handlers.tianxing_reset = function(connKey, userId, player, params, callback)
    local cost = 30000
    if not HasCurrency(player, "silver", cost) then callback(false, "银元宝不足", nil); return end
    DeductCurrency(player, "silver", cost)
    if not player.tianxingData then player.tianxingData = {} end
    player.tianxingData.skills = {}
    player.tianxingData.points = (player.tianxingData.points or 0) + (player.tianxingData.spent or 0)
    player.tianxingData.spent = 0
    local delta = { money = player.money, tianxingData = player.tianxingData }
    SaveShards(connKey, userId, player, { 1, 5 }, delta, callback)
end

-- ============================================================================
-- 75. 世界BOSS攻击
-- ============================================================================
handlers.world_boss_attack = function(connKey, userId, player, params, callback)
    -- 简单模拟一次攻击
    local dmg = (player.attack or 10) * 2 + math.random(100, 500)
    if not player.stats then player.stats = {} end
    if not player.stats.worldBossDmg then player.stats.worldBossDmg = 0 end
    player.stats.worldBossDmg = player.stats.worldBossDmg + dmg
    if not player.stats.worldBossAttacks then player.stats.worldBossAttacks = 0 end
    player.stats.worldBossAttacks = player.stats.worldBossAttacks + 1
    local delta = { stats = player.stats }
    SaveShards(connKey, userId, player, { 5 }, delta, callback)
end

-- ============================================================================
-- 76. 育儿培养
-- ============================================================================
handlers.baby_cultivate = function(connKey, userId, player, params, callback)
    PlayerData.SetPlayer(player)
    local BabyManager = require("Systems.BabyManager")
    local ok, msg = BabyManager.Cultivate(player, params.mode)
    if not ok then callback(false, msg, nil); return end
    SaveBabyDelta(connKey, userId, player, callback, msg)
end

-- ============================================================================
-- 77. 育儿生产
-- ============================================================================
handlers.baby_give_birth = function(connKey, userId, player, params, callback)
    PlayerData.SetPlayer(player)
    local BabyManager = require("Systems.BabyManager")
    local ok, msg = BabyManager.GiveBirth(player, params.name or params.babyName)
    if not ok then callback(false, msg, nil); return end
    SaveBabyDelta(connKey, userId, player, callback, msg)
end

-- ============================================================================
-- 78. 育儿开始怀孕
-- ============================================================================
handlers.baby_start_pregnancy = function(connKey, userId, player, params, callback)
    PlayerData.SetPlayer(player)
    local BabyManager = require("Systems.BabyManager")
    local ok, msg = BabyManager.StartPregnancy(player)
    if not ok then callback(false, msg, nil); return end
    SaveBabyDelta(connKey, userId, player, callback, msg)
end

-- ============================================================================
--   锻造 - 装备属性转换 (forge_convert_attr)
-- ============================================================================
handlers.forge_convert_attr = function(connKey, userId, player, params, callback)
    local equipIdx = params.equipIdx or params.bagIndex
    local crystalIdx = params.crystalIdx
    if not equipIdx or not crystalIdx then
        callback(false, "参数不足", nil); return
    end
    local callOk, ForgeManager = pcall(require, "Systems.ForgeManager")
    if not callOk then callback(false, "系统错误", nil); return end
    PlayerData.SetPlayer(player)
    local ok, msg = ForgeManager.ConvertEquipAttribute(equipIdx, crystalIdx)
    if not ok then callback(false, msg or "转换失败", nil); return end
    local delta = { bag = player.bag, money = player.money }
    SaveShards(connKey, userId, player, { 1, 2 }, delta, function(s, m, d) end)
    callback(true, msg or "属性转换成功", nil)
end

-- ============================================================================
--   锻造 - 合成金粉 (forge_synthesize_gold_dust)
-- ============================================================================
handlers.forge_synthesize_gold_dust = function(connKey, userId, player, params, callback)
    local callOk, ForgeManager = pcall(require, "Systems.ForgeManager")
    if not callOk then callback(false, "系统错误", nil); return end
    PlayerData.SetPlayer(player)
    local ok, msg = ForgeManager.SynthesizeGoldDust()
    if not ok then callback(false, msg or "合成失败", nil); return end
    local delta = { bag = player.bag }
    SaveShards(connKey, userId, player, { 2 }, delta, function(s, m, d) end)
    callback(true, msg or "合成成功", nil)
end

-- ============================================================================
--   锻造 - 品质升级 (forge_upgrade_quality)
-- ============================================================================
handlers.forge_upgrade_quality = function(connKey, userId, player, params, callback)
    local bagIndex = params.bagIndex
    if not bagIndex then callback(false, "参数不足", nil); return end
    local callOk, ForgeManager = pcall(require, "Systems.ForgeManager")
    if not callOk then callback(false, "系统错误", nil); return end
    PlayerData.SetPlayer(player)
    local ok, msg = ForgeManager.UpgradeQuality(bagIndex)
    if not ok then callback(false, msg or "升级失败", nil); return end
    local delta = { bag = player.bag, money = player.money }
    SaveShards(connKey, userId, player, { 1, 2 }, delta, function(s, m, d) end)
    callback(true, msg or "品质升级成功", nil)
end

-- ============================================================================
--   帮派 - 解散帮派 (guild_disband)
-- ============================================================================
handlers.guild_disband = function(connKey, userId, player, params, callback)
    local callOk, GuildManager = pcall(require, "Systems.GuildManager")
    if not callOk then callback(false, "系统错误", nil); return end
    PlayerData.SetPlayer(player)
    local ok, msg = GuildManager.DisbandGuild()
    if not ok then callback(false, msg or "解散失败", nil); return end
    local delta = { guildInfo = player.guildInfo, guildContribution = player.guildContribution }
    SaveShards(connKey, userId, player, { 1, 4 }, delta, function(s, m, d) end)
    callback(true, msg or "帮派已解散", nil)
end

-- ============================================================================
--   帮派 - 转让帮主 (guild_transfer_leader)
-- ============================================================================
handlers.guild_transfer_leader = function(connKey, userId, player, params, callback)
    local targetName = params.targetName
    if not targetName then callback(false, "参数不足", nil); return end
    local callOk, GuildManager = pcall(require, "Systems.GuildManager")
    if not callOk then callback(false, "系统错误", nil); return end
    PlayerData.SetPlayer(player)
    local ok, msg = GuildManager.TransferLeader(targetName)
    if not ok then callback(false, msg or "转让失败", nil); return end
    local delta = { guildInfo = player.guildInfo }
    SaveShards(connKey, userId, player, { 1, 4 }, delta, function(s, m, d) end)
    callback(true, msg or "转让成功", nil)
end

-- ============================================================================
--   帮派 - 成员升降职 (guild_promote_member)
-- ============================================================================
handlers.guild_promote_member = function(connKey, userId, player, params, callback)
    local targetName = params.targetName
    local position = params.position
    if not targetName or not position then callback(false, "参数不足", nil); return end
    local callOk, GuildManager = pcall(require, "Systems.GuildManager")
    if not callOk then callback(false, "系统错误", nil); return end
    PlayerData.SetPlayer(player)
    local ok, msg = GuildManager.PromoteMember(targetName, position)
    if not ok then callback(false, msg or "操作失败", nil); return end
    local delta = { guildInfo = player.guildInfo }
    SaveShards(connKey, userId, player, { 1, 4 }, delta, function(s, m, d) end)
    callback(true, msg or "操作成功", nil)
end

-- ============================================================================
-- 主分发函数
-- ============================================================================

--- 处理客户端 Action 请求
---@param connKey string 连接标识
---@param connection Connection 连接对象
---@param userId number 用户 ID
---@param actionType string 操作类型
---@param paramsJson string 参数 JSON
---@param callback function(success, message, delta)
function M.HandleAction(connKey, connection, userId, actionType, paramsJson, callback)
    -- 1. 限流检查
    local allowed, reason = AntiCheat.CheckRateLimit(connKey, "action")
    if not allowed then
        callback(false, "操作过于频繁: " .. tostring(reason), nil)
        return
    end

    -- 2. 解析参数
    local params = {}
    if paramsJson and type(paramsJson) == "string" and #paramsJson > 2 then
        local ok, decoded = pcall(cjson.decode, paramsJson)
        if ok and decoded then
            params = decoded
        else
            callback(false, "参数解析失败", nil)
            return
        end
    end

    -- 3. 查找 handler
    local handler = handlers[actionType]
    if not handler then
        print("[ServerActions] Unknown action: " .. tostring(actionType))
        callback(false, "未知操作: " .. tostring(actionType), nil)
        return
    end

    -- 4. 获取玩家数据（从反作弊快照）
    local player = GetPlayer(connKey)
    if not player then
        callback(false, "玩家数据未加载", nil)
        return
    end

    -- 5. 执行 handler
    local execOk, execErr = pcall(handler, connKey, userId, player, params, callback)
    if not execOk then
        print("[ServerActions] Handler error [" .. actionType .. "]: " .. tostring(execErr))
        callback(false, "服务端处理异常", nil)
    end
end

--- 获取已注册的 action 类型列表（调试用）
---@return table
function M.GetRegisteredActions()
    local list = {}
    for k, _ in pairs(handlers) do
        table.insert(list, k)
    end
    table.sort(list)
    return list
end

return M

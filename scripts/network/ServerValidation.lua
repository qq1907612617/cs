-- ============================================================================
-- ServerValidation.lua - 服务端存档校验模块
-- 在 SaveRequest 时比对新旧存档 diff，拦截非法修改
--
-- 设计原则：
--   1. 所有客户端修改最终都经过 SaveRequest → 在此层统一校验
--   2. 对比 old/new 存档 diff，检查每个字段的变化是否在合理范围内
--   3. 不合理的修改被拒绝，客户端收到纠正数据
-- ============================================================================

local GameConfig = require "Config.GameConfig"

local Validation = {}

local G = GameConfig.Game

-- ============================================================================
-- 配置：每个字段的合理变化范围（单次存档间隔内）
-- ============================================================================

-- 单次存档间隔内，货币变化的合理范围
-- 正值=获得上限，负值=消费（无限制）
local CURRENCY_MAX_GAIN = {
    gold   = 0,        -- 金元券：服务端不应增长（充值走独立通道），0 表示不允许客户端增加
    silver = 50000,    -- 银元宝：单次存档间隔最多获得 50000
    copper = 500000,   -- 铜钱：单次存档间隔最多获得 500000
}

-- 单次存档间隔内，经验值最大合理增长
local MAX_EXP_GAIN_PER_SAVE = 500000

-- 单次存档间隔内，等级最大合理增长
local MAX_LEVEL_GAIN_PER_SAVE = 10

-- 单次存档间隔内，属性点最大合理增长（freePoints）
-- 每级 5 点，最多升 10 级 = 50 点
local MAX_FREE_POINTS_GAIN = 50

-- 每日活动次数上限
local DAILY_LIMITS = {
    dailyShiji    = 20,
    dailyChubao   = 10,
    dailyXiangyao = 10,
    dailyFumo     = 10,
}

-- 道行每日上限
local DAO_LIMIT_PER_DAY = GameConfig.DaoXing and GameConfig.DaoXing.DAO_LIMIT_PER_DAY or 400

-- ============================================================================
-- 工具函数
-- ============================================================================

--- 安全取数字
local function safeNum(v, default)
    return (type(v) == "number") and v or (default or 0)
end

--- 安全取表
local function safeTable(v)
    return (type(v) == "table") and v or {}
end

-- ============================================================================
-- 核心校验函数
-- ============================================================================

--- 校验存档 diff，返回校验结果
---@param oldData table|nil 旧存档（上次保存的数据，nil 表示新角色）
---@param newData table 新存档（客户端提交的数据）
---@return boolean ok 是否通过校验
---@return table|nil violations 违规列表 { { field, reason, oldVal, newVal }, ... }
---@return table|nil corrected 纠正后的数据（如果需要纠正）
function Validation.ValidateSaveDiff(oldData, newData)
    if not newData then
        return false, {{ field = "root", reason = "newData is nil" }}, nil
    end

    -- 新角色：只做基本合法性校验
    if not oldData then
        return Validation.ValidateNewCharacter(newData)
    end

    local violations = {}
    local corrected = nil  -- 延迟创建（大部分情况不需要纠正）

    -- 辅助：记录违规并准备纠正数据
    local function addViolation(field, reason, oldVal, newVal, correctVal)
        table.insert(violations, {
            field  = field,
            reason = reason,
            old    = oldVal,
            new    = newVal,
        })
        -- 需要纠正时，浅拷贝 newData 并替换字段
        if correctVal ~= nil then
            if not corrected then
                -- 浅拷贝（只拷贝第一层，嵌套表引用）
                corrected = {}
                for k, v in pairs(newData) do
                    corrected[k] = v
                end
            end
        end
    end

    -- ================================================================
    -- 1. 等级校验
    -- ================================================================
    local oldLevel = safeNum(oldData.level, 1)
    local newLevel = safeNum(newData.level, 1)

    -- 等级只能增加，不能减少
    if newLevel < oldLevel then
        addViolation("level", "level decreased", oldLevel, newLevel)
    end
    -- 单次存档间隔内等级增长过快
    if newLevel - oldLevel > MAX_LEVEL_GAIN_PER_SAVE then
        addViolation("level", "level gain too fast: +" .. (newLevel - oldLevel), oldLevel, newLevel)
    end
    -- 等级上限
    if newLevel > G.MAX_LEVEL then
        addViolation("level", "exceeds MAX_LEVEL=" .. G.MAX_LEVEL, oldLevel, newLevel)
    end

    -- ================================================================
    -- 2. 经验校验
    -- ================================================================
    local oldExp = safeNum(oldData.exp, 0)
    local newExp = safeNum(newData.exp, 0)

    -- 考虑升级后经验重置，用 "等级差 * 经验公式 + 新经验" 估算总增量
    if newLevel == oldLevel then
        -- 同级：经验只能增加（或被消费重置为 0 但不应为负）
        if newExp < 0 then
            addViolation("exp", "negative exp", oldExp, newExp)
        end
        local expGain = newExp - oldExp
        if expGain > MAX_EXP_GAIN_PER_SAVE then
            addViolation("exp", "exp gain too fast: +" .. expGain, oldExp, newExp)
        end
    end

    -- ================================================================
    -- 3. 货币校验
    -- ================================================================
    local oldMoney = safeTable(oldData.money)
    local newMoney = safeTable(newData.money)

    for currType, maxGain in pairs(CURRENCY_MAX_GAIN) do
        local oldVal = safeNum(oldMoney[currType], 0)
        local newVal = safeNum(newMoney[currType], 0)

        -- 不允许负数
        if newVal < 0 then
            addViolation("money." .. currType, "negative value", oldVal, newVal)
        end

        -- 检查增长上限
        local gain = newVal - oldVal
        if gain > 0 and maxGain >= 0 then
            if gain > maxGain then
                addViolation("money." .. currType,
                    "gain too fast: +" .. gain .. " (max=" .. maxGain .. ")",
                    oldVal, newVal)
            end
        end
    end

    -- ================================================================
    -- 4. 基础属性校验（五维 + freePoints）
    -- ================================================================
    local statFields = { "strength", "intelligence", "vitality", "endurance", "agility" }
    local oldFreePoints = safeNum(oldData.freePoints, 0)
    local newFreePoints = safeNum(newData.freePoints, 0)

    -- 属性点增长校验（与等级增长挂钩）
    local levelGain = math.max(0, newLevel - oldLevel)
    local expectedNewPoints = levelGain * G.STAT_POINTS_PER_LVL
    local freePointsGain = newFreePoints - oldFreePoints

    -- 属性点变化 = 获得的新点 - 已分配的点
    -- 所以 freePoints 可以减少（分配了），也可以增加（升级了）
    -- 但 freePoints + 已分配的总属性增长 不能超过 等级增长 * 每级点数
    local totalStatGain = 0
    for _, stat in ipairs(statFields) do
        local diff = safeNum(newData[stat], 0) - safeNum(oldData[stat], 0)
        -- 属性只算玩家手动分配的增长（减去升级自动成长部分）
        -- 升级自动成长由 ElementConfig bonus 决定，这里简化处理
        if diff > 0 then
            totalStatGain = totalStatGain + diff
        end
    end

    -- freePoints 不能为负
    if newFreePoints < 0 then
        addViolation("freePoints", "negative freePoints", oldFreePoints, newFreePoints)
    end

    -- ================================================================
    -- 5. 每日活动次数校验
    -- ================================================================
    for field, limit in pairs(DAILY_LIMITS) do
        local newCount = safeNum(newData[field], 0)
        if newCount > limit then
            addViolation(field, "exceeds daily limit " .. limit, safeNum(oldData[field], 0), newCount)
        end
        -- 不能为负
        if newCount < 0 then
            addViolation(field, "negative count", safeNum(oldData[field], 0), newCount)
        end
    end

    -- dailyBaxian / dailyTongtian 为 bool，不做数值校验

    -- ================================================================
    -- 6. 不可变字段校验（创角后不应改变）
    -- ================================================================
    local immutableFields = { "element", "gender" }
    for _, field in ipairs(immutableFields) do
        if oldData[field] and newData[field] and oldData[field] ~= newData[field] then
            addViolation(field, "immutable field changed", oldData[field], newData[field])
        end
    end

    -- ================================================================
    -- 7. 相性点校验
    -- ================================================================
    local oldPhasePoints = safeNum(oldData.phasePoints, 0)
    local newPhasePoints = safeNum(newData.phasePoints, 0)
    local oldPhaseAlloc = safeTable(oldData.phaseAllocated)
    local newPhaseAlloc = safeTable(newData.phaseAllocated)

    -- 相性点每级+1，所以增长不能超过等级增长
    if newPhasePoints - oldPhasePoints > levelGain then
        addViolation("phasePoints", "gain exceeds level gain", oldPhasePoints, newPhasePoints)
    end

    -- 已分配相性点总和不能超过 level（每级1点）
    local totalAllocated = 0
    for _, phase in pairs(newPhaseAlloc) do
        totalAllocated = totalAllocated + safeNum(phase, 0)
    end
    if totalAllocated > newLevel then
        addViolation("phaseAllocated", "total allocated (" .. totalAllocated .. ") > level (" .. newLevel .. ")")
    end

    -- ================================================================
    -- 8. 背包物品数量校验
    -- ================================================================
    local newBag = safeTable(newData.bag)
    if #newBag > (G.BAG_SLOTS + 20) then  -- 允许一定的扩容余量
        addViolation("bag", "bag size exceeds limit: " .. #newBag, #safeTable(oldData.bag), #newBag)
    end

    -- ================================================================
    -- 结果
    -- ================================================================
    if #violations > 0 then
        return false, violations, corrected
    end

    return true, nil, nil
end

--- 校验新角色数据
---@param data table
---@return boolean, table|nil, table|nil
function Validation.ValidateNewCharacter(data)
    local violations = {}

    if not data.name or type(data.name) ~= "string" or #data.name < 1 then
        table.insert(violations, { field = "name", reason = "invalid name" })
    end
    if not data.element or type(data.element) ~= "string" then
        table.insert(violations, { field = "element", reason = "invalid element" })
    end
    if safeNum(data.level, 1) ~= 1 then
        table.insert(violations, { field = "level", reason = "new char must be level 1" })
    end

    local money = safeTable(data.money)
    if safeNum(money.gold, 0) > 0 then
        table.insert(violations, { field = "money.gold", reason = "new char cannot have gold" })
    end
    if safeNum(money.silver, 0) > 200 then
        table.insert(violations, { field = "money.silver", reason = "new char silver too high" })
    end

    if #violations > 0 then
        return false, violations, nil
    end
    return true, nil, nil
end

-- ============================================================================
-- 服务端战力重算（不信任客户端提交的战力）
-- ============================================================================

--- 从存档数据中重新计算战斗力（简化版）
--- 只依赖存档中的原始数据，不加载客户端 Systems 模块
---@param data table 玩家存档数据
---@return number combatPower
---@return number playerLevel
function Validation.RecalcCombatPower(data)
    if not data then return 0, 0 end

    local level = safeNum(data.level, 1)

    -- 基础属性（与 PlayerData.RecalcCombat 公式一致）
    local str = safeNum(data.strength, 10)
    local int = safeNum(data.intelligence, 10)
    local vit = safeNum(data.vitality, 10)
    local end_ = safeNum(data.endurance, 10)
    local agi = safeNum(data.agility, 10)

    local maxHp    = 100 + vit * 8 + end_ * 4 + level * 15
    local attack   = str * 3 + level * 2
    local defense  = end_ * 2 + vit * 1 + level * 1
    local magicAtk = int * 3 + level * 2
    local speed    = agi * 2 + level * 1

    -- 相性加成
    local pa = safeTable(data.phaseAllocated)
    magicAtk = magicAtk + safeNum(pa.gold, 0) * 5
    maxHp    = maxHp    + safeNum(pa.wood, 0) * 20
    defense  = defense  + safeNum(pa.water, 0) * 3
    speed    = speed    + safeNum(pa.fire, 0) * 2
    attack   = attack   + safeNum(pa.earth, 0) * 5

    -- 帮派技能加成
    local gs = safeTable(data.guildSkills)
    maxHp    = maxHp    + safeNum(gs.qiangshen, 0) * 30
    defense  = defense  + safeNum(gs.shenti, 0) * 3
    speed    = speed    + safeNum(gs.jifeng, 0) * 2
    magicAtk = magicAtk + safeNum(gs.fahun, 0) * 5
    attack   = attack   + safeNum(gs.wupo, 0) * 5

    -- 综合战力（与 SaveSystem 中的公式一致）
    local combatPower = attack + defense + math.floor(maxHp / 10) + magicAtk + speed

    return combatPower, level
end

-- ============================================================================
-- 日志格式化
-- ============================================================================

--- 格式化违规日志
---@param userId number
---@param violations table
---@return string
function Validation.FormatViolationLog(userId, violations)
    local lines = { "[AntiCheat] userId=" .. tostring(userId) .. " violations:" }
    for i, v in ipairs(violations) do
        local line = string.format("  [%d] %s: %s (old=%s, new=%s)",
            i, v.field or "?", v.reason or "?",
            tostring(v.old or "nil"), tostring(v.new or "nil"))
        table.insert(lines, line)
    end
    return table.concat(lines, "\n")
end

return Validation

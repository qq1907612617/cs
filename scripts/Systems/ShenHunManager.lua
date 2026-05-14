-- ============================================================================
-- ShenHunManager.lua - 神魂系统（地府角色成长线）
-- 问道端游1:1还原：魂窍/引魂/太阴之气/武魂联动
-- 关联系统：PlayerData, SaveSystem, InventoryManager, AudioManager
-- ============================================================================

local PlayerData = require("Core.PlayerData")
local SaveSystem = require("Core.SaveSystem")
local InventoryManager = require("Systems.InventoryManager")
local AudioManager = require("Systems.AudioManager")

local M = {}

-- ============================================================================
-- 常量定义
-- ============================================================================
M.CONST = {
    STAGE_LEVEL_COUNT = 10,
    SLOT_COUNT = 5,
    PLAN_COUNT = 2,
    DEFAULT_ACTIVE_PLAN = 1,
    SCENE_EFFECT_SCOPE = "difu",
    ITEM_YINDE = "yinde",
    ITEM_MINGHAI_XIAGUANG = "minghai_xiaguang",
    ITEM_MINGHAI_SHENGUANG = "minghai_shenguang",
    MAX_SUMMON_STAGE_NAME = "祥云瑞彩",
}

-- ============================================================================
-- 神魂阶位配置
-- ============================================================================
M.STAGE_CFG = {
    [1]  = { stage = 1,  name = "一阶神魂", level_count = 10, unlock_slots = {1}, soul_item_attr_unlock_count = 1, soul_item_skill_level_limit = 1, is_max_stage = false },
    [2]  = { stage = 2,  name = "二阶神魂", level_count = 10, unlock_slots = {},  soul_item_attr_unlock_count = 2, soul_item_skill_level_limit = 2, is_max_stage = false },
    [3]  = { stage = 3,  name = "三阶神魂", level_count = 10, unlock_slots = {2}, soul_item_attr_unlock_count = 3, soul_item_skill_level_limit = 3, is_max_stage = false },
    [4]  = { stage = 4,  name = "四阶神魂", level_count = 10, unlock_slots = {},  soul_item_attr_unlock_count = 4, soul_item_skill_level_limit = 4, is_max_stage = false },
    [5]  = { stage = 5,  name = "五阶神魂", level_count = 10, unlock_slots = {3}, soul_item_attr_unlock_count = 5, soul_item_skill_level_limit = 5, is_max_stage = false },
    [6]  = { stage = 6,  name = "六阶神魂", level_count = 10, unlock_slots = {},  soul_item_attr_unlock_count = 6, soul_item_skill_level_limit = 6, is_max_stage = false },
    [7]  = { stage = 7,  name = "七阶神魂", level_count = 10, unlock_slots = {4}, soul_item_attr_unlock_count = 7, soul_item_skill_level_limit = 7, is_max_stage = false },
    [8]  = { stage = 8,  name = "八阶神魂", level_count = 10, unlock_slots = {},  soul_item_attr_unlock_count = 8, soul_item_skill_level_limit = 8, is_max_stage = false },
    [9]  = { stage = 9,  name = "九阶神魂", level_count = 10, unlock_slots = {5}, soul_item_attr_unlock_count = 9, soul_item_skill_level_limit = 9, is_max_stage = false },
}

-- ============================================================================
-- 魂窍槽位配置
-- ============================================================================
M.SLOT_CFG = {
    [1] = { slot_id = 1, name = "元性窍", unlock_stage = 1, desc = "元性窍一开始/神魂一阶开启" },
    [2] = { slot_id = 2, name = "元神窍", unlock_stage = 3, desc = "神魂三阶开启" },
    [3] = { slot_id = 3, name = "元气窍", unlock_stage = 5, desc = "神魂五阶开启" },
    [4] = { slot_id = 4, name = "元情窍", unlock_stage = 7, desc = "神魂七阶开启" },
    [5] = { slot_id = 5, name = "元精窍", unlock_stage = 9, desc = "神魂九阶开启" },
}

-- ============================================================================
-- 太阴之气品质配置
-- ============================================================================
M.TAIYIN_GRADE_CFG = {
    [3] = { grade = 3, name = "三等太阴之气", color = "blue",  attr_count = 1 },
    [2] = { grade = 2, name = "二等太阴之气", color = "pink",  attr_count = 2 },
    [1] = { grade = 1, name = "一等太阴之气", color = "gold",  attr_count = 3 },
}

-- ============================================================================
-- 引魂阶段配置（阶段性权重需项目配置表补齐）
-- ============================================================================
M.SUMMON_STAGE_CFG = {
    [1] = {
        stage = 1, name = "阶段一",
        cost = { { item = "minghai_xiaguang", count = 1 } },
        grade_weight = { [3] = 70, [2] = 25, [1] = 5 },
        next_stage_change_weight = { down = 0, keep = 30, up = 70 },
    },
    [2] = {
        stage = 2, name = "阶段二",
        cost = { { item = "minghai_xiaguang", count = 1 } },
        grade_weight = { [3] = 50, [2] = 35, [1] = 15 },
        next_stage_change_weight = { down = 20, keep = 30, up = 50 },
    },
    [3] = {
        stage = 3, name = "阶段三",
        cost = { { item = "minghai_xiaguang", count = 1 } },
        grade_weight = { [3] = 30, [2] = 40, [1] = 30 },
        next_stage_change_weight = { down = 20, keep = 40, up = 40 },
    },
    [4] = {
        stage = 4, name = "阶段四",
        cost = { { item = "minghai_xiaguang", count = 1 } },
        grade_weight = { [3] = 20, [2] = 35, [1] = 45 },
        next_stage_change_weight = { down = 25, keep = 40, up = 35 },
    },
    [99] = {
        stage = 99, name = "祥云瑞彩", is_max = true,
        cost = { { item = "minghai_xiaguang", count = 1 } },
        grade_weight = { [3] = 10, [2] = 30, [1] = 60 },
        next_stage_change_weight = { down = 20, keep = 80, up = 0 },
    },
}

M.DIRECT_MAX_STAGE_COST = { item = "minghai_shenguang", count = 1 }

-- ============================================================================
-- 太阴之气属性池配置
-- ============================================================================
M.TAIYIN_ATTR_POOL = {
    ["phy_damage"]        = { attr = "phy_damage",        name = "物理伤害",       formula_id = "taiyin_phy_damage",        effect_scope = "difu" },
    ["mag_damage"]        = { attr = "mag_damage",        name = "法术伤害",       formula_id = "taiyin_mag_damage",        effect_scope = "difu" },
    ["hp"]                = { attr = "hp",                name = "气血",           formula_id = "taiyin_hp",                effect_scope = "difu" },
    ["defense"]           = { attr = "defense",           name = "防御",           formula_id = "taiyin_defense",           effect_scope = "difu" },
    ["speed"]             = { attr = "speed",             name = "速度",           formula_id = "taiyin_speed",             effect_scope = "difu" },
    ["all_resist"]        = { attr = "all_resist",        name = "所有抗性",       formula_id = "taiyin_all_resist",        effect_scope = "difu" },
    ["all_anti_abnormal"] = { attr = "all_anti_abnormal", name = "所有抗异常",     formula_id = "taiyin_all_anti_abnormal", effect_scope = "difu" },
    ["all_attr"]          = { attr = "all_attr",          name = "所有属性",       formula_id = "taiyin_all_attr",          effect_scope = "difu" },
}

-- ============================================================================
-- 神魂层级突破配置（阴德消耗和公式数值由项目配置表补齐）
-- ============================================================================
M.LEVEL_CFG = {}
do
    local sampleAttrs = {
        { attr = "phy_damage", formula_id = "shenhun_phy_damage" },
        { attr = "mag_damage", formula_id = "shenhun_mag_damage" },
        { attr = "hp",         formula_id = "shenhun_hp" },
        { attr = "defense",    formula_id = "shenhun_defense" },
        { attr = "speed",      formula_id = "shenhun_speed" },
    }
    for stage = 1, 9 do
        if not M.LEVEL_CFG[stage] then M.LEVEL_CFG[stage] = {} end
        for lv = 1, M.CONST.STAGE_LEVEL_COUNT do
            M.LEVEL_CFG[stage][lv] = {
                stage = stage,
                level = lv,
                cost = { { item = M.CONST.ITEM_YINDE, count = 500 + stage * 200 + lv * 100 } },
                attrs = sampleAttrs,
                effect_scope = M.CONST.SCENE_EFFECT_SCOPE,
            }
        end
    end
end

-- ============================================================================
-- Helper: 安全获取玩家神魂数据
-- ============================================================================
local function GetPlayerData(role_id)
    if not role_id then return nil end
    local p = PlayerData.GetPlayer()
    if not p then return nil end
    return p
end

local function EnsureShenhunData(p)
    if not p then return end
    if p.shenhunData then return end
    p.shenhunData = {
        role_id = p.role_id or 0,
        open = false,
        stage = 1,
        level = 0,
        activated_points = {},
        unlocked_slots = { [1] = true, [2] = false, [3] = false, [4] = false, [5] = false },
        active_plan_index = 1,
        plans = {
            [1] = {
                plan_index = 1,
                slots = {
                    [1] = { slot_id = 1, taiyin_uid = 0 },
                    [2] = { slot_id = 2, taiyin_uid = 0 },
                    [3] = { slot_id = 3, taiyin_uid = 0 },
                    [4] = { slot_id = 4, taiyin_uid = 0 },
                    [5] = { slot_id = 5, taiyin_uid = 0 },
                },
            },
            [2] = {
                plan_index = 2,
                slots = {
                    [1] = { slot_id = 1, taiyin_uid = 0 },
                    [2] = { slot_id = 2, taiyin_uid = 0 },
                    [3] = { slot_id = 3, taiyin_uid = 0 },
                    [4] = { slot_id = 4, taiyin_uid = 0 },
                    [5] = { slot_id = 5, taiyin_uid = 0 },
                },
            },
        },
        taiyin_bag = {},
        summon_stage = 1,
        maxed = false,
        update_time = 0,
    }
end

local function Save(p)
    if not p then return end
    if SaveSystem and SaveSystem.SavePlayerData then
        pcall(SaveSystem.SavePlayerData, p.role_id or p.id, "shenhunData", p.shenhunData)
    elseif SaveSystem and SaveSystem.Save then
        pcall(SaveSystem.Save, "shenhun", p.role_id or p.id, p.shenhunData)
    end
end

-- ============================================================================
-- 1. 开启与基础查询
-- ============================================================================

--- 是否已开放神魂系统
function M.IsOpen(role_id)
    local p = GetPlayerData(role_id)
    if not p or not p.shenhunData then return false end
    return p.shenhunData.open == true
end

--- 完成地府主线/神魂引导后调用
function M.Open(role_id)
    local p = GetPlayerData(role_id)
    if not p then return false, "无角色数据" end
    EnsureShenhunData(p)
    if p.shenhunData.open then return true, "神魂已开放" end
    p.shenhunData.open = true
    if AudioManager and AudioManager.PlaySFX then
        AudioManager.PlaySFX(AudioManager.SFX and AudioManager.SFX.LEVELUP or nil)
    end
    Save(p)
    return true, "神魂系统已开放"
end

--- 获取玩家神魂数据
function M.GetData(role_id)
    local p = GetPlayerData(role_id)
    if not p or not p.shenhunData then return nil end
    return p.shenhunData
end

--- 获取客户端展示数据
function M.GetViewData(role_id)
    local p = GetPlayerData(role_id)
    if not p or not p.shenhunData then
        return { open = false }
    end
    local d = p.shenhunData
    return {
        open = d.open or false,
        stage = d.stage or 1,
        level = d.level or 0,
        unlocked_slots = d.unlocked_slots or {},
        active_plan_index = d.active_plan_index or 1,
        plans = d.plans or {},
        taiyin_bag = d.taiyin_bag or {},
        summon_stage = d.summon_stage or 1,
        maxed = d.maxed or false,
    }
end

--- 判断当前场景是否允许神魂属性生效
function M.IsEffectScene(scene_id)
    if not scene_id then return false end
    local sceneName = tostring(scene_id or "")
    return string.find(sceneName, "difu") ~= nil
        or string.find(sceneName, "地府") ~= nil
end

-- ============================================================================
-- 2. 神魂突破
-- ============================================================================

--- 获取当前可突破配置
function M.GetBreakCfg(role_id)
    local p = GetPlayerData(role_id)
    if not p or not p.shenhunData then return nil end
    local d = p.shenhunData
    local stage = d.stage or 1
    local nextLevel = (d.level or 0) + 1
    if nextLevel > M.CONST.STAGE_LEVEL_COUNT then
        -- 当前阶已满层，需要进阶
        return { need_advance = true, stage = stage, level = M.CONST.STAGE_LEVEL_COUNT }
    end
    local cfg = M.LEVEL_CFG[stage]
    if not cfg then return nil end
    return cfg[nextLevel]
end

--- 检查能否突破
function M.CanBreak(role_id)
    local p = GetPlayerData(role_id)
    if not p or not p.shenhunData then return false, "神魂未开放" end
    local d = p.shenhunData
    if not d.open then return false, "神魂未开放" end
    if d.maxed then return false, "神魂已满级" end
    local cfg = M.GetBreakCfg(role_id)
    if not cfg then return false, "突破配置不存在" end
    if cfg.need_advance then return true, "可进阶" end
    -- 检查阴德
    local yindeCount = 0
    if InventoryManager and InventoryManager.GetItemCount then
        yindeCount = InventoryManager.GetItemCount(p, M.CONST.ITEM_YINDE)
    end
    local needCount = 0
    if cfg.cost and cfg.cost[1] then
        needCount = cfg.cost[1].count or 0
    end
    if yindeCount < needCount then return false, "阴德不足" end
    return true, "可突破"
end

--- 执行突破
function M.Break(role_id)
    local p = GetPlayerData(role_id)
    if not p then return false, "无角色数据" end
    local can, msg = M.CanBreak(role_id)
    if not can then return false, msg end
    local d = p.shenhunData
    local cfg = M.GetBreakCfg(role_id)
    if not cfg then return false, "配置不存在" end

    if cfg.need_advance then
        -- 进阶
        local ok, advMsg = M.TryAdvanceStage(role_id)
        if not ok then return false, advMsg end
        Save(p)
        return true, "神魂进阶成功"
    end

    -- 扣阴德
    if cfg.cost and cfg.cost[1] then
        local needItem = cfg.cost[1].item
        local needCount = cfg.cost[1].count or 0
        if needCount > 0 and InventoryManager and InventoryManager.RemoveItem then
            InventoryManager.RemoveItem(p, needItem, needCount)
        end
    end

    -- 激活神魂点
    local stage = d.stage or 1
    local newLevel = (d.level or 0) + 1
    d.level = newLevel
    if not d.activated_points then d.activated_points = {} end
    if not d.activated_points[stage] then d.activated_points[stage] = {} end
    d.activated_points[stage][newLevel] = true

    -- 若该层达到10则自动进阶
    if newLevel >= M.CONST.STAGE_LEVEL_COUNT then
        -- 进阶逻辑
        local nextStage = stage + 1
        if M.STAGE_CFG[nextStage] then
            d.stage = nextStage
            d.level = 0
            M.RefreshUnlockedSlots(role_id)
        else
            d.maxed = true
            M.RefreshAfterMaxFeatures(role_id)
        end
    end

    d.update_time = os.time()
    if AudioManager and AudioManager.PlaySFX then
        AudioManager.PlaySFX(AudioManager.SFX and AudioManager.SFX.LEVELUP or nil)
    end
    Save(p)
    return true, "突破成功"
end

--- 处理进阶
function M.TryAdvanceStage(role_id)
    local p = GetPlayerData(role_id)
    if not p or not p.shenhunData then return false, "无数据" end
    local d = p.shenhunData
    local curStage = d.stage or 1
    local nextStage = curStage + 1
    local cfg = M.STAGE_CFG[nextStage]
    if not cfg then
        d.maxed = true
        d.update_time = os.time()
        M.RefreshAfterMaxFeatures(role_id)
        Save(p)
        return true, "已满级"
    end
    d.stage = nextStage
    d.level = 0
    d.maxed = false
    M.RefreshUnlockedSlots(role_id)
    d.update_time = os.time()
    return true, "进阶至" .. (cfg.name or tostring(nextStage) .. "阶")
end

--- 判断是否满级
function M.IsMax(role_id)
    local p = GetPlayerData(role_id)
    if not p or not p.shenhunData then return false end
    return p.shenhunData.maxed == true
end

--- 神魂满级后开启阴德商店/活动用途
function M.RefreshAfterMaxFeatures(role_id)
    -- 占位：通知商店系统开放阴德商店/活动系统
    -- 实际由事件钩子驱动
end

-- ============================================================================
-- 3. 属性计算
-- ============================================================================

--- 按公式ID和真身等级计算属性值（占位，由配置表公式补齐）
function M.CalcAttrByFormula(formula_id, true_level)
    if not formula_id or not true_level then return 0 end
    -- 占位实现：baseline + per_level_coefficient * true_level
    -- 正式项目由配置表曲线驱动
    local baseline = 1
    local perLevel = 0.5
    if string.find(formula_id or "", "phy_damage") then
        baseline = 10; perLevel = 3
    elseif string.find(formula_id or "", "mag_damage") then
        baseline = 10; perLevel = 3
    elseif string.find(formula_id or "", "hp") then
        baseline = 50; perLevel = 15
    elseif string.find(formula_id or "", "defense") then
        baseline = 5; perLevel = 2
    elseif string.find(formula_id or "", "speed") then
        baseline = 2; perLevel = 0.5
    else
        baseline = 2; perLevel = 1
    end
    return math.floor(baseline + perLevel * true_level)
end

--- 计算神魂层级提供的属性
function M.CalcShenhunAttrs(role_id, true_level, scene_id)
    local p = GetPlayerData(role_id)
    if not p or not p.shenhunData then return {} end
    if scene_id and not M.IsEffectScene(scene_id) then return {} end
    local d = p.shenhunData
    if not d.open then return {} end
    local result = {}
    local stage = d.stage or 1
    for s = 1, stage do
        local lvlCfg = M.LEVEL_CFG[s]
        if lvlCfg then
            for lv = 1, M.CONST.STAGE_LEVEL_COUNT do
                local activated = d.activated_points and d.activated_points[s] and d.activated_points[s][lv]
                if activated then
                    local lvlData = lvlCfg[lv]
                    if lvlData and lvlData.attrs then
                        for _, attrDef in ipairs(lvlData.attrs) do
                            local attrKey = attrDef.attr or attrDef
                            local val = M.CalcAttrByFormula(attrDef.formula_id, true_level)
                            result[attrKey] = (result[attrKey] or 0) + val
                        end
                    end
                end
            end
        end
    end
    return result
end

--- 计算当前生效魂窍方案的太阴之气属性
function M.CalcActiveSlotAttrs(role_id, true_level, scene_id)
    local p = GetPlayerData(role_id)
    if not p or not p.shenhunData then return {} end
    if scene_id and not M.IsEffectScene(scene_id) then return {} end
    local d = p.shenhunData
    if not d.open then return {} end
    local planIdx = d.active_plan_index or 1
    local plan = d.plans and d.plans[planIdx]
    if not plan then return {} end
    local bag = d.taiyin_bag or {}
    local result = {}
    for slotId = 1, M.CONST.SLOT_COUNT do
        local slot = plan.slots and plan.slots[slotId]
        if slot and slot.taiyin_uid and slot.taiyin_uid > 0 then
            local taiyin = bag[slot.taiyin_uid]
            if taiyin and taiyin.attrs then
                for _, attrDef in ipairs(taiyin.attrs) do
                    local attrKey = attrDef.attr or ""
                    local val = M.CalcAttrByFormula(attrDef.formula_id, true_level)
                    result[attrKey] = (result[attrKey] or 0) + val
                end
            end
        end
    end
    return result
end

--- 计算神魂+魂窍总属性
function M.CalcTotalAttrs(role_id, true_level, scene_id)
    local shenhunAttrs = M.CalcShenhunAttrs(role_id, true_level, scene_id)
    local slotAttrs = M.CalcActiveSlotAttrs(role_id, true_level, scene_id)
    local result = {}
    for k, v in pairs(shenhunAttrs) do result[k] = (result[k] or 0) + v end
    for k, v in pairs(slotAttrs) do result[k] = (result[k] or 0) + v end
    return result
end

--- 玩家真身等级变化时刷新属性
function M.OnTrueLevelChange(role_id, old_level, new_level)
    -- 属性由外部属性系统按需重新计算，此处只做刷新标志
end

-- ============================================================================
-- 4. 魂窍解锁与方案
-- ============================================================================

--- 根据神魂阶位刷新已解锁魂窍
function M.RefreshUnlockedSlots(role_id)
    local p = GetPlayerData(role_id)
    if not p or not p.shenhunData then return end
    local d = p.shenhunData
    local stage = d.stage or 1
    if not d.unlocked_slots then d.unlocked_slots = {} end
    for slotId = 1, M.CONST.SLOT_COUNT do
        local slotCfg = M.SLOT_CFG[slotId]
        if slotCfg then
            d.unlocked_slots[slotId] = (stage >= (slotCfg.unlock_stage or 99))
        end
    end
end

--- 判断魂窍是否已解锁
function M.IsSlotUnlocked(role_id, slot_id)
    local p = GetPlayerData(role_id)
    if not p or not p.shenhunData then return false end
    local unlocked = p.shenhunData.unlocked_slots
    if not unlocked then return false end
    return unlocked[slot_id] == true
end

--- 获取两套魂窍方案
function M.GetPlans(role_id)
    local p = GetPlayerData(role_id)
    if not p or not p.shenhunData then return {} end
    return p.shenhunData.plans or {}
end

--- 获取当前生效方案
function M.GetActivePlan(role_id)
    local p = GetPlayerData(role_id)
    if not p or not p.shenhunData then return nil end
    local idx = p.shenhunData.active_plan_index or 1
    local plans = p.shenhunData.plans or {}
    return plans[idx]
end

--- 切换生效方案
function M.SwitchActivePlan(role_id, plan_index)
    local p = GetPlayerData(role_id)
    if not p then return false, "无角色数据" end
    if not p.shenhunData then return false, "神魂未开放" end
    plan_index = tonumber(plan_index) or 1
    if plan_index < 1 or plan_index > M.CONST.PLAN_COUNT then
        return false, "方案索引无效"
    end
    p.shenhunData.active_plan_index = plan_index
    p.shenhunData.update_time = os.time()
    Save(p)
    return true, "已切换至方案" .. tostring(plan_index)
end

-- ============================================================================
-- 5. 太阴之气注入/更换
-- ============================================================================

--- 获取玩家太阴之气列表
function M.GetTaiyinBag(role_id)
    local p = GetPlayerData(role_id)
    if not p or not p.shenhunData then return {} end
    return p.shenhunData.taiyin_bag or {}
end

--- 检查太阴之气是否可注入指定魂窍
function M.CanInjectTaiyin(role_id, plan_index, slot_id, taiyin_uid)
    local p = GetPlayerData(role_id)
    if not p or not p.shenhunData then return false, "神魂未开放" end
    if not M.IsSlotUnlocked(role_id, slot_id) then return false, "魂窍未解锁" end
    plan_index = tonumber(plan_index) or 1
    if plan_index < 1 or plan_index > M.CONST.PLAN_COUNT then
        return false, "方案索引无效" end
    local bag = p.shenhunData.taiyin_bag or {}
    local taiyin = bag[taiyin_uid]
    if not taiyin then return false, "太阴之气不存在" end
    return true, "可注入"
end

--- 注入太阴之气到魂窍
function M.InjectTaiyin(role_id, plan_index, slot_id, taiyin_uid)
    local p = GetPlayerData(role_id)
    if not p then return false, "无角色数据" end
    local can, msg = M.CanInjectTaiyin(role_id, plan_index, slot_id, taiyin_uid)
    if not can then return false, msg end
    local d = p.shenhunData
    plan_index = tonumber(plan_index) or d.active_plan_index or 1
    slot_id = tonumber(slot_id) or 1
    if not d.plans then d.plans = {} end
    if not d.plans[plan_index] then return false, "方案不存在" end
    if not d.plans[plan_index].slots then d.plans[plan_index].slots = {} end
    -- 替换逻辑：若原槽已有太阴之气，不操作（由ReplaceTaiyin处理）
    if d.plans[plan_index].slots[slot_id] then
        d.plans[plan_index].slots[slot_id].taiyin_uid = taiyin_uid
    end
    d.update_time = os.time()
    Save(p)
    return true, "注入成功"
end

--- 卸下指定魂窍中的太阴之气
function M.RemoveTaiyin(role_id, plan_index, slot_id)
    local p = GetPlayerData(role_id)
    if not p or not p.shenhunData then return false, "无数据" end
    plan_index = tonumber(plan_index) or p.shenhunData.active_plan_index or 1
    slot_id = tonumber(slot_id) or 1
    local plan = p.shenhunData.plans and p.shenhunData.plans[plan_index]
    if not plan or not plan.slots then return false, "方案不存在" end
    if not plan.slots[slot_id] then return false, "槽位不存在" end
    plan.slots[slot_id].taiyin_uid = 0
    p.shenhunData.update_time = os.time()
    Save(p)
    return true, "已卸下"
end

--- 自由更换太阴之气
function M.ReplaceTaiyin(role_id, plan_index, slot_id, new_taiyin_uid)
    local p = GetPlayerData(role_id)
    if not p then return false, "无角色数据" end
    -- 先卸下旧的
    M.RemoveTaiyin(role_id, plan_index, slot_id)
    -- 再注入新的
    return M.InjectTaiyin(role_id, plan_index, slot_id, new_taiyin_uid)
end

--- 获取太阴之气实际属性条数
function M.GetTaiyinAttrCount(grade)
    local cfg = M.TAIYIN_GRADE_CFG[grade]
    if not cfg then return 0 end
    return cfg.attr_count or 0
end

-- ============================================================================
-- 6. 冥海引魂
-- ============================================================================

--- 生成下一个太阴之气UID
local function NextTaiyinUid(d)
    if not d then return 1 end
    local bag = d.taiyin_bag or {}
    local maxUid = 0
    for uid, _ in pairs(bag) do
        if tonumber(uid) and tonumber(uid) > maxUid then
            maxUid = tonumber(uid)
        end
    end
    return maxUid + 1
end

--- 获取当前引魂阶段
function M.GetSummonStage(role_id)
    local p = GetPlayerData(role_id)
    if not p or not p.shenhunData then return 1 end
    return p.shenhunData.summon_stage or 1
end

--- 获取当前阶段引魂概率展示数据
function M.GetSummonPreview(role_id)
    local stage = M.GetSummonStage(role_id)
    local stageCfg = M.SUMMON_STAGE_CFG[stage]
    if not stageCfg then return {} end
    return {
        stage = stage,
        name = stageCfg.name or "未知",
        grade_weight = stageCfg.grade_weight or {},
        is_max = stageCfg.is_max or false,
    }
end

--- 检查是否可普通引魂
function M.CanSummon(role_id)
    local p = GetPlayerData(role_id)
    if not p or not p.shenhunData then return false, "神魂未开放" end
    if not p.shenhunData.open then return false, "神魂未开放" end
    local stage = p.shenhunData.summon_stage or 1
    local stageCfg = M.SUMMON_STAGE_CFG[stage]
    if not stageCfg then return false, "引魂阶段配置不存在" end
    local needCount = 0
    if stageCfg.cost and stageCfg.cost[1] then
        needCount = stageCfg.cost[1].count or 1
    end
    local hasCount = 0
    if InventoryManager and InventoryManager.GetItemCount then
        hasCount = InventoryManager.GetItemCount(p, M.CONST.ITEM_MINGHAI_XIAGUANG)
    end
    if hasCount < needCount then return false, "冥海霞光不足" end
    return true, "可引魂"
end

--- 根据权重随机太阴之气品质
function M.RandomTaiyinGradeBySummonStage(stage)
    local stageCfg = M.SUMMON_STAGE_CFG[stage]
    if not stageCfg or not stageCfg.grade_weight then return 3 end
    local total = 0
    for _, w in pairs(stageCfg.grade_weight) do total = total + w end
    if total <= 0 then return 3 end
    local roll = math.random(1, total)
    local cumulative = 0
    for grade = 1, 3 do
        local weight = stageCfg.grade_weight[grade] or 0
        cumulative = cumulative + weight
        if roll <= cumulative then return grade end
    end
    return 3
end

--- 根据品质生成太阴之气属性
function M.GenerateTaiyinAttrs(grade)
    local cfg = M.TAIYIN_GRADE_CFG[grade]
    if not cfg then return {} end
    local count = cfg.attr_count or 1
    local poolKeys = {}
    for k, _ in pairs(M.TAIYIN_ATTR_POOL) do table.insert(poolKeys, k) end
    if #poolKeys <= 0 then return {} end
    -- 随机选取不重复的属性
    local shuffled = {}
    for i, k in ipairs(poolKeys) do shuffled[i] = k end
    for i = #shuffled, 2, -1 do
        local j = math.random(i)
        shuffled[i], shuffled[j] = shuffled[j], shuffled[i]
    end
    local attrs = {}
    for i = 1, math.min(count, #shuffled) do
        local poolEntry = M.TAIYIN_ATTR_POOL[shuffled[i]]
        if poolEntry then
            table.insert(attrs, {
                attr = poolEntry.attr,
                formula_id = poolEntry.formula_id,
                value = nil,
                is_difu_special = (poolEntry.effect_scope == "difu"),
            })
        end
    end
    return attrs
end

--- 普通引魂
function M.SummonTaiyin(role_id)
    local p = GetPlayerData(role_id)
    if not p then return false, "无角色数据" end
    local can, msg = M.CanSummon(role_id)
    if not can then return false, msg end
    local d = p.shenhunData
    local stage = d.summon_stage or 1
    local stageCfg = M.SUMMON_STAGE_CFG[stage]

    -- 扣冥海霞光
    local needCount = 1
    if stageCfg.cost and stageCfg.cost[1] then
        needCount = stageCfg.cost[1].count or 1
    end
    if needCount > 0 and InventoryManager and InventoryManager.RemoveItem then
        InventoryManager.RemoveItem(p, M.CONST.ITEM_MINGHAI_XIAGUANG, needCount)
    end

    -- 随机品质
    local grade = M.RandomTaiyinGradeBySummonStage(stage)
    local attrs = M.GenerateTaiyinAttrs(grade)

    -- 生成太阴之气实例
    local uid = NextTaiyinUid(d)
    if not d.taiyin_bag then d.taiyin_bag = {} end
    d.taiyin_bag[uid] = {
        uid = uid,
        cfg_id = 0,
        grade = grade,
        color = (M.TAIYIN_GRADE_CFG[grade] and M.TAIYIN_GRADE_CFG[grade].color) or "blue",
        attrs = attrs,
        bind = true,
        create_time = os.time(),
    }

    -- 刷新下一阶段
    local nextStage = M.RollNextSummonStage(stage)
    d.summon_stage = nextStage

    d.update_time = os.time()
    Save(p)
    return true, "引魂成功", d.taiyin_bag[uid]
end

--- 消耗冥海神光，直接将引魂阶段升到最高阶
function M.UpgradeSummonStageToMax(role_id)
    local p = GetPlayerData(role_id)
    if not p then return false, "无角色数据" end
    if not p.shenhunData then return false, "神魂未开放" end
    local needItem = M.DIRECT_MAX_STAGE_COST.item
    local needCount = M.DIRECT_MAX_STAGE_COST.count or 1
    local hasCount = 0
    if InventoryManager and InventoryManager.GetItemCount then
        hasCount = InventoryManager.GetItemCount(p, needItem)
    end
    if hasCount < needCount then return false, "冥海神光不足" end

    if InventoryManager and InventoryManager.RemoveItem then
        InventoryManager.RemoveItem(p, needItem, needCount)
    end

    p.shenhunData.summon_stage = 99
    p.shenhunData.update_time = os.time()
    Save(p)
    return true, "引魂阶段已升至" .. M.CONST.MAX_SUMMON_STAGE_NAME
end

--- 每次引魂后刷新阶段
function M.RollNextSummonStage(current_stage)
    local stageCfg = M.SUMMON_STAGE_CFG[current_stage]
    if not stageCfg then return current_stage end
    if stageCfg.is_max then
        local weights = stageCfg.next_stage_change_weight or {}
        local downWeight = weights.down or 0
        local keepWeight = weights.keep or 80
        local total = downWeight + keepWeight
        if total <= 0 then return current_stage end
        local roll = math.random(1, total)
        if roll <= downWeight then
            return math.max(1, current_stage - 1)
        else
            return current_stage
        end
    end
    local weights = stageCfg.next_stage_change_weight or { down = 0, keep = 30, up = 70 }
    local total = (weights.down or 0) + (weights.keep or 0) + (weights.up or 0)
    if total <= 0 then return current_stage end
    local roll = math.random(1, total)
    local cumulative = 0
    cumulative = cumulative + (weights.down or 0)
    if roll <= cumulative then
        return math.max(1, current_stage - 1)
    end
    cumulative = cumulative + (weights.keep or 0)
    if roll <= cumulative then
        return current_stage
    end
    -- up
    return math.min(99, current_stage + 1)
end

-- ============================================================================
-- 7. 魂器联动
-- ============================================================================

--- 获取神魂阶位允许魂器生效的属性条数
function M.GetSoulItemValidAttrCount(role_id)
    local p = GetPlayerData(role_id)
    if not p or not p.shenhunData then return 0 end
    local stage = p.shenhunData.stage or 1
    local cfg = M.STAGE_CFG[stage]
    if not cfg then return 0 end
    return cfg.soul_item_attr_unlock_count or 0
end

--- 获取神魂阶位允许魂器技能生效等级上限
function M.GetSoulItemSkillLevelLimit(role_id)
    local p = GetPlayerData(role_id)
    if not p or not p.shenhunData then return 0 end
    local stage = p.shenhunData.stage or 1
    local cfg = M.STAGE_CFG[stage]
    if not cfg then return 0 end
    return cfg.soul_item_skill_level_limit or 0
end

--- 计算魂器实际技能等级
function M.GetSoulItemValidSkillLevel(role_id, soul_item)
    if not soul_item then return 0 end
    local limit = M.GetSoulItemSkillLevelLimit(role_id)
    local skillLevel = soul_item.skill_level or soul_item.skillLv or 0
    return math.min(skillLevel, limit)
end

-- ============================================================================
-- 8. 阴德满级用途（占位，对接活动/商店系统）
-- ============================================================================

function M.IsYindeShopOpen(role_id)
    local p = GetPlayerData(role_id)
    if not p or not p.shenhunData then return false end
    return p.shenhunData.maxed == true
end

function M.BuyYindeShopGoods(role_id, goods_id, count)
    -- 占位：对接商店系统
    if not M.IsYindeShopOpen(role_id) then return false, "阴德商店未开放" end
    return true, "购买成功（功能占位）"
end

function M.ExchangeBrawlScoreByYinde(role_id, round_id)
    if not M.IsYindeShopOpen(role_id) then return false, "神魂未满级" end
    -- 占位：扣阴德，加地府大乱斗积分
    return true, "兑换成功（功能占位）"
end

function M.ChooseArenaYindeBuff(role_id, buff_id)
    if not M.IsYindeShopOpen(role_id) then return false, "神魂未满级" end
    -- 占位：地府竞技大赛BUFF增强
    return true, "增强已选择（功能占位）"
end

-- ============================================================================
-- 9. 事件钩子
-- ============================================================================

function M.OnFinishDifuMainTask(role_id)
    return M.Open(role_id)
end

function M.OnFinishShenhunGuide(role_id)
    return M.Open(role_id)
end

function M.OnAddYinde(role_id, count, source)
    -- 阴德已有InventoryManager管理，此处可触发UI刷新
end

function M.OnEnterDifuScene(role_id, scene_id)
    -- 进入地府场景时可刷新神魂属性
end

function M.OnLeaveDifuScene(role_id, scene_id)
    -- 离开地府场景时移除神魂属性
end

function M.OnSoulItemChange(role_id, soul_item)
    -- 魂器变化时重新计算限制
end

-- ============================================================================
-- 战斗属性加成（供 PlayerData.RecalcCombat 调用）
-- ============================================================================
function M.GetShenhunCombatBonus(p)
    local bonus = { attack = 0, defense = 0, maxHp = 0, speed = 0 }
    if not p or not p.shenhunData or not p.shenhunData.open then
        return bonus
    end
    local role_id = p.role_id or p.id or ""
    local true_level = p.shenhunData.stage or 1
    local attrs = M.CalcTotalAttrs(role_id, true_level, nil)
    if attrs then
        for k, v in pairs(attrs) do
            if bonus[k] ~= nil then
                bonus[k] = (bonus[k] or 0) + v
            end
        end
    end
    return bonus
end

-- ============================================================================
-- 初始化新角色神魂数据（在角色创建时调用）
-- ============================================================================
function M.InitNewCharacter(p)
    if not p then return end
    EnsureShenhunData(p)
end

function M.EnsureData(p)
    if not p then return end
    if not p.shenhunData then EnsureShenhunData(p) end
    -- 兼容旧数据：保证方案槽位完整
    if p.shenhunData then
        for pi = 1, M.CONST.PLAN_COUNT do
            if not p.shenhunData.plans then p.shenhunData.plans = {} end
            if not p.shenhunData.plans[pi] then
                p.shenhunData.plans[pi] = {
                    plan_index = pi,
                    slots = {}
                }
            end
            for si = 1, M.CONST.SLOT_COUNT do
                if not p.shenhunData.plans[pi].slots then
                    p.shenhunData.plans[pi].slots = {}
                end
                if not p.shenhunData.plans[pi].slots[si] then
                    p.shenhunData.plans[pi].slots[si] = { slot_id = si, taiyin_uid = 0 }
                end
            end
        end
    end
end

return M

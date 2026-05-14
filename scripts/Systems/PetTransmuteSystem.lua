-- ============================================================================
-- PetTransmuteSystem.lua - 宠物羽化/飞升/变异系统（问道一比一完整版）
-- 羽化三阶段：第一阶段成长率+8% → 第二阶段+16% → 第三阶段+24%
-- 飞升：宠物达到条件后飞升（外形变化+资质大幅提升）
-- 变异：概率变异系统，变异丹消耗，变异后外形+资质变更
-- ============================================================================

local GameConfig = require "Config.GameConfig"
local PlayerData = require "Core.PlayerData"
local PetData = require "Systems.PetData"
local InventoryManager = require "Systems.InventoryManager"

local M = {}

-- ============================================================================
-- 羽化常量
-- ============================================================================
local TRANSMUTE_MAX = 100
local PHASE_BONUS = { 0.08, 0.16, 0.24 }

local TRANSMUTE_MATERIALS = {
    { id = "yuhua_stone",   name = "羽化石",   need = 5 },
    { id = "lingqi_orb",    name = "灵气珠",   need = 3 },
    { id = "tianling_pill", name = "天灵丹",   need = 2 },
    { id = "ninghun_dew",   name = "凝魂露",   need = 4 },
    { id = "guiyuan_herb",  name = "归元草",   need = 6 },
    { id = "pozhang_talisman", name = "破障符", need = 1 },
}

-- ============================================================================
-- 变异等级定义
-- ============================================================================
M.MutationLevels = {
    { id = 1, key = "BASE",    name = "普通",   statMult = 1.0,  appearance = nil,          mutationPill = 0 },
    { id = 2, key = "MUTATED", name = "变异",   statMult = 1.2,  appearance = "special",    mutationPill = 3 },
    { id = 3, key = "RARE",    name = "稀有变异", statMult = 1.35, appearance = "rare_special", mutationPill = 8 },
    { id = 4, key = "LEGEND",  name = "传说变异", statMult = 1.5, appearance = "legend",     mutationPill = 20 },
}

-- ============================================================================
-- 变异路线配置（每种宠物可变异成的外形）
-- ============================================================================
M.MutationRoutes = {
    pet_tiger = {
        { toAppearance = "tiger_mutated_1", toName = "金纹白虎", needLevel = 60, mutationLevel = 2, costPill = 3, costSilver = 100000, baseProb = 0.30 },
        { toAppearance = "tiger_mutated_2", toName = "暗影虎", needLevel = 75, mutationLevel = 3, costPill = 8, costSilver = 300000, baseProb = 0.15 },
        { toAppearance = "tiger_mutated_3", toName = "帝虎", needLevel = 90, mutationLevel = 4, costPill = 20, costSilver = 600000, baseProb = 0.05 },
    },
    pet_wolf = {
        { toAppearance = "wolf_mutated_1", toName = "月影狼", needLevel = 55, mutationLevel = 2, costPill = 3, costSilver = 80000, baseProb = 0.30 },
        { toAppearance = "wolf_mutated_2", toName = "霜狼", needLevel = 75, mutationLevel = 3, costPill = 8, costSilver = 250000, baseProb = 0.15 },
        { toAppearance = "wolf_mutated_3", toName = "狼神", needLevel = 90, mutationLevel = 4, costPill = 20, costSilver = 500000, baseProb = 0.05 },
    },
    pet_fox = {
        { toAppearance = "fox_mutated_1", toName = "炎狐", needLevel = 55, mutationLevel = 2, costPill = 3, costSilver = 80000, baseProb = 0.30 },
        { toAppearance = "fox_mutated_2", toName = "冰晶狐", needLevel = 75, mutationLevel = 3, costPill = 8, costSilver = 300000, baseProb = 0.15 },
        { toAppearance = "fox_mutated_3", toName = "玄狐", needLevel = 90, mutationLevel = 4, costPill = 20, costSilver = 600000, baseProb = 0.05 },
    },
    pet_bear = {
        { toAppearance = "bear_mutated_1", toName = "熔岩熊", needLevel = 60, mutationLevel = 2, costPill = 3, costSilver = 100000, baseProb = 0.35 },
        { toAppearance = "bear_mutated_2", toName = "冰霜巨熊", needLevel = 78, mutationLevel = 3, costPill = 8, costSilver = 350000, baseProb = 0.15 },
        { toAppearance = "bear_mutated_3", toName = "山岭巨人熊", needLevel = 92, mutationLevel = 4, costPill = 20, costSilver = 700000, baseProb = 0.05 },
    },
}

-- ============================================================================
-- 羽化初始化
-- ============================================================================
function M.InitNewCharacter(p)
    if not p then return end
    p.pets = p.pets or {}
    for _, pet in ipairs(p.pets) do
        if pet.transmutePhase == nil then pet.transmutePhase = 0 end
        if pet.transmuteVal == nil then pet.transmuteVal = 0 end
        if pet.mutationLevel == nil then pet.mutationLevel = 1 end
        if pet.ascended == nil then pet.ascended = false end
    end
end

-- ============================================================================
-- 羽化阶段查询
-- ============================================================================
function M.GetTransmutePhase(petIdx)
    local p = PlayerData.GetPlayer()
    if not p or not p.pets then return 0 end
    local pet = p.pets[petIdx or 1]
    if not pet then return 0 end
    return pet.transmutePhase or 0
end

function M.GetTransmuteProgress(petIdx)
    local val = M.GetTransmuteVal(petIdx)
    return val, TRANSMUTE_MAX
end

function M.GetTransmuteVal(petIdx)
    local p = PlayerData.GetPlayer()
    if not p or not p.pets then return 0 end
    local pet = p.pets[petIdx or 1]
    if not pet then return 0 end
    return pet.transmuteVal or 0
end

-- ============================================================================
-- 羽化材料检查
-- ============================================================================
function M.CheckMaterials(petIdx)
    local p = PlayerData.GetPlayer()
    if not p or not p.bag then return false, "背包数据异常" end

    local bagItems = {}
    for _, item in ipairs(p.bag) do
        if item and item.id then
            bagItems[item.id] = (bagItems[item.id] or 0) + (item.count or 1)
        end
    end

    for _, mat in ipairs(TRANSMUTE_MATERIALS) do
        local have = bagItems[mat.id] or 0
        if have < mat.need then
            return false, string.format("%s不足（需要%d，拥有%d）", mat.name, mat.need, have)
        end
    end
    return true, ""
end

-- ============================================================================
-- 执行羽化
-- ============================================================================
function M.DoTransmute(petIdx)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end

    local pet = p.pets[petIdx]
    if not pet then return false, "宠物不存在" end

    pet.transmutePhase = pet.transmutePhase or 0
    pet.transmuteVal = pet.transmuteVal or 0

    -- 已达到第三阶段无法继续
    if pet.transmutePhase >= 3 then
        return false, "宠物已完成三阶段羽化"
    end

    if pet.transmuteVal >= TRANSMUTE_MAX then
        return false, "羽化值已满，请进行羽化突破"
    end

    local ok, msg = M.CheckMaterials(petIdx)
    if not ok then return false, msg end

    -- 消耗材料
    local matMap = {}
    for _, m in ipairs(TRANSMUTE_MATERIALS) do
        matMap[m.id] = m.need
    end
    InventoryManager.ConsumeBagItems(p, matMap)

    local gain = math.random(15, 25)
    pet.transmuteVal = math.min(TRANSMUTE_MAX, (pet.transmuteVal or 0) + gain)

    PlayerData.Save()
    return true, string.format("羽化成功！羽化值+%d（%d/%d），当前第%d阶段", gain, pet.transmuteVal, TRANSMUTE_MAX, pet.transmutePhase)
end

-- ============================================================================
-- 羽化突破
-- ============================================================================
function M.DoTransmuteBreakthrough(petIdx)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end

    local pet = p.pets[petIdx]
    if not pet then return false, "宠物不存在" end

    pet.transmutePhase = pet.transmutePhase or 0
    pet.transmuteVal = pet.transmuteVal or 0

    if pet.transmutePhase >= 3 then
        return false, "宠物已完成三阶段羽化"
    end

    if pet.transmuteVal < TRANSMUTE_MAX then
        return false, string.format("羽化值未满（%d/%d）", pet.transmuteVal, TRANSMUTE_MAX)
    end

    if (p.money.gold or 0) < 200 then
        return false, "金元券不足，需要200"
    end

    p.money.gold = p.money.gold - 200

    -- 突破到下一阶段
    pet.transmutePhase = (pet.transmutePhase or 0) + 1
    pet.transmuteVal = 0

    -- 重算属性
    PetData.RecalcPetStats(pet)
    pet.hp = pet.maxHp
    pet.mp = pet.maxMp

    local nextBonus = PHASE_BONUS[pet.transmutePhase] or 0
    local phaseDesc = { "第一阶段", "第二阶段", "第三阶段" }

    PlayerData.Save()
    return true, string.format("羽化突破成功！%s达成，成长率+%d%%！", phaseDesc[pet.transmutePhase] or "最终阶段", math.floor(nextBonus * 100))
end

-- ============================================================================
-- 羽化预览
-- ============================================================================
function M.GetTransmutePreview(petIdx)
    local p = PlayerData.GetPlayer()
    if not p then return nil end
    local pet = p.pets[petIdx]
    if not pet then return nil end

    local nextPhase = (pet.transmutePhase or 0) + 1
    local nextBonus = PHASE_BONUS[nextPhase] or 0

    return {
        currentVal = pet.transmuteVal or 0,
        maxVal = TRANSMUTE_MAX,
        transmutePhase = pet.transmutePhase or 0,
        currentBonus = PHASE_BONUS[pet.transmutePhase or 0] or 0,
        nextPhase = nextPhase <= 3 and nextPhase or nil,
        nextBonus = nextBonus,
        materials = TRANSMUTE_MATERIALS,
        isComplete = (pet.transmutePhase or 0) >= 3,
    }
end

-- ============================================================================
-- 飞升系统
-- ============================================================================

-- 飞升条件配置
M.AscendConditions = {
    minLevel = 80,        -- 最低等级
    minQuality = 4,       -- 最低品质（极品）
    costGold = 500,       -- 金元券消耗
    costItems = {         -- 额外材料消耗
        tianling_pill = 5,
        pozhang_talisman = 3,
    },
}

-- 飞升属性加成
M.AscendStatBonus = {
    maxHp = 5000,
    attack = 1000,
    defense = 500,
    magicAtk = 500,
    magicDef = 300,
    speed = 200,
}

-- 飞升后外观变化（每种宠物指定飞升外观）
M.AscendAppearances = {
    pet_tiger    = { appearance = "ascend_tiger",    name = "白虎·飞升" },
    pet_wolf     = { appearance = "ascend_wolf",     name = "天狼·飞升" },
    pet_fox      = { appearance = "ascend_fox",      name = "天狐·飞升" },
    pet_tortoise = { appearance = "ascend_turtle",   name = "玄武·飞升" },
    pet_crane    = { appearance = "ascend_crane",    name = "天鹤·飞升" },
    pet_bear     = { appearance = "ascend_bear",     name = "炎熊·飞升" },
}

--- 宠物飞升（委托 PetEvolveSystem）
function M.AscendPet(petIndex)
    local PetEvolveSystem = require "Systems.PetEvolveSystem"
    if PetEvolveSystem.AscendPet then
        return PetEvolveSystem.AscendPet(petIndex)
    end
    return false, "飞升系统不可用"
end

-- ============================================================================
-- 变异系统
-- ============================================================================

--- 获取宠物变异状态
function M.GetMutationStatus(petIndex)
    local p = PlayerData.GetPlayer()
    if not p then return nil end
    local pet = p.pets[petIndex]
    if not pet then return nil end

    local mLvl = math.min(pet.mutationLevel or 1, #M.MutationLevels)
    local mDef = M.MutationLevels[mLvl]
    local routes = M.MutationRoutes[pet.templateId]

    return {
        currentLevel = mLvl,
        currentName = mDef.name,
        currentMult = mDef.statMult,
        appearance = mDef.appearance or pet.appearance,
        availableRoutes = routes,
        canMutate = routes and #routes > 0 and pet.transmutePhase >= 1,
    }
end

--- 执行变异
function M.DoMutation(petIndex, routeIndex)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end

    local pet = p.pets[petIndex]
    if not pet then return false, "宠物不存在" end

    if (pet.transmutePhase or 0) < 1 then
        return false, "需要至少完成1阶段羽化才能尝试变异"
    end

    local routes = M.MutationRoutes[pet.templateId]
    if not routes or not routes[routeIndex] then
        return false, "该宠物没有对应的变异路线"
    end

    local route = routes[routeIndex]
    local mLvl = math.min(pet.mutationLevel or 1, #M.MutationLevels)

    -- 检查等级要求
    if pet.level < route.needLevel then
        return false, "需要" .. route.needLevel .. "级才能尝试此变异"
    end

    -- 检查当前变异等级是否允许
    if mLvl >= route.mutationLevel then
        return false, "当前变异等级已达" .. M.MutationLevels[mLvl].name .. "，无法退化"
    end

    -- 检查变异丹
    if (p.money.silver or 0) < route.costSilver then
        return false, "银元宝不足，需要" .. route.costSilver
    end

    -- 检查背包里的变异丹数量
    local pillCount = 0
    if p.bag then
        for _, item in ipairs(p.bag) do
            if item and item.id == "bianyi_pill" then
                pillCount = pillCount + (item.count or 1)
            end
        end
    end
    if pillCount < route.costPill then
        return false, "变异丹不足（需要" .. route.costPill .. "，拥有" .. pillCount .. "）"
    end

    -- 扣除消耗
    p.money.silver = p.money.silver - route.costSilver
    InventoryManager.ConsumeBagItems(p, { bianyi_pill = route.costPill })

    -- 概率判定（可叠加幸运值加成）
    local finalProb = route.baseProb
    -- 变异丹数量越多概率越高（每颗额外+2%）
    finalProb = finalProb + route.costPill * 0.02
    -- 已羽化阶段加成
    finalProb = finalProb + (pet.transmutePhase or 0) * 0.05
    finalProb = math.min(finalProb, 0.80)

    local success = math.random() < finalProb

    if success then
        -- 变异成功
        pet.mutationLevel = route.mutationLevel
        pet.appearance = route.toAppearance
        pet.name = route.toName
        pet.mutated = true

        -- 属性提升（按变异倍数）
        local mult = M.MutationLevels[route.mutationLevel].statMult
        pet.maxHp = math.floor((pet.maxHp or 100) * mult)
        pet.attack = math.floor((pet.attack or 10) * mult)
        pet.defense = math.floor((pet.defense or 5) * mult)
        pet.magicAtk = math.floor((pet.magicAtk or 5) * mult)
        pet.magicDef = math.floor((pet.magicDef or 5) * mult)
        pet.speed = math.floor((pet.speed or 5) * mult)
        pet.hp = pet.maxHp
        pet.mp = pet.maxMp or pet.mp

        PetData.RecalcPetStats(pet)

        PlayerData.Save()
        return true, string.format("变异成功！%s已变异为%s！全属性x%.2f", pet.name, route.toName, mult)
    else
        PlayerData.Save()
        return true, string.format("变异失败……材料已消耗，变异概率%.0f%%", finalProb * 100)
    end
end

--- 获取变异预览
function M.GetMutationPreview(petIndex)
    local p = PlayerData.GetPlayer()
    if not p then return nil, "无角色数据" end
    local pet = p.pets[petIndex]
    if not pet then return nil, "宠物不存在" end

    local routes = M.MutationRoutes[pet.templateId]
    local result = {
        canMutate = routes and #routes > 0 and (pet.transmutePhase or 0) >= 1,
        currentMutationLevel = pet.mutationLevel or 1,
        currentMutationName = (M.MutationLevels[pet.mutationLevel or 1] or {}).name or "普通",
        routes = {},
    }

    if routes then
        local mLvl = math.min(pet.mutationLevel or 1, #M.MutationLevels)
        for i, r in ipairs(routes) do
            local possible = pet.level >= r.needLevel and mLvl < r.mutationLevel
            local finalProb = math.min(r.baseProb + r.costPill * 0.02 + (pet.transmutePhase or 0) * 0.05, 0.80)
            table.insert(result.routes, {
                index = i,
                toName = r.toName,
                needLevel = r.needLevel,
                costPill = r.costPill,
                costSilver = r.costSilver,
                baseProb = r.baseProb,
                finalProb = finalProb,
                possible = possible,
            })
        end
    end

    return result, nil
end



return M

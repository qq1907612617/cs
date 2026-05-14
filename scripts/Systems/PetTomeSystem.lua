-- ============================================================================
-- PetTomeSystem.lua - 宠物天书系统（问道一比一完整版）
-- 法系/力系/五行/防御四大类，灵气/品质/等级，战斗中触发
-- ============================================================================

local PlayerData = require "Core.PlayerData"

local M = {}

local MAX_TOMES = 3

-- ============================================================================
-- 天书品质 白 < 蓝 < 金
-- 金色天书加的宠物基础属性（气血/速度/防御）最多
-- ============================================================================
local TOME_QUALITY = {
    WHITE = { id = 1, name = "白色",   color = {200,200,200,255}, propBonus = 0 },
    BLUE  = { id = 2, name = "蓝色",   color = {65,105,225,255},  propBonus = 0.05 },
    GOLD  = { id = 3, name = "金色",   color = {255,215,0,255},   propBonus = 0.10 },
}

local TOME_QUALITY_MAP = {}

-- ============================================================================
-- 天书定义（问道一比一）
-- ============================================================================
M.TomeDefs = {
    -- ============================
    -- 第一类：法系天书（法宠法术攻击触发）
    -- ============================
    {
        id = "tome_xiuluo",
        name = "修罗术",
        category = "magic",
        desc = "法术连击，概率自动再放一次法术",
        trigger = "onMagicAtk",
        effect = { comboCount = 1, comboDmgReduce = 0.7, triggerRate = 0.20 },
    },
    {
        id = "tome_nuji",
        name = "怒击",
        category = "magic",
        desc = "法术暴击，大幅提升法伤",
        trigger = "onMagicAtk",
        effect = { critMult = 1.5, triggerRate = 0.20 },
    },
    {
        id = "tome_xiangmozhan",
        name = "降魔斩",
        category = "magic",
        desc = "忽视目标全部法术抗性",
        trigger = "onMagicAtk",
        effect = { ignoreResist = 1.0, triggerRate = 0.25 },
    },
    -- ============================
    -- 第二类：力系天书（物理普攻触发）
    -- ============================
    {
        id = "tome_kuangbao",
        name = "狂暴",
        category = "physical",
        desc = "物理溅射群伤，打到目标周围多个小怪",
        trigger = "onPhysAtk",
        effect = { splashCount = 2, splashDmg = 0.5, triggerRate = 0.25 },
    },
    {
        id = "tome_potian",
        name = "破天",
        category = "physical",
        desc = "无视敌方物理防御",
        trigger = "onPhysAtk",
        effect = { ignoreDef = 1.0, triggerRate = 0.25 },
    },
    {
        id = "tome_moyin",
        name = "魔引",
        category = "physical",
        desc = "吸取对手大量法力值",
        trigger = "onPhysAtk",
        effect = { mpSteal = 0.20, triggerRate = 0.25 },
    },
    -- ============================
    -- 第三类：五行天书（物理攻击触发，附加五行法术伤害）
    -- ============================
    {
        id = "tome_jinglei",
        name = "惊雷",
        category = "element",
        element = "GOLD",
        desc = "附加金系法术伤害",
        trigger = "onPhysAtk",
        effect = { extraDmgMult = 0.4, triggerRate = 0.30 },
    },
    {
        id = "tome_qingmu",
        name = "青木",
        category = "element",
        element = "WOOD",
        desc = "附加木系法术伤害",
        trigger = "onPhysAtk",
        effect = { extraDmgMult = 0.4, triggerRate = 0.30 },
    },
    {
        id = "tome_hanbing",
        name = "寒冰",
        category = "element",
        element = "WATER",
        desc = "附加水系法术伤害",
        trigger = "onPhysAtk",
        effect = { extraDmgMult = 0.4, triggerRate = 0.30 },
    },
    {
        id = "tome_lieyan",
        name = "烈炎",
        category = "element",
        element = "FIRE",
        desc = "附加火系法术伤害",
        trigger = "onPhysAtk",
        effect = { extraDmgMult = 0.4, triggerRate = 0.30 },
    },
    {
        id = "tome_suishi",
        name = "碎石",
        category = "element",
        element = "EARTH",
        desc = "附加土系法术伤害",
        trigger = "onPhysAtk",
        effect = { extraDmgMult = 0.4, triggerRate = 0.30 },
    },
    -- ============================
    -- 第四类：防御保命天书（被攻击触发）
    -- ============================
    {
        id = "tome_xianfeng",
        name = "仙风",
        category = "defense",
        desc = "受到连击伤害时，概率抵挡连击后续全部段数",
        trigger = "onComboHit",
        effect = { blockCombo = true, triggerRate = 0.25 },
    },
    {
        id = "tome_yunti",
        name = "云体",
        category = "defense",
        desc = "受到物理必杀暴击时，概率抵消本次必杀",
        trigger = "onCritHit",
        effect = { blockCrit = true, triggerRate = 0.25 },
    },
    {
        id = "tome_fanji",
        name = "反击",
        category = "defense",
        desc = "被物理攻击命中时，自动反手普通攻击",
        trigger = "onPhysHit",
        effect = { counterDmgPct = 0.6, triggerRate = 0.20 },
    },
    {
        id = "tome_jinzhong",
        name = "尽忠",
        category = "defense",
        desc = "减少宠物忠诚度掉落速度（当前为寿命消耗降低）",
        trigger = "onBattleEnd",
        effect = { lifespanSave = 0.5, triggerRate = 1.0 },
    },
    {
        id = "tome_fengzhen",
        name = "风阵",
        category = "defense",
        desc = "受到物理攻击时概率降低所受伤害",
        trigger = "onPhysHit",
        effect = { dmgReducePct = 0.40, triggerRate = 0.25 },
    },
}

M.TomeDefMap = {}
for _, t in ipairs(M.TomeDefs) do
    M.TomeDefMap[t.id] = t
end

function M.GetTomeDef(tomeId)
    return M.TomeDefMap[tomeId]
end

function M.GetTomesByCategory(category)
    local result = {}
    for _, t in ipairs(M.TomeDefs) do
        if t.category == category then
            table.insert(result, t)
        end
    end
    return result
end

-- ============================================================================
-- 天书品质属性加成
-- ============================================================================
function M.GetTomePropBonus(quality)
    for _, q in ipairs(TOME_QUALITY) do
        if q.name == quality or q.id == quality then
            return q.propBonus
        end
    end
    return 0
end

function M.GetTomeQualityName(quality)
    for _, q in ipairs(TOME_QUALITY) do
        if q.id == quality then return q.name end
    end
    return "白色"
end

function M.GetTomeQualityColor(quality)
    for _, q in ipairs(TOME_QUALITY) do
        if q.id == quality then return q.color end
    end
    return {200,200,200,255}
end

-- ============================================================================
-- 触发率 = 基础触发率 + 等级 * 0.015
-- ============================================================================
function M.CalcTriggerRate(tome)
    if not tome then return 0 end
    local baseRate = 0
    local def = M.GetTomeDef(tome.id)
    if def and def.effect then baseRate = def.effect.triggerRate or 0.20 end
    local levelBonus = (tome.level or 1) * 0.015
    return math.min(baseRate + levelBonus, 0.80)
end

-- ============================================================================
-- 装备天书
-- ============================================================================
function M.EquipTome(petIndex, tomeId, quality)
    local p = PlayerData.GetPlayer()
    if not p or not p.pets then return false, "无角色数据" end

    local pet = p.pets[petIndex]
    if not pet then return false, "宠物不存在" end

    local tomeDef = M.GetTomeDef(tomeId)
    if not tomeDef then return false, "未知的天书" end

    -- 检查是否已装备同ID天书
    for _, t in ipairs(pet.tomes or {}) do
        if t.id == tomeId then
            return false, "该天书已装备（同一只宠物不能带两本一样的天书）"
        end
    end

    -- 检查槽位
    if #(pet.tomes or {}) >= MAX_TOMES then
        return false, "天书槽位已满（最多" .. MAX_TOMES .. "本）"
    end

    -- 检查背包天书道具
    if not M.HasTomeItem(tomeId) then
        return false, "背包中没有该天书"
    end

    -- 消耗天书道具
    M.ConsumeTomeItem(tomeId)

    quality = quality or tomeDef.quality or 1
    local qBonus = M.GetTomePropBonus(quality)

    -- 装备天书
    pet.tomes = pet.tomes or {}
    table.insert(pet.tomes, {
        id = tomeDef.id,
        name = tomeDef.name,
        category = tomeDef.category,
        element = tomeDef.element,
        desc = tomeDef.desc,
        trigger = tomeDef.trigger,
        effect = tomeDef.effect,
        quality = quality,
        level = 1,
        exp = 0,
        lingqi = 100,
        maxLingqi = 100,
    })

    -- 天书品质加成到宠物基础属性
    if qBonus > 0 then
        pet.maxHp = math.floor((pet.maxHp or 100) * (1 + qBonus))
        pet.defense = math.floor((pet.defense or 5) * (1 + qBonus))
        pet.speed = math.floor((pet.speed or 5) * (1 + qBonus))
    end

    PlayerData.Save()
    return true, "装备天书[" .. tomeDef.name .. "]成功"
end

-- ============================================================================
-- 卸下天书
-- ============================================================================
function M.UnequipTome(petIndex, tomeSlot)
    local p = PlayerData.GetPlayer()
    if not p or not p.pets then return false, "无角色数据" end

    local pet = p.pets[petIndex]
    if not pet then return false, "宠物不存在" end

    local tomes = pet.tomes or {}
    local tome = tomes[tomeSlot]
    if not tome then return false, "该槽位没有天书" end

    -- 移除品质加成
    local qBonus = M.GetTomePropBonus(tome.quality or 1)
    if qBonus > 0 then
        pet.maxHp = math.floor((pet.maxHp or 100) / (1 + qBonus))
        pet.defense = math.floor((pet.defense or 5) / (1 + qBonus))
        pet.speed = math.floor((pet.speed or 5) / (1 + qBonus))
    end

    -- 卸下天书（取下不会掉等级，只是临时失效）
    table.remove(tomes, tomeSlot)

    PlayerData.Save()
    return true, "已卸下天书[" .. tome.name .. "]"
end

-- ============================================================================
-- 天书升级（等级越高→触发概率越高、效果越强）
-- 消耗：同名1级天书 + 银元宝
-- ============================================================================
function M.UpgradeTome(petIndex, tomeSlot)
    local p = PlayerData.GetPlayer()
    if not p or not p.pets then return false, "无角色数据" end

    local pet = p.pets[petIndex]
    if not pet then return false, "宠物不存在" end

    local tome = (pet.tomes or {})[tomeSlot]
    if not tome then return false, "该槽位没有天书" end

    if tome.level >= 10 then
        return false, "天书已达最高等级（Lv.10）"
    end

    -- 消耗同名天书
    if not M.HasTomeItem(tome.id) then
        return false, "需要同名天书进行升级"
    end

    local costSilver = 10000 * tome.level
    if (p.money.silver or 0) < costSilver then
        return false, "银元宝不足，需要" .. costSilver
    end

    M.ConsumeTomeItem(tome.id)
    p.money.silver = p.money.silver - costSilver

    tome.level = tome.level + 1

    PlayerData.Save()
    return true, "天书[" .. tome.name .. "]升级成功！当前Lv." .. tome.level
end

-- ============================================================================
-- 补充灵气（直接吃同名1级天书即可补满，不用高级）
-- 正常战斗一场消耗1点灵气，技能成功触发额外扣5点灵气
-- 灵气归零=天书直接失效
-- ============================================================================
function M.RefillLingqi(petIndex, tomeSlot)
    local p = PlayerData.GetPlayer()
    if not p or not p.pets then return false, "无角色数据" end

    local pet = p.pets[petIndex]
    if not pet then return false, "宠物不存在" end

    local tome = (pet.tomes or {})[tomeSlot]
    if not tome then return false, "该槽位没有天书" end

    if (tome.lingqi or 0) >= (tome.maxLingqi or 100) then
        return false, "灵气已满，无需补充"
    end

    -- 消耗同名1级天书补满灵气
    if not M.HasTomeItem(tome.id) then
        return false, "需要同名天书补充灵气"
    end

    M.ConsumeTomeItem(tome.id)
    tome.lingqi = tome.maxLingqi or 100

    PlayerData.Save()
    return true, "天书[" .. tome.name .. "]灵气已补满"
end

-- ============================================================================
-- 战斗消耗灵气
-- ============================================================================
function M.ConsumeLingqi(tome, triggered)
    if not tome then return end
    local cost = 1
    if triggered then cost = 6 end -- 1(基础) + 5(触发额外)
    tome.lingqi = math.max(0, tome.lingqi - cost)
end

-- ============================================================================
-- 战斗中触发天书效果
-- ============================================================================
function M.CheckTrigger(petUnit, triggerType)
    if not petUnit or not petUnit.tomes then return nil end

    for _, tome in ipairs(petUnit.tomes) do
        -- 灵气归零则天书失效
        if tome.lingqi and tome.lingqi > 0 and tome.trigger == triggerType then
            local rate = M.CalcTriggerRate(tome)
            if math.random() < rate then
                return tome
            end
        end
    end

    return nil
end

-- ============================================================================
-- 战斗结束后天书获得经验
-- 每局战斗，佩戴天书全部增加经验
-- ============================================================================
function M.AddTomeExp(pet)
    if not pet or not pet.tomes then return end

    for _, tome in ipairs(pet.tomes) do
        tome.lingqi = tome.lingqi or 100
        tome.maxLingqi = tome.maxLingqi or 100
        tome.level = tome.level or 1
        tome.exp = (tome.exp or 0) + 1
        -- 经验满自动升级（经验需求=等级*2）
        local needExp = tome.level * 2
        while tome.exp >= needExp and tome.level < 10 do
            tome.exp = tome.exp - needExp
            tome.level = tome.level + 1
            needExp = tome.level * 2
        end
    end
end

-- ============================================================================
-- 天书品质随机
-- ============================================================================
function M.RollTomeQuality()
    local roll = math.random()
    if roll < 0.6 then return 1    -- 白色 60%
    elseif roll < 0.9 then return 2 -- 蓝色 30%
    else return 3                   -- 金色 10%
    end
end

-- ============================================================================
-- 创建天书道具
-- ============================================================================
function M.CreateTomeItem(tomeId, quality)
    local def = M.GetTomeDef(tomeId)
    if not def then return nil end

    quality = quality or M.RollTomeQuality()
    local qName = M.GetTomeQualityName(quality)

    return {
        id = "item_tome_" .. tomeId,
        tomeId = tomeId,
        name = qName .. "天书·" .. def.name,
        type = "tome",
        quality = quality,
        count = 1,
        desc = def.desc,
    }
end

-- ============================================================================
-- 背包天书道具检查/消耗
-- ============================================================================
function M.HasTomeItem(tomeId, count)
    count = count or 1
    local p = PlayerData.GetPlayer()
    if not p or not p.bag then return false end

    local itemId = "item_tome_" .. tomeId
    local found = 0
    for _, item in ipairs(p.bag) do
        if item and item.id == itemId then
            found = found + (item.count or 1)
            if found >= count then return true end
        end
    end
    return false
end

function M.ConsumeTomeItem(tomeId, count)
    count = count or 1
    local p = PlayerData.GetPlayer()
    if not p or not p.bag then return end

    local remain = count
    local itemId = "item_tome_" .. tomeId

    for i = #(p.bag or {}), 1, -1 do
        local item = p.bag[i]
        if item and item.id == itemId then
            local toRemove = math.min(remain, item.count or 1)
            item.count = (item.count or 1) - toRemove
            remain = remain - toRemove
            if item.count <= 0 then table.remove(p.bag, i) end
            if remain <= 0 then return end
        end
    end
end

-- ============================================================================
-- 获取宠物天书信息
-- ============================================================================
function M.GetTomeInfo(petIndex)
    local p = PlayerData.GetPlayer()
    if not p or not p.pets then return nil end

    local pet = p.pets[petIndex]
    if not pet then return nil end

    return {
        tomes = pet.tomes or {},
        maxTomos = MAX_TOMES,
    }
end

return M

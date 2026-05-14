-- ============================================================================
-- DamageCalc.lua - 伤害计算引擎
-- 物理/魔法伤害公式、暴击、五行克制、防御减免、忽视抗性、必杀/连击/闪避
-- 完整集成问道属性体系
-- ============================================================================

local ElementConfig = require "Config.ElementConfig"

local M = {}

-- ============================================================================
-- 常量
-- ============================================================================
local MIN_DAMAGE      = 1       -- 最低伤害
local DEFENSE_FACTOR  = 0.006   -- 防御减免系数
local VARIANCE_RANGE  = 0.1     -- 伤害浮动 +-10%
local CRIT_BASE_RATE  = 0.05    -- 基础暴击率
local DEFEND_REDUCE   = 0.5     -- 防御姿态减伤 50%
local DODGE_BASE_RATE = 0.02    -- 基础闪避率
local COMBO_BASE_RATE = 0.05    -- 基础连击率

-- 相性加成系数：每点相性提升对应属性%
local PHASE_ATK_BONUS     = 0.005  -- 土相性→物理攻击 0.5%/点
local PHASE_MAGIC_BONUS   = 0.005  -- 金相性→法术攻击 0.5%/点
local PHASE_HP_BONUS      = 0.008  -- 木相性→气血 0.8%/点
local PHASE_DEF_BONUS     = 0.005  -- 水相性→防御 0.5%/点
local PHASE_SPEED_BONUS   = 0.003  -- 火相性→速度 0.3%/点

-- ============================================================================
-- 核心伤害计算
-- ============================================================================

--- 计算物理伤害（问道完整属性体系）
---@param attacker table 攻击方
---@param defender table 防御方
---@param skillPower number 技能倍率 (1.0=普攻)
---@return table {damage, isCrit, isCombo, isDodged, elementBonus, rawDamage, phaseBonus}
function M.CalcPhysical(attacker, defender, skillPower)
    skillPower = skillPower or 1.0

    -- 先计算相性加成（所有相性+土相性→物理攻击）
    local allPhase = (attacker.allPhase or 0)
    local phaseEarth = (attacker.phase_earth or 0) + allPhase
    local phaseBonus = 1.0 + phaseEarth * PHASE_ATK_BONUS

    -- 基础伤害 = 攻击 * 技能倍率 * 相性加成
    local rawDmg = (attacker.attack or 0) * skillPower * phaseBonus

    -- 闪避判定
    local dodgeRate = (defender.dodgeRate or DODGE_BASE_RATE)
    local isDodged = math.random() < dodgeRate
    if isDodged then
        return {
            damage       = 0,
            isCrit       = false,
            isCombo      = false,
            isDodged     = true,
            elementBonus = 1.0,
            rawDamage    = math.floor(rawDmg),
            phaseBonus   = phaseBonus,
        }
    end

    -- 忽视防御（忽视抗性→降低防御效果）
    local ignoreDef = (attacker.ignoreResistAll or 0)
    local defValue = (defender.defense or 0) * math.max(0, 1 - ignoreDef * 0.3)
    local reduction = defValue * DEFENSE_FACTOR / (1 + defValue * DEFENSE_FACTOR)
    local dmgAfterDef = rawDmg * (1 - reduction)

    -- 五行克制（金→木→土→水→火→金）
    local elemBonus = ElementConfig.GetElementBonus(attacker.element, defender.element or 1)
    dmgAfterDef = dmgAfterDef * elemBonus

    -- 必杀判定（问道：必杀率=暴击率，伤害*1.5）
    local critRate = (attacker.critRate or 0)
    local isCrit = math.random() < critRate
    if isCrit then
        dmgAfterDef = dmgAfterDef * 1.5
    end

    -- Buff加成
    local atkBuff = M.GetBuffMultiplier(attacker, "atk_up")
    local defBuff = M.GetBuffMultiplier(defender, "def_up")
    dmgAfterDef = dmgAfterDef * atkBuff / defBuff

    -- 防御姿态
    if defender.defending then
        dmgAfterDef = dmgAfterDef * DEFEND_REDUCE
    end

    -- 伤害浮动
    local variance = 1.0 + (math.random() * 2 - 1) * VARIANCE_RANGE
    dmgAfterDef = dmgAfterDef * variance

    -- 最低伤害保底
    local finalDmg = math.max(MIN_DAMAGE, math.floor(dmgAfterDef))

    -- 连击判定
    local comboRate = (attacker.comboRate or 0)
    local isCombo = math.random() < comboRate

    return {
        damage       = finalDmg,
        isCrit       = isCrit,
        isCombo      = isCombo,
        isDodged     = false,
        elementBonus = elemBonus,
        rawDamage    = math.floor(rawDmg),
        phaseBonus   = phaseBonus,
    }
end

--- 计算魔法伤害（问道完整属性体系）
---@param attacker table 攻击方
---@param defender table 防御方
---@param skillPower number 技能倍率
---@param skillElement string|nil 技能元素 (覆盖攻击者元素)
---@return table {damage, isCrit, isCombo, isDodged, elementBonus, rawDamage, phaseBonus}
function M.CalcMagic(attacker, defender, skillPower, skillElement)
    skillPower = skillPower or 1.0

    -- 相性加成（所有相性+金相性→法术攻击）
    local allPhase = (attacker.allPhase or 0)
    local phaseGold = (attacker.phase_gold or 0) + allPhase
    local phaseBonus = 1.0 + phaseGold * PHASE_MAGIC_BONUS

    -- 基础伤害 = 魔攻 * 技能倍率 * 相性加成
    local rawDmg = (attacker.magicAtk or 0) * skillPower * phaseBonus

    -- 闪避判定
    local dodgeRate = (defender.dodgeRate or DODGE_BASE_RATE)
    local isDodged = math.random() < dodgeRate
    if isDodged then
        return {
            damage       = 0,
            isCrit       = false,
            isCombo      = false,
            isDodged     = true,
            elementBonus = 1.0,
            rawDamage    = math.floor(rawDmg),
            phaseBonus   = phaseBonus,
        }
    end

    -- 魔防减免 + 忽视抗性
    local ignoreDef = (attacker.ignoreResistAll or 0)
    local mDefValue = (defender.magicDef or 0) * math.max(0, 1 - ignoreDef * 0.3)
    local reduction = mDefValue * DEFENSE_FACTOR / (1 + mDefValue * DEFENSE_FACTOR)
    local dmgAfterDef = rawDmg * (1 - reduction)

    -- 五行克制 (技能元素优先)
    local atkElement = skillElement or attacker.element
    local elemBonus = ElementConfig.GetElementBonus(atkElement, defender.element or 1)

    -- 忽视目标抗性（五行抗性降低克制效果）
    local ignoreResistKey = "ignoreResist_" .. (atkElement and atkElement:lower() or "")
    local ignoreResist = (attacker[ignoreResistKey] or 0)
    local resistReduction = 1.0 - ignoreResist * 0.5
    dmgAfterDef = dmgAfterDef * (1 + (elemBonus - 1) * resistReduction)

    -- 必杀判定
    local critRate = (attacker.critRate or 0)
    local isCrit = math.random() < critRate
    if isCrit then
        dmgAfterDef = dmgAfterDef * 1.5
    end

    -- Buff
    local atkBuff = M.GetBuffMultiplier(attacker, "matk_up")
    local defBuff = M.GetBuffMultiplier(defender, "mdef_up")
    dmgAfterDef = dmgAfterDef * atkBuff / defBuff

    -- 防御姿态
    if defender.defending then
        dmgAfterDef = dmgAfterDef * DEFEND_REDUCE
    end

    -- 浮动
    local variance = 1.0 + (math.random() * 2 - 1) * VARIANCE_RANGE
    dmgAfterDef = dmgAfterDef * variance

    local finalDmg = math.max(MIN_DAMAGE, math.floor(dmgAfterDef))

    -- 连击判定
    local comboRate = (attacker.comboRate or 0)
    local isCombo = math.random() < comboRate

    return {
        damage       = finalDmg,
        isCrit       = isCrit,
        isCombo      = isCombo,
        isDodged     = false,
        elementBonus = elemBonus,
        rawDamage    = math.floor(rawDmg),
        phaseBonus   = phaseBonus,
    }
end

--- 计算治疗量
---@param healer table 治疗者
---@param target table 目标
---@param skillPower number 技能倍率
---@return table {heal, isCrit}
function M.CalcHeal(healer, target, skillPower)
    skillPower = skillPower or 1.0

    local rawHeal = ((healer.magicAtk or 0) * 0.5 + (healer.intelligence or 0) * 0.3) * skillPower
    local healBuff = M.GetBuffMultiplier(healer, "heal_up")
    rawHeal = rawHeal * healBuff

    -- 暴击治疗
    local critRate = healer.critRate or CRIT_BASE_RATE
    local isCrit = math.random() < critRate
    if isCrit then
        rawHeal = rawHeal * 1.3
    end

    -- 浮动
    local variance = 1.0 + (math.random() * 2 - 1) * 0.05
    rawHeal = rawHeal * variance

    local finalHeal = math.max(1, math.floor(rawHeal))
    -- 不超过目标已损失生命
    local missingHp = target.maxHp - target.hp
    finalHeal = math.min(finalHeal, missingHp)

    return {
        heal   = finalHeal,
        isCrit = isCrit,
    }
end

-- ============================================================================
-- Buff倍率获取
-- ============================================================================
function M.GetBuffMultiplier(unit, buffType)
    if not unit.buffs then return 1.0 end
    local mult = 1.0
    for _, buff in ipairs(unit.buffs) do
        if buff.type == buffType and buff.remaining > 0 then
            mult = mult + (buff.power or 0)
        end
    end
    return mult
end

--- 应用伤害（含亲密度复活检测）
---@param target table 目标单位
---@param damage number 伤害值
function M.ApplyDamage(target, damage)
    local oldHp = target.hp
    target.hp = target.hp - damage
    if target.hp <= 0 then
        target.hp = 0
        -- 宠物亲密度复活：每100亲密度1%概率，最高30%
        if target.isPet and target.intimacyReviveRate then
            if math.random() < target.intimacyReviveRate then
                local reviveHp = math.floor(target.maxHp * 0.3)
                target.hp = reviveHp
                target.alive = true
                return { revived = true, reviveHp = reviveHp }
            end
        end
        target.alive = false
    end
    return { revived = false }
end

--- 计算持续伤害（毒/燃烧）
--- 固定伤害部分 + 百分比部分
---@param target table 目标单位
---@param buffPower number 技能强度 (buff.power)
---@param casterLevel number|nil 施法者等级
---@return number 计算后的DOT伤害
function M.CalcDotDamage(target, buffPower, casterLevel)
    -- 固定部分: 50 + 施法者等级*2
    local fixedDmg = 50 + (casterLevel or 1) * 2
    -- 百分比部分: 2%最大HP
    local pctDmg = target.maxHp * 0.02
    -- 合并: buffPower作为整体倍率调节
    local total = math.floor((fixedDmg + pctDmg) * buffPower)
    return math.max(1, total)
end

--- 应用治疗
---@param target table 目标单位
---@param heal number 治疗量
function M.ApplyHeal(target, heal)
    target.hp = target.hp + heal
    if target.hp > target.maxHp then
        target.hp = target.maxHp
    end
end

return M

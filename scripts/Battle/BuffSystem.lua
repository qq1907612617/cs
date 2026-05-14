-- ============================================================================
-- BuffSystem.lua - Buff/Debuff 系统
-- 管理增益/减益效果的添加、触发、倒计时、移除
-- ============================================================================

local M = {}

-- ============================================================================
-- Buff 类型定义
-- ============================================================================
M.BuffTypes = {
    -- 增益
    atk_up   = { name = "攻击提升",   category = "buff",   color = {220, 50, 50, 255},   stackable = false },
    def_up   = { name = "防御提升",   category = "buff",   color = {50, 150, 220, 255},  stackable = false },
    matk_up  = { name = "法攻提升",   category = "buff",   color = {180, 80, 220, 255},  stackable = false },
    mdef_up  = { name = "法防提升",   category = "buff",   color = {80, 180, 220, 255},  stackable = false },
    spd_up   = { name = "速度提升",   category = "buff",   color = {220, 200, 50, 255},  stackable = false },
    heal_up  = { name = "治疗增强",   category = "buff",   color = {80, 220, 80, 255},   stackable = false },
    seal_resist = { name = "抗障碍提升", category = "buff", color = {120, 200, 255, 255}, stackable = false },
    shield   = { name = "护盾",                   category = "buff",   color = {200, 200, 100, 255}, stackable = false },
    regen    = { name = "恢复",                   category = "buff",   color = {100, 220, 100, 255}, stackable = false },

    sleep    = { name = "昏睡",                   category = "obstacle", color = {180, 120, 220, 255}, stackable = false },
    confuse  = { name = "混乱",                   category = "obstacle", color = {220, 120, 80, 255},  stackable = false },
    seal     = { name = "遗忘",                   category = "obstacle", color = {220, 200, 80, 255},  stackable = false },

    -- 减益
    poison   = { name = "中毒",                   category = "debuff", color = {100, 180, 50, 255},  stackable = false },
    burn     = { name = "燃烧",                   category = "debuff", color = {255, 100, 30, 255},  stackable = false },
    freeze   = { name = "冰冻",                   category = "obstacle", color = {100, 200, 255, 255}, stackable = false },
    stun     = { name = "眩晕",                   category = "obstacle", color = {200, 200, 50, 255},  stackable = false },
    atk_down = { name = "攻击降低",   category = "debuff", color = {150, 50, 50, 255},   stackable = false },
    def_down = { name = "防御降低",   category = "debuff", color = {50, 80, 150, 255},   stackable = false },
    magic_def_down = { name = "法防降低", category = "debuff", color = {80, 80, 180, 255}, stackable = false },
    spd_down = { name = "减速",                   category = "debuff", color = {150, 150, 50, 255},  stackable = false },
}

-- ============================================================================
-- 添加Buff
-- ============================================================================

--- 给单位添加Buff
---@param unit table 目标单位
---@param buffType string Buff类型ID
---@param duration number 持续回合数
---@param power number 效果强度 (0.3 = 30%提升/伤害比例)
---@param source string|nil 来源名称
---@param sourceLevel number|nil 施法者等级（用于DOT伤害计算）
---@return boolean 是否成功添加
function M.AddBuff(unit, buffType, duration, power, source, sourceLevel)
    if not unit or not unit.buffs then return false end

    local buffDef = M.BuffTypes[buffType]
    if not buffDef then
        print("[BuffSystem] Unknown buff type: " .. tostring(buffType))
        return false
    end

    -- 检查是否已存在同类型Buff
    for i, existing in ipairs(unit.buffs) do
        if existing.type == buffType then
            if not buffDef.stackable then
                -- 不可叠加 -> 刷新持续时间和强度
                existing.remaining = math.max(existing.remaining, duration)
                existing.power = math.max(existing.power, power)
                print("[BuffSystem] Refreshed " .. buffDef.name .. " on " .. unit.name)
                return true
            end
        end
    end

    -- 添加新Buff
    local buff = {
        type      = buffType,
        name      = buffDef.name,
        category  = buffDef.category,
        color     = buffDef.color,
        duration  = duration,
        remaining = duration,
        power     = power or 0,
        source    = source or "",
        sourceLevel = sourceLevel or 1,
    }

    table.insert(unit.buffs, buff)
    print("[BuffSystem] Added " .. buffDef.name .. " to " .. unit.name .. " (" .. duration .. " rounds)")
    return true
end

-- ============================================================================
-- 移除Buff
-- ============================================================================

--- 移除指定类型的Buff
function M.RemoveBuff(unit, buffType)
    if not unit or not unit.buffs then return end
    for i = #unit.buffs, 1, -1 do
        if unit.buffs[i].type == buffType then
            print("[BuffSystem] Removed " .. unit.buffs[i].name .. " from " .. unit.name)
            table.remove(unit.buffs, i)
        end
    end
end

--- 移除所有增益
function M.RemoveAllBuffs(unit)
    if not unit or not unit.buffs then return end
    for i = #unit.buffs, 1, -1 do
        if unit.buffs[i].category == "buff" then
            table.remove(unit.buffs, i)
        end
    end
end

--- 移除所有减益
function M.RemoveAllDebuffs(unit)
    if not unit or not unit.buffs then return end
    for i = #unit.buffs, 1, -1 do
        if unit.buffs[i].category == "debuff" or unit.buffs[i].category == "obstacle" then
            table.remove(unit.buffs, i)
        end
    end
end

-- ============================================================================
-- 回合处理
-- ============================================================================

--- 回合开始时处理DOT(持续伤害/恢复)效果
---@param unit table 目标单位
---@return table[] 效果日志列表
function M.ProcessTurnStart(unit)
    if not unit or not unit.buffs or not unit.alive then return {} end

    local logs = {}

    for _, buff in ipairs(unit.buffs) do
        if buff.remaining > 0 then
            -- DOT伤害
            if buff.type == "poison" then
                local DamageCalc = require "Battle.DamageCalc"
                local dmg = DamageCalc.CalcDotDamage(unit, buff.power, buff.sourceLevel)
                unit.hp = unit.hp - dmg
                if unit.hp <= 0 then
                    unit.hp = 0
                    unit.alive = false
                end
                table.insert(logs, {
                    type = "dot_damage",
                    target = unit.name,
                    buff = buff.name,
                    value = dmg,
                })
            elseif buff.type == "burn" then
                local DamageCalc = require "Battle.DamageCalc"
                local dmg = DamageCalc.CalcDotDamage(unit, buff.power, buff.sourceLevel)
                unit.hp = unit.hp - dmg
                if unit.hp <= 0 then
                    unit.hp = 0
                    unit.alive = false
                end
                table.insert(logs, {
                    type = "dot_damage",
                    target = unit.name,
                    buff = buff.name,
                    value = dmg,
                })
            end

            -- 混乱逻辑：标记需要混乱攻击
            if buff.type == "confuse" then
                local confuseChance = math.min(1.0, (buff.power or 0.5))
                if math.random() < confuseChance then
                    unit._confused = true
                end
            end

            -- HOT恢复
            if buff.type == "regen" then
                local heal = math.max(1, math.floor(unit.maxHp * buff.power))
                unit.hp = math.min(unit.maxHp, unit.hp + heal)
                table.insert(logs, {
                    type = "dot_heal",
                    target = unit.name,
                    buff = buff.name,
                    value = heal,
                })
            end
        end
    end

    return logs
end

--- 回合结束时减少Buff持续时间并清理过期Buff
---@param unit table 目标单位
---@return table[] 过期Buff列表
function M.ProcessTurnEnd(unit)
    if not unit or not unit.buffs then return {} end

    local expired = {}

    for i = #unit.buffs, 1, -1 do
        local buff = unit.buffs[i]
        buff.remaining = buff.remaining - 1

        if buff.remaining <= 0 then
            table.insert(expired, {
                type = "buff_expired",
                target = unit.name,
                buff = buff.name,
            })
            table.remove(unit.buffs, i)
        end
    end

    return expired
end

-- ============================================================================
-- 查询
-- ============================================================================

--- 检查单位是否有指定Buff
function M.HasBuff(unit, buffType)
    if not unit or not unit.buffs then return false end
    for _, buff in ipairs(unit.buffs) do
        if buff.type == buffType and buff.remaining > 0 then
            return true
        end
    end
    return false
end

--- 检查单位是否处于无法行动状态（眩晕/冰冻/昏睡）
--- 注意：混乱不是跳过行动，而是在指令阶段转为随机普攻
function M.IsStunned(unit)
    return M.HasBuff(unit, "stun") or M.HasBuff(unit, "freeze")
        or M.HasBuff(unit, "sleep")
end

--- 检查单位是否被遗忘/封印（只能普攻，不能使用技能）
function M.IsSealed(unit)
    return M.HasBuff(unit, "seal")
end

--- 检查单位是否处于混乱状态（随机攻击友方）
function M.IsConfused(unit)
    return M.HasBuff(unit, "confuse")
end

--- 检查单位是否处于昏睡状态（无法行动，受击醒来）
function M.IsSleeping(unit)
    return M.HasBuff(unit, "sleep")
end

--- 获取单位所有活跃Buff
function M.GetActiveBuffs(unit)
    if not unit or not unit.buffs then return {} end
    local active = {}
    for _, buff in ipairs(unit.buffs) do
        if buff.remaining > 0 then
            table.insert(active, buff)
        end
    end
    return active
end

return M

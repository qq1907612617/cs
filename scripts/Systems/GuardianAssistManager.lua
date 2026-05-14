-- GuardianAssistManager.lua - 守护助阵系统（战斗中实际参战单位）
-- 完整实现：出战条件、阵位、技能、复活/治疗/障碍辅助、经验分配
local PlayerData = require "Core.PlayerData"

local M = {}

M.ASSIST_LEVEL_REQ = 45
M.MAX_ASSIST_UNITS = 3
M.QUALITY_MULT = { WHITE = 1.0, GREEN = 1.15, BLUE = 1.35, PURPLE = 1.7, ORANGE = 2.2 }

M.SKILL_BY_GUARDIAN = {
    guardian_sword = {
        { id = "guardian_slash", name = "剑灵斩", type = "physical", power = 1.35, mpCost = 0, target = "single" },
        { id = "guardian_break", name = "破甲剑气", type = "physical", power = 1.10, mpCost = 20, target = "single", debuff = "def_down" },
    },
    guardian_spirit = {
        { id = "guardian_bolt", name = "灵童法咒", type = "magic", power = 1.35, mpCost = 15, target = "single" },
        { id = "guardian_heal", name = "灵童回春", type = "heal", power = 0.9, mpCost = 30, target = "ally_low_hp" },
    },
    guardian_turtle = {
        { id = "guardian_guard", name = "玄龟护主", type = "buff", power = 0, mpCost = 20, target = "ally", buff = "def_up" },
        { id = "guardian_crush", name = "玄甲撞击", type = "physical", power = 1.10, mpCost = 0, target = "single" },
    },
    guardian_phoenix = {
        { id = "guardian_flame", name = "凤火燎原", type = "magic", power = 1.20, mpCost = 25, target = "all" },
        { id = "guardian_revive", name = "涅槃援护", type = "revive", power = 0.3, mpCost = 80, target = "ally_dead" },
    },
    guardian_dragon = {
        { id = "guardian_dragon_strike", name = "龙魂破", type = "magic", power = 1.45, mpCost = 25, target = "single" },
        { id = "guardian_roar", name = "龙威", type = "control", power = 0.8, mpCost = 40, target = "all", debuff = "atk_down" },
    },
}

local function ensure(p)
    if not p then return end
    p.guardianData = p.guardianData or { guardians = {}, activeSlots = {}, totalSlots = 2 }
    p.guardianData.activeSlots = p.guardianData.activeSlots or {}
    p.guardianData.guardians = p.guardianData.guardians or {}
end

local function getDefName(id)
    if not id then return "守护" end
    local ok, GuardianManager = pcall(require, "Systems.GuardianManager")
    if ok and type(GuardianManager.GuardianList) == "table" then
        for _, def in ipairs(GuardianManager.GuardianList) do
            if def.id == id then return def.name end
        end
    end
    return id
end

function M.CanAssist(p)
    if not p then return false, "无角色数据" end
    if (p.level or 1) < M.ASSIST_LEVEL_REQ then return false, "需要" .. M.ASSIST_LEVEL_REQ .. "级开启守护助阵" end
    ensure(p)
    return true, ""
end

function M.SetAssistSlot(p, guardianIndex, slot)
    local can, reason = M.CanAssist(p)
    if not can then return false, reason end
    slot = tonumber(slot) or 1
    if slot < 1 or slot > math.min(p.guardianData.totalSlots or 2, M.MAX_ASSIST_UNITS) then return false, "助阵槽位不存在" end
    local g = p.guardianData.guardians[guardianIndex]
    if not g then return false, "守护不存在" end
    for s, idx in pairs(p.guardianData.activeSlots) do
        if idx == guardianIndex and s ~= slot then p.guardianData.activeSlots[s] = nil end
    end
    p.guardianData.activeSlots[slot] = guardianIndex
    g.equipped = true
    PlayerData.RecalcCombat(p); PlayerData.Save()
    return true, getDefName(g.id) .. "已上阵"
end

function M.RemoveAssistSlot(p, slot)
    if not p then return false, "无角色数据" end
    ensure(p)
    local idx = p.guardianData.activeSlots[slot]
    if not idx then return false, "该槽位未上阵守护" end
    local g = p.guardianData.guardians[idx]
    if g then g.equipped = false end
    p.guardianData.activeSlots[slot] = nil
    PlayerData.RecalcCombat(p); PlayerData.Save()
    return true, "已撤下守护"
end

function M.GetGuardianAssistUnits(p)
    local units = {}
    local can = M.CanAssist(p)
    if not can then return units end
    local active = p.guardianData.activeSlots or {}
    local guardians = p.guardianData.guardians or {}
    for slot = 1, math.min(p.guardianData.totalSlots or 2, M.MAX_ASSIST_UNITS) do
        local idx = active[slot]
        local g = idx and guardians[idx]
        if g and g.equipped then
            local lv = g.level or 1
            local qm = M.QUALITY_MULT[g.quality or "WHITE"] or 1
            local scale = (0.75 + lv * 0.015) * qm
            table.insert(units, {
                id = "guardian_unit_" .. slot .. "_" .. tostring(g.id or idx or ""),
                name = getDefName(g.id), level = lv, element = g.element or "GOLD",
                isPlayer = false, isPet = false, isGuardian = true, guardianIndex = idx, assistSlot = slot,
                maxHp = math.floor((g.maxHp or 500) * scale), hp = math.floor((g.maxHp or 500) * scale),
                maxMp = 200 + lv * 5, mp = 200 + lv * 5,
                attack = math.floor((g.attack or 30) * scale), defense = math.floor((g.defense or 15) * scale),
                magicAtk = math.floor((g.magicAtk or 15) * scale), magicDef = math.floor((g.defense or 10) * scale),
                speed = math.floor(20 + lv * 1.2), critRate = 0.03 + math.min(0.12, lv * 0.001), critDmg = 1.5,
                skills = M.SKILL_BY_GUARDIAN[g.id] or {{ id = "guardian_hit", name = "守护之击", type = "physical", power = 1.2, mpCost = 0, target = "single" }},
                buffs = {}, alive = true, defending = false,
            })
        end
    end
    return units
end

function M.AddAssistExp(p, amount)
    if not p or not amount then return end
    ensure(p)
    local ok, GuardianManager = pcall(require, "Systems.GuardianManager")
    if not ok or not GuardianManager.AddGuardianExp then return end
    for _, idx in pairs(p.guardianData.activeSlots or {}) do
        if idx then GuardianManager.AddGuardianExp(p, idx, math.floor(amount)) end
    end
    PlayerData.Save()
end

function M.GetInfo(p)
    if not p then return { guardians = {}, activeSlots = {}, totalSlots = 2, assistLevelReq = M.ASSIST_LEVEL_REQ } end
    ensure(p)
    return p.guardianData
end

return M

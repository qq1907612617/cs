-- ============================================================================
-- PhaseSystem.lua - 相性/境界阶段系统（问道一比一增强）
-- 每级1相性点，单相最高30点；提供分配/重置/突破境界/属性与障碍加成查询
-- ============================================================================

local PlayerData = require "Core.PlayerData"

local M = {}

M.PHASE_NAMES = { gold = "金相性", wood = "木相性", water = "水相性", fire = "火相性", earth = "土相性" }
M.PHASE_DESCS = {
    gold = "提升法术伤害与金系障碍技能成功率",
    wood = "提升气血上限与木系治疗/毒伤效果",
    water = "提升防御力与水系冰冻技能成功率",
    fire = "提升速度与火系昏睡技能成功率",
    earth = "提升物理伤害与土系混乱技能成功率",
}
M.PHASE_MAX = 30
M.PHASE_ORDER = { "gold", "wood", "water", "fire", "earth" }

M.REALMS = {
    { id = "lianqi", name = "炼气", levelReq = 1, daoReq = 0, copper = 0, bonus = { maxHp = 0 } },
    { id = "zhuji", name = "筑基", levelReq = 30, daoReq = 100, copper = 50000, bonus = { maxHp = 300, defense = 20 } },
    { id = "jindan", name = "金丹", levelReq = 60, daoReq = 500, copper = 200000, bonus = { attack = 50, magicAtk = 50, maxHp = 800 } },
    { id = "yuanying", name = "元婴", levelReq = 90, daoReq = 1500, copper = 800000, bonus = { attack = 120, magicAtk = 120, defense = 80, speed = 20 } },
    { id = "huashen", name = "化神", levelReq = 120, daoReq = 4000, copper = 2000000, bonus = { attack = 250, magicAtk = 250, defense = 160, maxHp = 3000, speed = 50 } },
}

local function ensure(p)
    if not p then p = PlayerData.GetPlayer() end
    if not p then return end
    p.money = p.money or {}
    p.phasePoints = p.phasePoints or 0
    p.phaseAllocated = p.phaseAllocated or {}
    for _, k in ipairs(M.PHASE_ORDER) do p.phaseAllocated[k] = p.phaseAllocated[k] or 0 end
    p.phaseRealm = p.phaseRealm or { idx = 1, breakthroughCount = 0 }
end

function M.GetTotalAllocated(p)
    ensure(p)
    local total = 0
    for _, k in ipairs(M.PHASE_ORDER) do total = total + (p.phaseAllocated[k] or 0) end
    return total
end

function M.Allocate(p, phaseKey, points)
    if not p or not phaseKey then return false, "参数错误" end
    ensure(p)
    if p.phaseAllocated[phaseKey] == nil then return false, "无效的相性类型" end
    points = math.floor(tonumber(points) or 1)
    if points <= 0 then return false, "分配点数必须大于0" end
    if (p.phasePoints or 0) < points then return false, "相性点不足" end
    if (p.phaseAllocated[phaseKey] or 0) + points > M.PHASE_MAX then return false, (M.PHASE_NAMES[phaseKey] or phaseKey) .. "已达上限30点" end
    p.phasePoints = (p.phasePoints or 0) - points
    p.phaseAllocated[phaseKey] = (p.phaseAllocated[phaseKey] or 0) + points
    PlayerData.RecalcCombat(p); PlayerData.Save()
    return true, "相性" .. (M.PHASE_NAMES[phaseKey] or phaseKey) .. "+" .. points
end

function M.Reset(p)
    if not p then return false, "无角色数据" end
    ensure(p)
    local total = 0
    for _, k in ipairs(M.PHASE_ORDER) do total = total + (p.phaseAllocated[k] or 0); p.phaseAllocated[k] = 0 end
    p.phasePoints = (p.phasePoints or 0) + total
    PlayerData.RecalcCombat(p); PlayerData.Save()
    return true, "相性重置，返还" .. total .. "点"
end

function M.GetPhaseCombatBonus(p)
    ensure(p)
    local pa = p.phaseAllocated
    return {
        magicAtk = (pa.gold or 0) * 5,
        maxHp = (pa.wood or 0) * 20,
        defense = (pa.water or 0) * 3,
        speed = (pa.fire or 0) * 2,
        attack = (pa.earth or 0) * 5,
        sealRate = { gold = (pa.gold or 0) * 0.003, water = (pa.water or 0) * 0.003, fire = (pa.fire or 0) * 0.003, earth = (pa.earth or 0) * 0.003 },
        healRate = (pa.wood or 0) * 0.004,
        poisonRate = (pa.wood or 0) * 0.003,
    }
end

function M.GetRealmBonus(p)
    ensure(p)
    local bonus = { attack = 0, magicAtk = 0, defense = 0, maxHp = 0, speed = 0 }
    local idx = (p.phaseRealm and p.phaseRealm.idx) or 1
    for i = 1, math.min(idx, #M.REALMS) do
        for k, v in pairs(M.REALMS[i].bonus or {}) do bonus[k] = (bonus[k] or 0) + v end
    end
    return bonus
end

function M.CalcBonus(p)
    return M.GetRealmBonus(p)
end

function M.CanBreakthrough(p)
    if not p then return false, "无角色数据" end
    ensure(p)
    local nextRealm = M.REALMS[(p.phaseRealm.idx or 1) + 1]
    if not nextRealm then return false, "已达最高境界" end
    if (p.level or 1) < nextRealm.levelReq then return false, "需要等级" .. nextRealm.levelReq end
    if (p.daoXing or 0) < nextRealm.daoReq then return false, "道行不足，需要" .. nextRealm.daoReq end
    if ((p.money or {}).copper or 0) < nextRealm.copper then return false, "铜钱不足，需要" .. nextRealm.copper end
    return true, ""
end

function M.Breakthrough(p)
    local can, reason = M.CanBreakthrough(p)
    if not can then return false, reason end
    ensure(p)
    local nextIdx = (p.phaseRealm.idx or 1) + 1
    local realm = M.REALMS[nextIdx]
    p.money.copper = (p.money.copper or 0) - (realm.copper or 0)
    p.phaseRealm.idx = nextIdx
    p.phaseRealm.breakthroughCount = (p.phaseRealm.breakthroughCount or 0) + 1
    PlayerData.RecalcCombat(p); PlayerData.Save()
    return true, "突破成功，当前境界：" .. realm.name
end

function M.GetInfo(p)
    if not p then return {} end
    ensure(p)
    local idx = p.phaseRealm.idx or 1
    return {
        points = p.phasePoints or 0,
        allocated = p.phaseAllocated or {},
        max = M.PHASE_MAX,
        names = M.PHASE_NAMES,
        descs = M.PHASE_DESCS,
        totalAllocated = M.GetTotalAllocated(p),
        phaseBonus = M.GetPhaseCombatBonus(p),
        realm = M.REALMS[idx],
        nextRealm = M.REALMS[idx + 1],
        realmBonus = M.GetRealmBonus(p),
    }
end

return M

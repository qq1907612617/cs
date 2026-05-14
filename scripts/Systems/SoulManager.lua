-- SoulManager.lua - 神魂系统（五行神魂培养）
local PlayerData = require "Core.PlayerData"

local M = {}

M.LEVEL_REQ = 60

M.SoulTypes = {
    { id = "soul_gold", name = "金神魂", element = "GOLD", desc = "金行本源之力，提升物理攻击", baseStat = "attack", baseValue = 20, grow = 8, costCopper = 30000, costSilver = 100 },
    { id = "soul_wood", name = "木神魂", element = "WOOD", desc = "木行本源之力，提升生命上限", baseStat = "maxHp", baseValue = 300, grow = 80, costCopper = 30000, costSilver = 100 },
    { id = "soul_water", name = "水神魂", element = "WATER", desc = "水行本源之力，提升法术攻击", baseStat = "magicAtk", baseValue = 20, grow = 8, costCopper = 30000, costSilver = 100 },
    { id = "soul_fire", name = "火神魂", element = "FIRE", desc = "火行本源之力，提升速度", baseStat = "speed", baseValue = 8, grow = 3, costCopper = 30000, costSilver = 100 },
    { id = "soul_earth", name = "土神魂", element = "EARTH", desc = "土行本源之力，提升防御", baseStat = "defense", baseValue = 15, grow = 6, costCopper = 30000, costSilver = 100 },
}

M.MaxSoulLevel = 50
M.MaxSoulStar = 10

M.SoulStarCost = {
    { star = 1, costCopper = 50000, costSilver = 200 },
    { star = 2, costCopper = 100000, costSilver = 400 },
    { star = 3, costCopper = 200000, costSilver = 800 },
    { star = 4, costCopper = 350000, costSilver = 1500 },
    { star = 5, costCopper = 600000, costSilver = 2500 },
    { star = 6, costCopper = 1000000, costSilver = 4000 },
    { star = 7, costCopper = 1800000, costSilver = 6500 },
    { star = 8, costCopper = 3000000, costSilver = 10000 },
    { star = 9, costCopper = 5000000, costSilver = 16000 },
    { star = 10, costCopper = 8000000, costSilver = 25000 },
}

function M.InitNewCharacter(p)
    if not p then return end
    p.soulData = p.soulData or {
        souls = {},
        activeSoulId = nil,
    }
    p.soulData.souls = p.soulData.souls or {}
    for _, st in ipairs(M.SoulTypes) do
        if not p.soulData.souls[st.id] then
            p.soulData.souls[st.id] = { level = 0, star = 0, exp = 0, owned = false }
        else
            local soul = p.soulData.souls[st.id]
            soul.level = soul.level or 0
            soul.star = soul.star or 0
            soul.exp = soul.exp or 0
            if soul.owned == nil then
                soul.owned = (soul.level or 0) > 0
            end
        end
    end
end

function M.GetSoulDef(soulId)
    for _, t in ipairs(M.SoulTypes) do
        if t.id == soulId then return t end
    end
    return nil
end

function M.AcquireSoul(p, soulId)
    if not p then p = PlayerData.GetPlayer() end
    if not p then return false, "无角色数据" end
    M.InitNewCharacter(p)
    if (p.level or 0) < M.LEVEL_REQ then return false, "需要" .. M.LEVEL_REQ .. "级" end
    local st = M.GetSoulDef(soulId)
    if not st then return false, "神魂不存在" end
    local soul = p.soulData.souls[soulId]
    if soul and soul.owned then return false, "已拥有该神魂" end
    p.money = p.money or {}
    if (p.money.copper or 0) < st.costCopper then return false, "铜钱不足" end
    if (p.money.silver or 0) < st.costSilver then return false, "银元宝不足" end
    p.money.copper = p.money.copper - st.costCopper
    p.money.silver = p.money.silver - st.costSilver
    p.soulData.souls[soulId] = { level = 1, star = 0, exp = 0, owned = true }
    if not p.soulData.activeSoulId then p.soulData.activeSoulId = soulId end
    PlayerData.RecalcCombat(p)
    PlayerData.Save()
    return true, "获得" .. st.name
end

function M.ComposeSoul(p, soulId)
    return M.AcquireSoul(p, soulId)
end

function M.CanLevelUpSoul(p, soulId)
    if not p then return false, "无角色数据" end
    M.InitNewCharacter(p)
    local soul = p.soulData and p.soulData.souls and p.soulData.souls[soulId]
    if not soul or not soul.owned or (soul.level or 0) <= 0 then return false, "尚未获得该神魂" end
    if soul.level >= M.MaxSoulLevel then return false, "已达最高等级" end
    if (p.level or 0) < M.LEVEL_REQ then return false, "需要" .. M.LEVEL_REQ .. "级" end
    local cost = 50000 + soul.level * 2000
    p.money = p.money or {}
    if (p.money.copper or 0) < cost then return false, "铜钱不足" end
    return true, ""
end

function M.LevelUpSoul(p, soulId)
    local can, reason = M.CanLevelUpSoul(p, soulId)
    if not can then return false, reason end
    local soul = p.soulData.souls[soulId]
    local st = M.GetSoulDef(soulId)
    local cost = 50000 + soul.level * 2000
    p.money.copper = p.money.copper - cost
    soul.level = soul.level + 1
    PlayerData.RecalcCombat(p)
    PlayerData.Save()
    return true, st.name .. "提升到" .. soul.level .. "级！"
end

function M.CanStarUpSoul(p, soulId)
    if not p then return false, "无角色数据" end
    M.InitNewCharacter(p)
    local soul = p.soulData and p.soulData.souls and p.soulData.souls[soulId]
    if not soul or not soul.owned or (soul.level or 0) <= 0 then return false, "尚未获得该神魂" end
    if (p.level or 0) < M.LEVEL_REQ then return false, "需要" .. M.LEVEL_REQ .. "级" end
    if (soul.star or 0) >= M.MaxSoulStar then return false, "已达最高星级" end
    local starCfg = nil
    for _, s in ipairs(M.SoulStarCost) do
        if s.star == soul.star + 1 then starCfg = s; break end
    end
    if not starCfg then return false, "配置错误" end
    if soul.level < 10 + (soul.star or 0) * 5 then return false, "需要神魂等级达到" .. (10 + (soul.star or 0) * 5) .. "级" end
    p.money = p.money or {}
    if (p.money.copper or 0) < starCfg.costCopper then return false, "铜钱不足" end
    if (p.money.silver or 0) < starCfg.costSilver then return false, "银元宝不足" end
    return true, ""
end

function M.StarUpSoul(p, soulId)
    local can, reason = M.CanStarUpSoul(p, soulId)
    if not can then return false, reason end
    local soul = p.soulData.souls[soulId]
    local starCfg = nil
    for _, s in ipairs(M.SoulStarCost) do
        if s.star == soul.star + 1 then starCfg = s; break end
    end
    p.money.copper = p.money.copper - starCfg.costCopper
    p.money.silver = p.money.silver - starCfg.costSilver
    soul.star = soul.star + 1
    PlayerData.RecalcCombat(p)
    PlayerData.Save()
    return true, "神魂升星成功！当前" .. soul.star .. "星"
end

function M.GetSoulBonus(p)
    local bonus = { attack = 0, defense = 0, maxHp = 0, magicAtk = 0, speed = 0 }
    if not p or not p.soulData then return bonus end
    for soulId, soul in pairs(p.soulData.souls or {}) do
        local st = nil
        for _, t in ipairs(M.SoulTypes) do
            if t.id == soulId then st = t; break end
        end
        if st and soul.owned and (soul.level or 0) > 0 then
            local starMult = 1 + (soul.star or 0) * 0.2
            local statVal = math.floor((st.baseValue + (soul.level - 1) * st.grow) * starMult)
            if st.baseStat == "attack" then bonus.attack = bonus.attack + statVal
            elseif st.baseStat == "defense" then bonus.defense = bonus.defense + statVal
            elseif st.baseStat == "maxHp" then bonus.maxHp = bonus.maxHp + statVal
            elseif st.baseStat == "magicAtk" then bonus.magicAtk = bonus.magicAtk + statVal
            elseif st.baseStat == "speed" then bonus.speed = bonus.speed + statVal
            end
        end
    end
    return bonus
end

function M.GetInfo(p)
    if not p then return {} end
    M.InitNewCharacter(p)
    return p.soulData
end

return M

-- ============================================================================
-- FashionManager.lua - 时装系统管理器
-- 时装购买/穿戴/过期/属性加成
-- ============================================================================

local GameConfig     = require "Config.GameConfig"
local PlayerData     = require "Core.PlayerData"

local M = {}

M.Fashions = {
    { id = "fash_01", name = "青衫素衣", type = "cloth",  price7Day = 150,  pricePerm = 980,  hpBonus = 1000 },
    { id = "fash_02", name = "玄武道袍", type = "cloth",  price7Day = 300,  pricePerm = 1880, hpBonus = 3000, defenseBonus = 200 },
    { id = "fash_03", name = "仙侣情缘", type = "cloth",  pricePerm = 3880, hpBonus = 5000, defenseBonus = 500, speedBonus = 50 },
    { id = "fash_04", name = "至尊龙袍", type = "cloth",  pricePerm = 8880, hpBonus = 10000, allElementBonus = 5 },
    { id = "fash_05", name = "紫金葫芦", type = "acc",    price7Day = 100,  pricePerm = 580,  mpBonus = 2000 },
    { id = "fash_06", name = "玉箫",     type = "acc",    price7Day = 100,  pricePerm = 580,  speedBonus = 30 },
}

function M.InitNewCharacter(p)
    if not p then return end
    p.fashionData = p.fashionData or {}
    p.fashionData.owned = p.fashionData.owned or {}
    p.fashionData.wearing = p.fashionData.wearing or p.fashionData.active
    p.fashionData.active = nil
end

function M.EnsureData(p)
    if not p then return end
    if not p.fashionData then M.InitNewCharacter(p) end
end

function M.GetFashionDef(id)
    for _, f in ipairs(M.Fashions) do
        if f.id == id then return f end
    end
    return nil
end

function M.BuyFashion(fashionId, isPermanent, p)
    p = p or PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    M.EnsureData(p)

    local def = M.GetFashionDef(fashionId)
    if not def then return false, "时装不存在" end

    -- 已有永久时装不重复购买；临时时装续期
    for _, o in ipairs(p.fashionData.owned or {}) do
        if o.id == fashionId and o.isPerm then return false, "已永久拥有该时装" end
    end
    local price = isPermanent and def.pricePerm or (def.price7Day or 0)
    if not price or price <= 0 then return false, "该时装不支持此购买方式" end
    if (p.money.gold or 0) < price then return false, "金元券不足" end

    p.money.gold = p.money.gold - price

    local entry = nil
    for _, o in ipairs(p.fashionData.owned or {}) do
        if o.id == fashionId and not o.isPerm then entry = o; break end
    end
    if not entry then
        entry = { id = fashionId, isPerm = isPermanent }
        table.insert(p.fashionData.owned, entry)
    end
    entry.isPerm = isPermanent
    if isPermanent then
        entry.expireAt = nil
    else
        entry.expireAt = math.max(os.time(), entry.expireAt or 0) + 7 * 24 * 3600
    end

    PlayerData.Save()
    return true, "购买成功！获得" .. def.name
end

function M.WearFashion(fashionId, p)
    p = p or PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    M.EnsureData(p)

    -- 检查是否拥有且未过期
    local owned = nil
    for _, o in ipairs(p.fashionData.owned or {}) do
        if o.id == fashionId then
            if o.isPerm or os.time() < (o.expireAt or 0) then
                owned = o
                break
            end
        end
    end
    if not owned then return false, "未拥有该时装或已过期" end

    p.fashionData.wearing = fashionId
    PlayerData.RecalcCombat(p)
    PlayerData.Save()
    local def = M.GetFashionDef(fashionId)
    return true, "已穿戴" .. (def and def.name or "")
end

function M.UnwearFashion(p)
    p = p or PlayerData.GetPlayer()
    if not p then return false end
    M.EnsureData(p)

    p.fashionData.wearing = nil
    PlayerData.RecalcCombat(p)
    PlayerData.Save()
    return true, "已卸下时装"
end

function M.CalcFashionBonus(p)
    if not p then return {} end
    M.EnsureData(p)

    local wearingId = p.fashionData.wearing
    if not wearingId then return {} end

    local owned = false
    for _, o in ipairs(p.fashionData.owned or {}) do
        if o.id == wearingId and (o.isPerm or os.time() < (o.expireAt or 0)) then owned = true; break end
    end
    if not owned then p.fashionData.wearing = nil; return {} end

    local def = M.GetFashionDef(wearingId)
    if not def then return {} end

    local bonus = {}
    if def.hpBonus then bonus.maxHp = def.hpBonus end
    if def.defenseBonus then bonus.defense = def.defenseBonus end
    if def.speedBonus then bonus.speed = def.speedBonus end
    if def.mpBonus then bonus.maxMp = def.mpBonus end
    if def.allElementBonus then bonus.allElement = def.allElementBonus end
    return bonus
end

function M.GetOwnedList(p)
    p = p or PlayerData.GetPlayer()
    if not p then return {} end
    M.EnsureData(p)
    return p.fashionData.owned or {}
end

return M

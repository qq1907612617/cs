-- ============================================================================
-- FairyWeaponManager.lua - 仙器系统（问道一比一）
-- 飞升后(130级+)在仙界仙器师处锻造/强化/升级仙器
-- 仙器分：仙剑/仙甲/仙冠/仙履/仙佩 5部位
-- 消耗仙石+仙灵之气锻造，可强化至+15
-- ============================================================================

local PlayerData = require "Core.PlayerData"
local InventoryManager = require "Systems.InventoryManager"

local M = {}

-- 仙器部位
M.SLOTS = {
    fairy_sword   = { name = "仙剑", icon = "⚔", stat = "attack",   desc = "增加物理/法术攻击" },
    fairy_armor   = { name = "仙甲", icon = "🛡", stat = "defense",  desc = "增加防御力" },
    fairy_crown   = { name = "仙冠", icon = "👑", stat = "magicAtk", desc = "增加法术攻击" },
    fairy_shoes   = { name = "仙履", icon = "👟", stat = "speed",    desc = "增加速度" },
    fairy_pendant = { name = "仙佩", icon = "💎", stat = "maxHp",    desc = "增加气血上限" },
}

-- 仙器品阶
M.GRADES = {
    { name = "凡仙器",   refineReq = 0,  baseStat = 100,   costXianShi = 0 },
    { name = "灵仙器",   refineReq = 3,  baseStat = 250,   costXianShi = 100 },
    { name = "玄仙器",   refineReq = 6,  baseStat = 500,   costXianShi = 300 },
    { name = "地仙器",   refineReq = 9,  baseStat = 1000,  costXianShi = 800 },
    { name = "天仙器",   refineReq = 12, baseStat = 2000,  costXianShi = 2000 },
    { name = "仙尊器",   refineReq = 15, baseStat = 5000,  costXianShi = 5000 },
}

-- 强化消耗（每级递增）
function M.GetRefineCost(level)
    return {
        xian_shi = 50 + level * 30,
        xian_gong = 5 + level * 2,
        silver = 10000 + level * 5000,
    }
end

-- 强化成功率（每级递减）
function M.GetRefineSuccessRate(level)
    local rates = { 1.0, 0.95, 0.90, 0.85, 0.80, 0.70, 0.60, 0.50, 0.40, 0.35, 0.30, 0.25, 0.20, 0.15, 0.10 }
    return rates[math.min(level + 1, #rates)] or 0.05
end

function M.InitNewCharacter(p)
    if not p then return end
    p.fairyWeapon = p.fairyWeapon or {}
    p.fairyData = p.fairyData or { xian_shi = 0, xian_gong = 0 }
    for slotKey in pairs(M.SLOTS) do
        if not p.fairyWeapon[slotKey] then
            p.fairyWeapon[slotKey] = {
                level = 0,          -- 强化等级(0-15)
                gradeIdx = 1,       -- 品阶索引
                active = false,     -- 是否激活
            }
        end
    end
end

function M.EnsureData(p)
    if not p then return end
    if not p.fairyWeapon then M.InitNewCharacter(p) end
    if not p.fairyData then M.InitNewCharacter(p) end
end

--- 锻造仙器（激活部位）
function M.Forge(slotKey)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    M.EnsureData(p)
    p.fairyData = p.fairyData or { xian_shi = 0, xian_gong = 0 }

    if not p.ascendData or not p.ascendData.ascended then
        return false, "需要飞升后才能锻造仙器"
    end

    local slot = M.SLOTS[slotKey]
    if not slot then return false, "仙器部位不存在" end

    local fw = p.fairyWeapon[slotKey]
    if fw.active then return false, "该部位仙器已激活" end

    if (p.fairyData.xian_shi or 0) < 50 then
        return false, "仙石不足（需要50）"
    end

    p.fairyData.xian_shi = (p.fairyData.xian_shi or 0) - 50
    fw.active = true
    fw.level = 0
    fw.gradeIdx = 1

    PlayerData.RecalcCombat(p)
    PlayerData.Save()
    return true, "锻造" .. slot.name .. "成功！"
end

--- 强化仙器（提升等级）
function M.Refine(slotKey)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    M.EnsureData(p)
    p.fairyData = p.fairyData or { xian_shi = 0, xian_gong = 0 }

    local slot = M.SLOTS[slotKey]
    if not slot then return false, "仙器部位不存在" end

    local fw = p.fairyWeapon[slotKey]
    if not fw.active then return false, slot.name .. "未激活" end
    if fw.level >= 15 then return false, "已达最高强化等级" end

    local cost = M.GetRefineCost(fw.level)
    local rate = M.GetRefineSuccessRate(fw.level)

    if (p.fairyData.xian_shi or 0) < cost.xian_shi then
        return false, "仙石不足（需要" .. cost.xian_shi .. "）"
    end
    if (p.fairyData.xian_gong or 0) < cost.xian_gong then
        return false, "仙界贡献不足（需要" .. cost.xian_gong .. "）"
    end
    if ((p.money or {}).silver or 0) < cost.silver then
        return false, "银元宝不足（需要" .. cost.silver .. "）"
    end

    p.fairyData.xian_shi = (p.fairyData.xian_shi or 0) - cost.xian_shi
    p.fairyData.xian_gong = (p.fairyData.xian_gong or 0) - cost.xian_gong
    p.money = p.money or {}
    p.money.silver = (p.money.silver or 0) - cost.silver

    if math.random() < rate then
        fw.level = fw.level + 1
        ---- 检查品阶突破
        local newGradeIdx = fw.gradeIdx or 1
        for i = #M.GRADES, 1, -1 do
            if fw.level >= M.GRADES[i].refineReq then
                newGradeIdx = i; break
            end
        end
        if newGradeIdx > (fw.gradeIdx or 1) then
            fw.gradeIdx = newGradeIdx
            PlayerData.RecalcCombat(p)
            PlayerData.Save()
            return true, "强化成功！" .. slot.name .. "+" .. fw.level .. " 品阶提升至" .. M.GRADES[newGradeIdx].name
        end
        PlayerData.RecalcCombat(p)
        PlayerData.Save()
        return true, "强化成功！" .. slot.name .. "+" .. fw.level
    else
        -- 失败降级（+10以上有概率降级）
        if fw.level >= 10 and math.random() < 0.3 then
            fw.level = fw.level - 1
            PlayerData.RecalcCombat(p)
            PlayerData.Save()
            return true, "强化失败，" .. slot.name .. "降级至+" .. fw.level, false
        end
        PlayerData.Save()
        return true, "强化失败，下次加油！", false
    end
end

--- 计算仙器总加成
function M.CalcBonus(p)
    if not p then return {} end
    M.EnsureData(p)

    local bonus = { attack = 0, defense = 0, magicAtk = 0, speed = 0, maxHp = 0 }
    for slotKey, slot in pairs(M.SLOTS) do
        local fw = p.fairyWeapon[slotKey]
        if fw and fw.active then
            local gradeBonus = M.GRADES[fw.gradeIdx or 1].baseStat or 100
            local refineMult = 1 + fw.level * 0.15
            local statGain = math.floor(gradeBonus * refineMult)
            if bonus[slot.stat] ~= nil then
                bonus[slot.stat] = bonus[slot.stat] + statGain
            end
        end
    end
    return bonus
end

--- 获取仙器信息
function M.GetInfo(p)
    if not p then p = PlayerData.GetPlayer() end
    if not p then return {} end
    M.EnsureData(p)

    local result = {}
    for slotKey, slot in pairs(M.SLOTS) do
        local fw = p.fairyWeapon[slotKey]
        result[slotKey] = {
            active = fw and fw.active or false,
            level = fw and fw.level or 0,
            gradeIdx = fw and fw.gradeIdx or 1,
            gradeName = M.GRADES[fw and fw.gradeIdx or 1].name,
            statName = slot.stat,
            statValue = 0,
            name = slot.name,
            icon = slot.icon,
        }
        if fw and fw.active then
            local bonus = M.GRADES[fw.gradeIdx or 1].baseStat * (1 + fw.level * 0.15)
            result[slotKey].statValue = math.floor(bonus)
        end
    end
    return result
end

return M

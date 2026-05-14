-- NascentManager.lua - 飞升元婴系统（飞升后130级+开启）
local PlayerData = require "Core.PlayerData"

local M = {}

M.NASCENT_LEVEL_REQ = 130
M.OPEN_COST_COPPER = 500000
M.OPEN_COST_SILVER = 3000

M.NascentGrade = {
    { id = "nascent_primitive", name = "初生元婴", levelReq = 130, minAtk = 50, maxAtk = 80, minDef = 30, maxDef = 50, minHp = 500, maxHp = 800 },
    { id = "nascent_awaken", name = "觉醒元婴", levelReq = 140, minAtk = 100, maxAtk = 150, minDef = 60, maxDef = 90, minHp = 1000, maxHp = 1500 },
    { id = "nascent_spirit", name = "化神灵婴", levelReq = 150, minAtk = 180, maxAtk = 250, minDef = 100, maxDef = 150, minHp = 2000, maxHp = 3000 },
    { id = "nascent_divine", name = "天神圣婴", levelReq = 160, minAtk = 300, maxAtk = 400, minDef = 180, maxDef = 250, minHp = 3500, maxHp = 5000 },
}

M.CULTIVATE_COST_COPPER = 50000
M.CULTIVATE_COST_SILVER = 200

function M.InitNewCharacter(p)
    if not p then return end
    p.nascentData = p.nascentData or {
        opened = false,
        grade = 0,
        cultivateLevel = 1,
        cultivateExp = 0,
        cultivateExpNext = 200,
        attackBonus = 0,
        defenseBonus = 0,
        maxHpBonus = 0,
    }
end

function M.CanOpen(p)
    if not p then return false, "无角色数据" end
    p.money = p.money or {}
    if p.nascentData and p.nascentData.opened then return false, "已开启元婴" end
    if p.level < M.NASCENT_LEVEL_REQ then return false, "需要飞升后" .. M.NASCENT_LEVEL_REQ .. "级" end
    if not (p.ascendData and p.ascendData.ascended) then return false, "需要先渡劫飞升" end
    if (p.money.copper or 0) < M.OPEN_COST_COPPER then return false, "铜钱不足" end
    if (p.money.silver or 0) < M.OPEN_COST_SILVER then return false, "银元宝不足" end
    return true, ""
end

function M.OpenNascent(p)
    local can, reason = M.CanOpen(p)
    if not can then return false, reason end
    p.money = p.money or {}
    p.nascentData = p.nascentData or {opened=false,grade=0,cultivateLevel=1,cultivateExp=0,cultivateExpNext=200,attackBonus=0,defenseBonus=0,maxHpBonus=0}
    p.money.copper = (p.money.copper or 0) - M.OPEN_COST_COPPER
    p.money.silver = (p.money.silver or 0) - M.OPEN_COST_SILVER
    p.nascentData.opened = true
    p.nascentData.grade = 1
    p.nascentData.cultivateLevel = 1
    p.nascentData.cultivateExp = 0
    p.nascentData.cultivateExpNext = 200
    M.RecalcNascentStats(p)
    PlayerData.Save()
    return true, "元婴开启成功！"
end

function M.CanCultivate(p)
    if not p then return false, "无角色数据" end
    p.money = p.money or {}
    if not p.nascentData or not p.nascentData.opened then return false, "未开启元婴" end
    if (p.money.copper or 0) < M.CULTIVATE_COST_COPPER then return false, "铜钱不足" end
    if (p.money.silver or 0) < M.CULTIVATE_COST_SILVER then return false, "银元宝不足" end
    return true, ""
end

function M.Cultivate(p)
    local can, reason = M.CanCultivate(p)
    if not can then return false, reason end
    p.money = p.money or {}
    p.money.copper = (p.money.copper or 0) - M.CULTIVATE_COST_COPPER
    p.money.silver = (p.money.silver or 0) - M.CULTIVATE_COST_SILVER
    local nd = p.nascentData
    local expGain = 50 + math.random(1, 30)
    nd.cultivateExp = nd.cultivateExp + expGain
    local leveled = false
    while nd.cultivateExp >= nd.cultivateExpNext do
        nd.cultivateExp = nd.cultivateExp - nd.cultivateExpNext
        nd.cultivateLevel = nd.cultivateLevel + 1
        nd.cultivateExpNext = math.floor(200 * (1.2 ^ nd.cultivateLevel))
        -- 每10级升品
        if nd.cultivateLevel % 10 == 0 and nd.grade < #M.NascentGrade then
            nd.grade = nd.grade + 1
        end
        leveled = true
    end
    M.RecalcNascentStats(p)
    PlayerData.Save()
    local gradeName = M.NascentGrade[nd.grade] and M.NascentGrade[nd.grade].name or "未知"
    return true, "元婴修炼+" .. expGain .. "经验 当前：" .. gradeName .. " Lv." .. nd.cultivateLevel
end

function M.RecalcNascentStats(p)
    if not p or not p.nascentData then return end
    local nd = p.nascentData
    local gradeCfg = M.NascentGrade[nd.grade]
    if not gradeCfg then
        nd.attackBonus = 0; nd.defenseBonus = 0; nd.maxHpBonus = 0; return
    end
    local progress = (nd.cultivateLevel % 10) / 10
    if progress == 0 and nd.cultivateLevel > 0 then progress = 1 end
    local atkRange = gradeCfg.maxAtk - gradeCfg.minAtk
    local defRange = gradeCfg.maxDef - gradeCfg.minDef
    local hpRange = gradeCfg.maxHp - gradeCfg.minHp
    nd.attackBonus = math.floor((gradeCfg.minAtk + atkRange * progress) * (1 + nd.cultivateLevel * 0.01))
    nd.defenseBonus = math.floor((gradeCfg.minDef + defRange * progress) * (1 + nd.cultivateLevel * 0.01))
    nd.maxHpBonus = math.floor((gradeCfg.minHp + hpRange * progress) * (1 + nd.cultivateLevel * 0.01))
end

function M.GetNascentBonus(p)
    local bonus = { attack = 0, defense = 0, maxHp = 0 }
    if not p or not p.nascentData or not p.nascentData.opened then return bonus end
    bonus.attack = p.nascentData.attackBonus or 0
    bonus.defense = p.nascentData.defenseBonus or 0
    bonus.maxHp = p.nascentData.maxHpBonus or 0
    return bonus
end

function M.GetInfo(p)
    if not p then return { opened = false } end
    M.InitNewCharacter(p)
    return p.nascentData
end

return M

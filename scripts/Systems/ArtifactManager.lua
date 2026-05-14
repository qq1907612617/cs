-- ============================================================================
-- ArtifactManager.lua - 法宝系统（问道一比一·12种+战斗触发）
-- 法金:番天印(法攻多秒1个) 力号:混元金斗(2.5倍物攻) 敏号:定海珠(免伤)
-- 体号:九龙神火罩(全队加防+抗障碍) 木:阴阳镜(反弹) 等
-- ============================================================================

local GameConfig = require "Config.GameConfig"
local PlayerData = require "Core.PlayerData"
local InventoryManager = require "Systems.InventoryManager"

local M = {}

M.Artifacts = {
    { id = "art_fantian",   name = "番天印",    level = 70, quality = "凡品", type = "magic",
      desc = "法术攻击时概率多秒1个目标", trigger = "onMagicAtk", triggerRate = 0.20,
      chargeCost = 200, upgradeCost = 1000,  magicAtkBonus = 100 },
    { id = "art_hunyuan",   name = "混元金斗",  level = 70, quality = "凡品", type = "physical",
      desc = "物理攻击时概率2.5倍伤害", trigger = "onPhysAtk", triggerRate = 0.15,
      chargeCost = 200, upgradeCost = 1000,  attackBonus = 100 },
    { id = "art_dinghai",   name = "定海珠",    level = 70, quality = "灵品", type = "defense",
      desc = "受到攻击时概率免疫1次伤害", trigger = "onHit", triggerRate = 0.15,
      chargeCost = 300, upgradeCost = 1500,  speedBonus = 50 },
    { id = "art_jiulong",   name = "九龙神火罩", level = 80, quality = "灵品", type = "defense",
      desc = "提升全队防御和抗障碍能力", trigger = "onBattleStart", triggerRate = 1.0,
      chargeCost = 300, upgradeCost = 1500,  defenseBonus = 200, allResist = 5 },
    { id = "art_yinyang",   name = "阴阳镜",    level = 80, quality = "灵品", type = "defense",
      desc = "受到攻击时概率反弹30%伤害", trigger = "onPhysHit", triggerRate = 0.20,
      chargeCost = 300, upgradeCost = 1500,  hpBonus = 3000 },
    { id = "art_jinxian",   name = "金仙镯",    level = 90, quality = "仙品", type = "magic",
      desc = "法术攻击时概率降低目标抗性", trigger = "onMagicAtk", triggerRate = 0.25,
      chargeCost = 500, upgradeCost = 2500,  magicAtkBonus = 200 },
    { id = "art_qilin",     name = "麒麟臂",    level = 90, quality = "仙品", type = "physical",
      desc = "物理攻击时概率附加额外伤害", trigger = "onPhysAtk", triggerRate = 0.25,
      chargeCost = 500, upgradeCost = 2500,  attackBonus = 200 },
    { id = "art_kunlun",    name = "昆仑镜",    level = 100, quality = "仙品", type = "support",
      desc = "行动时概率清除自身负面状态", trigger = "onTurnStart", triggerRate = 0.20,
      chargeCost = 800, upgradeCost = 4000,  speedBonus = 80 },
    { id = "art_zhuxian",   name = "诛仙剑",    level = 100, quality = "神品", type = "attack",
      desc = "对单体造成500%伤害", trigger = "onSkillUse", triggerRate = 0.10,
      chargeCost = 1000, upgradeCost = 5000, attackBonus = 500 },
    { id = "art_xiantian",  name = "先天八卦",  level = 110, quality = "神品", type = "support",
      desc = "回合结束时概率恢复气血和法力", trigger = "onTurnEnd", triggerRate = 0.25,
      chargeCost = 1200, upgradeCost = 6000, maxHpBonus = 5000, maxMpBonus = 1000 },
    { id = "art_fuxi",      name = "伏羲琴",    level = 120, quality = "神品", type = "support",
      desc = "法术伤害附加混乱效果", trigger = "onMagicAtk", triggerRate = 0.15,
      chargeCost = 1500, upgradeCost = 8000, magicAtkBonus = 300 },
    { id = "art_pangu",     name = "盘古斧",    level = 130, quality = "神品", type = "attack",
      desc = "物理攻击概率额外攻击全体", trigger = "onPhysAtk", triggerRate = 0.10,
      chargeCost = 2000, upgradeCost = 10000, attackBonus = 800, speedBonus = 30 },
}

function M.InitNewCharacter(p)
    if not p then return end
    p.artifactData = p.artifactData or {
        owned = {},
        equipped = nil,
    }
    p.artifactData.owned = p.artifactData.owned or {}
end

function M.EnsureData(p)
    if not p then return end
    if not p.artifactData then M.InitNewCharacter(p) end
end

function M.GetDef(id)
    for _, a in ipairs(M.Artifacts) do
        if a.id == id then return a end
    end
    return nil
end

function M.Acquire(artifactId)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    M.EnsureData(p)

    local def = M.GetDef(artifactId)
    if not def then return false, "法宝不存在" end

    for _, o in ipairs(p.artifactData.owned or {}) do
        if o.id == artifactId then return false, "已拥有该法宝" end
    end

    -- 角色等级检查
    if (p.level or 0) < def.level then
        return false, "需要" .. def.level .. "级才能获得该法宝"
    end

    table.insert(p.artifactData.owned, { id = artifactId, level = 1, spirit = 0, intimacy = 0 })
    PlayerData.Save()
    return true, "获得法宝：" .. def.name
end

function M.Charge(artifactId)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    M.EnsureData(p)

    local owned = nil
    for _, o in ipairs(p.artifactData.owned or {}) do
        if o.id == artifactId then owned = o; break end
    end
    if not owned then return false, "未拥有该法宝" end

    local def = M.GetDef(artifactId)
    if not def then return false, "法宝不存在" end

    if InventoryManager.CountItem then
        local count = InventoryManager.CountItem("spirit_stone") or 0
        if count < def.chargeCost then
            return false, "灵石不足，需要" .. def.chargeCost
        end
    else
        return false, "InventoryManager.CountItem 不可用"
    end
    if not InventoryManager.RemoveItemById then
        return false, "InventoryManager.RemoveItemById 不可用"
    end
    if not InventoryManager.RemoveItemById("spirit_stone", def.chargeCost) then
        return false, "灵石不足，需要" .. def.chargeCost
    end

    owned.spirit = (owned.spirit or 0) + def.chargeCost
    owned.intimacy = (owned.intimacy or 0) + math.max(1, math.floor(def.chargeCost / 10))
    local needSpirit = def.upgradeCost * owned.level

    if owned.spirit >= needSpirit then
        owned.spirit = owned.spirit - needSpirit
        owned.level = owned.level + 1
        PlayerData.RecalcCombat(p)
        PlayerData.Save()
        return true, "法宝升级成功！" .. def.name .. " Lv." .. owned.level
    end

    PlayerData.Save()
    return true, "灵气+" .. def.chargeCost .. "（" .. owned.spirit .. "/" .. needSpirit .. "）"
end

function M.Equip(artifactId)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    M.EnsureData(p)

    local owned = nil
    for _, o in ipairs(p.artifactData.owned or {}) do
        if o.id == artifactId then owned = o; break end
    end
    if not owned then return false, "未拥有该法宝" end

    p.artifactData.equipped = artifactId
    PlayerData.RecalcCombat(p)
    PlayerData.Save()
    local def = M.GetDef(artifactId)
    return true, "已装备法宝: " .. (def and def.name or "未知法宝")
end

function M.Unequip()
    local p = PlayerData.GetPlayer()
    if not p then return false end
    M.EnsureData(p)
    p.artifactData.equipped = nil
    PlayerData.RecalcCombat(p)
    PlayerData.Save()
    return true, "已卸下法宝"
end

function M.CalcBonus(p)
    if not p then return {} end
    M.EnsureData(p)
    local equippedId = p.artifactData.equipped
    if not equippedId then return {} end

    local owned = nil
    for _, o in ipairs(p.artifactData.owned or {}) do
        if o.id == equippedId then owned = o; break end
    end
    if not owned then return {} end

    local def = M.GetDef(equippedId)
    if not def then return {} end

    local levelMult = 1 + ((owned.level or 1) - 1) * 0.2 + math.floor((owned.intimacy or 0) / 1000) * 0.02
    local bonus = {}
    if def.attackBonus then bonus.attack = math.floor(def.attackBonus * levelMult) end
    if def.magicAtkBonus then bonus.magicAtk = math.floor(def.magicAtkBonus * levelMult) end
    if def.defenseBonus then bonus.defense = math.floor(def.defenseBonus * levelMult) end
    if def.speedBonus then bonus.speed = math.floor(def.speedBonus * levelMult) end
    if def.hpBonus then bonus.maxHp = (bonus.maxHp or 0) + math.floor(def.hpBonus * levelMult) end
    if def.maxHpBonus then bonus.maxHp = (bonus.maxHp or 0) + math.floor(def.maxHpBonus * levelMult) end
    if def.maxMpBonus then bonus.maxMp = math.floor(def.maxMpBonus * levelMult) end
    if def.allResist then bonus.allResist = def.allResist end
    return bonus
end

-- ============================================================================
-- 战斗中法宝触发检测
-- ============================================================================
function M.CheckBattleTrigger(unit, triggerType, context)
    if not unit or not unit.isPlayer or unit.isPet then return nil end
    local p = PlayerData.GetPlayer()
    if not p then return nil end
    M.EnsureData(p)

    local equippedId = p.artifactData.equipped
    if not equippedId then return nil end

    local def = M.GetDef(equippedId)
    if not def or def.trigger ~= triggerType then return nil end

    local owned = nil
    for _, o in ipairs(p.artifactData.owned or {}) do
        if o.id == equippedId then owned = o; break end
    end
    if not owned then return nil end

    local rate = def.triggerRate * (1 + ((owned.level or 1) - 1) * 0.1) + math.min(0.10, (owned.intimacy or 0) / 100000)
    rate = math.min(0.95, rate)
    if math.random() < rate then
        owned.intimacy = (owned.intimacy or 0) + 1
        if context then
            context.artifact = def
            context.artifactLevel = owned.level or 1
            context.artifactIntimacy = owned.intimacy or 0
            if def.id == "art_fantian" then context.extraTargets = (context.extraTargets or 0) + 1
            elseif def.id == "art_hunyuan" then context.damageMultiplier = (context.damageMultiplier or 1) * 2.5
            elseif def.id == "art_dinghai" then context.immuneDamage = true
            elseif def.id == "art_yinyang" then context.reflectRate = math.max(context.reflectRate or 0, 0.30)
            elseif def.id == "art_jiulong" then context.teamDefenseBonus = (context.teamDefenseBonus or 0) + (def.defenseBonus or 0); context.allResist = (context.allResist or 0) + (def.allResist or 0)
            elseif def.id == "art_jinxian" then context.reduceTargetResist = true
            elseif def.id == "art_qilin" then context.extraDamage = (context.extraDamage or 0) + 0.5
            elseif def.id == "art_kunlun" then context.cleanseSelf = true
            elseif def.id == "art_zhuxian" then context.damageMultiplier = (context.damageMultiplier or 1) * 5
            elseif def.id == "art_xiantian" then context.recoverHpRate = 0.10; context.recoverMpRate = 0.10
            elseif def.id == "art_fuxi" then context.addConfusion = true
            elseif def.id == "art_pangu" then context.attackAll = true end
        end
        PlayerData.Save()
        return def
    end
    return nil
end

function M.GetEquippedInfo()
    local p = PlayerData.GetPlayer()
    if not p then return nil end
    M.EnsureData(p)

    local equippedId = p.artifactData.equipped
    if not equippedId then return nil end

    local def = M.GetDef(equippedId)
    if not def then return nil end

    local owned = nil
    for _, o in ipairs(p.artifactData.owned or {}) do
        if o.id == equippedId then owned = o; break end
    end
    if not owned then return nil end

    return {
        id = def.id,
        name = def.name,
        quality = def.quality,
        level = owned.level,
        spirit = owned.spirit,
        desc = def.desc,
        triggerRate = math.min(0.95, def.triggerRate * (1 + ((owned.level or 1) - 1) * 0.1) + math.min(0.10, (owned.intimacy or 0) / 100000)),
        intimacy = owned.intimacy or 0,
    }
end

return M

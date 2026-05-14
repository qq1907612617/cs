-- ============================================================================
-- MountManager.lua - 坐骑系统：获取/培养/骑乘/技能/属性加成
-- 1:1 还原问道端游坐骑系统
-- ============================================================================
local PlayerData = require "Core.PlayerData"
local SaveSystem = require "Core.SaveSystem"
local InventoryManager = require "Systems.InventoryManager"
local M = {}

M.MOUNT_TYPES = {
    { id="lu", name="鹿", desc="仙鹿坐骑", speed=10, combat={attack=5,defense=3,maxHp=50}, cost={type="silver",amount=50000}, itemId="mount_lu", levelReq=30 },
    { id="he", name="鹤", desc="仙鹤坐骑", speed=15, combat={attack=8,defense=5,maxHp=80}, cost={type="silver",amount=100000}, itemId="mount_he", levelReq=40 },
    { id="hu", name="虎", desc="灵虎坐骑", speed=18, combat={attack=12,defense=8,maxHp=120}, cost={type="silver",amount=200000}, itemId="mount_hu", levelReq=50 },
    { id="long", name="龙", desc="神龙坐骑", speed=25, combat={attack=20,defense=15,maxHp=200}, cost={type="gold",amount=500}, itemId="mount_long", levelReq=60 },
    { id="feng", name="凤", desc="凤凰坐骑", speed=28, combat={attack=25,defense=18,maxHp=250}, cost={type="gold",amount=800}, itemId="mount_feng", levelReq=70 },
    { id="qilin", name="麒麟", desc="麒麟坐骑", speed=35, combat={attack=35,defense=25,maxHp=350}, cost={type="gold",amount=1500}, itemId="mount_qilin", levelReq=80 },
}
M.SKILLS = {
    { id="sk_piao", name="飘渺步", desc="提升骑乘移动速度", maxLevel=5, bonus=function(lv) return lv*3 end, type="speed" },
    { id="sk_hu", name="护体真气", desc="骑乘时增加防御", maxLevel=5, bonus=function(lv) return lv*5 end, type="defense" },
    { id="sk_ji", name="疾风术", desc="骑乘时增加攻击", maxLevel=5, bonus=function(lv) return lv*8 end, type="attack" },
    { id="sk_ling", name="灵兽共鸣", desc="骑乘时增加血量", maxLevel=5, bonus=function(lv) return lv*50 end, type="maxHp" },
}

function M.InitNewCharacter(p)
    if not p then return end
    p.mountData = p.mountData or {}
    local md = p.mountData
    md.ownedMounts = md.ownedMounts or {}
    md.activeMount = md.activeMount or ""
    md.totalSpeedBonus = md.totalSpeedBonus or 0
end

function M.GetMountDef(id)
    for _, mt in ipairs(M.MOUNT_TYPES) do
        if mt.id == id then return mt end
    end
    return nil
end

function M.HasMount(p, mountId)
    if not p then return false end
    M.InitNewCharacter(p)
    local md = p.mountData
    if not md.ownedMounts then return false end
    for _, m in ipairs(md.ownedMounts) do
        if m.id == mountId then return true, m end
    end
    return false, nil
end

function M.CanBuyMount(p, mountId)
    if not p then return false, "无角色数据" end
    M.InitNewCharacter(p)
    local mt = M.GetMountDef(mountId)
    if not mt then return false, "坐骑不存在" end
    if (p.level or 0) < (mt.levelReq or 0) then return false, "等级不足" end
    local has = M.HasMount(p, mountId)
    if has then return false, "已拥有该坐骑" end
    p.money = p.money or {}
    if mt.cost.type == "silver" and (p.money.silver or 0) < mt.cost.amount then return false, "银元宝不足" end
    if mt.cost.type == "gold" and (p.money.gold or 0) < mt.cost.amount then return false, "金元宝不足" end
    return true, ""
end

function M.BuyMount(p, mountId)
    local can, reason = M.CanBuyMount(p, mountId)
    if not can then return false, reason end
    M.InitNewCharacter(p)
    local mt = M.GetMountDef(mountId)
    p.money = p.money or {}
    if mt.cost.type == "silver" then p.money.silver = (p.money.silver or 0) - mt.cost.amount end
    if mt.cost.type == "gold" then p.money.gold = (p.money.gold or 0) - mt.cost.amount end
    table.insert(p.mountData.ownedMounts, { id=mountId, level=1, exp=0, skills={}, active=false })
    PlayerData.Save()
    return true, "获得坐骑[" .. mt.name .. "]"
end

function M.EquipMount(p, mountId)
    if not p then return false, "无角色数据" end
    M.InitNewCharacter(p)
    local has, mount = M.HasMount(p, mountId)
    if not has then return false, "未拥有该坐骑" end
    p.mountData.activeMount = mountId
    PlayerData.RecalcCombat(p)
    PlayerData.Save()
    return true, "乘骑坐骑成功"
end

function M.UnequipMount(p)
    if not p then return false, "无角色数据" end
    M.InitNewCharacter(p)
    p.mountData.activeMount = ""
    PlayerData.RecalcCombat(p)
    PlayerData.Save()
    return true, "收起坐骑"
end

function M.GetMountCombatBonus(p)
    local bonus = { attack=0, defense=0, maxHp=0, speed=0 }
    if not p then return bonus end
    M.InitNewCharacter(p)
    local activeId = p.mountData.activeMount
    if not activeId or activeId == "" then return bonus end
    local has, mount = M.HasMount(p, activeId)
    if not has or not mount then return bonus end
    local mt = M.GetMountDef(activeId)
    if not mt then return bonus end
    for k, v in pairs(mt.combat or {}) do
        bonus[k] = (bonus[k] or 0) + v * (mount.level or 1)
    end
    local skillBonus = M.GetSkillCombatBonus(mount)
    for k, v in pairs(skillBonus) do
        bonus[k] = (bonus[k] or 0) + v
    end
    return bonus
end

function M.GetActiveMountSpeed(p)
    if not p then return 0 end
    M.InitNewCharacter(p)
    local activeId = p.mountData.activeMount
    if not activeId or activeId == "" then return 0 end
    local mt = M.GetMountDef(activeId)
    if not mt then return 0 end
    return mt.speed or 0
end

function M.GetMountInfo(p, mountId)
    if not p then return nil end
    M.InitNewCharacter(p)
    local _, mount = M.HasMount(p, mountId)
    return mount
end

function M.GetAllMounts(p)
    if not p then return {} end
    M.InitNewCharacter(p)
    return p.mountData.ownedMounts or {}
end

function M.GetActiveMount(p)
    if not p then return nil end
    M.InitNewCharacter(p)
    local activeId = p.mountData.activeMount
    if not activeId or activeId == "" then return nil end
    local _, mount = M.HasMount(p, activeId)
    return mount
end

-- 坐骑技能
function M.GetSkillDef(skillId)
    for _, sk in ipairs(M.SKILLS) do
        if sk.id == skillId then return sk end
    end
    return nil
end

function M.GetSkillCombatBonus(mount)
    local bonus = {}
    if not mount or not mount.skills then return bonus end
    for _, sk in ipairs(mount.skills) do
        if sk and sk.id then
            local skDef = M.GetSkillDef(sk.id)
            if skDef and skDef.bonus then
                local val = skDef.bonus(sk.level or 1)
                bonus[skDef.type] = (bonus[skDef.type] or 0) + val
            end
        end
    end
    return bonus
end

function M.CanLearnSkill(p, mountId, skillId)
    if not p then return false, "无角色数据" end
    M.InitNewCharacter(p)
    local has, mount = M.HasMount(p, mountId)
    if not has then return false, "未拥有该坐骑" end
    local skDef = M.GetSkillDef(skillId)
    if not skDef then return false, "技能不存在" end
    local currentLevel = 0
    if mount.skills then
        for _, sk in ipairs(mount.skills) do
            if sk.id == skillId then currentLevel = sk.level or 0 end
        end
    end
    if currentLevel >= (skDef.maxLevel or 1) then return false, "技能已达最高等级" end
    local costSilver = (currentLevel + 1) * 5000
    p.money = p.money or {}
    if (p.money.silver or 0) < costSilver then return false, "银元宝不足" end
    return true, ""
end

function M.LearnSkill(p, mountId, skillId)
    local can, reason = M.CanLearnSkill(p, mountId, skillId)
    if not can then return false, reason end
    M.InitNewCharacter(p)
    local _, mount = M.HasMount(p, mountId)
    local skDef = M.GetSkillDef(skillId)
    local currentLevel = 0
    local found = false
    if not mount.skills then mount.skills = {} end
    for i, sk in ipairs(mount.skills) do
        if sk.id == skillId then
            currentLevel = sk.level or 0
            mount.skills[i].level = currentLevel + 1
            found = true
            break
        end
    end
    if not found then
        table.insert(mount.skills, { id=skillId, level=1 })
    end
    local costSilver = (currentLevel + 1) * 5000
    p.money = p.money or {}
    p.money.silver = (p.money.silver or 0) - costSilver
    PlayerData.RecalcCombat(p)
    PlayerData.Save()
    return true, skDef.name .. "提升至Lv." .. (currentLevel + 1)
end

function M.GetInfo(p)
    if not p then return {} end
    M.InitNewCharacter(p)
    return {
        ownedMounts = p.mountData.ownedMounts or {},
        activeMount = p.mountData.activeMount or "",
        totalSpeedBonus = p.mountData.totalSpeedBonus or 0,
        activeMountInfo = M.GetActiveMount(p),
        combatBonus = M.GetMountCombatBonus(p),
        speedBonus = M.GetActiveMountSpeed(p),
    }
end

return M

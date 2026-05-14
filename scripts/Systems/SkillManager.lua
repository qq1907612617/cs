-- ============================================================================
-- SkillManager.lua - 技能与修炼系统管理器
-- 技能升级、解锁、经脉修炼、绝学激活/升级、属性加成计算
-- ============================================================================

local PlayerData = require "Core.PlayerData"
local SkillData  = require "Battle.SkillData"
local QuestManager = require "Systems.QuestManager"

local M = {}

-- 兼容技能以字符串或 {id, level} 两种格式存档
local function _skillId(entry) return type(entry)=="table" and entry.id or entry end
local function _skillLevel(entry) return type(entry)=="table" and (entry.level or 1) or 1 end

-- ============================================================================
-- 技能查询
-- ============================================================================

--- 获取玩家当前技能列表
function M.GetSkills()
    local p = PlayerData.GetPlayer()
    if not p then return {} end
    return p.skills or {}
end

--- 获取某个技能的当前等级
function M.GetSkillLevel(skillId)
    local skills = M.GetSkills()
    for _, s in ipairs(skills) do
        if _skillId(s) == skillId then
            return _skillLevel(s)
        end
    end
    return 0
end

--- 获取玩家某个技能的完整数据\uff08含等级缩放\uff09
function M.GetPlayerSkill(skillId)
    local lv = M.GetSkillLevel(skillId)
    if lv <= 0 then return nil end
    return SkillData.GetSkill(skillId, lv)
end

--- 获取当前可解锁但未解锁的技能
function M.GetUnlockableSkills()
    local p = PlayerData.GetPlayer()
    if not p then return {} end

    local unlocks = SkillData.ElementSkillUnlocks[p.element]
    if not unlocks then return {} end

    local owned = {}
    for _, s in ipairs(p.skills) do
        owned[_skillId(s)] = true
    end

    local result = {}
    for _, u in ipairs(unlocks) do
        if p.level >= u.level and not owned[u.skillId] then
            local sd = SkillData.Skills[u.skillId]
            if sd then
                table.insert(result, {
                    skillId = u.skillId,
                    requireLevel = u.level,
                    name = sd.name,
                })
            end
        end
    end
    return result
end

--- 获取全部技能解锁进度\uff08含未解锁的\uff09
function M.GetAllSkillProgress()
    local p = PlayerData.GetPlayer()
    if not p then return {} end

    local unlocks = SkillData.ElementSkillUnlocks[p.element]
    if not unlocks then return {} end

    local ownedMap = {}
    for _, s in ipairs(p.skills) do
        ownedMap[_skillId(s)] = _skillLevel(s)
    end

    local result = {}
    for _, u in ipairs(unlocks) do
        local sd = SkillData.Skills[u.skillId]
        if sd then
            local lv = ownedMap[u.skillId] or 0
            table.insert(result, {
                skillId      = u.skillId,
                name         = sd.name,
                type         = sd.type,
                element      = sd.element,
                desc         = sd.desc,
                target       = sd.target,
                requireLevel = u.level,
                owned        = lv > 0,
                level        = lv,
                maxLevel     = sd.maxLevel or 1,
                canUnlock    = lv == 0 and p.level >= u.level,
            })
        end
    end
    return result
end

-- ============================================================================
-- 技能解锁与升级
-- ============================================================================

--- 解锁新技能
function M.UnlockSkill(skillId)
    local p = PlayerData.GetPlayer()
    if not p then return false, "未登录" end

    -- 检查是否已拥有
    for _, s in ipairs(p.skills) do
        if _skillId(s) == skillId then
            return false, "已拥有该技能"
        end
    end

    -- 检查是否属于本门派
    local unlocks = SkillData.ElementSkillUnlocks[p.element]
    if not unlocks then return false, "门派配置错误" end

    local reqLevel = nil
    for _, u in ipairs(unlocks) do
        if u.skillId == skillId then
            reqLevel = u.level
            break
        end
    end
    if not reqLevel then return false, "非本门派技能" end

    -- 检查等级
    if p.level < reqLevel then
        return false, "需要等级" .. reqLevel
    end

    -- 解锁
    table.insert(p.skills, { id = skillId, level = 1 })
    PlayerData.Save()
    QuestManager.UpdateProgress("upgrade_skill", "any", 1)
    QuestManager.UpdateProgress("upgrade_skill", skillId, 1)
    print("[SkillManager] Unlocked: " .. skillId)
    return true, "技能解锁成功"
end

--- 升级技能
function M.UpgradeSkill(skillId)
    local p = PlayerData.GetPlayer()
    if not p then return false, "未登录" end

    -- 找到技能
    local skillSlot = nil
    for _, s in ipairs(p.skills) do
        if _skillId(s) == skillId then
            skillSlot = s
            break
        end
    end
    if not skillSlot then return false, "未拥有该技能" end

    -- 检查最大等级
    local base = SkillData.Skills[skillId]
    if not base then return false, "技能不存在" end
    local maxLv = base.maxLevel or 1
    if skillSlot.level >= maxLv then
        return false, "已达最高等级"
    end

    -- 获取消耗
    local targetLv = skillSlot.level + 1
    local cost = SkillData.GetUpgradeCost(targetLv)
    if not cost then return false, "升级数据缺失" end

    -- 检查银两
    if (p.money.silver or 0) < cost.silver then
        return false, "银元宝不足，需要" .. cost.silver
    end

    -- 检查经验
    if (p.exp or 0) < cost.exp then
        return false, "经验不足，需要" .. cost.exp
    end

    -- 扣除资源
    p.money.silver = p.money.silver - cost.silver
    p.exp = p.exp - cost.exp

    -- 升级
    skillSlot.level = targetLv
    PlayerData.Save()
    QuestManager.UpdateProgress("upgrade_skill", "any", 1)
    QuestManager.UpdateProgress("upgrade_skill", skillId, 1)
    print("[SkillManager] Upgraded " .. skillId .. " to Lv." .. targetLv)
    return true, "技能升级成功"
end

--- 获取技能升级消耗信息
function M.GetSkillUpgradeInfo(skillId)
    local lv = M.GetSkillLevel(skillId)
    if lv <= 0 then return nil end

    local base = SkillData.Skills[skillId]
    if not base then return nil end
    if lv >= (base.maxLevel or 1) then
        return { maxed = true, level = lv, maxLevel = base.maxLevel }
    end

    local cost = SkillData.GetUpgradeCost(lv + 1)
    local p = PlayerData.GetPlayer()
    return {
        maxed    = false,
        level    = lv,
        maxLevel = base.maxLevel or 1,
        cost     = cost,
        canAfford = p and cost and
                    (p.money.silver or 0) >= cost.silver and
                    (p.exp or 0) >= cost.exp,
    }
end

-- ============================================================================
-- 经脉系统
-- ============================================================================

--- 获取玩家经脉数据
function M.GetMeridians()
    local p = PlayerData.GetPlayer()
    if not p then return {} end
    if not p.meridians then
        p.meridians = {}
        for _, m in ipairs(SkillData.Meridians) do
            p.meridians[m.id] = { level = 1 }
        end
    end
    return p.meridians
end

--- 获取单条经脉状态
function M.GetMeridianStatus(meridianId)
    local meridians = M.GetMeridians()
    local data = meridians[meridianId]
    local def = SkillData.GetMeridian(meridianId)
    if not data or not def then return nil end

    local lv = data.level or 1
    local maxLv = def.maxLevel
    local nextCost = nil
    local canAfford = false

    if lv < maxLv then
        nextCost = SkillData.GetMeridianUpgradeCost(lv + 1)
        if nextCost then
            local p = PlayerData.GetPlayer()
            canAfford = p and
                        (p.money.silver or 0) >= nextCost.silver and
                        (p.exp or 0) >= nextCost.exp
        end
    end

    return {
        id        = meridianId,
        name      = def.name,
        desc      = def.desc,
        level     = lv,
        maxLevel  = maxLv,
        bonus     = SkillData.CalcMeridianBonus(meridianId, lv),
        nextCost  = nextCost,
        canAfford = canAfford,
        maxed     = lv >= maxLv,
    }
end

--- 升级经脉
function M.UpgradeMeridian(meridianId)
    local p = PlayerData.GetPlayer()
    if not p then return false, "未登录" end

    local meridians = M.GetMeridians()
    local data = meridians[meridianId]
    local def = SkillData.GetMeridian(meridianId)
    if not data or not def then return false, "经脉不存在" end

    local lv = data.level or 1
    if lv >= def.maxLevel then
        return false, "经脉已满级"
    end

    local cost = SkillData.GetMeridianUpgradeCost(lv + 1)
    if not cost then return false, "升级数据缺失" end

    if (p.money.silver or 0) < cost.silver then
        return false, "银元宝不足，需要" .. cost.silver
    end
    if (p.exp or 0) < cost.exp then
        return false, "经验不足，需要" .. cost.exp
    end

    p.money.silver = p.money.silver - cost.silver
    p.exp = p.exp - cost.exp
    data.level = lv + 1

    -- 重算属性
    M.RecalcAllBonuses()
    PlayerData.Save()
    QuestManager.UpdateProgress("upgrade_meridian", "any", 1)
    QuestManager.UpdateProgress("upgrade_meridian", meridianId, 1)
    print("[SkillManager] Meridian " .. meridianId .. " upgraded to Lv." .. data.level)
    return true, "经脉突破成功"
end

-- ============================================================================
-- 绝学系统
-- ============================================================================

--- 获取玩家绝学数据
function M.GetUltimates()
    local p = PlayerData.GetPlayer()
    if not p then return {} end
    if not p.ultimates then
        p.ultimates = {}
    end
    return p.ultimates
end

--- 获取绝学状态列表
function M.GetUltimateStatusList()
    local p = PlayerData.GetPlayer()
    if not p then return {} end

    local ultis = SkillData.GetUltimateTechniques(p.element)
    local playerUltis = M.GetUltimates()
    local result = {}

    for _, u in ipairs(ultis) do
        local state = playerUltis[u.id]
        local activated = state ~= nil
        local lv = activated and (state.level or 1) or 0
        local maxed = lv >= u.maxLevel

        local canActivate = false
        local canUpgrade = false
        local activateCostInfo = nil
        local upgradeCostInfo = nil

        if not activated then
            -- 检查激活条件
            local reqLv = u.requireLevel or 1
            if p.level >= reqLv then
                canActivate = true
                activateCostInfo = u.activateCost
                if u.activateCost and u.activateCost.silver then
                    if (p.money.silver or 0) < u.activateCost.silver then
                        canActivate = false
                    end
                end
            end
        elseif not maxed then
            -- 检查升级条件
            local c = u.upgradeCostPerLevel
            if c then
                local silverNeed = (c.silver or 0) * lv
                local expNeed = (c.exp or 0) * lv
                upgradeCostInfo = { silver = silverNeed, exp = expNeed }
                canUpgrade = (p.money.silver or 0) >= silverNeed and
                             (p.exp or 0) >= expNeed
            end
        end

        table.insert(result, {
            id           = u.id,
            name         = u.name,
            desc         = u.desc,
            activated    = activated,
            level        = lv,
            maxLevel     = u.maxLevel,
            maxed        = maxed,
            requireLevel = u.requireLevel or 1,
            canActivate  = canActivate,
            canUpgrade   = canUpgrade,
            activateCost = activateCostInfo,
            upgradeCost  = upgradeCostInfo,
            bonus        = u.bonusPerLevel,
            totalBonus   = activated and M._calcUltiBonus(u, lv) or {},
        })
    end

    return result
end

--- 计算绝学总加成
function M._calcUltiBonus(ultiDef, level)
    if not ultiDef.bonusPerLevel or level < 1 then return {} end
    local bonus = {}
    for stat, perLvl in pairs(ultiDef.bonusPerLevel) do
        bonus[stat] = perLvl * level
    end
    return bonus
end

--- 激活绝学
function M.ActivateUltimate(ultiId)
    local p = PlayerData.GetPlayer()
    if not p then return false, "未登录" end

    local ultis = SkillData.GetUltimateTechniques(p.element)
    local ultiDef = nil
    for _, u in ipairs(ultis) do
        if u.id == ultiId then ultiDef = u; break end
    end
    if not ultiDef then return false, "绝学不存在" end

    local playerUltis = M.GetUltimates()
    if playerUltis[ultiId] then return false, "已激活" end

    -- 检查等级要求
    local reqLv = ultiDef.requireLevel or 1
    if p.level < reqLv then
        return false, "需要等级" .. reqLv
    end

    -- 检查消耗
    local cost = ultiDef.activateCost
    if cost and cost.silver then
        if (p.money.silver or 0) < cost.silver then
            return false, "银元宝不足，需要" .. cost.silver
        end
        p.money.silver = p.money.silver - cost.silver
    end

    playerUltis[ultiId] = { level = 1 }
    M.RecalcAllBonuses()
    PlayerData.Save()
    print("[SkillManager] Ultimate activated: " .. ultiId)
    return true, "绝学激活成功"
end

--- 升级绝学
function M.UpgradeUltimate(ultiId)
    local p = PlayerData.GetPlayer()
    if not p then return false, "未登录" end

    local ultis = SkillData.GetUltimateTechniques(p.element)
    local ultiDef = nil
    for _, u in ipairs(ultis) do
        if u.id == ultiId then ultiDef = u; break end
    end
    if not ultiDef then return false, "绝学不存在" end

    local playerUltis = M.GetUltimates()
    local state = playerUltis[ultiId]
    if not state then return false, "未激活" end

    local lv = state.level or 1
    if lv >= ultiDef.maxLevel then
        return false, "已达最高等级"
    end

    -- 计算消耗\uff08随等级递增\uff09
    local c = ultiDef.upgradeCostPerLevel
    if not c then return false, "数据缺失" end
    local silverNeed = (c.silver or 0) * lv
    local expNeed = (c.exp or 0) * lv

    if (p.money.silver or 0) < silverNeed then
        return false, "银元宝不足，需要" .. silverNeed
    end
    if (p.exp or 0) < expNeed then
        return false, "经验不足，需要" .. expNeed
    end

    p.money.silver = p.money.silver - silverNeed
    p.exp = p.exp - expNeed
    state.level = lv + 1

    M.RecalcAllBonuses()
    PlayerData.Save()
    print("[SkillManager] Ultimate " .. ultiId .. " upgraded to Lv." .. state.level)
    return true, "绝学升级成功"
end

-- ============================================================================
-- 属性加成计算
-- ============================================================================

--- 汇总所有修炼加成\uff08经脉+绝学\uff09
function M.GetTotalCultivationBonus()
    local p = PlayerData.GetPlayer()
    if not p then return {} end

    local total = {}

    local function addBonus(bonus)
        for stat, val in pairs(bonus) do
            total[stat] = (total[stat] or 0) + val
        end
    end

    -- 经脉加成
    local meridians = M.GetMeridians()
    for _, mDef in ipairs(SkillData.Meridians) do
        local data = meridians[mDef.id]
        if data then
            addBonus(SkillData.CalcMeridianBonus(mDef.id, data.level or 1))
        end
    end

    -- 绝学加成
    local ultis = SkillData.GetUltimateTechniques(p.element)
    local playerUltis = M.GetUltimates()
    for _, u in ipairs(ultis) do
        local state = playerUltis[u.id]
        if state then
            addBonus(M._calcUltiBonus(u, state.level or 1))
        end
    end

    return total
end

--- 将修炼加成应用到玩家属性
function M.RecalcAllBonuses()
    local p = PlayerData.GetPlayer()
    if not p then return end

    -- 先重算基础属性
    PlayerData.RecalcCombat(p)

    -- 获取修炼加成
    local bonus = M.GetTotalCultivationBonus()

    -- 叠加修炼加成
    if bonus.maxHp then p.maxHp = p.maxHp + bonus.maxHp end
    if bonus.maxMp then p.maxMp = p.maxMp + bonus.maxMp end
    if bonus.attack then p.attack = p.attack + bonus.attack end
    if bonus.defense then p.defense = p.defense + bonus.defense end
    if bonus.magicAtk then p.magicAtk = p.magicAtk + bonus.magicAtk end
    if bonus.magicDef then p.magicDef = p.magicDef + bonus.magicDef end
    if bonus.speed then p.speed = p.speed + bonus.speed end
    if bonus.critRate then p.critRate = p.critRate + bonus.critRate end
    if bonus.critDmg then p.critDmg = p.critDmg + bonus.critDmg end

    -- 确保 HP/MP 不超上限
    if p.hp > p.maxHp then p.hp = p.maxHp end
    if p.mp > p.maxMp then p.mp = p.maxMp end
end

-- ============================================================================
-- 初始化
-- ============================================================================

--- 新角色初始化技能、经脉、绝学

-- ============================================================================
-- 问道式技能分类/学习/遗忘/师傅传授/熟练度/帮派技能
-- ============================================================================
M.SkillCategory = { SCHOOL="school", COMMON="common", GUILD="guild", ULTIMATE="ultimate" }
M.ForgetCost = { baseSilver = 500, perLevelSilver = 150 }
M.Proficiency = { castGain = 1, teachGain = 20, levelFactor = 50 }
M.CommonSkills = {
    { id="skill_normal_atk", name="普通攻击", levelReq=1, maxLevel=1, costSilver=0, profReq=0 },
    { id="skill_defend", name="防御", levelReq=1, maxLevel=1, costSilver=0, profReq=0 },
}
M.GuildSkills = {
    qiangshen = { id="qiangshen", name="强身术", desc="提升气血", maxLevel=160, contribution=10, silver=1000 },
    shenti    = { id="shenti", name="神体术", desc="提升防御", maxLevel=160, contribution=10, silver=1000 },
    jifeng    = { id="jifeng", name="疾风步", desc="提升速度", maxLevel=160, contribution=10, silver=1000 },
    fahun     = { id="fahun", name="法魂术", desc="提升法伤", maxLevel=160, contribution=10, silver=1000 },
    wupo      = { id="wupo", name="武魄术", desc="提升物伤", maxLevel=160, contribution=10, silver=1000 },
}

local function _skillId(entry) return type(entry)=="table" and entry.id or entry end
local function _skillLevel(entry) return type(entry)=="table" and (entry.level or 1) or 1 end
local function _ensureSkillData(p)
    if not p then return end
    p.skills = p.skills or {}
    for i, s0 in ipairs(p.skills) do
        if type(s0) == "string" then p.skills[i] = { id=s0, level=1, proficiency=0, category=M.GetSkillCategory(s0) } end
    end
    p.skillProficiency = p.skillProficiency or {}
    p.skillHistory = p.skillHistory or {}
    p.guildSkills = p.guildSkills or { qiangshen=0, shenti=0, jifeng=0, fahun=0, wupo=0 }
    p.guildContribution = p.guildContribution or (p.guildInfo and p.guildInfo.contribution) or 0
end
local function _findSkillSlot(p, skillId)
    _ensureSkillData(p)
    for _, s0 in ipairs(p.skills or {}) do if _skillId(s0) == skillId then return s0 end end
    return nil
end
local function _getSchoolSkillDef(skillId)
    local ok, SkillSystem = pcall(require, "Systems.SkillSystem")
    if ok and SkillSystem and SkillSystem.SchoolSkills then
        for elem, list in pairs(SkillSystem.SchoolSkills) do
            for _, sk in ipairs(list) do if sk.id == skillId then return sk, elem end end
        end
    end
    return nil, nil
end
function M.GetSkillCategory(skillId)
    if M.GuildSkills[skillId] then return M.SkillCategory.GUILD end
    for _, sk in ipairs(M.CommonSkills) do if sk.id == skillId then return M.SkillCategory.COMMON end end
    if SkillData.Skills and SkillData.Skills[skillId] then
        local sd = SkillData.Skills[skillId]
        if sd.element then return M.SkillCategory.SCHOOL end
        return M.SkillCategory.COMMON
    end
    local schoolDef = _getSchoolSkillDef(skillId)
    if schoolDef then return M.SkillCategory.SCHOOL end
    return M.SkillCategory.COMMON
end
function M.GetSkillDef(skillId)
    if SkillData.Skills and SkillData.Skills[skillId] then return SkillData.Skills[skillId] end
    local schoolDef = _getSchoolSkillDef(skillId)
    if schoolDef then return schoolDef end
    for _, sk in ipairs(M.CommonSkills) do if sk.id == skillId then return sk end end
    return M.GuildSkills[skillId]
end
function M.GetForgetCost(skillId)
    local lv = math.max(1, M.GetSkillLevel(skillId))
    return { silver = M.ForgetCost.baseSilver + lv * M.ForgetCost.perLevelSilver }
end
function M.GetSkillProficiency(skillId)
    local p = PlayerData.GetPlayer(); if not p then return 0 end
    _ensureSkillData(p)
    local s0 = _findSkillSlot(p, skillId)
    if s0 then return s0.proficiency or p.skillProficiency[skillId] or 0 end
    return p.skillProficiency[skillId] or 0
end
function M.AddSkillProficiency(skillId, amount, source)
    local p = PlayerData.GetPlayer(); if not p then return false, "未登录" end
    _ensureSkillData(p)
    local s0 = _findSkillSlot(p, skillId); if not s0 then return false, "未拥有该技能" end
    amount = math.max(0, math.floor(amount or 0))
    s0.proficiency = (s0.proficiency or 0) + amount
    p.skillProficiency[skillId] = s0.proficiency
    table.insert(p.skillHistory, { type="proficiency", skillId=skillId, amount=amount, source=source or "cast", time=os.time and os.time() or 0 })
    PlayerData.Save()
    return true, "技能熟练度+" .. amount
end
function M.RecordSkillCast(skillId) return M.AddSkillProficiency(skillId, M.Proficiency.castGain, "cast") end
function M.CanLearnSkill(skillId)
    local p = PlayerData.GetPlayer(); if not p then return false, "未登录" end
    _ensureSkillData(p)
    if _findSkillSlot(p, skillId) then return false, "已拥有该技能" end
    local def = M.GetSkillDef(skillId); if not def then return false, "技能不存在" end
    local category = M.GetSkillCategory(skillId)
    if category == M.SkillCategory.SCHOOL then
        local _, schoolElem = _getSchoolSkillDef(skillId)
        if schoolElem and schoolElem ~= p.element then return false, "非本门派技能" end
        if def.element and def.element ~= p.element then return false, "非本门派技能" end
    end
    local reqLv = def.requireLevel or def.unlockLevel or def.levelReq or 1
    if (p.level or 1) < reqLv then return false, "需要等级" .. reqLv end
    local cost = def.costSilver or math.max(0, (def.tier or 1) * 5000)
    if (p.money.silver or 0) < cost then return false, "银元宝不足，需要" .. cost end
    return true, ""
end
function M.LearnSkill(skillId, source)
    local ok, msg = M.CanLearnSkill(skillId); if not ok then return false, msg end
    local p = PlayerData.GetPlayer(); _ensureSkillData(p)
    local def = M.GetSkillDef(skillId)
    local cost = def.costSilver or math.max(0, (def.tier or 1) * 5000)
    p.money.silver = (p.money.silver or 0) - cost
    table.insert(p.skills, { id=skillId, level=1, proficiency=0, category=M.GetSkillCategory(skillId), learnedFrom=source or "self" })
    table.insert(p.skillHistory, { type="learn", skillId=skillId, source=source or "self", time=os.time and os.time() or 0 })
    PlayerData.Save(); QuestManager.UpdateProgress("upgrade_skill", "any", 1); QuestManager.UpdateProgress("upgrade_skill", skillId, 1)
    return true, "学会" .. ((def and def.name) or skillId)
end
function M.ForgetSkill(skillId)
    local p = PlayerData.GetPlayer(); if not p then return false, "未登录" end
    _ensureSkillData(p)
    local category = M.GetSkillCategory(skillId)
    if category == M.SkillCategory.COMMON and (skillId == "skill_normal_atk" or skillId == "skill_defend") then return false, "基础技能不可遗忘" end
    for i, s0 in ipairs(p.skills) do
        if _skillId(s0) == skillId then
            local cost = M.GetForgetCost(skillId)
            if (p.money.silver or 0) < cost.silver then return false, "银元宝不足，需要" .. cost.silver end
            p.money.silver = p.money.silver - cost.silver
            table.remove(p.skills, i)
            table.insert(p.skillHistory, { type="forget", skillId=skillId, cost=cost.silver, time=os.time and os.time() or 0 })
            PlayerData.Save()
            return true, "已遗忘技能，消耗银元宝" .. cost.silver
        end
    end
    return false, "未拥有该技能"
end
function M.MasterTeachSkill(master, skillId)
    local p = PlayerData.GetPlayer(); if not p then return false, "未登录" end
    local def = M.GetSkillDef(skillId); if not def then return false, "技能不存在" end
    local masterName = type(master)=="table" and (master.name or "师傅") or tostring(master or "师傅")
    local masterLevel = type(master)=="table" and (master.level or 1) or 999
    local reqLv = def.requireLevel or def.unlockLevel or def.levelReq or 1
    if masterLevel < reqLv then return false, "师傅尚未掌握该技能" end
    local slot = _findSkillSlot(p, skillId)
    if slot then
        local gain = M.Proficiency.teachGain + math.floor((masterLevel - (p.level or 1)) / 5)
        M.AddSkillProficiency(skillId, math.max(M.Proficiency.teachGain, gain), "master:" .. masterName)
        return true, masterName .. "传授心得，" .. (def.name or skillId) .. "熟练度提升"
    end
    local ok, msg = M.LearnSkill(skillId, "master:" .. masterName)
    if ok then M.AddSkillProficiency(skillId, M.Proficiency.teachGain, "master:" .. masterName) end
    return ok, ok and (masterName .. "传授你学会" .. (def.name or skillId)) or msg
end
function M.GetGuildSkillInfo(skillId)
    local p = PlayerData.GetPlayer(); if not p then return nil end
    _ensureSkillData(p)
    local def = M.GuildSkills[skillId]; if not def then return nil end
    local lv = p.guildSkills[skillId] or 0
    local cost = { contribution=(lv+1)*(def.contribution or 10), silver=(lv+1)*(def.silver or 1000) }
    return { id=skillId, name=def.name, desc=def.desc, level=lv, maxLevel=def.maxLevel, cost=cost, canUpgrade=lv<def.maxLevel and (p.guildContribution or 0)>=cost.contribution and (p.money.silver or 0)>=cost.silver }
end
function M.UpgradeGuildSkill(skillId)
    local p = PlayerData.GetPlayer(); if not p then return false, "未登录" end
    _ensureSkillData(p); local info = M.GetGuildSkillInfo(skillId); if not info then return false, "帮派技能不存在" end
    if info.level >= info.maxLevel then return false, "已达最高等级" end
    if (p.guildContribution or 0) < info.cost.contribution then return false, "帮贡不足" end
    if (p.money.silver or 0) < info.cost.silver then return false, "银元宝不足" end
    p.guildContribution = p.guildContribution - info.cost.contribution
    if p.guildInfo then p.guildInfo.contribution = math.max(0, (p.guildInfo.contribution or 0) - info.cost.contribution) end
    p.money.silver = p.money.silver - info.cost.silver
    p.guildSkills[skillId] = info.level + 1
    PlayerData.RecalcCombat(p); PlayerData.Save()
    return true, info.name .. "提升至" .. (info.level + 1) .. "级"
end
function M.GetSkillListsByCategory()
    local p = PlayerData.GetPlayer(); if not p then return {} end
    _ensureSkillData(p)
    local result = { school={}, common={}, guild={} }
    for _, s0 in ipairs(p.skills or {}) do
        local id = _skillId(s0); local cat = M.GetSkillCategory(id); local def = M.GetSkillDef(id) or {}
        table.insert(result[cat] or result.common, { id=id, name=def.name or id, level=_skillLevel(s0), proficiency=s0.proficiency or 0, category=cat })
    end
    for id,_ in pairs(M.GuildSkills) do table.insert(result.guild, M.GetGuildSkillInfo(id)) end
    return result
end

function M.InitNewCharacter()
    local p = PlayerData.GetPlayer()
    if not p then return end

    p.skills = p.skills or {}
    local owned = {}
    for _, s in ipairs(p.skills) do owned[_skillId(s)] = true end
    local startSkills = SkillData.ElementStartSkills[p.element]
    if startSkills then
        for _, sid in ipairs(startSkills) do
            if not owned[sid] then table.insert(p.skills, { id = sid, level = 1, proficiency = 0, category = M.GetSkillCategory(sid) }) end
        end
    end
    _ensureSkillData(p)

    -- 初始化经脉\uff08全部1级\uff09
    p.meridians = p.meridians or {}
    for _, m in ipairs(SkillData.Meridians) do
        p.meridians[m.id] = p.meridians[m.id] or { level = 1 }
    end

    -- 初始化绝学\uff08全部未激活\uff09
    p.ultimates = p.ultimates or {}

    -- 算一次加成
    M.RecalcAllBonuses()

    print("[SkillManager] InitNewCharacter complete: " .. #p.skills .. " skills")
end

--- 打印技能摘要
function M.GetSkillSummary()
    local p = PlayerData.GetPlayer()
    if not p then return "未登录" end

    local lines = {}
    table.insert(lines, "== 技能 ==")
    for _, s in ipairs(p.skills or {}) do
        local sid = _skillId(s)
        local base = SkillData.Skills[sid] or M.GetSkillDef(sid)
        local name = base and base.name or sid
        table.insert(lines, "  " .. name .. " Lv." .. _skillLevel(s) .. " 熟练" .. (s.proficiency or 0))
    end

    table.insert(lines, "== 经脉 ==")
    local meridians = M.GetMeridians()
    for _, mDef in ipairs(SkillData.Meridians) do
        local data = meridians[mDef.id]
        table.insert(lines, "  " .. mDef.name .. " Lv." .. (data and data.level or 0))
    end

    table.insert(lines, "== 绝学 ==")
    local playerUltis = M.GetUltimates()
    local ultis = SkillData.GetUltimateTechniques(p.element)
    for _, u in ipairs(ultis) do
        local state = playerUltis[u.id]
        if state then
            table.insert(lines, "  " .. u.name .. " Lv." .. (state.level or 1))
        else
            table.insert(lines, "  " .. u.name .. " (未激活)")
        end
    end

    return table.concat(lines, "\n")
end

return M

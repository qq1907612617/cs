-- ============================================================================
-- SkillSystem.lua - 5大门派师门技能系统（问道一比一）
-- 金(遗忘+高法伤) 木(毒+治疗+拉心) 水(冰冻+加防) 火(昏睡+加速) 土(混乱+高物攻)
-- 4阶技能：10/25/40/60级解锁
-- ============================================================================

local PlayerData = require "Core.PlayerData"

local M = {}

-- ============================================================================
-- 5大门派4阶技能树
-- ============================================================================
M.SchoolSkills = {
    -- 金行门：遗忘(封技) + 高法伤
    GOLD = {
        {
            tier = 1, levelReq = 10, category = "damage",
            id = "skill_gold_1", name = "金光乍现", type = "magic", power = 1.3, mpCost = 10, target = "single",
            desc = "金系基础法术攻击",
        },
        {
            tier = 1, levelReq = 10, category = "seal",
            id = "skill_gold_seal_1", name = "遗忘之咒", type = "seal", power = 0.6, mpCost = 15, target = "single",
            desc = "概率遗忘敌人（封印技能），成功率受道行影响",
        },
        {
            tier = 2, levelReq = 25, category = "damage",
            id = "skill_gold_2", name = "金虹贯日", type = "magic", power = 1.5, mpCost = 18, target = "all_enemy",
            desc = "金系群体法术攻击",
        },
        {
            tier = 3, levelReq = 40, category = "seal",
            id = "skill_gold_seal_2", name = "高级遗忘", type = "seal", power = 0.8, mpCost = 25, target = "single",
            desc = "高概率遗忘敌人",
        },
        {
            tier = 3, levelReq = 40, category = "damage",
            id = "skill_gold_3", name = "万道金光", type = "magic", power = 1.8, mpCost = 22, target = "single",
            desc = "金系高阶单体法术",
        },
        {
            tier = 4, levelReq = 60, category = "ultimate",
            id = "skill_gold_ult", name = "天罡金诀", type = "magic", power = 2.5, mpCost = 35, target = "all_enemy",
            desc = "金系终极群体法术，高伤害",
        },
    },
    -- 木行门：中毒 + 治疗 + 拉心(加血上限)
    WOOD = {
        {
            tier = 1, levelReq = 10, category = "heal",
            id = "skill_wood_1", name = "草木逢春", type = "heal", power = 1.2, mpCost = 12, target = "single_ally",
            desc = "恢复友方单体气血",
        },
        {
            tier = 1, levelReq = 10, category = "poison",
            id = "skill_wood_poison_1", name = "万毒攻心", type = "magic", power = 0.7, mpCost = 10, target = "single",
            effect = { type = "poison", duration = 3, power = 0.08 },
            desc = "攻击并附带中毒效果",
        },
        {
            tier = 2, levelReq = 25, category = "heal",
            id = "skill_wood_2", name = "春暖花开", type = "heal", power = 1.5, mpCost = 18, target = "all_ally",
            desc = "恢复友方全体气血",
        },
        {
            tier = 2, levelReq = 25, category = "poison",
            id = "skill_wood_poison_2", name = "剧毒之雾", type = "magic", power = 0.8, mpCost = 15, target = "all_enemy",
            effect = { type = "poison", duration = 3, power = 0.06 },
            desc = "群体攻击并中毒",
        },
        {
            tier = 3, levelReq = 40, category = "heart",
            id = "skill_wood_heart", name = "凝心术", type = "heal", power = 2.0, mpCost = 25, target = "single_ally",
            desc = "大量恢复气血并提升气血上限（拉心）",
        },
        {
            tier = 4, levelReq = 60, category = "ultimate",
            id = "skill_wood_ult", name = "万木回春", type = "heal", power = 2.5, mpCost = 35, target = "all_ally",
            desc = "木系终极群体回血，大量恢复全队气血",
        },
    },
    -- 水行门：冰冻(强控) + 加防
    WATER = {
        {
            tier = 1, levelReq = 10, category = "freeze",
            id = "skill_water_1", name = "冰晶术", type = "magic", power = 1.1, mpCost = 10, target = "single",
            desc = "水系基础法术攻击",
        },
        {
            tier = 1, levelReq = 10, category = "seal",
            id = "skill_water_freeze_1", name = "冰冻术", type = "seal", power = 0.5, mpCost = 15, target = "single",
            desc = "概率冰冻敌人（无法行动），成功率受道行影响",
        },
        {
            tier = 2, levelReq = 25, category = "buff",
            id = "skill_water_def", name = "寒冰护甲", type = "buff", power = 0, mpCost = 12, target = "single_ally",
            effect = { type = "def_up", duration = 4, power = 0.3 },
            desc = "提升友方单体防御30%",
        },
        {
            tier = 2, levelReq = 25, category = "damage",
            id = "skill_water_2", name = "冰封万里", type = "magic", power = 1.3, mpCost = 16, target = "all_enemy",
            desc = "水系群体法术攻击",
        },
        {
            tier = 3, levelReq = 40, category = "seal",
            id = "skill_water_freeze_2", name = "高级冰冻", type = "seal", power = 0.7, mpCost = 22, target = "single",
            desc = "高概率冰冻敌人",
        },
        {
            tier = 4, levelReq = 60, category = "ultimate",
            id = "skill_water_ult", name = "玄冰真诀", type = "magic", power = 2.3, mpCost = 35, target = "all_enemy",
            effect = { type = "seal", duration = 1, power = 0.4 },
            desc = "水系终极群体法术，概率附加冰冻",
        },
    },
    -- 火行门：昏睡 + 加速
    FIRE = {
        {
            tier = 1, levelReq = 10, category = "sleep",
            id = "skill_fire_1", name = "星火燎原", type = "magic", power = 1.2, mpCost = 10, target = "single",
            desc = "火系基础法术攻击",
        },
        {
            tier = 1, levelReq = 10, category = "seal",
            id = "skill_fire_sleep_1", name = "昏睡咒", type = "seal", power = 0.5, mpCost = 15, target = "single",
            desc = "概率昏睡敌人，成功率受道行影响",
        },
        {
            tier = 2, levelReq = 25, category = "buff",
            id = "skill_fire_spd", name = "风驰电掣", type = "buff", power = 0, mpCost = 12, target = "single_ally",
            effect = { type = "spd_up", duration = 4, power = 0.35 },
            desc = "提升友方单体速度35%",
        },
        {
            tier = 2, levelReq = 25, category = "damage",
            id = "skill_fire_2", name = "烈焰焚天", type = "magic", power = 1.4, mpCost = 16, target = "all_enemy",
            desc = "火系群体法术攻击",
        },
        {
            tier = 3, levelReq = 40, category = "seal",
            id = "skill_fire_sleep_2", name = "高级昏睡", type = "seal", power = 0.7, mpCost = 22, target = "single",
            desc = "高概率昏睡敌人",
        },
        {
            tier = 4, levelReq = 60, category = "ultimate",
            id = "skill_fire_ult", name = "九阳真火", type = "magic", power = 2.4, mpCost = 35, target = "all_enemy",
            desc = "火系终极群体法术，超高伤害",
        },
    },
    -- 土行门：混乱(普攻队友) + 高物攻
    EARTH = {
        {
            tier = 1, levelReq = 10, category = "confuse",
            id = "skill_earth_1", name = "地裂术", type = "magic", power = 1.1, mpCost = 10, target = "single",
            desc = "土系基础法术攻击",
        },
        {
            tier = 1, levelReq = 10, category = "seal",
            id = "skill_earth_confuse_1", name = "混乱咒", type = "seal", power = 0.5, mpCost = 15, target = "single",
            desc = "概率混乱敌人（攻击队友），成功率受道行影响",
        },
        {
            tier = 2, levelReq = 25, category = "buff",
            id = "skill_earth_atk", name = "惊天动地", type = "buff", power = 0, mpCost = 12, target = "single_ally",
            effect = { type = "atk_up", duration = 4, power = 0.35 },
            desc = "提升友方单体物理攻击35%",
        },
        {
            tier = 2, levelReq = 25, category = "damage",
            id = "skill_earth_2", name = "地动山摇", type = "magic", power = 1.3, mpCost = 16, target = "all_enemy",
            desc = "土系群体法术攻击",
        },
        {
            tier = 3, levelReq = 40, category = "seal",
            id = "skill_earth_confuse_2", name = "高级混乱", type = "seal", power = 0.7, mpCost = 22, target = "single",
            desc = "高概率混乱敌人",
        },
        {
            tier = 4, levelReq = 60, category = "ultimate",
            id = "skill_earth_ult", name = "天崩地裂", type = "magic", power = 2.2, mpCost = 35, target = "all_enemy",
            effect = { type = "seal", duration = 1, power = 0.35 },
            desc = "土系终极群体法术，概率附加混乱",
        },
    },
}

function M.GetSchoolSkills(element)
    return M.SchoolSkills[element] or {}
end

function M.GetAvailableSkills(p, element)
    if not p or not element then return {} end
    local all = M.SchoolSkills[element] or {}
    local result = {}
    for _, sk in ipairs(all) do
        if p.level >= sk.levelReq then
            -- 检查是否已学会（存储在p.skills中）
            local learned = false
            for _, ls in ipairs(p.skills or {}) do
                local sid = type(ls) == "table" and ls.id or ls
                if sid == sk.id then learned = true; break end
            end
            if not learned then
                table.insert(result, sk)
            end
        end
    end
    return result
end

function M.GetLearnedSkills(p, element)
    if not p then return {} end
    local result = {}
    for _, entry in ipairs(p.skills or {}) do
        local sid = type(entry) == "table" and entry.id or entry
        for _, school in pairs(M.SchoolSkills) do
            for _, sk in ipairs(school) do
                if sk.id == sid then
                    table.insert(result, sk)
                end
            end
        end
    end
    return result
end

function M.LearnSkill(p, skillId)
    if not p then return false, "无角色数据" end
    local skill = nil
    for _, school in pairs(M.SchoolSkills) do
        for _, sk in ipairs(school) do
            if sk.id == skillId then skill = sk; break end
        end
        if skill then break end
    end
    if not skill then return false, "技能不存在" end

    if p.level < skill.levelReq then
        return false, "需要等级" .. skill.levelReq
    end

    for _, ls in ipairs(p.skills or {}) do
        local existId = type(ls) == "table" and ls.id or ls
        if existId == skillId then return false, "已学会该技能" end
    end

    local learnCost = skill.tier * 5000
    if (p.money.silver or 0) < learnCost then
        return false, "银元宝不足，需要" .. learnCost
    end

    p.money.silver = p.money.silver - learnCost
    -- 使用标准 table 格式（兼容 SkillManager 的 string/table 双重格式）
    table.insert(p.skills, { id = skillId, level = 1, proficiency = 0 })

    PlayerData.Save()
    return true, "学会" .. skill.name
end

-- ============================================================================
-- 战斗技能构建（将技能id转为战斗可用的skill对象）
-- ============================================================================
function M.BuildBattleSkills(p, element)
    if not p then return {} end
    local skills = {}
    -- 普攻
    table.insert(skills, {
        id = "skill_normal_atk", name = "普攻", type = "physical",
        power = 1.0, mpCost = 0, target = "single",
        desc = "普通物理攻击",
    })
    -- 防御
    table.insert(skills, {
        id = "skill_defend", name = "防御", type = "defend",
        power = 0, mpCost = 0, target = "self",
        desc = "防御姿态，减伤50%",
    })
    -- 已学会的师门技能（兼容字符串和{id,level}两种格式）
    -- 同时在 SchoolSkills（SkillSystem）和 SkillData（Battle）两张表中查找
    local SkillData = require "Battle.SkillData"
    for _, entry in ipairs(p.skills or {}) do
        local sid = type(entry) == "table" and entry.id or entry
        local slv = type(entry) == "table" and (entry.level or 1) or 1
        -- 跳过普攻和防御（已在上面添加）
        if sid == "skill_normal_atk" or sid == "skill_defend" then
            -- skip
        else
            local found = false
            -- 1) 先查 SchoolSkills
            for _, school in pairs(M.SchoolSkills) do
                for _, sk in ipairs(school) do
                    if sk.id == sid then
                        local bs = {}
                        for k, v in pairs(sk) do bs[k] = v end
                        bs.level = slv
                        bs.currentCooldown = 0
                        table.insert(skills, bs)
                        found = true
                        break
                    end
                end
                if found then break end
            end
            -- 2) 未找到则查 SkillData
            if not found then
                local sdSkill = SkillData.GetSkill(sid, slv)
                if sdSkill then
                    sdSkill.currentCooldown = 0
                    table.insert(skills, sdSkill)
                end
            end
        end
    end
    return skills
end

-- ============================================================================
-- 师门任务：每天20轮
-- ============================================================================
local SHIJI_TASKS_PER_DAY = 20

function M.GetShijiTaskCount(p)
    if not p then return 0 end
    return p.shijiCount or 0
end

function M.DoShijiTask(p)
    if not p then return false, "无角色数据" end
    p.shijiCount = p.shijiCount or 0
    if p.shijiCount >= SHIJI_TASKS_PER_DAY then
        return false, "今日师门任务已完成（20/20）"
    end

    p.shijiCount = p.shijiCount + 1
    local expBase = 50 + p.level * 15
    local daoBase = 2 + math.floor(p.level / 10)
    local silverBase = 100 + p.level * 20

    PlayerData.AddExp(p, expBase)
    local ds = require "Systems.DaoxingSystem"
    ds.AddDaoXing(p, daoBase)
    p.money.silver = (p.money.silver or 0) + silverBase

    PlayerData.Save()
    return true, string.format("师门任务完成！经验+%d 道行+%d 银元宝+%d (%d/20)", expBase, daoBase, silverBase, p.shijiCount)
end

function M.ResetDailyShiji(p)
    if not p then return end
    p.shijiCount = 0
end


-- ============================================================================
-- 技能释放逻辑：冷却/消耗/目标选择/Buff应用
-- 供离线模拟、非 BattleManager 场景、服务器校验使用。
-- ============================================================================
local function ensureBuffs(unit) if unit and not unit.buffs then unit.buffs = {} end end
local function isAlive(u) return u and u.alive ~= false and (u.hp or 1) > 0 end
function M.FindSkill(skillId)
    for _, school in pairs(M.SchoolSkills) do
        for _, sk in ipairs(school) do if sk.id == skillId then return sk end end
    end
    local ok, SkillData = pcall(require, "Battle.SkillData")
    if ok and SkillData and SkillData.GetSkill then return SkillData.GetSkill(skillId, 1) end
    return nil
end
function M.GetSkillById(skillId) return M.FindSkill(skillId) end
function M.GetSkillCooldown(skill) return skill and (skill.cooldown or (skill.category=="ultimate" and 4 or skill.type=="seal" and 2 or 1)) or 0 end
function M.GetCooldownTable(caster) caster.skillCooldowns = caster.skillCooldowns or {}; return caster.skillCooldowns end
function M.TickCooldowns(caster)
    if not caster or not caster.skillCooldowns then return end
    for k,v in pairs(caster.skillCooldowns) do caster.skillCooldowns[k] = math.max(0, (v or 0)-1) end
end
function M.CanCast(caster, skill)
    if not caster then return false, "无施法者" end
    if not skill then return false, "技能不存在" end
    if not isAlive(caster) then return false, "施法者无法行动" end
    if (caster.level or 1) < (skill.levelReq or 1) then return false, "等级不足" end
    if (caster.mp or 0) < (skill.mpCost or 0) then return false, "法力不足" end
    local cds = M.GetCooldownTable(caster)
    if (cds[skill.id] or skill.currentCooldown or 0) > 0 then return false, "技能冷却中" end
    return true, ""
end
local function pickTargets(caster, allies, enemies, target, skill)
    local r = {}
    allies = allies or {caster}; enemies = enemies or {}
    if skill.target == "self" then return {caster} end
    if skill.target == "all_ally" then for _,u in ipairs(allies) do if isAlive(u) then table.insert(r,u) end end; return r end
    if skill.target == "all_enemy" then for _,u in ipairs(enemies) do if isAlive(u) then table.insert(r,u) end end; return r end
    if skill.target == "single_ally" then if isAlive(target) then return {target} end; for _,u in ipairs(allies) do if isAlive(u) then return {u} end end; return r end
    if isAlive(target) then return {target} end
    for _,u in ipairs(enemies) do if isAlive(u) then return {u} end end
    return r
end
local function calcDamage(caster, target, skill)
    if skill.type == "physical" then return math.max(1, math.floor(((caster.attack or 1) * (skill.power or 1)) - (target.defense or 0) * 0.45)) end
    return math.max(1, math.floor(((caster.magicAtk or caster.attack or 1) * (skill.power or 1)) - (target.magicDef or target.defense or 0) * 0.35))
end
local function applyEffect(caster, target, skill, logs)
    if not skill.effect or not target then return end
    ensureBuffs(target)
    local BuffSystem = require "Battle.BuffSystem"
    local chance = skill.effect.chance or (skill.type == "seal" and (skill.power or 0.5) or 0.75)
    local daoFactor = 1 + ((caster.daoXing or 0) - (target.daoXing or 0)) / 2000
    chance = math.max(0.05, math.min(0.95, chance * daoFactor))
    if math.random() <= chance then
        BuffSystem.AddBuff(target, skill.effect.type, skill.effect.duration or 3, skill.effect.power or skill.power or 0.2, caster.name, caster.level)
        table.insert(logs, {type="buff", target=target, buff=skill.effect.type})
    else
        table.insert(logs, {type="resist", target=target, effect=skill.effect.type})
    end
end
function M.CastSkill(caster, skillOrId, target, context)
    local skill = type(skillOrId)=="table" and skillOrId or M.FindSkill(skillOrId)
    local ok, reason = M.CanCast(caster, skill); if not ok then return false, reason end
    context = context or {}; local logs = {}; ensureBuffs(caster)
    caster.mp = math.max(0, (caster.mp or 0) - (skill.mpCost or 0))
    local targets = pickTargets(caster, context.allies or {caster}, context.enemies or {}, target, skill)
    if #targets == 0 then return false, "没有可用目标" end
    if skill.type == "physical" or skill.type == "magic" then
        for _,t in ipairs(targets) do
            ensureBuffs(t); local dmg = calcDamage(caster,t,skill); t.hp = math.max(0, (t.hp or 0) - dmg); if t.hp <= 0 then t.alive=false end
            table.insert(logs,{type="damage", caster=caster, target=t, skill=skill, value=dmg})
            applyEffect(caster,t,skill,logs)
        end
    elseif skill.type == "heal" then
        for _,t in ipairs(targets) do
            local base = caster.magicAtk or caster.attack or 1; local heal = math.floor(base * (skill.power or 1))
            t.hp = math.min(t.maxHp or t.hp or heal, (t.hp or 0)+heal)
            table.insert(logs,{type="heal", caster=caster, target=t, skill=skill, value=heal})
            if skill.category == "heart" or (skill.name or ""):find("凝心") then
                local BuffSystem = require "Battle.BuffSystem"; ensureBuffs(t); BuffSystem.AddBuff(t,"regen",3,0.05,caster.name,caster.level)
                t.maxHp = (t.maxHp or 0) + math.floor((t.maxHp or 0) * 0.15)
            end
        end
    elseif skill.type == "buff" then
        for _,t in ipairs(targets) do applyEffect(caster,t,skill,logs) end
    elseif skill.type == "seal" then
        for _,t in ipairs(targets) do
            local effectType = "seal"; local n=skill.name or ""
            if n:find("冰") or n:find("冻") then effectType="freeze" elseif n:find("睡") then effectType="sleep" elseif n:find("混") then effectType="confuse" end
            local fake={effect={type=effectType,duration=3,power=skill.power or 0.5,chance=(skill.power or 0.5)}, type="seal"}
            applyEffect(caster,t,fake,logs)
        end
    elseif skill.type == "defend" then
        caster.defending = true; table.insert(logs,{type="defend",caster=caster})
    end
    local cds = M.GetCooldownTable(caster); cds[skill.id] = M.GetSkillCooldown(skill)
    local okSM, SM = pcall(require,"Systems.SkillManager"); if okSM and SM and SM.RecordSkillCast and caster.isPlayer then pcall(SM.RecordSkillCast, skill.id) end
    return true, { logs=logs, mp=caster.mp, cooldown=cds[skill.id] }
end
function M.UseSkill(caster, skillOrId, target, context) return M.CastSkill(caster, skillOrId, target, context) end
function M.ApplyBuff(target, buffType, duration, power, source)
    ensureBuffs(target); return require("Battle.BuffSystem").AddBuff(target,buffType,duration,power,source)
end

return M

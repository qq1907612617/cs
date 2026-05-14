-- ============================================================================
-- BabyManager.lua - 娃娃/育儿系统
-- 流程：结婚/领养 → 怀孕 → 出生 → 幼年培养 → 少年出战 → 成年加成
-- 覆盖：亲密度、资质、天赋技能、装备、出战、成长事件与战斗加成
-- ============================================================================
local PlayerData = require "Core.PlayerData"

local M = {}

M.MAX_BABY_LEVEL = 100
M.BABY_LEVEL_REQ = 70
M.ADOPT_COST_COPPER = 200000
M.ADOPT_COST_SILVER = 1000
M.PREGNANCY_LEVEL_REQ = 60
M.PREGNANCY_DAYS = 3
M.BIRTH_CULTIVATE_COST = { copper = 50000, silver = 200 }
M.MAX_INTIMACY = 30000

M.Stage = {
    NONE = "NONE", PREGNANT = "PREGNANT", INFANT = "INFANT", CHILD = "CHILD", TEEN = "TEEN", ADULT = "ADULT"
}
M.StageName = { NONE="无", PREGNANT="怀孕", INFANT="婴儿", CHILD="幼年", TEEN="少年", ADULT="成年" }
M.BabyQuality = { COMMON = "普通", ELITE = "优秀", RARE = "稀有", LEGEND = "传说" }
M.BabyQualityColor = { COMMON = {180,180,180,255}, ELITE = {50,205,50,255}, RARE = {65,105,225,255}, LEGEND = {255,165,0,255} }
M.QualityMult = { COMMON = 1.0, ELITE = 1.25, RARE = 1.55, LEGEND = 2.0 }

M.TalentPool = {
    { id="baby_tough", name="强壮", desc="气血资质提高", bonus={ maxHp=0.12 } },
    { id="baby_brave", name="勇武", desc="物伤资质提高", bonus={ attack=0.10 } },
    { id="baby_wise", name="聪慧", desc="法伤资质提高", bonus={ magicAtk=0.10 } },
    { id="baby_agile", name="灵动", desc="速度资质提高", bonus={ speed=0.08 } },
    { id="baby_guard", name="护主", desc="出战时防御提高", bonus={ defense=0.10 } },
}
M.SkillPool = {
    { id="baby_cheer", name="鼓舞", type="buff", power=0.12, target="ally", desc="提升主人攻击" },
    { id="baby_heal", name="回春", type="heal", power=0.08, target="ally", desc="回合结束少量回血" },
    { id="baby_guard", name="护佑", type="shield", power=0.10, target="ally", desc="降低主人受到的伤害" },
    { id="baby_quick", name="疾行", type="buff", power=0.08, target="ally", desc="提升主人速度" },
}
M.EquipSlots = { "amulet", "toy", "clothes", "lock" }
M.EquipSlotName = { amulet="长命锁", toy="玩具", clothes="童装", lock="护身符" }

local function now() return os.time and os.time() or 0 end
local function today() return os.date and os.date("%Y%m%d") or "0" end
local function deepcopy(t) local r={}; if type(t)~="table" then return t end; for k,v in pairs(t) do r[k]=deepcopy(v) end; return r end
local function clamp(v,a,b) if v<a then return a elseif v>b then return b else return v end end
local function ensureMoney(p) p.money=p.money or { copper=0, silver=0, gold=0 } end

function M.InitNewCharacter(p)
    if not p then return end
    p.babyData = p.babyData or {}
    local bd = p.babyData
    if bd.hasBaby == nil then bd.hasBaby = false end
    if bd.stage == nil then bd.stage = bd.hasBaby and M.Stage.CHILD or M.Stage.NONE end
    if bd.babyName == nil then bd.babyName = bd.name or "" end
    if bd.quality == nil then bd.quality = "COMMON" end
    if bd.level == nil then bd.level = 1 end
    if bd.exp == nil then bd.exp = 0 end
    if bd.expToNext == nil then bd.expToNext = 100 end
    if bd.talent == nil then bd.talent = { attack=0, magicAtk=0, defense=0, maxHp=0, speed=0 } end
    if bd.aptitude == nil then bd.aptitude = { attack=1000, magicAtk=1000, defense=1000, maxHp=1000, speed=1000 } end
    if bd.talentSkills == nil then bd.talentSkills = {} end
    if bd.equipSlot == nil then bd.equipSlot = {} end
    if bd.intimacy == nil then bd.intimacy = 0 end
    if bd.isActive == nil then bd.isActive = false end
    if bd.cultivateCount == nil then bd.cultivateCount = 0 end
    if bd.birthTime == nil then bd.birthTime = bd.hasBaby and now() or 0 end
    if bd.pregnantAt == nil then bd.pregnantAt = 0 end
    if bd.parentElement == nil then bd.parentElement = p.element end
end

local function rollQuality()
    local r = math.random()
    if r <= 0.05 then return "LEGEND" end
    if r <= 0.20 then return "RARE" end
    if r <= 0.50 then return "ELITE" end
    return "COMMON"
end

local function rollTalentSkill(count)
    local pool = deepcopy(M.SkillPool)
    local result = {}
    for _=1, math.min(count or 1, #pool) do
        local i = math.random(#pool)
        table.insert(result, pool[i])
        table.remove(pool, i)
    end
    return result
end

local function buildNewBaby(name, quality, stage)
    local mult = M.QualityMult[quality] or 1
    local aptitude = {
        attack = math.floor((900 + math.random(0, 250)) * mult),
        magicAtk = math.floor((900 + math.random(0, 250)) * mult),
        defense = math.floor((900 + math.random(0, 250)) * mult),
        maxHp = math.floor((900 + math.random(0, 250)) * mult),
        speed = math.floor((900 + math.random(0, 250)) * mult),
    }
    local talent = {
        attack = math.floor(20 * mult + aptitude.attack / 80),
        magicAtk = math.floor(20 * mult + aptitude.magicAtk / 80),
        defense = math.floor(15 * mult + aptitude.defense / 90),
        maxHp = math.floor(150 * mult + aptitude.maxHp / 8),
        speed = math.floor(5 * mult + aptitude.speed / 180),
    }
    return {
        hasBaby=true, stage=stage or M.Stage.INFANT, babyName=name or "小道童", quality=quality,
        level=1, exp=0, expToNext=100, aptitude=aptitude, talent=talent,
        talentSkills=rollTalentSkill(quality=="LEGEND" and 3 or quality=="RARE" and 2 or 1),
        equipSlot={}, intimacy=100, isActive=false, cultivateCount=0,
        birthTime=now(), pregnantAt=0, adultAt=0, parentElement="",
    }
end

function M.CanPregnant(p)
    if not p then return false, "无角色数据" end
    M.InitNewCharacter(p)
    if p.babyData.hasBaby or p.babyData.stage == M.Stage.PREGNANT then return false, "已有娃娃或正在孕育" end
    if (p.level or 1) < M.PREGNANCY_LEVEL_REQ then return false, "需要" .. M.PREGNANCY_LEVEL_REQ .. "级" end
    local MarriageManager = require "Systems.MarriageManager"
    MarriageManager.InitNewCharacter(p)
    if not p.marriageData or not p.marriageData.married then return false, "需要拥有道侣" end
    if (p.marriageData.intimacy or 0) < 500 then return false, "夫妻亲密度不足500" end
    return true, ""
end

function M.StartPregnancy(p)
    local ok, msg = M.CanPregnant(p); if not ok then return false, msg end
    p.babyData.stage = M.Stage.PREGNANT
    p.babyData.pregnantAt = now()
    p.babyData.dueAt = now() + M.PREGNANCY_DAYS * 86400
    p.babyData.hasBaby = false
    PlayerData.Save()
    return true, "孕育成功，" .. M.PREGNANCY_DAYS .. "天后可迎接娃娃出生"
end

function M.CanGiveBirth(p)
    if not p then return false, "无角色数据" end
    M.InitNewCharacter(p)
    local bd = p.babyData
    if bd.stage ~= M.Stage.PREGNANT then return false, "当前未在孕育状态" end
    if now() < (bd.dueAt or 0) then return false, "尚未到出生时间" end
    return true, ""
end

function M.GiveBirth(p, babyName)
    local ok, msg = M.CanGiveBirth(p); if not ok then return false, msg end
    local q = rollQuality()
    p.babyData = buildNewBaby(babyName or "小道童", q, M.Stage.INFANT)
    p.babyData.parentElement = p.element
    PlayerData.Save()
    return true, "娃娃出生！名字：" .. p.babyData.babyName .. " 品质：" .. (M.BabyQuality[q] or q)
end

function M.CanAdopt(p)
    if not p then return false, "无角色数据" end
    M.InitNewCharacter(p); ensureMoney(p)
    if p.babyData and p.babyData.hasBaby then return false, "已有娃娃" end
    if p.babyData.stage == M.Stage.PREGNANT then return false, "正在孕育娃娃" end
    if (p.level or 1) < M.BABY_LEVEL_REQ then return false, "需要" .. M.BABY_LEVEL_REQ .. "级" end
    if (p.money.copper or 0) < M.ADOPT_COST_COPPER then return false, "铜钱不足" end
    if (p.money.silver or 0) < M.ADOPT_COST_SILVER then return false, "银元宝不足" end
    return true, ""
end

function M.AdoptBaby(p, babyName)
    local can, reason = M.CanAdopt(p); if not can then return false, reason end
    p.money.copper = p.money.copper - M.ADOPT_COST_COPPER
    p.money.silver = p.money.silver - M.ADOPT_COST_SILVER
    local q = rollQuality()
    p.babyData = buildNewBaby(babyName or "小灵儿", q, M.Stage.CHILD)
    p.babyData.parentElement = p.element
    PlayerData.Save()
    return true, "领养娃娃" .. p.babyData.babyName .. "成功！品质：" .. (M.BabyQuality[q] or q)
end

function M.GetStageByLevel(level)
    level = level or 1
    if level >= 80 then return M.Stage.ADULT end
    if level >= 40 then return M.Stage.TEEN end
    if level >= 10 then return M.Stage.CHILD end
    return M.Stage.INFANT
end

function M.RefreshStage(p)
    if not p or not p.babyData then return end
    local bd = p.babyData
    if bd.hasBaby then
        bd.stage = M.GetStageByLevel(bd.level or 1)
        if bd.stage == M.Stage.ADULT and (bd.adultAt or 0) == 0 then bd.adultAt = now() end
    end
end

function M.AddIntimacy(p, amount, reason)
    if not p then return false, "无角色数据" end
    M.InitNewCharacter(p)
    local bd = p.babyData
    if not bd.hasBaby then return false, "暂无娃娃" end
    bd.intimacy = clamp((bd.intimacy or 0) + math.floor(amount or 0), 0, M.MAX_INTIMACY)
    PlayerData.Save()
    return true, "娃娃亲密度+" .. tostring(amount or 0) .. (reason and ("（"..reason.."）") or "")
end

function M.AddBabyExp(p, amount)
    if not p then return false, "无角色数据" end
    M.InitNewCharacter(p)
    local bd = p.babyData
    if not bd.hasBaby then return false, "暂无娃娃" end
    amount = math.max(0, math.floor(amount or 0))
    bd.exp = (bd.exp or 0) + amount
    local leveled = false
    while bd.exp >= bd.expToNext and bd.level < M.MAX_BABY_LEVEL do
        bd.exp = bd.exp - bd.expToNext
        bd.level = bd.level + 1
        bd.expToNext = math.floor(100 * (1.15 ^ bd.level))
        local mult = M.QualityMult[bd.quality] or 1
        bd.talent.attack = (bd.talent.attack or 0) + math.floor((bd.aptitude.attack or 1000) / 600 * mult)
        bd.talent.magicAtk = (bd.talent.magicAtk or 0) + math.floor((bd.aptitude.magicAtk or 1000) / 600 * mult)
        bd.talent.defense = (bd.talent.defense or 0) + math.floor((bd.aptitude.defense or 1000) / 700 * mult)
        bd.talent.maxHp = (bd.talent.maxHp or 0) + math.floor((bd.aptitude.maxHp or 1000) / 60 * mult)
        bd.talent.speed = (bd.talent.speed or 0) + math.max(1, math.floor((bd.aptitude.speed or 1000) / 1500 * mult))
        if bd.level == 40 and #bd.talentSkills < 2 then table.insert(bd.talentSkills, rollTalentSkill(1)[1]) end
        if bd.level == 80 and #bd.talentSkills < 3 then table.insert(bd.talentSkills, rollTalentSkill(1)[1]) end
        leveled = true
    end
    M.RefreshStage(p)
    if leveled then PlayerData.RecalcCombat(p) end
    PlayerData.Save()
    return true, "娃娃经验+" .. amount
end

function M.Cultivate(p, mode)
    if not p then return false, "无角色数据" end
    M.InitNewCharacter(p); ensureMoney(p)
    local bd = p.babyData
    if not bd.hasBaby then return false, "暂无娃娃" end
    local cost = M.BIRTH_CULTIVATE_COST
    if (p.money.copper or 0) < cost.copper then return false, "铜钱不足" end
    if (p.money.silver or 0) < cost.silver then return false, "银元宝不足" end
    p.money.copper = p.money.copper - cost.copper
    p.money.silver = p.money.silver - cost.silver
    bd.cultivateCount = (bd.cultivateCount or 0) + 1
    local key = mode or ({"attack","magicAtk","defense","maxHp","speed"})[math.random(5)]
    if not bd.aptitude[key] then key = "maxHp" end
    bd.aptitude[key] = bd.aptitude[key] + math.random(8, 25)
    bd.talent[key] = (bd.talent[key] or 0) + (key == "maxHp" and math.random(8,20) or math.random(1,4))
    M.AddBabyExp(p, 80 + (p.level or 1) * 5)
    bd.intimacy = clamp((bd.intimacy or 0) + 20, 0, M.MAX_INTIMACY)
    PlayerData.RecalcCombat(p); PlayerData.Save()
    return true, "培养成功，" .. key .. "资质提升"
end

function M.EquipBabyItem(p, slot, item)
    if not p then return false, "无角色数据" end
    M.InitNewCharacter(p)
    if not p.babyData.hasBaby then return false, "暂无娃娃" end
    local okSlot=false; for _,s in ipairs(M.EquipSlots) do if s==slot then okSlot=true end end
    if not okSlot then return false, "装备槽不存在" end
    p.babyData.equipSlot[slot] = item
    PlayerData.RecalcCombat(p); PlayerData.Save()
    return true, "娃娃装备成功"
end

function M.UnEquipBabyItem(p, slot)
    if not p or not p.babyData then return false, "无数据" end
    p.babyData.equipSlot[slot] = nil
    PlayerData.RecalcCombat(p); PlayerData.Save()
    return true, "已卸下娃娃装备"
end

function M.GetEquipBonus(bd)
    local bonus = { attack=0, magicAtk=0, defense=0, maxHp=0, speed=0 }
    if not bd or not bd.equipSlot then return bonus end
    for _, item in pairs(bd.equipSlot) do
        local b = item and (item.bonus or item.stats)
        if b then for k,v in pairs(b) do if bonus[k] and type(v)=="number" then bonus[k]=bonus[k]+v end end end
    end
    return bonus
end

function M.GetBabyCombatBonus(p)
    local bonus = { attack=0, magicAtk=0, defense=0, maxHp=0, speed=0 }
    if not p then return bonus end
    M.InitNewCharacter(p)
    local bd = p.babyData
    if not bd.hasBaby or not bd.isActive then return bonus end
    M.RefreshStage(p)
    local stageScale = ({ INFANT=0.10, CHILD=0.22, TEEN=0.35, ADULT=0.50 })[bd.stage] or 0.20
    local intimacyScale = 0.70 + math.min((bd.intimacy or 0), M.MAX_INTIMACY) / M.MAX_INTIMACY * 0.60
    for k,_ in pairs(bonus) do bonus[k] = math.floor((bd.talent[k] or 0) * stageScale * intimacyScale) end
    local equipBonus = M.GetEquipBonus(bd)
    for k,v in pairs(equipBonus) do bonus[k] = (bonus[k] or 0) + math.floor(v * stageScale) end
    for _, sk in ipairs(bd.talentSkills or {}) do
        if sk.bonus then
            for k,ratio in pairs(sk.bonus) do if bonus[k] and bd.talent[k] then bonus[k] = bonus[k] + math.floor(bd.talent[k] * ratio) end end
        end
    end
    return bonus
end

function M.SetBabyActive(p, active)
    if not p then return false, "无角色数据" end
    M.InitNewCharacter(p)
    if not p.babyData.hasBaby then return false, "暂无娃娃" end
    if (p.babyData.stage == M.Stage.INFANT) and active then return false, "婴儿期不能出战" end
    p.babyData.isActive = active and true or false
    PlayerData.RecalcCombat(p); PlayerData.Save()
    return true, p.babyData.isActive and "娃娃已出战" or "娃娃已休息"
end

function M.GetBattleAssistSkill(p)
    if not p then return nil end
    M.InitNewCharacter(p)
    local bd = p.babyData
    if not bd.hasBaby or not bd.isActive then return nil end
    local skills = bd.talentSkills or {}
    if #skills == 0 then return nil end
    local chance = math.min(0.30, 0.05 + (bd.intimacy or 0) / M.MAX_INTIMACY * 0.20 + (bd.level or 1) / 1000)
    if math.random() <= chance then return skills[math.random(#skills)] end
    return nil
end

function M.GetInfo(p)
    if not p then return { hasBaby = false, stage = M.Stage.NONE } end
    M.InitNewCharacter(p); M.RefreshStage(p)
    return p.babyData
end

return M

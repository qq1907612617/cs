-- ============================================================================
-- GuardianManager.lua - 守护系统：获取/培养/出战/技能/融合
-- ============================================================================
local PlayerData = require "Core.PlayerData"
local M = {}
M.GUARDIAN_LEVEL_REQ = 45; M.GUARDIAN_SLOTS = 3; M.MAX_LEVEL = 120
M.GuardianQuality = { WHITE = "凡品", GREEN = "良品", BLUE = "上品", PURPLE = "极品", ORANGE = "仙品" }
M.QualityMult = { WHITE = 1, GREEN = 1.2, BLUE = 1.5, PURPLE = 2, ORANGE = 3 }
M.SkillPool = {
 {id="g_protect",name="护主",type="buff",effect={type="shield",duration=2,power=0.15}},
 {id="g_smite",name="降魔",type="physical",power=1.2},
 {id="g_heal",name="回春",type="heal",power=0.10},
 {id="g_swift",name="神行",type="buff",effect={type="spd_up",duration=3,power=0.15}},
 {id="g_focus",name="灵慧",type="buff",effect={type="matk_up",duration=3,power=0.15}},
}
M.GuardianList = {
 { id="guardian_sword", name="剑灵", desc="上古剑魂所化，擅长物理攻击", icon="Textures/Icons/guardian_sword.png", element="GOLD", baseAtk=30, baseMagic=8, baseDef=10, baseHp=200, costSilver=500, costCopper=10000 },
 { id="guardian_spirit", name="灵童", desc="天地灵气凝聚，擅长法术攻击", icon="Textures/Icons/guardian_spirit.png", element="WOOD", baseAtk=15, baseMagic=25, baseDef=8, baseHp=150, costSilver=500, costCopper=10000 },
 { id="guardian_turtle", name="玄龟", desc="玄武后裔，防御无双", icon="Textures/Icons/guardian_turtle.png", element="WATER", baseAtk=8, baseMagic=10, baseDef=40, baseHp=500, costSilver=600, costCopper=15000 },
 { id="guardian_phoenix", name="火凤", desc="凤凰涅槃，攻守兼备", icon="Textures/Icons/guardian_phoenix.png", element="FIRE", baseAtk=22, baseMagic=22, baseDef=18, baseHp=300, costSilver=800, costCopper=20000 },
 { id="guardian_dragon", name="龙魂", desc="真龙之魂，全面强化", icon="Textures/Icons/guardian_dragon.png", element="EARTH", baseAtk=35, baseMagic=25, baseDef=25, baseHp=400, costSilver=1500, costCopper=50000 },
}
local function now() return os.time and os.time() or 0 end
local function defOf(id)
    for _,d in ipairs(M.GuardianList) do
        if d.id==id then return d end
    end
    return nil
end
local function ensureMoney(p) p.money=p.money or {}; p.money.copper=p.money.copper or 0; p.money.silver=p.money.silver or 0; p.money.gold=p.money.gold or 0 end
local function rollQ() local r=math.random(); if r>0.97 then return "ORANGE" elseif r>0.85 then return "PURPLE" elseif r>0.60 then return "BLUE" elseif r>0.25 then return "GREEN" end return "WHITE" end
local function rollSkill(n) local r={}; local pool={}; for i,s in ipairs(M.SkillPool) do pool[i]=s end; for i=1,math.min(n or 1,#pool) do local idx=math.random(#pool); table.insert(r,pool[idx]); table.remove(pool,idx) end; return r end
function M.InitNewCharacter(p) if not p then return end; p.guardianData=p.guardianData or {}; local gd=p.guardianData; gd.guardians=gd.guardians or {}; gd.activeSlots=gd.activeSlots or {}; gd.totalSlots=gd.totalSlots or 2; gd.fragments=gd.fragments or {}; gd.history=gd.history or {} end
function M.GetDef(id) return defOf(id) end
function M.CanRecruit(p, guardianId) if not p then return false,"无角色数据" end; M.InitNewCharacter(p); ensureMoney(p); if (p.level or 1)<M.GUARDIAN_LEVEL_REQ then return false,"需要"..M.GUARDIAN_LEVEL_REQ.."级" end; local def=defOf(guardianId); if not def then return false,"守护不存在" end; for _,g in ipairs(p.guardianData.guardians) do if g.id==guardianId then return false,"已拥有该守护" end end; if (p.money.copper or 0)<def.costCopper then return false,"铜钱不足" end; if (p.money.silver or 0)<def.costSilver then return false,"银元宝不足" end; return true,"" end
function M.MakeGuardian(guardianId, quality) local def=defOf(guardianId); if not def then return nil end; quality=quality or rollQ(); local mult=M.QualityMult[quality] or 1; return {id=guardianId,name=def.name,element=def.element,quality=quality,level=1,exp=0,expToNext=100,attack=math.floor((def.baseAtk or 0)*mult),magicAtk=math.floor((def.baseMagic or 0)*mult),defense=math.floor((def.baseDef or 0)*mult),maxHp=math.floor((def.baseHp or 0)*mult),skills=rollSkill(quality=="ORANGE" and 3 or quality=="PURPLE" and 2 or 1),loyalty=100,equipped=false,createdAt=now()} end
function M.RecruitGuardian(p, guardianId) local can,reason=M.CanRecruit(p,guardianId); if not can then return false,reason end; local def=defOf(guardianId); p.money.copper=(p.money.copper or 0)-def.costCopper; p.money.silver=(p.money.silver or 0)-def.costSilver; local g=M.MakeGuardian(guardianId); table.insert(p.guardianData.guardians,g); table.insert(p.guardianData.history,{type="recruit",id=guardianId,time=now()}); PlayerData.Save(); return true,"获得守护『"..def.name.."』品质："..M.GuardianQuality[g.quality] end
function M.AddGuardianExp(p, idx, amount) if not p then return false,"无角色数据" end; M.InitNewCharacter(p); local g=p.guardianData.guardians[idx]; if not g then return false,"守护不存在" end; amount=math.max(0,math.floor(amount or 0)); g.exp=(g.exp or 0)+amount; local up=0; while (g.exp or 0)>=(g.expToNext or 100) and (g.level or 1)<M.MAX_LEVEL do g.exp=g.exp-g.expToNext; g.level=(g.level or 1)+1; up=up+1; g.expToNext=math.floor(100*(1.18^g.level)); local qm=M.QualityMult[g.quality] or 1; g.attack=(g.attack or 0)+math.floor(3*qm); g.magicAtk=(g.magicAtk or 0)+math.floor(3*qm); g.defense=(g.defense or 0)+math.floor(2*qm); g.maxHp=(g.maxHp or 0)+math.floor(15*qm); if (g.level==40 or g.level==80) and #(g.skills or {})<3 then table.insert(g.skills, rollSkill(1)[1]) end end; if up>0 then PlayerData.RecalcCombat(p) end; PlayerData.Save(); return true,"守护经验+"..amount end
function M.CultivateGuardian(p, idx, mode) if not p then return false,"无角色数据" end; M.InitNewCharacter(p); ensureMoney(p); local g=p.guardianData.guardians[idx]; if not g then return false,"守护不存在" end; local cost={copper=30000+(g.level or 1)*1000,silver=100+(g.level or 1)*20}; if (p.money.copper or 0)<cost.copper then return false,"铜钱不足" end; if (p.money.silver or 0)<cost.silver then return false,"银元宝不足" end; p.money.copper=p.money.copper-cost.copper; p.money.silver=p.money.silver-cost.silver; local key=mode or ({"attack","magicAtk","defense","maxHp"})[math.random(4)]; g[key]=(g[key] or 0)+(key=="maxHp" and math.random(20,60) or math.random(3,10)); g.loyalty=math.min(100,(g.loyalty or 100)+2); M.AddGuardianExp(p,idx,80+(g.level or 1)*5); PlayerData.RecalcCombat(p); PlayerData.Save(); return true,"守护培养成功" end
function M.EquipGuardian(p, idx, slot) if not p then return false,"无数据" end; M.InitNewCharacter(p); slot=tonumber(slot) or 1; local g=p.guardianData.guardians[idx]; if not g then return false,"守护不存在" end; if slot>(p.guardianData.totalSlots or 2) or slot<1 then return false,"槽位不足" end; for _,gi in ipairs(p.guardianData.guardians) do if gi then gi.equipped=false end end; for k,v in pairs(p.guardianData.activeSlots) do if v==idx then p.guardianData.activeSlots[k]=nil end end; g.equipped=true; p.guardianData.activeSlots[slot]=idx; PlayerData.RecalcCombat(p); PlayerData.Save(); return true,"已装备守护" end
function M.UnEquipGuardian(p, idx) if not p then return false,"无数据" end; M.InitNewCharacter(p); local g=p.guardianData.guardians[idx]; if not g then return false,"守护不存在" end; g.equipped=false; for k,v in pairs(p.guardianData.activeSlots) do if v==idx then p.guardianData.activeSlots[k]=nil end end; PlayerData.RecalcCombat(p); PlayerData.Save(); return true,"已卸下守护" end
function M.UnlockSlot(p) if not p then return false,"无角色数据" end; M.InitNewCharacter(p); ensureMoney(p); if (p.guardianData.totalSlots or 2)>=M.GUARDIAN_SLOTS then return false,"槽位已满" end; local cost=2000; if (p.money.silver or 0)<cost then return false,"银元宝不足" end; p.money.silver=p.money.silver-cost; p.guardianData.totalSlots=(p.guardianData.totalSlots or 2)+1; PlayerData.Save(); return true,"守护槽位+1" end
function M.GetGuardianCombatBonus(p) local bonus={attack=0,defense=0,maxHp=0,magicAtk=0,speed=0}; if not p then return bonus end; M.InitNewCharacter(p); for _,idx in pairs(p.guardianData.activeSlots or {}) do local g=p.guardianData.guardians[idx]; if g and g.equipped then local scale=0.30+(g.level or 1)*0.002+((M.QualityMult[g.quality] or 1)-1)*0.05; bonus.attack=bonus.attack+math.floor((g.attack or 0)*scale); bonus.magicAtk=bonus.magicAtk+math.floor((g.magicAtk or 0)*scale); bonus.defense=bonus.defense+math.floor((g.defense or 0)*scale); bonus.maxHp=bonus.maxHp+math.floor((g.maxHp or 0)*scale); for _,sk in ipairs(g.skills or {}) do if type(sk)=="table" and sk.effect and type(sk.effect)=="table" and sk.effect.type=="spd_up" then bonus.speed=bonus.speed+math.floor((g.level or 1)*0.5) end end end end; return bonus end
function M.GetBattleAssist(p) if not p then return nil end; M.InitNewCharacter(p); local active={}; for _,idx in pairs(p.guardianData.activeSlots or {}) do local g=p.guardianData.guardians[idx]; if g and g.equipped and g.skills and #g.skills>0 then table.insert(active,g) end end; if #active==0 then return nil end; local g=active[math.random(#active)]; local chance=math.min(0.30,0.05+(g.level or 1)/500+(g.loyalty or 100)/1000); if math.random()<=chance then return g.skills[math.random(#g.skills)],g end end
function M.GetInfo(p) if not p then return {guardians={}} end; M.InitNewCharacter(p); return p.guardianData end
return M

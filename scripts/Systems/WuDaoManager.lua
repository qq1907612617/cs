-- ============================================================================
-- WuDaoManager.lua - 悟道玩法：境界领悟/参悟/心法加成/突破
-- ============================================================================
local PlayerData = require "Core.PlayerData"
local M = {}; M.LEVEL_REQ = 50; M.DAILY_FREE = 3
M.DaoTiers = {
 { id="dao_1", name="初悟", desc="初窥天道门径", levelReq=50, costCopper=50000, costSilver=200, bonus={attack=15,defense=8,maxHp=150,speed=3}, insightReq=0 },
 { id="dao_2", name="小悟", desc="略有所悟", levelReq=70, costCopper=150000, costSilver=500, bonus={attack=35,defense=18,maxHp=350,speed=6}, insightReq=100 },
 { id="dao_3", name="中悟", desc="渐入佳境", levelReq=90, costCopper=400000, costSilver=1200, bonus={attack=70,defense=35,maxHp=700,speed=10}, insightReq=260 },
 { id="dao_4", name="大悟", desc="豁然开朗", levelReq=110, costCopper=800000, costSilver=2500, bonus={attack=130,defense=65,maxHp=1300,speed=18}, insightReq=520 },
 { id="dao_5", name="彻悟", desc="天人合一，道法自然", levelReq=130, costCopper=2000000, costSilver=5000, bonus={attack=250,defense=120,maxHp=2500,speed=30}, insightReq=1000 },
 { id="dao_6", name="超悟", desc="超脱天道，自成法则", levelReq=150, costCopper=5000000, costSilver=10000, bonus={attack=500,defense=250,maxHp=5000,speed=50}, insightReq=1800 },
}
M.MindMethods = { gold={name="金光悟法",bonus={magicAtk=3}}, wood={name="木灵生息",bonus={maxHp=30}}, water={name="水镜守心",bonus={defense=2}}, fire={name="火云疾行",bonus={speed=1}}, earth={name="土岳破军",bonus={attack=3}} }
local function today() return os.date and os.date("%Y%m%d") or "0" end
local function find(id)
    for i,t in ipairs(M.DaoTiers) do
        if t.id==id then return t,i end
    end
    return nil,nil
end
local function ensureMoney(p) p.money=p.money or {copper=0,silver=0,gold=0} end
function M.InitNewCharacter(p) if not p then return end; p.wuDaoData=p.wuDaoData or {}; local wd=p.wuDaoData; wd.comprehendedTiers=wd.comprehendedTiers or wd.comprehended or {}; wd.comprehended=nil; wd.comprehensionCount=wd.comprehensionCount or 0; wd.insight=wd.insight or 0; wd.dailyDate=wd.dailyDate or ""; wd.dailyCount=wd.dailyCount or 0; wd.mindMethods=wd.mindMethods or {}; wd.history=wd.history or {} end
function M.ResetDaily(p) M.InitNewCharacter(p); if p.wuDaoData.dailyDate~=today() then p.wuDaoData.dailyDate=today(); p.wuDaoData.dailyCount=0 end end
function M.CanComprehend(p,tierId) if not p then return false,"无角色数据" end; M.InitNewCharacter(p); ensureMoney(p); local tier,idx=find(tierId); if not tier then return false,"悟道境界不存在" end; if (p.level or 1)<tier.levelReq then return false,"需要"..tier.levelReq.."级" end; if p.wuDaoData.comprehendedTiers[tierId] then return false,"已领悟该境界" end; if (p.wuDaoData.insight or 0)<(tier.insightReq or 0) then return false,"悟性不足，需要"..tier.insightReq end; if (p.money.copper or 0)<tier.costCopper then return false,"铜钱不足" end; if (p.money.silver or 0)<tier.costSilver then return false,"银元宝不足" end; if idx>1 and not p.wuDaoData.comprehendedTiers[M.DaoTiers[idx-1].id] then return false,"需要先领悟"..M.DaoTiers[idx-1].name end; return true,"" end
function M.Comprehend(p,tierId) local can,reason=M.CanComprehend(p,tierId); if not can then return false,reason end; local tier=find(tierId); p.money.copper=p.money.copper-tier.costCopper; p.money.silver=p.money.silver-tier.costSilver; p.wuDaoData.comprehendedTiers[tierId]=true; p.wuDaoData.comprehensionCount=(p.wuDaoData.comprehensionCount or 0)+1; table.insert(p.wuDaoData.history,{type="comprehend",id=tierId,date=today()}); PlayerData.RecalcCombat(p); PlayerData.Save(); return true,"领悟"..tier.name.."成功！"..tier.desc end
function M.Practice(p,methodId) if not p then return false,"无角色数据" end; M.ResetDaily(p); ensureMoney(p); local wd=p.wuDaoData; local paid=wd.dailyCount>=M.DAILY_FREE; local cost=paid and 100 or 0; if paid and (p.money.silver or 0)<cost then return false,"银元宝不足" end; if paid then p.money.silver=p.money.silver-cost end; wd.dailyCount=wd.dailyCount+1; local gain=20+math.floor((p.level or 1)/5)+math.random(5,20); wd.insight=(wd.insight or 0)+gain; if methodId and M.MindMethods[methodId] then wd.mindMethods[methodId]=(wd.mindMethods[methodId] or 0)+1 end; PlayerData.Save(); return true,"参悟成功，悟性+"..gain end
function M.UpgradeMindMethod(p,methodId) if not p then return false,"无角色数据" end; M.InitNewCharacter(p); ensureMoney(p); if not M.MindMethods[methodId] then return false,"心法不存在" end; local lv=p.wuDaoData.mindMethods[methodId] or 0; local costInsight=(lv+1)*60; if (p.wuDaoData.insight or 0)<costInsight then return false,"悟性不足" end; p.wuDaoData.insight=p.wuDaoData.insight-costInsight; p.wuDaoData.mindMethods[methodId]=lv+1; PlayerData.RecalcCombat(p); PlayerData.Save(); return true,M.MindMethods[methodId].name.."提升至"..(lv+1).."层" end
function M.GetWuDaoBonus(p) local bonus={attack=0,defense=0,maxHp=0,speed=0,magicAtk=0}; if not p then return bonus end; M.InitNewCharacter(p); for _,t in ipairs(M.DaoTiers) do if p.wuDaoData.comprehendedTiers[t.id] then for k,v in pairs(t.bonus) do bonus[k]=(bonus[k] or 0)+v end end end; for id,lv in pairs(p.wuDaoData.mindMethods or {}) do local m=M.MindMethods[id]; if m then for k,v in pairs(m.bonus) do bonus[k]=(bonus[k] or 0)+v*lv end end end; return bonus end
function M.GetNextTier(p) if not p then return M.DaoTiers[1] end; M.InitNewCharacter(p); for _,t in ipairs(M.DaoTiers) do if not p.wuDaoData.comprehendedTiers[t.id] then return t end end end
function M.GetInfo(p) if not p then return {} end; M.ResetDaily(p); return{wuDaoData={comprehendedTiers=p.wuDaoData.comprehendedTiers,comprehensionCount=p.wuDaoData.comprehensionCount,insight=p.wuDaoData.insight,dailyDate=p.wuDaoData.dailyDate,dailyCount=p.wuDaoData.dailyCount,mindMethods=p.wuDaoData.mindMethods,history=p.wuDaoData.history,nextTier=M.GetNextTier(p),bonus=M.GetWuDaoBonus(p)}} end
return M

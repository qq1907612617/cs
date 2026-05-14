-- WorldBossDialogManager.lua - 世界BOSS对话：公告/倒计时/挑战/奖励公告
local PlayerData = require "Core.PlayerData"
local BattleManager = require "Battle.BattleManager"
local InventoryManager = require "Systems.InventoryManager"
local M = {}
M.ActiveBosses = {}
M.Announcements = {}
M.CountdownMarks = {3600,1800,600,300,60,10}
local function push(msg, kind) local a={msg=msg,kind=kind or "system",time=os.time()}; table.insert(M.Announcements,a); print("[WorldBoss] "..msg); return a end
function M.GetAnnouncements(limit) local out={}; local n=#M.Announcements; for i=math.max(1,n-(limit or 20)+1),n do table.insert(out,M.Announcements[i]) end; return out end
function M.RegisterBoss(boss,mapId,spawnAt,durationSec)
    if not boss then return false,"参数错误" end
    local id=boss.id or ("boss_"..os.time()); boss.id=id; M.ActiveBosses[id]={boss=boss,mapId=mapId or "main_city",spawnAt=spawnAt or os.time(),endAt=(spawnAt or os.time())+(durationSec or 3600),announced={}}
    push("全服公告："..boss.name.."将在"..os.date("%H:%M",spawnAt or os.time()).."现身，请各位道友准备挑战！","spawn")
    return true,"世界BOSS已登记"
end
function M.UpdateCountdown(nowTime)
    nowTime=nowTime or os.time()
    for id,info in pairs(M.ActiveBosses) do local remain=info.spawnAt-nowTime; if remain>0 then for _,m in ipairs(M.CountdownMarks) do if remain<=m and not info.announced[m] then info.announced[m]=true; push("世界BOSS【"..info.boss.name.."】将在"..m.."秒后刷新！","countdown") end end elseif nowTime<=info.endAt and not info.announced.spawned then info.announced.spawned=true; push("世界BOSS【"..info.boss.name.."】已在"..(info.mapId or "未知地图").."刷新！","spawned") elseif nowTime>info.endAt and not info.killed then push("世界BOSS【"..info.boss.name.."】已离开战场。","leave"); M.ActiveBosses[id]=nil end end
end
function M.BuildBossBattleUnit(boss)
    if not boss then return nil end
    return {id="worldboss_"..boss.id,name=boss.name,level=boss.level or 60,element=boss.element or "FIRE",isPlayer=false,isPet=false,maxHp=math.floor((boss.hp or 100000)*1.5),hp=math.floor((boss.hp or 100000)*1.5),maxMp=2000,mp=2000,attack=math.floor((boss.attack or 2000)*0.8),defense=math.floor((boss.defense or 500)*0.8),magicAtk=math.floor((boss.attack or 2000)*0.6),magicDef=math.floor((boss.defense or 500)*0.6),speed=20+(boss.level or 60),skills={{id="skill_claw",name=boss.skill or "BOSS之怒",type="physical",power=1.8,mpCost=0,target="single"}},alive=true,defending=false}
end
function M.GetBossDialog(boss)
    if not boss then return {title="世界BOSS",text="当前没有可挑战的世界BOSS"} end
    return {title=boss.name,text=string.format("%s\n等级：%d\n奖励：银元宝、金元券、稀有装备\n是否立即挑战？",boss.desc or "妖气冲天，天地变色。",boss.level or 60),buttons={{id="challenge",text="挑战"},{id="leave",text="离开"}}}
end
function M.StartBossBattle(p,boss,mapId,onFinish)
    if not p or not boss then return false,"参数错误" end
    push((p.name or "玩家").."正在挑战世界BOSS【"..boss.name.."】！","challenge")
    local playerUnit=PlayerData.CreatePlayerUnit(p); if not playerUnit then return false,"无法创建战斗单位" end
    local bossUnit=M.BuildBossBattleUnit(boss); if not bossUnit then return false,"无法创建BOSS单位" end
    BattleManager.StartBattle({playerUnit},{bossUnit},mapId or "main_city")
    BattleManager.AddOnFinish(function(isVictory)
        if isVictory then p.money=p.money or {}; local silver=boss.rewardSilver or 100000; local gold=boss.rewardGold or 100; local exp=10000+(boss.level or 60)*500; p.money.silver=(p.money.silver or 0)+silver; p.money.gold=(p.money.gold or 0)+gold; p.exp=(p.exp or 0)+exp; local drops={}; for _,d in ipairs(boss.drops or {}) do if math.random()<(d.rate or 0) then InventoryManager.AddItem({id=d.id,type=d.type or "equip",count=d.count or 1,name=d.name or d.id}); table.insert(drops,d.name or d.id) end end; PlayerData.RecalcCombat(p); PlayerData.Save(); push("奖励公告："..(p.name or "玩家").."击败世界BOSS【"..(boss.name or "未知BOSS").."】，获得经验+"..exp.." 银元宝+"..silver.." 金元券+"..gold..(#drops>0 and (" 掉落："..table.concat(drops,"、")) or ""),"reward"); if onFinish then onFinish(true,"击败了"..(boss.name or "未知BOSS").."！") end else push((p.name or "玩家").."挑战世界BOSS【"..(boss.name or "未知BOSS").."】失败，再接再厉！","fail"); if onFinish then onFinish(false,"挑战"..(boss.name or "未知BOSS").."失败！") end end
    end)
    return true,""
end
return M

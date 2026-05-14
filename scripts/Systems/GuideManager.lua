-- GuideManager.lua - 新手引导系统
local PlayerData = require "Core.PlayerData"

local M = {}

M.GuideSteps = {
    { id = "guide_start", title = "欢迎来到修仙世界", desc = "欢迎来到问道修仙世界！\n你将从新手村开始你的修仙之旅。\n跟随指引一步步成为绝世强者！", icon = "🚪", priority = 0 },
    { id = "guide_move", title = "移动操作", desc = "点击地图任意位置即可移动角色。\n点击NPC可以进行对话和交互。\n点击传送阵可以前往其他地图。", icon = "👣", priority = 1 },
    { id = "guide_npc", title = "NPC交互", desc = "NPC头顶文字标识其功能：\n【商】商店 【锻】锻造 【技】技能 【道】刷道\n【活】活动 【灵】宠物 【宝】法宝 【饰】首饰\n【库】仓库 【副】副本 【仙】飞升 【镖】押镖\n【居】居所 【缘】月老 【娃】娃娃 【守】守护\n【婴】元婴 【掌】掌门 【殿】证道殿 【英】英雄会\n【护】守护神 【队】组队 【榜】排行 【悟】悟道\n【魂】神魂 【宝】宝石", icon = "💬", priority = 2 },
    { id = "guide_level", title = "等级提升", desc = "击杀野怪可获得经验值提升等级。\n每升1级获得5点属性点，可自由分配。\n达到10级可前往天墉城。", icon = "⭐", priority = 3 },
    { id = "guide_element", title = "五行门派", desc = "创建角色时选择五行门派：\n金——物理攻击\n木——生命回复\n水——法术攻击\n火——速度闪避\n土——防御反伤\n各门派有专属技能和相性加点。", icon = "🔥", priority = 4 },
    { id = "guide_skill", title = "技能系统", desc = "技能分为门派技能和宠物技能。\n在技能师傅处学习新技能。\n战斗中每个回合可选择使用技能攻击。", icon = "⚔️", priority = 5 },
    { id = "guide_equip", title = "装备锻造", desc = "在铁匠处可以打造、升级装备。\n装备有品质和等级要求。\n法宝和首饰可额外提供属性加成。\n宝石镶嵌可进一步提升装备属性。", icon = "🛡️", priority = 6 },
    { id = "guide_pet", title = "宠物培养", desc = "野外战斗可捕捉宠物。\n宠物可参与战斗辅助主人。\n宠物可通过进化、顿悟、幻化、天书等方式培养。\n宠物还能炼妖和强化。", icon = "🐾", priority = 7 },
    { id = "guide_daily", title = "日常活动", desc = "每天可完成以下活动获取大量奖励：\n师门任务（20级）——经验和门派贡献\n除暴（20级）——道行\n降妖（41级）——道行和装备\n伏魔（81级）——道行和高级装备\n八仙（60级）——铜钱\n通天塔（70级）——爬塔奖励", icon = "📋", priority = 8 },
    { id = "guide_daoxing", title = "刷道修行", desc = "刷道是问道的核心玩法之一。\n无次数限制，仅受活力值影响。\n每天前5次有双倍奖励。\n可自动刷道，轻松挂机升级道行。", icon = "☯️", priority = 9 },
    { id = "guide_guild", title = "帮派系统", desc = "加入帮派后可参与帮派任务。\n帮派巡逻、帮派讨伐可获得贡献。\n贡献可学习帮派技能提升属性。", icon = "🏰", priority = 10 },
    { id = "guide_arena", title = "竞技场", desc = "竞技场挑战NPC对手获取积分。\n积分可提升段位，赛季结束有奖励。\n连胜还有额外积分加成。", icon = "🏆", priority = 11 },
    { id = "guide_worldboss", title = "世界BOSS", desc = "每天固定时间刷新世界BOSS。\n在地图上找到BOSS点击即可进入战斗。\n击败BOSS可获得大量银元宝和稀有装备。", icon = "👹", priority = 12 },
    { id = "guide_marry", title = "结婚系统", desc = "60级后可在月老处缔结良缘。\n结婚后获得夫妻技能。\n亲密度越高夫妻技能效果越强。", icon = "💕", priority = 13 },
    { id = "guide_baby", title = "娃娃系统", desc = "70级后可领养娃娃。\n娃娃有品质区分（普通→传说）。\n出战娃娃可提供属性加成。", icon = "👶", priority = 14 },
    { id = "guide_guardian", title = "守护系统", desc = "45级后可招募守护者。\n守护者品质从凡品到仙品。\n战斗中守护者会助阵参战。", icon = "🛡️", priority = 15 },
    { id = "guide_soul", title = "神魂系统", desc = "60级后可修炼五行神魂。\n金神魂+攻击、木神魂+生命\n水神魂+法攻、火神魂+速度\n土神魂+防御\n神魂可升级和升星。", icon = "💫", priority = 16 },
    { id = "guide_wudao", title = "悟道系统", desc = "50级后可参悟天道。\n6个悟道阶段从初悟到超悟。\n每领悟一层获得永久属性加成。", icon = "🧘", priority = 17 },
    { id = "guide_ascend", title = "渡劫飞升", desc = "130级后可渡劫飞升仙界。\n渡劫需要承受天雷考验（真实战斗）。\n飞升后可修炼元婴，大幅提升实力。\n仙界有专属任务和神器。", icon = "☁️", priority = 18 },
    { id = "guide_house", title = "居所系统", desc = "在天墉城可购买房屋。\n草屋→小院→雅居→豪宅→庄园\n购买家具可增加居住舒适度。\n还可种植花草药材。", icon = "🏠", priority = 19 },
    { id = "guide_escort", title = "押镖系统", desc = "护送镖车前往目的地。\n路途中可能遇到山贼劫镖。\n击败山贼可获得银元宝奖励。", icon = "💰", priority = 20 },
    { id = "guide_storage", title = "仓库系统", desc = "钱大富处可存放物品。\n初始32格，可扩展至200格。\n存放物品不占背包空间。", icon = "📦", priority = 21 },
    { id = "guide_dungeon", title = "日常副本", desc = "每天可挑战4个副本：\n兰若寺（75级）\n黑风洞（85级）\n烈火涧（95级）\n镇邪冢（105级）\n通关可获得高级装备和材料。", icon = "🏯", priority = 22 },
    { id = "guide_leader", title = "掌门证道", desc = "80级可挑战本门掌门。\n70级后可挑战证道殿护法雕像。\n90级后可参加英雄会全服混战。\n60级后可争夺地图守护神。", icon = "👑", priority = 23 },
    { id = "guide_team", title = "组队系统", desc = "可组建最多5人队伍。\n组队战斗获得额外属性加成。\n队长可邀请和踢出队员。", icon = "👥", priority = 24 },
    { id = "guide_rank", title = "排行榜", desc = "百晓通记录着各路豪杰排名。\n等级榜、战力榜、道行榜、宠物榜\n帮派榜、竞技榜，六大榜单。\n努力上榜，名扬天下！", icon = "📊", priority = 25 },
    { id = "guide_fairy", title = "仙界系统", desc = "飞升后可进入仙界地图。\n完成仙务获取仙石和感悟。\n锻造仙器可大幅提升实力。\n仙界是修仙者的终极之地。", icon = "✨", priority = 26 },
    { id = "guide_gem", title = "宝石系统", desc = "40级后可镶嵌宝石到装备上。\n6种宝石：攻击、防御、生命、法攻、速度、暴击\n每个部位最多镶嵌3颗宝石。\n3颗同等级宝石可合成更高级宝石。", icon = "💎", priority = 27 },
}

function M.InitNewCharacter(p)
    if not p then return end
    p.guideData = p.guideData or {
        completedSteps = {},
        currentStep = "guide_start",
        guideEnabled = true,
        showOnLogin = true,
        unlockedFeatures = {},
        stage = "newbie",
    }
end

M.FeatureUnlocks = {
    skill={name="技能",level=3,guide="guide_skill"}, pet={name="宠物",level=5,guide="guide_pet"}, team={name="组队",level=10,guide="guide_team"},
    shop={name="商店",level=1,guide="guide_npc"}, forge={name="装备锻造",level=20,guide="guide_equip"}, daoxing={name="刷道",level=20,guide="guide_daoxing"},
    guardian={name="守护",level=45,guide="guide_guardian"}, wudao={name="悟道",level=50,guide="guide_wudao"}, guild={name="帮派",level=30,guide="guide_guild"},
    marry={name="结婚",level=60,guide="guide_marry"}, soul={name="神魂",level=60,guide="guide_soul"}, baby={name="娃娃",level=70,guide="guide_baby"},
    dungeon={name="日常副本",level=75,guide="guide_dungeon"}, leader={name="掌门证道",level=80,guide="guide_leader"}, ascend={name="渡劫飞升",level=130,guide="guide_ascend"},
    gem={name="宝石",level=40,guide="guide_gem"}, house={name="居所",level=50,guide="guide_house"}, escort={name="押镖",level=50,guide="guide_escort"},
}
M.Stages = { {id="newbie",level=1,name="新手村"}, {id="tiyong",level=10,name="天墉城入门"}, {id="growth",level=40,name="成长修行"}, {id="advanced",level=80,name="高阶道友"}, {id="ascend",level=130,name="飞升准备"} }
function M.GetStage(p) local st=M.Stages[1]; for _,s in ipairs(M.Stages) do if (p.level or 1)>=s.level then st=s end end; return st end
function M.IsFeatureUnlocked(p,key) local f=M.FeatureUnlocks[key]; return f and (p.level or 1)>=f.level or false end
function M.RefreshFeatureUnlocks(p) if not p then return {} end; M.InitNewCharacter(p); local newly={}; for k,f in pairs(M.FeatureUnlocks) do if M.IsFeatureUnlocked(p,k) and not p.guideData.unlockedFeatures[k] then p.guideData.unlockedFeatures[k]=true; table.insert(newly,{id=k,name=f.name,guide=f.guide}) end end; p.guideData.stage=M.GetStage(p).id; return newly end
function M.GetCurrentStep(p)
    if not p then return nil end
    M.InitNewCharacter(p)
    if not p.guideData.guideEnabled then return nil end
    M.RefreshFeatureUnlocks(p)
    for _, step in ipairs(M.GuideSteps) do
        local allowed = true
        for _, f in pairs(M.FeatureUnlocks) do if f.guide == step.id and (p.level or 1) < f.level then allowed = false end end
        if allowed and not p.guideData.completedSteps[step.id] then return step end
    end
    return nil
end

function M.CompleteStep(p, stepId)
    if not p then return end
    M.InitNewCharacter(p)
    p.guideData.completedSteps[stepId] = true
    p.guideData.currentStep = stepId
    M.RefreshFeatureUnlocks(p)
    PlayerData.Save()
end

function M.IsStepCompleted(p, stepId)
    if not p then return false end
    M.InitNewCharacter(p)
    return p.guideData.completedSteps and p.guideData.completedSteps[stepId] or false
end

function M.GetNextStep(p)
    if not p then return nil end
    M.InitNewCharacter(p)
    local steps = M.GuideSteps
    for _, step in ipairs(steps) do
        if not p.guideData.completedSteps[step.id] then
            return step
        end
    end
    return nil
end

function M.GetCompletedCount(p)
    if not p then return 0 end
    M.InitNewCharacter(p)
    local count = 0
    for _, _ in pairs(p.guideData.completedSteps or {}) do
        count = count + 1
    end
    return count
end

function M.GetTotalSteps()
    return #M.GuideSteps
end

function M.GetGuideProgress(p)
    if not p then return 0 end
    local completed = M.GetCompletedCount(p)
    local total = M.GetTotalSteps()
    if total == 0 then return 0 end
    return math.floor(completed / total * 100)
end

function M.ToggleGuide(p, enabled)
    if not p then return end
    M.InitNewCharacter(p)
    p.guideData.guideEnabled = enabled
    PlayerData.Save()
end

function M.GetInfo(p)
    if not p then return {} end
    M.InitNewCharacter(p)
    return p.guideData
end

function M.GetUnlockedFeatures(p) if not p then return {} end; M.RefreshFeatureUnlocks(p); return p.guideData.unlockedFeatures or {} end
function M.GetGuideByStage(p) local stage=M.GetStage(p); local list={}; for _,step in ipairs(M.GuideSteps) do table.insert(list,step) end; return stage,list end
function M.GetFeatureUnlockText(p) local arr=M.RefreshFeatureUnlocks(p); local out={}; for _,f in ipairs(arr) do table.insert(out,"功能开放："..f.name) end; return table.concat(out,"\n") end
return M

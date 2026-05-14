-- ============================================================================
-- TribulationManager.lua — 渡劫飞升系统
-- 功能：引路人/结婴 → 元婴/血婴状态管理 → 仙道难/正式飞升 → 宠物飞升
-- 关联系统：PlayerData, SaveSystem, QuestManager, InventoryManager, BattleManager, ActionClient
-- 1:1 还原问道端游渡劫飞升体系
-- ============================================================================

local M = {}
local PlayerData = require("Core.PlayerData")
local ActionClient = require("network.ActionClient")

-- ===== 配置常量 =====

local CONFIG = {
    -- 引路人/结婴任务
    guideMinLevel = 110,
    requireLevel100MasterQuest = true,
    requireStandardDao = true,
    guideBreakLevelLimit = 125,

    -- 仙道难任务
    infantLevelForTrial = 130,

    -- 最终材料（按版本配置，不自创固定值）
    finalMaterial = {
        itemId = "",          -- 端游：女娲石；手游：11 级雷极弧光
        itemLevel = 11,
        count = 1,
    },

    -- 奖励
    helperGoodwillReward = 1,
    bodyExpRewardGuide = 0,       -- 配置表字段
    expRewardAscension = 0,       -- 配置表字段

    -- 飞升后成长
    daoPointsPerLevel = 1,
    attributePointsPerLevel = 1,

    -- 光圈
    auraColorImmortal = "gold",
    auraColorDemon = "purple",
}

-- ===== 默认数据结构 =====

local function defaultAscensionState(playerId)
    return {
        playerId = playerId or "",
        stage = "none",                   -- none / guide / infant / immortal_trial / ascended
        guideCompleted = false,
        infantType = nil,                 -- nil / "yuan_ying" / "xue_ying"
        infantLevel = 0,
        activeForm = "body",              -- body / infant
        bodyLevelLimitBroken = false,
        ascended = false,
        pathType = nil,                   -- nil / "immortal" / "demon"
        auraColor = nil,                  -- nil / "gold" / "purple"
        daoPoints = 0,
        immortalPoints = 0,
        demonPoints = 0,
        attributeBonusPoints = 0,
    }
end

local function defaultGuideProgress(playerId)
    return {
        playerId = playerId or "",
        talkedTianji = false,
        talkedXiaoyao = false,
        talkedNanhua = false,
        petBattleWon = false,
        gotIceScale = false,
        gotFoxBlood = false,
        submittedFinalMaterial = false,
        selectedInfantType = nil,
    }
end

local function defaultTrialProgress(playerId)
    return {
        playerId = playerId or "",
        talkedNanhuaTown = false,
        perseveranceTrialDone = false,
        soulsReleased = false,
        wisdomTrialDone = false,
        consultedSpiritBeast = false,
        readyForAscension = false,
        ascensionOfficerBattleWon = false,
    }
end

-- ===== 初始化与持久化 =====

--- 确保玩家 tribulationData 存在（类似 MountManager.InitNewCharacter）
--- 数据统一存于 player.tribulationData，一个 SaveSystem Key
local function initPlayerTribulation(p)
    if not p then return end
    if p.tribulationData then return end  -- 已有数据，跳过
    p.tribulationData = {
        ascension = defaultAscensionState(p.role_id or p.id or ""),
        guide     = defaultGuideProgress(p.role_id or p.id or ""),
        trial     = defaultTrialProgress(p.role_id or p.id or ""),
        pet       = {},
        quests    = {},
    }
end

--- 从持久层加载渡劫数据到内存缓存
local function loadAscensionState(playerId)
    if not playerId or type(playerId) ~= "string" then
        return nil
    end

    local SaveSystem = require("SaveSystem")
    local data = nil

    -- 1. 尝试从 player 对象加载
    local pData = safePlayerData(playerId)
    if pData and pData.tribulationData then
        data = pData.tribulationData
    end

    -- 2. 从 SaveSystem 加载（覆盖 player 上的默认值）
    if SaveSystem then
        local saved = nil
        if SaveSystem.LoadPlayerData then
            local ok, result = pcall(SaveSystem.LoadPlayerData, playerId, "tribulationData")
            if ok then saved = result end
        elseif SaveSystem.Load then
            saved = SaveSystem.Load("tribulation", playerId)
        end
        if saved and type(saved) == "table" then
            data = saved
            -- 写回 player 对象
            if pData then
                pData.tribulationData = saved
            end
        end
    end

    -- 3. 填充内存缓存
    if data then
        _ascensionStates[playerId]    = data.ascension or defaultAscensionState(playerId)
        _guideProgress[playerId]     = data.guide     or defaultGuideProgress(playerId)
        _trialProgress[playerId]     = data.trial     or defaultTrialProgress(playerId)
        _petAscensionStates          = data.pet       or {}
        _questProgress[playerId]     = data.quests    or {}
        return data
    end

    -- 4. 无数据，创建默认
    if pData then
        initPlayerTribulation(pData)
    end
    _ascensionStates[playerId]    = defaultAscensionState(playerId)
    _guideProgress[playerId]     = defaultGuideProgress(playerId)
    _trialProgress[playerId]     = defaultTrialProgress(playerId)
    _questProgress[playerId]     = {}
    return nil
end

-- ===== 内部状态存储 =====

-- 渡劫飞升系统所有玩家数据存储在此模块实例中
-- 正式项目通过 SaveSystem 做持久化
local _ascensionStates = {}      -- playerId -> AscensionState
local _questProgress = {}        -- playerId -> { questId -> progress }
local _guideProgress = {}        -- playerId -> GuideQuestProgress
local _trialProgress = {}        -- playerId -> TrialQuestProgress
local _petAscensionStates = {}   -- petId -> PetAscensionState

-- ===== 内部工具 =====

--- 安全读取 PlayerData，nil 保护
local function safePlayerData(playerId)
    if type(playerId) ~= "string" or playerId == "" then
        return nil
    end
    local data = PlayerData and PlayerData.GetPlayerData and PlayerData.GetPlayerData(playerId)
    if not data or type(data) ~= "table" then
        return nil
    end
    return data
end

--- 确保玩家渡劫状态存在（先从持久层加载）
local function ensureAscensionState(playerId)
    if not playerId or type(playerId) ~= "string" then
        return nil
    end
    local state = _ascensionStates[playerId]
    if not state then
        -- 尝试从 player.tribulationData 同步
        local pData = safePlayerData(playerId)
        if pData and pData.tribulationData and pData.tribulationData.ascension then
            state = pData.tribulationData.ascension
            _ascensionStates[playerId] = state
        else
            -- 尝试从持久层完整加载
            local loaded = loadAscensionState(playerId)
            state = _ascensionStates[playerId]
            if not state then
                state = defaultAscensionState(playerId)
                _ascensionStates[playerId] = state
            end
        end
    end
    return state
end

--- 确保引路人进度存在
local function ensureGuideProgress(playerId)
    if not playerId or type(playerId) ~= "string" then
        return nil
    end
    local prog = _guideProgress[playerId]
    if not prog then
        local pData = safePlayerData(playerId)
        if pData and pData.tribulationData and pData.tribulationData.guide then
            prog = pData.tribulationData.guide
            _guideProgress[playerId] = prog
        else
            prog = defaultGuideProgress(playerId)
            _guideProgress[playerId] = prog
        end
    end
    return prog
end

--- 确保仙道难进度存在
local function ensureTrialProgress(playerId)
    if not playerId or type(playerId) ~= "string" then
        return nil
    end
    local prog = _trialProgress[playerId]
    if not prog then
        local pData = safePlayerData(playerId)
        if pData and pData.tribulationData and pData.tribulationData.trial then
            prog = pData.tribulationData.trial
            _trialProgress[playerId] = prog
        else
            prog = defaultTrialProgress(playerId)
            _trialProgress[playerId] = prog
        end
    end
    return prog
end

--- 确保 questProgress 表存在
local function ensureQuestProgress(playerId)
    if not playerId or type(playerId) ~= "string" then
        return nil
    end
    local p = _questProgress[playerId]
    if not p then
        p = {}
        _questProgress[playerId] = p
    end
    return p
end

--- 获取玩家等级，nil 保护
local function getPlayerLevel(playerId)
    local pd = safePlayerData(playerId)
    if not pd then
        return 0
    end
    return pd.level or 0
end

--- 获取玩家当前形态等级
local function getEffectiveLevel(playerId)
    local state = ensureAscensionState(playerId)
    if not state then
        return 0
    end
    if state.activeForm == "infant" then
        return state.infantLevel or 0
    end
    return getPlayerLevel(playerId)
end

--- 判断玩家等级上限是否已打破
--- @return number 等级上限（默认125，飞升后无上限以很大数表示）
local function getLevelCap(playerId)
    local state = ensureAscensionState(playerId)
    if not state then
        return 125
    end
    if state.bodyLevelLimitBroken or state.ascended then
        return 9999
    end
    if state.stage ~= "none" and state.stage ~= nil then
        -- 已完成引路人任务，突破125
        if state.guideCompleted then
            return 9999
        end
    end
    return 125
end

--- 同步渡劫状态到客户端
local function syncToClient(playerId)
    if not playerId or type(playerId) ~= "string" then
        return
    end
    local state = _ascensionStates[playerId]
    if not state then
        return
    end
    local ok, err = pcall(ActionClient.SendMessage, {
        playerId = playerId,
        messageType = "tribulation_sync",
        data = {
            stage = state.stage,
            guideCompleted = state.guideCompleted,
            infantType = state.infantType,
            infantLevel = state.infantLevel,
            activeForm = state.activeForm,
            bodyLevelLimitBroken = state.bodyLevelLimitBroken,
            ascended = state.ascended,
            pathType = state.pathType,
            auraColor = state.auraColor,
            daoPoints = state.daoPoints,
            immortalPoints = state.immortalPoints,
            demonPoints = state.demonPoints,
            attributeBonusPoints = state.attributeBonusPoints,
            levelCap = getLevelCap(playerId),
        }
    })
    if not ok then
        -- 静默失败，下次再同步
    end
end

--- 统一保存渡劫数据到持久层（写穿透）
--- 先写回 player 对象 → 再写 SaveSystem
local function saveState(playerId)
    if not playerId or type(playerId) ~= "string" then
        return
    end

    -- 1. 从内存缓存写回 player.tribulationData
    local pData = safePlayerData(playerId)
    if pData then
        initPlayerTribulation(pData)
        local td = pData.tribulationData

        if _ascensionStates[playerId] then
            td.ascension = _ascensionStates[playerId]
        end
        if _guideProgress[playerId] then
            td.guide = _guideProgress[playerId]
        end
        if _trialProgress[playerId] then
            td.trial = _trialProgress[playerId]
        end
        if next(_petAscensionStates) then
            td.pet = _petAscensionStates
        end
        if _questProgress[playerId] and next(_questProgress[playerId]) then
            td.quests = _questProgress[playerId]
        end
    end

    -- 2. 写入 SaveSystem（兼容 ShenHunManager 风格的 fallback）
    local SaveSystem = require("SaveSystem")
    if SaveSystem and SaveSystem.SavePlayerData then
        pcall(SaveSystem.SavePlayerData, playerId, "tribulationData",
              pData and pData.tribulationData or _ascensionStates[playerId])
    elseif SaveSystem and SaveSystem.Save then
        pcall(SaveSystem.Save, "tribulation", playerId,
              pData and pData.tribulationData or _ascensionStates[playerId])
    end
end

-- ================================================================
-- 公开 API：条件检查
-- ================================================================

--- 检查能否开始引路人任务
function M.CanStartGuideQuest(playerId)
    if type(playerId) ~= "string" or playerId == "" then
        return false, "参数错误"
    end
    local state = ensureAscensionState(playerId)
    if not state then
        return false, "玩家状态读取失败"
    end
    if state.guideCompleted then
        return false, "已结婴，不可重复完成引路人任务"
    end
    if state.stage ~= "none" then
        return false, "引路人任务已在进行中"
    end
    local level = getPlayerLevel(playerId)
    if level < CONFIG.guideMinLevel then
        return false, string.format("需要达到 %d 级才能开始引路人任务", CONFIG.guideMinLevel)
    end
    return true, nil
end

--- 检查是否已完成 100 级拜师任务
function M.HasCompletedLevel100MasterQuest(playerId)
    if type(playerId) ~= "string" or playerId == "" then
        return false
    end
    if not CONFIG.requireLevel100MasterQuest then
        return true
    end
    local data = safePlayerData(playerId)
    if not data then
        return false
    end
    local qm = require("QuestManager")
    local questId = data.classMasterQuestId or "class_master_quest_100"
    if qm and qm.IsQuestCompleted then
        return qm.IsQuestCompleted(playerId, questId) == true
    end
    -- 兼容：如果 QuestManager 不可用，检查玩家数据中的标记
    local flag = data.completedClassMasterQuest
    return flag == true
end

--- 检查标准道行是否达标
function M.CheckStandardDao(playerId)
    if type(playerId) ~= "string" or playerId == "" then
        return false, "参数错误"
    end
    if not CONFIG.requireStandardDao then
        return true, nil
    end
    local pd = safePlayerData(playerId)
    if not pd then
        return false, "无法读取玩家数据"
    end
    local dao = pd.dao or pd.tao or 0
    local level = pd.level or 0
    -- 标准道行基准公式参考问道端游：等级*等级*等级*0.29/360
    local standardDao = level * level * level * 0.29 / 360
    if dao < standardDao then
        return false, "道行不足，需要达到标准道行"
    end
    return true, nil
end

--- 检查能否选择元婴/血婴
function M.CanSelectInfant(playerId)
    if type(playerId) ~= "string" or playerId == "" then
        return false, "参数错误"
    end
    local state = ensureAscensionState(playerId)
    if not state then
        return false, "玩家状态读取失败"
    end
    if state.guideCompleted then
        return false, "已结婴，不可再次选择"
    end
    if state.infantType then
        return false, "已选择元婴/血婴"
    end
    local gp = ensureGuideProgress(playerId)
    if not gp then
        return false, "引路人任务进度读取失败"
    end
    if not gp.submittedFinalMaterial then
        return false, "尚未提交最终材料，不能选择元婴/血婴"
    end
    return true, nil
end

--- 检查能否开始仙道难任务
function M.CanStartImmortalTrial(playerId)
    if type(playerId) ~= "string" or playerId == "" then
        return false, "参数错误"
    end
    local state = ensureAscensionState(playerId)
    if not state then
        return false, "玩家状态读取失败"
    end
    if not state.guideCompleted then
        return false, "未完成结婴任务，不能接取仙道难"
    end
    if state.ascended then
        return false, "已飞升"
    end
    if state.stage ~= "infant" and state.stage ~= "immortal_trial" then
        -- 可能是已飞升或状态异常
        if state.stage ~= "immortal_trial" then
            -- 没有处于正确阶段则拒绝
        end
    end
    if (state.infantLevel or 0) < CONFIG.infantLevelForTrial then
        return false, string.format("元婴/血婴等级需要达到 %d 级", CONFIG.infantLevelForTrial)
    end
    return true, nil
end

--- 检查能否更换元婴/血婴（已领取仙道难后不可更换）
function M.CanChangeInfantType(playerId)
    if type(playerId) ~= "string" or playerId == "" then
        return false, "参数错误"
    end
    local state = ensureAscensionState(playerId)
    if not state then
        return false, "玩家状态读取失败"
    end
    if state.stage == "immortal_trial" then
        return false, "已领取仙道难任务，不可再更换元婴/血婴"
    end
    if not state.infantType then
        return false, "尚未选择元婴/血婴"
    end
    if state.guideCompleted then
        -- 默认结婴后未接仙道难前允许更换
        return true, nil
    end
    return false, "尚未完成结婴"
end

--- 检查能否开启宠物飞升
function M.CanStartPetAscension(playerId, petId)
    if type(playerId) ~= "string" or playerId == "" then
        return false, "参数错误"
    end
    if not petId or type(petId) ~= "string" then
        return false, "宠物参数错误"
    end
    local state = ensureAscensionState(playerId)
    if not state then
        return false, "玩家状态读取失败"
    end
    if not state.ascended then
        return false, "人物尚未飞升，不能开启宠物飞升"
    end
    local petState = _petAscensionStates[petId]
    if petState and petState.ascended then
        return false, "该宠物已飞升"
    end
    return true, nil
end

-- ================================================================
-- 公开 API：引路人 / 结婴任务流程
-- ================================================================

--- 开始引路人任务（与天机老人对话触发）
function M.StartGuideQuest(playerId)
    local can, reason = M.CanStartGuideQuest(playerId)
    if not can then
        return false, reason or "条件不满足"
    end
    local state = ensureAscensionState(playerId)
    if not state then
        return false, "状态初始化失败"
    end
    state.stage = "guide"
    local gp = ensureGuideProgress(playerId)
    if not gp then
        return false, "进度初始化失败"
    end
    gp.talkedTianji = true
    local qm = require("QuestManager")
    if qm and qm.AcceptQuest then
        pcall(qm.AcceptQuest, playerId, "ascension_guide")
    end
    saveState(playerId)
    syncToClient(playerId)
    return true, nil
end

--- 与逍遥仙对话
function M.TalkXiaoyaoImmortal(playerId)
    if type(playerId) ~= "string" or playerId == "" then
        return false, "参数错误"
    end
    local state = ensureAscensionState(playerId)
    if not state then
        return false, "状态读取失败"
    end
    local gp = ensureGuideProgress(playerId)
    if not gp then
        return false, "进度读取失败"
    end
    if not gp.talkedTianji then
        return false, "请先与天机老人对话"
    end
    gp.talkedXiaoyao = true
    saveState(playerId)
    return true, nil
end

--- 与南华真人对话（结婴之路）
function M.TalkNanhuaRealman(playerId)
    if type(playerId) ~= "string" or playerId == "" then
        return false, "参数错误"
    end
    local state = ensureAscensionState(playerId)
    if not state then
        return false, "状态读取失败"
    end
    local gp = ensureGuideProgress(playerId)
    if not gp then
        return false, "进度读取失败"
    end
    if not gp.talkedXiaoyao then
        return false, "请先与逍遥仙对话"
    end
    gp.talkedNanhua = true
    saveState(playerId)
    return true, nil
end

--- 通用战斗启动辅助（用 PlayerData 当前玩家构建队伍）
local function BuildPlayerTeam()
    local p = PlayerData.GetPlayer()
    if not p then return nil end
    local SkillSystem = require("Systems.SkillSystem")
    local unit = {
        id = "player_" .. (p.name or ""), name = p.name or "玩家",
        level = p.level or 1, element = p.element or "gold",
        isPlayer = true, isPet = false,
        maxHp = p.maxHp or 1000, maxMp = p.maxMp or 500,
        hp = p.hp or p.maxHp or 1000, mp = p.mp or 500,
        attack = p.attack or 50, defense = p.defense or 30,
        magicAtk = p.magicAtk or 50, magicDef = p.magicDef or 30,
        speed = p.speed or 30, agility = p.agility or 10,
        critRate = p.critRate or 0.05, critDmg = p.critDmg or 1.5,
        skills = SkillSystem.BuildBattleSkills(p, p.element),
        buffs = {}, alive = true, defending = false,
    }
    local PetManager = require("Systems.PetManager")
    local team = { unit }
    local petUnit = PetManager.GetActivePetBattleUnit()
    if petUnit then table.insert(team, petUnit) end
    return team
end

--- 通用敌人构建辅助
local function BuildEnemyUnits(npcId, count)
    local monsters = {}
    local MonsterData = require("Battle.MonsterData")
    count = count or 1
    for i = 1, count do
        local mob = MonsterData.CreateMonster(npcId, 110)
        if mob then
            mob.name = mob.name or npcId
            table.insert(monsters, mob)
        end
    end
    if #monsters == 0 then
        -- 降级：建一个默认怪物
        table.insert(monsters, {
            id = npcId, name = "天劫守卫", level = 110,
            maxHp = 5000, hp = 5000, attack = 300, defense = 200,
            speed = 50, maxMp = 500, mp = 500,
            magicAtk = 200, magicDef = 150,
            critRate = 0.05, critDmg = 1.5,
            buffs = {}, alive = true, defending = false,
        })
    end
    return monsters
end

--- 开始真人宠物战
function M.StartRealmanPetBattle(playerId)
    if type(playerId) ~= "string" or playerId == "" then
        return false, "参数错误"
    end
    local gp = ensureGuideProgress(playerId)
    if not gp then
        return false, "进度读取失败"
    end
    if not gp.talkedNanhua then
        return false, "请先与南华真人对话"
    end
    if gp.petBattleWon then
        return false, "真人宠物战已完成"
    end
    local team = BuildPlayerTeam()
    if not team then return false, "玩家数据缺失" end
    local enemies = BuildEnemyUnits("nanhua_realman", 3)
    local bm = require("Battle.BattleManager")
    if bm and bm.StartBattle then
        local ok, err = pcall(bm.StartBattle, team, enemies, "wuliang_mountain", "ascension_pet")
        if not ok then
            return false, "战斗启动失败：" .. tostring(err)
        end
        if bm.AddOnFinish then
            bm.AddOnFinish(function(isVictory)
                M.CompleteRealmanPetBattle(playerId, { won = isVictory })
            end)
        end
        return true, "战斗已开始"
    end
    return false, "战斗系统不可用"
end

--- 完成真人宠物战
function M.CompleteRealmanPetBattle(playerId, battleResult)
    if type(playerId) ~= "string" or playerId == "" then
        return false, "参数错误"
    end
    if not battleResult or type(battleResult) ~= "table" then
        return false, "战斗结果无效"
    end
    local gp = ensureGuideProgress(playerId)
    if not gp then
        return false, "进度读取失败"
    end
    local won = battleResult.won
    if won ~= true then
        return false, "战斗未胜利"
    end
    gp.petBattleWon = true
    saveState(playerId)
    return true, nil
end

--- 开始冰晶龙鳞兽战斗（获取无暇冰晶鳞/麟）
function M.StartIceScaleBattle(playerId)
    if type(playerId) ~= "string" or playerId == "" then
        return false, "参数错误"
    end
    local gp = ensureGuideProgress(playerId)
    if not gp then
        return false, "进度读取失败"
    end
    if not gp.petBattleWon then
        return false, "请先完成真人宠物战"
    end
    if gp.gotIceScale then
        return false, "已获得无暇冰晶鳞"
    end
    local team = BuildPlayerTeam()
    if not team then return false, "玩家数据缺失" end
    local enemies = BuildEnemyUnits("ascension_boss_ice_dragon", 3)
    local bm = require("Battle.BattleManager")
    if bm and bm.StartBattle then
        local ok, err = pcall(bm.StartBattle, team, enemies, "wuliang_mountain", "ascension_material")
        if not ok then
            return false, "战斗启动失败：" .. tostring(err)
        end
        if bm.AddOnFinish then
            bm.AddOnFinish(function(isVictory)
                M.CompleteIceScaleBattle(playerId, { won = isVictory })
            end)
        end
        return true, "战斗已开始"
    end
    return false, "战斗系统不可用"
end

--- 完成冰晶龙鳞兽战斗
function M.CompleteIceScaleBattle(playerId, battleResult)
    if type(playerId) ~= "string" or playerId == "" then
        return false, "参数错误"
    end
    if not battleResult or type(battleResult) ~= "table" then
        return false, "战斗结果无效"
    end
    local gp = ensureGuideProgress(playerId)
    if not gp then
        return false, "进度读取失败"
    end
    local won = battleResult.won
    if won ~= true then
        return false, "战斗未胜利"
    end
    gp.gotIceScale = true
    saveState(playerId)
    return true, nil
end

--- 开始冰原雪狐战斗（获取纯洁之血）
function M.StartFoxBloodBattle(playerId)
    if type(playerId) ~= "string" or playerId == "" then
        return false, "参数错误"
    end
    local gp = ensureGuideProgress(playerId)
    if not gp then
        return false, "进度读取失败"
    end
    if not gp.gotIceScale then
        return false, "请先获得无暇冰晶鳞"
    end
    if gp.gotFoxBlood then
        return false, "已获得纯洁之血"
    end
    local team = BuildPlayerTeam()
    if not team then return false, "玩家数据缺失" end
    local enemies = BuildEnemyUnits("ascension_boss_fox", 9)  -- 9个剑魂
    -- 给敌人标记脚底光圈标记
    for i, e in ipairs(enemies) do
        e.glowingSwordSoul = (i == 1 or i == 4 or i == 7)  -- 有些有光圈
        e.requiredTarget = true  -- 标记为必须攻击目标
    end
    local bm = require("Battle.BattleManager")
    if bm and bm.StartBattle then
        local ok, err = pcall(bm.StartBattle, team, enemies, "fox_forest", "ascension_material")
        if not ok then
            return false, "战斗启动失败：" .. tostring(err)
        end
        if bm.AddOnFinish then
            bm.AddOnFinish(function(isVictory)
                M.CompleteFoxBloodBattle(playerId, { won = isVictory })
            end)
        end
        return true, "战斗已开始"
    end
    return false, "战斗系统不可用"
end

--- 完成冰原雪狐战斗
function M.CompleteFoxBloodBattle(playerId, battleResult)
    if type(playerId) ~= "string" or playerId == "" then
        return false, "参数错误"
    end
    if not battleResult or type(battleResult) ~= "table" then
        return false, "战斗结果无效"
    end
    local gp = ensureGuideProgress(playerId)
    if not gp then
        return false, "进度读取失败"
    end
    local won = battleResult.won
    if won ~= true then
        return false, "战斗未胜利"
    end
    gp.gotFoxBlood = true
    saveState(playerId)
    return true, nil
end

--- 提交最终材料
function M.SubmitFinalMaterial(playerId, itemId, count)
    if type(playerId) ~= "string" or playerId == "" then
        return false, "参数错误"
    end
    local gp = ensureGuideProgress(playerId)
    if not gp then
        return false, "进度读取失败"
    end
    if not gp.gotFoxBlood then
        return false, "请先获得纯洁之血"
    end
    if gp.submittedFinalMaterial then
        return false, "已提交最终材料"
    end
    local im = require("InventoryManager")
    if not im or not im.HasItem then
        return false, "背包系统不可用"
    end
    local hasItem = pcall(im.HasItem, playerId, itemId, count or CONFIG.finalMaterial.count)
    if not hasItem then
        return false, "背包中没有足够的材料"
    end
    local removed = pcall(im.RemoveItem, playerId, itemId, count or CONFIG.finalMaterial.count)
    if not removed then
        return false, "扣减材料失败"
    end
    gp.submittedFinalMaterial = true
    saveState(playerId)
    return true, nil
end

--- 选择元婴或血婴
function M.SelectInfantType(playerId, infantType)
    if type(playerId) ~= "string" or playerId == "" then
        return false, "参数错误"
    end
    if infantType ~= "yuan_ying" and infantType ~= "xue_ying" then
        return false, "无效类型，须为 yuan_ying 或 xue_ying"
    end
    local can, reason = M.CanSelectInfant(playerId)
    if not can then
        return false, reason or "条件不满足"
    end
    local state = ensureAscensionState(playerId)
    if not state then
        return false, "状态读取失败"
    end
    local gp = ensureGuideProgress(playerId)
    if not gp then
        return false, "进度读取失败"
    end
    state.infantType = infantType
    state.infantLevel = 0
    state.activeForm = "infant"
    state.bodyLevelLimitBroken = true
    -- 根据元婴/血婴决定飞升后的仙魔路线
    -- 力/法选血婴→魔路线；敏/体选元婴→仙路线（参考设计文档建议）
    -- 这里只记录选择，具体路径在正式飞升时确定
    state.stage = "infant"
    gp.selectedInfantType = infantType
    saveState(playerId)
    syncToClient(playerId)
    return true, nil
end

-- ================================================================
-- 公开 API：引路人任务完成
-- ================================================================

--- 完成引路人/结婴任务
function M.CompleteGuideQuest(playerId)
    if type(playerId) ~= "string" or playerId == "" then
        return false, "参数错误"
    end
    local state = ensureAscensionState(playerId)
    if not state then
        return false, "状态读取失败"
    end
    local gp = ensureGuideProgress(playerId)
    if not gp then
        return false, "进度读取失败"
    end
    if not gp.selectedInfantType then
        return false, "尚未选择元婴/血婴"
    end
    state.guideCompleted = true
    state.stage = "infant"
    -- 发放真身经验
    local exp = CONFIG.bodyExpRewardGuide
    if exp and exp > 0 then
        local data = safePlayerData(playerId)
        if data then
            data.exp = (data.exp or 0) + exp
        end
    end
    local qm = require("QuestManager")
    if qm and qm.CompleteQuest then
        pcall(qm.CompleteQuest, playerId, "ascension_guide")
    end
    saveState(playerId)
    syncToClient(playerId)
    return true, nil
end

-- ================================================================
-- 公开 API：元婴 / 血婴状态
-- ================================================================

--- 获取玩家渡劫状态
function M.GetAscensionState(playerId)
    if type(playerId) ~= "string" or playerId == "" then
        return nil
    end
    return ensureAscensionState(playerId)
end

--- 切换当前形态（人物/元婴血婴）
function M.SwitchActiveForm(playerId, formType)
    if type(playerId) ~= "string" or playerId == "" then
        return false, "参数错误"
    end
    if formType ~= "body" and formType ~= "infant" then
        return false, "无效形态，须为 body 或 infant"
    end
    local state = ensureAscensionState(playerId)
    if not state then
        return false, "状态读取失败"
    end
    if not state.guideCompleted and not state.infantType then
        return false, "尚未完成结婴，无法切换形态"
    end
    if formType == state.activeForm then
        return false, "已经是当前形态"
    end
    state.activeForm = formType
    saveState(playerId)
    syncToClient(playerId)
    return true, "已切换至 " .. (formType == "body" and "人物形态" or "元婴/血婴形态")
end

--- 获取元婴/血婴属性（基于真身属性按元婴血婴规则缩放）
function M.GetInfantAttributes(playerId)
    if type(playerId) ~= "string" or playerId == "" then
        return nil
    end
    local state = ensureAscensionState(playerId)
    if not state or not state.infantType then
        return nil
    end
    local pd = safePlayerData(playerId)
    if not pd then
        return nil
    end
    local infantType = state.infantType
    local infantLevel = state.infantLevel or 0
    -- 元婴/血婴属性基于真身按一定比例继承
    local ratio = 0.8
    local attr = {
        level = infantLevel,
        hp = math.floor((pd.maxHp or 1000) * ratio),
        mp = math.floor((pd.maxMp or 500) * ratio),
        speed = math.floor((pd.speed or 100) * ratio),
        attack = math.floor((pd.attack or 100) * ratio),
        defense = math.floor((pd.defense or 100) * ratio),
        -- 元婴倾向防御/敏捷，血婴倾向攻击/法力
        bonusAttack = 0,
        bonusDefense = 0,
        bonusSpeed = 0,
    }
    if infantType == "yuan_ying" then
        attr.bonusDefense = math.floor(attr.defense * 0.15)
        attr.bonusSpeed = math.floor(attr.speed * 0.1)
    elseif infantType == "xue_ying" then
        attr.bonusAttack = math.floor(attr.attack * 0.15)
    end
    return attr
end

--- 同步飞升面板数据到客户端
function M.SyncAscensionPanel(playerId)
    if type(playerId) ~= "string" or playerId == "" then
        return
    end
    local state = ensureAscensionState(playerId)
    if not state then
        return
    end
    syncToClient(playerId)
end

--- 检查是否已启用元婴/血婴按钮
function M.IsInfantButtonEnabled(playerId)
    if type(playerId) ~= "string" or playerId == "" then
        return false
    end
    local state = ensureAscensionState(playerId)
    if not state then
        return false
    end
    return state.infantType ~= nil
end

-- ================================================================
-- 公开 API：仙道难 / 正式飞升
-- ================================================================

--- 开始仙道难任务（无名小镇南华真人）
function M.StartImmortalTrial(playerId)
    local can, reason = M.CanStartImmortalTrial(playerId)
    if not can then
        return false, reason or "条件不满足"
    end
    local state = ensureAscensionState(playerId)
    if not state then
        return false, "状态读取失败"
    end
    state.stage = "immortal_trial"
    local tp = ensureTrialProgress(playerId)
    if not tp then
        return false, "进度初始化失败"
    end
    tp.talkedNanhuaTown = true
    local qm = require("QuestManager")
    if qm and qm.AcceptQuest then
        pcall(qm.AcceptQuest, playerId, "ascension_xiandao_nan")
    end
    saveState(playerId)
    syncToClient(playerId)
    return true, nil
end

--- 无名小镇与南华真人对话
function M.TalkNanhuaAtNamelessTown(playerId)
    if type(playerId) ~= "string" or playerId == "" then
        return false, "参数错误"
    end
    local tp = ensureTrialProgress(playerId)
    if not tp then
        return false, "进度读取失败"
    end
    if tp.talkedNanhuaTown then
        return false, "已与南华真人对话"
    end
    local state = ensureAscensionState(playerId)
    if not state then
        return false, "状态读取失败"
    end
    if state.stage ~= "immortal_trial" then
        return false, "尚未开始仙道难任务"
    end
    tp.talkedNanhuaTown = true
    saveState(playerId)
    return true, nil
end

--- 开始毅力考验（超度绝仙阵亡魂）
function M.StartPerseveranceTrial(playerId)
    if type(playerId) ~= "string" or playerId == "" then
        return false, "参数错误"
    end
    local tp = ensureTrialProgress(playerId)
    if not tp then
        return false, "进度读取失败"
    end
    if not tp.talkedNanhuaTown then
        return false, "请先与南华真人对话"
    end
    if tp.perseveranceTrialDone then
        return false, "毅力考验已完成"
    end
    local team = BuildPlayerTeam()
    if not team then return false, "玩家数据缺失" end
    local enemies = BuildEnemyUnits("juexian_soul", 5)
    for i, e in ipairs(enemies) do
        e.undead = true  -- 亡灵标记，需要全部超度才胜利
    end
    local bm = require("Battle.BattleManager")
    if bm and bm.StartBattle then
        local ok, err = pcall(bm.StartBattle, team, enemies, "juexian_array", "ascension_trial")
        if not ok then
            return false, "战斗启动失败：" .. tostring(err)
        end
        if bm.AddOnFinish then
            bm.AddOnFinish(function(isVictory)
                M.ReleaseJuexianSouls(playerId, { won = isVictory })
            end)
        end
        return true, "战斗已开始"
    end
    return false, "战斗系统不可用"
end

--- 超度绝仙阵亡魂完成
function M.ReleaseJuexianSouls(playerId, battleResult)
    if type(playerId) ~= "string" or playerId == "" then
        return false, "参数错误"
    end
    if not battleResult or type(battleResult) ~= "table" then
        return false, "战斗结果无效"
    end
    local tp = ensureTrialProgress(playerId)
    if not tp then
        return false, "进度读取失败"
    end
    local won = battleResult.won
    if won ~= true then
        return false, "战斗未胜利"
    end
    tp.soulsReleased = true
    tp.perseveranceTrialDone = true
    saveState(playerId)
    return true, nil
end

--- 开始悟性考验（蓬莱岛向灵兽请教）
function M.StartWisdomTrial(playerId)
    if type(playerId) ~= "string" or playerId == "" then
        return false, "参数错误"
    end
    local tp = ensureTrialProgress(playerId)
    if not tp then
        return false, "进度读取失败"
    end
    if not tp.perseveranceTrialDone then
        return false, "请先完成毅力考验"
    end
    if tp.wisdomTrialDone then
        return false, "悟性考验已完成"
    end
    -- 向灵兽请教，触发剧情
    tp.consultedSpiritBeast = true
    tp.wisdomTrialDone = true
    saveState(playerId)
    return true, nil
end

--- 蓬莱岛向灵兽请教
function M.ConsultPenglaiSpiritBeast(playerId)
    -- 这是悟性考验中的具体步骤，与StartWisdomTrial功能相同
    return M.StartWisdomTrial(playerId)
end

--- 准备正式飞升
function M.PrepareAscension(playerId)
    if type(playerId) ~= "string" or playerId == "" then
        return false, "参数错误"
    end
    local tp = ensureTrialProgress(playerId)
    if not tp then
        return false, "进度读取失败"
    end
    if not tp.wisdomTrialDone then
        return false, "请先完成悟性考验"
    end
    tp.readyForAscension = true
    saveState(playerId)
    return true, nil
end

--- 开始飞升仙官战斗
function M.StartAscensionOfficerBattle(playerId)
    if type(playerId) ~= "string" or playerId == "" then
        return false, "参数错误"
    end
    local tp = ensureTrialProgress(playerId)
    if not tp then
        return false, "进度读取失败"
    end
    if not tp.readyForAscension then
        return false, "尚未准备正式飞升"
    end
    if tp.ascensionOfficerBattleWon then
        return false, "飞升仙官战斗已完成"
    end
    local team = BuildPlayerTeam()
    if not team then return false, "玩家数据缺失" end
    local enemies = BuildEnemyUnits("ascension_officer_guard", 3)
    local bm = require("Battle.BattleManager")
    if bm and bm.StartBattle then
        local ok, err = pcall(bm.StartBattle, team, enemies, "kunlun_mountain", "ascension_final")
        if not ok then
            return false, "战斗启动失败：" .. tostring(err)
        end
        if bm.AddOnFinish then
            bm.AddOnFinish(function(isVictory)
                M.CompleteAscensionOfficerBattle(playerId, { won = isVictory })
            end)
        end
        return true, "战斗已开始"
    end
    return false, "战斗系统不可用"
end

--- 完成飞升仙官战斗
function M.CompleteAscensionOfficerBattle(playerId, battleResult)
    if type(playerId) ~= "string" or playerId == "" then
        return false, "参数错误"
    end
    if not battleResult or type(battleResult) ~= "table" then
        return false, "战斗结果无效"
    end
    local tp = ensureTrialProgress(playerId)
    if not tp then
        return false, "进度读取失败"
    end
    local won = battleResult.won
    if won ~= true then
        return false, "战斗未胜利"
    end
    tp.ascensionOfficerBattleWon = true
    saveState(playerId)
    return true, nil
end

--- 完成正式飞升
function M.CompleteAscension(playerId)
    if type(playerId) ~= "string" or playerId == "" then
        return false, "参数错误"
    end
    local state = ensureAscensionState(playerId)
    if not state then
        return false, "状态读取失败"
    end
    local tp = ensureTrialProgress(playerId)
    if not tp then
        return false, "进度读取失败"
    end
    if not tp.ascensionOfficerBattleWon then
        return false, "尚未战胜飞升仙官"
    end
    state.ascended = true
    state.stage = "ascended"
    -- 确定仙魔路线
    if state.infantType == "xue_ying" then
        state.pathType = "demon"
        state.auraColor = CONFIG.auraColorDemon  -- 紫色光圈
    else
        state.pathType = "immortal"
        state.auraColor = CONFIG.auraColorImmortal  -- 金色光圈
    end
    -- 发放飞升经验
    local exp = CONFIG.expRewardAscension
    if exp and exp > 0 then
        local data = safePlayerData(playerId)
        if data then
            data.exp = (data.exp or 0) + exp
        end
    end
    local qm = require("QuestManager")
    if qm and qm.CompleteQuest then
        pcall(qm.CompleteQuest, playerId, "ascension_xiandao_nan")
    end
    saveState(playerId)
    syncToClient(playerId)
    return true, nil
end

-- ================================================================
-- 公开 API：飞升后成长
-- ================================================================

--- 升级时增加修道点
function M.AddDaoPointOnLevelUp(playerId)
    if type(playerId) ~= "string" or playerId == "" then
        return false, "参数错误"
    end
    local state = ensureAscensionState(playerId)
    if not state then
        return false, "状态读取失败"
    end
    if not state.ascended then
        return false, "未飞升"
    end
    state.daoPoints = (state.daoPoints or 0) + CONFIG.daoPointsPerLevel
    saveState(playerId)
    syncToClient(playerId)
    return true, nil
end

--- 升级时增加额外属性点
function M.AddAscensionAttributePoint(playerId)
    if type(playerId) ~= "string" or playerId == "" then
        return false, "参数错误"
    end
    local state = ensureAscensionState(playerId)
    if not state then
        return false, "状态读取失败"
    end
    if not state.ascended then
        return false, "未飞升"
    end
    state.attributeBonusPoints = (state.attributeBonusPoints or 0) + CONFIG.attributePointsPerLevel
    -- 同时自动增加 1 点仙/魔属性点（设计文档：系统自动增加 1 点仙/魔属性点）
    if state.pathType == "immortal" then
        state.immortalPoints = (state.immortalPoints or 0) + 1
    elseif state.pathType == "demon" then
        state.demonPoints = (state.demonPoints or 0) + 1
    end
    saveState(playerId)
    syncToClient(playerId)
    return true, nil
end

--- 分配修道点到仙道或魔道上
function M.AllocateDaoPoint(playerId, pathType, points)
    if type(playerId) ~= "string" or playerId == "" then
        return false, "参数错误"
    end
    if pathType ~= "immortal" and pathType ~= "demon" then
        return false, "分配目标无效，须为 immortal 或 demon"
    end
    local state = ensureAscensionState(playerId)
    if not state then
        return false, "状态读取失败"
    end
    if not state.ascended then
        return false, "未飞升"
    end
    points = points or 1
    if type(points) ~= "number" or points <= 0 then
        return false, "分配点数必须为正整数"
    end
    local available = state.daoPoints or 0
    if points > available then
        return false, string.format("修道点不足，当前有 %d 点", available)
    end
    state.daoPoints = available - points
    if pathType == "immortal" then
        state.immortalPoints = (state.immortalPoints or 0) + points
    else
        state.demonPoints = (state.demonPoints or 0) + points
    end
    saveState(playerId)
    syncToClient(playerId)
    return true, nil
end

--- 获取光圈颜色
function M.GetAuraColor(playerId)
    if type(playerId) ~= "string" or playerId == "" then
        return nil
    end
    local state = _ascensionStates[playerId]
    if not state then
        return nil
    end
    return state.auraColor
end

--- 同步光圈到场景
function M.SyncAuraToScene(playerId)
    if type(playerId) ~= "string" or playerId == "" then
        return
    end
    local auraColor = M.GetAuraColor(playerId)
    if not auraColor then
        return
    end
    local ok, err = pcall(ActionClient.SendMessage, {
        playerId = playerId,
        messageType = "aura_sync",
        data = {
            auraColor = auraColor,
            pathType = _ascensionStates[playerId] and _ascensionStates[playerId].pathType or nil,
        }
    })
    if not ok then
        -- 静默失败
    end
end

-- ================================================================
-- 公开 API：帮助奖励
-- ================================================================

--- 为帮助者发放好心值奖励
function M.RewardHelpersGoodwill(battleId, leaderId, helperIds)
    if type(battleId) ~= "string" or battleId == "" then
        return false, "参数错误"
    end
    if not helperIds or type(helperIds) ~= "table" then
        return false, "帮助者列表无效"
    end
    if #helperIds == 0 then
        return true, "无帮助者"
    end
    for _, helperId in ipairs(helperIds) do
        local ok, cond = M.CheckHelperRewardCondition(leaderId, helperId, {})
        if ok then
            local data = safePlayerData(helperId)
            if data then
                data.goodwill = (data.goodwill or 0) + CONFIG.helperGoodwillReward
            end
        end
    end
    return true, nil
end

--- 检查帮助者是否符合奖励条件
function M.CheckHelperRewardCondition(leaderId, helperId, battleResult)
    if type(leaderId) ~= "string" or leaderId == "" then
        return false, "队长ID无效"
    end
    if type(helperId) ~= "string" or helperId == "" then
        return false, "帮助者ID无效"
    end
    -- 条件：队长和帮助者在战斗中都未死亡
    if battleResult and type(battleResult) == "table" then
        local leaderAlive = true
        local helperAlive = true
        if battleResult.fallenMembers then
            for _, fallenId in ipairs(battleResult.fallenMembers) do
                if fallenId == leaderId then
                    leaderAlive = false
                end
                if fallenId == helperId then
                    helperAlive = false
                end
            end
        end
        if not leaderAlive then
            return false, "队长已阵亡"
        end
        if not helperAlive then
            return false, "帮助者已阵亡"
        end
    end
    return true, nil
end

-- ================================================================
-- 公开 API：宠物飞升
-- ================================================================

--- 领取宠物飞升任务
function M.StartPetAscensionQuest(playerId, petId)
    local can, reason = M.CanStartPetAscension(playerId, petId)
    if not can then
        return false, reason or "条件不满足"
    end
    local petState = _petAscensionStates[petId]
    if not petState then
        petState = {
            petId = petId,
            ownerId = playerId,
            available = true,
            ascended = false,
            levelLimitBroken = false,
            questNpcId = "ling_shou_yi_ren",
        }
        _petAscensionStates[petId] = petState
    end
    petState.available = true
    local qm = require("QuestManager")
    if qm and qm.AcceptQuest then
        pcall(qm.AcceptQuest, playerId, "pet_ascension_" .. petId)
    end
    return true, nil
end

--- 完成宠物飞升任务
function M.CompletePetAscensionQuest(playerId, petId)
    if type(playerId) ~= "string" or playerId == "" then
        return false, "参数错误"
    end
    if not petId or type(petId) ~= "string" then
        return false, "宠物参数无效"
    end
    local petState = _petAscensionStates[petId]
    if not petState then
        return false, "宠物飞升状态未初始化"
    end
    if petState.ascended then
        return false, "该宠物已飞升"
    end
    petState.ascended = true
    petState.levelLimitBroken = true
    local qm = require("QuestManager")
    if qm and qm.CompleteQuest then
        pcall(qm.CompleteQuest, playerId, "pet_ascension_" .. petId)
    end
    return true, nil
end

--- 突破宠物等级上限
function M.BreakPetLevelLimit(petId)
    if not petId or type(petId) ~= "string" then
        return false, "参数错误"
    end
    local petState = _petAscensionStates[petId]
    if not petState then
        return false, "宠物飞升状态未初始化"
    end
    if not petState.ascended then
        return false, "宠物尚未飞升"
    end
    petState.levelLimitBroken = true
    return true, nil
end

-- ================================================================
-- 公开 API：数据持久化
-- ================================================================

--- 加载玩家渡劫数据（公开 API）
function M.LoadPlayerData(playerId)
    if type(playerId) ~= "string" or playerId == "" then
        return false, "参数错误"
    end
    loadAscensionState(playerId)
    return true
end

--- 保存玩家渡劫数据（公开 API）
function M.SavePlayerData(playerId)
    if type(playerId) ~= "string" or playerId == "" then
        return false, "参数错误"
    end
    saveState(playerId)
    return true
end

-- ================================================================
-- 公开 API：初始化
-- ================================================================

function M.Initialize()
    -- 模块加载时的初始化逻辑
    return true
end

return M

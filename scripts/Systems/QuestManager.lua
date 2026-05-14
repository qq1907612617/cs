-- ============================================================================
-- QuestManager.lua - 任务管理器
-- 任务接取/进度/完成/领奖/日常活跃
-- ============================================================================

local QuestData   = require "Config.QuestData"
local PlayerData  = require "Core.PlayerData"
local QStatus     = QuestData.QuestStatus
local QType       = QuestData.QuestType

local M = {}

-- 最大活跃任务数（仿问道端游）
local MAX_ACTIVE_QUESTS = 20

-- ============================================================================
-- 内部辅助
-- ============================================================================

--- 获取玩家数据 (安全)
local function GetPlayer()
    return PlayerData.GetPlayer()
end

--- 确保 quests 结构完整
local function EnsureQuestsStructure(p)
    if not p.quests then p.quests = {} end
    if not p.quests.active then p.quests.active = {} end
    if not p.quests.completed then p.quests.completed = {} end
    if not p.quests.daily then p.quests.daily = {} end
    if not p.quests.dailyScore then p.quests.dailyScore = 0 end
    if not p.quests.dailyRewardsClaimed then p.quests.dailyRewardsClaimed = {} end
    if not p.quests.dayId then p.quests.dayId = 0 end
end

--- 获取当前 dayId (用于判断日常重置)
local function GetDayId()
    return math.floor(os.time() / 86400)
end

--- 检查是否需要重置日常
local function CheckDailyReset(p)
    EnsureQuestsStructure(p)
    local currentDay = GetDayId()
    if p.quests.dayId ~= currentDay then
        p.quests.daily = {}
        p.quests.dailyScore = 0
        p.quests.dailyRewardsClaimed = {}
        p.quests.dayId = currentDay
        print("[QuestManager] Daily quests reset for day " .. currentDay)
    end
end

--- 查找活跃任务
local function FindActiveQuest(p, questId)
    for i, q in ipairs(p.quests.active) do
        if q.id == questId then return q, i end
    end
    return nil, nil
end

--- 检查任务是否已完成过
local function IsQuestCompleted(p, questId)
    for _, id in ipairs(p.quests.completed) do
        if id == questId then return true end
    end
    return false
end

-- ============================================================================
-- 初始化
-- ============================================================================

--- 新角色初始化任务数据
function M.InitNewCharacter()
    local p = GetPlayer()
    if not p then return end
    EnsureQuestsStructure(p)

    -- 自动接取第一个主线任务
    local firstMain = QuestData.MainQuests[1]
    if firstMain then
        table.insert(p.quests.active, {
            id = firstMain.id,
            type = QType.MAIN,
            progress = {},  -- { [objIndex] = currentCount }
            status = QStatus.ACTIVE,
        })
        -- 初始化进度
        for i = 1, #firstMain.objectives do
            p.quests.active[#p.quests.active].progress[i] = 0
        end
    end

    -- 初始化日常
    CheckDailyReset(p)

    print("[QuestManager] New character quests initialized")
end

-- ============================================================================
-- 主线/支线任务管理
-- ============================================================================

--- 接取任务
function M.AcceptQuest(questId, questType)
    local p = GetPlayer()
    if not p then return false, "无玩家数据" end
    EnsureQuestsStructure(p)

    -- 检查是否已接取
    local existing = FindActiveQuest(p, questId)
    if existing then return false, "任务已接取" end

    -- 检查是否已完成
    if IsQuestCompleted(p, questId) then return false, "任务已完成" end

    -- 获取任务数据
    local questDef = nil
    if questType == QType.MAIN then
        questDef = QuestData.GetMainQuest(questId)
    elseif questType == QType.SIDE then
        questDef = QuestData.GetSideQuest(questId)
    elseif questType == QType.EVENT then
        questDef = QuestData.GetEventQuest and QuestData.GetEventQuest(questId)
    end
    if not questDef then return false, "任务不存在" end

    -- 检查等级
    if p.level < questDef.requireLevel then
        return false, "等级不足，需要Lv." .. questDef.requireLevel
    end

    -- 检查前置任务
    if questDef.preQuest and not IsQuestCompleted(p, questDef.preQuest) then
        return false, "前置任务未完成"
    end

    -- 活跃任务上限检查
    if #p.quests.active >= MAX_ACTIVE_QUESTS then
        return false, "活跃任务已满（上限" .. MAX_ACTIVE_QUESTS .. "）"
    end

    -- 接取
    local progress = {}
    for i = 1, #questDef.objectives do
        progress[i] = 0
    end

    table.insert(p.quests.active, {
        id = questId,
        type = questType,
        progress = progress,
        status = QStatus.ACTIVE,
    })

    PlayerData.Save()
    print("[QuestManager] Accepted quest: " .. questId)

    -- 接取任务音效
    local AudioManager = require "Systems.AudioManager"
    AudioManager.PlaySFX(AudioManager.SFX.QUEST_ACCEPT)

    return true, nil
end

--- 判断任务是否为"行动类"（不需要NPC交还，完成后自动结算）
local function IsActionQuest(questDef)
    if not questDef or not questDef.objectives then return false end
    for _, obj in ipairs(questDef.objectives) do
        -- 含 talk_npc 目标的任务需要手动交还
        if obj.type == "talk_npc" then
            return false
        end
    end
    -- 纯战斗/采集/抓宠类任务 → 自动结算
    return true
end

--- 更新任务进度(按目标类型触发)
function M.UpdateProgress(objectiveType, target, amount)
    local p = GetPlayer()
    if not p then return end
    EnsureQuestsStructure(p)

    amount = amount or 1
    local anyUpdated = false
    local autoClaimList = {}  -- 需要自动结算的任务

    for _, activeQ in ipairs(p.quests.active) do
        if activeQ.status == QStatus.ACTIVE then
            -- 获取任务定义
            local questDef = nil
            if activeQ.type == QType.MAIN then
                questDef = QuestData.GetMainQuest(activeQ.id)
            elseif activeQ.type == QType.SIDE then
                questDef = QuestData.GetSideQuest(activeQ.id)
            elseif activeQ.type == QType.EVENT then
                questDef = QuestData.GetEventQuest and QuestData.GetEventQuest(activeQ.id)
            end

            if questDef then
                for i, obj in ipairs(questDef.objectives) do
                    if obj.type == objectiveType then
                        -- 特殊匹配逻辑
                        local matched = false
                        if obj.target == "any" or target == "any" then
                            matched = true
                        elseif objectiveType == "reach_level" then
                            -- reach_level: target是当前等级(数字), obj.target是要求等级(数字)
                            matched = tonumber(target) ~= nil and tonumber(target) >= tonumber(obj.target)
                        else
                            matched = (obj.target == target)
                        end

                        if matched then
                            local old = activeQ.progress[i] or 0
                            if old < obj.count then
                                activeQ.progress[i] = math.min(old + amount, obj.count)
                                anyUpdated = true
                            end
                        end
                    end
                end

                -- 检查是否所有目标完成
                local allDone = true
                for i, obj in ipairs(questDef.objectives) do
                    if (activeQ.progress[i] or 0) < obj.count then
                        allDone = false
                        break
                    end
                end
                if allDone and activeQ.status == QStatus.ACTIVE then
                    activeQ.status = QStatus.COMPLETED
                    print("[QuestManager] Quest completed: " .. activeQ.id)
                    -- 行动类任务（纯战斗/采集/抓宠）→ 加入自动结算列表
                    if IsActionQuest(questDef) then
                        table.insert(autoClaimList, activeQ.id)
                    end
                end
            end
        end
    end

    -- 同时更新日常任务进度
    M.UpdateDailyProgress(objectiveType, target, amount)

    if anyUpdated then
        PlayerData.Save()
    end

    -- 自动结算行动类任务（在进度保存之后处理，避免重入问题）
    for _, questId in ipairs(autoClaimList) do
        print("[QuestManager] Auto-claiming action quest: " .. questId)
        M.ClaimReward(questId)
    end
end

--- 领取任务奖励
function M.ClaimReward(questId)
    local p = GetPlayer()
    if not p then return false, "无玩家数据" end
    EnsureQuestsStructure(p)

    local activeQ, idx = FindActiveQuest(p, questId)
    if not activeQ then return false, "任务不存在" end
    if activeQ.status ~= QStatus.COMPLETED then return false, "任务未完成" end

    -- 获取任务定义
    local questDef = nil
    if activeQ.type == QType.MAIN then
        questDef = QuestData.GetMainQuest(questId)
    elseif activeQ.type == QType.SIDE then
        questDef = QuestData.GetSideQuest(questId)
    end
    if not questDef then return false, "任务数据异常" end

    -- 发放奖励
    local rewards = questDef.rewards
    if rewards then
        if rewards.exp then
            PlayerData.AddExp(p, rewards.exp)
        end
        if rewards.silver then
            p.money.silver = (p.money.silver or 0) + rewards.silver
        end
        if rewards.copper then
            p.money.copper = (p.money.copper or 0) + rewards.copper
        end
        -- 发放道具奖励
        if rewards.items then
            M.GrantItemRewards(p, rewards.items)
        end
    end

    -- 标记完成
    table.insert(p.quests.completed, questId)
    table.remove(p.quests.active, idx)

    -- 检查是否有后续主线任务可以自动接取
    if activeQ.type == QType.MAIN then
        M.AutoAcceptNextMainQuest(p)
    end

    PlayerData.Save()
    print("[QuestManager] Claimed reward for quest: " .. questId)
    return true, rewards
end

--- 自动接取下一个主线任务
function M.AutoAcceptNextMainQuest(p)
    if not p then p = GetPlayer() end
    if not p then return end
    EnsureQuestsStructure(p)

    -- 寻找下一个可接取的主线任务
    for _, q in ipairs(QuestData.MainQuests) do
        if not IsQuestCompleted(p, q.id) and not FindActiveQuest(p, q.id) then
            if p.level >= q.requireLevel then
                if not q.preQuest or IsQuestCompleted(p, q.preQuest) then
                    local progress = {}
                    for i = 1, #q.objectives do
                        progress[i] = 0
                    end
                    table.insert(p.quests.active, {
                        id = q.id,
                        type = QType.MAIN,
                        progress = progress,
                        status = QStatus.ACTIVE,
                    })
                    print("[QuestManager] Auto-accepted main quest: " .. q.id)
                    return
                end
            end
        end
    end
end

-- ============================================================================
-- 道具奖励发放（统一入口，避免 InventoryManager 循环依赖）
-- ============================================================================

--- 发放任务道具奖励到背包
---@param p table 玩家数据
---@param items table[] { id: string, count: number }
function M.GrantItemRewards(p, items)
    if not p or not items then return end
    for _, itemDef in ipairs(items) do
        local count = itemDef.count or 1
        local ItemData = require "Systems.ItemData"
        local tmpl = ItemData.GetItemTemplate(itemDef.id)
        if tmpl then
            -- 直接用背包添加
            if not p.bag then p.bag = {} end
            local stackable = tmpl.type ~= ItemData.Type.EQUIP
            local stackMax = tmpl.stackMax or 99
            if stackable then
                -- 查找已有堆叠
                local remaining = count
                for _, slot in ipairs(p.bag) do
                    if slot.id == itemDef.id then
                        local canAdd = stackMax - (slot.count or 1)
                        if canAdd > 0 then
                            local adding = math.min(remaining, canAdd)
                            slot.count = (slot.count or 1) + adding
                            remaining = remaining - adding
                            if remaining <= 0 then break end
                        end
                    end
                end
                if remaining > 0 then
                    table.insert(p.bag, { id = itemDef.id, count = remaining })
                end
            else
                -- 不可叠加：每件单独占一格
                for _ = 1, count do
                    table.insert(p.bag, { id = itemDef.id, count = 1 })
                end
            end
        end
    end
end

-- ============================================================================
-- 日常任务管理
-- ============================================================================

--- 更新日常任务进度
function M.UpdateDailyProgress(objectiveType, target, amount)
    local p = GetPlayer()
    if not p then return end
    CheckDailyReset(p)

    amount = amount or 1

    for _, dailyDef in ipairs(QuestData.DailyQuests) do
        local dailyId = dailyDef.id
        if not p.quests.daily[dailyId] then
            p.quests.daily[dailyId] = { progress = 0, claimed = false }
        end
        local dq = p.quests.daily[dailyId]
        if not dq.claimed then
            for _, obj in ipairs(dailyDef.objectives) do
                if obj.type == objectiveType then
                    if obj.target == "any" or obj.target == "auto" or obj.target == target or target == "any" then
                        local old = dq.progress or 0
                        if old < obj.count then
                            dq.progress = math.min(old + amount, obj.count)
                        end
                    end
                end
            end
        end
    end
end

--- 领取日常任务奖励
function M.ClaimDailyReward(dailyId)
    local p = GetPlayer()
    if not p then return false, "无玩家数据" end
    CheckDailyReset(p)

    local dailyDef = QuestData.GetDailyQuest(dailyId)
    if not dailyDef then return false, "日常任务不存在" end

    if not p.quests.daily[dailyId] then
        return false, "任务未开始"
    end

    local dq = p.quests.daily[dailyId]
    if dq.claimed then return false, "已领取" end

    -- 检查进度
    local obj = dailyDef.objectives[1]
    if (dq.progress or 0) < obj.count then
        return false, "任务未完成"
    end

    -- 发放奖励
    dq.claimed = true
    if dailyDef.rewards then
        if dailyDef.rewards.exp then PlayerData.AddExp(p, dailyDef.rewards.exp) end
        if dailyDef.rewards.silver then
            p.money.silver = (p.money.silver or 0) + dailyDef.rewards.silver
        end
        if dailyDef.rewards.copper then
            p.money.copper = (p.money.copper or 0) + dailyDef.rewards.copper
        end
        if dailyDef.rewards.items then
            M.GrantItemRewards(p, dailyDef.rewards.items)
        end
    end

    -- 累加活跃度
    p.quests.dailyScore = (p.quests.dailyScore or 0) + (dailyDef.score or 0)

    PlayerData.Save()
    print("[QuestManager] Claimed daily reward: " .. dailyId .. " score+" .. (dailyDef.score or 0))
    return true, dailyDef.rewards
end

--- 领取活跃度阶梯奖励
function M.ClaimDailyScoreReward(scoreThreshold)
    local p = GetPlayer()
    if not p then return false, "无玩家数据" end
    CheckDailyReset(p)

    -- 检查分数
    if (p.quests.dailyScore or 0) < scoreThreshold then
        return false, "活跃度不足"
    end

    -- 检查是否已领
    for _, claimed in ipairs(p.quests.dailyRewardsClaimed) do
        if claimed == scoreThreshold then
            return false, "已领取"
        end
    end

    -- 查找奖励
    local rewardDef = nil
    for _, r in ipairs(QuestData.DailyScoreRewards) do
        if r.score == scoreThreshold then
            rewardDef = r
            break
        end
    end
    if not rewardDef then return false, "奖励不存在" end

    -- 发放
    if rewardDef.rewards then
        if rewardDef.rewards.exp then PlayerData.AddExp(p, rewardDef.rewards.exp) end
        if rewardDef.rewards.silver then
            p.money.silver = (p.money.silver or 0) + rewardDef.rewards.silver
        end
        if rewardDef.rewards.copper then
            p.money.copper = (p.money.copper or 0) + rewardDef.rewards.copper
        end
        if rewardDef.rewards.items then
            M.GrantItemRewards(p, rewardDef.rewards.items)
        end
    end

    table.insert(p.quests.dailyRewardsClaimed, scoreThreshold)
    PlayerData.Save()
    print("[QuestManager] Claimed daily score reward: " .. scoreThreshold)
    return true, rewardDef.rewards
end

-- ============================================================================
-- 查询函数
-- ============================================================================

--- 获取所有活跃任务(含进度信息)
function M.GetActiveQuests()
    local p = GetPlayer()
    if not p then return {} end
    EnsureQuestsStructure(p)

    local result = {}
    for _, aq in ipairs(p.quests.active) do
        local questDef = nil
        if aq.type == QType.MAIN then
            questDef = QuestData.GetMainQuest(aq.id)
        elseif aq.type == QType.SIDE then
            questDef = QuestData.GetSideQuest(aq.id)
        end
        if questDef then
            local objectives = {}
            for i, obj in ipairs(questDef.objectives) do
                table.insert(objectives, {
                    type = obj.type,
                    targetName = obj.targetName,
                    current = aq.progress[i] or 0,
                    target = obj.count,
                    done = (aq.progress[i] or 0) >= obj.count,
                })
            end
            table.insert(result, {
                id = aq.id,
                type = aq.type,
                name = questDef.name,
                desc = questDef.desc,
                chapter = questDef.chapter,
                chapterName = questDef.chapterName,
                status = aq.status,
                objectives = objectives,
                rewards = questDef.rewards,
            })
        end
    end
    return result
end

--- 获取可接取的任务列表
function M.GetAvailableQuests()
    local p = GetPlayer()
    if not p then return {}, {} end
    EnsureQuestsStructure(p)

    local completedIds = p.quests.completed
    -- 排除已接取的
    local activeIds = {}
    for _, aq in ipairs(p.quests.active) do
        activeIds[aq.id] = true
    end

    local mainAvail = {}
    for _, q in ipairs(QuestData.GetAvailableMainQuests(p.level, completedIds)) do
        if not activeIds[q.id] then
            table.insert(mainAvail, q)
        end
    end

    local sideAvail = {}
    for _, q in ipairs(QuestData.GetAvailableSideQuests(p.level, completedIds)) do
        if not activeIds[q.id] then
            table.insert(sideAvail, q)
        end
    end

    return mainAvail, sideAvail
end

--- 获取日常任务状态列表
function M.GetDailyQuestStatus()
    local p = GetPlayer()
    if not p then return {}, 0 end
    CheckDailyReset(p)

    local result = {}
    for _, dailyDef in ipairs(QuestData.DailyQuests) do
        local dq = p.quests.daily[dailyDef.id] or { progress = 0, claimed = false }
        local obj = dailyDef.objectives[1]
        local done = (dq.progress or 0) >= obj.count
        table.insert(result, {
            id = dailyDef.id,
            name = dailyDef.name,
            desc = dailyDef.desc,
            score = dailyDef.score,
            current = dq.progress or 0,
            target = obj.count,
            done = done,
            claimed = dq.claimed or false,
            rewards = dailyDef.rewards,
        })
    end

    return result, p.quests.dailyScore or 0
end

--- 获取日常活跃度奖励领取状态
function M.GetDailyScoreStatus()
    local p = GetPlayer()
    if not p then return {} end
    CheckDailyReset(p)

    local score = p.quests.dailyScore or 0
    local claimed = {}
    for _, c in ipairs(p.quests.dailyRewardsClaimed or {}) do
        claimed[c] = true
    end

    local result = {}
    for _, r in ipairs(QuestData.DailyScoreRewards) do
        table.insert(result, {
            score = r.score,
            name = r.name,
            rewards = r.rewards,
            reached = score >= r.score,
            claimed = claimed[r.score] or false,
        })
    end
    return result, score
end

--- 获取已完成任务数量
function M.GetCompletedCount()
    local p = GetPlayer()
    if not p then return 0 end
    EnsureQuestsStructure(p)
    return #p.quests.completed
end

--- 获取当前主线进度文本
function M.GetMainQuestProgress()
    local p = GetPlayer()
    if not p then return "无" end
    EnsureQuestsStructure(p)

    -- 查找当前主线任务
    for _, aq in ipairs(p.quests.active) do
        if aq.type == QType.MAIN then
            local def = QuestData.GetMainQuest(aq.id)
            if def then
                return def.chapterName .. " - " .. def.name
            end
        end
    end

    -- 无活跃主线
    local totalMain = #QuestData.MainQuests
    local completedMain = 0
    for _, id in ipairs(p.quests.completed) do
        if QuestData.GetMainQuest(id) then
            completedMain = completedMain + 1
        end
    end

    if completedMain >= totalMain then
        return "主线已完成"
    end
    return "等待解锁"
end

--- 触发登录签到(每日)
function M.TriggerDailyLogin()
    M.UpdateDailyProgress("talk_npc", "auto", 1)
end

-- ============================================================================
-- NPC任务相关（供MainScene调用）
-- ============================================================================

--- 获取NPC可接取的任务ID列表
function M.GetAvailableQuestsByNPC(npcId, questIds)
    local p = GetPlayer()
    if not p then return {} end
    EnsureQuestsStructure(p)

    local activeIds = {}
    for _, aq in ipairs(p.quests.active) do activeIds[aq.id] = true end
    local completedMap = {}
    for _, id in ipairs(p.quests.completed) do completedMap[id] = true end

    local result = {}
    for _, qId in ipairs(questIds or {}) do
        if not activeIds[qId] and not completedMap[qId] then
            local def = QuestData.GetMainQuest(qId) or QuestData.GetSideQuest(qId)
            if def and p.level >= (def.requireLevel or def.level or 1) then
                -- 检查前置任务（preQuest可能是字符串或table）
                local preOk = true
                if def.preQuest then
                    if type(def.preQuest) == "string" then
                        if not completedMap[def.preQuest] then preOk = false end
                    elseif type(def.preQuest) == "table" then
                        for _, preId in ipairs(def.preQuest) do
                            if not completedMap[preId] then preOk = false; break end
                        end
                    end
                end
                if preOk then table.insert(result, qId) end
            end
        end
    end
    return result
end

--- 获取NPC相关的进行中任务
function M.GetNPCQuestsInProgress(npcId, npcQuestIds)
    local p = GetPlayer()
    if not p then return {} end
    EnsureQuestsStructure(p)

    -- 建立NPC绑定的任务ID集合（从MapConfig传入）
    local npcQuestSet = {}
    if npcQuestIds then
        for _, qId in ipairs(npcQuestIds) do
            npcQuestSet[qId] = true
        end
    end

    local result = {}
    for _, aq in ipairs(p.quests.active) do
        local def = QuestData.GetMainQuest(aq.id) or QuestData.GetSideQuest(aq.id)
        if def then
            local matched = false
            -- 方式1: 任务目标中有 talk_npc 指向该NPC
            for _, obj in ipairs(def.objectives or {}) do
                if obj.type == "talk_npc" and obj.target == npcId then
                    matched = true
                    break
                end
            end
            -- 方式2: 任务在该NPC的quests列表中（NPC负责发放/回收此任务）
            if not matched and npcQuestSet[aq.id] then
                matched = true
            end
            if matched then
                table.insert(result, aq.id)
            end
        end
    end
    return result
end

--- 获取任务定义
function M.GetQuestData(questId)
    return QuestData.GetMainQuest(questId) or QuestData.GetSideQuest(questId) or nil
end

--- 检查任务是否已完成所有目标
function M.IsQuestCompleted(questId)
    local p = GetPlayer()
    if not p then return false end
    EnsureQuestsStructure(p)

    for _, aq in ipairs(p.quests.active) do
        if aq.id == questId then
            local def = QuestData.GetMainQuest(questId) or QuestData.GetSideQuest(questId)
            if not def then return false end
            -- progress 可能是表（多目标）或数字（旧数据/单目标），做兼容处理
            local prog = aq.progress
            if type(prog) ~= "table" then
                prog = { tonumber(prog) or 0 }
            end
            for i, obj in ipairs(def.objectives) do
                if (prog[i] or 0) < obj.count then
                    return false
                end
            end
            return true
        end
    end
    return false
end

-- ============================================================================
-- 完整任务交还（MainScene用）
-- ============================================================================

--- 完成任务并领取奖励
function M.CompleteQuest(questId)
    local p = GetPlayer()
    if not p then return false, "无玩家数据" end
    EnsureQuestsStructure(p)

    local activeQ, idx = FindActiveQuest(p, questId)
    if not activeQ then return false, "找不到该任务" end

    -- 获取任务定义
    local questDef = nil
    if activeQ.type == QType.MAIN then
        questDef = QuestData.GetMainQuest(questId)
    elseif activeQ.type == QType.SIDE then
        questDef = QuestData.GetSideQuest(questId)
    elseif activeQ.type == QType.EVENT then
        questDef = QuestData.GetEventQuest and QuestData.GetEventQuest(questId)
    end
    if not questDef then return false, "任务数据异常" end

    -- 发放奖励
    local rewards = questDef.rewards
    if rewards then
        if rewards.exp then PlayerData.AddExp(p, rewards.exp) end
        if rewards.silver then p.money.silver = (p.money.silver or 0) + rewards.silver end
        if rewards.copper then p.money.copper = (p.money.copper or 0) + rewards.copper end
        -- 发放道具奖励
        if rewards.items then
            M.GrantItemRewards(p, rewards.items)
        end
    end

    -- 标记已完成
    local questType = activeQ.type
    table.insert(p.quests.completed, questId)
    table.remove(p.quests.active, idx)

    -- 主线任务自动接取下一个
    if questType == QType.MAIN then
        M.AutoAcceptNextMainQuest(p)
    end

    PlayerData.Save()
    print("[QuestManager] Completed quest: " .. questId)

    -- 完成任务音效
    local AudioManager = require "Systems.AudioManager"
    AudioManager.PlaySFX(AudioManager.SFX.QUEST_COMPLETE)

    return true, rewards
end

--- 获取主线下一个任务ID
function M.GetNextMainQuest(currentQuestId)
    local found = false
    for _, q in ipairs(QuestData.MainQuests) do
        if found then return q.id end
        if q.id == currentQuestId then found = true end
    end
    return nil
end

return M

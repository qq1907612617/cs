-- ============================================================================
-- PetManager.lua - 宠物管理器（问道一比一完整版）
-- 捕捉、出战、放生、改名、洗练、加点、亲密度、寿命、战斗集成
-- ============================================================================

local GameConfig  = require "Config.GameConfig"
local PlayerData  = require "Core.PlayerData"
local PetData     = require "Systems.PetData"
local QuestManager = require "Systems.QuestManager"

---@class PetManager
local M = {}

local G = GameConfig.Game

-- ============================================================================
-- 基础查询
-- ============================================================================

function M.GetPets()
    local p = PlayerData.GetPlayer()
    if not p then return {} end
    p.pets = p.pets or {}
    return p.pets
end

function M.GetPetCount()
    local p = PlayerData.GetPlayer()
    if not p then return 0 end
    return #(p.pets or {})
end

function M.GetPetAt(index)
    local p = PlayerData.GetPlayer()
    if not p or not p.pets then return nil end
    return p.pets[index]
end

function M.GetActivePet()
    local p = PlayerData.GetPlayer()
    if not p or not p.pets then return nil end
    for _, pet in ipairs(p.pets) do
        if pet.isActive then return pet end
    end
    -- 兼容旧存档：只有 activePet 索引，没有 isActive 标志
    if p.activePet and p.pets[p.activePet] then
        local pet = p.pets[p.activePet]
        -- 自动迁移数据
        pet.isActive = true
        print("[PetManager] GetActivePet: migrated legacy activePet=" .. p.activePet)
        return pet
    end
    return nil
end

function M.GetActivePetIndex()
    local p = PlayerData.GetPlayer()
    if not p or not p.pets then return nil end
    for i, pet in ipairs(p.pets) do
        if pet.isActive then return i end
    end
    -- 兼容旧存档：只有 activePet 索引，没有 isActive 标志
    if p.activePet and p.pets[p.activePet] then
        local pet = p.pets[p.activePet]
        pet.isActive = true
        print("[PetManager] GetActivePetIndex: migrated legacy activePet=" .. p.activePet)
        return p.activePet
    end
    return nil
end

-- ============================================================================
-- 捕捉宠物
-- ============================================================================

function M.CapturePet(templateId, quality, level)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end

    p.pets = p.pets or {}

    if #p.pets >= G.MAX_PETS then
        return false, "宠物栏已满（最多" .. G.MAX_PETS .. "只）"
    end

    local tmpl = PetData.GetTemplate(templateId)
    if not tmpl then
        return false, "未知的宠物类型"
    end

    local hpPercent = 0.5
    local rate = PetData.GetCaptureRate(p.level, tmpl, hpPercent)
    local roll = math.random()

    if roll > rate then
        local pct = math.floor(rate * 100)
        return false, "捕捉失败！（成功率" .. pct .. "%）"
    end

    local pet = PetData.CreatePetInstance(templateId, quality, level)
    if not pet then
        return false, "宠物创建失败"
    end

    table.insert(p.pets, pet)

    QuestManager.UpdateProgress("catch_pet", "any", 1)
    QuestManager.UpdateProgress("catch_pet", templateId, 1)

    local qualityInfo = PetData.GetQuality(quality)
    local msg = "成功捕获" .. qualityInfo.name .. " " .. pet.name .. "！"
    print("[PetManager] Captured: " .. pet.name .. " Q" .. quality .. " Lv." .. level)

    return true, msg
end

function M.AddPet(templateId, quality, level)
    local p = PlayerData.GetPlayer()
    if not p then return nil end

    p.pets = p.pets or {}
    if #p.pets >= G.MAX_PETS then
        print("[PetManager] Pet slots full, cannot add")
        return nil
    end

    local pet = PetData.CreatePetInstance(templateId, quality, level)
    if not pet then return nil end

    table.insert(p.pets, pet)
    print("[PetManager] Added pet: " .. pet.name)
    return pet
end

-- ============================================================================
-- 出战管理
-- ============================================================================

function M.SetActivePet(petIndex)
    local p = PlayerData.GetPlayer()
    if not p or not p.pets then return false, "无角色数据" end

    local pet = p.pets[petIndex]
    if not pet then return false, "宠物不存在" end

    -- 检查血量
    if (pet.hp or 0) <= 0 then
        return false, "当前血量不足，无法出战"
    end

    -- 检查寿命
    if not pet.isAlive and (pet.lifespan or 0) <= 0 then
        return false, "宠物已死亡，无法出战"
    end

    for _, pt in ipairs(p.pets) do
        pt.isActive = false
    end

    pet.isActive = true
    p.activePet = petIndex

    PlayerData.Save()

    local displayName = pet.nickname or pet.name
    print("[PetManager] Active pet set: " .. displayName)
    return true, displayName .. " 已出战"
end

function M.UnsetActivePet()
    local p = PlayerData.GetPlayer()
    if not p or not p.pets then return false end

    for _, pt in ipairs(p.pets) do
        pt.isActive = false
    end
    p.activePet = nil

    PlayerData.Save()

    print("[PetManager] Active pet cleared")
    return true
end

-- ============================================================================
-- 放生
-- ============================================================================

function M.ReleasePet(petIndex)
    local p = PlayerData.GetPlayer()
    if not p or not p.pets then return false, "无角色数据" end

    local pet = p.pets[petIndex]
    if not pet then return false, "宠物不存在" end

    local displayName = pet.nickname or pet.name

    if pet.isActive then
        p.activePet = nil
    end

    table.remove(p.pets, petIndex)

    if p.activePet and p.activePet > #p.pets then
        p.activePet = nil
        for i, pt in ipairs(p.pets) do
            if pt.isActive then p.activePet = i; break end
        end
    end

    print("[PetManager] Released: " .. displayName)

    PlayerData.Save()

    return true, "已放生" .. displayName
end

-- ============================================================================
-- 改名
-- ============================================================================

function M.RenamePet(petIndex, newName)
    local p = PlayerData.GetPlayer()
    if not p or not p.pets then return false, "无角色数据" end

    local pet = p.pets[petIndex]
    if not pet then return false, "宠物不存在" end

    if not newName or #newName == 0 then
        return false, "名字不能为空"
    end

    if #newName > 18 then
        return false, "名字太长（最多6个字）"
    end

    local oldName = pet.nickname or pet.name
    pet.nickname = newName

    print("[PetManager] Renamed: " .. oldName .. " -> " .. newName)
    return true, "改名成功"
end

-- ============================================================================
-- 宠物强化（问道1:1：使用宠物强化丹，提升强化等级）
-- enhanceLevel 已在 PetData 中定义，RecalcPetStats 中已有增强计算
-- 此处补充后端逻辑让 UI（PetEnhanceScene.lua）能调用
-- ============================================================================

function M.EnhancePet(petIndex)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end

    local pet = p.pets[petIndex]
    if not pet then return false, "宠物不存在" end

    local currentLv = pet.enhanceLevel or 0
    if currentLv >= 12 then
        return false, "宠物已达最高强化等级（12级）"
    end

    -- 消耗宠物强化丹，需求数量随等级递增
    local pillId = "pet_enhance_pill"
    local needPills = 1 + currentLv
    local hasPills = 0
    for _, item in ipairs(p.bag or {}) do
        if item and item.id == pillId then
            hasPills = hasPills + (item.count or 1)
        end
    end
    if hasPills < needPills then
        return false, "宠物强化丹不足，需要" .. needPills .. "个（拥有" .. hasPills .. "个）"
    end

    local costSilver = 5000 * (currentLv + 1)
    if (p.money.silver or 0) < costSilver then
        return false, "银元宝不足，需要" .. costSilver
    end

    -- 消耗材料
    local remain = needPills
    for i = #(p.bag or {}), 1, -1 do
        local item = p.bag[i]
        if item and item.id == pillId then
            local toRemove = math.min(remain, item.count or 1)
            item.count = (item.count or 1) - toRemove
            remain = remain - toRemove
            if item.count <= 0 then table.remove(p.bag, i) end
            if remain <= 0 then break end
        end
    end
    p.money.silver = p.money.silver - costSilver

    -- 成功率表（问道风格：1-2级100%，往后递减）
    local successRates = { 1.0, 1.0, 0.9, 0.75, 0.6, 0.45, 0.35, 0.25, 0.18, 0.12, 0.08, 0.05 }
    local rate = successRates[math.min(currentLv + 1, #successRates)] or 0.05

    -- 完成度系统
    if not pet.enhanceCompletion then pet.enhanceCompletion = 0 end

    local success = math.random() < rate
    if success then
        pet.enhanceLevel = currentLv + 1
        pet.enhanceCompletion = 0
        PetData.RecalcPetStats(pet)
        pet.hp = pet.maxHp
        pet.mp = pet.maxMp
        PlayerData.Save()
        return true, "宠物强化成功！当前强化等级Lv." .. pet.enhanceLevel
    else
        local gain = math.floor(100 / (6 - math.min(5, currentLv)) * (0.5 + math.random() * 0.5))
        pet.enhanceCompletion = math.min(100, (pet.enhanceCompletion or 0) + math.max(5, gain))

        if pet.enhanceCompletion >= 100 then
            pet.enhanceCompletion = 0
            pet.enhanceLevel = currentLv + 1
            PetData.RecalcPetStats(pet)
            pet.hp = pet.maxHp
            pet.mp = pet.maxMp
            PlayerData.Save()
            return true, "完成度达到100%，强化成功！当前强化等级Lv." .. pet.enhanceLevel
        end

        PlayerData.Save()
        return true, "强化失败，完成度" .. pet.enhanceCompletion .. "%/100%"
    end
end

-- ============================================================================
-- 洗练
-- ============================================================================

function M.PreviewWash(petIndex, lockStats)
    local p = PlayerData.GetPlayer()
    if not p or not p.pets then return nil end

    local pet = p.pets[petIndex]
    if not pet then return nil end

    local lockCount = 0
    if lockStats then
        for _, v in pairs(lockStats) do
            if v then lockCount = lockCount + 1 end
        end
    end

    local cost = 50 + lockCount * 30
    if p.money.silver < cost then
        return nil
    end

    return PetData.WashPet(pet, lockStats), cost
end

function M.GetWashCost(lockStats)
    local lockCount = 0
    if lockStats then
        for _, v in pairs(lockStats) do
            if v then lockCount = lockCount + 1 end
        end
    end
    return 50 + lockCount * 30
end

function M.ConfirmWash(petIndex, newAptitude, cost)
    local p = PlayerData.GetPlayer()
    if not p or not p.pets then return false, "无角色数据" end

    local pet = p.pets[petIndex]
    if not pet then return false, "宠物不存在" end

    cost = cost or 50
    if p.money.silver < cost then
        return false, "银元宝不足"
    end

    p.money.silver = p.money.silver - cost

    PetData.ApplyWash(pet, newAptitude)

    local score = PetData.GetAptitudeScore(pet)
    local grade = PetData.GetAptitudeGrade(score)

    print("[PetManager] Wash applied: " .. (pet.nickname or pet.name)
        .. " score=" .. score .. " grade=" .. grade)
    return true, "洗练成功！资质评价: " .. grade
end

-- ============================================================================
-- 加点
-- ============================================================================

function M.AllocateStat(petIndex, statKey, points)
    local p = PlayerData.GetPlayer()
    if not p or not p.pets then return false, "无角色数据" end

    local pet = p.pets[petIndex]
    if not pet then return false, "宠物不存在" end

    local ok = PetData.AllocateStat(pet, statKey, points or 1)
    if not ok then
        if (pet.statPoints or 0) < (points or 1) then
            return false, "属性点不足"
        end
        return false, "无效的属性类型"
    end

    PlayerData.Save()
    return true, "加点成功！剩余属性点: " .. (pet.statPoints or 0)
end

function M.ResetStats(petIndex)
    local p = PlayerData.GetPlayer()
    if not p or not p.pets then return false, "无角色数据" end

    local pet = p.pets[petIndex]
    if not pet then return false, "宠物不存在" end

    -- 重置消耗10000银元宝
    if (p.money.silver or 0) < 10000 then
        return false, "银元宝不足，需要10000"
    end
    p.money.silver = p.money.silver - 10000

    -- 返还所有分配点数
    local alloc = pet.statAllocation or {}
    local totalReturned = 0
    for k, v in pairs(alloc) do
        totalReturned = totalReturned + v
        alloc[k] = 0
    end

    pet.statPoints = (pet.statPoints or 0) + totalReturned
    PetData.RecalcPetStats(pet)
    pet.hp = pet.maxHp
    pet.mp = pet.maxMp

    PlayerData.Save()
    return true, "属性重置成功，返还" .. totalReturned .. "点属性点"
end

-- ============================================================================
-- 亲密度操作
-- ============================================================================

function M.AddIntimacy(petIndex, amount)
    local p = PlayerData.GetPlayer()
    if not p or not p.pets then return end

    local pet = p.pets[petIndex]
    if not pet then return end

    PetData.AddIntimacy(pet, amount or 1)
    PlayerData.Save()
end

function M.FeedPet(petIndex, itemId)
    local p = PlayerData.GetPlayer()
    if not p or not p.pets then return false, "无角色数据" end

    local pet = p.pets[petIndex]
    if not pet then return false, "宠物不存在" end

    -- 食物增加亲密度
    local foodIntimacyMap = {
        item_pet_food_1 = 5,
        item_pet_food_2 = 10,
        item_pet_food_3 = 20,
    }

    local intimacyGain = foodIntimacyMap[itemId]
    if not intimacyGain then
        return false, "该物品不能用来喂食宠物"
    end

    -- 消耗物品
    local found = false
    for i = #(p.bag or {}), 1, -1 do
        local item = p.bag[i]
        if item and item.id == itemId then
            item.count = (item.count or 1) - 1
            if item.count <= 0 then table.remove(p.bag, i) end
            found = true
            break
        end
    end

    if not found then return false, "背包中没有该物品" end

    PetData.AddIntimacy(pet, intimacyGain)
    -- 同时恢复少量寿命
    PetData.RestoreLifespan(pet, intimacyGain * 2)

    PlayerData.Save()
    return true, "喂食成功！亲密度+" .. intimacyGain .. "，寿命恢复" .. (intimacyGain * 2)
end

-- ============================================================================
-- 寿命操作
-- ============================================================================

function M.RestoreLifespan(petIndex, amount)
    local p = PlayerData.GetPlayer()
    if not p or not p.pets then return end

    local pet = p.pets[petIndex]
    if not pet then return end

    PetData.RestoreLifespan(pet, amount or 100)
    PlayerData.Save()
end

-- ============================================================================
-- 战斗集成
-- ============================================================================

function M.GetActivePetBattleUnit()
    local pet = M.GetActivePet()
    if not pet then return nil end
    -- 出战切换/养成后进入战斗前重新计算一次，确保 BattleScene 使用最新宠物属性。
    PetData.RecalcPetStats(pet)
    return PetData.CreateBattleUnit(pet)
end

function M.AddActivePetBattleExp(expAmount, showMsg)
    local pet = M.GetActivePet()
    if not pet then return false end

    local petExp = math.floor(expAmount * 0.6)
    local leveled = PetData.AddPetExp(pet, petExp)

    if leveled then
        print("[PetManager] Pet leveled up: " .. (pet.nickname or pet.name)
            .. " -> Lv." .. pet.level)
    end

    PlayerData.Save()
    return leveled
end

function M.SyncPetAfterBattle(battleUnit)
    if not battleUnit or not battleUnit.isPet then return end

    local pet = M.GetActivePet()
    if not pet then return end

    pet.hp = math.max(0, battleUnit.hp or 0)
    pet.mp = math.max(0, battleUnit.mp or 0)

    -- 战斗消耗寿命
    PetData.ConsumeLifespan(pet, 1)

    -- 战斗增加亲密度
    PetData.AddIntimacy(pet, 1)

    for _, skill in ipairs(pet.skills) do
        skill.currentCooldown = 0
    end
end

-- ============================================================================
-- 宠物回复
-- ============================================================================

function M.HealPet(petIndex, hpAmount, mpAmount)
    local p = PlayerData.GetPlayer()
    if not p or not p.pets then return end

    local pet = p.pets[petIndex]
    if not pet then return end

    if hpAmount and hpAmount > 0 then
        pet.hp = math.min(pet.maxHp, pet.hp + hpAmount)
    end
    if mpAmount and mpAmount > 0 then
        pet.mp = math.min(pet.maxMp, pet.mp + mpAmount)
    end
end

function M.FullHealPet(petIndex)
    local p = PlayerData.GetPlayer()
    if not p or not p.pets then return end

    local pet = p.pets[petIndex]
    if not pet then return end

    pet.hp = pet.maxHp
    pet.mp = pet.maxMp
end

function M.FullHealAllPets()
    local p = PlayerData.GetPlayer()
    if not p or not p.pets then return end

    for _, pet in ipairs(p.pets) do
        pet.hp = pet.maxHp
        pet.mp = pet.maxMp
    end
end

-- ============================================================================
-- 初始化(新角色赠送宠物)
-- ============================================================================

function M.InitNewCharacter()
    local p = PlayerData.GetPlayer()
    if not p then return end

    p.pets = p.pets or {}

    if #p.pets > 0 then return end

    local elementPetMap = {
        GOLD  = "pet_wolf",
        WOOD  = "pet_crane",
        WATER = "pet_tortoise",
        FIRE  = "pet_fox",
        EARTH = "pet_bear",
    }

    local templateId = elementPetMap[p.element] or "pet_wolf"
    local pet = PetData.CreatePetInstance(templateId, 2, 1)
    if pet then
        pet.isActive = true
        table.insert(p.pets, pet)
        p.activePet = 1
        print("[PetManager] Starter pet granted: " .. pet.name)
    end
end

-- ============================================================================
-- 排序宠物
-- ============================================================================

function M.SortPets()
    local p = PlayerData.GetPlayer()
    if not p or not p.pets then return end

    local activeUid = nil
    for _, pet in ipairs(p.pets) do
        if pet.isActive then activeUid = pet.uid; break end
    end

    table.sort(p.pets, function(a, b)
        if a.isActive ~= b.isActive then
            return a.isActive
        end
        if a.quality ~= b.quality then
            return a.quality > b.quality
        end
        return a.level > b.level
    end)

    if activeUid then
        for i, pet in ipairs(p.pets) do
            if pet.uid == activeUid then
                p.activePet = i
                break
            end
        end
    end

    PlayerData.Save()
end

-- ============================================================================
-- 选中宠物索引（跨界面共享）
-- ============================================================================
local selectedPetIndex_ = nil

function M.GetSelectedPetIndex()
    local pets = M.GetPets()
    if #pets == 0 then return 1 end
    if not selectedPetIndex_ or selectedPetIndex_ < 1 or selectedPetIndex_ > #pets then
        selectedPetIndex_ = M.GetActivePetIndex() or 1
    end
    return selectedPetIndex_
end

function M.SetSelectedPetIndex(idx)
    selectedPetIndex_ = idx
end

function M.GetSelectedPet()
    local idx = M.GetSelectedPetIndex()
    return M.GetPetAt(idx), idx
end

-- ============================================================================
-- 辅助函数
-- ============================================================================

function M.GetDisplayName(pet)
    if not pet then return "" end
    return pet.nickname or pet.name
end

function M.GetPetSummary(pet)
    if not pet then return "nil" end
    local q = PetData.GetQuality(pet.quality)
    local score = PetData.GetAptitudeScore(pet)
    local grade = PetData.GetAptitudeGrade(score)
    return string.format("[%s] %s Lv.%d %s 资质:%d(%s) 亲密度:%d 寿命:%d HP:%d/%d",
        q.name,
        pet.nickname or pet.name,
        pet.level,
        PetData.PetTypeNames[pet.petType] or "",
        score, grade,
        pet.intimacy or 0, pet.lifespan or 0,
        pet.hp, pet.maxHp
    )
end

return M

-- ============================================================================
-- ForgeManager.lua - 一比一问道端游锻造系统
-- 打造、炼化(蓝→粉→金→绿)、改造(+12/失败降级/保护符/完成度)、
-- 强化(黑水晶+圣水晶+完成度)、拆分(改4及以下)、重组(白装基底)、
-- 分解、属性转换(天换石)、粉材合成、共鸣
-- ============================================================================

local ForgeData      = require "Config.ForgeData"
local GameConfig     = require "Config.GameConfig"
local PlayerData     = require "Core.PlayerData"
local InventoryManager = require "Systems.InventoryManager"
local ItemData       = require "Systems.ItemData"
local SuitSystem     = require "Systems.SuitSystem"
local QuestManager   = require "Systems.QuestManager"

-- bag slot 物品统一解包：InventoryManager.AddItem 存装备为 { item = equipObj, qty = 1 }
-- 直接 p.bag[i] 拿到的 slot 含 .item 层，需用此函数拆出实际物品
local function unwrap(slot)
    if not slot then return nil end
    return slot.item or slot
end

-- 安全访问 p.bag：p.bag 为 nil 时不崩溃
local function safeBag(p)
    if not p then return {} end
    p.bag = p.bag or {}
    return p.bag
end

local M = {}

function M.InitNewCharacter(p)
    if not p then return end
    p.forgeData = p.forgeData or {
        refineLog = {},
        dailyRefine = 0,
        lastReset = "0",
        suitPhase = nil,
        resonanceActive = false,
    }
    if p.equipment then
        local phaseCount = {}
        for _, equip in pairs(p.equipment) do
            if equip.suit and equip.element then
                phaseCount[equip.element] = (phaseCount[equip.element] or 0) + 1
            end
        end
        local bestPhase = nil
        local bestCount = 0
        for phase, cnt in pairs(phaseCount) do
            if cnt > bestCount then
                bestPhase = phase
                bestCount = cnt
            end
        end
        p.forgeData.suitPhase = bestPhase
    end
end

function M.EnsureData(p)
    if not p then return end
    if not p.forgeData then M.InitNewCharacter(p) end
end

function M.CheckDailyReset(p)
    if not p or not p.forgeData then return end
    local today = os.date("%Y%m%d")
    if today ~= (p.forgeData.lastReset or "0") then
        p.forgeData.dailyRefine = 0
        p.forgeData.lastReset = today
    end
end

-- ============================================================================
--  打造装备
--  官方规则：用材料打造白装基底，品质随机
-- ============================================================================
function M.CraftEquip(recipeId)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    M.EnsureData(p)
    p.money = p.money or {}

    local recipe = nil
    for _, r in ipairs(ForgeData.CraftRecipes) do
        if r.id == recipeId then recipe = r; break end
    end
    if not recipe then return false, "配方不存在" end
    if p.level < recipe.level then return false, "需要达到" .. recipe.level .. "级才能打造" end

    for matId, needCount in pairs(recipe.materials) do
        local hasCount = InventoryManager.CountItem(matId)
        if hasCount < needCount then return false, "材料不足: 缺少" .. matId end
    end
    if (p.money.silver or 0) < recipe.costSilver then return false, "银元宝不足" end

    for matId, needCount in pairs(recipe.materials) do
        InventoryManager.RemoveItemById(matId, needCount)
    end
    p.money.silver = (p.money.silver or 0) - recipe.costSilver

    local rand = math.random()
    local quality = 1
    if rand > 0.97 then quality = 5
    elseif rand > 0.90 then quality = 4
    elseif rand > 0.70 then quality = 3
    elseif rand > 0.40 then quality = 2
    end

    local equip = ItemData.CreateEquipInstance(recipeId, quality, recipe.level)
    if not equip then
        -- CreateEquipInstance failed, refund materials
        for matId, needCount in pairs(recipe.materials) do
            InventoryManager.AddItem({ id = matId, type = "material", count = needCount })
        end
        p.money.silver = (p.money.silver or 0) + recipe.costSilver
        return false, "装备生成失败，材料已退还"
    end

    if not InventoryManager.AddItem(equip) then
        -- 背包满：退还材料
        for matId, needCount in pairs(recipe.materials) do
            InventoryManager.AddItem({ id = matId, type = "material", count = needCount })
        end
        p.money.silver = (p.money.silver or 0) + recipe.costSilver
        return false, "背包已满，材料已退还"
    end

    PlayerData.Save()
    QuestManager.UpdateProgress("craft_equip", "any", 1)
    local qName = ItemData.GetQuality(quality).name
    return true, "打造成功！获得" .. recipe.name .. "（" .. qName .. "）", equip
end

-- ============================================================================
--  炼化系统（蓝→粉→金→绿）
--  【1:1 问道端游规则】
--  蓝→粉：1个粉水晶 + 3个金色粉材 + 银两 → 100%成功 → 粉色装备（1条粉色属性）
--  粉→金：黄水晶(1-6颗) + 3个金色粉材 + 银两
--         1-2颗只升级品质(toQuality=4)，不加黄属性，100%成功
--         3-6颗有成功率和黄属性，放越多成功率越高
--  金→绿：1个超级绿水晶 + 5个金色粉材 + 银两 → 100%成功 → 可选相性（套装）
--  再次炼化：如果装备已有所属品质的属性，提示玩家可替换
-- ============================================================================
function M.CraftRefineQuality(bagIndex, targetPhase, crystalCount)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    M.EnsureData(p)
    p.money = p.money or {}
    safeBag(p)

    local item = unwrap(p.bag[bagIndex])
    if not item or item.type ~= "equip" then return false, "请选择一件装备" end

    local currentQ = item.quality or 1
    local craftCfg = nil
    for _, cfg in ipairs(ForgeData.RefineCraft) do
        if cfg.fromQuality == currentQ then craftCfg = cfg; break end
    end
    if not craftCfg then
        if currentQ >= 5 then return false, "已达最高品质（绿色）" end
        return false, "该品质无法炼化"
    end

    if (item.level or 1) < (craftCfg.minLevel or 1) then
        return false, "需要" .. craftCfg.minLevel .. "级以上的装备才能炼化"
    end

    -- ==========================================================================
    -- 金色粉材检查与消耗（问道1:1：粉材等级需≥装备等级）
    -- ==========================================================================
    local dustId = ItemData.GetGoldDustLevel(item.level)
    local needGoldDust = craftCfg.needGoldDust or 0
    if needGoldDust > 0 then
        if not dustId then
            return false, "未找到匹配的金色粉材"
        end
        local hasDust = InventoryManager.CountItem(dustId)
        if hasDust < needGoldDust then
            local dustName = (dustId == "gold_dust_high") and "高级金色粉材" or "金色粉材"
            return false, "需要" .. dustName .. " x" .. needGoldDust
        end
    end

    -- ==========================================================================
    -- 蓝→粉检查（quality=2时：粉水晶类型检查）
    -- 问道规则：蓝→粉使用粉水晶（pink_crystal）
    -- ==========================================================================
    if craftCfg.fromQuality == 2 then
        -- 蓝→粉使用粉水晶（pink_crystal），数据配置已确保正确
        -- 此处确保 needItem 不会误用
        if craftCfg.needItem ~= "pink_crystal" then
            return false, "蓝→粉炼化需要粉水晶"
        end
    end

    -- ==========================================================================
    -- 黄水晶消耗逻辑（粉→金：1-2颗只升品质不加黄属性，3-6颗有黄属性）
    -- ==========================================================================
    local actualCount = craftCfg.needCount
    local actualSuccessRate = craftCfg.successRate
    local addYellowAttr = true  -- 是否加黄属性

    if craftCfg.needItem == "gold_crystal" then
        crystalCount = crystalCount or craftCfg.needCount
        crystalCount = math.max(1, math.min(6, math.floor(crystalCount)))

        if crystalCount < (craftCfg.minCrystalForAttr or 3) then
            -- 1-2颗：只升级品质(toQuality=4)，不加黄属性，100%成功
            actualCount = crystalCount
            actualSuccessRate = 1.0
            addYellowAttr = false
        else
            -- 3-6颗：有黄属性，成功率按数量计算
            actualCount = crystalCount
            actualSuccessRate = ForgeData.CalcRefineQualitySuccessRate(craftCfg, crystalCount)
            addYellowAttr = true
        end
    end

    -- 检查主材料（粉水晶/黄水晶/绿水晶）
    if InventoryManager.CountItem(craftCfg.needItem) < actualCount then
        return false, "材料不足，需要" .. craftCfg.needItem .. " x" .. actualCount
    end
    if (p.money.silver or 0) < craftCfg.needSilver then return false, "银元宝不足" end

    -- ==========================================================================
    -- 消耗材料
    -- ==========================================================================
    InventoryManager.RemoveItemById(craftCfg.needItem, actualCount)
    if needGoldDust > 0 and dustId then
        InventoryManager.RemoveItemById(dustId, needGoldDust)
    end
    p.money.silver = (p.money.silver or 0) - craftCfg.needSilver

    -- 判断装备是否已有该品质的属性（再次炼化时提示可替换）
    local newQuality = craftCfg.toQuality
    local qKey = ItemData.GetQuality(newQuality).key
    if item.quality and item.quality >= newQuality then
        PlayerData.Save()
        return true, "该装备已是" .. (ItemData.GetQuality(newQuality).name or "") .. "品质，再次炼化将替换原有属性"
    end

    -- 成功率判定
    local success = math.random() < actualSuccessRate
    if not success then
        PlayerData.Save()
        return false, "炼化失败，材料已消耗"
    end

    -- ==========================================================================
    -- 炼化成功：升级品质
    -- ==========================================================================
    item.quality = newQuality
    item.sellPrice = math.floor(item.sellPrice * 1.5 + 0.5)

    -- 绿装处理（套装相性）
    if craftCfg.isSuit then
        local validPhases = { GOLD=true, WOOD=true, WATER=true, FIRE=true, EARTH=true }
        if not targetPhase or not validPhases[targetPhase] then
            return false, "请选择正确的五行相性（金木水火土）"
        end
        item.element = targetPhase
        item.suit = "wu_xing"
        local phaseMap = { GOLD = "金", WOOD = "木", WATER = "水", FIRE = "火", EARTH = "土" }
        item.suitPhaseName = phaseMap[targetPhase] or targetPhase
    end

    -- 生成附加属性
    -- 粉→金且1-2颗黄水晶：不加黄属性，只升级品质
    if addYellowAttr then
        local newAttrs = ForgeData.GenerateExtraAttrs(qKey, item.level)
        for _, attr in ipairs(newAttrs) do
            table.insert(item.bonusStats, attr)
        end
    end

    PlayerData.RecalcCombat(p)
    PlayerData.Save()
    local qName = ItemData.GetQuality(newQuality).name
    return true, "炼化成功！品质提升至" .. qName
end

-- ============================================================================
--  改造（强化+1到+12）
--  【1:1 问道端游核心规则】
--  改造道具：武器用超级灵石，防具用超级晶石
--  1-3级 100%成功，消耗1颗
--  4级+ 有失败，消耗1-6颗，数量影响成功率
--  失败降级规则（问道最核心）：
--    - 改4以上失败（改4及更高），通过完成度系统累积进度（非直接归零）
--    - 使用保护符(useProtectStone=true)：失败不降级，只累计完成度
--  完成度机制：失败时增加完成度，完成度满100%时强制成功并清零完成度
--  改5奖励：额外增加所有属性
-- ============================================================================
function M.RefineEquip(bagIndex, useProtectStone, stoneCount)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    M.EnsureData(p)
    M.CheckDailyReset(p)
    p.money = p.money or {}
    safeBag(p)

    local item = unwrap(p.bag[bagIndex])
    if not item or item.type ~= "equip" then return false, "请选择一件装备" end

    local currentRefine = item.refine or 0
    if currentRefine >= 12 then return false, "已达最高改造等级（改十二）" end

    local nextLevel = nil
    for _, lv in ipairs(ForgeData.RefineLevels) do
        if lv.level == currentRefine + 1 then nextLevel = lv; break end
    end
    if not nextLevel then return false, "已达最高改造等级（改十二）" end

    local stoneId = ForgeData.GetRefineStoneId(item.slot)
    if not stoneId then return false, "未知的装备部位" end

    stoneCount = stoneCount or nextLevel.minStone
    stoneCount = math.max(nextLevel.minStone, math.min(nextLevel.maxStone, stoneCount))

    local hasStones = InventoryManager.CountItem(stoneId)
    if hasStones < stoneCount then
        return false, (stoneId == "super_ling_shi" and "超级灵石" or "超级晶石") .. "不足，需要" .. stoneCount .. "个"
    end
    if (p.money.silver or 0) < nextLevel.costSilver then return false, "银元宝不足" end

    -- 保护符检查（使用则消耗）
    if useProtectStone then
        local hasProtect = InventoryManager.CountItem("item_talisman")
        if hasProtect < 1 then return false, "保护符不足" end
    end

    -- 初始化完成度
    if not item.refineCompletion then item.refineCompletion = 0 end
    if currentRefine == 0 then item.refineCompletion = 0 end
    item.refine = item.refine or 0
    item.refineCompletion = item.refineCompletion or 0

    local actualSuccessRate = ForgeData.CalcRefineSuccessRate(nextLevel, stoneCount)

    -- 消耗材料
    InventoryManager.RemoveItemById(stoneId, stoneCount)
    p.money.silver = (p.money.silver or 0) - nextLevel.costSilver
    if useProtectStone then
        InventoryManager.RemoveItemById("item_talisman", 1)
    end

    local success = math.random() < actualSuccessRate

    if success then
        -- 改造成功
        item.refine = currentRefine + 1
        item.refineCompletion = 0
        PlayerData.RecalcCombat(p)
        PlayerData.Save()
        -- 套装级联：锻造后装备变了，检查套装激活
        M.CheckAndActivateResonance()
        -- 共鸣级联：强化等级变化后重新计算
        local EqResonance = require "Systems.EquipResonanceManager"
        EqResonance.CalcResonance(p)
        return true, "改造成功！" .. item.name .. " → " .. nextLevel.name
    else
        -- ====================================================================
        -- 【问道1:1核心规则】失败处理
        -- ====================================================================

        if useProtectStone then
            -- 使用保护符：失败不降级，只累计完成度
            local completionGain = math.floor(100 / (6 - stoneCount + 1) * (0.5 + math.random() * 0.5))
            item.refineCompletion = math.min(100, (item.refineCompletion or 0) + completionGain)

            if item.refineCompletion >= 100 then
                -- 完成度满，强制成功
                item.refineCompletion = 0
                item.refine = currentRefine + 1
                PlayerData.RecalcCombat(p)
                PlayerData.Save()
                M.CheckAndActivateResonance()
                local EqResonance = require "Systems.EquipResonanceManager"
                EqResonance.CalcResonance(p)
                return true, "保护符生效，完成度达到100%，改造成功！" .. item.name .. " → " .. nextLevel.name
            else
                PlayerData.RecalcCombat(p)
                PlayerData.Save()
                return true, "改造失败（保护符生效，等级不变），完成度" .. item.refineCompletion .. "%"
            end
        else
            -- 未使用保护符
            -- 问道1:1规则：
            --   改1-3：100%成功不会走到这里
            --   改4(level=4→5)：失败只增加完成度，改造等级不变
            --   改5+(level>=5→level+1)：失败时改造等级降低1级 + 增加完成度
            --   问道端游设定：5上6失败掉到4
            local currentTargetLevel = currentRefine + 1  -- 当前目标的改造等级
            local levelDrop = false
            if currentRefine >= 5 then
                -- 改5及以上（当前装备改5+，目标改6+）：失败掉1级
                levelDrop = true
            end

            local completionGain = math.floor(100 / (6 - stoneCount + 1) * (0.5 + math.random() * 0.5))
            item.refineCompletion = math.min(100, (item.refineCompletion or 0) + completionGain)

            if item.refineCompletion >= 100 then
                item.refineCompletion = 0
                item.refine = currentRefine + 1
                PlayerData.RecalcCombat(p)
                PlayerData.Save()
                M.CheckAndActivateResonance()
                local EqResonance = require "Systems.EquipResonanceManager"
                EqResonance.CalcResonance(p)
                return true, "完成度达到100%，改造成功！" .. item.name .. " → " .. nextLevel.name
            elseif levelDrop then
                -- 改5及以上失败：掉1级
                local oldRefine = currentRefine
                item.refine = math.max(0, currentRefine - 1)
                item.refineCompletion = 0
                PlayerData.RecalcCombat(p)
                PlayerData.Save()
                -- 套装级联：装备变了
                M.CheckAndActivateResonance()
                local EqResonance = require "Systems.EquipResonanceManager"
                EqResonance.CalcResonance(p)
                return true, "改造失败！" .. item.name .. "从改" .. oldRefine .. "掉到改" .. item.refine .. "，完成度" .. (item.refineCompletion or 0) .. "%"
            else
                PlayerData.RecalcCombat(p)
                PlayerData.Save()
                return true, "改造失败，完成度" .. item.refineCompletion .. "%"
            end
        end
    end
end

-- ============================================================================
--  强化附加属性（超级圣水晶+同属性超级黑水晶提升词条数值）
--  【1:1 问道端游规则】
--  消耗：1颗同等级同属性超级黑水晶 + 1颗超级圣水晶
--  失败：黑水晶不消耗（返回），累计完成度，100%必成
-- ============================================================================
function M.EnhanceBonusAttr(bagIndex, attrIndex, blackCrystalBagIndex)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    p.money = p.money or {}
    safeBag(p)

    local item = unwrap(p.bag[bagIndex])
    if not item or item.type ~= "equip" then return false, "请选择一件装备" end
    if not item.bonusStats or #item.bonusStats == 0 then return false, "该装备没有附加属性" end

    local attr = item.bonusStats[attrIndex]
    if not attr then return false, "属性索引无效" end

    local currentEnhance = attr.enhancedLevel or 0
    local nextCfg = nil
    for _, cfg in ipairs(ForgeData.BonusEnhance) do
        if cfg.enhanceLevel == currentEnhance + 1 then nextCfg = cfg; break end
    end
    if not nextCfg then return false, "该属性已达最高强化等级" end
    if attr.value >= attr.maxValue then return false, "该属性值已达上限" end

    -- 【修改】根据等级选择圣水晶类型：<60级用圣水晶，>=60级用超级圣水晶
    local saintCrystalId = "saint_crystal"
    local saintCrystalName = "圣水晶"
    if (item.level or 0) >= 60 then
        saintCrystalId = "super_saint_crystal"
        saintCrystalName = "超级圣水晶"
    end
    -- 检查圣水晶
    if InventoryManager.CountItem(saintCrystalId) < nextCfg.costSaintCrystal then
        return false, saintCrystalName .. "不足，需要" .. nextCfg.costSaintCrystal .. "个"
    end
    -- 检查同等级同属性超级黑水晶
    local blackCrystal = nil
    local bcBagIndex = blackCrystalBagIndex
    if bcBagIndex then
        local bc = unwrap(p.bag[bcBagIndex])
        if bc then
            local bcItem = bc
            if bcItem.extractAttr and bcItem.extractAttr.stat == attr.stat and (bcItem.extractLevel or 0) >= (item.level or 0) - 9 then
                blackCrystal = bcItem
            end
        end
    end
    if not blackCrystal then
        -- 自动从背包搜索匹配的黑水晶
        for i, slot in ipairs(p.bag or {}) do
            local sItem = unwrap(slot)
            if sItem.extractAttr and sItem.extractAttr.stat == attr.stat and (sItem.extractLevel or 0) >= (item.level or 0) - 9 then
                blackCrystal = sItem
                bcBagIndex = i
                break
            end
        end
    end
    if not blackCrystal then
        return false, "需要1颗与装备等级相近且属性相同的超级黑水晶"
    end

    if (p.money.silver or 0) < nextCfg.costSilver then return false, "银元宝不足" end

    -- 消耗圣水晶和银两
    InventoryManager.RemoveItemById(saintCrystalId, nextCfg.costSaintCrystal)
    p.money.silver = (p.money.silver or 0) - nextCfg.costSilver

    -- 初始化完成度
    if not attr.enhanceCompletion then attr.enhanceCompletion = 0 end

    local success = math.random() < nextCfg.successRate
    if success then
        -- 成功：消耗黑水晶，属性提升
        local bcRef = bcBagIndex
        local bcQty = (p.bag[bcRef].qty or 1)
        if bcQty <= 1 then
            table.remove(p.bag, bcRef)
        else
            p.bag[bcRef].qty = bcQty - 1
        end

        local factor = nextCfg.minFactor + math.random() * (nextCfg.maxFactor - nextCfg.minFactor)
        attr.value = math.min(attr.maxValue, math.floor(attr.value * factor + 0.5))
        attr.enhancedLevel = (attr.enhancedLevel or 0) + 1
        attr.enhanceCompletion = 0
        PlayerData.RecalcCombat(p)
        PlayerData.Save()
        return true, "强化附加属性成功！" .. (ItemData.StatNames[attr.stat] or attr.stat) .. " → " .. attr.value
    else
        -- 失败：黑水晶不消耗（已消耗的超级圣水晶与银两不返还）
        -- 累加完成度
        attr.enhanceCompletion = math.min(100, (attr.enhanceCompletion or 0) + (nextCfg.completionPerFail or 10))

        if attr.enhanceCompletion >= 100 then
            -- 完成度满：强制成功，需消耗黑水晶
            local bcRef = bcBagIndex
            local bcQty = (p.bag[bcRef].qty or 1)
            if bcQty <= 1 then
                table.remove(p.bag, bcRef)
            else
                p.bag[bcRef].qty = bcQty - 1
            end

            attr.enhanceCompletion = 0
            local factor = nextCfg.minFactor + math.random() * (nextCfg.maxFactor - nextCfg.minFactor)
            attr.value = math.min(attr.maxValue, math.floor(attr.value * factor + 0.5))
            attr.enhancedLevel = (attr.enhancedLevel or 0) + 1
            PlayerData.RecalcCombat(p)
            PlayerData.Save()
            return true, "完成度达到100%，强化成功！" .. (ItemData.StatNames[attr.stat] or attr.stat) .. " → " .. attr.value
        end

        PlayerData.Save()
        return true, "强化失败（黑水晶已返还），完成度" .. attr.enhanceCompletion .. "%"
    end
end

-- ============================================================================
--  装备拆分
--  【1:1 问道端游规则】
--  官方限制：只能拆分改造成功≤4的装备，即 refine <= 4
--  条件：等级≥50，仅蓝色/粉色/金色品质，有附加属性
--  消耗：1颗超级黑水晶（必需要）
--  可选：使用混沌玉则100%成功率，否则50%成功率
--  成功：随机提取1条属性到超级黑水晶（带等级和部位信息）
-- ============================================================================
function M.SplitEquip(bagIndex, useChaosJade)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    p.money = p.money or {}
    safeBag(p)

    local item = unwrap(p.bag[bagIndex])
    if not item or item.type ~= "equip" then return false, "请选择一件装备" end
    -- 【修复】官方：只能拆分改造成功≤4的装备，即 refine <= 4
    if item.refine and item.refine > 4 then return false, "改造超过4级的装备无法拆分" end
    -- 保留其他检查
    if (item.level or 1) < 50 then return false, "需要50级以上的装备才能拆分" end
    local q = item.quality or 1
    if q < 2 or q > 4 then return false, "只能拆分蓝色/粉色/金色装备" end
    if not item.bonusStats or #item.bonusStats == 0 then return false, "该装备没有可拆分的属性" end

    if useChaosJade then
        local hasJade = InventoryManager.CountItem("chaos_jade")
        if hasJade < 1 then return false, "混沌玉不足" end
    end

    -- 【修改】根据装备等级选择黑水晶类型：≤60级用普通黑水晶，>60级用超级黑水晶
    local blackCrystalId = "black_crystal"
    local blackCrystalName = "黑水晶"
    if (item.level or 1) > 60 then
        blackCrystalId = "black_crystal_super"
        blackCrystalName = "超级黑水晶"
    end
    local hasBlackCrystal = InventoryManager.CountItem(blackCrystalId)
    if hasBlackCrystal < 1 then return false, "需要1个" .. blackCrystalName end

    -- 消耗材料
    InventoryManager.RemoveItemById(blackCrystalId, 1)
    if useChaosJade then InventoryManager.RemoveItemById("chaos_jade", 1) end

    -- 成功率判定（使用混沌玉则100%）
    if not useChaosJade then
        if math.random() > 0.5 then
            PlayerData.Save()
            return false, "拆分失败，" .. blackCrystalName .. "已消耗"
        end
    end

    -- 随机选择一条属性提取
    local attrIdx = math.random(1, #item.bonusStats)
    local extractedAttr = item.bonusStats[attrIdx]
    table.remove(item.bonusStats, attrIdx)

    -- 生成超级黑水晶（含提取属性、等级、部位信息）
    local blackCrystalItem = {
        id = "black_crystal_super_attr_" .. extractedAttr.stat,
        name = "超级黑水晶（" .. (ItemData.StatNames[extractedAttr.stat] or extractedAttr.stat) .. "）",
        type = "material",
        count = 1,
        extractAttr = extractedAttr,
        extractLevel = item.level,
        extractSlot = item.slot,
    }
    InventoryManager.AddItem(blackCrystalItem)

    -- 如果装备没有属性了，移除装备
    if #item.bonusStats == 0 then
        table.remove(p.bag, bagIndex)
    end

    PlayerData.Save()
    return true, "拆分成功！获得" .. blackCrystalItem.name
end

-- ============================================================================
--  装备重组（3颗同等级同部位不同属性黑水晶 + 白色装备 → 蓝色装备）
--  【1:1 问道端游规则】
--  3颗超级黑水晶（同等级/同部位/不同属性）+ 白色装备 → 必定成功 → 蓝色装备
--  新装备继承3条黑水晶属性
-- ============================================================================
function M.RecombineEquip(targetSlot, crystalBagIndices, whiteEquipBagIndex)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    if not crystalBagIndices or #crystalBagIndices < 3 then return false, "需要3颗超级黑水晶" end
    safeBag(p)

    -- 检查白色装备基底
    if not whiteEquipBagIndex then return false, "请选择一件白色装备作为基底" end
    local baseEquip = unwrap(p.bag[whiteEquipBagIndex])
    if not baseEquip then return false, "白色装备不存在" end
    if baseEquip.type ~= "equip" then return false, "请选择一件装备作为基底" end
    if (baseEquip.quality or 1) ~= 1 then return false, "需要白色品质的装备作为基底" end
    if baseEquip.slot ~= targetSlot then return false, "基底装备部位必须与目标部位相同" end

    local crystals = {}
    local usedStats = {}
    local targetLevel = nil

    for i, idx in ipairs(crystalBagIndices) do
        local slot = p.bag[idx]
        if not slot then return false, "第" .. i .. "个物品不存在" end
        local sItem = unwrap(slot)
        local itemId = sItem.id or ""
        if not string.find(itemId, "black_crystal_super") then
            return false, "第" .. i .. "个物品不是超级黑水晶"
        end
        if not sItem.extractAttr then return false, "第" .. i .. "个黑水晶没有提取属性" end
        if sItem.extractSlot ~= targetSlot then return false, "所有黑水晶必须与目标部位相同" end

        if targetLevel == nil then
            targetLevel = sItem.extractLevel
        elseif sItem.extractLevel ~= targetLevel then
            return false, "所有黑水晶必须等级相同"
        end

        if usedStats[sItem.extractAttr.stat] then return false, "属性不能重复" end
        usedStats[sItem.extractAttr.stat] = true

        table.insert(crystals, sItem)
    end

    -- 消耗白色装备和黑水晶
    table.remove(p.bag, whiteEquipBagIndex)
    -- 调整黑水晶索引（白色已移除，水晶索引可能变化）
    local adjustedIndices = {}
    for _, idx in ipairs(crystalBagIndices) do
        if idx > whiteEquipBagIndex then
            table.insert(adjustedIndices, idx - 1)
        else
            table.insert(adjustedIndices, idx)
        end
    end
    table.sort(adjustedIndices, function(a, b) return a > b end)
    for _, idx in ipairs(adjustedIndices) do
        table.remove(p.bag, idx)
    end

    local newEquip = {
        uid = "recomb_" .. os.clock(),
        name = "重组·" .. (ItemData.SlotNames[targetSlot] or targetSlot),
        slot = targetSlot,
        type = "equip",
        quality = 2,
        level = targetLevel or 1,
        levelReq = targetLevel or 1,
        stats = { attack = 10 + (targetLevel or 1) * 0.5, defense = 5 + (targetLevel or 1) * 0.3 },
        bonusStats = {},
        refine = 0,
        sellPrice = 100,
        isBound = false,
    }
    for _, crystal in ipairs(crystals) do
        table.insert(newEquip.bonusStats, crystal.extractAttr)
    end

    if not InventoryManager.AddItem(newEquip) then
        -- 背包满：退还白色装备和黑水晶
        table.insert(p.bag, baseEquip)
        for _, crystal in ipairs(crystals) do
            table.insert(p.bag, crystal)
        end
        return false, "背包已满，材料已退还"
    end

    PlayerData.Save()
    return true, "重组成功！获得" .. newEquip.name
end

-- ============================================================================
--  属性转换（ConvertEquipAttribute）
--  【1:1 问道端游规则】
--  用途：改变装备穿戴要求（力量/敏捷/灵力/体质）
--  消耗：1颗天换石(tianhuan_stone) + 1颗带属性黑水晶
--  效果：随机改变装备的需求属性类型
--  参数：bagIndex（装备索引），crystalBagIndex（黑水晶索引）
--  返回：(bool, message)
-- ============================================================================
function M.ConvertEquipAttribute(bagIndex, crystalBagIndex)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    p.money = p.money or {}
    safeBag(p)

    local item = unwrap(p.bag[bagIndex])
    if not item or item.type ~= "equip" then return false, "请选择一件装备" end

    -- 检查天换石
    local hasStone = InventoryManager.CountItem("tianhuan_stone")
    if hasStone < 1 then return false, "需要1颗天换石" end

    -- 检查并消耗黑水晶
    if not crystalBagIndex then return false, "请选择一颗带属性黑水晶" end
    local sItem = unwrap(p.bag[crystalBagIndex])
    if not sItem then return false, "黑水晶不存在" end
    if not sItem.extractAttr then return false, "该黑水晶没有提取属性" end

    -- 消耗天换石
    InventoryManager.RemoveItemById("tianhuan_stone", 1)

    -- 消耗黑水晶
    local bcQty = (p.bag[crystalBagIndex].qty or 1)
    if bcQty <= 1 then
        table.remove(p.bag, crystalBagIndex)
    else
        p.bag[crystalBagIndex].qty = bcQty - 1
    end

    -- 属性类型池（装备需求属性）
    local reqAttrPool = { "strength", "agility", "intelligence", "vitality" }
    -- 随机选择一个新的需求属性类型（不保留旧类型）
    local currentReq = item.requireStat or "strength"
    local newReq = currentReq
    while newReq == currentReq do
        newReq = reqAttrPool[math.random(#reqAttrPool)]
    end

    -- 应用新需求属性
    item.requireStat = newReq
    local reqNames = {
        strength = "力量",
        agility = "敏捷",
        intelligence = "灵力",
        vitality = "体质",
    }
    local reqName = reqNames[newReq] or newReq

    PlayerData.Save()
    return true, "属性转换成功！装备需求属性已变为" .. reqName
end

-- ============================================================================
--  分解（装备分解回收材料）
--  【1:1 问道端游规则】
--  根据品质和改造等级返回不同材料
--  【修改】粉色及以上概率出金色粉材，绿色保底出金色粉材
--  改造等级≥3额外产出灵石/晶石
-- ============================================================================
function M.DecomposeEquip(bagIndex)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    p.money = p.money or {}
    safeBag(p)

    local item = unwrap(p.bag[bagIndex])
    if not item or item.type ~= "equip" then return false, "请选择一件装备分解" end

    local returnMaterials = {}
    local q = item.quality or 1
    if q <= 1 then
        returnMaterials = { iron_ore = 1 }
    elseif q == 2 then
        returnMaterials = { iron_ore = 2, beast_leather = 1 }
    elseif q == 3 then
        returnMaterials = { iron_ore = 3, spirit_stone = 2, demon_core = 1 }
        -- 粉色：30%概率出金色粉材
        if math.random() < 0.3 then
            returnMaterials.gold_dust = (returnMaterials.gold_dust or 0) + 1
        end
    elseif q == 4 then
        returnMaterials = { iron_ore = 5, spirit_stone = 4, demon_core = 2 }
        -- 金色：30%概率出金色粉材
        if math.random() < 0.3 then
            returnMaterials.gold_dust = (returnMaterials.gold_dust or 0) + 1
        end
    elseif q >= 5 then
        returnMaterials = { iron_ore = 8, spirit_stone = 6, demon_core = 3 }
        -- 绿色：保底出1个金色粉材
        returnMaterials.gold_dust = (returnMaterials.gold_dust or 0) + 1
    end

    local refineBonus = (item.refine or 0) * 2
    if refineBonus > 0 then returnMaterials.iron_ore = (returnMaterials.iron_ore or 0) + refineBonus end

    -- 改造等级≥3额外产出灵石/晶石
    local refineLevel = item.refine or 0
    if refineLevel >= 3 then
        local stoneId = ForgeData.GetRefineStoneId(item.slot)
        returnMaterials[stoneId] = (returnMaterials[stoneId] or 0) + 1
    end

    table.remove(p.bag, bagIndex)
    for matId, count in pairs(returnMaterials) do
        InventoryManager.AddItem({ id = matId, type = "material", count = count })
    end

    PlayerData.Save()
    return true, "分解成功！获得部分材料"
end

-- ============================================================================
--  粉材炼化（SynthesizeGoldDust）
--  【1:1 问道端游规则】
--  用途：3块同品质同等级金色粉材合成1块更高品质粉材
--  或 5块同等级同品质合成更高等级粉材
--  实现：3块 gold_dust → 1块 gold_dust_high（品质升级）
--  自动检查背包中的 gold_dust / gold_dust_high
--  返回：(bool, message)
-- ============================================================================
function M.SynthesizeGoldDust()
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    p.money = p.money or {}

    -- 方案一：3块金色粉材 → 1块高级金色粉材（品质升级）
    local normalDustCount = InventoryManager.CountItem("gold_dust")
    if normalDustCount >= 3 then
        InventoryManager.RemoveItemById("gold_dust", 3)
        InventoryManager.AddItem({
            id = "gold_dust_high",
            type = "material",
            count = 1,
        })
        PlayerData.Save()
        return true, "粉材合成成功！3块金色粉材合成1块高级金色粉材"
    end

    -- 方案二：5块高级金色粉材 → 更高等级（5块同等级同品质合成更高等级）
    local highDustCount = InventoryManager.CountItem("gold_dust_high")
    if highDustCount >= 5 then
        InventoryManager.RemoveItemById("gold_dust_high", 5)
        -- 高级金色粉材的更高等级：这里可以用材料箱或更高等级的标识
        -- 实现为：5块高级金色粉材 → 1块材料箱(可开启为随机粉材)
        InventoryManager.AddItem({
            id = "material_box",
            type = "material",
            count = 1,
        })
        PlayerData.Save()
        return true, "粉材合成成功！5块高级金色粉材合成1个材料箱"
    end

    return false, "金色粉材不足，需要3块金色粉材或5块高级金色粉材"
end

-- ============================================================================
--  品质升级（旧接口保留兼容）
-- ============================================================================
function M.UpgradeQuality(bagIndex)
    return M.CraftRefineQuality(bagIndex, nil)
end

-- ============================================================================
--  获取改造加成
-- ============================================================================
function M.GetRefineBonus(refineLevel, slot)
    return ForgeData.GetRefineBonus(refineLevel, slot)
end

-- ============================================================================
--  共振系统检查（4件同等级同相性绿装）
--  【1:1 问道端游规则】
--  4件同等级同相性绿装 → 激活套装属性 + 共鸣属性
-- ============================================================================
function M.CheckAndActivateResonance()
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end
    M.EnsureData(p)

    local equip = p.equipment
    if not equip then return false, "未穿戴装备" end

    local greenCount = 0
    local phaseCount = {}
    local levelCount = {}

    for _, eq in pairs(equip) do
        if eq and eq.quality and eq.quality >= 5 then
            greenCount = greenCount + 1
            local phase = eq.element or "NONE"
            phaseCount[phase] = (phaseCount[phase] or 0) + 1
            local lvl = eq.level or 0
            levelCount[lvl] = (levelCount[lvl] or 0) + 1
        end
    end

    if greenCount < 4 then
        p.forgeData.suitPhase = nil
        p.forgeData.resonanceActive = false
        SuitSystem.DeactivateAll()
        PlayerData.Save()
        return false, "绿装不足4件，无法激活套装"
    end

    local bestPhase = nil
    local bestCount = 0
    for phase, cnt in pairs(phaseCount) do
        if cnt > bestCount then bestPhase = phase; bestCount = cnt end
    end

    local bestLevel = nil
    local bestLvlCount = 0
    for lvl, cnt in pairs(levelCount) do
        if cnt > bestLvlCount then bestLevel = lvl; bestLvlCount = cnt end
    end

    if bestCount < 4 then
        p.forgeData.resonanceActive = false
        local cfg = ForgeData.GetResonanceConfig(bestPhase)
        if cfg then
            SuitSystem.ActivateSuit(bestPhase, cfg.bonus)
            p.forgeData.suitPhase = bestPhase
        end
        PlayerData.Save()
        return true, "套装激活：" .. (cfg and cfg.suitName or bestPhase) .. "，但未达到4件同等级，共鸣未开启"
    end

    if bestLvlCount >= 4 then
        local cfg = ForgeData.GetResonanceConfig(bestPhase)
        if cfg then
            SuitSystem.ActivateSuit(bestPhase, cfg.bonus)
            SuitSystem.ActivateResonance(cfg.resonance)
            p.forgeData.suitPhase = bestPhase
            p.forgeData.resonanceActive = true
            PlayerData.Save()
            return true, "套装共鸣激活！" .. (cfg.suitName or bestPhase) .. "→额外获得共鸣属性"
        end
    end

    local cfg = ForgeData.GetResonanceConfig(bestPhase)
    if cfg then
        SuitSystem.ActivateSuit(bestPhase, cfg.bonus)
        p.forgeData.suitPhase = bestPhase
        p.forgeData.resonanceActive = false
        PlayerData.Save()
        return true, "套装激活：" .. cfg.suitName
    end

    return false, "未找到匹配的共鸣配置"
end

return M

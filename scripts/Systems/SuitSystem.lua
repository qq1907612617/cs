-- ============================================================================
-- SuitSystem.lua - 五行套装系统（一比一问道）
-- 金木水火土五行套装、绿装明暗属性、共鸣触发
-- 配置数据从 SuitConfig 读取
-- ============================================================================

local ForgeData      = require "Config.ForgeData"
local GameConfig     = require "Config.GameConfig"
local PlayerData     = require "Core.PlayerData"
local SuitConfig     = require "Config.SuitConfig"

local M = {}

-- 当前激活的套装和共鸣
local activeSuitPhase_ = nil
local activeSuitBonus_ = {}
local activeResonance_ = {}

-- ============================================================================
-- 五行套装映射
-- ============================================================================
M.PhaseElementMap = {
    GOLD   = "金套",
    WOOD   = "木套",
    WATER  = "水套",
    FIRE   = "火套",
    EARTH  = "土套",
}

-- ============================================================================
-- 激活套装
-- ============================================================================
function M.ActivateSuit(phase, bonus)
    activeSuitPhase_ = phase
    activeSuitBonus_ = bonus or {}
    activeResonance_ = {}
end

function M.ActivateResonance(resonanceBonus)
    activeResonance_ = resonanceBonus or {}
end

function M.DeactivateAll()
    activeSuitPhase_ = nil
    activeSuitBonus_ = {}
    activeResonance_ = {}
end

function M.GetActiveSuitInfo()
    return {
        phase = activeSuitPhase_,
        phaseName = M.PhaseElementMap[activeSuitPhase_] or "无",
        bonus = activeSuitBonus_,
        resonance = activeResonance_,
    }
end

-- ============================================================================
-- 检查玩家装备中有几件绿装以及相性分布
-- ============================================================================
function M.CheckGreenEquipStats(p)
    if not p then p = PlayerData.GetPlayer() end
    if not p then return { totalGreen = 0, phaseCount = {}, levelGroups = {}, greenList = {}, mainPhase = nil, mainPhaseCount = 0, mainLevel = nil, mainLevelCount = 0 } end

    local equip = p.equipment or {}
    local result = {
        totalGreen = 0,
        phaseCount = {},
        levelGroups = {},
        greenList = {},
    }

    for slot, eq in pairs(equip) do
        if eq and eq.quality and eq.quality >= 5 then
            result.totalGreen = result.totalGreen + 1
            local phase = eq.element or "NONE"
            result.phaseCount[phase] = (result.phaseCount[phase] or 0) + 1
            local lvl = eq.level or 0
            if not result.levelGroups[lvl] then result.levelGroups[lvl] = 0 end
            result.levelGroups[lvl] = result.levelGroups[lvl] + 1
            table.insert(result.greenList, {
                slot = slot,
                name = eq.name,
                phase = phase,
                level = lvl,
                phaseName = M.PhaseElementMap[phase] or phase,
            })
        end
    end

    -- 找出最多的相性
    local bestPhase = nil
    local bestCount = 0
    for phase, cnt in pairs(result.phaseCount) do
        if cnt > bestCount then bestPhase = phase; bestCount = cnt end
    end
    result.mainPhase = bestPhase
    result.mainPhaseCount = bestCount

    -- 找出最多的等级组
    local bestLvl = nil
    local bestLvlCount = 0
    for lvl, cnt in pairs(result.levelGroups) do
        if cnt > bestLvlCount then bestLvl = lvl; bestLvlCount = cnt end
    end
    result.mainLevel = bestLvl
    result.mainLevelCount = bestLvlCount

    return result
end

-- ============================================================================
-- 根据品质等级获取对应的平铺 bonus 表
-- ============================================================================
local function _getSuitBonusByGreenLevel(greenLevel)
    if greenLevel >= 100 then
        return SuitConfig.CANGQIONG_BONUS
    end
    return SuitConfig.TIANGANG_BONUS
end

-- ============================================================================
-- 根据件数从 bonus 表取最大匹配加成
-- ============================================================================
local function _applyPieceBonus(suitBonus, cfgBonuses, greenCount)
    if greenCount < 2 then return end
    local bestPieces = 0
    for pieces, _ in pairs(cfgBonuses) do
        if greenCount >= pieces and pieces > bestPieces then
            bestPieces = pieces
        end
    end
    if bestPieces > 0 then
        for k, v in pairs(cfgBonuses[bestPieces]) do
            suitBonus[k] = (suitBonus[k] or 0) + v
        end
    end
end

-- ============================================================================
-- 计算套装总加成（用于PlayerData.RecalcCombat）
-- ============================================================================
function M.CalcTotalBonus(p)
    if not p then return {}, {} end

    -- 五行套装加成 (ForgeManager.CheckAndActivateResonance已激活)
    local suitInfo = M.GetActiveSuitInfo()
    local suitBonus = suitInfo.bonus or {}
    local resonanceBonus = suitInfo.resonance or {}

    -- ====== 绿装套装件数检测 ======
    -- 使用 CheckGreenEquipStats 统计绿装件数和等级
    -- 根据品质等级区分天罡（<100 级）或苍穹（>=100 级）
    local greenStats = M.CheckGreenEquipStats(p)
    local greenCount = greenStats.totalGreen or 0
    local greenLevel = greenStats.mainLevel or 0

    -- 根据最高品质等级选择天罡或苍穹配置
    local cfgBonuses = _getSuitBonusByGreenLevel(greenLevel)

    -- 按件数应用套装加成（2/3/4/5件套）
    _applyPieceBonus(suitBonus, cfgBonuses, greenCount)

    -- ====== 旧版名称匹配套装加成（兼容旧存档） ======
    -- 旧存档中装备可能没有 suit 字段，通过 name 做 fallback 匹配
    local equipped = p.equipment or {}
    local legacySuitDefs = {
        {
            id = "suit_tian_gang", name = "天罡套装",
            bonuses = SuitConfig.TIANGANG_BONUS,
            pieceNames = { "天罡剑", "天罡冠", "天罡甲", "天罡带", "天罡靴" },
        },
        {
            id = "suit_cang_qiong", name = "苍穹套装",
            bonuses = SuitConfig.CANGQIONG_BONUS,
            pieceNames = { "苍穹剑", "苍穹冠", "苍穹甲", "苍穹带", "苍穹靴" },
        },
    }

    for _, suitDef in ipairs(legacySuitDefs) do
        local count = 0
        for _, slotId in ipairs({"weapon", "helmet", "armor", "waist", "shoes"}) do
            local eq = equipped[slotId]
            if eq and eq.name then
                for _, pn in ipairs(suitDef.pieceNames) do
                    -- 注：string.find 匹配不可靠，仅为兼容旧存档保留
                    if eq.name == pn or string.find(eq.name, pn) then
                        count = count + 1; break end
                end
            end
        end
        if count >= 2 then
            _applyPieceBonus(suitBonus, suitDef.bonuses, count)
        end
    end

    return suitBonus, resonanceBonus
end

-- ============================================================================
-- 获取套装状态（外部查询）
-- ============================================================================
function M.GetSuitStatus(p)
    if not p then p = PlayerData.GetPlayer() end
    if not p then return {} end
    local greenInfo = M.CheckGreenEquipStats(p)
    return greenInfo
end

return M

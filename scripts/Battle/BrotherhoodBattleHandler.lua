-- ============================================================================
-- BrotherhoodBattleHandler.lua - 结拜系统战斗联动
-- 功能：战斗开始和每回合触发肝胆相照效果
-- 对接：BattleManager.StartBattle / StartNewRound
-- ============================================================================

local BrotherhoodManager = require("Systems.BrotherhoodManager")
local BuffSystem = require("Battle.BuffSystem")

local M = {}

--- 肝胆相照基础触发率（每增加一个结拜成员 +5%）
local BASE_TRIGGER_RATE_PER_MEMBER = 0.05

--- 肝胆相照恢复量 = maxHp * 0.15 + 结拜等级 * 10
local HP_RECOVER_RATIO = 0.15
local HP_RECOVER_FLAT_PER_LEVEL = 10

--- 肝胆相照 buff ID
local BUFF_GANDANXIANZHAO = "gandanxiangzhao_recover"

--- 战斗开始时检查玩家结拜关系，给同队结拜成员添加肝胆相照状态
---@param playerUnits table 玩家队伍单位列表
function M.ApplyBrotherhoodEffects(playerUnits)
    if not playerUnits or #playerUnits == 0 then return end

    -- 收集所有玩家 ID
    local playerIds = {}
    for _, unit in ipairs(playerUnits) do
        if unit and unit.playerId then
            playerIds[#playerIds + 1] = unit.playerId
        end
    end
    if #playerIds < 2 then return end

    -- 检查组内结拜关系
    local brotherPairs = {} -- { [playerId] = brotherMembers[] }
    for _, pid in ipairs(playerIds) do
        local info = BrotherhoodManager.GetPlayerBrotherhood(pid)
        if info and info.brotherhoodId then
            if not brotherPairs[info.brotherhoodId] then
                brotherPairs[info.brotherhoodId] = {}
            end
            brotherPairs[info.brotherhoodId][pid] = true
        end
    end

    for brotherhoodId, members in pairs(brotherPairs) do
        local count = 0
        for _ in pairs(members) do count = count + 1 end
        if count >= 2 then
            -- 为这些单位标记结拜关系
            for _, unit in ipairs(playerUnits) do
                if unit and unit.playerId and members[unit.playerId] then
                    unit.brotherhoodInfo = unit.brotherhoodInfo or {}
                    unit.brotherhoodInfo.brotherhoodId = brotherhoodId
                    unit.brotherhoodInfo.memberCount = count
                    -- 在战斗日志中显示
                    if M.AddLog then
                        M.AddLog("🤝 " .. (unit.name or "?") .. "有" .. count .. "位结拜兄弟并肩作战")
                    end
                end
            end
        end
    end
end

--- 每回合触发肝胆相照
---@param playerUnits table 玩家队伍
function M.TryTriggerGandanxiangzhao(playerUnits)
    if not playerUnits or #playerUnits == 0 then return end

    for _, unit in ipairs(playerUnits) do
        if unit and unit.alive and unit.brotherhoodInfo then
            local brotherhoodId = unit.brotherhoodInfo.brotherhoodId
            local memberCount = unit.brotherhoodInfo.memberCount or 2
            if brotherhoodId then
                local triggerRate = BASE_TRIGGER_RATE_PER_MEMBER * memberCount
                if math.random() < triggerRate then
                    -- 触发肝胆相照
                    local hpRecover = math.floor((unit.maxHp or 1) * HP_RECOVER_RATIO
                        + (unit.brotherhoodInfo.friendshipLevel or 0) * HP_RECOVER_FLAT_PER_LEVEL)
                    hpRecover = math.max(1, hpRecover)
                    local oldHp = unit.hp or 0
                    unit.hp = math.min((unit.maxHp or 1), oldHp + hpRecover)

                    if M.AddLog then
                        M.AddLog("💛 肝胆相照！" .. (unit.name or "?") .. "恢复" .. hpRecover .. "气血")
                    end
                end
            end
        end
    end
end

--- 清理战斗结拜状态
---@param playerUnits table
function M.ClearBrotherhoodEffects(playerUnits)
    if not playerUnits then return end
    for _, unit in ipairs(playerUnits) do
        if unit then
            unit.brotherhoodInfo = nil
        end
    end
end

--- 设置日志函数（由 BattleManager 注入）
M.AddLog = nil

return M

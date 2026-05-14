-- MarriageManager.lua - 月老红娘结婚系统
local PlayerData = require "Core.PlayerData"

local M = {}

M.MARRIAGE_LEVEL_REQ = 60
M.MARRIAGE_COST_COPPER = 50000
M.MARRIAGE_COST_SILVER = 200
M.DIVORCE_COST_COPPER = 100000
M.DIVORCE_COST_SILVER = 500

-- 问道端游夫妻亲密度上限与亲密等级
M.INTIMACY_MAX = 10000
M.INITIAL_INTIMACY = 500
M.INTIMACY_TIER_REQUIRE = {
    [1] = 0,
    [2] = 100,
    [3] = 500,
    [4] = 1000,
    [5] = 2000,
    [6] = 3500,
    [7] = 5000,
    [8] = 7000,
    [9] = 9000,
    [10] = 10000,
}

-- 夫妻技能：1-5级，升级受亲密度限制并消耗贡献/银元宝
M.COUPLE_SKILL_MAX_LEVEL = 5
M.COUPLE_SKILL_LEVEL_REQUIRE = {
    [1] = 500,
    [2] = 2000,
    [3] = 5000,
    [4] = 8000,
    [5] = 10000,
}
M.COUPLE_SKILL_UPGRADE = {
    -- nextLevel = { intimacy = 需求亲密度, contribution = 贡献消耗, silver = 银元宝消耗 }
    [2] = { intimacy = M.COUPLE_SKILL_LEVEL_REQUIRE[2], contribution = 300, silver = 150 },
    [3] = { intimacy = M.COUPLE_SKILL_LEVEL_REQUIRE[3], contribution = 600, silver = 300 },
    [4] = { intimacy = M.COUPLE_SKILL_LEVEL_REQUIRE[4], contribution = 1000, silver = 500 },
    [5] = { intimacy = M.COUPLE_SKILL_LEVEL_REQUIRE[5], contribution = 1500, silver = 800 },
}

M.DAILY_INTIMACY_RULE = {
    gift = { max = 3, intimacy = 30 },           -- 赠送礼物：每日3次，每次+30
    teamBattle = { max = 1, needBattle = 10, intimacy = 100 }, -- 组队战斗：每日1次，10场+100
    chat = { max = 5, intimacy = 20 },           -- 互诉衷肠：每日5次，每次+20
}

M.CoupleSkill = {
    { id = "couple_heart", name = "心有灵犀", desc = "夫妻同时在场时，双方道行+5%", bonusType = "daoxing", bonusValue = 0.05 },
    { id = "couple_bond", name = "情比金坚", desc = "夫妻同时在场时，双方防御+8%", bonusType = "defense", bonusValue = 0.08 },
    { id = "couple_power", name = "双修之力", desc = "夫妻同时在场时，双方攻击+5%", bonusType = "attack", bonusValue = 0.05 },
}

local function TodayKey()
    return os.date and os.date("%Y%m%d") or "0"
end

local function ClampIntimacy(value)
    value = tonumber(value) or 0
    if value < 0 then value = 0 end
    if value > M.INTIMACY_MAX then value = M.INTIMACY_MAX end
    return math.floor(value)
end

local function GetContribution(p)
    if not p then return 0 end
    if p.guildInfo and p.guildInfo.contribution ~= nil then
        return p.guildInfo.contribution or 0
    end
    return p.guildContribution or 0
end

local function AddContribution(p, delta)
    if not p then return end
    if p.guildInfo and p.guildInfo.contribution ~= nil then
        p.guildInfo.contribution = (p.guildInfo.contribution or 0) + delta
    else
        p.guildContribution = (p.guildContribution or 0) + delta
    end
end

function M.GetIntimacyTier(intimacy)
    intimacy = ClampIntimacy(intimacy)
    local tier = 0
    for lv = 1, 10 do
        local need = M.INTIMACY_TIER_REQUIRE[lv]
        if need and intimacy >= need then
            tier = lv
        end
    end
    return tier
end

function M.InitNewCharacter(p)
    if not p then return end
    p.marriageData = p.marriageData or {
        married = false,
        spouseName = "",
        spouseId = "",
        marriedDate = 0,
        intimacy = 0,
        intimacyTier = 0,
        coupleSkillLevel = 1,
        dailyIntimacyProgress = {
            resetDate = TodayKey(),
            gift = 0,
            teamBattle = 0,
            teamBattleWins = 0,
            chat = 0,
        },
    }
    p.marriageData.intimacy = ClampIntimacy(p.marriageData.intimacy or 0)
    p.marriageData.intimacyTier = M.GetIntimacyTier(p.marriageData.intimacy)
    p.marriageData.coupleSkillLevel = math.max(1, math.min(M.COUPLE_SKILL_MAX_LEVEL, tonumber(p.marriageData.coupleSkillLevel) or 1))
    p.marriageData.marriedDate = p.marriageData.marriedDate or 0
    p.marriageData.spouseName = p.marriageData.spouseName or ""
    p.marriageData.spouseId = p.marriageData.spouseId or ""
    if not p.marriageData.dailyIntimacyProgress then
        p.marriageData.dailyIntimacyProgress = {}
    end
    M.CheckDailyReset(p)
end

function M.CheckDailyReset(p)
    if not p or not p.marriageData then return end
    local today = TodayKey()
    local d = p.marriageData.dailyIntimacyProgress or {}
    if d.resetDate ~= today then
        p.marriageData.dailyIntimacyProgress = {
            resetDate = today,
            gift = 0,
            teamBattle = 0,
            teamBattleWins = 0,
            chat = 0,
        }
    else
        d.gift = d.gift or 0
        d.teamBattle = d.teamBattle or 0
        d.teamBattleWins = d.teamBattleWins or 0
        d.chat = d.chat or 0
        p.marriageData.dailyIntimacyProgress = d
    end
end

local function EnsureMarried(p)
    if not p then return false, "无角色数据" end
    M.InitNewCharacter(p)
    if not p.marriageData.married then return false, "未有道侣" end
    return true, ""
end

function M.CanMarry(p)
    if not p then return false, "无角色数据" end
    M.InitNewCharacter(p)
    if p.marriageData and p.marriageData.married then return false, "已有道侣" end
    if not p.level or p.level < M.MARRIAGE_LEVEL_REQ then return false, "需要达到" .. M.MARRIAGE_LEVEL_REQ .. "级" end
    p.money = p.money or {}
    if (p.money.copper or 0) < M.MARRIAGE_COST_COPPER then return false, "铜钱不足" .. M.MARRIAGE_COST_COPPER end
    if (p.money.silver or 0) < M.MARRIAGE_COST_SILVER then return false, "银元宝不足" .. M.MARRIAGE_COST_SILVER end
    return true, ""
end

function M.Marry(p, spouseName, spouseId)
    local can, reason = M.CanMarry(p)
    if not can then return false, reason end
    if not spouseName or spouseName == "" then return false, "道侣名称不能为空" end
    if not spouseId or spouseId == "" then return false, "道侣ID不能为空" end
    p.money.copper = p.money.copper - M.MARRIAGE_COST_COPPER
    p.money.silver = p.money.silver - M.MARRIAGE_COST_SILVER
    p.marriageData.married = true
    p.marriageData.spouseName = spouseName
    p.marriageData.spouseId = spouseId
    p.marriageData.marriedDate = os.time()
    p.marriageData.intimacy = M.INITIAL_INTIMACY
    p.marriageData.intimacyTier = M.GetIntimacyTier(p.marriageData.intimacy)
    p.marriageData.coupleSkillLevel = 1
    p.marriageData.dailyIntimacyProgress = {
        resetDate = TodayKey(),
        gift = 0,
        teamBattle = 0,
        teamBattleWins = 0,
        chat = 0,
    }
    PlayerData.Save()
    return true, "与" .. spouseName .. "喜结良缘！"
end

function M.CanDivorce(p)
    if not p then return false, "无角色数据" end
    M.InitNewCharacter(p)
    if not p.marriageData or not p.marriageData.married then return false, "未有道侣" end
    p.money = p.money or {}
    if (p.money.copper or 0) < M.DIVORCE_COST_COPPER then return false, "铜钱不足" .. M.DIVORCE_COST_COPPER end
    if (p.money.silver or 0) < M.DIVORCE_COST_SILVER then return false, "银元宝不足" .. M.DIVORCE_COST_SILVER end
    return true, ""
end

function M.Divorce(p)
    local can, reason = M.CanDivorce(p)
    if not can then return false, reason end
    p.money.copper = p.money.copper - M.DIVORCE_COST_COPPER
    p.money.silver = p.money.silver - M.DIVORCE_COST_SILVER
    local oldName = p.marriageData.spouseName
    p.marriageData.married = false
    p.marriageData.spouseName = ""
    p.marriageData.spouseId = ""
    p.marriageData.intimacy = 0
    p.marriageData.intimacyTier = 0
    p.marriageData.coupleSkillLevel = 1
    p.marriageData.dailyIntimacyProgress = {
        resetDate = TodayKey(),
        gift = 0,
        teamBattle = 0,
        teamBattleWins = 0,
        chat = 0,
    }
    PlayerData.Save()
    return true, "与" .. oldName .. "解除道侣关系"
end

function M.AddIntimacy(p, amount)
    local ok, reason = EnsureMarried(p)
    if not ok then return false, reason end
    amount = tonumber(amount) or 0
    if amount <= 0 then return false, "亲密度增加值无效" end
    local before = p.marriageData.intimacy or 0
    p.marriageData.intimacy = ClampIntimacy(before + amount)
    p.marriageData.intimacyTier = M.GetIntimacyTier(p.marriageData.intimacy)
    return true, "亲密度增加" .. (p.marriageData.intimacy - before), p.marriageData.intimacy
end

function M.GiveIntimacyGift(p)
    local ok, reason = EnsureMarried(p)
    if not ok then return false, reason end
    M.CheckDailyReset(p)
    local d = p.marriageData.dailyIntimacyProgress
    local rule = M.DAILY_INTIMACY_RULE.gift
    if (d.gift or 0) >= rule.max then return false, "今日赠送礼物次数已用完" end
    d.gift = (d.gift or 0) + 1
    M.AddIntimacy(p, rule.intimacy)
    PlayerData.Save()
    return true, "赠送礼物成功，亲密度+" .. rule.intimacy, d.gift, rule.max
end

-- 组队战斗每日需累计10场，达到后发放一次+100亲密度
function M.RecordTeamBattle(p, battleCount)
    local ok, reason = EnsureMarried(p)
    if not ok then return false, reason end
    M.CheckDailyReset(p)
    battleCount = tonumber(battleCount) or 1
    if battleCount <= 0 then return false, "战斗次数无效" end
    battleCount = math.floor(battleCount)
    local d = p.marriageData.dailyIntimacyProgress
    local rule = M.DAILY_INTIMACY_RULE.teamBattle
    if (d.teamBattle or 0) >= rule.max then return false, "今日组队战斗亲密奖励已领取" end
    d.teamBattleWins = math.min(rule.needBattle, (d.teamBattleWins or 0) + battleCount)
    if d.teamBattleWins >= rule.needBattle then
        d.teamBattle = (d.teamBattle or 0) + 1
        M.AddIntimacy(p, rule.intimacy)
        PlayerData.Save()
        return true, "组队战斗完成10场，亲密度+" .. rule.intimacy, d.teamBattleWins, rule.needBattle
    end
    PlayerData.Save()
    return true, "组队战斗进度" .. d.teamBattleWins .. "/" .. rule.needBattle, d.teamBattleWins, rule.needBattle
end

function M.TeamBattleIntimacyTask(p, battleCount)
    return M.RecordTeamBattle(p, battleCount)
end

function M.HeartTalk(p)
    local ok, reason = EnsureMarried(p)
    if not ok then return false, reason end
    M.CheckDailyReset(p)
    local d = p.marriageData.dailyIntimacyProgress
    local rule = M.DAILY_INTIMACY_RULE.chat
    if (d.chat or 0) >= rule.max then return false, "今日互诉衷肠次数已用完" end
    d.chat = (d.chat or 0) + 1
    M.AddIntimacy(p, rule.intimacy)
    PlayerData.Save()
    return true, "互诉衷肠成功，亲密度+" .. rule.intimacy, d.chat, rule.max
end

function M.UpgradeCoupleSkill(p)
    local ok, reason = EnsureMarried(p)
    if not ok then return false, reason end
    local currentLv = tonumber(p.marriageData.coupleSkillLevel) or 1
    if currentLv >= M.COUPLE_SKILL_MAX_LEVEL then return false, "夫妻技能已达最高等级" end
    local nextLv = currentLv + 1
    local cfg = M.COUPLE_SKILL_UPGRADE[nextLv]
    if not cfg then return false, "夫妻技能升级配置不存在" end
    local intimacy = p.marriageData.intimacy or 0
    if intimacy < cfg.intimacy then return false, "亲密度不足，需要" .. cfg.intimacy end
    p.money = p.money or {}
    local contribution = GetContribution(p)
    if contribution < cfg.contribution then return false, "贡献不足，需要" .. cfg.contribution end
    if (p.money.silver or 0) < cfg.silver then return false, "银元宝不足，需要" .. cfg.silver end
    AddContribution(p, -cfg.contribution)
    p.money.silver = p.money.silver - cfg.silver
    p.marriageData.coupleSkillLevel = nextLv
    PlayerData.Save()
    return true, "夫妻技能提升至" .. nextLv .. "级", nextLv
end

function M.GetCoupleBonus(p)
    local bonus = { attack = 0, defense = 0, maxHp = 0, speed = 0, daoxing = 0 }
    if not p or not p.marriageData or not p.marriageData.married then return bonus end
    M.InitNewCharacter(p)
    local lv = p.marriageData.coupleSkillLevel or 1
    local skillScale = 1 + (lv - 1) * 0.5
    local tier = p.marriageData.intimacyTier or M.GetIntimacyTier(p.marriageData.intimacy or 0)
    local intimacyScale = 1 + tier * 0.2 -- 亲密等级每级+20%效果
    local scale = skillScale * intimacyScale
    for _, skill in ipairs(M.CoupleSkill) do
        if skill.bonusType == "attack" then
            bonus.attack = bonus.attack + (p.attack or 0) * skill.bonusValue * scale
        elseif skill.bonusType == "defense" then
            bonus.defense = bonus.defense + (p.defense or 0) * skill.bonusValue * scale
        elseif skill.bonusType == "daoxing" then
            bonus.daoxing = bonus.daoxing + (p.daoxing or 0) * skill.bonusValue * scale
        end
    end
    return bonus
end

function M.GetInfo(p)
    if not p then return { married = false } end
    M.InitNewCharacter(p)
    M.CheckDailyReset(p)
    return p.marriageData
end

return M

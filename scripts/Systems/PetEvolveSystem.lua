-- ============================================================================
-- PetEvolveSystem.lua - 宠物进化与飞升系统（问道一比一完善版）
-- 宠物进化路线（基于模板ID）、进化条件、飞升、技能解锁、进化预览
-- ============================================================================

local GameConfig     = require "Config.GameConfig"
local PlayerData     = require "Core.PlayerData"
local PetManager     = require "Systems.PetManager"
local InventoryManager = require "Systems.InventoryManager"

local M = {}

-- ============================================================================
-- 进化路线定义（基于templateId匹配 PetData.lua）
-- 总计10+条进化链，每链3-4阶段
-- ============================================================================
M.EvolveRoutes = {
    -- ===================== 路线1：白额虎→剑齿虎→白虎→圣白虎 =====================
    { fromId = "pet_tiger",  toName = "剑齿虎",  toId = "pet_tiger_2",  needLevel = 40,  needQuality = 2, costSilver = 80000,   costItems = { mat_core = 5 },           successRate = 0.75, bonus = { maxHp = 800, attack = 150, defense = 50 } },
    { fromName = "剑齿虎",  toName = "白虎",    toId = "pet_tiger_3",  needLevel = 65,  needQuality = 3, costSilver = 280000,  costItems = { mat_core = 12, mat_spirit = 5 }, successRate = 0.55, bonus = { maxHp = 2500, attack = 500, defense = 150, critRate = 3 } },
    { fromName = "白虎",    toName = "圣白虎",  toId = "pet_tiger_4",  needLevel = 90,  needQuality = 4, costSilver = 600000,  costItems = { mat_core = 25, mat_spirit = 10, mat_evolve = 3 }, successRate = 0.35, bonus = { maxHp = 5000, attack = 800, defense = 300, critRate = 5, speed = 50 } },
    -- ===================== 路线2：灵狼→青狼→冰狼→天狼 =====================
    { fromId = "pet_wolf",   toName = "青狼",    toId = "pet_wolf_2",   needLevel = 35,  needQuality = 2, costSilver = 60000,   costItems = { mat_core = 5 },           successRate = 0.80, bonus = { maxHp = 400, attack = 100, speed = 30 } },
    { fromName = "青狼",    toName = "冰狼",    toId = "pet_wolf_3",   needLevel = 60,  needQuality = 3, costSilver = 250000,  costItems = { mat_core = 10, mat_spirit = 3 }, successRate = 0.60, bonus = { maxHp = 1200, attack = 300, speed = 60 } },
    { fromName = "冰狼",    toName = "天狼",    toId = "pet_wolf_4",   needLevel = 85,  needQuality = 4, costSilver = 500000,  costItems = { mat_core = 20, mat_spirit = 8 }, successRate = 0.40, bonus = { maxHp = 3000, attack = 600, speed = 100, critRate = 5 } },
    -- ===================== 路线3：灵狐→雪狐→九尾狐→天狐 =====================
    { fromId = "pet_fox",    toName = "雪狐",    toId = "pet_fox_2",    needLevel = 40,  needQuality = 2, costSilver = 80000,   costItems = { mat_core = 5, mat_spirit = 1 },  successRate = 0.75, bonus = { maxHp = 300, magicAtk = 150, speed = 40 } },
    { fromName = "雪狐",    toName = "九尾狐",  toId = "pet_fox_3",    needLevel = 68,  needQuality = 3, costSilver = 300000,  costItems = { mat_core = 12, mat_spirit = 5 },  successRate = 0.50, bonus = { maxHp = 1000, magicAtk = 400, speed = 80, critRate = 5 } },
    { fromName = "九尾狐",  toName = "天狐",    toId = "pet_fox_4",    needLevel = 92,  needQuality = 4, costSilver = 600000,  costItems = { mat_core = 25, mat_spirit = 10 }, successRate = 0.35, bonus = { maxHp = 2000, magicAtk = 800, speed = 120, critRate = 8 } },
    -- ===================== 路线4：玄武龟→灵龟→玄龟→玄武 =====================
    { fromId = "pet_tortoise", toName = "灵龟",  toId = "pet_turtle_2", needLevel = 45,  needQuality = 2, costSilver = 70000,   costItems = { mat_core = 5 },           successRate = 0.75, bonus = { maxHp = 1500, defense = 200, magicDef = 150 } },
    { fromName = "灵龟",    toName = "玄龟",    toId = "pet_turtle_3", needLevel = 72,  needQuality = 3, costSilver = 280000,  costItems = { mat_core = 10, mat_spirit = 3 }, successRate = 0.55, bonus = { maxHp = 4000, defense = 500, magicDef = 300 } },
    { fromName = "玄龟",    toName = "玄武",    toId = "pet_turtle_4", needLevel = 95,  needQuality = 4, costSilver = 800000,  costItems = { mat_core = 20, mat_spirit = 10 }, successRate = 0.30, bonus = { maxHp = 8000, defense = 1000, magicDef = 600, maxHpBonus = 0.1 } },
    -- ===================== 路线5：仙鹤→灵鹤→天鹤→九霄天鹤 =====================
    { fromId = "pet_crane",  toName = "灵鹤",    toId = "pet_crane_2",  needLevel = 45,  needQuality = 2, costSilver = 100000,  costItems = { mat_core = 6, mat_spirit = 2 },   successRate = 0.75, bonus = { maxHp = 500, magicAtk = 200, defense = 50, speed = 40 } },
    { fromName = "灵鹤",    toName = "天鹤",    toId = "pet_crane_3",  needLevel = 70,  needQuality = 3, costSilver = 350000,  costItems = { mat_core = 12, mat_spirit = 5 },   successRate = 0.50, bonus = { maxHp = 1500, magicAtk = 500, speed = 80, magicDef = 150 } },
    { fromName = "天鹤",    toName = "九霄天鹤",toId = "pet_crane_4",  needLevel = 95,  needQuality = 4, costSilver = 700000,  costItems = { mat_core = 25, mat_spirit = 10, mat_evolve = 3 }, successRate = 0.30, bonus = { maxHp = 3500, magicAtk = 800, speed = 120, magicDef = 300, critRate = 5 } },
    -- ===================== 路线6：地焰熊→烈焰熊→炎熊王→炎帝熊 =====================
    { fromId = "pet_bear",   toName = "烈焰熊",  toId = "pet_bear_2",   needLevel = 45,  needQuality = 2, costSilver = 100000,  costItems = { mat_core = 6, mat_spirit = 2 },   successRate = 0.75, bonus = { maxHp = 1500, attack = 200, defense = 100 } },
    { fromName = "烈焰熊",  toName = "炎熊王",  toId = "pet_bear_3",   needLevel = 72,  needQuality = 3, costSilver = 350000,  costItems = { mat_core = 12, mat_spirit = 5 },   successRate = 0.50, bonus = { maxHp = 4000, attack = 450, defense = 250, critRate = 3 } },
    { fromName = "炎熊王",  toName = "炎帝熊",  toId = "pet_bear_4",   needLevel = 92,  needQuality = 4, costSilver = 700000,  costItems = { mat_core = 22, mat_spirit = 8, mat_evolve = 3 }, successRate = 0.30, bonus = { maxHp = 7000, attack = 700, defense = 400, critRate = 5, maxHpBonus = 0.08 } },
    -- ===================== 路线7：青蛙→绿蟾→巨蟾（新增） =====================
    { fromId = "pet_frog",   toName = "绿蟾",    toId = "pet_toad_2",   needLevel = 30,  needQuality = 2, costSilver = 50000,   costItems = { mat_core = 3 },            successRate = 0.80, bonus = { maxHp = 300, magicAtk = 80, defense = 30 } },
    { fromName = "绿蟾",    toName = "巨蟾",    toId = "pet_toad_3",   needLevel = 55,  needQuality = 3, costSilver = 200000,  costItems = { mat_core = 8, mat_spirit = 3 },  successRate = 0.60, bonus = { maxHp = 1200, magicAtk = 250, defense = 100, magicDef = 80 } },
    { fromName = "巨蟾",    toName = "金蟾",    toId = "pet_toad_4",   needLevel = 80,  needQuality = 4, costSilver = 500000,  costItems = { mat_core = 18, mat_spirit = 6 },  successRate = 0.40, bonus = { maxHp = 3000, magicAtk = 500, defense = 200, magicDef = 150, critRate = 3 } },
    -- ===================== 路线8：花妖→树精→藤妖→木灵（新增） =====================
    { fromId = "pet_flower", toName = "树精",    toId = "pet_plant_2",  needLevel = 35,  needQuality = 2, costSilver = 55000,   costItems = { mat_core = 4 },            successRate = 0.80, bonus = { maxHp = 500, magicAtk = 100, magicDef = 60 } },
    { fromName = "树精",    toName = "藤妖",    toId = "pet_plant_3",  needLevel = 60,  needQuality = 3, costSilver = 220000,  costItems = { mat_core = 9, mat_spirit = 3 },  successRate = 0.55, bonus = { maxHp = 1500, magicAtk = 300, magicDef = 150, defense = 80 } },
    { fromName = "藤妖",    toName = "木灵",    toId = "pet_plant_4",  needLevel = 85,  needQuality = 4, costSilver = 550000,  costItems = { mat_core = 20, mat_spirit = 7, mat_evolve = 2 }, successRate = 0.35, bonus = { maxHp = 3000, magicAtk = 600, magicDef = 300, defense = 150, critRate = 4 } },
    -- ===================== 路线9：山猫→灵猫→幽冥猫（新增） =====================
    { fromId = "pet_cat",    toName = "灵猫",    toId = "pet_cat_2",    needLevel = 35,  needQuality = 2, costSilver = 50000,   costItems = { mat_core = 4 },            successRate = 0.80, bonus = { maxHp = 200, attack = 80, speed = 50, critRate = 2 } },
    { fromName = "灵猫",    toName = "幽冥猫",  toId = "pet_cat_3",    needLevel = 65,  needQuality = 3, costSilver = 250000,  costItems = { mat_core = 10, mat_spirit = 3 },  successRate = 0.55, bonus = { maxHp = 600, attack = 250, speed = 100, critRate = 5 } },
    { fromName = "幽冥猫",  toName = "九命猫",  toId = "pet_cat_4",    needLevel = 88,  needQuality = 4, costSilver = 550000,  costItems = { mat_core = 20, mat_spirit = 7, mat_evolve = 2 }, successRate = 0.35, bonus = { maxHp = 1500, attack = 500, speed = 150, critRate = 8, dodgeRate = 5 } },
    -- ===================== 路线10：蝙蝠→血蝠→血魔（新增） =====================
    { fromId = "pet_bat",    toName = "血蝠",    toId = "pet_bat_2",    needLevel = 40,  needQuality = 2, costSilver = 70000,   costItems = { mat_core = 5, mat_spirit = 1 },  successRate = 0.75, bonus = { maxHp = 300, magicAtk = 120, speed = 40, critRate = 2 } },
    { fromName = "血蝠",    toName = "血魔",    toId = "pet_bat_3",    needLevel = 70,  needQuality = 3, costSilver = 300000,  costItems = { mat_core = 12, mat_spirit = 5 },  successRate = 0.50, bonus = { maxHp = 1000, magicAtk = 400, speed = 80, critRate = 5, maxHpBonus = 0.05 } },
    { fromName = "血魔",    toName = "血翼魔王",toId = "pet_bat_4",    needLevel = 93,  needQuality = 4, costSilver = 650000,  costItems = { mat_core = 25, mat_spirit = 8, mat_evolve = 3 }, successRate = 0.30, bonus = { maxHp = 2500, magicAtk = 700, speed = 120, critRate = 8, dodgeRate = 3 } },
}

-- 预构建索引
M.RouteIndex = {} -- fromId -> route
M.RouteByName = {} -- fromName -> route
M.TargetIndex = {} -- toName -> route (快速查找某宠物是什么进化的目标)
M.NextRouteById = {} -- toId -> next route (进化后通过templateId找下一阶段)
for _, r in ipairs(M.EvolveRoutes) do
    if r.fromId then M.RouteIndex[r.fromId] = r end
    if r.fromName then M.RouteByName[r.fromName] = r end
    M.TargetIndex[r.toName] = r
    if r.toId then M.NextRouteById[r.toId] = r end
end

-- ============================================================================
-- 查找匹配的进化路线（支持模板ID和名称）
-- ============================================================================
function M.FindRoute(pet)
    if not pet then return nil, nil end
    local name = pet.nickname or pet.name

    -- 先按 templateId 匹配
    if pet.templateId and M.RouteIndex[pet.templateId] then
        local r = M.RouteIndex[pet.templateId]
        return r, nil
    end

    -- 再按名字模糊匹配
    if name then
        local r = M.RouteByName[name]
        if r then return r, nil end
        -- 尝试模糊匹配
        for _, route in ipairs(M.EvolveRoutes) do
            if route.fromName and name:find(route.fromName, 1, true) then
                return route, nil
            end
        end
    end

    return nil, (name or "未知") .. "无法进化"
end

-- ============================================================================
-- 获取宠物所在的整条进化链
-- ============================================================================
function M.GetEvolveChain(pet)
    if not pet then return {} end
    local name = pet.nickname or pet.name
    local chain = {}
    local templateId = pet.templateId

    -- 往前追链头（找到第一条路由的 fromId）
    -- 先找到当前宠物所在的路由
    local currentRoute = nil
    for _, r in ipairs(M.EvolveRoutes) do
        if (r.fromId and r.fromId == templateId) or (r.fromName and name and name == r.fromName) then
            currentRoute = r
            break
        end
    end

    if not currentRoute then
        -- 尝试通过 toId/templateId 倒推：当前可能是进化后的形态
        local routeWithThisToId = nil
        for _, r in ipairs(M.EvolveRoutes) do
            if r.toId and r.toId == templateId then
                routeWithThisToId = r
                break
            end
        end
        if routeWithThisToId then
            currentRoute = routeWithThisToId
            templateId = routeWithThisToId.fromId
        end
    end

    if not currentRoute then return chain end

    -- 从链头开始构建完整链
    -- 先找链头（第一个没有 fromId 被别的 toId 指向的）
    local headId = templateId
    local visited = {}
    while headId do
        if visited[headId] then break end
        visited[headId] = true
        local parentRoute = nil
        for _, r in ipairs(M.EvolveRoutes) do
            if r.toId == headId then
                parentRoute = r
                break
            end
        end
        if parentRoute and parentRoute.fromId then
            headId = parentRoute.fromId
        else
            break
        end
    end

    -- 从链头顺推
    local curId = headId
    visited = {}
    while curId do
        if visited[curId] then break end
        visited[curId] = true
        local r = M.RouteIndex[curId]
        if not r then break end
        table.insert(chain, r)
        curId = r.toId
    end

    return chain
end

-- ============================================================================
-- 宠物进化
-- ============================================================================
function M.EvolvePet(petIndex)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end

    local pet = p.pets[petIndex]
    if not pet then return false, "请选择要进化的宠物" end

    local route, err = M.FindRoute(pet)
    if not route then return false, err or (pet.nickname or pet.name) .. "无法进化" end

    -- 校验条件
    if pet.level < route.needLevel then
        return false, "需要达到" .. route.needLevel .. "级（当前" .. pet.level .. "级）"
    end
    if (pet.quality or 1) < route.needQuality then
        local q = require("Systems.PetData").GetQuality(route.needQuality)
        return false, "需要品质达到" .. (q and q.name or route.needQuality)
    end
    if (p.money.silver or 0) < route.costSilver then
        return false, "银元宝不足，需要" .. route.costSilver
    end

    -- 校验道具
    local playerItems = {}
    if p.bag then
        for _, item in ipairs(p.bag) do
            if item and item.id then
                playerItems[item.id] = (playerItems[item.id] or 0) + (item.count or 1)
            end
        end
    end
    for itemId, needCount in pairs(route.costItems) do
        if (playerItems[itemId] or 0) < needCount then
            local itemName = itemId
            return false, "材料不足: " .. itemName .. "（需要" .. needCount .. "）"
        end
    end

    -- 扣除银元宝
    p.money.silver = p.money.silver - route.costSilver

    -- 扣除道具（统一使用 InventoryManager）
    InventoryManager.ConsumeBagItems(p, route.costItems)

    -- 成功率判定
    local success = math.random() < route.successRate

    if success then
        -- 进化成功
        local oldTemplate = pet.templateId
        pet.name = route.toName
        pet.templateId = route.toId or pet.templateId
        pet.quality = math.min(6, (pet.quality or 1) + 1)
        pet.evolved = true
        pet.lastEvolveStage = route.toName

        -- 先重算基础属性（使用新 templateId，若有则基于新模板）
        local PetData = require("Systems.PetData")
        PetData.RecalcPetStats(pet)

        -- 再叠加进化加成（在 RecalcPetStats 之后叠加，避免被覆盖）
        for attr, val in pairs(route.bonus) do
            if attr == "maxHp" then pet.maxHp = (pet.maxHp or 100) + val
            elseif attr == "attack" then pet.attack = (pet.attack or 10) + val
            elseif attr == "defense" then pet.defense = (pet.defense or 5) + val
            elseif attr == "speed" then pet.speed = (pet.speed or 5) + val
            elseif attr == "magicAtk" then pet.magicAtk = (pet.magicAtk or 10) + val
            elseif attr == "magicDef" then pet.magicDef = (pet.magicDef or 5) + val
            elseif attr == "critRate" then pet.critRate = (pet.critRate or 0.05) + val / 100
            elseif attr == "maxHpBonus" then pet.maxHp = math.floor(pet.maxHp * (1 + val))
            elseif attr == "dodgeRate" then pet.dodgeRate = (pet.dodgeRate or 0) + val / 100
            end
        end
        pet.hp = pet.maxHp
        pet.mp = pet.maxMp or pet.mp

        PlayerData.Save()
        return true, "进化成功！" .. route.toName .. "加入了队伍！"
    else
        PlayerData.Save()
        return true, "进化失败……材料已消耗，下次再试试吧"
    end
end

-- ============================================================================
-- 宠物飞升（终极进化）
-- ============================================================================
function M.AscendPet(petIndex)
    local p = PlayerData.GetPlayer()
    if not p then return false, "无角色数据" end

    local pet = p.pets[petIndex]
    if not pet then return false, "请选择宠物" end
    if pet.ascended then return false, "该宠物已飞升" end
    if pet.level < 80 then return false, "需要80级以上才能飞升（当前" .. pet.level .. "级）" end
    if (pet.quality or 1) < 4 then return false, "需要极品品质以上" end

    -- 飞升消耗
    if (p.money.gold or 0) < 500 then
        return false, "金元券不足，需要500"
    end
    p.money.gold = p.money.gold - 500

    -- 飞升效果（问道：大幅提升基础属性 + 品质提升至仙品 + 外观变化）
    pet.ascended = true
    pet.maxHp = (pet.maxHp or 100) + 5000
    pet.attack = (pet.attack or 10) + 1000
    pet.defense = (pet.defense or 5) + 500
    pet.magicAtk = (pet.magicAtk or 5) + 500
    pet.magicDef = (pet.magicDef or 5) + 300
    pet.speed = (pet.speed or 5) + 200
    pet.hp = pet.maxHp
    pet.mp = pet.maxMp
    pet.quality = 5
    pet.evolved = true

    local PetData = require("Systems.PetData")
    PetData.RecalcPetStats(pet)

    PlayerData.Save()
    return true, "飞升成功！" .. (pet.nickname or pet.name) .. "实力大增，已提升至仙品品质！"
end

-- ============================================================================
-- 获取宠物可进化的目标
-- ============================================================================
function M.GetEvolveTarget(pet)
    if type(pet) == "string" then
        -- 兼容旧接口：传入宠物名称
        local r = M.RouteByName[pet]
        if not r then
            for _, route in ipairs(M.EvolveRoutes) do
                if route.fromName == pet then return route end
            end
        end
        return r
    end
    local r, _ = M.FindRoute(pet)
    return r
end

-- ============================================================================
-- 进化预览 - 显示当前宠物可进化的整条链
-- ============================================================================
function M.GetEvolvePreview(petIndex)
    local p = PlayerData.GetPlayer()
    if not p then return nil, "无角色数据" end
    local pet = p.pets[petIndex]
    if not pet then return nil, "宠物不存在" end

    local route, _ = M.FindRoute(pet)
    if not route then
        return { canEvolve = false, chain = {}, msg = "该宠物无法进化" }, nil
    end

    local chain = M.GetEvolveChain(pet)
    local preview = {
        canEvolve = true,
        chain = {},
        totalStages = #chain,
        currentStage = 0,
    }

    local currentName = pet.nickname or pet.name
    for i, r in ipairs(chain) do
        local isCurrent = (r.fromName and r.fromName == currentName) or
                          (r.fromId and r.fromId == pet.templateId)
        if isCurrent then preview.currentStage = i end

        local satisfied = true
        local reasons = {}
        if pet.level < r.needLevel then
            satisfied = false
            table.insert(reasons, "等级不足（需要" .. r.needLevel .. "，当前" .. pet.level .. "）")
        end
        if (pet.quality or 1) < r.needQuality then
            satisfied = false
            table.insert(reasons, "品质不足（需要" .. r.needQuality .. "，当前" .. (pet.quality or 1) .. "）")
        end
        if (p.money.silver or 0) < r.costSilver then
            satisfied = false
            table.insert(reasons, "银元宝不足（需要" .. r.costSilver .. "）")
        end

        table.insert(preview.chain, {
            fromName = r.fromName or r.fromId,
            toName = r.toName,
            toId = r.toId,
            needLevel = r.needLevel,
            needQuality = r.needQuality,
            costSilver = r.costSilver,
            costItems = r.costItems,
            successRate = r.successRate,
            bonus = r.bonus,
            satisfied = satisfied,
            isCurrent = isCurrent,
            reasons = reasons,
        })
    end

    return preview, nil
end

return M

-- ============================================================================
-- HouseManager.lua - 居所系统（问道一比一）
-- 天墉城买房→购买家具布置→炼丹炉炼丹→种菜收获→仓库
-- 房屋等级：草屋→瓦房→庭院→府邸→庄园
-- ============================================================================

local PlayerData = require "Core.PlayerData"

local M = {}

-- 房屋等级
M.HOUSE_LEVELS = {
    { name = "草屋",     levelReq = 30, costSilver = 100000, costGold = 0,    furnitureSlots = 4,  gardenSlots = 2,  storageSlots = 10, desc = "简陋的草屋，勉强遮风挡雨" },
    { name = "瓦房",     levelReq = 50, costSilver = 500000, costGold = 100,  furnitureSlots = 8,  gardenSlots = 4,  storageSlots = 20, desc = "青砖瓦房，简洁舒适" },
    { name = "庭院",     levelReq = 70, costSilver = 2000000, costGold = 500, furnitureSlots = 12, gardenSlots = 6,  storageSlots = 35, desc = "带庭院的小宅，曲径通幽" },
    { name = "府邸",     levelReq = 90, costSilver = 5000000, costGold = 2000, furnitureSlots = 16, gardenSlots = 8,  storageSlots = 50, desc = "气派府邸，彰显身份" },
    { name = "庄园",     levelReq = 110, costSilver = 10000000, costGold = 5000, furnitureSlots = 20, gardenSlots = 10, storageSlots = 80, desc = "依山傍水的私人庄园" },
}

-- 家具类型
M.FURNITURE = {
    { id = "bed",     name = "床榻",   stat = "maxHp",    points = 50,  desc = "恢复气血速度+50" },
    { id = "table",   name = "方桌",   stat = "defense",  points = 30,  desc = "防御+30" },
    { id = "chair",   name = "太师椅", stat = "attack",   points = 30,  desc = "物攻+30" },
    { id = "cabinet", name = "柜子",   stat = "maxMp",    points = 40,  desc = "法力上限+40" },
    { id = "lamp",    name = "灯笼",   stat = "magicAtk", points = 30,  desc = "法攻+30" },
    { id = "vase",    name = "花瓶",   stat = "speed",    points = 15,  desc = "速度+15" },
    { id = "painting", name = "字画",  stat = "critRate", points = 0.005, desc = "暴击率+0.5%" },
    { id = "mat",     name = "蒲团",   stat = "daoXing",  points = 10,  desc = "道行获取+10%" },
}

-- 家具价格
M.FURNITURE_COST = {
    bed     = { silver = 50000,  gold = 10 },
    table   = { silver = 30000,  gold = 5 },
    chair   = { silver = 30000,  gold = 5 },
    cabinet = { silver = 40000,  gold = 8 },
    lamp    = { silver = 25000,  gold = 5 },
    vase    = { silver = 20000,  gold = 3 },
    painting = { silver = 60000, gold = 15 },
    mat     = { silver = 80000,  gold = 20 },
}

-- 种子类型
M.SEEDS = {
    { id = "seed_hp",     name = "血参种子", cropType = "hp",     growTime = 60, yield = { hp_potion_s = 2, hp_potion_m = 1 } },
    { id = "seed_mp",     name = "灵芝种子", cropType = "mp",     growTime = 60, yield = { mp_potion_s = 2, mp_potion_m = 1 } },
    { id = "seed_stone",  name = "灵石种子", cropType = "stone",  growTime = 120, yield = { mat_spirit = 2 } },
    { id = "seed_herb",   name = "仙草种子", cropType = "herb",   growTime = 180, yield = { hp_potion_l = 1, mat_tianjie_stone = 1 } },
}

function M.InitNewCharacter(p)
    if not p then return end
    p.houseData = p.houseData or {}
    local hd = p.houseData

    -- 统一存储格式：所有房屋数据固定挂在 houseData.level/furniture/garden 下。
    -- 兼容早期 ServerActions 写入的 owned/plots/字典式 furniture，避免 UI/持久化读取 nil。
    hd.level = tonumber(hd.level) or 0
    if hd.owned and hd.level == 0 then
        local maxOwned = 0
        for k, v in pairs(hd.owned) do
            local idx = tonumber(k)
            if v and idx and idx > maxOwned then maxOwned = idx end
        end
        hd.level = maxOwned
        hd.owned = nil
    end

    local normalizedFurniture = {}
    if type(hd.furniture) == "table" then
        local isArray = (#hd.furniture > 0)
        if isArray then
            for _, fid in ipairs(hd.furniture) do
                if type(fid) == "string" then table.insert(normalizedFurniture, fid) end
            end
        else
            for fid, rec in pairs(hd.furniture) do
                if type(fid) == "string" and (rec == true or type(rec) == "table") then
                    table.insert(normalizedFurniture, fid)
                end
            end
        end
    end
    hd.furniture = normalizedFurniture

    hd.garden = hd.garden or {}
    hd.garden.plots = hd.garden.plots or hd.plots or {}
    hd.plots = nil
    local hl = M.HOUSE_LEVELS[hd.level]
    hd.garden.maxPlots = hd.garden.maxPlots or (hl and hl.gardenSlots) or 2
    hd.totalFurniturePoints = hd.totalFurniturePoints or 0
    hd.furnitureBonus = hd.furnitureBonus or {}

    if p.marriageData and p.marriageData.married then
        hd.sharedWithSpouse = true
        hd.sharedSpouseId = p.marriageData.spouseId or hd.sharedSpouseId or ""
        hd.sharedSpouseName = p.marriageData.spouseName or hd.sharedSpouseName or ""
    else
        hd.sharedWithSpouse = false
        hd.sharedSpouseId = ""
        hd.sharedSpouseName = ""
    end
end

function M.EnsureData(p)
    if not p then return end
    M.InitNewCharacter(p)
    p.money = p.money or { copper = 0, silver = 0, gold = 0 }
    p.money.copper = p.money.copper or 0
    p.money.silver = p.money.silver or 0
    p.money.gold = p.money.gold or 0
end

--- 买房
function M.BuyHouse(p, levelIdx)
    if not p then return false, "无角色数据" end
    M.EnsureData(p)
    local hl = M.HOUSE_LEVELS[levelIdx]
    if not hl then return false, "房屋等级不存在" end
    if (p.level or 1) < hl.levelReq then return false, "需要" .. hl.levelReq .. "级" end

    local currentLvl = p.houseData.level or 0
    if levelIdx <= currentLvl then return false, "已拥有" .. hl.name end
    if levelIdx > currentLvl + 1 then return false, "需要先升级到" .. M.HOUSE_LEVELS[currentLvl + 1].name end

    if (p.money.silver or 0) < hl.costSilver then
        return false, "银元宝不足，需要" .. hl.costSilver
    end
    if (p.money.gold or 0) < hl.costGold then
        return false, "金元券不足，需要" .. hl.costGold
    end

    p.money.silver = p.money.silver - hl.costSilver
    p.money.gold = p.money.gold - hl.costGold
    p.houseData.level = levelIdx
    p.houseData.garden = p.houseData.garden or { plots = {}, maxPlots = 2 }
    p.houseData.garden.maxPlots = hl.gardenSlots
    local StorageManager = require "Systems.StorageManager"
    StorageManager.EnsureData(p)
    p.storage.maxSlots = math.max(p.storage.maxSlots or 0, hl.storageSlots)

    PlayerData.RecalcCombat(p)
    PlayerData.Save()
    return true, "购买" .. hl.name .. "成功！"
end

--- 购买家具
function M.BuyFurniture(p, furnitureId)
    if not p then return false, "无角色数据" end
    M.EnsureData(p)
    local hl = M.HOUSE_LEVELS[p.houseData.level or 0]
    if not hl then return false, "请先购买房屋" end

    local furn = nil
    for _, f in ipairs(M.FURNITURE) do
        if f.id == furnitureId then furn = f; break end
    end
    if not furn then return false, "家具不存在" end

    local cost = M.FURNITURE_COST[furnitureId]
    if not cost then return false, "家具价格未定义" end

    local currentCount = 0
    for _, fid in ipairs(p.houseData.furniture or {}) do
        if fid == furnitureId then currentCount = currentCount + 1 end
    end
    if #(p.houseData.furniture or {}) >= hl.furnitureSlots then
        return false, "家具位已满（" .. hl.furnitureSlots .. ")"
    end
    if currentCount >= 3 then return false, "同类型家具最多3件" end

    if (p.money.silver or 0) < cost.silver then
        return false, "银元宝不足，需要" .. cost.silver
    end
    if (p.money.gold or 0) < (cost.gold or 0) then
        return false, "金元券不足，需要" .. (cost.gold or 0)
    end

    p.money.silver = p.money.silver - cost.silver
    p.money.gold = p.money.gold - (cost.gold or 0)
    table.insert(p.houseData.furniture, furnitureId)

    -- 重算家具加成
    M.CalcFurnitureBonus(p)
    PlayerData.RecalcCombat(p)
    PlayerData.Save()
    return true, "购买" .. furn.name .. "成功！" .. furn.desc
end

--- 计算家具属性加成（供外部RecalcCombat调用）
function M.GetFurnitureBonus(p)
    if not p then return {} end
    M.EnsureData(p)
    if not p.houseData then return {} end
    local bonus = { maxHp = 0, maxMp = 0, attack = 0, defense = 0, magicAtk = 0, speed = 0, critRate = 0, daoXingMult = 0 }
    for _, fid in ipairs(p.houseData.furniture or {}) do
        for _, f in ipairs(M.FURNITURE) do
            if f.id == fid then
                if f.stat == "daoXing" then
                    bonus.daoXingMult = (bonus.daoXingMult or 0) + f.points / 100
                elseif bonus[f.stat] ~= nil then
                    bonus[f.stat] = bonus[f.stat] + f.points
                end
            end
        end
    end
    return bonus
end

--- 内部重算家具加成并保存
function M.CalcFurnitureBonus(p)
    if not p then return {} end
    M.EnsureData(p)
    local bonus = M.GetFurnitureBonus(p)
    p.houseData.furnitureBonus = bonus
    return bonus
end

--- 播种
function M.PlantSeed(p, plotIdx, seedId)
    if not p then return false, "无角色数据" end
    M.EnsureData(p)
    if not p.houseData.garden or (p.houseData.level or 0) <= 0 then return false, "请先购买房屋" end
    p.bag = p.bag or {}

    p.houseData.garden.plots = p.houseData.garden.plots or {}
    local plots = p.houseData.garden.plots
    if not plotIdx or plotIdx < 1 or plotIdx > (p.houseData.garden.maxPlots or 2) then
        return false, "花园格子不足"
    end
    if plots[plotIdx] and plots[plotIdx].seedId then
        return false, "该格子已有作物"
    end

    local seed = nil
    for _, s in ipairs(M.SEEDS) do
        if s.id == seedId then seed = s; break end
    end
    if not seed then return false, "种子不存在" end

    -- 检查背包是否有种子
    local InventoryManager = require "Systems.InventoryManager"
    if InventoryManager.CountItem(seedId) < 1 then
        return false, "背包中没有" .. seed.name
    end
    if not InventoryManager.RemoveItemById(seedId, 1) then return false, "背包中没有" .. seed.name end

    plots[plotIdx] = { seedId = seedId, plantedAt = os.time(), watered = false }
    PlayerData.Save()
    return true, "播种" .. seed.name .. "成功！" .. seed.growTime .. "秒后成熟"
end

--- 浇水
function M.WaterPlot(p, plotIdx)
    if not p then return false, "无角色数据" end
    M.EnsureData(p)
    plotIdx = tonumber(plotIdx)
    local plots = (p.houseData.garden and p.houseData.garden.plots) or {}
    local plot = plots[plotIdx]
    if not plot or not plot.seedId then return false, "该格子没有作物" end
    if plot.watered then return false, "已浇过水" end
    plot.watered = true
    PlayerData.Save()
    return true, "浇水成功！"
end

--- 收获
function M.HarvestPlot(p, plotIdx)
    if not p then return false, "无角色数据" end
    M.EnsureData(p)
    plotIdx = tonumber(plotIdx)
    local plots = (p.houseData.garden and p.houseData.garden.plots) or {}
    local plot = plots[plotIdx]
    if not plot or not plot.seedId then return false, "该格子没有作物" end

    local seed = nil
    for _, s in ipairs(M.SEEDS) do
        if s.id == plot.seedId then seed = s; break end
    end
    if not seed then return false, "未知种子" end

    local elapsed = os.time() - (plot.plantedAt or 0)
    if elapsed < seed.growTime then
        local remaining = seed.growTime - elapsed
        return false, "尚未成熟，还需" .. remaining .. "秒"
    end

    -- 收获
    local InventoryManager = require "Systems.InventoryManager"
    local rewardMult = plot.watered and 2 or 1
    for itemId, count in pairs(seed.yield) do
        local ok = InventoryManager.AddItem({ id = itemId, type = "consumable", count = count * rewardMult, name = itemId }, count * rewardMult)
        if not ok then return false, "背包空间不足" end
    end

    plots[plotIdx] = nil
    PlayerData.Save()
    return true, "收获成功！"
end

--- 获取房屋信息
function M.GetInfo(p)
    if not p then p = PlayerData.GetPlayer() end
    if not p then return {} end
    M.EnsureData(p)
    local hl = M.HOUSE_LEVELS[p.houseData.level or 0]
    return {
        hasHouse = (p.houseData.level or 0) > 0,
        level = p.houseData.level or 0,
        houseName = hl and hl.name or "无",
        furnitureCount = #(p.houseData.furniture or {}),
        maxFurniture = hl and hl.furnitureSlots or 0,
        garden = p.houseData.garden,
        bonus = M.CalcFurnitureBonus(p),
        storageSlots = hl and hl.storageSlots or 0,
        sharedWithSpouse = p.houseData.sharedWithSpouse or false,
        sharedSpouseId = p.houseData.sharedSpouseId or "",
        sharedSpouseName = p.houseData.sharedSpouseName or "",
    }
end

return M

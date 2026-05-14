-- ============================================================================
-- MainScene.lua - 主游戏界面
-- 顶部状态栏 + 地图场景(NPC/传送点) + 底部导航栏
-- ============================================================================

local UI = require("urhox-libs/UI")
local GameConfig = require "Config.GameConfig"
local ElementConfig = require "Config.ElementConfig"
local MapConfig = require "Config.MapConfig"
local PlayerData = require "Core.PlayerData"
local AssetHelper = require "Core.AssetHelper"
local WorldBossMgr = require "Systems.WorldBossManager"
local GuideManager = require "Systems.GuideManager"
local DaoxingSystem = require "Systems.DaoxingSystem"
local DiXingSystem = require "Systems.DiXingSystem"
local ActionClient = require "network.ActionClient"
local AudioManager = require "Systems.AudioManager"
-- local MapRenderer = require "UI.MapRenderer"  -- 已弃用，改用整幅场景背景图
local C = GameConfig.Colors
local S = GameConfig.Sizes

---@class MainScene
MainScene = {}

local root_ = nil
local player_ = nil
local currentMap_ = nil

-- UI 引用
local nameLabel_ = nil
local levelLabel_ = nil
local hpBar_ = nil
local mpBar_ = nil
local expBar_ = nil
local hpText_ = nil
local mpText_ = nil
local mapNameLabel_ = nil
local mapBgPanel_ = nil
local charSprite_ = nil
local npcWidgets_ = {}
local teleportWidgets_ = {}


-- 移动状态
local moveTargetX_ = nil   -- 目标位置 (0-1 百分比)
local moveTargetY_ = nil
local isMoving_ = false
local MOVE_SPEED = 0.12     -- 每秒移动百分比（0-1 坐标空间）
local charImagePanel_ = nil -- 角色帧动画图片面板
local charFacingLeft_ = false -- 角色是否面朝左边（需要水平翻转）

-- 自动寻路 & 随机遇敌
local autoPatrol_ = false           -- 是否正在自动寻路
local autoPatrolPause_ = 0          -- 到达路径点后的短暂停留计时
local AUTO_PATROL_PAUSE = 0.4       -- 到达后停留秒数
local encounterDist_ = 0            -- 累计行走距离（用于触发遇敌判定）
local encounterGrace_ = 0           -- 遇敌保护期倒计时（秒），>0 时不检测遇敌
local ENCOUNTER_GRACE_TIME = 2.5    -- 开始巡逻后的遇敌保护期（秒）
local ENCOUNTER_CHECK_DIST = 0.08   -- 每走这么远检测一次遇敌
local ENCOUNTER_BASE_CHANCE = 0.25  -- 每次检测的基础遇敌概率 (25%)
local autoPatrolBtn_ = nil          -- 按钮引用（用于更新文字）
local pendingTeleport_ = nil        -- 待传送目标 {target="map_id"}, 角色走到传送圈后触发
local pendingAutoPatrol_ = false    -- 传送到战斗地图后自动开启寻路
local pendingWalkToNPC_ = nil       -- 传送后自动走向NPC {npcId=string}
local pendingNextQuest_ = nil       -- 交任务后延迟弹出下一个任务对话 {npc, questDef, questType}
local pendingNextQuestTimer_ = 0    -- 延迟计时器
local welcomeToastShown_ = false    -- 欢迎提示是否已显示过（防止反复弹出）
local walkToPosition                -- forward declaration（定义在后面）
local pickAutoPatrolTarget          -- forward declaration（定义在后面）
local startAutoPatrol               -- forward declaration（定义在后面）
local goToBattleMap                 -- forward declaration（定义在后面）

-- 自动刷道状态机
local autoDaoActive_ = false
local autoDaoState_ = "idle"
local autoDaoTimer_ = 0
local autoDaoDwell_ = 0
local lastDaoCheckTime_ = 0

local AUTO_DAO_IDLE      = "idle"
local AUTO_DAO_WALK_NPC  = "walk_npc"
local AUTO_DAO_TALK_NPC  = "talk_npc"
local AUTO_DAO_TELEPORT  = "teleport"
local AUTO_DAO_WALK_MON  = "walk_mon"
local AUTO_DAO_TALK_MON  = "talk_mon"
local AUTO_DAO_WAIT_BTL  = "wait_btl"
local AUTO_DAO_NEXT      = "next"

-- 帧动画系统
local mapFrameAnimInstances_ = {}

--- 辅助函数：为指定目录生成标准5动作动画表
local function makeCharAnims(base, idleCnt, atkCnt, hitCnt, skillCnt, deathCnt, fps)
    fps = fps or 12
    return {
        idle   = { folder = base.."/idle",   prefix = "idle_",   count = idleCnt,  fps = math.max(fps, 8) },
        attack = { folder = base.."/attack", prefix = "attack_", count = atkCnt,   fps = fps },
        hit    = { folder = base.."/hit",    prefix = "hit_",    count = hitCnt,   fps = fps },
        skill  = { folder = base.."/skill",  prefix = "skill_",  count = skillCnt, fps = fps },
        death  = { folder = base.."/death",  prefix = "death_",  count = deathCnt, fps = fps },
    }
end

--- 角色动画数据表：按 "ELEMENT_gender" 索引
local MAP_CHAR_ANIMS = {
    GOLD_male    = makeCharAnims("Textures/Characters/GoldMale",    10, 12, 15, 20, 23, 12),
    FIRE_female  = makeCharAnims("Textures/Characters/FireFemale",   9, 23,  8, 21, 19, 12),
    WOOD_female  = makeCharAnims("Textures/Characters/WoodFemale",  16, 13, 11, 12, 28, 12),
    WATER_female = makeCharAnims("Textures/Characters/WaterFemale", 16, 11, 15, 14, 24, 12),
    WATER_male   = makeCharAnims("Textures/Characters/WaterMale",   16, 14, 14, 18, 18, 12),
    EARTH_male   = makeCharAnims("Textures/Characters/EarthMale",   14, 13,  9, 13, 31, 12),
    WOOD_male    = makeCharAnims("Textures/Characters/WoodMale",    13, 16, 10, 15, 26, 12),
}

--- 辅助函数：生成4方向跑动动画表
local function makeRunAnims(base, count, fps)
    fps = fps or 10
    return {
        front = { folder = base.."/run_front", prefix = "run_", count = count, fps = fps },
        back  = { folder = base.."/run_back",  prefix = "run_", count = count, fps = fps },
        left  = { folder = base.."/run_left",  prefix = "run_", count = count, fps = fps },
        right = { folder = base.."/run_right", prefix = "run_", count = count, fps = fps },
    }
end

--- 地图生物跑动动画数据（4方向）
local MAP_CREATURE_RUNS = {
    LingLang = makeRunAnims("Textures/Characters/LingLang", 8, 10),
    LangYao  = makeRunAnims("Textures/Characters/LangYao",  8, 10),
    YaoTu    = makeRunAnims("Textures/Characters/YaoTu",    8, 10),
    HuJing   = makeRunAnims("Textures/Characters/HuJing",   8, 10),
}

--- 地图生物idle动画数据（待机时播放）
local MAP_CREATURE_IDLES = {
    LingLang = { folder = "Textures/Characters/LingLang/idle", prefix = "idle_", count = 6, fps = 8 },
    LangYao  = { folder = "Textures/Characters/LangYao/idle",  prefix = "idle_", count = 6, fps = 8 },
    YaoTu    = { folder = "Textures/Characters/YaoTu/idle",    prefix = "idle_", count = 6, fps = 8 },
    HuJing   = { folder = "Textures/Characters/HuJing/idle",   prefix = "idle_", count = 6, fps = 8 },
}

--- NPC idle动画数据（杂货商人、村长老人）
local NPC_IDLE_ANIMS = {
    npc_merchant = { folder = "Textures/Characters/Shopkeeper/idle", count = 6, fps = 6 },
    npc_elder    = { folder = "Textures/Characters/VillageElder/idle", count = 6, fps = 6 },
}

--- 怪物模板ID→素材名映射
local MOB_SPRITE_MAP = {
    mob_wolf   = "LangYao",
    mob_rabbit = "YaoTu",
    mob_fox    = "HuJing",
}

--- 每种生物地图上的显示尺寸（按素材实际比例计算，统一最大边 = 56px）
local MAP_CREATURE_SIZES = {
    LingLang = { w = 74, h = 80 },   -- 168x182 → ratio 0.92, max边80
    LangYao  = { w = 36, h = 80 },   -- 55x122  → ratio 0.45, max边80
    YaoTu    = { w = 80, h = 77 },   -- 78x75   → ratio 1.04, max边80
    HuJing   = { w = 60, h = 80 },   -- 70x94   → ratio 0.74, max边80
}

--- 辅助函数：生成BOSS 6方向跑动动画表（帧文件无前缀，直接 0001.png）
local function makeBossRunAnims(base, count, fps)
    fps = fps or 8
    return {
        front      = { folder = base.."/run_front",      prefix = "", count = count, fps = fps },
        back       = { folder = base.."/run_back",       prefix = "", count = count, fps = fps },
        left       = { folder = base.."/run_left",       prefix = "", count = count, fps = fps },
        right      = { folder = base.."/run_right",      prefix = "", count = count, fps = fps },
        back_left  = { folder = base.."/run_back_left",  prefix = "", count = count, fps = fps },
        back_right = { folder = base.."/run_back_right", prefix = "", count = count, fps = fps },
    }
end

--- 世界BOSS跑动动画数据（6方向，8帧）
local MAP_BOSS_RUNS = {
    boss_qiongqi  = makeBossRunAnims("Textures/Boss/boss_qiongqi",  8, 8),
    boss_taowu    = makeBossRunAnims("Textures/Boss/boss_taowu",    8, 8),
    boss_yinglong = makeBossRunAnims("Textures/Boss/boss_yinglong", 8, 8),
}

--- 世界BOSS idle动画数据（面向敌人的待机）
local MAP_BOSS_IDLES = {
    boss_qiongqi  = { folder = "Textures/Boss/boss_qiongqi/idle_enemy",  prefix = "", count = 6, fps = 6 },
    boss_taowu    = { folder = "Textures/Boss/boss_taowu/idle_enemy",    prefix = "", count = 6, fps = 6 },
    boss_yinglong = { folder = "Textures/Boss/boss_yinglong/idle_enemy", prefix = "", count = 6, fps = 6 },
}

--- 世界BOSS 在地图上的显示尺寸（BOSS体型要大，突出霸气）
local MAP_BOSS_SIZES = {
    boss_qiongqi  = { w = 110, h = 135 },  -- 214x261 → ratio 0.82, 放大
    boss_taowu    = { w = 115, h = 150 },  -- 238x308 → ratio 0.77, 放大
    boss_yinglong = { w = 155, h = 147 },  -- 314x297 → ratio 1.06, 放大
}

--- 世界BOSS mapId→bossId 映射（从 WorldBossManager 数据自动构建）
local MAP_BOSS_LIST = {}  -- mapId → { bossId1, bossId2, ... }
for _, boss in ipairs(WorldBossMgr.Bosses) do
    local mid = boss.mapId
    if not MAP_BOSS_LIST[mid] then MAP_BOSS_LIST[mid] = {} end
    table.insert(MAP_BOSS_LIST[mid], { id = boss.id, name = boss.name, level = boss.level })
end

--- BOSS漫步参数（比小怪更慢更有气势）
local BOSS_WANDER_SPEED = 0.025
local BOSS_PAUSE_MIN = 2.5
local BOSS_PAUSE_MAX = 5.0
local mapBossSprites_ = {}
local mapDiXingSprites_ = {}
local diXingSpawnTimer_ = 0
local DI_XING_CHECK_INTERVAL = 300 -- 每5秒检查一次

-- 传送圈帧动画数据
local TELEPORT_CIRCLE_ANIM = {
    folder = "Textures/Effects/teleport_circle",
    prefix = "",
    count = 6,
    fps = 6,
}

--- 宠物跟随精灵
local petSprite_ = nil
local petImagePanel_ = nil
local petPosX_ = 0
local petPosY_ = 0
local petFacingLeft_ = false
local PET_FOLLOW_DIST = 0.08     -- 宠物开始跟随的距离阈值
local PET_STOP_DIST = 0.04       -- 宠物到此距离内停止（滞后区间防抖动）
local PET_FOLLOW_SPEED = 0.10    -- 宠物移动速度（略慢于玩家）
local petIsFollowing_ = false     -- 宠物当前是否在跟随移动中

--- 地图怪物精灵列表 { sprite, imagePanel, posX, posY, targetX, targetY, moveTimer, facingLeft, creatureKey, isMoving }
local mapMobSprites_ = {}
local MOB_WANDER_SPEED = 0.04    -- 怪物漫步速度
local MOB_PAUSE_MIN = 1.5        -- 怪物停留最短时间
local MOB_PAUSE_MAX = 4.0        -- 怪物停留最长时间

--- 生成帧图片路径
local function getMapFramePath(anim, frameIdx)
    return string.format("%s/%s%04d.png", anim.folder, anim.prefix, frameIdx)
end

--- 预加载帧动画所有帧图片到缓存（防止切帧闪烁）
local preloadedAnimCache_ = {}  -- 已预加载的动画 folder 集合
local function preloadAnimFrames(anim)
    if not anim or not anim.folder then return end
    local key = anim.folder .. "/" .. (anim.prefix or "")
    if preloadedAnimCache_[key] then return end  -- 已预加载过，跳过
    for i = 1, anim.count do
        cache:GetResource("Texture2D", getMapFramePath(anim, i))
    end
    preloadedAnimCache_[key] = true
end

--- 根据玩家 element+gender 获取动画集
local function getPlayerAnimSet()
    if not player_ then return nil end
    local key = (player_.element or "") .. "_" .. (player_.gender or "male")
    return MAP_CHAR_ANIMS[key]
end

--- 设置地图角色帧动画为idle循环
local function setMapCharIdle()
    if not charImagePanel_ then return end
    local animSet = charImagePanel_._animSet
    if not animSet then return end
    -- 移除已有动画实例
    for i = #mapFrameAnimInstances_, 1, -1 do
        if mapFrameAnimInstances_[i].panel == charImagePanel_ then
            table.remove(mapFrameAnimInstances_, i)
        end
    end
    local anim = animSet.idle
    if not anim then return end
    preloadAnimFrames(anim)
    table.insert(mapFrameAnimInstances_, {
        panel = charImagePanel_,
        animName = "idle",
        frame = 1,
        elapsed = 0,
        anim = anim,
        loop = true,
    })
    charImagePanel_:SetStyle({ backgroundImage = getMapFramePath(anim, 1) })
end

--- 驱动地图帧动画
local function updateMapFrameAnimations(dt)
    for i = #mapFrameAnimInstances_, 1, -1 do
        local inst = mapFrameAnimInstances_[i]
        if not inst.panel then
            table.remove(mapFrameAnimInstances_, i)
        else
            inst.elapsed = inst.elapsed + dt
            local interval = 1.0 / inst.anim.fps
            if inst.elapsed >= interval then
                inst.elapsed = inst.elapsed - interval
                inst.frame = inst.frame + 1
                if inst.frame > inst.anim.count then
                    if inst.loop then
                        inst.frame = 1
                        inst.panel:SetStyle({ backgroundImage = getMapFramePath(inst.anim, 1) })
                    else
                        table.remove(mapFrameAnimInstances_, i)
                    end
                else
                    inst.panel:SetStyle({ backgroundImage = getMapFramePath(inst.anim, inst.frame) })
                end
            end
        end
    end
end

--- 根据移动方向选择跑动动画方向
local function getRunDirection(dx, dy)
    if math.abs(dx) > math.abs(dy) then
        return dx < 0 and "left" or "right"
    else
        return dy < 0 and "back" or "front"
    end
end

--- 为地图生物面板设置跑动方向动画
local function setCreatureRunAnim(imagePanel, creatureKey, direction)
    local runAnims = MAP_CREATURE_RUNS[creatureKey]
    if not runAnims then return end
    local anim = runAnims[direction] or runAnims.front
    -- 移除已有的该面板动画实例
    for i = #mapFrameAnimInstances_, 1, -1 do
        if mapFrameAnimInstances_[i].panel == imagePanel then
            table.remove(mapFrameAnimInstances_, i)
        end
    end
    preloadAnimFrames(anim)
    table.insert(mapFrameAnimInstances_, {
        panel = imagePanel,
        animName = "run_" .. direction,
        frame = 1,
        elapsed = 0,
        anim = anim,
        loop = true,
    })
    imagePanel:SetStyle({ backgroundImage = getMapFramePath(anim, 1) })
end

--- 为地图生物面板设置idle动画
local function setCreatureIdleAnim(imagePanel, creatureKey)
    local anim = MAP_CREATURE_IDLES[creatureKey]
    if not anim then return end
    for i = #mapFrameAnimInstances_, 1, -1 do
        if mapFrameAnimInstances_[i].panel == imagePanel then
            table.remove(mapFrameAnimInstances_, i)
        end
    end
    preloadAnimFrames(anim)
    table.insert(mapFrameAnimInstances_, {
        panel = imagePanel,
        animName = "idle",
        frame = 1,
        elapsed = 0,
        anim = anim,
        loop = true,
    })
    imagePanel:SetStyle({ backgroundImage = getMapFramePath(anim, 1) })
end

--- 根据移动方向选择BOSS跑动方向（支持6方向：含back_left/back_right）
local function getBossRunDirection(dx, dy)
    local ax, ay = math.abs(dx), math.abs(dy)
    if ay > ax * 1.5 then
        -- 基本垂直
        return dy < 0 and "back" or "front"
    elseif ax > ay * 1.5 then
        -- 基本水平
        return dx < 0 and "left" or "right"
    else
        -- 斜向
        if dy < 0 then
            return dx < 0 and "back_left" or "back_right"
        else
            -- 没有 front_left/front_right，用 left/right 替代
            return dx < 0 and "left" or "right"
        end
    end
end

--- 为BOSS面板设置跑动方向动画
local function setBossRunAnim(imagePanel, bossId, direction)
    local runAnims = MAP_BOSS_RUNS[bossId]
    if not runAnims then return end
    local anim = runAnims[direction] or runAnims.front
    for i = #mapFrameAnimInstances_, 1, -1 do
        if mapFrameAnimInstances_[i].panel == imagePanel then
            table.remove(mapFrameAnimInstances_, i)
        end
    end
    preloadAnimFrames(anim)
    table.insert(mapFrameAnimInstances_, {
        panel = imagePanel,
        animName = "boss_run_" .. direction,
        frame = 1,
        elapsed = 0,
        anim = anim,
        loop = true,
    })
    imagePanel:SetStyle({ backgroundImage = getMapFramePath(anim, 1) })
end

--- 为BOSS面板设置idle动画
local function setBossIdleAnim(imagePanel, bossId)
    local anim = MAP_BOSS_IDLES[bossId]
    if not anim then return end
    for i = #mapFrameAnimInstances_, 1, -1 do
        if mapFrameAnimInstances_[i].panel == imagePanel then
            table.remove(mapFrameAnimInstances_, i)
        end
    end
    preloadAnimFrames(anim)
    table.insert(mapFrameAnimInstances_, {
        panel = imagePanel,
        animName = "boss_idle",
        frame = 1,
        elapsed = 0,
        anim = anim,
        loop = true,
    })
    imagePanel:SetStyle({ backgroundImage = getMapFramePath(anim, 1) })
end

--- 创建宠物跟随精灵
local function createPetFollowSprite(playerPosX, playerPosY)
    local PetMgr = require "Systems.PetManager"
    local pet = PetMgr.GetActivePet()
    if not pet or pet.templateId ~= "pet_wolf" then return nil end

    local creatureKey = "LingLang"
    local idleAnim = MAP_CREATURE_IDLES[creatureKey]
    if not idleAnim then return nil end

    local initImg = getMapFramePath(idleAnim, 1)
    petPosX_ = playerPosX - 0.04
    petPosY_ = playerPosY + 0.03
    petFacingLeft_ = false

    local cSize = MAP_CREATURE_SIZES[creatureKey] or { w = 74, h = 80 }
    petImagePanel_ = UI.Panel {
        width = cSize.w, height = cSize.h,
        backgroundImage = initImg,
        backgroundSize = "contain",
    }

    -- 设置idle动画
    setCreatureIdleAnim(petImagePanel_, creatureKey)

    local containerW = cSize.w + 16
    local containerH = cSize.h + 20
    petSprite_ = UI.Panel {
        position = "absolute",
        left = tostring(math.floor(petPosX_ * 100)) .. "%",
        top = tostring(math.floor(petPosY_ * 100)) .. "%",
        width = containerW, height = containerH,
        marginLeft = -math.floor(containerW / 2),
        marginTop = -(containerH + 4),
        alignItems = "center",
        onClick = function()
            if not pet then return end
            -- 点击宠物弹出宠物信息
            local PetScene = require "UI.PetScene"
            if GameState then
                GameState.ChangeState("PET_SCENE")
            end
        end,
        children = {
            UI.Panel {
                backgroundColor = {50, 100, 50, 180},
                paddingHorizontal = 6,
                paddingVertical = 2,
                borderRadius = 8,
                children = {
                    UI.Label {
                        text = pet.name or "灵狼",
                        fontSize = 9,
                        fontColor = {180, 255, 180, 255},
                        fontWeight = "bold",
                        textAlign = "center",
                    },
                },
            },
            petImagePanel_,
        },
    }
    return petSprite_
end

--- 创建一个地图怪物漫步精灵
local function createMobWanderSprite(mobConfig, creatureKey)
    local idleAnim = MAP_CREATURE_IDLES[creatureKey]
    if not idleAnim then return nil end

    local initImg = getMapFramePath(idleAnim, 1)
    -- 随机初始位置（限制在地图安全区域内）
    local posX = 0.10 + math.random() * 0.80
    local posY = 0.20 + math.random() * 0.60

    local cSize = MAP_CREATURE_SIZES[creatureKey] or { w = 74, h = 80 }
    local imagePanel = UI.Panel {
        width = cSize.w, height = cSize.h,
        backgroundImage = initImg,
        backgroundSize = "contain",
    }

    local containerW = cSize.w + 12
    local containerH = cSize.h + 18
    local sprite = UI.Panel {
        position = "absolute",
        left = tostring(math.floor(posX * 100)) .. "%",
        top = tostring(math.floor(posY * 100)) .. "%",
        width = containerW, height = containerH,
        marginLeft = -math.floor(containerW / 2),
        marginTop = -(containerH + 4),
        alignItems = "center",
        onClick = function()
            MainScene.ShowWorldBossDialog(mobConfig)
        end,
        children = {
            UI.Panel {
                backgroundColor = {120, 40, 30, 160},
                paddingHorizontal = 5,
                paddingVertical = 1,
                borderRadius = 6,
                children = {
                    UI.Label {
                        text = mobConfig.name,
                        fontSize = 8,
                        fontColor = {255, 200, 180, 255},
                        textAlign = "center",
                    },
                },
            },
            imagePanel,
        },
    }

    -- 启动idle动画
    setCreatureIdleAnim(imagePanel, creatureKey)

    return {
        sprite = sprite,
        imagePanel = imagePanel,
        posX = posX,
        posY = posY,
        targetX = posX,
        targetY = posY,
        moveTimer = math.random() * MOB_PAUSE_MAX,  -- 随机初始等待
        facingLeft = false,
        creatureKey = creatureKey,
        isMoving = false,
        currentDir = nil,
    }
end

--- 创建世界BOSS漫步精灵
local function createBossWanderSprite(bossInfo)
    local bossId = bossInfo.id
    local idleAnim = MAP_BOSS_IDLES[bossId]
    if not idleAnim then return nil end

    local initImg = getMapFramePath(idleAnim, 1)
    -- BOSS 随机初始位置（限制在地图安全区域内）
    local posX = 0.15 + math.random() * 0.70
    local posY = 0.25 + math.random() * 0.50

    local bSize = MAP_BOSS_SIZES[bossId] or { w = 90, h = 90 }
    local imagePanel = UI.Panel {
        width = bSize.w, height = bSize.h,
        backgroundImage = initImg,
        backgroundSize = "contain",
    }

    local containerW = bSize.w + 16
    local containerH = bSize.h + 30
    local sprite = UI.Panel {
        position = "absolute",
        left = tostring(math.floor(posX * 100)) .. "%",
        top = tostring(math.floor(posY * 100)) .. "%",
        width = containerW, height = containerH,
        marginLeft = -math.floor(containerW / 2),
        marginTop = -(containerH + 4),
        alignItems = "center",
        pointerEvents = "none",
        children = {
            -- BOSS名称标签（红底金字，比普通怪大）
            UI.Panel {
                backgroundColor = {160, 30, 20, 200},
                paddingHorizontal = 8,
                paddingVertical = 2,
                borderRadius = 8,
                borderWidth = 1,
                borderColor = {255, 200, 100, 180},
                children = {
                    UI.Label {
                        text = "Lv." .. bossInfo.level .. " " .. bossInfo.name,
                        fontSize = 10,
                        fontColor = {255, 230, 150, 255},
                        fontWeight = "bold",
                        textAlign = "center",
                        textShadow = { offsetX = 0, offsetY = 1, blur = 2, color = {0, 0, 0, 200} },
                    },
                },
            },
            imagePanel,
        },
    }

    -- 启动idle动画
    setBossIdleAnim(imagePanel, bossId)

    return {
        sprite = sprite,
        imagePanel = imagePanel,
        posX = posX,
        posY = posY,
        targetX = posX,
        targetY = posY,
        moveTimer = math.random() * BOSS_PAUSE_MAX,
        bossId = bossId,
        isMoving = false,
        currentDir = nil,
    }
end

--- 创建地星精灵（在地图上显示地煞星/天罡星，点击弹出击杀对话框）
local function createDiXingSprite(dxInfo)
    if not dxInfo then return nil end

    local isTG = dxInfo.isTianGang or false
    local posX = dxInfo.posX or (0.1 + math.random() * 0.8)
    local posY = dxInfo.posY or (0.2 + math.random() * 0.6)

    -- 地星标识
    local labelText = "⭐" .. dxInfo.stars .. "星 " .. dxInfo.name
    local bgColor = isTG and {180, 60, 180, 230} or {100, 40, 160, 230}
    local borderColor = isTG and {255, 200, 100, 255} or {200, 160, 80, 255}

    local sprite = UI.Panel {
        position = "absolute",
        left = tostring(math.floor(posX * 100)) .. "%",
        top = tostring(math.floor(posY * 100)) .. "%",
        width = 72, height = 96,
        marginLeft = -36, marginTop = -82,
        alignItems = "center", gap = 3,
        onClick = function()
            MainScene.ShowDiXingDialog(dxInfo)
        end,
        children = {
            -- 星名标签
            UI.Panel {
                backgroundColor = bgColor,
                paddingHorizontal = 8, paddingVertical = 2,
                borderRadius = 8, borderWidth = 1.5,
                borderColor = borderColor,
                children = {
                    UI.Label {
                        text = labelText,
                        fontSize = 9,
                        fontColor = {255, 230, 150, 255},
                        fontWeight = "bold",
                        textAlign = "center",
                        textShadow = { offsetX = 0, offsetY = 1, blur = 3, color = {0, 0, 0, 220} },
                    },
                },
            },
            -- 星图标
            UI.Panel {
                width = 36, height = 36,
                backgroundColor = isTG and {200, 80, 200, 240} or {120, 60, 180, 240},
                borderRadius = 18,
                borderWidth = 2,
                borderColor = borderColor,
                justifyContent = "center",
                alignItems = "center",
                children = {
                    UI.Label {
                        text = isTG and "天" or "地",
                        fontSize = 18,
                        fontColor = {255, 230, 150, 255},
                        fontWeight = "bold",
                    },
                },
            },
        },
    }
    return sprite
end

--- 驱动世界BOSS漫步逻辑
local function updateBossWander(dt)
    for _, boss in ipairs(mapBossSprites_) do
        if boss.isMoving then
            local dx = boss.targetX - boss.posX
            local dy = boss.targetY - boss.posY
            local dist = math.sqrt(dx * dx + dy * dy)

            if dist < 0.01 then
                -- 到达目标，停下来idle
                boss.isMoving = false
                boss.moveTimer = BOSS_PAUSE_MIN + math.random() * (BOSS_PAUSE_MAX - BOSS_PAUSE_MIN)
                boss.currentDir = nil
                setBossIdleAnim(boss.imagePanel, boss.bossId)
            else
                local step = BOSS_WANDER_SPEED * dt
                if step >= dist then
                    boss.posX = boss.targetX
                    boss.posY = boss.targetY
                else
                    boss.posX = boss.posX + (dx / dist) * step
                    boss.posY = boss.posY + (dy / dist) * step
                end

                -- 选择BOSS跑动方向动画（6方向）
                local dir = getBossRunDirection(dx, dy)
                if boss.currentDir ~= dir then
                    boss.currentDir = dir
                    setBossRunAnim(boss.imagePanel, boss.bossId, dir)
                end

                boss.sprite:SetStyle({
                    left = tostring(math.floor(boss.posX * 100)) .. "%",
                    top = tostring(math.floor(boss.posY * 100)) .. "%",
                })
            end
        else
            -- 等待中
            boss.moveTimer = boss.moveTimer - dt
            if boss.moveTimer <= 0 then
                -- BOSS 巡逻范围比小怪大一些
                local range = 0.10 + math.random() * 0.15
                boss.targetX = math.max(0.10, math.min(0.90, boss.posX + (math.random() - 0.5) * range * 2))
                boss.targetY = math.max(0.20, math.min(0.80, boss.posY + (math.random() - 0.5) * range * 2))
                boss.isMoving = true
            end
        end
    end
end

--- 驱动宠物跟随逻辑（带滞后区间防抖动）
local function updatePetFollow(dt)
    if not petSprite_ or not petImagePanel_ or not player_ then return end
    local playerX = player_.location.posX or 0.5
    local playerY = player_.location.posY or 0.7

    local dx = playerX - petPosX_
    local dy = playerY - petPosY_
    local dist = math.sqrt(dx * dx + dy * dy)

    -- 滞后判断：距离 > PET_FOLLOW_DIST 时开始跟随，< PET_STOP_DIST 时才停止
    if not petIsFollowing_ then
        if dist > PET_FOLLOW_DIST then
            petIsFollowing_ = true
        end
    else
        if dist < PET_STOP_DIST then
            petIsFollowing_ = false
        end
    end

    if petIsFollowing_ then
        -- 移动跟随（目标是玩家身后偏移位置）
        local behindX = charFacingLeft_ and 0.04 or -0.04
        local targetX = playerX + behindX
        local targetY = playerY + 0.03
        local tdx = targetX - petPosX_
        local tdy = targetY - petPosY_
        local tdist = math.sqrt(tdx * tdx + tdy * tdy)

        if tdist > 0.005 then
            local step = PET_FOLLOW_SPEED * dt
            if step >= tdist then
                petPosX_ = targetX
                petPosY_ = targetY
            else
                petPosX_ = petPosX_ + (tdx / tdist) * step
                petPosY_ = petPosY_ + (tdy / tdist) * step
            end

            -- 选择跑动方向动画（仅方向变化时切换，避免每帧重置）
            local dir = getRunDirection(tdx, tdy)
            if petImagePanel_._currentRunDir ~= dir then
                petImagePanel_._currentRunDir = dir
                setCreatureRunAnim(petImagePanel_, "LingLang", dir)
            end
        end

        petSprite_:SetStyle({
            left = tostring(math.floor(petPosX_ * 100)) .. "%",
            top = tostring(math.floor(petPosY_ * 100)) .. "%",
        })
    else
        -- 停止时切换idle（只切换一次）
        if petImagePanel_._currentRunDir then
            petImagePanel_._currentRunDir = nil
            setCreatureIdleAnim(petImagePanel_, "LingLang")
        end
    end
end

--- 驱动地图怪物漫步逻辑
local function updateMobWander(dt)
    for _, mob in ipairs(mapMobSprites_) do
        if mob.isMoving then
            -- 移动中
            local dx = mob.targetX - mob.posX
            local dy = mob.targetY - mob.posY
            local dist = math.sqrt(dx * dx + dy * dy)

            if dist < 0.01 then
                -- 到达目标
                mob.isMoving = false
                mob.moveTimer = MOB_PAUSE_MIN + math.random() * (MOB_PAUSE_MAX - MOB_PAUSE_MIN)
                mob.currentDir = nil
                setCreatureIdleAnim(mob.imagePanel, mob.creatureKey)
            else
                local step = MOB_WANDER_SPEED * dt
                if step >= dist then
                    mob.posX = mob.targetX
                    mob.posY = mob.targetY
                else
                    mob.posX = mob.posX + (dx / dist) * step
                    mob.posY = mob.posY + (dy / dist) * step
                end

                -- 选择跑动方向动画
                local dir = getRunDirection(dx, dy)
                if mob.currentDir ~= dir then
                    mob.currentDir = dir
                    setCreatureRunAnim(mob.imagePanel, mob.creatureKey, dir)
                end

                mob.sprite:SetStyle({
                    left = tostring(math.floor(mob.posX * 100)) .. "%",
                    top = tostring(math.floor(mob.posY * 100)) .. "%",
                })
            end
        else
            -- 等待中
            mob.moveTimer = mob.moveTimer - dt
            if mob.moveTimer <= 0 then
                -- 选择新的随机目标（在当前位置附近小范围移动）
                local range = 0.08 + math.random() * 0.12
                mob.targetX = math.max(0.08, math.min(0.92, mob.posX + (math.random() - 0.5) * range * 2))
                mob.targetY = math.max(0.18, math.min(0.85, mob.posY + (math.random() - 0.5) * range * 2))
                mob.isMoving = true
            end
        end
    end
end

-- 对话框
local dialogModal_ = nil
local dialogLabel_ = nil
local dialogNameLabel_ = nil
local dialogContinueLabel_ = nil

-- 任务图标资源路径（高清大图 256x256）
local ICON_QUEST_MAIN  = "image/quest_main_lg_20260429112643.png"
local ICON_QUEST_SIDE  = "image/quest_side_lg_20260429112623.png"
local ICON_REWARD_EXP    = "image/reward_exp_lg_20260429112624.png"
local ICON_REWARD_SILVER = "image/reward_silver_lg_20260429112837.png"
local ICON_REWARD_COPPER = "image/reward_copper_lg_20260429112844.png"
local ICON_OBJ_COMBAT  = "image/obj_combat_lg_20260429112850.png"
local ICON_OBJ_TALK    = "image/obj_talk_lg_20260429112647.png"
local ICON_OBJ_COLLECT = "image/obj_collect_lg_20260429112646.png"


local function QuestTypeIconMS(qtype)
    if qtype == "main" then return ICON_QUEST_MAIN end
    return ICON_QUEST_SIDE
end

local function ObjTypeIconMS(objType)
    if objType == "talk_npc" then return ICON_OBJ_TALK end
    if objType == "kill_monster" or objType == "win_battle" or objType == "catch_pet" then return ICON_OBJ_COMBAT end
    if objType == "collect_item" then return ICON_OBJ_COLLECT end
    return ICON_OBJ_COMBAT
end
local dialogIndex_ = 0
local dialogList_ = {}
local dialogTravelTarget_ = nil

local function FormatNPCDialogueText(text)
    local p = PlayerData.GetPlayer()
    local playerName = (p and p.name and p.name ~= "") and p.name or "少侠"
    text = tostring(text or "")
    text = text:gsub("{playerName}", playerName)
    text = text:gsub("{player}", playerName)
    text = text:gsub("%%PLAYER%%", playerName)

    -- 问道端游NPC对白常以玩家名/少侠开场；配置里没写占位符时也补上称呼。
    if text ~= "" and not text:find(playerName, 1, true) and not text:find("少侠", 1, true) then
        local suffix = (playerName == "少侠") and "" or "少侠"
        text = playerName .. suffix .. "，" .. text
    end
    return text
end

local function GetNPCQuestMarkerState(npc)
    local QuestManager = require "Systems.QuestManager"
    local p = PlayerData.GetPlayer()
    if not p or not npc or not npc.quests or #npc.quests == 0 then return nil end

    local readyToTurnIn = {}
    local activeForNPC = QuestManager.GetNPCQuestsInProgress(npc.id, npc.quests)
    for _, qId in ipairs(activeForNPC) do
        if QuestManager.IsQuestCompleted(qId) then
            table.insert(readyToTurnIn, qId)
        end
    end
    if #readyToTurnIn > 0 then
        return {
            text = "?",
            kind = "complete",
            color = {80, 230, 90, 255},
            glow = {80, 230, 90, 210},
            bg = {15, 70, 22, 225},
        }
    end

    local available = QuestManager.GetAvailableQuestsByNPC(npc.id, npc.quests)
    if #available > 0 then
        return {
            text = "!",
            kind = "available",
            color = {255, 220, 45, 255},
            glow = {255, 200, 40, 210},
            bg = {95, 70, 10, 225},
        }
    end
    return nil
end

local function GoToNPCOrTargetMap(npcId)
    if not npcId then return false end
    if currentMap_ then
        local npc = MapConfig.GetNPC(currentMap_.id, npcId)
        if npc then
            walkToPosition(npc.posX, npc.posY)
            UI.Toast.Show("正在前往" .. (npc.name or "目标") .. "...", { variant = "info", duration = 1.5 })
            return true
        end
    end
    local npcMapId, _ = MapConfig.FindNPCMap(npcId)
    if npcMapId then
        pendingWalkToNPC_ = npcId
        MainScene.TeleportTo(npcMapId)
        return true
    end
    return false
end

local function GetDialogTravelTarget(npc)
    local QuestManager = require "Systems.QuestManager"
    local activeQuests = QuestManager.GetActiveQuests()
    for _, aq in ipairs(activeQuests) do
        if aq.status == 3 then
            local questDef = QuestManager.GetQuestData(aq.id)
            if questDef and questDef.npcId and npc and npc.quests then
                for _, qId in ipairs(npc.quests) do
                    if qId == aq.id then
                        return { label = "前往交任务", npcId = questDef.npcId, quest = aq }
                    end
                end
            end
        end
        for _, obj in ipairs(aq.objectives or {}) do
            local done = (obj.current or 0) >= (obj.target or 1)
            if not done then
                if obj.type == "talk_npc" and obj.objectiveTarget then
                    return { label = "前往", npcId = obj.objectiveTarget, quest = aq }
                elseif obj.type == "kill_monster" or obj.type == "win_battle" or obj.type == "catch_pet" then
                    return { label = "前往", battle = true, quest = aq }
                end
            end
        end
    end
    return nil
end


-- ============================================================================
-- 状态栏
-- ============================================================================
local function CreateStatusBar()
    local p = player_
    local elem = ElementConfig.GetElement(p.element)
    local elemColor = elem and elem.color or C.GOLD_PRIMARY

    nameLabel_ = UI.Label {
        text = p.name,
        fontSize = S.FONT_BODY + 1,
        fontColor = C.TEXT_GOLD,
        fontWeight = "bold",
        textShadow = { offsetX = 0, offsetY = 1, blur = 3, color = {0, 0, 0, 160} },
    }
    levelLabel_ = UI.Label {
        text = "Lv." .. p.level,
        fontSize = S.FONT_SMALL,
        fontColor = C.GOLD_LIGHT,
        textShadow = { offsetX = 0, offsetY = 1, blur = 2, color = {0, 0, 0, 100} },
    }

    hpText_ = UI.Label {
        text = p.hp .. "/" .. p.maxHp,
        fontSize = 9,
        fontColor = C.TEXT_WHITE,
        position = "absolute", top = 0, left = 0, right = 0, bottom = 0,
        textAlign = "center",
        verticalAlign = "middle",
        textShadow = { offsetX = 0, offsetY = 1, blur = 1, color = {0, 0, 0, 200} },
    }
    mpText_ = UI.Label {
        text = p.mp .. "/" .. p.maxMp,
        fontSize = 9,
        fontColor = C.TEXT_WHITE,
        position = "absolute", top = 0, left = 0, right = 0, bottom = 0,
        textAlign = "center",
        verticalAlign = "middle",
        textShadow = { offsetX = 0, offsetY = 1, blur = 1, color = {0, 0, 0, 200} },
    }

    hpBar_ = UI.ProgressBar {
        value = p.hp / p.maxHp,
        width = "100%", height = 14,
        borderRadius = 7,
        backgroundColor = {40, 18, 18, 220},
        fillColor = {56, 170, 60, 255},
        borderWidth = 1,
        borderColor = {80, 200, 80, 60},
        transition = "value 0.3s easeOut",
    }
    mpBar_ = UI.ProgressBar {
        value = p.mp / p.maxMp,
        width = "100%", height = 12,
        borderRadius = 6,
        backgroundColor = {18, 18, 45, 220},
        fillColor = {50, 120, 230, 255},
        borderWidth = 1,
        borderColor = {80, 140, 255, 60},
        transition = "value 0.3s easeOut",
    }
    expBar_ = UI.ProgressBar {
        value = p.exp / math.max(1, p.expToNext),
        width = "100%", height = 8,
        borderRadius = 4,
        backgroundColor = {45, 35, 12, 220},
        fillColor = {240, 185, 10, 255},
        borderWidth = 1,
        borderColor = {255, 210, 60, 50},
        transition = "value 0.3s easeOut",
    }

    return UI.Panel {
        width = "100%",
        backgroundColor = {35, 24, 14, 220},
        paddingLeft = 6,
        paddingRight = 8,
        paddingTop = 4,
        paddingBottom = 4,
        borderBottomWidth = 1.5,
        borderBottomColor = {160, 115, 35, 160},
        boxShadow = {
            { x = 0, y = 2, blur = 8, spread = 0, color = {0, 0, 0, 100} },
        },
        children = {
            -- 整体横向：头像 | 信息列 | 货币
            UI.Panel {
                width = "100%",
                flexDirection = "row",
                alignItems = "center",
                gap = 8,
                children = {
                    -- 头像（圆形+元素色边框）
                    UI.Panel {
                        width = 48, height = 48,
                        borderRadius = 24,
                        borderWidth = 2.5,
                        borderColor = {elemColor[1], elemColor[2], elemColor[3], 200},
                        backgroundColor = {20, 14, 8, 240},
                        justifyContent = "center",
                        alignItems = "center",
                        boxShadow = {
                            { x = 0, y = 0, blur = 10, spread = 2, color = {elemColor[1], elemColor[2], elemColor[3], 100} },
                        },
                        children = {
                            UI.Panel {
                                width = 38, height = 38,
                                borderRadius = 19,
                                overflow = "hidden",
                                borderWidth = 1,
                                borderColor = {elemColor[1], elemColor[2], elemColor[3], 60},
                                backgroundImage = elem and elem.icon or "",
                                backgroundFit = "contain",
                                pointerEvents = "none",
                            },
                        },
                    },
                    -- 中间信息列：名字+等级 / HP / MP / EXP
                    UI.Panel {
                        flex = 1, flexShrink = 1,
                        gap = 2,
                        children = {
                            -- 名字 + 等级 + 元素标签（一行）
                            UI.Panel {
                                flexDirection = "row",
                                alignItems = "center",
                                gap = 6,
                                children = {
                                    nameLabel_,
                                    levelLabel_,
                                    UI.Panel {
                                        backgroundColor = {elemColor[1], elemColor[2], elemColor[3], 35},
                                        paddingHorizontal = 5,
                                        paddingVertical = 1,
                                        borderRadius = 6,
                                        borderWidth = 1,
                                        borderColor = {elemColor[1], elemColor[2], elemColor[3], 80},
                                        children = {
                                            UI.Label {
                                                text = elem and elem.name or "",
                                                fontSize = 9,
                                                fontColor = elemColor,
                                                fontWeight = "bold",
                                            },
                                        },
                                    },
                                },
                            },
                            -- HP 条
                            UI.Panel {
                                width = "100%",
                                flexDirection = "row", alignItems = "center", gap = 4,
                                children = {
                                    UI.Label { text = "HP", fontSize = 8, fontColor = {120, 230, 120, 220}, fontWeight = "bold", width = 18 },
                                    UI.Panel { flex = 1, height = 12, children = { hpBar_, hpText_ } },
                                },
                            },
                            -- MP 条
                            UI.Panel {
                                width = "100%",
                                flexDirection = "row", alignItems = "center", gap = 4,
                                children = {
                                    UI.Label { text = "MP", fontSize = 8, fontColor = {100, 170, 255, 220}, fontWeight = "bold", width = 18 },
                                    UI.Panel { flex = 1, height = 10, children = { mpBar_, mpText_ } },
                                },
                            },
                            -- EXP 条
                            UI.Panel {
                                width = "100%",
                                flexDirection = "row", alignItems = "center", gap = 4,
                                children = {
                                    UI.Label { text = "EXP", fontSize = 7, fontColor = {255, 210, 60, 200}, width = 18 },
                                    UI.Panel { flex = 1, height = 7, children = { expBar_ } },
                                },
                            },
                        },
                    },
                    -- 货币（右侧竖排）
                    UI.Panel {
                        gap = 3,
                        alignItems = "flex-end",
                        backgroundColor = {0, 0, 0, 30},
                        borderRadius = 6,
                        paddingHorizontal = 6,
                        paddingVertical = 3,
                        children = {
                            AssetHelper.CreateCurrencyLabel("silver", p.money.silver, { fontSize = S.FONT_TINY, iconSize = 12 }),
                            AssetHelper.CreateCurrencyLabel("copper", p.money.copper, { fontSize = S.FONT_TINY, iconSize = 12 }),
                        },
                    },
                },
            },
        },
    }
end

-- ============================================================================
-- 地图区域
-- ============================================================================
local function CreateNPCWidget(npc)
    -- 判断是否有任务（用于发光效果）
    local questMarkerState = GetNPCQuestMarkerState(npc)
    local hasQuest = (questMarkerState ~= nil) or (npc.type == "quest" and npc.quests and #npc.quests > 0)

    -- NPC类型对应的边框颜色
    local borderCol = hasQuest and {220, 180, 50, 255} or {180, 150, 100, 200}
    local bgCol = hasQuest and {50, 35, 15, 235} or {35, 25, 15, 220}

    -- NPC职能图标标签
    local roleText = ""
    if npc.type == "shop" then roleText = "商"
    elseif npc.type == "forge" then roleText = "锻"
    elseif npc.type == "auction" then roleText = "拍"
    elseif npc.type == "skill_learn" then roleText = "技"
    elseif npc.type == "daoxing" then roleText = "道"
    elseif npc.type == "tianxing" then roleText = "星"
    elseif npc.type == "activity" then roleText = "活"
    elseif npc.type == "guild" then roleText = "帮"
    elseif npc.type == "reward" then roleText = "签"
    elseif npc.type == "trainer" then roleText = "炼"
    elseif npc.type == "pet" then roleText = "灵"
    elseif npc.type == "artifact" then roleText = "宝"
    elseif npc.type == "jewelry" then roleText = "饰"
    elseif npc.type == "wushenshan" then roleText = "山"
    elseif npc.type == "storage" then roleText = "库"
    elseif npc.type == "dungeon" then roleText = "副"
    elseif npc.type == "ascend" then roleText = "仙"
    elseif npc.type == "fairy_task" then roleText = "务"
    elseif npc.type == "fairy_weapon" then roleText = "器"
    elseif npc.type == "escort" then roleText = "镖"
    elseif npc.type == "house" then roleText = "居"
    elseif npc.type == "marriage" then roleText = "缘"
    elseif npc.type == "baby" then roleText = "娃"
    elseif npc.type == "guardian" then roleText = "守"
    elseif npc.type == "nascent" then roleText = "婴"
    elseif npc.type == "leader" then roleText = "掌"
    elseif npc.type == "zhengdao" then roleText = "殿"
    elseif npc.type == "hero_assembly" then roleText = "英"
    elseif npc.type == "map_guardian" then roleText = "护"
    elseif npc.type == "team" then roleText = "队"
    elseif npc.type == "ranking" then roleText = "榜"
    elseif npc.type == "wudao" then roleText = "悟"
    elseif npc.type == "soul" then roleText = "魂"
    elseif npc.type == "gem" then roleText = "宝"
    elseif npc.type == "tongtian" then roleText = "塔"
    end

    -- 任务标记文字（!可接/?可交），颜色按问道端游习惯：黄叹号、绿问号
    local markerChildren = {}
    if questMarkerState then
        table.insert(markerChildren, UI.Panel {
            position = "absolute",
            top = -18, right = -8,
            width = 26, height = 26,
            borderRadius = 13,
            backgroundColor = questMarkerState.bg,
            borderWidth = 2,
            borderColor = questMarkerState.color,
            justifyContent = "center",
            alignItems = "center",
            transition = "all 0.8s easeInOut",
            boxShadow = {
                { x = 0, y = 0, blur = 12, spread = 4, color = questMarkerState.glow },
                { x = 0, y = 1, blur = 3, spread = 0, color = {0, 0, 0, 150} },
            },
            children = {
                UI.Label {
                    text = questMarkerState.text,
                    fontSize = 18,
                    fontColor = questMarkerState.color,
                    fontWeight = "bold",
                    textAlign = "center",
                    textShadow = { offsetX = 0, offsetY = 0, blur = 4, color = {255, 255, 255, 180} },
                },
            },
        })
    elseif roleText ~= "" then
        -- 非任务NPC显示职能标签
        table.insert(markerChildren, UI.Panel {
            position = "absolute",
            top = -10, right = -4,
            width = 20, height = 20,
            borderRadius = 10,
            backgroundColor = {100, 70, 30, 230},
            borderWidth = 1,
            borderColor = C.GOLD_ACCENT,
            justifyContent = "center",
            alignItems = "center",
            children = {
                UI.Label {
                    text = roleText,
                    fontSize = 13,
                    fontColor = C.TEXT_WHITE,
                    fontWeight = "bold",
                },
            },
        })
    end

    local w = UI.Panel {
        position = "absolute",
        left = tostring(math.floor(npc.posX * 100)) .. "%",
        top = tostring(math.floor(npc.posY * 100)) .. "%",
        width = 72, height = 90,
        marginLeft = -36,
        marginTop = -78,
        alignItems = "center",
        gap = 3,
        onClick = function()
            -- 功能NPC直接跳转对应界面
            if npc.type == "shop" then
                GameState.ChangeState("SHOP")
                return
            elseif npc.type == "forge" then
                GameState.ChangeState("FORGE")
                return
            elseif npc.type == "auction" then
                GameState.ChangeState("AUCTION")
                return
            elseif npc.type == "skill" then
                GameState.ChangeState("SKILL")
                return
            elseif npc.type == "skill_learn" then
                GameState.ChangeState("SKILL_LEARN")
                return
            elseif npc.type == "daoxing" then
                GameState.ChangeState("DAO_XING")
                return
            elseif npc.type == "tianxing" then
                GameState.ChangeState("TIAN_XING")
                return
            elseif npc.type == "activity" then
                local ActivityScene = require "UI.ActivityScene"
                if ActivityScene and ActivityScene.OnEnter then
                    GameState.ChangeState("ACTIVITY")
                end
                return
            elseif npc.type == "guild" then
                GameState.ChangeState("SOCIAL")
                return
            elseif npc.type == "reward" then
                GameState.ChangeState("ACTIVITY")
                return
            elseif npc.type == "trainer" or npc.type == "pet" then
                GameState.ChangeState("PET")
                return
            elseif npc.type == "artifact" then
                GameState.ChangeState("ARTIFACT")
                return
            elseif npc.type == "jewelry" then
                GameState.ChangeState("JEWELRY")
                return
            elseif npc.type == "wushenshan" then
                GameState.ChangeState("WUSHENSHAN")
                return
            elseif npc.type == "storage" then
                GameState.ChangeState("STORAGE")
                return
            elseif npc.type == "dungeon" then
                GameState.ChangeState("DUNGEON")
                return
            elseif npc.type == "ascend" then
                GameState.ChangeState("ASCEND")
                return
            elseif npc.type == "fairy_task" then
                GameState.ChangeState("FAIRY_TASK")
                return
            elseif npc.type == "fairy_weapon" then
                GameState.ChangeState("FAIRY_WEAPON")
                return
            elseif npc.type == "escort" then
                GameState.ChangeState("ESCORT")
                return
            elseif npc.type == "house" then
                GameState.ChangeState("HOUSE")
                return
            elseif npc.type == "marriage" then
                GameState.ChangeState("MARRIAGE")
                return
            elseif npc.type == "baby" then
                GameState.ChangeState("BABY")
                return
            elseif npc.type == "guardian" then
                GameState.ChangeState("GUARDIAN")
                return
            elseif npc.type == "nascent" then
                GameState.ChangeState("NASCENT")
                return
            elseif npc.type == "leader" then
                GameState.ChangeState("LEADER")
                return
            elseif npc.type == "zhengdao" then
                GameState.ChangeState("ZHENG_DAO")
                return
            elseif npc.type == "hero_assembly" then
                GameState.ChangeState("HERO_ASSEMBLY")
                return
            elseif npc.type == "map_guardian" then
                GameState.ChangeState("MAP_GUARDIAN")
                return
            elseif npc.type == "team" then
                GameState.ChangeState("TEAM")
                return
            elseif npc.type == "ranking" then
                GameState.ChangeState("RANKING")
                return
            elseif npc.type == "wudao" then
                GameState.ChangeState("WU_DAO")
                return
            elseif npc.type == "soul" then
                GameState.ChangeState("SOUL")
                return
            elseif npc.type == "gem" then
                GameState.ChangeState("GEM")
                return
            elseif npc.type == "tongtian" then
                GameState.ChangeState("TONGTAIN")
                return
            elseif npc.type == "mount" then
                GameState.ChangeState("MOUNT")
                return
            elseif npc.type == "brotherhood" then
                GameState.ChangeState("BROTHERHOOD")
                return
            elseif npc.type == "tribulation" then
                GameState.ChangeState("TRIBULATION")
                return
            elseif npc.type == "shenhun" then
                GameState.ChangeState("SHENHUN")
                return
            end
            -- 有任务标记的NPC优先处理任务
            if npc.type == "quest" and npc.quests and #npc.quests > 0 then
                MainScene.HandleQuestNPC(npc)
            else
                MainScene.ShowNPCDialog(npc)
            end
        end,
        children = {
            -- 任务/职能标记（浮动在右上角）
            table.unpack(markerChildren),
            -- NPC名字标签（仿端游头顶血条/闪烁底板）
            UI.Panel {
                backgroundColor = bgCol,
                paddingHorizontal = 10,
                paddingVertical = 3,
                borderRadius = 10,
                borderWidth = 1,
                borderColor = borderCol,
                transition = "all 0.9s easeInOut",
                boxShadow = hasQuest and {
                    { x = 0, y = 0, blur = 10, spread = 2, color = {255, 205, 55, 120} },
                } or {
                    { x = 0, y = 1, blur = 4, spread = 0, color = {0, 0, 0, 120} },
                },
                children = {
                    UI.Label {
                        text = npc.name,
                        fontSize = S.FONT_SMALL,
                        fontColor = hasQuest and {255, 230, 110, 255} or C.TEXT_GOLD,
                        fontWeight = "bold",
                        textAlign = "center",
                        textShadow = { offsetX = 0, offsetY = 1, blur = 3, color = {0, 0, 0, 220} },
                    },
                },
            },
            -- NPC图标
            (function()
                local npcAnim = NPC_IDLE_ANIMS[npc.id]
                if npcAnim then
                    -- 有帧动画的NPC：直接显示精灵，无背景框
                    local animData = { folder = npcAnim.folder, prefix = "", count = npcAnim.count, fps = npcAnim.fps }
                    local firstFrame = getMapFramePath(animData, 1)
                    local imgPanel = UI.Panel {
                        width = 72, height = 88,
                        backgroundImage = firstFrame,
                        backgroundSize = "contain",
                        pointerEvents = "none",
                    }
                    -- 预加载并注册帧动画驱动
                    preloadAnimFrames(animData)
                    table.insert(mapFrameAnimInstances_, {
                        panel = imgPanel,
                        animName = "idle",
                        frame = 1,
                        elapsed = 0,
                        anim = animData,
                        loop = true,
                    })
                    return imgPanel
                else
                    -- 静态图标NPC：保留精致边框
                    return UI.Panel {
                        width = 64, height = 76,
                        backgroundColor = {250, 240, 220, 240},
                        borderRadius = 8,
                        borderWidth = hasQuest and 2 or 1.5,
                        borderColor = borderCol,
                        justifyContent = "center",
                        alignItems = "center",
                        overflow = "hidden",
                        boxShadow = hasQuest and {
                            { x = 0, y = 0, blur = 14, spread = 4, color = {220, 180, 50, 140} },
                        } or {
                            { x = 0, y = 3, blur = 6, spread = 0, color = {0, 0, 0, 100} },
                        },
                        children = {
                            UI.Panel {
                                width = 58, height = 70,
                                backgroundImage = npc.icon,
                                backgroundFit = "contain",
                                pointerEvents = "none",
                            },
                        },
                    }
                end
            end)(),
        },
    }
    return w
end

local function CreateTeleportWidget(tp)
    local circleW = 86   -- 228:238 → 按比例放大
    local circleH = 90

    -- 传送圈帧动画面板
    local tpImagePanel = UI.Panel {
        width = circleW, height = circleH,
        backgroundImage = getMapFramePath(TELEPORT_CIRCLE_ANIM, 1),
        backgroundSize = "contain",
    }
    -- 注册帧动画循环
    preloadAnimFrames(TELEPORT_CIRCLE_ANIM)
    table.insert(mapFrameAnimInstances_, {
        panel = tpImagePanel,
        animName = "teleport_circle",
        frame = 1,
        elapsed = 0,
        anim = TELEPORT_CIRCLE_ANIM,
        loop = true,
    })

    local containerW = circleW + 20
    local w = UI.Panel {
        position = "absolute",
        left = tostring(math.floor(tp.posX * 100)) .. "%",
        top = tostring(math.floor(tp.posY * 100)) .. "%",
        width = containerW,
        marginLeft = -math.floor(containerW / 2),
        marginTop = -math.floor(circleH / 2),
        alignItems = "center",
        gap = 3,
        onClick = function()
            -- 等级检查
            local targetMap = MapConfig.GetMap(tp.target)
            if targetMap and player_ then
                if player_.level < targetMap.level[1] then
                    UI.Toast.Show("等级不足，需要Lv." .. targetMap.level[1], { variant = "warning" })
                    return
                end
            end
            -- 走向传送圈位置，到达后自动传送
            pendingTeleport_ = tp.target
            walkToPosition(tp.posX, tp.posY)
        end,
        children = {
            -- 传送圈帧动画
            tpImagePanel,
            -- 目的地名称
            UI.Panel {
                backgroundColor = {20, 15, 8, 180},
                borderRadius = 8,
                paddingHorizontal = 8,
                paddingVertical = 2,
                children = {
                    UI.Label {
                        text = tp.name,
                        fontSize = 11,
                        fontColor = {180, 240, 255, 230},
                        fontWeight = "bold",
                        textAlign = "center",
                        textShadow = { offsetX = 0, offsetY = 1, blur = 2, color = {0, 0, 0, 200} },
                    },
                },
            },
        },
    }
    return w
end

local function CreateMapArea()
    local mapData = currentMap_
    if not mapData then return UI.Panel { width = "100%", flex = 1 } end

    mapNameLabel_ = UI.Label {
        text = mapData.name,
        fontSize = S.FONT_SMALL,
        fontColor = C.TEXT_GOLD,
        textShadow = { offsetX = 1, offsetY = 1, blur = 2, color = {0, 0, 0, 200} },
        position = "absolute",
        top = 8, left = 12,
    }

    -- 批量预加载所有帧动画图片（防切帧闪烁）
    local preAnimSet = getPlayerAnimSet()
    if preAnimSet then
        for _, anim in pairs(preAnimSet) do
            if type(anim) == "table" and anim.count then
                preloadAnimFrames(anim)
            end
        end
    end
    for _, anims in pairs(MAP_CREATURE_IDLES) do preloadAnimFrames(anims) end
    for _, runSet in pairs(MAP_CREATURE_RUNS) do
        for _, anim in pairs(runSet) do preloadAnimFrames(anim) end
    end
    for _, npcAnim in pairs(NPC_IDLE_ANIMS) do
        preloadAnimFrames({ folder = npcAnim.folder, prefix = "", count = npcAnim.count, fps = npcAnim.fps })
    end
    -- 预加载世界BOSS帧动画
    for _, idleAnim in pairs(MAP_BOSS_IDLES) do preloadAnimFrames(idleAnim) end
    for _, runSet in pairs(MAP_BOSS_RUNS) do
        for _, anim in pairs(runSet) do preloadAnimFrames(anim) end
    end
    -- 预加载传送圈帧动画
    preloadAnimFrames(TELEPORT_CIRCLE_ANIM)

    -- 重置帧动画实例（必须在 NPC 创建之前清空，NPC 创建时会注册动画）
    mapFrameAnimInstances_ = {}

    -- NPC控件
    npcWidgets_ = {}
    local npcChildren = {}
    for _, npc in ipairs(mapData.npcs) do
        local w = CreateNPCWidget(npc)
        table.insert(npcWidgets_, w)
        table.insert(npcChildren, w)
    end

    -- 传送点控件
    teleportWidgets_ = {}
    local tpChildren = {}
    for _, tp in ipairs(mapData.teleports) do
        local w = CreateTeleportWidget(tp)
        table.insert(teleportWidgets_, w)
        table.insert(tpChildren, w)
    end

    -- 角色精灵（帧动画）
    local p = player_
    local animSet = getPlayerAnimSet()
    local initImg = ""
    if animSet and animSet.idle then
        initImg = getMapFramePath(animSet.idle, 1)
    else
        -- 无帧动画时用静态图兜底
        initImg = (p.gender == "female") and GameConfig.Assets.CHAR_FEMALE or GameConfig.Assets.CHAR_MALE
    end

    charImagePanel_ = UI.Panel {
        width = 72, height = 88,
        backgroundImage = initImg,
        backgroundSize = "contain",
    }
    -- 挂载动画集到面板上
    if animSet then
        charImagePanel_._animSet = animSet
    end

    -- 覆盖 Render 方法以支持水平翻转（面朝左时镜像）
    local originalRender = charImagePanel_.Render
    charImagePanel_.Render = function(self, nvg)
        if charFacingLeft_ then
            local l = self:GetAbsoluteLayout()
            local cx = l.x + l.w * 0.5
            local cy = l.y + l.h * 0.5
            nvgSave(nvg)
            -- 以角色中心为轴进行水平翻转
            nvgTranslate(nvg, cx, cy)
            nvgScale(nvg, -1, 1)
            nvgTranslate(nvg, -cx, -cy)
            originalRender(self, nvg)
            nvgRestore(nvg)
        else
            originalRender(self, nvg)
        end
    end

    charSprite_ = UI.Panel {
        position = "absolute",
        left = tostring(math.floor((p.location.posX or 0.5) * 100)) .. "%",
        top = tostring(math.floor((p.location.posY or 0.7) * 100)) .. "%",
        width = 84, height = 104,
        marginLeft = -42,
        marginTop = -92,
        alignItems = "center",
        pointerEvents = "none",
        children = {
            -- 玩家名字标签（精致胶囊标签）
            UI.Panel {
                backgroundColor = {30, 75, 30, 210},
                paddingHorizontal = 10,
                paddingVertical = 3,
                borderRadius = 10,
                borderWidth = 1.5,
                borderColor = {80, 200, 80, 180},
                boxShadow = {
                    { x = 0, y = 1, blur = 4, spread = 0, color = {0, 0, 0, 80} },
                    { x = 0, y = 0, blur = 6, spread = 1, color = {80, 200, 80, 40} },
                },
                children = {
                    UI.Label {
                        text = p.name or "我",
                        fontSize = 11,
                        fontColor = {200, 255, 200, 255},
                        fontWeight = "bold",
                        textAlign = "center",
                        textShadow = { offsetX = 0, offsetY = 1, blur = 2, color = {0, 0, 0, 150} },
                    },
                },
            },
            -- 角色帧动画面板
            charImagePanel_,
        },
    }

    -- 初始化移动状态
    isMoving_ = false
    moveTargetX_ = nil
    moveTargetY_ = nil
    -- mapFrameAnimInstances_ 已在上方 NPC 创建之前重置
    -- 启动idle帧动画
    if animSet then
        setMapCharIdle()
    end

    -- 地图名显示条
    local mapLevelText = "Lv." .. mapData.level[1] .. "-" .. mapData.level[2]

    -- 构建地图子元素列表（避免 table.unpack 不在末尾的陷阱）
    local mapChildren = {
        -- 地图名+等级（精致标签）
        UI.Panel {
            position = "absolute",
            top = 8, left = 8,
            flexDirection = "row",
            gap = 0,
            alignItems = "center",
            backgroundColor = {15, 10, 5, 160},
            borderRadius = 12,
            borderWidth = 1,
            borderColor = {160, 120, 50, 80},
            overflow = "hidden",
            pointerEvents = "none",
            boxShadow = {
                { x = 0, y = 2, blur = 6, spread = 0, color = {0, 0, 0, 80} },
            },
            children = {
                -- 地图名部分
                UI.Panel {
                    paddingHorizontal = 10,
                    paddingVertical = 4,
                    children = { mapNameLabel_ },
                },
                -- 等级部分（分隔色块）
                UI.Panel {
                    backgroundColor = {100, 70, 25, 150},
                    paddingHorizontal = 8,
                    paddingVertical = 4,
                    borderLeftWidth = 1,
                    borderLeftColor = {160, 120, 50, 60},
                    children = {
                        UI.Label {
                            text = mapLevelText,
                            fontSize = 10,
                            fontColor = {200, 170, 110, 255},
                            fontWeight = "bold",
                        },
                    },
                },
            },
        },
    }
    -- 添加所有 NPC
    for _, w in ipairs(npcChildren) do
        table.insert(mapChildren, w)
    end
    -- 添加所有传送点
    for _, w in ipairs(tpChildren) do
        table.insert(mapChildren, w)
    end
    -- 添加角色精灵
    table.insert(mapChildren, charSprite_)

    -- 添加宠物跟随精灵（灵狼）
    petSprite_ = nil
    petImagePanel_ = nil
    local petWidget = createPetFollowSprite(
        player_.location.posX or 0.5,
        player_.location.posY or 0.7
    )
    if petWidget then
        table.insert(mapChildren, petWidget)
    end

    -- 添加地图怪物漫步精灵（每种 5-7 只）
    mapMobSprites_ = {}
    if mapData.monsters then
        for _, mob in ipairs(mapData.monsters) do
            local creatureKey = MOB_SPRITE_MAP[mob.id]
            if creatureKey then
                local mobCount = math.random(5, 7)
                for i = 1, mobCount do
                    local mobWidget = createMobWanderSprite(mob, creatureKey)
                    if mobWidget then
                        table.insert(mapMobSprites_, mobWidget)
                        table.insert(mapChildren, mobWidget.sprite)
                    end
                end
            end
        end
    end

    -- 添加世界BOSS漫步精灵（当前地图有BOSS才生成）
    mapBossSprites_ = {}
    local bossList = MAP_BOSS_LIST[mapData.id]
    if bossList then
        for _, bossInfo in ipairs(bossList) do
            local bossWidget = createBossWanderSprite(bossInfo)
            if bossWidget then
                table.insert(mapBossSprites_, bossWidget)
                table.insert(mapChildren, bossWidget.sprite)
            end
        end
    end

    -- 添加地星精灵（当前地图有地星才生成）
    mapDiXingSprites_ = {}
    DiXingSystem.CheckAndSpawnDiXing()
    local diXingOnMap = DiXingSystem.GetDiXingOnMap(mapData.id)
    for _, dxInfo in ipairs(diXingOnMap) do
        local dxWidget = createDiXingSprite(dxInfo)
        if dxWidget then
            table.insert(mapDiXingSprites_, dxWidget)
            table.insert(mapChildren, dxWidget)
        end
    end

    -- 添加刷道NPC怪物（如果玩家在该地图有刷道任务且怪物已生成）
    local daoQuest = DaoxingSystem.GetDaoQuestInfo()
    if daoQuest and daoQuest.monsterAlive and mapData.id == daoQuest.mapId then
        local daoMonsterPos = { posX = daoQuest.posX or 0.5, posY = daoQuest.posY or 0.5 }
        local daoMonsterWidget = UI.Panel {
            position = "absolute",
            left = tostring(math.floor(daoMonsterPos.posX * 100)) .. "%",
            top = tostring(math.floor(daoMonsterPos.posY * 100)) .. "%",
            width = 80, height = 106,
            marginLeft = -40, marginTop = -90,
            alignItems = "center", gap = 3,
            onClick = function()
                -- 自动寻路到怪物坐标
                local px = player_ and player_.location.posX or 0.5
                local py = player_ and player_.location.posY or 0.7
                local dist = math.sqrt((px - daoMonsterPos.posX)^2 + (py - daoMonsterPos.posY)^2)
                if dist > 0.06 then
                    walkToPosition(daoMonsterPos.posX, daoMonsterPos.posY)
                    UI.Toast.Show("正在前往刷道妖兵位置...", { variant = "info", duration = 1.5 })
                    -- 到达后自动弹对话框由CheckNPCProximity检测
                else
                    MainScene.ShowDaoMonsterDialog()
                end
            end,
            children = {
                -- NPC名字底板
                UI.Panel {
                    backgroundColor = {100, 30, 15, 230},
                    paddingHorizontal = 10, paddingVertical = 3,
                    borderRadius = 10, borderWidth = 1.5,
                    borderColor = {255, 180, 50, 255},
                    boxShadow = {
                        { x = 0, y = 0, blur = 12, spread = 2, color = {255, 100, 0, 100} },
                    },
                    children = {
                        UI.Label {
                            text = "刷道妖兵",
                            fontSize = S.FONT_SMALL,
                            fontColor = {255, 220, 150, 255},
                            fontWeight = "bold",
                            textAlign = "center",
                            textShadow = { offsetX = 0, offsetY = 1, blur = 3, color = {0, 0, 0, 220} },
                        },
                    },
                },
                -- 妖兵图标（红底"妖"字，类似NPC样式）
                UI.Panel {
                    width = 58, height = 70,
                    backgroundColor = {160, 35, 25, 240},
                    borderRadius = 8,
                    borderWidth = 2,
                    borderColor = {255, 200, 50, 200},
                    justifyContent = "center",
                    alignItems = "center",
                    overflow = "hidden",
                    boxShadow = {
                        { x = 0, y = 0, blur = 14, spread = 4, color = {255, 80, 0, 120} },
                        { x = 0, y = 3, blur = 6, spread = 0, color = {0, 0, 0, 100} },
                    },
                    children = {
                        UI.Label {
                            text = "妖",
                            fontSize = 32,
                            fontColor = {255, 230, 150, 255},
                            fontWeight = "bold",
                        },
                    },
                },
            },
        }
        table.insert(mapChildren, daoMonsterWidget)
    end

    -- 点击地图的回调函数（瓦片模式和背景图模式共用）
    local function onMapClick(self, event)
        if not event then return end
        local layout = self:GetAbsoluteLayoutForHitTest()
        if not layout or layout.w <= 0 or layout.h <= 0 then return end
        local pctX = (event.x - layout.x) / layout.w
        local pctY = (event.y - layout.y) / layout.h
        pctX = math.max(0.05, math.min(0.95, pctX))
        pctY = math.max(0.15, math.min(0.90, pctY))
        if autoPatrol_ then
            autoPatrol_ = false
            if autoPatrolBtn_ then
                autoPatrolBtn_:SetStyle({ backgroundColor = {60, 130, 60, 250} })
                autoPatrolBtn_._label:SetStyle({ text = "寻路" })
            end
        end
        pendingTeleport_ = nil
        if player_ then
            local curX = player_.location.posX or 0.5
            if pctX < curX - 0.005 then
                charFacingLeft_ = true
            elseif pctX > curX + 0.005 then
                charFacingLeft_ = false
            end
        end
        moveTargetX_ = pctX
        moveTargetY_ = pctY
        isMoving_ = true
    end

    -- 使用整幅场景背景图（问道风格）
    mapBgPanel_ = UI.Panel {
        width = "100%", flex = 1,
        backgroundImage = mapData.bg,
        backgroundFit = "cover",
        onClick = onMapClick,
        children = mapChildren,
    }

    return mapBgPanel_
end

-- ============================================================================
-- 底部导航栏
-- ============================================================================
local function CreateNavButton(text, iconPath, callback)
    return UI.Panel {
        flex = 1,
        height = S.NAV_HEIGHT + 2,
        justifyContent = "center",
        alignItems = "center",
        gap = 4,
        borderRadius = 6,
        onClick = function(self, event)
            AudioManager.PlaySFX(AudioManager.SFX.BUTTON_CLICK)
            if callback then callback(self, event) end
        end,
        children = {
            UI.Panel {
                width = 32, height = 32,
                borderRadius = 8,
                backgroundColor = {80, 58, 32, 200},
                borderWidth = 1,
                borderColor = {120, 90, 50, 100},
                justifyContent = "center",
                alignItems = "center",
                boxShadow = {
                    { x = 0, y = 1, blur = 3, spread = 0, color = {0, 0, 0, 60} },
                },
                children = {
                    AssetHelper.CreateIcon(iconPath, 22, {
                        borderRadius = 0,
                        backgroundColor = {0, 0, 0, 0},
                    }),
                },
            },
            UI.Label {
                text = text,
                fontSize = 11,
                fontColor = {180, 160, 130, 255},
                fontWeight = "bold",
                textShadow = { offsetX = 0, offsetY = 1, blur = 2, color = {0, 0, 0, 120} },
            },
        },
    }
end

local function CreateNavBar()
    return UI.Panel {
        width = "100%",
        height = S.NAV_HEIGHT + 8,
        flexDirection = "row",
        backgroundColor = {38, 26, 14, 200},
        borderTopWidth = 2,
        borderTopColor = {150, 110, 35, 180},
        paddingBottom = 3,
        paddingTop = 2,
        paddingHorizontal = 2,
        boxShadow = {
            { x = 0, y = -3, blur = 10, spread = 0, color = {0, 0, 0, 100} },
            { x = 0, y = -1, blur = 0, spread = 0, color = {200, 155, 60, 25} },
        },
        children = {
            CreateNavButton("\u{89d2}\u{8272}", AssetHelper.NavIcons.char, function()
                GameState.ChangeState("CHAR_INFO")
            end),
            CreateNavButton("\u{80cc}\u{5305}", AssetHelper.NavIcons.bag, function()
                GameState.ChangeState("BAG")
            end),
            CreateNavButton("\u{6280}\u{80fd}", AssetHelper.NavIcons.skill, function()
                GameState.ChangeState("SKILL")
            end),
            CreateNavButton("\u{5ba0}\u{7269}", AssetHelper.NavIcons.pet, function()
                GameState.ChangeState("PET")
            end),
            CreateNavButton("\u{4efb}\u{52a1}", AssetHelper.NavIcons.book, function()
                GameState.ChangeState("QUEST")
            end),
            CreateNavButton("\u{5546}\u{57ce}", AssetHelper.NavIcons.shop, function()
                GameState.ChangeState("SHOP")
            end),
            CreateNavButton("\u{793e}\u{4ea4}", AssetHelper.NavIcons.friend, function()
                GameState.ChangeState("SOCIAL")
            end),
            CreateNavButton("\u{7ade}\u{6280}", AssetHelper.NavIcons.battle, function()
                GameState.ChangeState("ARENA")
            end),
            CreateNavButton("\u{6307}\u{5357}", "Textures/Icons/nav_book.png", function()
                GameState.ChangeState("GUIDE")
            end),
            CreateNavButton("\u{5730}\u{56fe}", "Textures/Icons/nav_book.png", function()
                local IsoMapEditor = require "IsoMapEditor"
                IsoMapEditor.Enter()
            end),
        },
    }
end

-- ============================================================================
-- NPC 对话系统
-- ============================================================================

--- 获取NPC的动态对话（根据当前任务状态）
local function GetDynamicDialogues(npc)
    -- 非quest类型NPC直接返回固定对话
    if npc.type ~= "quest" or not npc.quests then
        return npc.dialogues or {}
    end

    local QuestManager = require "Systems.QuestManager"
    local activeQuests = QuestManager.GetActiveQuests()
    local p = PlayerData.GetPlayer()
    if not p then return npc.dialogues or {} end

    -- 查找该NPC关联的当前活跃任务
    for _, aq in ipairs(activeQuests) do
        for _, qId in ipairs(npc.quests or {}) do
            if aq.id == qId then
                -- 有关联的活跃任务 → 返回任务相关对话
                if aq.status == 3 then -- COMPLETED
                    return {
                        "做得好，" .. (p.name or "少侠") .. "！",
                        aq.name .. " — 你已经完成了所有目标。",
                        "来，让我看看你的成果。",
                    }
                else
                    return {
                        (p.name or "少侠") .. "，你现在的任务是：",
                        aq.name .. " — " .. (aq.desc or ""),
                        "还没完成就别急着回来，加油！",
                    }
                end
            end
        end
    end

    -- 根据玩家等级返回不同对话
    if npc.id == "npc_elder" then
        if p.level >= 8 then
            return {
                "你已经长大了，该去天府城见见世面了。",
                "通过村外的传送阵可以到达主城。",
                "去吧，为师期待你的好消息。",
            }
        else
            return npc.dialogues or {}
        end
    elseif npc.id == "npc_master" then
        if p.level >= 100 then
            return {
                "你的修为已经超越了大多数人。",
                "但修仙之路永无止境，继续精进吧。",
                "有空去挑战一下世界BOSS，检验你的实力。",
            }
        elseif p.level >= 50 then
            return {
                "你的实力日渐精进，为师甚感欣慰。",
                "前方的路更加艰难，但我相信你能克服。",
                "记得常来，为师还有许多本领要传授给你。",
            }
        else
            return npc.dialogues or {}
        end
    end

    return npc.dialogues or {}
end

function MainScene.ShowNPCDialog(npc)
    dialogList_ = GetDynamicDialogues(npc)
    dialogIndex_ = 1

    if #dialogList_ == 0 then return end

    AudioManager.PlaySFX(AudioManager.SFX.DIALOG_OPEN)

    if dialogModal_ then
        dialogModal_:Close()
    end

    local PARCHMENT = {225, 210, 180, 255}
    local FRAME_BROWN = {140, 100, 50, 255}
    local FRAME_DARK = {100, 65, 30, 255}
    local FRAME_LIGHT = {185, 150, 95, 255}
    local TITLE_BAR_BG = {145, 105, 50, 255}
    local TEXT_DARK = {45, 30, 18, 255}
    local DIVIDER_CLR = {160, 125, 70, 150}
    local TRAVEL_BG = {185, 95, 25, 255}

    dialogTravelTarget_ = GetDialogTravelTarget(npc)

    local function AdvanceDialog()
        if not dialogModal_ then return end
        dialogIndex_ = dialogIndex_ + 1
        if dialogIndex_ > #dialogList_ then
            dialogModal_:Close()
        else
            dialogLabel_:SetText(FormatNPCDialogueText(dialogList_[dialogIndex_]))
            if dialogContinueLabel_ then
                dialogContinueLabel_:SetText((dialogIndex_ < #dialogList_) and "点击屏幕任意位置继续" or "点击屏幕任意位置关闭")
            end
        end
    end

    local function OnTravelClick()
        if not dialogTravelTarget_ then return end
        local target = dialogTravelTarget_
        if dialogModal_ then dialogModal_:Close() end
        dialogModal_ = nil
        if target.npcId then
            if not GoToNPCOrTargetMap(target.npcId) then
                UI.Toast.Show("暂时找不到任务目标", { variant = "warning" })
            end
        elseif target.battle then
            goToBattleMap()
        end
    end

    dialogNameLabel_ = UI.Label {
        text = npc.name,
        fontSize = S.FONT_SUBTITLE,
        fontColor = PARCHMENT,
        fontWeight = "bold",
        textShadow = { offsetX = 1, offsetY = 1, blur = 2, color = {0, 0, 0, 80} },
    }
    dialogLabel_ = UI.Label {
        text = FormatNPCDialogueText(dialogList_[1]),
        fontSize = S.FONT_BODY,
        fontColor = TEXT_DARK,
        whiteSpace = "normal",
        wordBreak = "break-word",
        lineHeight = 1.6,
        width = "100%",
    }

    local buttonRowChildren = {}
    if dialogTravelTarget_ then
        table.insert(buttonRowChildren, UI.Panel {
            width = 118, height = 40,
            borderRadius = 20,
            backgroundColor = TRAVEL_BG,
            borderWidth = 1.5,
            borderColor = {255, 220, 110, 220},
            justifyContent = "center",
            alignItems = "center",
            boxShadow = { { x = 0, y = 0, blur = 10, spread = 2, color = {255, 170, 50, 110} } },
            onClick = OnTravelClick,
            children = {
                UI.Label { text = dialogTravelTarget_.label or "前往", fontSize = S.FONT_BODY, fontColor = {255, 245, 210, 255}, fontWeight = "bold" },
            },
        })
    end
    dialogContinueLabel_ = UI.Label {
        text = (dialogIndex_ < #dialogList_) and "点击屏幕任意位置继续" or "点击屏幕任意位置关闭",
        fontSize = S.FONT_SMALL,
        fontColor = {95, 62, 26, 210},
        textAlign = "center",
    }
    table.insert(buttonRowChildren, dialogContinueLabel_)

    dialogModal_ = UI.Modal {
        title = "",
        size = "full",
        showCloseButton = false,
        closeOnOverlay = false,
        closeOnEscape = true,
        onClose = function()
            dialogModal_ = nil
            dialogLabel_ = nil
            dialogNameLabel_ = nil
            dialogContinueLabel_ = nil
            dialogTravelTarget_ = nil
        end,
    }

    -- 全屏透明点击层：点击任意位置推进对白；对话框本体仍贴底弹出。
    dialogModal_:AddContent(UI.Panel {
        width = "100%",
        height = "100%",
        justifyContent = "flex-end",
        backgroundColor = {0, 0, 0, 70},
        paddingLeft = 10,
        paddingRight = 10,
        paddingBottom = 12,
        onClick = AdvanceDialog,
        children = {
            UI.Panel {
                width = "100%",
                backgroundColor = PARCHMENT,
                borderRadius = 14,
                borderWidth = 2.5,
                borderColor = FRAME_BROWN,
                overflow = "hidden",
                boxShadow = {
                    { x = 0, y = -4, blur = 18, spread = 3, color = {0, 0, 0, 120} },
                },
                children = {
                    UI.Panel {
                        width = "100%",
                        height = 44,
                        backgroundColor = TITLE_BAR_BG,
                        justifyContent = "center",
                        alignItems = "center",
                        borderBottomWidth = 2,
                        borderBottomColor = FRAME_DARK,
                        children = {
                            dialogNameLabel_,
                            UI.Panel {
                                position = "absolute",
                                right = 8, top = 6,
                                width = 30, height = 30,
                                borderRadius = 15,
                                backgroundColor = {120, 85, 50, 220},
                                borderWidth = 1,
                                borderColor = FRAME_LIGHT,
                                justifyContent = "center",
                                alignItems = "center",
                                onClick = function()
                                    if dialogModal_ then dialogModal_:Close() end
                                end,
                                children = { UI.Label { text = "X", fontSize = 14, fontColor = PARCHMENT, fontWeight = "bold" } },
                            },
                        },
                    },
                    UI.Panel {
                        width = "100%",
                        padding = 16,
                        gap = 12,
                        children = {
                            UI.Panel {
                                width = "100%",
                                padding = 14,
                                backgroundColor = {238, 228, 208, 245},
                                borderRadius = 8,
                                borderWidth = 1,
                                borderColor = DIVIDER_CLR,
                                children = { dialogLabel_ },
                            },
                            UI.Panel {
                                width = "100%",
                                flexDirection = "row",
                                justifyContent = "center",
                                alignItems = "center",
                                gap = 12,
                                children = buttonRowChildren,
                            },
                        },
                    },
                },
            },
        },
    })

    dialogModal_:Open()
end

-- ============================================================================
-- 任务NPC交互
-- ============================================================================

--- 显示任务对话弹窗（接任务前展示剧情 + 接受/拒绝按钮）
function MainScene.ShowQuestDialog(npc, questDef, questType, mode)
    -- mode: "accept" 接任务 / "complete" 交任务
    AudioManager.PlaySFX(AudioManager.SFX.DIALOG_OPEN)
    if dialogModal_ and root_ then root_:RemoveChild(dialogModal_); dialogModal_ = nil end

    local isAccept = (mode == "accept")

    -- 卷轴风格配色（加深）
    local PARCHMENT      = {225, 210, 180, 255}
    local FRAME_BROWN     = {140, 100, 50, 255}
    local FRAME_DARK      = {100, 65, 30, 255}
    local FRAME_LIGHT     = {185, 150, 95, 255}
    local TITLE_BAR_BG    = {145, 105, 50, 255}
    local CARD_BG         = {215, 200, 170, 255}
    local CARD_BORDER     = {165, 135, 85, 255}
    local DIVIDER_COLOR   = {155, 125, 75, 100}
    local BTN_ACCEPT_BG   = {165, 95, 25, 255}
    local BTN_CANCEL_BG   = {195, 178, 145, 255}
    local BTN_COMPLETE_BG = {175, 125, 25, 255}
    local TEXT_BROWN      = {80, 52, 22, 255}
    local TEXT_DARK       = {50, 35, 18, 255}

    -- 格式化目标文本
    local function FormatObjective(obj)
        if obj.type == "talk_npc" then
            return "\xe4\xb8\x8e " .. obj.targetName .. " \xe5\xaf\xb9\xe8\xaf\x9d"
        elseif obj.type == "kill_monster" then
            return "\xe6\xb6\x88\xe7\x81\xad " .. obj.targetName .. " x" .. obj.count
        elseif obj.type == "collect_item" then
            return "\xe6\x94\xb6\xe9\x9b\x86 " .. obj.targetName .. " x" .. obj.count
        elseif obj.type == "reach_level" then
            return "\xe8\xbe\xbe\xe5\x88\xb0 Lv." .. obj.count
        else
            return obj.targetName .. " x" .. obj.count
        end
    end

    -- 目标卡片列表
    local objCards = {}
    for i, obj in ipairs(questDef.objectives or {}) do
        table.insert(objCards, UI.Panel {
            width = "100%",
            flexDirection = "row",
            alignItems = "center",
            backgroundColor = CARD_BG,
            borderRadius = 8,
            borderWidth = 1,
            borderColor = CARD_BORDER,
            padding = 10,
            gap = 10,
            children = {
                -- 目标图标（圆形图片）
                UI.Panel {
                    width = 36, height = 36,
                    borderRadius = 18,
                    backgroundColor = {210, 190, 150, 255},
                    borderWidth = 1.5,
                    borderColor = FRAME_BROWN,
                    justifyContent = "center",
                    alignItems = "center",
                    overflow = "hidden",
                    children = {
                        UI.Panel {
                            width = 32, height = 32,
                            backgroundImage = ObjTypeIconMS(obj.type),
                            backgroundFit = "contain",
                        },
                    },
                },
                -- 目标文本
                UI.Panel {
                    flex = 1,
                    children = {
                        UI.Label {
                            text = FormatObjective(obj),
                            fontSize = S.FONT_BODY,
                            fontColor = TEXT_DARK,
                            whiteSpace = "normal",
                        },
                    },
                },
            },
        })
    end

    -- 奖励卡片（图标+文字组合）
    local rewardWidgets = {}
    if questDef.rewards then
        if questDef.rewards.exp then
            table.insert(rewardWidgets, UI.Panel {
                flexDirection = "row", alignItems = "center", gap = 4, marginRight = 10,
                children = {
                    UI.Panel { width = 28, height = 28, backgroundImage = ICON_REWARD_EXP, backgroundFit = "contain" },
                    UI.Label { text = "x" .. questDef.rewards.exp, fontSize = S.FONT_BODY, fontColor = {70, 150, 55, 255}, fontWeight = "bold" },
                },
            })
        end
        if questDef.rewards.silver then
            table.insert(rewardWidgets, UI.Panel {
                flexDirection = "row", alignItems = "center", gap = 4, marginRight = 10,
                children = {
                    UI.Panel { width = 28, height = 28, backgroundImage = ICON_REWARD_SILVER, backgroundFit = "contain" },
                    UI.Label { text = "x" .. questDef.rewards.silver, fontSize = S.FONT_BODY, fontColor = {180, 155, 60, 255}, fontWeight = "bold" },
                },
            })
        end
        if questDef.rewards.copper then
            table.insert(rewardWidgets, UI.Panel {
                flexDirection = "row", alignItems = "center", gap = 4,
                children = {
                    UI.Panel { width = 28, height = 28, backgroundImage = ICON_REWARD_COPPER, backgroundFit = "contain" },
                    UI.Label { text = "x" .. questDef.rewards.copper, fontSize = S.FONT_BODY, fontColor = {165, 120, 60, 255}, fontWeight = "bold" },
                },
            })
        end
    end

    local rewardCard = nil
    if #rewardWidgets > 0 then
        rewardCard = UI.Panel {
            width = "100%",
            flexDirection = "row",
            alignItems = "center",
            backgroundColor = CARD_BG,
            borderRadius = 8,
            borderWidth = 1,
            borderColor = CARD_BORDER,
            padding = 10,
            gap = 6,
            children = rewardWidgets,
        }
    end

    -- 标题文字
    local titleText = isAccept
        and (questType == "main" and "\xe4\xb8\xbb\xe7\xba\xbf\xe4\xbb\xbb\xe5\x8a\xa1" or "\xe6\x94\xaf\xe7\xba\xbf\xe4\xbb\xbb\xe5\x8a\xa1")
        or "\xe4\xbb\xbb\xe5\x8a\xa1\xe6\x8f\x90\xe4\xba\xa4"

    -- 构建内容体
    local bodyChildren = {}

    -- NPC 信息行
    table.insert(bodyChildren, UI.Panel {
        width = "100%",
        flexDirection = "row",
        alignItems = "center",
        gap = 8,
        paddingBottom = 8,
        borderBottomWidth = 1,
        borderBottomColor = DIVIDER_COLOR,
        children = {
            -- 任务类型图标 + 标签
            UI.Panel {
                flexDirection = "row",
                alignItems = "center",
                backgroundColor = questType == "main" and {160, 60, 30, 230} or {60, 120, 50, 230},
                paddingHorizontal = 6, paddingVertical = 3,
                borderRadius = 4,
                gap = 4,
                children = {
                    UI.Panel {
                        width = 18, height = 18,
                        backgroundImage = QuestTypeIconMS(questType),
                        backgroundFit = "contain",
                    },
                    UI.Label {
                        text = questType == "main" and "主线" or "支线",
                        fontSize = 14,
                        fontColor = {255, 255, 255, 255},
                        fontWeight = "bold",
                    },
                },
            },
            UI.Label {
                text = npc.name,
                fontSize = S.FONT_BODY,
                fontColor = TEXT_BROWN,
                fontWeight = "bold",
            },
        },
    })

    -- 任务名称（大字）
    table.insert(bodyChildren, UI.Label {
        text = questDef.name,
        fontSize = S.FONT_TITLE,
        fontColor = TEXT_DARK,
        fontWeight = "bold",
        marginTop = 6,
        textShadow = { offsetX = 0, offsetY = 1, blur = 2, color = {255, 255, 255, 120} },
    })

    -- 剧情描述卡片
    table.insert(bodyChildren, UI.Panel {
        width = "100%",
        backgroundColor = {240, 232, 215, 200},
        borderRadius = 8,
        padding = 10,
        borderLeftWidth = 3,
        borderLeftColor = FRAME_BROWN,
        marginTop = 4,
        children = {
            UI.Label {
                text = questDef.desc,
                fontSize = S.FONT_SMALL,
                fontColor = TEXT_BROWN,
                whiteSpace = "normal",
                lineHeight = 1.5,
            },
        },
    })

    -- 装饰分隔线 ──◆──
    table.insert(bodyChildren, UI.Panel {
        width = "100%",
        flexDirection = "row",
        justifyContent = "center",
        alignItems = "center",
        marginVertical = 6,
        gap = 6,
        children = {
            UI.Panel { flex = 1, height = 1, backgroundColor = DIVIDER_COLOR },
            UI.Label { text = "\xe2\x97\x86", fontSize = 8, fontColor = FRAME_BROWN },
            UI.Panel { flex = 1, height = 1, backgroundColor = DIVIDER_COLOR },
        },
    })

    -- 任务目标区标题
    table.insert(bodyChildren, UI.Label {
        text = "\xe4\xbb\xbb\xe5\x8a\xa1\xe7\x9b\xae\xe6\xa0\x87",
        fontSize = S.FONT_SMALL,
        fontColor = FRAME_BROWN,
        fontWeight = "bold",
        marginBottom = 4,
    })

    -- 目标卡片们
    for _, card in ipairs(objCards) do
        table.insert(bodyChildren, card)
    end

    -- 奖励区
    if rewardCard then
        table.insert(bodyChildren, UI.Panel {
            width = "100%",
            flexDirection = "row",
            justifyContent = "center",
            alignItems = "center",
            marginVertical = 6,
            gap = 6,
            children = {
                UI.Panel { flex = 1, height = 1, backgroundColor = DIVIDER_COLOR },
                UI.Label { text = "\xe2\x97\x86", fontSize = 8, fontColor = FRAME_BROWN },
                UI.Panel { flex = 1, height = 1, backgroundColor = DIVIDER_COLOR },
            },
        })
        table.insert(bodyChildren, UI.Label {
            text = "\xe4\xbb\xbb\xe5\x8a\xa1\xe5\xa5\x96\xe5\x8a\xb1",
            fontSize = S.FONT_SMALL,
            fontColor = FRAME_BROWN,
            fontWeight = "bold",
            marginBottom = 4,
        })
        table.insert(bodyChildren, rewardCard)
    end

    -- 按钮区
    local acceptBtnText = isAccept and "\xe7\xab\x8b\xe5\x8d\xb3\xe6\x8e\xa5\xe5\x8f\x96" or "\xe6\x8f\x90\xe4\xba\xa4\xe4\xbb\xbb\xe5\x8a\xa1"
    local cancelBtnText = "\xe5\x8f\x96\xe6\xb6\x88"

    table.insert(bodyChildren, UI.Panel {
        width = "100%",
        flexDirection = "row",
        justifyContent = "center",
        gap = 16,
        marginTop = 12,
        children = {
            -- 主操作按钮（金色胶囊）
            UI.Button {
                text = acceptBtnText,
                fontSize = S.FONT_BODY,
                textColor = {255, 255, 255, 255},
                fontWeight = "bold",
                backgroundColor = isAccept and BTN_ACCEPT_BG or BTN_COMPLETE_BG,
                borderRadius = 22,
                borderWidth = 1.5,
                borderColor = {255, 230, 180, 180},
                width = 130, height = 42,
                boxShadow = {
                    { x = 0, y = 2, blur = 8, spread = 0, color = {0, 0, 0, 60} },
                    { x = 0, y = 0, blur = 6, spread = 1, color = {220, 180, 80, 60} },
                },
                textShadow = { offsetX = 0, offsetY = 1, blur = 2, color = {0, 0, 0, 100} },
                onClick = function()
                    if dialogModal_ and root_ then root_:RemoveChild(dialogModal_); dialogModal_ = nil end
                    if isAccept then
                        -- 先服务端记录，再客户端接取
                        ActionClient.Request("quest_accept", { questId = questDef.id, questType = questType }, function(ok, msg)
                            if ok then
                                local QuestManager = require "Systems.QuestManager"
                                local accepted, errMsg = QuestManager.AcceptQuest(questDef.id, questType)
                                if accepted then
                                    UI.Toast.Show("接受任务: " .. questDef.name, { variant = "success" })
                                else
                                    UI.Toast.Show("接受任务: " .. questDef.name, { variant = "success" })
                                    print("[MainScene] Client AcceptQuest warning: " .. (errMsg or "unknown"))
                                end
                            else
                                UI.Toast.Show(msg or "接取失败", { variant = "error" })
                            end
                            MainScene.RebuildUI()
                        end)
                    else
                        -- 先服务端标记完成，再客户端发放奖励
                        ActionClient.Request("quest_complete", { questId = questDef.id }, function(ok, msg)
                            if ok then
                                local QuestManager = require "Systems.QuestManager"
                                local completed, rewards = QuestManager.CompleteQuest(questDef.id)
                                if completed and rewards then
                                    local parts = { "任务完成!" }
                                    if rewards.exp then table.insert(parts, "经验+" .. rewards.exp) end
                                    if rewards.silver then table.insert(parts, "银两+" .. rewards.silver) end
                                    if rewards.copper then table.insert(parts, "铜钱+" .. rewards.copper) end
                                    UI.Toast.Show(table.concat(parts, " "), { variant = "success" })
                                else
                                    UI.Toast.Show("任务完成!", { variant = "success" })
                                end
                                MainScene.RebuildUI()
                                -- 交任务后自动检测同NPC是否有新任务，直接弹出接取对话
                                if npc and npc.quests then
                                    local available = QuestManager.GetAvailableQuestsByNPC(npc.id, npc.quests)
                                    if #available > 0 then
                                        local nextQuestId = available[1]
                                        local nextQuestDef = QuestManager.GetQuestData(nextQuestId)
                                        if nextQuestDef then
                                            local QuestData = require "Config.QuestData"
                                            local nextQuestType = QuestData.GetMainQuest(nextQuestId) and "main" or "side"
                                            pendingNextQuest_ = { npc = npc, questDef = nextQuestDef, questType = nextQuestType }
                                        end
                                    end
                                end
                            else
                                UI.Toast.Show(msg or "交任务失败", { variant = "error" })
                                MainScene.RebuildUI()
                            end
                        end)
                    end
                end,
            },
            -- 取消按钮（米色胶囊）
            UI.Button {
                text = cancelBtnText,
                fontSize = S.FONT_BODY,
                textColor = TEXT_BROWN,
                fontWeight = "bold",
                backgroundColor = BTN_CANCEL_BG,
                borderRadius = 22,
                borderWidth = 1.5,
                borderColor = CARD_BORDER,
                width = 100, height = 42,
                onClick = function()
                    if dialogModal_ and root_ then root_:RemoveChild(dialogModal_); dialogModal_ = nil end
                end,
            },
        },
    })

    -- 关闭弹窗函数
    local function closeDialog()
        if dialogModal_ and root_ then
            root_:RemoveChild(dialogModal_)
            dialogModal_ = nil
        end
    end

    -- 全屏遮罩（自定义，不用 Modal，避免多余边框）
    dialogModal_ = UI.Panel {
        position = "absolute",
        left = 0, top = 0,
        width = "100%", height = "100%",
        backgroundColor = {0, 0, 0, 160},
        justifyContent = "center",
        alignItems = "center",
        onClick = function(self)
            closeDialog()
        end,
        children = {
            -- 卷轴风格主面板（唯一的可见框）
            UI.Panel {
                width = "88%",
                maxHeight = "88%",
                backgroundColor = PARCHMENT,
                borderRadius = 14,
                borderWidth = 2.5,
                borderColor = FRAME_BROWN,
                overflow = "hidden",
                boxShadow = {
                    { x = 0, y = 4, blur = 16, spread = 2, color = {0, 0, 0, 80} },
                },
                onClick = function(self)
                    -- 阻止点击卡片时关闭
                end,
                children = {
                    -- 棕色标题栏
                    UI.Panel {
                        width = "100%",
                        height = 44,
                        backgroundColor = TITLE_BAR_BG,
                        flexDirection = "row",
                        justifyContent = "center",
                        alignItems = "center",
                        borderBottomWidth = 2,
                        borderBottomColor = FRAME_DARK,
                        children = {
                            UI.Label {
                                text = "\xe2\x94\x80\xe2\x94\x80 ",
                                fontSize = 15,
                                fontColor = FRAME_LIGHT,
                            },
                            UI.Label {
                                text = titleText,
                                fontSize = S.FONT_SUBTITLE,
                                fontColor = {255, 245, 220, 255},
                                fontWeight = "bold",
                                textShadow = { offsetX = 0, offsetY = 1, blur = 3, color = {0, 0, 0, 120} },
                            },
                            UI.Label {
                                text = " \xe2\x94\x80\xe2\x94\x80",
                                fontSize = 15,
                                fontColor = FRAME_LIGHT,
                            },
                        },
                    },
                    -- 内容区 + 内边框
                    UI.Panel {
                        width = "100%",
                        padding = 12,
                        children = {
                            UI.Panel {
                                width = "100%",
                                borderWidth = 1,
                                borderColor = FRAME_LIGHT,
                                borderRadius = 8,
                                padding = 12,
                                gap = 6,
                                children = bodyChildren,
                            },
                        },
                    },
                },
            },
        },
    }

    -- 添加到 root 显示
    if root_ then
        root_:AddChild(dialogModal_)
    end
end

-- ============================================================================
-- 刷道怪物对话
-- ============================================================================
--- 显示刷道怪物对话弹窗（击杀 / 忽略）
function MainScene.ShowDaoMonsterDialog()
    local dialogModal = UI.Modal {
        title = "",
        size = "sm",
        showCloseButton = false,
        closeOnOverlay = true,
        closeOnEscape = true,
    }

    dialogModal:AddContent(UI.Panel {
        width = "100%", padding = 16, gap = 12, alignItems = "center",
        children = {
            UI.Label {
                text = "刷道怪物",
                fontSize = S.FONT_SUBTITLE,
                fontColor = {200, 100, 100, 255},
                fontWeight = "bold",
                textAlign = "center",
            },
            UI.Label {
                text = "一只作恶多端的怪物出现在这里！\n击败它可以获得道行和经验。",
                fontSize = S.FONT_BODY,
                fontColor = {50, 35, 18, 255},
                textAlign = "center",
                whiteSpace = "normal",
            },
            UI.Panel {
                width = "100%", flexDirection = "row", gap = 10, justifyContent = "center",
                children = {
                    -- 进入战斗按钮
                    UI.Panel {
                        flex = 1, height = 42, justifyContent = "center", alignItems = "center",
                        backgroundColor = {180, 40, 30, 255}, borderRadius = 8,
                        borderWidth = 2, borderColor = {220, 80, 50, 255},
                        onClick = function()
                            dialogModal:Close()
                            -- 自动刷道消耗
                            if MainScene.IsAutoDaoActive and MainScene.IsAutoDaoActive() then
                                local consumed = DaoxingSystem.AutoDaoConsume()
                                if not consumed then
                                    MainScene.StopAutoDao()
                                    UI.Toast.Show("刷道令不足，自动刷道停止", { variant = "error", duration = 2 })
                                    return
                                end
                            end
                            local mapId = player_ and player_.location and player_.location.map or "starter_field"
                            GameState.ChangeState("BATTLE", mapId, "dao_monster")
                        end,
                        children = {
                            UI.Label { text = "进入战斗", fontSize = S.FONT_BUTTON, fontColor = {255,255,255,255}, fontWeight = "bold" },
                        },
                    },
                    -- 忽略按钮
                    UI.Panel {
                        flex = 1, height = 42, justifyContent = "center", alignItems = "center",
                        backgroundColor = {160, 140, 120, 255}, borderRadius = 8,
                        borderWidth = 1.5, borderColor = {130, 110, 90, 255},
                        onClick = function()
                            dialogModal:Close()
                        end,
                        children = {
                            UI.Label { text = "稍后再说", fontSize = S.FONT_BUTTON, fontColor = {255,255,255,255}, fontWeight = "bold" },
                        },
                    },
                },
            },
        },
    })

    dialogModal:Open()
end

--- 显示地星击杀对话框（点击地星精灵时弹出）
function MainScene.ShowDiXingDialog(dxInfo)
    if not dxInfo then return end
    local dialogModal = UI.Modal {
        title = "",
        size = "sm",
        showCloseButton = true,
        closeOnOverlay = true,
        closeOnEscape = true,
    }

    local isTG = dxInfo.isTianGang or false
    local titleColor = isTG and {200, 80, 200, 255} or {100, 40, 160, 255}
    local starType = isTG and "天罡星" or "地煞星"
    local rewardDesc = string.format("道行+%d 经验+%d 银元宝+%d\n概率掉落天星石/药品",
        20 + dxInfo.stars * 10,
        500 + dxInfo.level * 20,
        1000 + dxInfo.stars * 500)

    dialogModal:AddContent(UI.Panel {
        width = "100%", padding = 16, gap = 12, alignItems = "center",
        children = {
            -- 标题
            UI.Panel {
                flexDirection = "row", gap = 6, alignItems = "center",
                children = {
                    UI.Label {
                        text = "⭐",
                        fontSize = 20,
                    },
                    UI.Label {
                        text = dxInfo.name,
                        fontSize = 18,
                        fontColor = titleColor,
                        fontWeight = "bold",
                    },
                    UI.Label {
                        text = "（" .. dxInfo.stars .. "星" .. starType .. "）",
                        fontSize = 14,
                        fontColor = {120, 100, 80, 255},
                    },
                },
            },
            -- 信息
            UI.Label {
                text = string.format("等级 Lv.%d 位于当前地图\n%s", dxInfo.level, rewardDesc),
                fontSize = 13,
                fontColor = {50, 35, 18, 255},
                textAlign = "center",
                whiteSpace = "normal",
            },
            -- 按钮
            UI.Panel {
                width = "100%", flexDirection = "row", gap = 10, justifyContent = "center",
                children = {
                    UI.Panel {
                        flex = 1, height = 42,
                        justifyContent = "center", alignItems = "center",
                        backgroundColor = {120, 60, 180, 255}, borderRadius = 8,
                        borderWidth = 2, borderColor = {180, 120, 220, 255},
                        onClick = function()
                            dialogModal:Close()
                            -- 进入地星战斗
                            local mapId = player_ and player_.location and player_.location.map or "starter_field"
                            GameState.ChangeState("BATTLE", mapId, "dixing", dxInfo)
                        end,
                        children = {
                            UI.Label { text = "击杀", fontSize = 15, fontColor = {255,255,255,255}, fontWeight = "bold" },
                        },
                    },
                    UI.Panel {
                        flex = 1, height = 42,
                        justifyContent = "center", alignItems = "center",
                        backgroundColor = {160, 140, 120, 255}, borderRadius = 8,
                        borderWidth = 1.5, borderColor = {130, 110, 90, 255},
                        onClick = function() dialogModal:Close() end,
                        children = {
                            UI.Label { text = "暂避锋芒", fontSize = 13, fontColor = {255,255,255,255}, fontWeight = "bold" },
                        },
                    },
                },
            },
        },
    })

    dialogModal:Open()
end

function MainScene.ShowWorldBossDialog(bossInfo)
    if not bossInfo then return end
    local dialogModal = UI.Modal {
        title = "",
        size = "sm",
        showCloseButton = true,
        closeOnOverlay = true,
        closeOnEscape = true,
    }

    dialogModal:AddContent(UI.Panel {
        width = "100%", padding = 16, gap = 12, alignItems = "center",
        children = {
            UI.Panel {
                flexDirection = "row", gap = 6, alignItems = "center",
                children = {
                    UI.Label {
                        text = "👹",
                        fontSize = 24,
                    },
                    UI.Label {
                        text = bossInfo.name,
                        fontSize = 18,
                        fontColor = {200, 50, 30, 255},
                        fontWeight = "bold",
                    },
                    UI.Label {
                        text = "（Lv." .. (type(bossInfo.level) == "table" and (bossInfo.level[1] .. "~" .. bossInfo.level[2]) or tostring(bossInfo.level)) .. "）",
                        fontSize = 14,
                        fontColor = {120, 100, 80, 255},
                    },
                },
            },
            UI.Label {
                text = string.format("位于当前地图\n击败可获得大量经验和银元宝\n概率掉落稀有装备", bossInfo.level),
                fontSize = 13,
                fontColor = {50, 35, 18, 255},
                textAlign = "center",
                whiteSpace = "normal",
            },
            UI.Panel {
                width = "100%", flexDirection = "row", gap = 10, justifyContent = "center",
                children = {
                    UI.Panel {
                        flex = 1, height = 42,
                        justifyContent = "center", alignItems = "center",
                        backgroundColor = {200, 50, 30, 255}, borderRadius = 8,
                        borderWidth = 2, borderColor = {255, 100, 60, 255},
                        onClick = function()
                            dialogModal:Close()
                            local p = PlayerData.GetPlayer()
                            if not p then return end
                            local mapId = p.location and p.location.map or "starter_field"
                            ActionClient.Request("worldboss_battle", { bossId = bossInfo.id, mapId = mapId }, function(ok, msg)
                                if ok then
                                    GameState.ChangeState("BATTLE")
                                else
                                    MainScene.ShowToast(msg or "无法挑战", "error")
                                end
                            end)
                        end,
                        children = {
                            UI.Label { text = "击杀", fontSize = 15, fontColor = {255,255,255,255}, fontWeight = "bold" },
                        },
                    },
                    UI.Panel {
                        flex = 1, height = 42,
                        justifyContent = "center", alignItems = "center",
                        backgroundColor = {160, 140, 120, 255}, borderRadius = 8,
                        borderWidth = 1.5, borderColor = {130, 110, 90, 255},
                        onClick = function() dialogModal:Close() end,
                        children = {
                            UI.Label { text = "离开", fontSize = 13, fontColor = {255,255,255,255}, fontWeight = "bold" },
                        },
                    },
                },
            },
        },
    })

    dialogModal:Open()
end

function MainScene.HandleQuestNPC(npc)
    local QuestManager = require "Systems.QuestManager"
    local QuestData = require "Config.QuestData"
    local p = PlayerData.GetPlayer()
    if not p then return end

    local active = QuestManager.GetNPCQuestsInProgress(npc.id, npc.quests)

    -- 优先级1: 有已完成待交的任务 → 展示完成对话（不再触发 talk_npc）
    for _, questId in ipairs(active) do
        if QuestManager.IsQuestCompleted(questId) then
            local questDef = QuestManager.GetQuestData(questId)
            if questDef then
                local questType = QuestData.GetMainQuest(questId) and "main" or "side"
                MainScene.ShowQuestDialog(npc, questDef, questType, "complete")
                return
            end
        end
    end

    -- 优先级2: 有进行中但未完成的任务 → 先触发 talk_npc 进度，再显示对话
    if #active > 0 then
        local questId = active[1]
        local questDef = QuestManager.GetQuestData(questId)
        if questDef then
            -- 触发 talk_npc 进度（与NPC交谈 = 推进对话类任务）
            QuestManager.UpdateProgress("talk_npc", npc.id, 1)
            ActionClient.Request("quest_progress", { type = "talk_npc", targetId = npc.id, amount = 1 }, function() end)

            -- 触发后重新检查任务是否刚完成
            if QuestManager.IsQuestCompleted(questId) then
                -- talk_npc 进度刚好让任务完成了，直接展示交还对话
                local questType = QuestData.GetMainQuest(questId) and "main" or "side"
                MainScene.ShowQuestDialog(npc, questDef, questType, "complete")
                return
            end

            -- 仍未完成，显示任务进度对话
            local activeQuests = QuestManager.GetActiveQuests()
            local progressText = ""
            for _, aq in ipairs(activeQuests) do
                if aq.id == questId then
                    for _, obj in ipairs(aq.objectives or {}) do
                        if not obj.done then
                            progressText = obj.targetName .. " (" .. obj.current .. "/" .. obj.target .. ")"
                            break
                        end
                    end
                    break
                end
            end
            -- 用NPC对话显示进度
            local progressDialogues = {
                "你的任务还没完成呢。",
                "当前进度: " .. progressText,
                "加油，我等你的好消息!",
            }
            local tempNpc = {
                name = npc.name,
                dialogues = progressDialogues,
            }
            MainScene.ShowNPCDialog(tempNpc)
            return
        end
    end

    -- 优先级4: 有可接的新任务 → 展示任务描述 + 接受按钮
    local available = QuestManager.GetAvailableQuestsByNPC(npc.id, npc.quests or {})
    if #available > 0 then
        local questId = available[1]
        local questDef = QuestManager.GetQuestData(questId)
        if questDef then
            local questType = QuestData.GetMainQuest(questId) and "main" or "side"
            MainScene.ShowQuestDialog(npc, questDef, questType, "accept")
            return
        end
    end

    -- 优先级5: 无任务 → 通用对话
    MainScene.ShowNPCDialog(npc)
end

-- ============================================================================
-- 地图传送
-- ============================================================================
function MainScene.TeleportTo(targetMapId)
    local targetMap = MapConfig.GetMap(targetMapId)
    if not targetMap then
        UI.Toast.Show("\u{65e0}\u{6cd5}\u{524d}\u{5f80}\u{8be5}\u{5730}\u{56fe}", { variant = "error" })
        return
    end

    -- 等级检查
    if player_.level < targetMap.level[1] then
        UI.Toast.Show("\u{7b49}\u{7ea7}\u{4e0d}\u{8db3}\u{ff0c}\u{9700}\u{8981}Lv." .. targetMap.level[1], { variant = "warning" })
        return
    end

    -- 传送音效
    AudioManager.PlaySFX(AudioManager.SFX.TELEPORT)

    -- 请求服务器执行地图移动
    ActionClient.Request("map_move", { targetMap = targetMapId }, function(ok, msg)
        if ok then
            player_.location.map = targetMapId
            player_.location.posX = 0.5
            player_.location.posY = 0.7
            currentMap_ = targetMap
            MainScene.RebuildUI()

            -- 切换地图后更新BGM
            if currentMap_ then
                AudioManager.PlayBGMForMapType(currentMap_.type)
            end

            UI.Toast.Show("\u{5df2}\u{5230}\u{8fbe}: " .. targetMap.name, { variant = "success" })

            local QuestManager = require "Systems.QuestManager"
            QuestManager.UpdateProgress("explore_map", targetMapId, 1)
            ActionClient.Request("quest_progress", { type = "explore_map", targetId = targetMapId, amount = 1 }, function() end)

            -- 传送到战斗地图后自动开启寻路
            if pendingAutoPatrol_ then
                pendingAutoPatrol_ = false
                local hasMonsters = currentMap_ and currentMap_.monsters and #currentMap_.monsters > 0
                if hasMonsters then
                    startAutoPatrol()
                end
            end
        else
            UI.Toast.Show(msg or "\u{65e0}\u{6cd5}\u{524d}\u{5f80}", { variant = "error" })
        end
    end)

    -- 传送后自动走向NPC
    if pendingWalkToNPC_ then
        local npcId = pendingWalkToNPC_
        pendingWalkToNPC_ = nil
        local npc = MapConfig.GetNPC(targetMapId, npcId)
        if npc then
            walkToPosition(npc.posX, npc.posY)
        end
    end
end

-- ============================================================================
-- 任务追踪器（显示当前任务目标和进度）
-- ============================================================================
local questTrackerRef_ = nil
local questArrowRef_ = nil   -- 任务指引箭头（绝对定位在地图上）

--- 走向指定位置（用于任务指引点击）
walkToPosition = function(tx, ty)
    if not player_ or not charSprite_ then return end
    -- 停止自动寻路
    if autoPatrol_ then
        autoPatrol_ = false
        if autoPatrolBtn_ then
            autoPatrolBtn_:SetStyle({ backgroundColor = {60, 130, 60, 250} })
            autoPatrolBtn_._label:SetStyle({ text = "寻路" })
        end
    end
    local curX = player_.location.posX or 0.5
    if tx < curX - 0.005 then
        charFacingLeft_ = true
    elseif tx > curX + 0.005 then
        charFacingLeft_ = false
    end
    moveTargetX_ = tx
    moveTargetY_ = ty
    isMoving_ = true
end

--- 启动自动寻路（复用 toggleAutoPatrol 的逻辑，但强制开启）
startAutoPatrol = function()
    if not currentMap_ then return end
    autoPatrol_ = true
    encounterDist_ = 0
    encounterGrace_ = ENCOUNTER_GRACE_TIME  -- 开始巡逻后有保护期
    autoPatrolPause_ = 0
    pickAutoPatrolTarget()
    if autoPatrolBtn_ then
        autoPatrolBtn_:SetStyle({ backgroundColor = {190, 45, 25, 250} })
        autoPatrolBtn_._label:SetStyle({ text = "停止" })
    end
end

--- 前往战斗地图：当前地图有怪 → 自动寻路遇敌；无怪 → 走传送圈过图再寻路
--- @return boolean handled 是否已处理
goToBattleMap = function()
    local hasMonsters = currentMap_ and currentMap_.monsters and #currentMap_.monsters > 0
    if hasMonsters then
        -- 当前地图有怪物 → 启动自动寻路，走几圈随机遇敌进战斗
        if not autoPatrol_ then
            startAutoPatrol()
        end
        return true
    end
    -- 当前地图没有怪物 → 找到通往有怪物地图的传送圈
    if currentMap_ and currentMap_.teleports then
        for _, tp in ipairs(currentMap_.teleports) do
            local targetMap = MapConfig.GetMap(tp.target)
            if targetMap and targetMap.monsters and #targetMap.monsters > 0 then
                -- 等级检查
                if player_ and player_.level < targetMap.level[1] then
                    UI.Toast.Show("等级不足，需要Lv." .. targetMap.level[1], { variant = "warning" })
                    return true
                end
                -- 走向这个传送圈，到达后传送，传送后自动寻路
                pendingTeleport_ = tp.target
                pendingAutoPatrol_ = true
                walkToPosition(tp.posX, tp.posY)
                return true
            end
        end
    end
    -- 找不到合适的传送圈 → 回退：直接去野外
    pendingAutoPatrol_ = true
    MainScene.TeleportTo("starter_field")
    return true
end

--- 获取当前未完成目标的指引信息
--- @return string|nil hintText, string|nil arrowDir, number|nil targetPosX, number|nil targetPosY
local function GetQuestGuideInfo(obj)
    if not obj or obj.done then return nil end

    local objType = obj.type
    local objTarget = obj.objectiveTarget  -- 原始 target id

    if objType == "talk_npc" and objTarget then
        -- 先在当前地图找NPC
        if currentMap_ then
            local npc = MapConfig.GetNPC(currentMap_.id, objTarget)
            if npc then
                return "前往找 " .. obj.targetName, "npc", npc.posX, npc.posY
            end
        end
        -- NPC不在当前地图 → 跨图传送找NPC
        local npcMapId, npc = MapConfig.FindNPCMap(objTarget)
        if npcMapId and npc then
            local mapData = MapConfig.GetMap(npcMapId)
            local mapName = mapData and mapData.name or "其他地图"
            return "传送到" .. mapName .. "找" .. obj.targetName, "npc"
        end
        return "前往找 " .. obj.targetName, "battle"
    elseif objType == "upgrade_skill" then
        return "打开技能界面学习技能", "nav_skill"
    elseif objType == "equip_item" then
        return "打开背包装备道具", "nav_bag"
    elseif objType == "upgrade_meridian" then
        return "打开技能界面突破经脉", "nav_skill"
    elseif objType == "catch_pet" then
        return "去野外捕捉宠物", "battle"
    elseif objType == "craft_equip" then
        return "去锻造界面打造装备", "nav_forge"
    elseif objType == "join_guild" then
        return "打开社交界面加入帮派", "nav_social"
    elseif objType == "arena_battle" then
        return "打开竞技场进行挑战", "nav_arena"
    elseif objType == "reach_level" then
        return "继续战斗提升等级", "battle"
    elseif objType == "collect_item" then
        return "去野外收集物品", "battle"
    elseif objType == "kill_monster" then
        return "去野外消灭怪物", "battle"
    elseif objType == "win_battle" then
        return "去野外进行战斗", "battle"
    elseif objType == "explore_map" then
        return "去探索新地图", "battle"
    else
        return "点击自动寻路", "battle"
    end
end

--- 生成指引箭头文字（带方向符号）
local function GetArrowSymbol(arrowDir)
    if arrowDir == "battle" then
        return "v "   -- 向下指向战斗按钮
    elseif arrowDir == "transfer" then
        return "> "   -- 向右指向传送点
    elseif arrowDir == "nav_bag" or arrowDir == "nav_skill" or arrowDir == "nav_char"
        or arrowDir == "nav_forge" or arrowDir == "nav_social" or arrowDir == "nav_arena" then
        return "v "   -- 向下指向底部导航
    elseif arrowDir == "npc" then
        return "> "   -- 指向NPC
    else
        return "> "
    end
end

local function CreateQuestTracker()
    local QuestManager = require "Systems.QuestManager"
    local activeQuests = QuestManager.GetActiveQuests()
    local trackerChildren = {}

    -- 移除旧箭头
    questArrowRef_ = nil

    if #activeQuests > 0 then
        -- 只显示第一个活跃任务
        local q = activeQuests[1]
        local isMain = (q.type == "main")
        table.insert(trackerChildren, UI.Panel {
            flexDirection = "row",
            alignItems = "center",
            gap = 6,
            children = {
                -- 任务类型标记（精致小标签）
                UI.Panel {
                    width = 18, height = 18,
                    borderRadius = 4,
                    backgroundColor = isMain and {180, 120, 30, 255} or {80, 110, 160, 255},
                    justifyContent = "center", alignItems = "center",
                    borderWidth = 1,
                    borderColor = isMain and {220, 170, 60, 180} or {120, 160, 220, 180},
                    boxShadow = {
                        { x = 0, y = 0, blur = 4, spread = 0, color = isMain and {200, 150, 40, 80} or {80, 120, 180, 60} },
                    },
                    children = {
                        UI.Label {
                            text = isMain and "主" or "支",
                            fontSize = 10,
                            fontColor = {255, 248, 230, 255},
                            fontWeight = "bold",
                        },
                    },
                },
                UI.Label {
                    text = q.name,
                    fontSize = S.FONT_SMALL + 1,
                    fontColor = C.TEXT_GOLD,
                    fontWeight = "bold",
                    textShadow = { offsetX = 0, offsetY = 1, blur = 2, color = {0, 0, 0, 120} },
                },
            },
        })

        -- 找第一个未完成的目标（用于指引）
        local firstUndone = nil
        local firstUndoneObj = nil

        -- 显示目标进度
        for i, obj in ipairs(q.objectives or {}) do
            local done = obj.done
            -- 获取原始目标数据（包含target字段）
            local questDef = QuestManager.GetQuestData(q.id)
            if questDef and questDef.objectives and questDef.objectives[i] then
                obj.objectiveTarget = questDef.objectives[i].target
            end

            if not done and not firstUndone then
                firstUndone = i
                firstUndoneObj = obj
            end

            local marker = done and "v" or "o"
            local text = obj.targetName .. " (" .. obj.current .. "/" .. obj.target .. ")"
            -- 捕获目标信息用于点击
            local clickObjType = obj.type
            local clickObjTarget = obj.objectiveTarget
            local clickObjDone = done
            table.insert(trackerChildren, UI.Panel {
                flexDirection = "row",
                alignItems = "center",
                marginLeft = 2,
                marginTop = 3,
                borderRadius = 5,
                paddingVertical = 4,
                paddingHorizontal = 6,
                backgroundColor = done and {50, 80, 50, 40} or {255, 255, 255, 8},
                onClick = function()
                    -- 所有目标已完成 → 引导去NPC交任务
                    if q.status == 3 then -- COMPLETED
                        local questDef2 = QuestManager.GetQuestData(q.id)
                        if questDef2 and questDef2.npcId then
                            -- 先在当前地图找NPC
                            if currentMap_ then
                                local npc = MapConfig.GetNPC(currentMap_.id, questDef2.npcId)
                                if npc then
                                    walkToPosition(npc.posX, npc.posY)
                                    return
                                end
                            end
                            -- 当前地图没有 → 跨地图传送去NPC所在地图
                            local npcMapId, npc = MapConfig.FindNPCMap(questDef2.npcId)
                            if npcMapId then
                                pendingWalkToNPC_ = questDef2.npcId
                                MainScene.TeleportTo(npcMapId)
                                return
                            end
                        end
                    end
                    -- talk_npc → 走向NPC（支持跨地图）
                    if clickObjType == "talk_npc" and clickObjTarget then
                        -- 先在当前地图找
                        if currentMap_ then
                            local npc = MapConfig.GetNPC(currentMap_.id, clickObjTarget)
                            if npc then
                                walkToPosition(npc.posX, npc.posY)
                                return
                            end
                        end
                        -- 跨地图传送
                        local npcMapId, npc = MapConfig.FindNPCMap(clickObjTarget)
                        if npcMapId then
                            pendingWalkToNPC_ = clickObjTarget
                            MainScene.TeleportTo(npcMapId)
                            return
                        end
                    end
                    -- 根据目标类型路由到对应界面
                    if clickObjType == "upgrade_skill" or clickObjType == "upgrade_meridian" then
                        GameState.ChangeState("SKILL")
                    elseif clickObjType == "equip_item" then
                        GameState.ChangeState("BAG")
                    elseif clickObjType == "craft_equip" then
                        GameState.ChangeState("FORGE")
                    elseif clickObjType == "join_guild" then
                        GameState.ChangeState("SOCIAL")
                    elseif clickObjType == "arena_battle" then
                        GameState.ChangeState("ARENA")
                    else
                        goToBattleMap()
                    end
                end,
                gap = 5,
                children = {
                    -- 勾选/未勾选图标
                    UI.Panel {
                        width = 14, height = 14,
                        borderRadius = done and 7 or 3,
                        backgroundColor = done and {60, 180, 60, 200} or {80, 60, 40, 180},
                        borderWidth = 1.5,
                        borderColor = done and {100, 220, 100, 200} or {140, 110, 70, 150},
                        justifyContent = "center", alignItems = "center",
                        children = {
                            UI.Label {
                                text = done and "v" or "",
                                fontSize = 9,
                                fontColor = {255, 255, 255, 255},
                                fontWeight = "bold",
                            },
                        },
                    },
                    UI.Label {
                        text = text,
                        fontSize = 13,
                        fontColor = done and {130, 210, 130, 255} or {220, 210, 190, 255},
                        textShadow = { offsetX = 0, offsetY = 1, blur = 1, color = {0, 0, 0, 100} },
                    },
                },
            })
        end

        -- 指引箭头提示行
        -- 如果任务已全部完成（COMPLETED），指引去NPC交任务
        local guideObj = firstUndoneObj
        local guideOverride = false
        if not guideObj and q.status == 3 then
            -- 所有目标已完成，指引去交任务NPC
            local questDef = QuestManager.GetQuestData(q.id)
            if questDef and questDef.npcId and currentMap_ then
                local npc = MapConfig.GetNPC(currentMap_.id, questDef.npcId)
                if npc then
                    guideObj = { type = "talk_npc", objectiveTarget = questDef.npcId, targetName = npc.name, done = false }
                    guideOverride = true
                end
            end
        end
        if guideObj then
            local hintText, arrowDir, npcX, npcY
            if guideOverride then
                -- 直接指向交任务NPC
                local questDef = QuestManager.GetQuestData(q.id)
                local npc = questDef and questDef.npcId and currentMap_ and MapConfig.GetNPC(currentMap_.id, questDef.npcId)
                if npc then
                    hintText = "回去找 " .. npc.name .. " 交任务"
                    arrowDir = "npc"
                    npcX = npc.posX
                    npcY = npc.posY
                else
                    hintText = "找NPC交还任务"
                    arrowDir = "quest"
                end
            else
                hintText, arrowDir, npcX, npcY = GetQuestGuideInfo(guideObj)
            end
            if hintText then
                local arrow = GetArrowSymbol(arrowDir)
                -- 捕获当前指引信息用于点击
                local clickArrowDir = arrowDir
                local clickNpcX = npcX
                local clickNpcY = npcY
                table.insert(trackerChildren, UI.Panel {
                    flexDirection = "row",
                    alignItems = "center",
                    marginTop = 4,
                    marginLeft = 6,
                    gap = 2,
                    backgroundColor = {255, 200, 60, 30},
                    borderRadius = 4,
                    paddingVertical = 3,
                    paddingHorizontal = 4,
                    onClick = function()
                        if clickArrowDir == "npc" and clickNpcX and clickNpcY then
                            -- NPC在当前地图 → 直接走过去
                            walkToPosition(clickNpcX, clickNpcY)
                        elseif clickArrowDir == "npc" then
                            -- NPC不在当前地图 → 尝试跨图传送
                            if guideObj and guideObj.objectiveTarget then
                                local npcMapId, _ = MapConfig.FindNPCMap(guideObj.objectiveTarget)
                                if npcMapId then
                                    pendingWalkToNPC_ = guideObj.objectiveTarget
                                    MainScene.TeleportTo(npcMapId)
                                    return
                                end
                            end
                            goToBattleMap()
                        elseif clickArrowDir == "nav_skill" then
                            GameState.ChangeState("SKILL")
                        elseif clickArrowDir == "nav_bag" then
                            GameState.ChangeState("BAG")
                        elseif clickArrowDir == "nav_forge" then
                            GameState.ChangeState("FORGE")
                        elseif clickArrowDir == "nav_social" then
                            GameState.ChangeState("SOCIAL")
                        elseif clickArrowDir == "nav_arena" then
                            GameState.ChangeState("ARENA")
                        elseif clickArrowDir == "nav_char" then
                            GameState.ChangeState("CHAR_INFO")
                        else
                            goToBattleMap()
                        end
                    end,
                    gap = 4,
                    children = {
                        -- 闪烁方向箭头
                        UI.Panel {
                            width = 18, height = 18,
                            borderRadius = 9,
                            backgroundColor = {255, 200, 60, 40},
                            justifyContent = "center", alignItems = "center",
                            children = {
                                UI.Label {
                                    text = arrow,
                                    fontSize = 11,
                                    fontColor = {255, 210, 70, 255},
                                    fontWeight = "bold",
                                },
                            },
                        },
                        UI.Label {
                            text = hintText,
                            fontSize = 12,
                            fontColor = {255, 210, 80, 240},
                            textShadow = { offsetX = 0, offsetY = 1, blur = 2, color = {0, 0, 0, 120} },
                        },
                    },
                })

                -- 如果是NPC类型 → 在地图上绘制指向箭头
                if arrowDir == "npc" and npcX and npcY then
                    questArrowRef_ = UI.Panel {
                        position = "absolute",
                        left = tostring(math.floor(npcX * 100)) .. "%",
                        top = tostring(math.floor((npcY - 0.14) * 100)) .. "%",
                        marginLeft = -10,
                        width = 20, height = 24,
                        justifyContent = "center", alignItems = "center",
                        pointerEvents = "none",
                        transition = "all 0.5s easeInOut",
                        children = {
                            UI.Label {
                                text = "V",
                                fontSize = 18,
                                fontColor = {255, 200, 60, 255},
                                fontWeight = "bold",
                                textAlign = "center",
                            },
                        },
                    }
                end
            end
        end

        -- 点击任务追踪面板 → 触发人物指引（走向目标）
        questTrackerRef_ = UI.Panel {
            position = "absolute",
            top = S.STATUS_BAR_H + 98,
            right = 6,
            width = 210,
            backgroundColor = {18, 12, 6, 180},
            borderRadius = 10,
            borderWidth = 1.5,
            borderColor = {160, 120, 50, 80},
            paddingBottom = 10,
            gap = 0,
            boxShadow = {
                { x = 0, y = 3, blur = 12, spread = 1, color = {0, 0, 0, 120} },
                { x = 0, y = 0, blur = 1, spread = 0, color = {180, 140, 60, 30} },
            },
            onClick = function()
                -- 点击追踪面板 → 人物指引（自动寻路到任务目标）
                local qmgr = require "Systems.QuestManager"
                local aQuests = qmgr.GetActiveQuests()
                if #aQuests > 0 then
                    local aq = aQuests[1]
                    -- 任务已完成 → 走向NPC交任务
                    if aq.status == 3 then
                        local questDef = qmgr.GetQuestData(aq.id)
                        if questDef and questDef.npcId then
                            if currentMap_ then
                                local npc = MapConfig.GetNPC(currentMap_.id, questDef.npcId)
                                if npc then
                                    walkToPosition(npc.posX, npc.posY)
                                    return
                                end
                            end
                            local npcMapId, _ = MapConfig.FindNPCMap(questDef.npcId)
                            if npcMapId then
                                pendingWalkToNPC_ = questDef.npcId
                                MainScene.TeleportTo(npcMapId)
                                return
                            end
                        end
                    end
                    -- 找到第一个未完成目标并指引
                    if aq.objectives then
                        for _, obj in ipairs(aq.objectives) do
                            local done = (obj.current or 0) >= (obj.target or 1)
                            if not done then
                                if obj.type == "talk_npc" and obj.objectiveTarget then
                                    if currentMap_ then
                                        local npc = MapConfig.GetNPC(currentMap_.id, obj.objectiveTarget)
                                        if npc then
                                            walkToPosition(npc.posX, npc.posY)
                                            return
                                        end
                                    end
                                    local npcMapId, _ = MapConfig.FindNPCMap(obj.objectiveTarget)
                                    if npcMapId then
                                        pendingWalkToNPC_ = obj.objectiveTarget
                                        MainScene.TeleportTo(npcMapId)
                                        return
                                    end
                                else
                                    goToBattleMap()
                                    return
                                end
                            end
                        end
                    end
                    -- fallback：去战斗地图
                    goToBattleMap()
                end
            end,
            children = {
                -- 追踪器标题栏
                UI.Panel {
                    width = "100%",
                    backgroundColor = {70, 48, 22, 240},
                    borderTopLeftRadius = 10,
                    borderTopRightRadius = 10,
                    paddingHorizontal = 10,
                    paddingVertical = 6,
                    marginBottom = 6,
                    flexDirection = "row",
                    alignItems = "center",
                    gap = 5,
                    borderBottomWidth = 1,
                    borderBottomColor = {160, 120, 50, 60},
                    children = {
                        UI.Panel {
                            width = 6, height = 6, borderRadius = 3,
                            backgroundColor = {255, 200, 60, 220},
                            boxShadow = {
                                { x = 0, y = 0, blur = 4, spread = 1, color = {255, 200, 60, 120} },
                            },
                        },
                        UI.Label {
                            text = "任务追踪",
                            fontSize = 12,
                            fontColor = {210, 175, 100, 255},
                            fontWeight = "bold",
                            textShadow = { offsetX = 0, offsetY = 1, blur = 2, color = {0, 0, 0, 120} },
                        },
                    },
                },
                -- 任务内容
                UI.Panel {
                    width = "100%",
                    paddingHorizontal = 10,
                    gap = 3,
                    children = trackerChildren,
                },
            },
        }
    else
        questTrackerRef_ = UI.Panel { width = 0, height = 0 }
    end

    -- 把NPC指引箭头添加到地图面板上
    if questArrowRef_ and mapBgPanel_ then
        mapBgPanel_:AddChild(questArrowRef_)
    end

    return questTrackerRef_
end

-- ============================================================================
-- NPC任务标记（感叹号/问号）
-- ============================================================================
local function CreateNPCQuestMarker(npc)
    local markerState = GetNPCQuestMarkerState(npc)
    if not markerState then return nil end

    return UI.Label {
        text = markerState.text,
        fontSize = 24,
        fontColor = markerState.color,
        fontWeight = "bold",
        position = "absolute",
        left = tostring(math.floor(npc.posX * 100)) .. "%",
        top = tostring(math.floor((npc.posY - 0.08) * 100)) .. "%",
        marginLeft = -12,
        marginTop = -12,
        textShadow = { offsetX = 0, offsetY = 0, blur = 6, color = markerState.glow or {255, 255, 255, 200} },
        pointerEvents = "none",
    }
end

-- ============================================================================
-- 新手欢迎提示
-- ============================================================================
local function ShowFirstTimeGuide()
    local p = PlayerData.GetPlayer()
    if not p then return end
    -- 检查是否首次登录需要引导
    local firstLogin = not GuideManager.IsStepCompleted(p, "guide_start")
    if firstLogin then
        -- 显示引导弹窗
        UI.Modal {
            title = "",
            size = "sm",
            showCloseButton = false,
            closeOnOverlay = false,
            onOpen = function(modal)
                modal:AddContent(UI.Panel {
                    width = "100%", padding = 16, gap = 12, alignItems = "center",
                    children = {
                        UI.Label { text = "🧘", fontSize = 48, textAlign = "center" },
                        UI.Label { text = "欢迎来到修仙世界！", fontSize = 18, fontColor = {42,28,15,255}, fontWeight = "bold", textAlign = "center" },
                        UI.Label { text = "这是一份修仙指南，带你了解游戏中的各个系统。\n跟随指引一步步成为绝世强者！", fontSize = 13, fontColor = {88,58,32,255}, textAlign = "center", whiteSpace = "normal" },
                        UI.Panel { width = "100%", flexDirection = "row", gap = 10, justifyContent = "center",
                            children = {
                                UI.Panel { flex = 1, height = 40, justifyContent = "center", alignItems = "center",
                                    backgroundColor = {215,170,55,255}, borderRadius = 6,
                                    onClick = function()
                                        modal:Close()
                                        ActionClient.Request("guide_complete", { stepId = "guide_start" }, function(ok, msg)
                                            if ok then GameState.ChangeState("GUIDE") end
                                        end)
                                    end,
                                    children = { UI.Label { text = "开始引导", fontSize = 14, fontColor = {65,38,10,255}, fontWeight = "bold" } }
                                },
                                UI.Panel { flex = 1, height = 40, justifyContent = "center", alignItems = "center",
                                    backgroundColor = {160,140,120,255}, borderRadius = 6,
                                    onClick = function()
                                        modal:Close()
                                        ActionClient.Request("guide_skip_all", {}, function(ok, msg)
                                            -- guide skipped
                                        end)
                                    end,
                                    children = { UI.Label { text = "跳过引导", fontSize = 14, fontColor = {255,255,255,255}, fontWeight = "bold" } }
                                },
                            }
                        },
                    }
                })
            end
        }
        return
    end
    local step = GuideManager.GetNextStep(p)
    if step then
        UI.Toast.Show('提示：点击底部"指南"按钮查看' .. step.title .. "指引", { variant = "info", duration = 4 })
    end
end

-- ============================================================================
-- 战斗入口
-- ============================================================================
-- ============================================================================
-- 快捷功能按钮（成就 / 世界BOSS）
-- ============================================================================
local function CreateShortcutButtons()
    return UI.Panel {
        position = "absolute",
        bottom = S.NAV_HEIGHT + 24,
        left = 8,
        gap = 10,
        children = {
            -- 成就按钮（金色系）
            UI.Panel {
                width = 50, height = 50,
                borderRadius = 14,
                backgroundColor = {110, 80, 20, 235},
                borderWidth = 2,
                borderColor = {200, 160, 60, 160},
                justifyContent = "center",
                alignItems = "center",
                boxShadow = {
                    { x = 0, y = 3, blur = 8, spread = 0, color = {0, 0, 0, 100} },
                    { x = 0, y = 0, blur = 10, spread = 2, color = {200, 160, 50, 50} },
                },
                onClick = function() GameState.ChangeState("ACHIEVEMENT") end,
                children = {
                    UI.Label {
                        text = "成就",
                        fontSize = 13,
                        fontColor = {255, 225, 140, 255},
                        fontWeight = "bold",
                        textShadow = { offsetX = 0, offsetY = 1, blur = 3, color = {0, 0, 0, 180} },
                    },
                },
            },
            -- 世界BOSS按钮（红色系）
            UI.Panel {
                width = 50, height = 50,
                borderRadius = 14,
                backgroundColor = {130, 30, 20, 235},
                borderWidth = 2,
                borderColor = {220, 80, 60, 160},
                justifyContent = "center",
                alignItems = "center",
                boxShadow = {
                    { x = 0, y = 3, blur = 8, spread = 0, color = {0, 0, 0, 100} },
                    { x = 0, y = 0, blur = 10, spread = 2, color = {200, 50, 30, 50} },
                },
                onClick = function() GameState.ChangeState("WORLD_BOSS") end,
                children = {
                    UI.Label {
                        text = "BOSS",
                        fontSize = 12,
                        fontColor = {255, 180, 160, 255},
                        fontWeight = "bold",
                        textShadow = { offsetX = 0, offsetY = 1, blur = 3, color = {0, 0, 0, 180} },
                    },
                },
            },
        },
    }
end

--- 自动寻路：随机选一个地图内的目标点
pickAutoPatrolTarget = function()
    if not player_ then return end
    local px = player_.location.posX or 0.5
    local py = player_.location.posY or 0.7
    -- 在合法范围内随机一个点，距离不能太近也不能太远
    local tx, ty
    for _ = 1, 20 do
        tx = 0.08 + math.random() * 0.84  -- 0.08 ~ 0.92
        ty = 0.18 + math.random() * 0.68  -- 0.18 ~ 0.86
        local d = math.sqrt((tx - px)^2 + (ty - py)^2)
        if d > 0.1 and d < 0.5 then break end
    end
    moveTargetX_ = tx
    moveTargetY_ = ty
    isMoving_ = true
    -- 朝向
    if tx < px - 0.005 then
        charFacingLeft_ = true
    elseif tx > px + 0.005 then
        charFacingLeft_ = false
    end
end

--- 随机遇敌判定：根据地图怪物表概率触发战斗
local function tryRandomEncounter()
    if not currentMap_ or not currentMap_.monsters or #currentMap_.monsters == 0 then
        return false
    end
    -- 基础概率判定
    if math.random() > ENCOUNTER_BASE_CHANCE then
        return false
    end
    -- 命中！遇敌音效
    AudioManager.PlaySFX(AudioManager.SFX.ENCOUNTER)

    local mapId = currentMap_.id or "starter_field"
    -- 停止移动
    autoPatrol_ = false
    isMoving_ = false
    moveTargetX_ = nil
    moveTargetY_ = nil
    encounterDist_ = 0
    if autoPatrolBtn_ then
        autoPatrolBtn_:SetStyle({ backgroundColor = {60, 130, 60, 250} })
        autoPatrolBtn_._label:SetStyle({ text = "寻路" })
    end
    -- 位置已通过 map_move action 上报服务端，无需客户端 Save
    setMapCharIdle()
    -- 切换到战斗
    GameState.ChangeState("BATTLE", mapId)
    return true
end

--- 切换自动寻路状态
local function toggleAutoPatrol()
    if not currentMap_ then return end
    autoPatrol_ = not autoPatrol_
    if autoPatrol_ then
        -- 开始自动寻路
        encounterDist_ = 0
        encounterGrace_ = ENCOUNTER_GRACE_TIME  -- 保护期
        autoPatrolPause_ = 0
        pickAutoPatrolTarget()
        if autoPatrolBtn_ then
            autoPatrolBtn_:SetStyle({ backgroundColor = {190, 45, 25, 250} })
            autoPatrolBtn_._label:SetStyle({ text = "停止" })
        end
    else
        -- 停止自动寻路
        isMoving_ = false
        moveTargetX_ = nil
        moveTargetY_ = nil
        setMapCharIdle()
        if autoPatrolBtn_ then
            autoPatrolBtn_:SetStyle({ backgroundColor = {60, 130, 60, 250} })
            autoPatrolBtn_._label:SetStyle({ text = "寻路" })
        end
    end
end

local function CreateBattleButton()
    local hasMonsters = currentMap_ and #(currentMap_.monsters or {}) > 0

    local patrolLabel = UI.Label {
        text = "寻路",
        fontSize = S.FONT_SUBTITLE,
        fontColor = {230, 255, 230, 255},
        fontWeight = "bold",
        textShadow = { offsetX = 0, offsetY = 1, blur = 3, color = {0, 0, 0, 200} },
    }

    local patrolBtn = UI.Panel {
        width = 66, height = 66,
        borderRadius = 33,
        backgroundColor = {50, 120, 50, 245},
        borderWidth = 3,
        borderColor = {100, 210, 100, 160},
        justifyContent = "center",
        alignItems = "center",
        boxShadow = {
            { x = 0, y = 4, blur = 12, spread = 2, color = {40, 100, 40, 140} },
            { x = 0, y = 0, blur = 20, spread = 5, color = {100, 210, 100, 50} },
        },
        onClick = function()
            toggleAutoPatrol()
        end,
        children = { patrolLabel },
    }
    patrolBtn._label = patrolLabel
    autoPatrolBtn_ = patrolBtn

    -- 战斗按钮（独立定位，右上方）
    local battleBtn = hasMonsters and UI.Panel {
        position = "absolute",
        bottom = S.NAV_HEIGHT + 104,
        right = 14,
        width = 54, height = 54,
        borderRadius = 14,
        backgroundColor = {170, 38, 20, 200},
        borderWidth = 2,
        borderColor = {240, 100, 70, 160},
        justifyContent = "center",
        alignItems = "center",
        boxShadow = {
            { x = 0, y = 3, blur = 10, spread = 1, color = {160, 30, 15, 140} },
            { x = 0, y = 0, blur = 10, spread = 2, color = {220, 60, 40, 40} },
        },
        onClick = function()
            autoPatrol_ = false
            if autoPatrolBtn_ then
                autoPatrolBtn_:SetStyle({ backgroundColor = {50, 120, 50, 245} })
                autoPatrolBtn_._label:SetStyle({ text = "寻路" })
            end
            goToBattleMap()
        end,
        children = {
            UI.Label {
                text = "战斗",
                fontSize = 14,
                fontColor = {255, 200, 180, 255},
                fontWeight = "bold",
                textShadow = { offsetX = 0, offsetY = 1, blur = 3, color = {0, 0, 0, 200} },
            },
        },
    } or nil

    -- 寻路按钮（独立定位，右下方）
    local patrolContainer = UI.Panel {
        position = "absolute",
        bottom = S.NAV_HEIGHT + 20,
        right = 12,
        alignItems = "center",
        children = { patrolBtn },
    }

    return UI.Panel {
        width = 0, height = 0,
        children = {
            battleBtn,
            patrolContainer,
        },
    }
end

-- ============================================================================
-- 构建/重建UI
-- ============================================================================
function MainScene.RebuildUI()
    local mapArea = CreateMapArea()

    root_ = UI.Panel {
        width = "100%", height = "100%",
        backgroundColor = {30, 20, 15, 255},
        children = {
            UI.SafeAreaView {
                width = "100%", height = "100%",
                flexDirection = "column",
                children = {
                    -- 顶部状态栏
                    CreateStatusBar(),
                    -- 地图区域
                    mapArea,
                    -- 底部导航栏
                    CreateNavBar(),
                },
            },
            -- 战斗浮动按钮
            CreateBattleButton(),
            -- 快捷功能按钮（成就、世界BOSS）
            CreateShortcutButtons(),
            -- 日常任务按钮（任务追踪器上方）
            UI.Panel {
                position = "absolute",
                top = S.STATUS_BAR_H + 62,
                right = 6,
                width = 84,
                height = 32,
                borderRadius = 10,
                backgroundColor = {120, 70, 22, 230},
                borderWidth = 1.5,
                borderColor = {200, 155, 60, 140},
                flexDirection = "row",
                justifyContent = "center",
                alignItems = "center",
                gap = 4,
                boxShadow = {
                    { x = 0, y = 2, blur = 8, spread = 0, color = {0, 0, 0, 80} },
                    { x = 0, y = 0, blur = 6, spread = 1, color = {180, 130, 40, 30} },
                },
                onClick = function()
                    GameState.ChangeState("QUEST")
                end,
                children = {
                    UI.Panel {
                        width = 6, height = 6, borderRadius = 3,
                        backgroundColor = {255, 200, 60, 200},
                    },
                    UI.Label {
                        text = "日常任务",
                        fontSize = 12,
                        fontColor = {255, 220, 140, 255},
                        fontWeight = "bold",
                        textShadow = { offsetX = 0, offsetY = 1, blur = 2, color = {0, 0, 0, 120} },
                    },
                },
            },
            -- 任务追踪器
            CreateQuestTracker(),
        },
    }

    UI.SetRoot(root_, true)
end

-- ============================================================================
-- 刷新状态栏数据
-- ============================================================================
function MainScene.RefreshStatus()
    if not player_ then return end
    local p = player_

    if nameLabel_ then nameLabel_:SetText(p.name) end
    if levelLabel_ then levelLabel_:SetText("Lv." .. p.level) end
    if hpBar_ then hpBar_:SetValue(p.hp / math.max(1, p.maxHp)) end
    if mpBar_ then mpBar_:SetValue(p.mp / math.max(1, p.maxMp)) end
    if expBar_ then expBar_:SetValue(p.exp / math.max(1, p.expToNext)) end
    if hpText_ then hpText_:SetText(p.hp .. "/" .. p.maxHp) end
    if mpText_ then mpText_:SetText(p.mp .. "/" .. p.maxMp) end
    -- 货币使用 AssetHelper 渲染，每次 RebuildUI 时重建
end

-- ============================================================================
-- 生命周期
-- ============================================================================
function MainScene.OnEnter()
    print("[MainScene] Enter")

    player_ = PlayerData.GetPlayer()
    if not player_ then
        player_ = PlayerData.Load()
    end
    if not player_ then
        print("[MainScene] ERROR: No player data!")
        GameState.ChangeState("LOGIN")
        return
    end

    local mapId = player_.location and player_.location.map or MapConfig.MAP_STARTER_VILLAGE
    currentMap_ = MapConfig.GetMap(mapId)
    if not currentMap_ then
        currentMap_ = MapConfig.GetMap(MapConfig.MAP_STARTER_VILLAGE)
    end

    MainScene.RebuildUI()

    -- 触发每日登录签到和活动重置
    ActionClient.Request("daily_login", {}, function() end)
    ActionClient.Request("daily_reset_check", {}, function() end)

    -- 首次进入显示新手引导（只弹一次）
    if not welcomeToastShown_ then
        welcomeToastShown_ = true
        UI.Toast.Show("欢迎来到问道仙境！", { variant = "info", duration = 3 })
        ShowFirstTimeGuide()
    end

    -- 从战斗返回后，如果当前地图有怪物，自动恢复寻路
    local hasMonsters = currentMap_ and currentMap_.monsters and #currentMap_.monsters > 0
    if hasMonsters and not autoPatrol_ then
        startAutoPatrol()
    end

    -- 自动刷道：从战斗返回后检查状态
    if autoDaoActive_ then
        if autoDaoState_ == AUTO_DAO_WAIT_BTL then
            local quest = DaoxingSystem.GetDaoQuestInfo()
            if not quest then
                autoDaoState_ = AUTO_DAO_NEXT
                autoDaoDwell_ = 0
            else
                autoDaoState_ = AUTO_DAO_WALK_MON
                autoDaoDwell_ = 0
            end
        end
        lastDaoCheckTime_ = 0
    end

    -- 记录离线修行开始时间
    DaoxingSystem.RecordOfflineStart()

    -- 根据地图类型播放背景音乐
    if currentMap_ then
        AudioManager.PlayBGMForMapType(currentMap_.type)
    end

    -- 如果玩家有刷道任务且当前在目标地图，弹出提示
    local daoQuest = DaoxingSystem.GetDaoQuestInfo()
    if daoQuest and player_.location.map == daoQuest.mapId then
        UI.Toast.Show("刷道怪物在此地图上！点击红色「魔」标记进入战斗！", { variant = "warning", duration = 3 })
    end
end

function MainScene.OnExit()
    print("[MainScene] Exit")
    -- 先关闭 Modal 对话框（在 root_ 被置 nil 之前）
    if dialogModal_ then
        if dialogModal_.Close then
            dialogModal_:Close()
        elseif root_ then
            root_:RemoveChild(dialogModal_)
        end
        dialogModal_ = nil
    end
    root_ = nil
    npcWidgets_ = {}
    teleportWidgets_ = {}
    -- 清理移动/动画状态
    isMoving_ = false
    moveTargetX_ = nil
    moveTargetY_ = nil
    mapFrameAnimInstances_ = {}
    charImagePanel_ = nil
    charFacingLeft_ = false
    autoPatrol_ = false
    autoPatrolPause_ = 0
    encounterDist_ = 0
    encounterGrace_ = 0
    autoPatrolBtn_ = nil
    pendingTeleport_ = nil
    pendingAutoPatrol_ = false
    pendingWalkToNPC_ = nil
    -- 清理宠物/怪物状态
    petSprite_ = nil
    petImagePanel_ = nil
    petPosX_ = 0
    petPosY_ = 0
    petFacingLeft_ = false
    petIsFollowing_ = false
    mapMobSprites_ = {}
    mapBossSprites_ = {}
    -- 清理 UI 引用，防止悬空
    charSprite_ = nil
    mapBgPanel_ = nil
    mapNameLabel_ = nil
    nameLabel_ = nil
    levelLabel_ = nil
    hpBar_ = nil
    mpBar_ = nil
    expBar_ = nil
    hpText_ = nil
    mpText_ = nil
end

function MainScene.OnUpdate(dt)
    -- 交任务后延迟弹出下一个任务对话
    if pendingNextQuest_ then
        pendingNextQuestTimer_ = pendingNextQuestTimer_ + dt
        if pendingNextQuestTimer_ >= 0.8 then
            local pnq = pendingNextQuest_
            pendingNextQuest_ = nil
            pendingNextQuestTimer_ = 0
            MainScene.ShowQuestDialog(pnq.npc, pnq.questDef, pnq.questType, "accept")
        end
    end

    -- 定期刷新状态 (每帧开销很小)
    MainScene.RefreshStatus()

    -- 驱动帧动画
    updateMapFrameAnimations(dt)

    -- 驱动宠物跟随
    updatePetFollow(dt)

    -- 驱动怪物漫步
    updateMobWander(dt)

    -- 驱动世界BOSS漫步
    updateBossWander(dt)

    -- 驱动地星刷新检查（每5秒检查一次）
    diXingSpawnTimer_ = diXingSpawnTimer_ + dt
    if diXingSpawnTimer_ >= DI_XING_CHECK_INTERVAL then
        diXingSpawnTimer_ = 0
        DiXingSystem.CheckAndSpawnDiXing()
        -- 刷新当前地图的地星显示
        if player_ and player_.location then
            mapDiXingSprites_ = {}
            local diXingOnMap = DiXingSystem.GetDiXingOnMap(player_.location.map)
            for _, dxInfo in ipairs(diXingOnMap) do
                local dxWidget = createDiXingSprite(dxInfo)
                if dxWidget then
                    table.insert(mapDiXingSprites_, dxWidget)
                end
            end
        end
    end

    -- 驱动自动刷道状态机
    MainScene.UpdateAutoDao(dt)

    -- 自动寻路：到达路径点后短暂停留再继续
    if autoPatrol_ and not isMoving_ and player_ and charSprite_ then
        autoPatrolPause_ = autoPatrolPause_ + dt
        if autoPatrolPause_ >= AUTO_PATROL_PAUSE then
            autoPatrolPause_ = 0
            pickAutoPatrolTarget()
        end
    end

    -- 驱动角色移动
    if isMoving_ and moveTargetX_ and moveTargetY_ and player_ and charSprite_ then
        local curX = player_.location.posX or 0.5
        local curY = player_.location.posY or 0.7
        local dx = moveTargetX_ - curX
        local dy = moveTargetY_ - curY
        local dist = math.sqrt(dx * dx + dy * dy)

        if dist < 0.01 then
            -- 到达目标
            isMoving_ = false
            moveTargetX_ = nil
            moveTargetY_ = nil
            -- 位置已通过 map_move action 上报服务端，无需客户端 Save
            -- 切回idle
            setMapCharIdle()
            -- 如果有待传送目标 → 自动传送
            if pendingTeleport_ then
                local tpTarget = pendingTeleport_
                pendingTeleport_ = nil
                MainScene.TeleportTo(tpTarget)
                return
            end
            -- 到达后交互检测（支持自动刷道）
            local arrivedX = player_ and player_.location.posX or curX
            local arrivedY = player_ and player_.location.posY or curY
            if autoDaoActive_ and autoDaoState_ == AUTO_DAO_WALK_NPC then
                autoDaoState_ = AUTO_DAO_TALK_NPC
                autoDaoDwell_ = 0
            elseif autoDaoActive_ and autoDaoState_ == AUTO_DAO_WALK_MON then
                autoDaoState_ = AUTO_DAO_TALK_MON
                autoDaoDwell_ = 0
            elseif not autoPatrol_ then
                MainScene.CheckNPCProximity(arrivedX, arrivedY)
                -- 到达刷道妖兵附近自动弹对话框
                if autoDaoActive_ then
                    local daoQ = DaoxingSystem.GetDaoQuestInfo()
                    if daoQ and daoQ.monsterAlive then
                        local ddx = (daoQ.posX or 0.5) - arrivedX
                        local ddy = (daoQ.posY or 0.5) - arrivedY
                        if math.sqrt(ddx*ddx+ddy*ddy) < 0.08 then
                            MainScene.ShowDaoMonsterDialog()
                        end
                    end
                end
            end
        else
            -- 平滑移动
            local step = MOVE_SPEED * dt
            local actualStep = math.min(step, dist)
            if step >= dist then
                player_.location.posX = moveTargetX_
                player_.location.posY = moveTargetY_
            else
                local nx = dx / dist
                local ny = dy / dist
                player_.location.posX = curX + nx * step
                player_.location.posY = curY + ny * step
            end

            -- 根据移动方向翻转角色（向左时镜像翻转）
            if dx < -0.005 then
                charFacingLeft_ = true
            elseif dx > 0.005 then
                charFacingLeft_ = false
            end

            -- 累计行走距离 → 随机遇敌检测（保护期内不触发）
            if encounterGrace_ > 0 then
                encounterGrace_ = encounterGrace_ - dt
            else
                encounterDist_ = encounterDist_ + actualStep
                if encounterDist_ >= ENCOUNTER_CHECK_DIST then
                    encounterDist_ = encounterDist_ - ENCOUNTER_CHECK_DIST
                    if tryRandomEncounter() then
                        return -- 进入战斗，不再更新位置
                    end
                end
            end

            -- 更新角色位置
            local newLeft = tostring(math.floor(player_.location.posX * 100)) .. "%"
            local newTop = tostring(math.floor(player_.location.posY * 100)) .. "%"
            charSprite_:SetStyle({ left = newLeft, top = newTop })
        end
    end
end

-- ============================================================================
-- 自动刷道状态机（真实模拟玩家操作）
-- walk_npc → talk_npc(接任务) → teleport → walk_mon → talk_mon(进战斗) → wait_btl → 循环
-- ============================================================================
function MainScene.UpdateAutoDao(dt)
    if not autoDaoActive_ then return end
    if not player_ then return end

    autoDaoTimer_ = autoDaoTimer_ + dt
    autoDaoDwell_ = autoDaoDwell_ + dt

    -- 每1秒检查一次状态，避免每帧都查
    if autoDaoTimer_ - lastDaoCheckTime_ < 1.0 then return end
    lastDaoCheckTime_ = autoDaoTimer_

    local state = autoDaoState_

    -- === State: idle / 不可自动 ===
    if state == AUTO_DAO_IDLE then return end

    -- === State: next → 准备下一轮 ===
    if state == AUTO_DAO_NEXT then
        if autoDaoDwell_ < 0.5 then return end
        autoDaoDwell_ = 0
        -- 用CheckAutoDao做状态检查
        local can, reason, action = DaoxingSystem.CheckAutoDao()
        if not can then
            autoDaoActive_ = false
            autoDaoState_ = AUTO_DAO_IDLE
            UI.Toast.Show("自动刷道结束：" .. reason, { variant = "info", duration = 2 })
            return
        end
        if action == "need_quest" then
            -- 需要领任务 → 找道行道人
            autoDaoState_ = AUTO_DAO_WALK_NPC
            local npc = MapConfig.GetNPC(currentMap_.id, "npc_daoxing")
            if npc and player_ then
                local px = player_.location.posX or 0.5
                local py = player_.location.posY or 0.7
                local dist = math.sqrt(((npc.posX or 0)-px)^2 + ((npc.posY or 0)-py)^2)
                if dist > 0.06 then
                    walkToPosition(npc.posX, npc.posY)
                else
                    autoDaoState_ = AUTO_DAO_TALK_NPC
                end
            end
            return
        end
        if action and string.find(action, "need_teleport:") then
            local targetMap = string.gsub(action, "need_teleport:", "")
            autoDaoState_ = AUTO_DAO_TELEPORT
            MainScene.TeleportTo(targetMap)
            return
        end
        if action and string.find(action, "need_walk:") then
            local coords = string.gsub(action, "need_walk:", "")
            local commaPos = string.find(coords, ",")
            if commaPos then
                local mx = tonumber(string.sub(coords, 1, commaPos-1)) or 0.5
                local my = tonumber(string.sub(coords, commaPos+1)) or 0.5
                autoDaoState_ = AUTO_DAO_WALK_MON
                walkToPosition(mx, my)
            end
            return
        end
        if action == "need_battle" then
            -- 直接战斗
            autoDaoState_ = AUTO_DAO_TALK_MON
            return
        end
        return
    end

    -- === State: 走向道行道人 ===
    if state == AUTO_DAO_WALK_NPC then
        if isMoving_ then return end
        -- 如果已停下但没有切换到talk_npc，可能是距离不够近
        local npc = MapConfig.GetNPC(currentMap_.id, "npc_daoxing")
        if npc and player_ then
            local px = player_.location.posX or 0.5
            local py = player_.location.posY or 0.7
            local dist = math.sqrt(((npc.posX or 0)-px)^2 + ((npc.posY or 0)-py)^2)
            if dist > 0.06 then
                walkToPosition(npc.posX, npc.posY)
            else
                autoDaoState_ = AUTO_DAO_TALK_NPC
                autoDaoDwell_ = 0
            end
        end
        return
    end

    -- === State: 与道行道人对话(自动接任务) ===
    if state == AUTO_DAO_TALK_NPC then
        if autoDaoDwell_ < 0.3 then return end
        autoDaoDwell_ = 0
        -- 自动接任务
        local ok, msg = DaoxingSystem.AcceptDaoQuest()
        if ok then
            autoDaoState_ = AUTO_DAO_NEXT
            autoDaoDwell_ = 0
        else
            -- 如果已有任务，直接下一步
            if DaoxingSystem.HasDaoQuest() then
                autoDaoState_ = AUTO_DAO_NEXT
                autoDaoDwell_ = 0
            else
                autoDaoActive_ = false
                autoDaoState_ = AUTO_DAO_IDLE
                UI.Toast.Show("自动刷道失败：" .. msg, { variant = "error", duration = 2 })
            end
        end
        return
    end

    -- === State: 传送中（等待传送完成） ===
    if state == AUTO_DAO_TELEPORT then
        -- TeleportTo 已自动切换地图，OnEnter会重置状态为next
        if autoDaoDwell_ < 2.0 then return end
        autoDaoState_ = AUTO_DAO_NEXT
        autoDaoDwell_ = 0
        return
    end

    -- === State: 走向刷道怪物 ===
    if state == AUTO_DAO_WALK_MON then
        if isMoving_ then return end
        local quest = DaoxingSystem.GetDaoQuestInfo()
        if not quest then
            autoDaoState_ = AUTO_DAO_NEXT
            return
        end
        local px = player_.location.posX or 0.5
        local py = player_.location.posY or 0.7
        local mx = quest.posX or 0.5
        local my = quest.posY or 0.5
        local dist = math.sqrt((px-mx)^2 + (py-my)^2)
        if dist > 0.06 then
            walkToPosition(mx, my)
        else
            autoDaoState_ = AUTO_DAO_TALK_MON
            autoDaoDwell_ = 0
        end
        return
    end

    -- === State: 与刷道怪物战斗 ===
    if state == AUTO_DAO_TALK_MON then
        if autoDaoDwell_ < 0.3 then return end
        autoDaoDwell_ = 0
        local quest = DaoxingSystem.GetDaoQuestInfo()
        if quest and quest.monsterAlive then
            MainScene.ShowDaoMonsterDialog()
        else
            -- 可能已经被其他人打了
            autoDaoState_ = AUTO_DAO_NEXT
            autoDaoDwell_ = 0
        end
        return
    end

    -- === State: 等待战斗结束 ===
    if state == AUTO_DAO_WAIT_BTL then
        -- 战斗结束后 OnEnter 会切换到 next
        if autoDaoDwell_ < 3.0 then return end
        autoDaoState_ = AUTO_DAO_NEXT
        autoDaoDwell_ = 0
        return
    end
end

--- 启动自动刷道
function MainScene.StartAutoDao()
    autoDaoActive_ = true
    autoDaoState_ = AUTO_DAO_NEXT
    autoDaoTimer_ = 0
    autoDaoDwell_ = 0
    lastDaoCheckTime_ = 0
    UI.Toast.Show("开始自动刷道", { variant = "success", duration = 1.5 })
end

--- 停止自动刷道
function MainScene.StopAutoDao()
    autoDaoActive_ = false
    autoDaoState_ = AUTO_DAO_IDLE
    UI.Toast.Show("自动刷道已停止", { variant = "info", duration = 1 })
end

--- 检查是否正在自动刷道
function MainScene.IsAutoDaoActive()
    return autoDaoActive_
end

--- 检查角色是否靠近某个NPC，靠近则自动触发交互
function MainScene.CheckNPCProximity(px, py)
    if not currentMap_ then return end
    local NPC_INTERACT_DIST = 0.08

    -- 先检查地图配置NPC
    if currentMap_.npcs then
        for _, npc in ipairs(currentMap_.npcs) do
            local dx = (npc.posX or 0) - px
            local dy = (npc.posY or 0) - py
            local d = math.sqrt(dx * dx + dy * dy)
            if d < NPC_INTERACT_DIST then
                if npc.type == "shop" then
                    GameState.ChangeState("SHOP")
                elseif npc.type == "forge" then
                    GameState.ChangeState("FORGE")
                elseif npc.type == "auction" then
                    GameState.ChangeState("AUCTION")
                elseif npc.type == "skill" or npc.type == "skill_learn" then
                    if npc.type == "skill_learn" then
                        GameState.ChangeState("SKILL_LEARN")
                    else
                        GameState.ChangeState("SKILL")
                    end
                elseif npc.type == "daoxing" then
                    GameState.ChangeState("DAO_XING")
                elseif npc.type == "tianxing" then
                    GameState.ChangeState("TIAN_XING")
                elseif npc.type == "activity" then
                    GameState.ChangeState("ACTIVITY")
                elseif npc.type == "guild" then
                    GameState.ChangeState("SOCIAL")
                elseif npc.type == "reward" then
                    GameState.ChangeState("ACTIVITY")
                elseif npc.type == "trainer" or npc.type == "pet" then
                    GameState.ChangeState("PET")
                elseif npc.type == "artifact" then
                    GameState.ChangeState("ARTIFACT")
                elseif npc.type == "jewelry" then
                    GameState.ChangeState("JEWELRY")
                elseif npc.type == "wushenshan" then
                    GameState.ChangeState("WUSHENSHAN")
                elseif npc.type == "storage" then
                    GameState.ChangeState("STORAGE")
                elseif npc.type == "dungeon" then
                    GameState.ChangeState("DUNGEON")
                elseif npc.type == "ascend" then
                    GameState.ChangeState("ASCEND")
                elseif npc.type == "fairy_task" then
                    GameState.ChangeState("FAIRY_TASK")
                elseif npc.type == "fairy_weapon" then
                    GameState.ChangeState("FAIRY_WEAPON")
                elseif npc.type == "escort" then
                    GameState.ChangeState("ESCORT")
                elseif npc.type == "house" then
                    GameState.ChangeState("HOUSE")
                elseif npc.type == "marriage" then
                    GameState.ChangeState("MARRIAGE")
                elseif npc.type == "baby" then
                    GameState.ChangeState("BABY")
                elseif npc.type == "guardian" then
                    GameState.ChangeState("GUARDIAN")
                elseif npc.type == "nascent" then
                    GameState.ChangeState("NASCENT")
                elseif npc.type == "leader" then
                    GameState.ChangeState("LEADER")
                elseif npc.type == "zhengdao" then
                    GameState.ChangeState("ZHENG_DAO")
                elseif npc.type == "hero_assembly" then
                    GameState.ChangeState("HERO_ASSEMBLY")
                elseif npc.type == "map_guardian" then
                    GameState.ChangeState("MAP_GUARDIAN")
                elseif npc.type == "team" then
                    GameState.ChangeState("TEAM")
                elseif npc.type == "ranking" then
                    GameState.ChangeState("RANKING")
                elseif npc.type == "wudao" then
                    GameState.ChangeState("WU_DAO")
                elseif npc.type == "soul" then
                    GameState.ChangeState("SOUL")
                elseif npc.type == "gem" then
                    GameState.ChangeState("GEM")
                elseif npc.type == "tongtian" then
                    GameState.ChangeState("TONGTAIN")
                elseif npc.type == "quest" and npc.quests and #npc.quests > 0 then
                    MainScene.HandleQuestNPC(npc)
                else
                    MainScene.ShowNPCDialog(npc)
                end
                return
            end
        end
    end

    -- 检查刷道怪物
    local daoQuest = DaoxingSystem.GetDaoQuestInfo()
    if daoQuest and daoQuest.monsterAlive and currentMap_.id == daoQuest.mapId then
        local mx = daoQuest.posX or 0.5
        local my = daoQuest.posY or 0.5
        local dx = mx - px
        local dy = my - py
        local d = math.sqrt(dx * dx + dy * dy)
        if d < NPC_INTERACT_DIST then
            MainScene.ShowDaoMonsterDialog()
            return
        end
    end
end

return MainScene

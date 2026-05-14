-- ============================================================================
-- BattleScene.lua - 回合制战斗界面（问道风格·阵型站位版）
-- 竖版仙侠风：水墨山水背景 + 角色精灵阵型站位 + 底部圆形技能操作
-- ============================================================================

local UI = require("urhox-libs/UI")
local GameConfig    = require "Config.GameConfig"
local ElementConfig = require "Config.ElementConfig"
local MapConfig     = require "Config.MapConfig"
local PlayerData    = require "Core.PlayerData"
local BattleManager = require "Battle.BattleManager"
local MonsterData   = require "Battle.MonsterData"
local BuffSystem    = require "Battle.BuffSystem"
local PetManager    = require "Systems.PetManager"
local InventoryManager = require "Systems.InventoryManager"
local ItemData         = require "Systems.ItemData"
local ActionClient     = require "network.ActionClient"
local AudioManager     = require "Systems.AudioManager"

local C = GameConfig.Colors
local S = GameConfig.Sizes

---@class BattleScene
local BattleScene = {}

local root_ = nil
local refs_ = {}          -- UI引用缓存
local animTimer_ = 0
local selectedTarget_ = 1
local resultAutoCloseTimer_ = nil   -- 结算自动关闭倒计时
local resultAutoCloseModal_ = nil   -- 结算弹窗引用
local selectedSkill_ = nil
local actionMode_ = "main" -- "main"|"skill"|"target"|"capture"
local skillPanelOpen_ = false
local actionSubmittedThisFrame_ = false  -- 防止同一帧内双击导致连续提交指令
local btnClickGuardTime_ = 0             -- 按钮防抖时间戳（防止手机触控双发）

-- 捕捉模式暂存
local captureBagIndex_ = nil
local centerCaptionTimer_ = nil

-- 动画系统
local animQueue_ = {}
local isAnimating_ = false
local animElapsed_ = 0
local currentAnimEvents_ = nil
local animHitShown_ = false
local floatingWidgets_ = {}
local ANIM_RUSH_TIME   = 0.28  -- 冲到敌人身边的时间
local ANIM_HIT_TIME    = 0.48  -- 命中特效时刻
local ANIM_RETURN_TIME = 0.78  -- 开始返回
local ANIM_DURATION    = 1.10  -- 整个动画结束
local ANIM_MAX_TIMEOUT = 8.0   -- 动画安全超时（防止卡死）
local STUN_SKIP_DELAY  = 0.6   -- 眩晕跳过延迟
local animActorPanel_  = nil   -- 当前冲击中的角色面板
local animOrigPos_     = nil   -- 冲击前的原始位置 {left, top}
local animTargetPos_   = nil   -- 冲击目标位置 {left, top}
local ANIM_FLOAT_DURATION = 0.65
local floatTimer_ = 0

-- 眩晕跳过定时器
local stunSkipTimer_ = nil  -- nil=不在眩晕跳过中，>0=倒计时中
local captureContTimer_ = nil  -- 捕捉/复活后延迟推进战斗

-- 玩家回合倒计时（15秒自动出手）
local TURN_TIMEOUT = 15.0
local turnTimer_ = 0          -- 当前剩余秒数
local turnTimerActive_ = false -- 是否在倒计时中

-- 自动战斗
local autoBattle_ = false
local autoBtnRef_ = nil

-- 自动战斗跨场次持久化（这些变量不在 OnEnter/OnExit 中重置）
local AUTO_BATTLE_MAX_ROUNDS = 30
local autoBattlePersist_ = false   -- 是否跨场次保持自动
local autoBattleRoundsLeft_ = 0    -- 剩余自动回合数
local autoBattleLabel_ = nil       -- 顶部"自动 剩余XX回合"标签

-- 帧动画预加载标记
local framesPreloaded_ = false

-- 卡住检测
local idleTimer_ = 0            -- 无操作计时
local STUCK_TIMEOUT = 4.0       -- 超过此时间无动画、无输入则判定卡住

-- 战斗单位头像映射
local UNIT_AVATARS = {
    mob_rabbit = "image/battle_mob_rabbit_20260429032156.png",
    mob_fox    = "image/battle_mob_fox_20260429032224.png",
    mob_snake  = "image/battle_mob_snake_20260429032206.png",
    mob_wolf   = "image/battle_mob_wolf_20260429032218.png",
    player     = "image/battle_player_avatar_20260429032205.png",
    pet_wolf     = "image/battle_pet_wolf_20260429033002.png",
    pet_crane    = "image/battle_pet_crane_20260429033016.png",
    pet_tortoise = "image/battle_pet_tortoise_20260429033006.png",
    pet_fox      = "image/battle_pet_fox_20260429033009.png",
    pet_bear     = "image/battle_pet_bear_20260429033003.png",
}

local BATTLE_BG = "image/battle_arena_bg_20260430163108.png"

-- 元素颜色表
local ELEM_COLORS = {
    GOLD  = {220, 190, 80, 255},
    WOOD  = {80, 200, 80, 255},
    WATER = {80, 150, 220, 255},
    FIRE  = {220, 80, 50, 255},
    EARTH = {180, 140, 80, 255},
}

-- 元素图标符号（用于底部技能按钮装饰）
local ELEM_SYMBOLS = {
    GOLD  = "金",
    WOOD  = "木",
    WATER = "水",
    FIRE  = "火",
    EARTH = "土",
}

-- 元素图标纹理路径（技能面板使用自定义图标）
local ELEM_ICON_PATHS = {
    GOLD  = "Textures/Icons/element_gold.png",
    WOOD  = "Textures/Icons/element_wood.png",
    WATER = "Textures/Icons/element_water.png",
    FIRE  = "Textures/Icons/element_fire.png",
    EARTH = "Textures/Icons/element_earth.png",
}

-- 金色主题色板（问道风格UI）
local GOLD_UI = {
    BORDER     = {190, 155, 75, 255},
    BORDER_DK  = {140, 110, 50, 255},
    LIGHT      = {220, 190, 100, 255},
    BG         = {50, 38, 22, 240},
    BG_DARK    = {35, 25, 18, 250},
    TEXT       = {230, 210, 160, 255},
    RING       = {170, 140, 65, 255},
    SHADOW     = {100, 75, 30, 120},
    BTN_BG     = {80, 60, 35, 255},
    BTN_ACTIVE = {50, 120, 60, 255},
}

-- ============================================================================
-- 帧动画系统（多角色动作帧精灵）
-- ============================================================================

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
--- makeCharAnims(base, idleCnt, atkCnt, hitCnt, skillCnt, deathCnt, fps)
local CHAR_ANIMS = {
    -- 已有角色（帧数已从仓库更新）
    GOLD_male   = makeCharAnims("Textures/Characters/GoldMale",    10, 12, 15, 20, 23, 12),
    FIRE_female = makeCharAnims("Textures/Characters/FireFemale",   9, 23,  8, 21, 19, 12),
    WOOD_female = makeCharAnims("Textures/Characters/WoodFemale",  16, 13, 11, 12, 28, 12),
    WATER_female= makeCharAnims("Textures/Characters/WaterFemale", 16, 11, 15, 14, 24, 12),
    -- 新增角色
    WATER_male  = makeCharAnims("Textures/Characters/WaterMale",   16, 14, 14, 18, 18, 12),
    EARTH_male  = makeCharAnims("Textures/Characters/EarthMale",   14, 13,  9, 13, 31, 12),
    WOOD_male   = makeCharAnims("Textures/Characters/WoodMale",    13, 16, 10, 15, 26, 12),
}

--- 宠物帧动画表（按 templateId 索引）
local PET_ANIMS = {
    pet_wolf = makeCharAnims("Textures/Characters/LingLang", 6, 8, 1, 8, 1, 10),
}
PET_ANIMS.pet_wolf.imgRatio = 168 / 182   -- 宽/高 ≈ 0.92

--- 怪物帧动画表（按 templateId 索引）
local MOB_ANIMS = {
    mob_wolf   = makeCharAnims("Textures/Characters/LangYao", 6, 8, 1, 8, 1, 10),
    mob_rabbit = makeCharAnims("Textures/Characters/YaoTu",   6, 8, 1, 8, 1, 10),
    mob_fox    = makeCharAnims("Textures/Characters/HuJing",  6, 8, 1, 8, 1, 10),
}
MOB_ANIMS.mob_wolf.imgRatio   = 55 / 122  -- ≈ 0.45
MOB_ANIMS.mob_rabbit.imgRatio = 78 / 75   -- ≈ 1.04
MOB_ANIMS.mob_fox.imgRatio    = 70 / 94   -- ≈ 0.74

-- ============================================================================
-- 技能特效序列帧定义（叠加在角色上方播放）
-- ============================================================================
local SKILL_FX = {
    fx1 = { folder = "Textures/Effects/skill_fx_1", prefix = "fx_", count = 15, fps = 14 },
    fx2 = { folder = "Textures/Effects/skill_fx_2", prefix = "fx_", count =  8, fps = 10 },
    fx3 = { folder = "Textures/Effects/skill_fx_3", prefix = "fx_", count = 13, fps = 14 },
    fx4 = { folder = "Textures/Effects/skill_fx_4", prefix = "fx_", count = 14, fps = 14 },
}

--- 角色/宠物 → 技能特效映射（随机选取一个播放）
local UNIT_SKILL_FX = {
    GOLD_male = { SKILL_FX.fx4, SKILL_FX.fx1 },   -- 金系男：龙纹剑 / 水晶法阵
    pet_wolf  = { SKILL_FX.fx3, SKILL_FX.fx2 },   -- 灵狼：能量球 / 护盾
}

--- 技能特效叠加层实例（同时只有一个）
local skillFxOverlay_  = nil   -- { panel, anim, frame, elapsed }

--- 根据单位获取技能特效列表，无则返回 nil
local function getUnitSkillFx(unit)
    if not unit then return nil end
    if unit.isPet and unit.templateId and UNIT_SKILL_FX[unit.templateId] then
        return UNIT_SKILL_FX[unit.templateId]
    end
    if not unit.isPlayer then return nil end
    local key = (unit.element or "") .. "_" .. (unit.gender or "male")
    return UNIT_SKILL_FX[key]
end

-- 帧动画活跃实例列表: { panel, animName, frame, elapsed, anim, animSet }
local frameAnimInstances_ = {}

--- 生成帧图片路径: "Textures/Characters/GoldMale/skill/skill_0001.png"
local function getFramePath(anim, frameIdx)
    return string.format("%s/%s%04d.png", anim.folder, anim.prefix, frameIdx)
end

--- 根据单位获取对应的帧动画数据，无则返回 nil
--- 支持：玩家角色（CHAR_ANIMS）、宠物（PET_ANIMS）、怪物（MOB_ANIMS）
local function getUnitAnimSet(unit)
    if not unit then return nil end
    -- 宠物帧动画
    if unit.isPet and unit.templateId and PET_ANIMS[unit.templateId] then
        return PET_ANIMS[unit.templateId]
    end
    -- 怪物帧动画
    if not unit.isPlayer and unit.templateId and MOB_ANIMS[unit.templateId] then
        return MOB_ANIMS[unit.templateId]
    end
    -- 玩家角色帧动画
    if not unit.isPlayer or unit.isPet then return nil end
    local elem = unit.element or ""
    local gender = unit.gender or "male"
    local key = elem .. "_" .. gender
    return CHAR_ANIMS[key]
end

--- 播放指定帧动画（一次性播完后回到待机静态）
--- avatarPanel._animSet 必须在创建时设置好
--- @param avatarPanel table UI.Panel
--- @param animName string "attack"|"hit"|"skill"|"death"
local function playFrameAnim(avatarPanel, animName)
    if not avatarPanel then return end
    local animSet = avatarPanel._animSet
    if not animSet then return end
    local anim = animSet[animName]
    if not anim then return end
    -- 移除该 panel 已有的动画实例
    for i = #frameAnimInstances_, 1, -1 do
        if frameAnimInstances_[i].panel == avatarPanel then
            table.remove(frameAnimInstances_, i)
        end
    end
    table.insert(frameAnimInstances_, {
        panel    = avatarPanel,
        animName = animName,
        frame    = 1,
        elapsed  = 0,
        anim     = anim,
        loop     = false,
    })
    avatarPanel:SetStyle({ backgroundImage = getFramePath(anim, 1) })
end

--- 设置帧动画面板为待机循环（循环播放 idle 动画）
local function setFrameAnimIdle(avatarPanel)
    if not avatarPanel then return end
    local animSet = avatarPanel._animSet
    if not animSet then return end
    -- 移除该 panel 已有的动画实例（停止任何正在播放的动画）
    for i = #frameAnimInstances_, 1, -1 do
        if frameAnimInstances_[i].panel == avatarPanel then
            table.remove(frameAnimInstances_, i)
        end
    end
    -- 循环播放 idle 动画
    local anim = animSet.idle
    if not anim then return end
    table.insert(frameAnimInstances_, {
        panel    = avatarPanel,
        animName = "idle",
        frame    = 1,
        elapsed  = 0,
        anim     = anim,
        loop     = true,
    })
    avatarPanel:SetStyle({ backgroundImage = getFramePath(anim, 1) })
end

--- 驱动所有帧动画实例
local function updateFrameAnimations(dt)
    for i = #frameAnimInstances_, 1, -1 do
        local inst = frameAnimInstances_[i]
        if not inst.panel then
            table.remove(frameAnimInstances_, i)
        else
            inst.elapsed = inst.elapsed + dt
            local interval = 1.0 / inst.anim.fps
            if inst.elapsed >= interval then
                inst.elapsed = inst.elapsed - interval
                inst.frame = inst.frame + 1
                if inst.frame > inst.anim.count then
                    if inst.loop then
                        -- idle 等循环动画：回到第一帧继续播放
                        inst.frame = 1
                        inst.panel:SetStyle({ backgroundImage = getFramePath(inst.anim, 1) })
                    elseif inst.animName == "death" then
                        -- 死亡动画停在最后一帧
                        inst.frame = inst.anim.count
                        inst.panel:SetStyle({ backgroundImage = getFramePath(inst.anim, inst.frame) })
                        table.remove(frameAnimInstances_, i)
                    else
                        -- 攻击/受击/技能动画播完后回到待机循环
                        setFrameAnimIdle(inst.panel)
                    end
                else
                    inst.panel:SetStyle({ backgroundImage = getFramePath(inst.anim, inst.frame) })
                end
            end
        end
    end
end



-- ============================================================================
-- 技能特效叠加层播放系统
-- ============================================================================

--- 在施法者位置显示技能特效叠加层
local function showSkillFxOverlay(actorPanel, actor)
    -- 移除旧的特效层
    if skillFxOverlay_ and skillFxOverlay_.panel then
        if skillFxOverlay_.parent then
            skillFxOverlay_.parent:RemoveChild(skillFxOverlay_.panel)
        end
        skillFxOverlay_ = nil
    end

    local fxList = getUnitSkillFx(actor)
    if not fxList or #fxList == 0 then return end

    -- 随机选一个特效
    local anim = fxList[math.random(#fxList)]
    local firstFrame = string.format("%s/%s%d.png", anim.folder, anim.prefix, 1)

    -- 创建特效叠加面板（覆盖在角色上方，居中对齐）
    local fxPanel = UI.Panel {
        position = "absolute",
        width = "130%",
        height = "130%",
        top = "-15%",
        left = "-15%",
        backgroundImage = firstFrame,
        backgroundSize = "contain",
        pointerEvents = "none",
        opacity = 0.9,
    }

    -- 添加到角色根面板
    actorPanel.root:AddChild(fxPanel)

    skillFxOverlay_ = {
        panel   = fxPanel,
        parent  = actorPanel.root,
        anim    = anim,
        frame   = 1,
        elapsed = 0,
    }
end

--- 每帧更新技能特效叠加层
local function updateSkillFxOverlay(dt)
    if not skillFxOverlay_ then return end

    local inst = skillFxOverlay_
    inst.elapsed = inst.elapsed + dt
    local interval = 1.0 / inst.anim.fps

    if inst.elapsed >= interval then
        inst.elapsed = inst.elapsed - interval
        inst.frame = inst.frame + 1
        if inst.frame > inst.anim.count then
            -- 播完一轮就移除
            if inst.parent then
                inst.parent:RemoveChild(inst.panel)
            end
            skillFxOverlay_ = nil
            return
        end
        local path = string.format("%s/%s%d.png", inst.anim.folder, inst.anim.prefix, inst.frame)
        inst.panel:SetStyle({ backgroundImage = path })
    end
end

--- 强制移除技能特效叠加层
local function removeSkillFxOverlay()
    if not skillFxOverlay_ then return end
    if skillFxOverlay_.parent then
        skillFxOverlay_.parent:RemoveChild(skillFxOverlay_.panel)
    end
    skillFxOverlay_ = nil
end

--- 预加载当前战斗中所有角色的帧动画纹理
local function preloadFrameAnimTextures(battle)
    if framesPreloaded_ then return end
    framesPreloaded_ = true
    print("[BattleScene] Preloading frame animation textures...")
    local totalCount = 0
    -- 收集本场战斗用到的动画集（去重）
    local usedSets = {}
    if battle then
        for _, unit in ipairs(battle.playerTeam) do
            local animSet = getUnitAnimSet(unit)
            if animSet then usedSets[animSet] = true end
        end
        if battle.enemyTeam then
            for _, unit in ipairs(battle.enemyTeam) do
                local animSet = getUnitAnimSet(unit)
                if animSet then usedSets[animSet] = true end
            end
        end
    end
    local setCount = 0
    for animSet, _ in pairs(usedSets) do
        setCount = setCount + 1
        for animName, anim in pairs(animSet) do
            if type(anim) == "table" and anim.count then
                for i = 1, anim.count do
                    cache:GetResource("Texture2D", getFramePath(anim, i))
                    totalCount = totalCount + 1
                end
            end
        end
    end
    print("[BattleScene] Frame textures preloaded: " .. totalCount .. " frames for " .. setCount .. " characters")

    -- 预加载技能特效帧
    local fxCount = 0
    if battle then
        for _, unit in ipairs(battle.playerTeam) do
            local fxList = getUnitSkillFx(unit)
            if fxList then
                for _, anim in ipairs(fxList) do
                    for i = 1, anim.count do
                        cache:GetResource("Texture2D", string.format("%s/%s%d.png", anim.folder, anim.prefix, i))
                        fxCount = fxCount + 1
                    end
                end
            end
        end
    end
    if fxCount > 0 then
        print("[BattleScene] Skill FX textures preloaded: " .. fxCount .. " frames")
    end
end

-- ============================================================================
-- 阵型站位配置（核心改动：absolute 定位角色精灵）
-- 参考图布局：
--   己方（左侧）从左下到左上排列，最多 5 个位置
--   敌方（右侧）从右下到右上排列，最多 5 个位置
-- 坐标基于百分比 (left%, top%)，战场区域内
-- ============================================================================

-- ============================================================================
-- 左斜\右斜/对称阵型（竖屏 ~360px 宽）
-- 己方左侧 \：从左上 ① → 右下 ⑤
-- 敌方右侧 /：从右上 ① → 左下 ⑤
-- 两侧对称，顶部收拢、底部展开
-- ============================================================================

-- 平行 \ 阵型：敌方左上 \，己方右下 \，两队平行斜线
-- 己方角色站位（\ 斜线，右下区域，每对间距11%/8%）
local PLAYER_CHAR_POSITIONS = {
    { left = 24, top = 54 },  -- ① 前排
    { left = 35, top = 62 },  -- ②
    { left = 46, top = 70 },  -- ③ 中间
    { left = 57, top = 78 },  -- ④
    { left = 68, top = 86 },  -- ⑤ 后排（右下角）
}

-- 己方宠物站位（主人前方：left-7, top-5，稍拉开距离）
local PLAYER_PET_POSITIONS = {
    { left = 17, top = 49 },  -- ① 的宠物
    { left = 28, top = 57 },  -- ②
    { left = 39, top = 65 },  -- ③
    { left = 50, top = 73 },  -- ④
    { left = 61, top = 81 },  -- ⑤
}

-- 敌方角色站位（/ 斜线，左下到右上，每对间距10%/8%）
local ENEMY_POSITIONS = {
    { left = 2,  top = 46 },  -- ① 前排（左下，靠近己方）
    { left = 12, top = 38 },  -- ②
    { left = 22, top = 30 },  -- ③
    { left = 32, top = 22 },  -- ④
    { left = 42, top = 14 },  -- ⑤ 后排（右上）
}

-- 角色精灵尺寸
local SPRITE_SIZE_NORMAL = 70   -- 普通角色（竖屏适配）
local SPRITE_SIZE_PET    = 56   -- 宠物（竖屏适配）
local SPRITE_SIZE_BOSS   = 82   -- BOSS怪物（竖屏适配）

-- ============================================================================
-- 场景生命周期
-- ============================================================================

function BattleScene.OnEnter(mapId, battleType, ...)
    print("[BattleScene] Enter - mapId: " .. tostring(mapId) .. " type: " .. tostring(battleType))
    AudioManager.PlaySFX(AudioManager.SFX.BATTLE_START)
    AudioManager.PlayBGM(AudioManager.BGM.BATTLE)
    refs_ = {}
    animTimer_ = 0
    selectedTarget_ = 1
    selectedSkill_ = nil
    actionMode_ = "main"
    skillPanelOpen_ = false
    animQueue_ = {}
    isAnimating_ = false
    animElapsed_ = 0
    currentAnimEvents_ = nil
    animHitShown_ = false
    floatingWidgets_ = {}
    floatTimer_ = 0
    -- 从持久化状态恢复自动战斗（跨场次保持）
    if autoBattlePersist_ and autoBattleRoundsLeft_ > 0 then
        autoBattle_ = true
    else
        autoBattle_ = false
        autoBattlePersist_ = false
        autoBattleRoundsLeft_ = 0
    end
    autoBtnRef_ = nil
    autoBattleLabel_ = nil
    frameAnimInstances_ = {}
    skillFxOverlay_ = nil
    animActorPanel_ = nil
    animOrigPos_ = nil
    animTargetPos_ = nil
    stunSkipTimer_ = nil
    idleTimer_ = 0

    local player = PlayerData.GetPlayer()
    if not player then
        print("[BattleScene] ERROR: No player data")
        GameState.ChangeState("MAIN_SCENE")
        return
    end

    local enemies = {}
    local isDiXing = (battleType == "dixing")
    if isDiXing then
        -- 地星战斗：使用传入的dxInfo构建地星单位
        local dxInfo = ...
        local DiXingSystem = require "Systems.DiXingSystem"
        local dxUnit = DiXingSystem.CreateDiXingBattleUnit(dxInfo)
        if dxUnit then
            table.insert(enemies, dxUnit)
        else
            GameState.ChangeState("MAIN_SCENE")
            return
        end
    else
        -- 普通战斗/刷道战斗：随机遇敌
        local map = MapConfig.GetMap(mapId or player.location.map)
        if not map or #map.monsters == 0 then
            print("[BattleScene] No monsters on this map")
            GameState.ChangeState("MAIN_SCENE")
            return
        end

        enemies = MonsterData.GenerateEncounter(map.monsters, player.level)
        if #enemies == 0 then
            GameState.ChangeState("MAIN_SCENE")
            return
        end
    end

    local playerUnit = BattleManager.CreatePlayerUnit(player)

    local playerTeam = {}
    local petUnit = PetManager.GetActivePetBattleUnit()
    if petUnit and petUnit.hp > 0 then
        table.insert(playerTeam, petUnit)
        print("[BattleScene] Pet joined battle: " .. petUnit.name .. " HP=" .. petUnit.hp)
    elseif petUnit then
        print("[BattleScene] Pet HP<=0, skip battle: " .. petUnit.name)
    end
    table.insert(playerTeam, playerUnit)

    -- 预加载帧动画纹理（根据本场参战角色按需加载，包含敌方）
    preloadFrameAnimTextures({ playerTeam = playerTeam, enemyTeam = enemies })

    local bt = isDiXing and "dixing" or (battleType == "dao_monster" and "dao_monster" or nil)
    BattleManager.StartBattle(playerTeam, enemies, mapId, bt)
    BattleManager.SetOnUpdate(BattleScene.OnBattleUpdate)
    BattleManager.SetOnFinish(BattleScene.OnBattleFinish)

    BattleScene.BuildUI()
    BattleManager.StartNewRound()
end

function BattleScene.OnExit()
    print("[BattleScene] Exit")
    -- 停止战斗BGM（地图BGM将在 MainScene.OnEnter 恢复）
    AudioManager.StopBGM()
    -- 清理结果横幅（如果存在）
    if refs_.resultBanner then
        refs_.resultBanner:Remove()
        refs_.resultBanner = nil
    end
    BattleManager.SetOnUpdate(nil)
    BattleManager.SetOnFinish(nil)
    BattleManager.Cleanup()
    root_ = nil
    refs_ = {}
    skillPanelOpen_ = false
    actionMode_ = "main"
    selectedTarget_ = 1
    selectedSkill_ = nil
    autoBattle_ = false
    autoBtnRef_ = nil
    framesPreloaded_ = false
    frameAnimInstances_ = {}
    skillFxOverlay_ = nil
    animQueue_ = {}
    isAnimating_ = false
    animElapsed_ = 0
    currentAnimEvents_ = nil
    animHitShown_ = false
    floatingWidgets_ = {}
    floatTimer_ = 0
    animActorPanel_ = nil
    animOrigPos_ = nil
    animTargetPos_ = nil
    stunSkipTimer_ = nil
    turnTimer_ = 0
    turnTimerActive_ = false
    idleTimer_ = 0
    actionSubmittedThisFrame_ = false
    btnClickGuardTime_ = 0
    animTimer_ = 0
    resultAutoCloseTimer_ = nil
    resultAutoCloseModal_ = nil
end

function BattleScene.OnUpdate(dt)
    -- 结算自动关闭倒计时
    if resultAutoCloseTimer_ then
        resultAutoCloseTimer_ = resultAutoCloseTimer_ - dt
        if resultAutoCloseTimer_ <= 0 then
            resultAutoCloseTimer_ = nil
            if resultAutoCloseModal_ then
                resultAutoCloseModal_:Close()
                resultAutoCloseModal_ = nil
            end
            GameState.ChangeState("MAIN_SCENE")
            return
        end
    end

    -- 每帧重置防双击标志
    actionSubmittedThisFrame_ = false
    animTimer_ = animTimer_ + dt

    -- 驱动帧动画（男金角色序列帧）
    if #frameAnimInstances_ > 0 then
        updateFrameAnimations(dt)
    end

    -- 驱动技能特效叠加层
    if skillFxOverlay_ then
        updateSkillFxOverlay(dt)
    end

    -- 浮动伤害数字淡出
    if #floatingWidgets_ > 0 then
        floatTimer_ = floatTimer_ + dt
        if floatTimer_ >= ANIM_FLOAT_DURATION then
            BattleScene.ClearFloatingWidgets()
        end
    end

    -- 眩晕跳过延迟
    if stunSkipTimer_ then
        stunSkipTimer_ = stunSkipTimer_ - dt
        if stunSkipTimer_ <= 0 then
            stunSkipTimer_ = nil
            print("[BattleScene] Stun skip timer fired -> RequestContinue")
            BattleManager.RequestContinue()
        end
    end

    -- 捕捉/复活延迟继续（不走动画队列，需手动推进）
    if captureContTimer_ then
        captureContTimer_ = captureContTimer_ - dt
        if captureContTimer_ <= 0 then
            captureContTimer_ = nil
            print("[BattleScene] Capture/revive continue timer -> RequestContinue")
            BattleManager.RequestContinue()
        end
    end

    -- 中央大字提示自动消失
    if centerCaptionTimer_ then
        centerCaptionTimer_ = centerCaptionTimer_ - dt
        if centerCaptionTimer_ <= 0 then
            centerCaptionTimer_ = nil
            if refs_.centerCaption then
                refs_.centerCaption:Remove()
                refs_.centerCaption = nil
            end
        end
    end

    -- 玩家回合倒计时（15秒自动普攻）
    if turnTimerActive_ and not isAnimating_ then
        turnTimer_ = turnTimer_ - dt
        -- 更新倒计时 UI
        local secs = math.max(0, math.ceil(turnTimer_))
        -- 更新战场横幅里的大号倒计时
        if refs_.battleTimerLabel then
            refs_.battleTimerLabel:SetText(tostring(secs))
            if secs <= 5 then
                refs_.battleTimerLabel:SetStyle({ fontColor = {255, 70, 50, 255},
                    textShadow = { offsetX = 0, offsetY = 0, blur = 10, color = {255, 60, 30, 200} } })
                if refs_.battleTimerUnit then
                    refs_.battleTimerUnit:SetStyle({ fontColor = {255, 100, 70, 200} })
                end
            else
                refs_.battleTimerLabel:SetStyle({ fontColor = {255, 240, 180, 255},
                    textShadow = { offsetX = 0, offsetY = 0, blur = 8, color = {255, 200, 60, 180} } })
                if refs_.battleTimerUnit then
                    refs_.battleTimerUnit:SetStyle({ fontColor = {255, 220, 140, 180} })
                end
            end
        end
        -- 兼容旧的顶部倒计时（保留引用避免报错）
        if refs_.turnTimerLabel then
            refs_.turnTimerLabel:SetText(tostring(secs) .. "s")
        end
        if turnTimer_ <= 0 then
            turnTimerActive_ = false
            print("[BattleScene] Turn timer expired -> Auto attack (forced)")
            BattleScene.AutoAction(true)
        end
    end

    -- 处理动画队列
    if isAnimating_ and currentAnimEvents_ then
        animElapsed_ = animElapsed_ + dt
        BattleScene.UpdateActionAnim()

        -- 安全超时：如果动画播放超过上限，强制结束（防止卡死）
        if animElapsed_ > ANIM_MAX_TIMEOUT then
            print("[BattleScene] WARNING: Animation timeout! Force ending animation.")
            BattleScene.EndActionAnim()
        end
        idleTimer_ = 0  -- 有动画播放，重置空闲计时
    elseif not isAnimating_ and #animQueue_ > 0 then
        local batch = table.remove(animQueue_, 1)
        BattleScene.StartActionAnim(batch)
        idleTimer_ = 0  -- 启动新动画，重置
    else
        -- 无动画、无队列 → 检测是否卡住
        local isPlayerWaiting = BattleManager.IsPlayerTurn()
        local isStunSkipping = (stunSkipTimer_ ~= nil)
        if not isPlayerWaiting and not isStunSkipping then
            -- 非玩家回合且无眩晕跳过 → 不该长时间无事发生
            idleTimer_ = idleTimer_ + dt
            if idleTimer_ >= STUCK_TIMEOUT then
                print("[BattleScene] WARNING: Stuck detected! idle=" .. string.format("%.1f", idleTimer_) .. "s -> ForceUnstuck")
                idleTimer_ = 0
                BattleManager.ForceUnstuck()
            end
        else
            idleTimer_ = 0  -- 玩家回合/眩晕跳过中，不计时
        end
    end
end

-- ============================================================================
-- 战斗回调
-- ============================================================================

function BattleScene.OnBattleUpdate(eventType, data)
    if not root_ then return end

    -- 非玩家回合事件到来时，停止倒计时
    if eventType ~= "player_turn" and eventType ~= "mp_insufficient" then
        turnTimerActive_ = false
    end

    if eventType == "player_turn" then
        local ptUnit = data and data.name or "???"
        local ptIsPet = data and data.isPet or false
        print("[BattleScene] player_turn event: unit=" .. ptUnit .. " isPet=" .. tostring(ptIsPet) .. " autoBattle_=" .. tostring(autoBattle_))
        actionMode_ = "main"
        selectedSkill_ = nil
        skillPanelOpen_ = false
        -- 启动/重置15秒倒计时
        turnTimer_ = TURN_TIMEOUT
        turnTimerActive_ = true
        if refs_.turnTimerLabel then
            refs_.turnTimerLabel:SetText(tostring(math.ceil(TURN_TIMEOUT)) .. "s")
            refs_.turnTimerLabel:SetStyle({ fontColor = GOLD_UI.LIGHT })
        end
        -- 重置战场横幅倒计时
        if refs_.battleTimerLabel then
            refs_.battleTimerLabel:SetText(tostring(math.ceil(TURN_TIMEOUT)))
            refs_.battleTimerLabel:SetStyle({ fontColor = {255, 240, 180, 255},
                textShadow = { offsetX = 0, offsetY = 0, blur = 8, color = {255, 200, 60, 180} } })
        end
        if refs_.battleTimerUnit then
            refs_.battleTimerUnit:SetStyle({ fontColor = {255, 220, 140, 180} })
        end
        BattleScene.RefreshActionPanel()
        BattleScene.RefreshAllUnits()
        BattleScene.AppendLogFromManager()
        -- 自动战斗回合扣减
        if autoBattle_ and autoBattlePersist_ then
            autoBattleRoundsLeft_ = autoBattleRoundsLeft_ - 1
            BattleScene.UpdateAutoBattleLabel()
            if autoBattleRoundsLeft_ <= 0 then
                -- 30回合用完，关闭自动
                autoBattle_ = false
                autoBattlePersist_ = false
                autoBattleRoundsLeft_ = 0
                BattleScene.UpdateAutoBattleLabel()
                BattleScene.RefreshActionPanel()
                UI.Toast.Show("自动战斗已结束（30回合）", { variant = "info", duration = 2 })
            end
        end
        if autoBattle_ then
            BattleScene.AutoAction()
        end

    elseif eventType == "mp_insufficient" then
        UI.Toast.Show("法力不足！", { variant = "warning", duration = 2 })
        actionMode_ = "main"
        skillPanelOpen_ = false
        BattleScene.RefreshActionPanel()
        if autoBattle_ then
            BattleScene.AutoAction()
        end

    elseif eventType == "action_stunned" then
        -- 眩晕：显示提示，短暂延迟后自动继续
        local unitName = data and data.actor and data.actor.name or "???"
        UI.Toast.Show(unitName .. " 眩晕中，无法行动", { variant = "warning", duration = 1 })
        BattleScene.RefreshAllUnits()
        BattleScene.AppendLogFromManager()
        stunSkipTimer_ = STUN_SKIP_DELAY
        print("[BattleScene] Stun skip scheduled for: " .. unitName)

    elseif eventType == "action_capture" then
        -- 捕捉结果：屏幕中央大字提示
        BattleScene.RefreshAllUnits()
        BattleScene.AppendLogFromManager()
        local targetName = data and data.target and data.target.name or "怪物"
        if data and data.success then
            BattleScene.ShowCenterCaption("捕捉成功！\n获得宠物: " .. targetName, {80, 255, 80, 255})
        else
            local msg = data and data.msg or "捕捉失败"
            BattleScene.ShowCenterCaption(msg, {255, 100, 80, 255})
        end
        -- 捕捉不走动画队列，需要手动推进战斗（延迟0.5秒让玩家看到提示）
        captureContTimer_ = 0.5

    elseif eventType == "action_revive" then
        -- 复活结果：刷新面板 + 中央大字提示
        BattleScene.RefreshAllUnits()
        BattleScene.AppendLogFromManager()
        local targetName = data and data.target and data.target.name or "队友"
        local healHp = data and data.heal or 0
        BattleScene.ShowCenterCaption("复活成功！\n" .. targetName .. " 恢复" .. healHp .. "HP", {120, 255, 200, 255})

    elseif eventType == "action_attack" or eventType == "action_skill"
        or eventType == "action_heal" or eventType == "action_buff"
        or eventType == "action_defend" then
        local eventData = { eventType = eventType, data = data }
        if #animQueue_ > 0 and isAnimating_ == false then
            local lastBatch = animQueue_[#animQueue_]
            if lastBatch and lastBatch[1] and lastBatch[1].data and data
                and lastBatch[1].data.actor and data.actor
                and lastBatch[1].data.actor.id == data.actor.id then
                table.insert(lastBatch, eventData)
                return
            end
        end
        table.insert(animQueue_, { eventData })
    end
end

function BattleScene.OnBattleFinish(isVictory, rewards)
    if not root_ then return end
    BattleScene.RefreshAllUnits()
    BattleScene.AppendLogFromManager()
    BattleScene.ShowResultModal(isVictory, rewards)
end

-- ============================================================================
-- 构建 UI（问道风格·阵型站位布局）
-- ============================================================================

function BattleScene.BuildUI()
    local battle = BattleManager.GetBattle()
    if not battle then return end

    refs_.logLabels = {}
    refs_.lastLogCount = 0

    -- 底部横向操作栏（替代右侧竖排面板，触控区域大幅增大）
    refs_.actionContainer = UI.Panel {
        flex = 1, flexBasis = 0,
        flexDirection = "row",
        justifyContent = "center",
        alignItems = "center",
        gap = 10,
    }

    refs_.bottomActionBar = UI.Panel {
        width = "100%",
        height = 50,
        flexDirection = "row",
        alignItems = "center",
        paddingHorizontal = 5,
        gap = 3,
        backgroundColor = {40, 30, 18, 255},
        borderTopWidth = 1.5,
        borderTopColor = GOLD_UI.BORDER_DK,
        boxShadow = {
            { x = 0, y = -2, blur = 6, spread = 0, color = {0, 0, 0, 60} },
        },
        children = {
            refs_.actionContainer,
        },
    }

    BattleScene.FillMainActions()

    -- 自动战斗剩余回合标签（横幅右侧，倒计时圆圈旁边）
    -- 必须在 CreateBattlefield 之前创建，因为横幅会引用它
    autoBattleLabel_ = UI.Label {
        text = "",
        fontSize = 11,
        fontColor = {255, 220, 100, 230},
        fontWeight = "bold",
        textAlign = "center",
        marginLeft = 6,
        textShadow = { offsetX = 0, offsetY = 1, blur = 4, color = {0, 0, 0, 200} },
    }

    root_ = UI.Panel {
        width = "100%", height = "100%",
        flexDirection = "column",
        backgroundColor = {25, 30, 35, 255},
        children = {
            -- 顶部: 金色头像 + HP/MP 信息栏
            BattleScene.CreateTopBar(),
            -- 中间: 战场（背景 + absolute 站位角色精灵）
            BattleScene.CreateBattlefield(battle),
            -- 底部日志条（放在操作栏上面，紧贴战场）
            BattleScene.CreateBottomLogBar(),
            -- 底部操作栏（最底部，流式布局）
            refs_.bottomActionBar,
        },
    }

    UI.SetRoot(root_, true)
    BattleScene.UpdateAutoBattleLabel()
end

-- 更新自动战斗剩余回合标签
function BattleScene.UpdateAutoBattleLabel()
    if not autoBattleLabel_ then return end
    if autoBattle_ and autoBattlePersist_ and autoBattleRoundsLeft_ > 0 then
        autoBattleLabel_:SetText("自动\n" .. autoBattleRoundsLeft_)
        autoBattleLabel_:SetStyle({ fontColor = {255, 220, 100, 230} })
    else
        autoBattleLabel_:SetText("")
    end
end

-- ============================================================================
-- 顶部信息栏（精简水墨风）
-- ============================================================================

function BattleScene.CreateTopBar()
    local battle = BattleManager.GetBattle()
    local playerUnit = nil
    if battle then
        for _, u in ipairs(battle.playerTeam) do
            if u.isPlayer and not u.isPet then playerUnit = u; break end
        end
    end

    local hpRatio = playerUnit and playerUnit.maxHp > 0 and (playerUnit.hp / playerUnit.maxHp) or 1
    local mpRatio = playerUnit and playerUnit.maxMp > 0 and (playerUnit.mp / playerUnit.maxMp) or 1
    local avatarPath = UNIT_AVATARS.player
    local nameText = playerUnit and (playerUnit.name .. " Lv." .. (playerUnit.level or 1)) or "???"

    refs_.roundLabel = UI.Label {
        text = "第 1 回合",
        fontSize = 10,
        fontColor = {220, 200, 160, 200},
        fontWeight = "bold",
        textAlign = "center",
        textShadow = { offsetX = 0, offsetY = 1, blur = 2, color = {0, 0, 0, 200} },
    }

    refs_.turnTimerLabel = UI.Label {
        text = "15s",
        fontSize = 18,
        fontColor = GOLD_UI.LIGHT,
        fontWeight = "bold",
        textAlign = "center",
        textShadow = { offsetX = 0, offsetY = 1, blur = 3, color = {0, 0, 0, 220} },
    }

    refs_.topHpBar = UI.ProgressBar {
        value = hpRatio, max = 1,
        height = 14, width = "100%",
        fillColor = {195, 40, 30, 255},
        backgroundColor = {50, 20, 18, 200},
        borderRadius = 3,
        borderWidth = 1,
        borderColor = GOLD_UI.BORDER_DK,
    }
    refs_.topHpText = UI.Label {
        text = playerUnit and (playerUnit.hp .. "/" .. playerUnit.maxHp) or "",
        fontSize = 9, fontColor = {255, 230, 200, 220}, fontWeight = "bold",
        position = "absolute", top = 1, left = 0, right = 0,
        textAlign = "center", pointerEvents = "none",
        textShadow = { offsetX = 0, offsetY = 1, blur = 2, color = {0, 0, 0, 220} },
    }

    refs_.topMpBar = UI.ProgressBar {
        value = mpRatio, max = 1,
        height = 11, width = "100%",
        fillColor = {45, 100, 200, 255},
        backgroundColor = {20, 30, 55, 200},
        borderRadius = 3,
        borderWidth = 1,
        borderColor = GOLD_UI.BORDER_DK,
    }
    refs_.topMpText = UI.Label {
        text = playerUnit and (playerUnit.mp .. "/" .. playerUnit.maxMp) or "",
        fontSize = 8, fontColor = {200, 220, 255, 220}, fontWeight = "bold",
        position = "absolute", top = 0, left = 0, right = 0,
        textAlign = "center", pointerEvents = "none",
        textShadow = { offsetX = 0, offsetY = 1, blur = 2, color = {0, 0, 0, 220} },
    }

    return UI.Panel {
        width = "100%", height = 56,
        flexDirection = "row",
        alignItems = "center",
        backgroundColor = GOLD_UI.BG_DARK,
        paddingHorizontal = 6, paddingVertical = 3,
        borderBottomWidth = 2,
        borderBottomColor = GOLD_UI.BORDER_DK,
        boxShadow = { { x = 0, y = 2, blur = 8, spread = 0, color = {0, 0, 0, 120} } },
        children = {
            -- 金色圆形头像框
            UI.Panel {
                width = 44, height = 44,
                borderRadius = 22,
                borderWidth = 2.5,
                borderColor = GOLD_UI.BORDER,
                backgroundColor = {40, 30, 20, 255},
                overflow = "hidden",
                justifyContent = "center", alignItems = "center",
                boxShadow = {
                    { x = 0, y = 0, blur = 8, spread = 2, color = {GOLD_UI.BORDER[1], GOLD_UI.BORDER[2], GOLD_UI.BORDER[3], 50} },
                    { x = 0, y = 2, blur = 4, spread = 0, color = {0, 0, 0, 120} },
                },
                children = {
                    UI.Panel {
                        width = 38, height = 38, borderRadius = 19,
                        backgroundImage = avatarPath,
                        backgroundSize = "cover",
                    },
                },
            },
            -- HP / MP 条区域 + 回合数
            UI.Panel {
                flex = 1, flexShrink = 1,
                marginLeft = 8, gap = 2,
                children = {
                    UI.Label {
                        text = nameText, fontSize = 12,
                        fontColor = GOLD_UI.TEXT, fontWeight = "bold",
                        textShadow = { offsetX = 0, offsetY = 1, blur = 2, color = {0, 0, 0, 150} },
                    },
                    UI.Panel { width = "100%", children = { refs_.topHpBar, refs_.topHpText } },
                    UI.Panel { width = "100%", children = { refs_.topMpBar, refs_.topMpText } },
                },
            },
            -- 倒计时已移至战场横幅区域
        },
    }
end

-- ============================================================================
-- 战场主体（全屏背景 + absolute 定位角色精灵）
-- ============================================================================

function BattleScene.CreateBattlefield(battle)
    -- 角色精灵容器（通过 absolute 定位放在背景上）
    local spriteWidgets = {}

    -- ---- 己方单位分类 ----
    refs_.playerPanels = {}
    local playerUnits = {}
    local petUnits = {}

    for i, unit in ipairs(battle.playerTeam) do
        if unit.isPet then
            table.insert(petUnits, { unit = unit, idx = i })
        else
            table.insert(playerUnits, { unit = unit, idx = i })
        end
    end

    -- ---- 敌方单位 ----
    refs_.enemyPanels = {}

    -- ============================================================
    -- 渲染层级：宠物先添加（底层），角色后添加（上层覆盖宠物）
    -- ============================================================

    -- 居中偏移：少于5人时取中间槽位
    local function calcSlotOffset(unitCount, totalSlots)
        return math.floor((totalSlots - unitCount) / 2)
    end

    local petOffset = calcSlotOffset(#petUnits, #PLAYER_PET_POSITIONS)
    local charOffset = calcSlotOffset(#playerUnits, #PLAYER_CHAR_POSITIONS)
    local enemyOffset = calcSlotOffset(#battle.enemyTeam, #ENEMY_POSITIONS)

    -- 第 1 层：己方宠物（底层）
    for petIdx, info in ipairs(petUnits) do
        local slot = math.min(petIdx + petOffset, #PLAYER_PET_POSITIONS)
        local pos = PLAYER_PET_POSITIONS[slot]
        local panel = BattleScene.CreateUnitSprite(info.unit, info.idx, true, pos, true)
        refs_.playerPanels[info.idx] = panel
        table.insert(spriteWidgets, panel.root)
    end

    -- 第 2 层：敌方单位（居中）
    for i, enemy in ipairs(battle.enemyTeam) do
        local slot = math.min(i + enemyOffset, #ENEMY_POSITIONS)
        local pos = ENEMY_POSITIONS[slot]
        local panel = BattleScene.CreateUnitSprite(enemy, i, false, pos, false)
        refs_.enemyPanels[i] = panel
        table.insert(spriteWidgets, panel.root)
    end

    -- 第 3 层：己方角色（上层，覆盖在宠物之上，居中）
    for charIdx, info in ipairs(playerUnits) do
        local slot = math.min(charIdx + charOffset, #PLAYER_CHAR_POSITIONS)
        local pos = PLAYER_CHAR_POSITIONS[slot]
        local panel = BattleScene.CreateUnitSprite(info.unit, info.idx, true, pos, false)
        refs_.playerPanels[info.idx] = panel
        table.insert(spriteWidgets, panel.root)
    end

    -- 祥云装饰角落
    local cloudDecor = function(corner)
        local style = {
            position = "absolute",
            width = 80, height = 80,
            pointerEvents = "none",
        }
        if corner == "tl" then
            style.top = 0; style.left = 0
        elseif corner == "tr" then
            style.top = 0; style.right = 0
        elseif corner == "bl" then
            style.bottom = 0; style.left = 0
        elseif corner == "br" then
            style.bottom = 0; style.right = 0
        end
        -- 用半透明渐变面板模拟祥云角
        style.backgroundColor = {180, 200, 190, 20}
        style.borderRadius = 40
        return UI.Panel(style)
    end

    -- 手动构建 children 数组（避免 table.unpack 不在末尾只展开第一个的陷阱）
    local fieldChildren = {
        -- 祥云装饰（四角）
        cloudDecor("tl"),
        cloudDecor("tr"),
        cloudDecor("bl"),
        cloudDecor("br"),
        -- 半透明水墨雾气层
        UI.Panel {
            position = "absolute",
            top = 0, left = 0, right = 0, bottom = 0,
            backgroundColor = {160, 190, 175, 15},
            pointerEvents = "none",
        },
    }
    -- 逐个添加角色精灵
    for _, w in ipairs(spriteWidgets) do
        table.insert(fieldChildren, w)
    end

    -- 回合提示横幅（战场中央上方，absolute 定位）
    refs_.battleRoundBanner = UI.Label {
        text = "第 " .. BattleManager.GetRound() .. " 回合",
        fontSize = 16,
        fontColor = {255, 230, 160, 255},
        fontWeight = "bold",
        textAlign = "center",
        textShadow = { offsetX = 0, offsetY = 1, blur = 4, color = {0, 0, 0, 220} },
    }
    refs_.battleActionHint = UI.Label {
        text = "",
        fontSize = 11,
        fontColor = {255, 255, 200, 180},
        fontWeight = "bold",
        textAlign = "center",
        textShadow = { offsetX = 0, offsetY = 1, blur = 3, color = {0, 0, 0, 200} },
    }
    -- 倒计时大号数字（移到横幅右侧）
    refs_.battleTimerLabel = UI.Label {
        text = tostring(math.ceil(TURN_TIMEOUT)),
        fontSize = 26,
        fontColor = {255, 240, 180, 255},
        fontWeight = "bold",
        textAlign = "center",
        textShadow = {
            offsetX = 0, offsetY = 0, blur = 8, color = {255, 200, 60, 180},
        },
    }
    refs_.battleTimerUnit = UI.Label {
        text = "s",
        fontSize = 12,
        fontColor = {255, 220, 140, 180},
        fontWeight = "bold",
        textShadow = { offsetX = 0, offsetY = 1, blur = 2, color = {0, 0, 0, 150} },
    }
    table.insert(fieldChildren, UI.Panel {
        position = "absolute",
        top = 4, left = "10%", right = "10%",
        flexDirection = "row",
        alignItems = "center",
        justifyContent = "center",
        paddingVertical = 5,
        paddingHorizontal = 10,
        backgroundColor = {10, 6, 2, 160},
        borderRadius = 16,
        borderWidth = 1.5,
        borderColor = {200, 160, 60, 100},
        pointerEvents = "none",
        boxShadow = {
            { x = 0, y = 2, blur = 12, spread = 0, color = {0, 0, 0, 100} },
            { x = 0, y = 0, blur = 8, spread = 2, color = {180, 140, 40, 25} },
        },
        gap = 0,
        children = {
            -- 左侧：回合+提示
            UI.Panel {
                flex = 1,
                alignItems = "center",
                gap = 1,
                children = {
                    refs_.battleRoundBanner,
                    refs_.battleActionHint,
                },
            },
            -- 中间：倒计时圆圈
            UI.Panel {
                width = 52, height = 52,
                borderRadius = 26,
                backgroundColor = {30, 18, 8, 200},
                borderWidth = 2,
                borderColor = {200, 160, 60, 150},
                justifyContent = "center",
                alignItems = "center",
                boxShadow = {
                    { x = 0, y = 0, blur = 12, spread = 2, color = {200, 160, 50, 60} },
                },
                children = {
                    UI.Panel {
                        flexDirection = "row",
                        alignItems = "baseline",
                        children = {
                            refs_.battleTimerLabel,
                            refs_.battleTimerUnit,
                        },
                    },
                },
            },
            -- 右侧：自动战斗剩余回合
            autoBattleLabel_,
        },
    })

    -- ★ bottomActionBar 和 logOverlay 已移到 root_ 的 column 流式布局中
    --   不再放在 battlefieldContainer 内部，避免 absolute 定位在手机上触控失灵

    refs_.battlefieldContainer = UI.Panel {
        width = "100%",
        flex = 1, flexBasis = 0,
        overflow = "visible",
        -- 水墨山水背景
        backgroundImage = BATTLE_BG,
        backgroundSize = "cover",
        children = fieldChildren,
    }

    return refs_.battlefieldContainer
end

-- ============================================================================
-- 角色精灵（问道风格：大头像 + 光圈底座 + 小名牌，去掉卡片感）
-- ============================================================================

function BattleScene.CreateUnitSprite(unit, idx, isPlayerSide, pos, isPet)
    local elemInfo = ElementConfig.GetElement(unit.element)
    local elemColor = elemInfo and elemInfo.color or {120, 180, 160, 255}

    -- 精灵大小（大头像风格）
    local spriteSize = isPet and SPRITE_SIZE_PET or SPRITE_SIZE_NORMAL
    -- BOSS 用更大尺寸
    if not isPlayerSide and not isPet and unit.level and unit.level >= 15 then
        spriteSize = SPRITE_SIZE_BOSS
    end

    -- 获取头像路径（男金角色使用帧动画，此处先设为第一帧）
    local avatarPath = nil
    local useFrameAnim = false
    local animSet = getUnitAnimSet(unit)
    if animSet then
        useFrameAnim = true
        avatarPath = getFramePath(animSet.idle, 1)
    elseif unit.isPet and unit.templateId then
        avatarPath = UNIT_AVATARS[unit.templateId]
    elseif unit.isPlayer then
        avatarPath = UNIT_AVATARS.player
    elseif unit.templateId then
        avatarPath = UNIT_AVATARS[unit.templateId]
    end

    -- HP比例
    local hpRatio = unit.maxHp > 0 and (unit.hp / unit.maxHp) or 0
    local mpRatio = unit.maxMp > 0 and (unit.mp / unit.maxMp) or 0

    -- ---- 角色大头像（无边框，自然融入场景）----
    local avatarFallback = {}
    if not avatarPath then
        table.insert(avatarFallback, UI.Label {
            text = string.sub(unit.name, 1, 3),
            fontSize = isPet and 20 or 26,
            fontColor = C.TEXT_WHITE,
            fontWeight = "bold",
            textShadow = { offsetX = 0, offsetY = 2, blur = 4, color = {0, 0, 0, 220} },
        })
    end

    local avatarPanel
    if useFrameAnim then
        -- 帧动画角色显示尺寸
        local frameW, frameH
        if animSet.imgRatio then
            -- 宠物/怪物：按实际图片比例适度缩放（素材原图较小，不宜过度放大）
            local maxDim = isPet and (spriteSize * 1.2) or (spriteSize * 1.0)
            local imgRatio = animSet.imgRatio  -- w/h
            if imgRatio >= 1 then
                frameW = maxDim
                frameH = maxDim / imgRatio
            else
                frameH = maxDim
                frameW = maxDim * imgRatio
            end
            -- 确保最小宽度不太窄
            if frameW < spriteSize * 0.5 then
                frameW = spriteSize * 0.5
                frameH = frameW / imgRatio
            end
        else
            -- 玩家角色：按帧图比例（720x960=3:4）放大显示
            frameH = spriteSize * 1.6
            frameW = frameH * 0.75
        end
        avatarPanel = UI.Panel {
            width = frameW, height = frameH,
            borderRadius = 0,
            backgroundImage = avatarPath,
            backgroundSize = animSet.imgRatio and "contain" or "cover",
            alignSelf = "center",
        }
    else
        avatarPanel = UI.Panel {
            width = spriteSize, height = spriteSize,
            borderRadius = 8,
            backgroundColor = avatarPath and {0, 0, 0, 0} or {40, 55, 50, 180},
            backgroundImage = avatarPath,
            backgroundSize = "cover",
            justifyContent = "center",
            alignItems = "center",
            alignSelf = "center",
            overflow = "hidden",
            -- 大头像不要粗边框，只加柔和阴影
            boxShadow = {
                { x = 0, y = 4, blur = 12, spread = 2, color = {0, 0, 0, 100} },
                { x = 0, y = 0, blur = 16, spread = 4, color = {elemColor[1], elemColor[2], elemColor[3], 25} },
            },
            children = avatarFallback,
        }
    end

    -- ---- 极简HP细条（头像底部叠加，半透明）----
    local hpBarW = spriteSize - 16
    local hpBar = UI.ProgressBar {
        value = hpRatio,
        max = 1,
        height = 4,
        width = hpBarW,
        fillColor = hpRatio > 0.3 and {60, 220, 100, 230} or {240, 50, 40, 230},
        backgroundColor = {0, 0, 0, 100},
        borderRadius = 2,
        transition = "value 0.3s easeOut",
    }

    -- ---- MP细条（更窄，紧跟HP条）----
    local mpBar = UI.ProgressBar {
        value = mpRatio,
        max = 1,
        height = 3,
        width = hpBarW,
        fillColor = {70, 130, 230, 220},
        backgroundColor = {0, 0, 0, 80},
        borderRadius = 2,
        transition = "value 0.3s easeOut",
    }

    -- HP文本（隐藏，仅数据用）
    local hpText = UI.Label {
        text = unit.hp .. "/" .. unit.maxHp,
        fontSize = 1,
        fontColor = {0, 0, 0, 0},
    }

    -- ---- 名牌（极简小标签，无背景面板）----
    local nameLabel = UI.Label {
        text = unit.name,
        fontSize = 11,
        fontColor = {240, 240, 230, 255},
        fontWeight = "bold",
        textAlign = "center",
        alignSelf = "center",
        textShadow = { offsetX = 0, offsetY = 1, blur = 3, color = {0, 0, 0, 250} },
    }

    -- ---- Buff图标区 ----
    local buffPanel = UI.Panel {
        flexDirection = "row",
        flexWrap = "wrap",
        gap = 2,
        justifyContent = "center",
        alignSelf = "center",
        height = 14,
        overflow = "hidden",
    }

    -- ---- 点击处理 ----
    -- 注意：只在 target 模式下敌方可点击，其余时候精灵不拦截触控
    -- 通过 pointerEvents = "box-none" 让触摸穿透到下层（如右侧操作面板）
    local onClickFn = nil
    local spritePointerEvents = "box-none"
    if not isPlayerSide then
        onClickFn = function(self)
            -- ★ 统一防抖（防止手机触控双发导致 target→main 连锁提交）
            local now = time:GetElapsedTime()
            if now - btnClickGuardTime_ < 0.3 then return end
            btnClickGuardTime_ = now

            if actionMode_ == "target" then
                if selectedTarget_ == idx then
                    -- 再次点击同一目标 → 确认执行
                    BattleScene.ConfirmTargetAction()
                else
                    -- 首次点击 → 选中高亮
                    selectedTarget_ = idx
                    BattleScene.HighlightSelectedTarget(idx)
                end
            elseif actionMode_ == "capture" then
                if selectedTarget_ == idx then
                    BattleScene.ConfirmTargetAction()
                else
                    selectedTarget_ = idx
                    BattleScene.HighlightSelectedTarget(idx)
                end
            elseif actionMode_ == "main" and BattleManager.IsPlayerTurn() and not isAnimating_ then
                -- 主操作模式下点击敌方 → 直接普通攻击该敌方
                if actionSubmittedThisFrame_ then return end
                actionSubmittedThisFrame_ = true
                selectedTarget_ = idx
                selectedSkill_ = nil
                skillPanelOpen_ = false
                BattleScene.HideActionButtons()
                BattleManager.ExecutePlayerAction({ type = "attack", targetIdx = idx })
                actionMode_ = "main"
            end
        end
        spritePointerEvents = "auto"
    end

    -- ---- 组装精灵容器（absolute 定位到战场位置）----
    -- 布局从上到下：大头像 → HP/MP条 → 光圈 → 名牌
    local rootWidth
    if useFrameAnim then
        if animSet.imgRatio then
            -- 宠物/怪物帧动画：根据实际计算的 avatarPanel 宽度
            local maxDim = isPet and (spriteSize * 1.2) or (spriteSize * 1.0)
            local imgRatio = animSet.imgRatio
            local fw = imgRatio >= 1 and maxDim or (maxDim * imgRatio)
            if fw < spriteSize * 0.5 then fw = spriteSize * 0.5 end
            rootWidth = fw + 16
        else
            rootWidth = spriteSize * 1.6 * 0.75 + 16
        end
    else
        rootWidth = spriteSize + 16
    end
    local spriteRoot = UI.Panel {
        position = "absolute",
        left = pos.left .. "%",
        top = pos.top .. "%",
        width = rootWidth,
        overflow = "visible",
        alignItems = "center",
        gap = 0,
        pointerEvents = spritePointerEvents,
        onClick = onClickFn,
        children = {
            -- HP/MP 细条（人物头顶）
            UI.Panel {
                alignItems = "center",
                gap = 1,
                marginBottom = -2,
                children = { hpBar, mpBar },
            },
            -- 大头像
            avatarPanel,
            -- 小名牌
            nameLabel,
            -- Buff
            buffPanel,
            -- 隐藏HP文本（供刷新用）
            hpText,
        },
    }

    -- 帧动画角色：存储动画集引用，并启动待机循环
    if useFrameAnim and animSet then
        avatarPanel._animSet = animSet
        setFrameAnimIdle(avatarPanel)
    end

    return {
        root      = spriteRoot,
        nameLabel = nameLabel,
        hpBar     = hpBar,
        hpText    = hpText,
        mpBar     = mpBar,
        buffPanel = buffPanel,
        avatarPanel = avatarPanel,
        glowPanel = nil,
        unit      = unit,
        isPlayerSide = isPlayerSide,
        useFrameAnim = useFrameAnim,
        origPos   = pos,  -- 记录原始阵位（用于冲击动画还原）
    }
end

-- ============================================================================
-- 底部日志栏（金色边框战斗信息条，absolute 覆盖在战场底部）
-- ============================================================================

function BattleScene.CreateBottomLogBar()
    refs_.logContainer = UI.Panel {
        width = "100%",
        gap = 1,
        paddingHorizontal = 8,
        paddingVertical = 2,
    }

    refs_.logOverlay = UI.Panel {
        width = "100%",
        height = 46,
        backgroundColor = GOLD_UI.BG_DARK,
        borderTopWidth = 2,
        borderTopColor = GOLD_UI.BORDER,
        overflow = "hidden",
        paddingVertical = 3,
        paddingHorizontal = 4,
        pointerEvents = "box-none",
        boxShadow = {
            { x = 0, y = -2, blur = 8, spread = 0, color = {0, 0, 0, 100} },
            { x = 0, y = -1, blur = 6, spread = 0, color = {GOLD_UI.BORDER[1], GOLD_UI.BORDER[2], GOLD_UI.BORDER[3], 30} },
        },
        children = {
            refs_.logContainer,
        },
    }

    return refs_.logOverlay
end

-- ============================================================================
-- 操作面板（主操作 / 选目标）
-- ============================================================================

function BattleScene.FillMainActions()
    if not refs_.actionContainer then
        print("[DEBUG-BTN] FillMainActions: actionContainer is nil!")
        return
    end
    refs_.actionContainer:RemoveAllChildren()

    local isPlayerTurn = BattleManager.IsPlayerTurn()
    local currentUnit = BattleManager.GetCurrentUnit()
    print("[DEBUG-BTN] FillMainActions: isPlayerTurn=" .. tostring(isPlayerTurn)
        .. " unit=" .. (currentUnit and currentUnit.name or "nil")
        .. " isPet=" .. (currentUnit and tostring(currentUnit.isPet) or "nil"))

    if not isPlayerTurn then
        -- 非玩家回合：取消敌人发光
        BattleScene.ResetEnemyHighlight()
        -- 非玩家回合（战斗执行中）：只显示"战斗中"提示 + 自动按钮
        refs_.actionContainer:AddChild(UI.Panel {
            flex = 1, flexBasis = 0,
            height = 40,
            justifyContent = "center",
            alignItems = "center",
            children = {
                UI.Label {
                    text = "战斗中",
                    fontSize = 12,
                    fontColor = {180, 160, 120, 180},
                    textAlign = "center",
                },
            },
        })
        -- 保留自动战斗按钮
        local autoBg = autoBattle_ and GOLD_UI.BTN_ACTIVE or GOLD_UI.BTN_BG
        local autoBtn = BattleScene.CreateActionIcon(
            "自动", autoBg, nil,
            function()
                autoBattle_ = not autoBattle_
                if autoBattle_ then
                    autoBattlePersist_ = true
                    autoBattleRoundsLeft_ = AUTO_BATTLE_MAX_ROUNDS
                else
                    autoBattlePersist_ = false
                    autoBattleRoundsLeft_ = 0
                end
                BattleScene.UpdateAutoBattleLabel()
                BattleScene.RefreshActionPanel()
                if autoBattle_ and BattleManager.IsPlayerTurn() and not isAnimating_ then
                    BattleScene.AutoAction()
                end
            end
        )
        autoBtnRef_ = autoBtn
        refs_.actionContainer:AddChild(autoBtn)
        return
    end

    -- 横向按钮：法术、背包、防御、逃跑、自动（去掉"攻击"，点敌方直接攻击）

    -- 法术
    print("[DEBUG-BTN] Adding 法术 button to actionContainer")
    refs_.actionContainer:AddChild(BattleScene.CreateActionIcon(
        "法术", GOLD_UI.BTN_BG, nil,
        function()
            print("[DEBUG-BTN] 法术 callback entered, skillPanelOpen_=" .. tostring(skillPanelOpen_))
            BattleScene.HideBagPanel()
            skillPanelOpen_ = not skillPanelOpen_
            if skillPanelOpen_ then
                BattleScene.ShowSkillPanel()
            else
                BattleScene.HideSkillPanel()
            end
        end
    ))

    -- 背包
    print("[DEBUG-BTN] Adding 背包 button to actionContainer")
    refs_.actionContainer:AddChild(BattleScene.CreateActionIcon(
        "背包", GOLD_UI.BTN_BG, nil,
        function()
            print("[DEBUG-BTN] 背包 callback entered")
            skillPanelOpen_ = false
            BattleScene.HideSkillPanel()
            BattleScene.ShowBagPanel()
        end
    ))

    -- 防御
    refs_.actionContainer:AddChild(BattleScene.CreateActionIcon(
        "防御", GOLD_UI.BTN_BG, nil,
        function()
            skillPanelOpen_ = false
            actionSubmittedThisFrame_ = true
            BattleScene.HideActionButtons()
            BattleManager.ExecutePlayerAction({ type = "defend" })
        end
    ))

    -- 逃跑
    refs_.actionContainer:AddChild(BattleScene.CreateActionIcon(
        "逃跑", GOLD_UI.BTN_BG, nil,
        function()
            skillPanelOpen_ = false
            if math.random() < 0.5 then
                UI.Toast.Show("逃跑成功！", { variant = "info", duration = 2 })
                -- 不要在这里调用 Cleanup，OnExit 会统一清理
                GameState.ChangeState("MAIN_SCENE")
            else
                UI.Toast.Show("逃跑失败！", { variant = "error", duration = 2 })
                actionSubmittedThisFrame_ = true
                BattleScene.HideActionButtons()
                BattleManager.ExecutePlayerAction({ type = "defend" })
            end
        end
    ))

    -- 自动战斗
    local autoBg = autoBattle_ and GOLD_UI.BTN_ACTIVE or GOLD_UI.BTN_BG
    local autoBtn = BattleScene.CreateActionIcon(
        "自动", autoBg, nil,
        function()
            autoBattle_ = not autoBattle_
            -- 同步持久化状态
            if autoBattle_ then
                autoBattlePersist_ = true
                autoBattleRoundsLeft_ = AUTO_BATTLE_MAX_ROUNDS
            else
                autoBattlePersist_ = false
                autoBattleRoundsLeft_ = 0
            end
            BattleScene.UpdateAutoBattleLabel()
            BattleScene.RefreshActionPanel()
            if autoBattle_ and BattleManager.IsPlayerTurn() and not isAnimating_ then
                BattleScene.AutoAction()
            end
        end
    )
    autoBtnRef_ = autoBtn
    refs_.actionContainer:AddChild(autoBtn)

    -- 捕捉按钮（只在人物回合显示，宠物回合不显示）
    if not (currentUnit and currentUnit.isPet) then do
        local captureBagIdx = nil  -- 自动寻找背包中最好的捕兽网
        local p = PlayerData.GetPlayer()
        if p and p.bag then
            local bestRate = 0
            for i, slot in ipairs(p.bag) do
                local sItem = InventoryManager.GetSlotItem(slot)
                -- 始终从模板获取 effect
                local tmpl = nil
                if sItem and sItem.id then tmpl = ItemData.GetItemTemplate(sItem.id) end
                if not tmpl and sItem and sItem.name then tmpl = ItemData.GetItemTemplateByName(sItem.name) end
                local eff = tmpl and tmpl.effect or (sItem and sItem.effect)
                if eff and eff.capture then
                    local rate = eff.captureRate or 0.3
                    if rate > bestRate then
                        bestRate = rate
                        captureBagIdx = i
                    end
                end
            end
        end
        local btnLabel = captureBagIdx and "捕捉(有网)" or "捕捉"
        refs_.actionContainer:AddChild(BattleScene.CreateActionIcon(
            btnLabel, {100, 180, 80, 255}, nil,
            function()
                skillPanelOpen_ = false
                BattleScene.HideSkillPanel()
                BattleScene.HideBagPanel()
                -- 进入捕捉选目标模式
                actionMode_ = "capture"
                captureBagIndex_ = captureBagIdx  -- nil表示徒手捕捉
                BattleScene.RefreshActionPanel()
            end
        ))
    end end

    -- 玩家回合开始：所有存活敌人发柔和光，提示可攻击
    BattleScene.HighlightAllEnemies()
end

--- 横向操作按钮（问道风格：金色圆角按钮 + 文字，适配底部横栏）
function BattleScene.CreateActionIcon(text, bgColor, _size, onClick)
    print("[DEBUG-BTN] CreateActionIcon: '" .. text .. "' onClick=" .. tostring(onClick ~= nil))
    return UI.Panel {
        flex = 1, flexBasis = 0,
        height = 36,
        minWidth = 44,
        borderRadius = 6,
        backgroundColor = bgColor,
        borderWidth = 1.5,
        borderColor = GOLD_UI.BORDER,
        justifyContent = "center",
        alignItems = "center",
        boxShadow = {
            { x = 0, y = 1, blur = 4, spread = 0, color = {0, 0, 0, 100} },
        },
        onClick = function(self)
            -- 防抖：同一次触控产生的重复回调间隔 < 0.3s，忽略第二次
            local now = time:GetElapsedTime()
            if now - btnClickGuardTime_ < 0.3 then
                print("[DEBUG-BTN] onClick BLOCKED (debounce): '" .. text .. "' dt=" .. string.format("%.3f", now - btnClickGuardTime_))
                return
            end
            btnClickGuardTime_ = now
            print("[DEBUG-BTN] onClick fired: '" .. text .. "'")
            if onClick then onClick() end
        end,
        children = {
            UI.Label {
                text = text,
                fontSize = 13,
                fontColor = GOLD_UI.TEXT,
                fontWeight = "bold",
                textAlign = "center",
                pointerEvents = "none",
                textShadow = { offsetX = 0, offsetY = 1, blur = 2, color = {0, 0, 0, 200} },
            },
        },
    }
end

function BattleScene.FillTargetActions()
    if not refs_.actionContainer then return end
    refs_.actionContainer:RemoveAllChildren()

    refs_.actionContainer:AddChild(BattleScene.CreateActionIcon(
        "取消", GOLD_UI.BTN_BG, nil,
        function()
            actionMode_ = "main"
            selectedSkill_ = nil
            captureBagIndex_ = nil
            BattleScene.RefreshActionPanel()
            BattleScene.ResetEnemyHighlight()
        end
    ))

    -- 确认按钮（target/capture 都有）
    local confirmLabel = actionMode_ == "capture" and "确认捕捉" or "确认攻击"
    local confirmColor = actionMode_ == "capture" and {100, 180, 80, 255} or {220, 160, 60, 255}
    refs_.actionContainer:AddChild(BattleScene.CreateActionIcon(
        confirmLabel, confirmColor, nil,
        function()
            BattleScene.ConfirmTargetAction()
        end
    ))

    -- 默认选中第一个活着的敌人并高亮
    local battle = BattleManager.GetBattle()
    if battle then
        local foundDefault = false
        for i, enemy in ipairs(battle.enemyTeam) do
            if enemy and enemy.alive then
                if not foundDefault then
                    selectedTarget_ = i
                    foundDefault = true
                end
            end
        end
        BattleScene.HighlightSelectedTarget(selectedTarget_)
    end
end

--- 屏幕中央大字提示（捕捉结果等），2秒后自动消失
function BattleScene.ShowCenterCaption(text, color)
    if not root_ then return end
    -- 移除旧的
    if refs_.centerCaption then
        refs_.centerCaption:Remove()
        refs_.centerCaption = nil
    end
    local caption = UI.Panel {
        position = "absolute",
        top = "35%",
        left = "10%",
        right = "10%",
        justifyContent = "center",
        alignItems = "center",
        backgroundColor = {0, 0, 0, 180},
        borderRadius = 16,
        borderWidth = 2,
        borderColor = color or {255, 255, 255, 200},
        paddingTop = 20, paddingBottom = 20,
        paddingLeft = 24, paddingRight = 24,
        children = {
            UI.Label {
                text = text,
                fontSize = 22,
                fontColor = color or {255, 255, 255, 255},
                fontWeight = "bold",
                textAlign = "center",
                textShadow = { offsetX = 0, offsetY = 2, blur = 6, color = {0, 0, 0, 200} },
            },
        },
    }
    root_:AddChild(caption)
    refs_.centerCaption = caption
    -- 2秒后自动消失
    centerCaptionTimer_ = 2.0
end

function BattleScene.ResetEnemyHighlight()
    for _, panel in pairs(refs_.enemyPanels or {}) do
        local elemInfo = ElementConfig.GetElement(panel.unit and panel.unit.element or "")
        local ec = elemInfo and elemInfo.color or {120, 180, 160, 255}
        panel.avatarPanel:SetStyle({
            boxShadow = {
                { x = 0, y = 4, blur = 12, spread = 2, color = {0, 0, 0, 100} },
                { x = 0, y = 0, blur = 16, spread = 4, color = {ec[1], ec[2], ec[3], 25} },
            },
        })
        if panel.glowPanel then
            panel.glowPanel:SetStyle({ backgroundColor = {240, 170, 60, 50} })
        end
    end
end

--- 玩家回合开始时，所有存活敌人发柔和光，提示可攻击
function BattleScene.HighlightAllEnemies()
    local battle = BattleManager.GetBattle()
    if not battle then return end
    for i, panel in pairs(refs_.enemyPanels or {}) do
        local enemy = battle.enemyTeam[i]
        if enemy and enemy.alive then
            panel.avatarPanel:SetStyle({
                boxShadow = {
                    { x = 0, y = 0, blur = 18, spread = 6, color = {255, 200, 60, 120} },
                    { x = 0, y = 2, blur = 8, spread = 2, color = {255, 160, 30, 60} },
                },
            })
            if panel.glowPanel then
                panel.glowPanel:SetStyle({ backgroundColor = {255, 220, 80, 80} })
            end
        end
    end
end

--- 高亮选中的目标（白色强发光），其余敌方恢复普通高亮
function BattleScene.HighlightSelectedTarget(targetIdx)
    local battle = BattleManager.GetBattle()
    if not battle then return end

    for i, panel in pairs(refs_.enemyPanels or {}) do
        local enemy = battle.enemyTeam[i]
        if enemy and enemy.alive then
            if i == targetIdx then
                -- 选中目标：强烈白色发光
                panel.avatarPanel:SetStyle({
                    boxShadow = {
                        { x = 0, y = 0, blur = 24, spread = 10, color = {255, 255, 255, 200} },
                        { x = 0, y = 0, blur = 12, spread = 4, color = {255, 220, 80, 180} },
                    },
                })
                if panel.glowPanel then
                    panel.glowPanel:SetStyle({ backgroundColor = {255, 255, 255, 160} })
                end
            else
                -- 非选中：较暗的普通高亮
                local baseColor = actionMode_ == "capture" and {80, 220, 80, 60} or {255, 220, 60, 60}
                panel.avatarPanel:SetStyle({
                    boxShadow = {
                        { x = 0, y = 0, blur = 10, spread = 3, color = baseColor },
                        { x = 0, y = 2, blur = 6, spread = 1, color = {0, 0, 0, 60} },
                    },
                })
                if panel.glowPanel then
                    panel.glowPanel:SetStyle({ backgroundColor = {baseColor[1], baseColor[2], baseColor[3], 40} })
                end
            end
        end
    end
end

function BattleScene.ConfirmTargetAction()
    BattleScene.ResetEnemyHighlight()

    actionSubmittedThisFrame_ = true
    BattleScene.HideActionButtons()

    if actionMode_ == "capture" then
        if captureBagIndex_ then
            BattleManager.ExecutePlayerAction({ type = "item", bagIndex = captureBagIndex_, targetIdx = selectedTarget_ })
        else
            BattleManager.ExecutePlayerAction({ type = "capture", targetIdx = selectedTarget_ })
        end
        actionMode_ = "main"
        captureBagIndex_ = nil
        return
    end

    local action
    if selectedSkill_ then
        action = { type = "skill", skillId = selectedSkill_.id, targetIdx = selectedTarget_ }
    else
        action = { type = "attack", targetIdx = selectedTarget_ }
    end

    actionMode_ = "main"
    selectedSkill_ = nil
    skillPanelOpen_ = false
    BattleManager.ExecutePlayerAction(action)
end

-- ============================================================================
-- 技能面板（卷轴蓝白主题 - 问道手游风格）
-- ============================================================================

-- 技能面板配色（蓝白卷轴主题）
local SKILL_UI = {
    PAPER_BG   = {235, 240, 252, 252},     -- 卷轴纸面底色（浅蓝白）
    SCROLL_BAR = {90, 130, 195, 255},       -- 卷轴滚轴颜色（蓝色）
    SCROLL_CAP = {190, 165, 110, 255},      -- 滚轴两端金帽
    BORDER     = {130, 170, 220, 255},      -- 边框蓝色
    BORDER_LT  = {170, 200, 240, 200},      -- 浅蓝边框
    ICON_BG    = {55, 95, 160, 255},        -- 技能图标深蓝底
    ICON_GLOW  = {100, 190, 255, 100},      -- 技能图标发光
    TITLE_TXT  = {50, 60, 90, 255},         -- 深色标题文字
    DESC_TXT   = {80, 95, 130, 255},        -- 描述文字
    BTN_BG     = {210, 190, 140, 255},      -- 金色按钮底
    BTN_BORDER = {180, 160, 110, 255},      -- 金色按钮边框
    BTN_TXT    = {80, 60, 30, 255},         -- 按钮文字
    CLOSE_BG   = {100, 130, 180, 230},      -- 关闭按钮底
    GEM        = {210, 185, 100, 255},      -- 顶部菱形宝石
}

-- 技能元素图标配色（深色系，用于图标背景）
local SKILL_ELEM_BG = {
    GOLD  = {140, 120, 50, 255},
    WOOD  = {40, 120, 60, 255},
    WATER = {40, 90, 160, 255},
    FIRE  = {160, 70, 35, 255},
    EARTH = {130, 100, 50, 255},
}

function BattleScene.ShowSkillPanel()
    if not root_ then return end

    local unit = BattleManager.GetCurrentUnit()
    if not unit then return end

    BattleScene.HideSkillPanel()

    -- 收集可用技能
    local skills = {}
    for _, skill in ipairs(unit.skills) do
        if skill.id ~= "skill_normal_atk" and skill.id ~= "skill_defend" then
            table.insert(skills, skill)
        end
    end

    -- ---- 技能网格区 ----
    local gridChildren = {}

    for _, skill in ipairs(skills) do
        local canUse = unit.mp >= (skill.mpCost or 0) and (skill.currentCooldown or 0) <= 0
        local onCd = (skill.currentCooldown or 0) > 0
        local elemBg = SKILL_ELEM_BG[skill.element or ""] or SKILL_UI.ICON_BG
        local iconBg = canUse and elemBg or {100, 100, 110, 200}

        local iconSize = 50
        -- 使用元素图标图片
        local elemIconPath = ELEM_ICON_PATHS[skill.element or ""]
        local iconChildren = {}
        if elemIconPath then
            table.insert(iconChildren, UI.Panel {
                width = iconSize - 10, height = iconSize - 10,
                borderRadius = 6,
                backgroundImage = elemIconPath,
                backgroundSize = "cover",
                pointerEvents = "none",
                opacity = canUse and 1.0 or 0.4,
            })
        else
            table.insert(iconChildren, UI.Label {
                text = ELEM_SYMBOLS[skill.element or ""] or "术",
                fontSize = 20,
                fontColor = canUse and {220, 240, 255, 255} or {150, 150, 150, 180},
                fontWeight = "bold",
                textAlign = "center",
                pointerEvents = "none",
                textShadow = canUse and { offsetX = 0, offsetY = 1, blur = 6, color = {100, 200, 255, 150} } or nil,
            })
        end

        table.insert(gridChildren, UI.Panel {
            width = "46%",
            alignItems = "center",
            gap = 3,
            marginBottom = 6,
            paddingVertical = 8,
            paddingHorizontal = 6,
            borderRadius = 8,
            backgroundColor = canUse and {245, 248, 255, 240} or {200, 200, 210, 180},
            borderWidth = 1,
            borderColor = canUse and SKILL_UI.BORDER_LT or {150, 150, 150, 100},
            onClick = function(self)
                if not canUse then
                    if onCd then
                        UI.Toast.Show("技能冷却中", { variant = "warning", duration = 1.5 })
                    else
                        UI.Toast.Show("法力不足", { variant = "warning", duration = 1.5 })
                    end
                    return
                end
                -- 点击技能直接使用
                selectedSkill_ = skill
                skillPanelOpen_ = false
                BattleScene.HideSkillPanel()

                if skill.target == "self" or skill.target == "single_ally" or skill.target == "all_ally" then
                    actionSubmittedThisFrame_ = true
                    BattleScene.HideActionButtons()
                    BattleManager.ExecutePlayerAction({ type = "skill", skillId = skill.id, targetIdx = 1 })
                elseif skill.target == "all_enemy" then
                    actionSubmittedThisFrame_ = true
                    BattleScene.HideActionButtons()
                    BattleManager.ExecutePlayerAction({ type = "skill", skillId = skill.id, targetIdx = nil })
                else
                    -- single_enemy: 需要选目标
                    actionMode_ = "target"
                    BattleScene.RefreshActionPanel()
                end
            end,
            children = {
                -- 技能元素图标
                UI.Panel {
                    width = iconSize, height = iconSize,
                    borderRadius = 10,
                    backgroundColor = iconBg,
                    borderWidth = 2,
                    borderColor = canUse and {160, 200, 240, 200} or {120, 120, 120, 100},
                    justifyContent = "center",
                    alignItems = "center",
                    pointerEvents = "none",
                    boxShadow = canUse and {
                        { x = 0, y = 0, blur = 10, spread = 2, color = {elemBg[1], elemBg[2], elemBg[3], 50} },
                        { x = 0, y = 2, blur = 4, spread = 0, color = {0, 0, 0, 40} },
                    } or nil,
                    children = iconChildren,
                },
                -- 技能名称
                UI.Label {
                    text = skill.name,
                    fontSize = 11,
                    fontColor = canUse and SKILL_UI.TITLE_TXT or {140, 140, 150, 180},
                    fontWeight = "bold",
                    textAlign = "center",
                    pointerEvents = "none",
                },
                -- MP消耗
                UI.Label {
                    text = (skill.mpCost or 0) .. " MP",
                    fontSize = 9,
                    fontColor = canUse and SKILL_UI.DESC_TXT or {140, 140, 150, 150},
                    textAlign = "center",
                    pointerEvents = "none",
                },
                -- CD 信息
                onCd and UI.Label {
                    text = "CD:" .. skill.currentCooldown,
                    fontSize = 9,
                    fontColor = {200, 80, 50, 255},
                    textAlign = "center",
                    pointerEvents = "none",
                } or nil,
            },
        })
    end

    -- ---- 关闭按钮 ----
    local closeBtn = UI.Panel {
        position = "absolute",
        top = 8, right = 8,
        width = 36, height = 36,
        borderRadius = 18,
        backgroundColor = SKILL_UI.CLOSE_BG,
        borderWidth = 2,
        borderColor = {180, 200, 240, 200},
        justifyContent = "center",
        alignItems = "center",
        boxShadow = {
            { x = 0, y = 1, blur = 4, spread = 0, color = {0, 0, 0, 80} },
        },
        onClick = function(self)
            skillPanelOpen_ = false
            BattleScene.HideSkillPanel()
        end,
        children = {
            UI.Label {
                text = "X",
                fontSize = 13,
                fontColor = {240, 245, 255, 255},
                fontWeight = "bold",
                pointerEvents = "none",
            },
        },
    }

    -- ---- 全屏遮罩 ----
    local backdrop = UI.Panel {
        position = "absolute",
        top = 0, left = 0, right = 0, bottom = 0,
        backgroundColor = {0, 0, 0, 120},
        onClick = function(self)
            skillPanelOpen_ = false
            BattleScene.HideSkillPanel()
        end,
    }

    -- ---- 组装技能面板 ----
    refs_.skillOverlay = UI.Panel {
        position = "absolute",
        top = 0, left = 0, right = 0, bottom = 0,
        justifyContent = "center",
        alignItems = "center",
        children = {
            backdrop,
        },
    }

    -- 技能面板内容（居中卡片式）
    local skillPanel = UI.Panel {
        position = "absolute",
        top = "12%", bottom = "15%",
        left = "8%", right = "8%",
        backgroundColor = SKILL_UI.PAPER_BG,
        borderRadius = 12,
        borderWidth = 2,
        borderColor = SKILL_UI.BORDER,
        paddingHorizontal = 12,
        paddingVertical = 10,
        overflow = "visible",
        boxShadow = {
            { x = 0, y = 4, blur = 20, spread = 2, color = {0, 0, 0, 80} },
        },
        children = {
            -- 标题
            UI.Label {
                text = "法术",
                fontSize = 16,
                fontColor = SKILL_UI.TITLE_TXT,
                fontWeight = "bold",
                textAlign = "center",
                alignSelf = "center",
                marginBottom = 8,
            },
            -- 技能网格
            UI.ScrollView {
                width = "100%",
                flex = 1, flexBasis = 0,
                children = {
                    UI.Panel {
                        width = "100%",
                        flexDirection = "row",
                        flexWrap = "wrap",
                        justifyContent = "space-between",
                        gap = 4,
                        paddingVertical = 4,
                        children = gridChildren,
                    },
                },
            },
            -- 关闭按钮（absolute）
            closeBtn,
        },
    }

    refs_.skillOverlay:AddChild(skillPanel)
    root_:AddChild(refs_.skillOverlay)
end


function BattleScene.HideSkillPanel()
    if refs_.skillOverlay and root_ then
        root_:RemoveChild(refs_.skillOverlay)
        refs_.skillOverlay = nil
    end
end

-- ============================================================================
-- 背包面板（战斗中使用药品）
-- ============================================================================

function BattleScene.ShowBagPanel()
    if not root_ then return end
    BattleScene.HideBagPanel()

    local p = PlayerData.GetPlayer()
    if not p then return end

    -- 收集消耗品
    local consumables = {}
    for bagIdx, slot in ipairs(p.bag) do
        local sItem = InventoryManager.GetSlotItem(slot)
        if sItem and sItem.type == ItemData.Type.CONSUMABLE then
            table.insert(consumables, { bagIdx = bagIdx, item = sItem, count = slot.qty or 1 })
        end
    end

    -- 物品列表
    local itemChildren = {}
    if #consumables == 0 then
        table.insert(itemChildren, UI.Label {
            text = "没有可用的消耗品",
            fontSize = 12,
            fontColor = {160, 140, 120, 200},
            textAlign = "center",
            alignSelf = "center",
            marginTop = 20,
        })
    else
        for _, entry in ipairs(consumables) do
            local item = entry.item
            -- 图标路径
            local iconSrc = nil
            local eff = item.effect
            if eff and (eff.hp or (eff.type == "heal_hp" and eff.value)) then
                iconSrc = "Textures/Icons/potion_hp.png"
            elseif eff and (eff.mp or (eff.type == "heal_mp" and eff.value)) then
                iconSrc = "Textures/Icons/potion_mp.png"
            end

            local iconContent
            if iconSrc then
                iconContent = UI.Panel {
                    width = 28, height = 28,
                    borderRadius = 4,
                    backgroundImage = iconSrc,
                    backgroundSize = "cover",
                    pointerEvents = "none",
                }
            else
                iconContent = UI.Label {
                    text = string.sub(item.name, 1, 3),
                    fontSize = 12,
                    fontColor = {240, 240, 255, 255},
                    fontWeight = "bold",
                    textAlign = "center",
                    pointerEvents = "none",
                }
            end

            table.insert(itemChildren, UI.Panel {
                width = "100%",
                flexDirection = "row",
                alignItems = "center",
                gap = 8,
                paddingVertical = 6,
                paddingHorizontal = 8,
                borderRadius = 6,
                backgroundColor = {245, 240, 230, 240},
                borderWidth = 1,
                borderColor = GOLD_UI.BORDER_DK,
                marginBottom = 4,
                onClick = function(self)
                    -- 关闭背包，弹出目标选择面板
                    BattleScene.HideBagPanel()
                    BattleScene.ShowItemTargetPanel(entry.bagIdx, item)
                end,
                children = {
                    -- 图标
                    UI.Panel {
                        width = 36, height = 36,
                        borderRadius = 6,
                        backgroundColor = {80, 60, 40, 200},
                        justifyContent = "center",
                        alignItems = "center",
                        pointerEvents = "none",
                        children = { iconContent },
                    },
                    -- 名称+数量
                    UI.Panel {
                        flex = 1, flexBasis = 0,
                        pointerEvents = "none",
                        children = {
                            UI.Label {
                                text = item.name,
                                fontSize = 12,
                                fontColor = {60, 50, 30, 255},
                                fontWeight = "bold",
                                pointerEvents = "none",
                            },
                            UI.Label {
                                text = "x" .. entry.count,
                                fontSize = 10,
                                fontColor = {120, 100, 80, 200},
                                pointerEvents = "none",
                            },
                        },
                    },
                    -- 使用提示
                    UI.Label {
                        text = "使用",
                        fontSize = 11,
                        fontColor = GOLD_UI.TEXT,
                        fontWeight = "bold",
                        pointerEvents = "none",
                    },
                },
            })
        end
    end

    -- 关闭按钮
    local closeBtn = UI.Panel {
        position = "absolute",
        top = 8, right = 8,
        width = 36, height = 36,
        borderRadius = 18,
        backgroundColor = {120, 90, 50, 230},
        borderWidth = 2,
        borderColor = GOLD_UI.BORDER,
        justifyContent = "center",
        alignItems = "center",
        onClick = function(self)
            BattleScene.HideBagPanel()
        end,
        children = {
            UI.Label {
                text = "X",
                fontSize = 13,
                fontColor = GOLD_UI.TEXT,
                fontWeight = "bold",
                pointerEvents = "none",
            },
        },
    }

    -- 全屏遮罩
    local backdrop = UI.Panel {
        position = "absolute",
        top = 0, left = 0, right = 0, bottom = 0,
        backgroundColor = {0, 0, 0, 120},
        onClick = function(self)
            BattleScene.HideBagPanel()
        end,
    }

    refs_.bagOverlay = UI.Panel {
        position = "absolute",
        top = 0, left = 0, right = 0, bottom = 0,
        justifyContent = "center",
        alignItems = "center",
        children = { backdrop },
    }

    -- 背包面板内容
    local bagPanel = UI.Panel {
        position = "absolute",
        top = "15%", bottom = "18%",
        left = "10%", right = "10%",
        backgroundColor = {250, 245, 235, 250},
        borderRadius = 12,
        borderWidth = 2,
        borderColor = GOLD_UI.BORDER,
        paddingHorizontal = 10,
        paddingVertical = 10,
        overflow = "visible",
        boxShadow = {
            { x = 0, y = 4, blur = 20, spread = 2, color = {0, 0, 0, 80} },
        },
        children = {
            UI.Label {
                text = "背包",
                fontSize = 16,
                fontColor = {80, 60, 30, 255},
                fontWeight = "bold",
                textAlign = "center",
                alignSelf = "center",
                marginBottom = 8,
            },
            UI.ScrollView {
                width = "100%",
                flex = 1, flexBasis = 0,
                children = {
                    UI.Panel {
                        width = "100%",
                        gap = 2,
                        paddingVertical = 4,
                        children = itemChildren,
                    },
                },
            },
            closeBtn,
        },
    }

    refs_.bagOverlay:AddChild(bagPanel)
    root_:AddChild(refs_.bagOverlay)
end

function BattleScene.HideBagPanel()
    if refs_.bagOverlay and root_ then
        root_:RemoveChild(refs_.bagOverlay)
        refs_.bagOverlay = nil
    end
end

-- ============================================================================
-- 药品目标选择面板（选择给人物还是宠物使用）
-- ============================================================================

function BattleScene.ShowItemTargetPanel(bagIndex, item)
    if not root_ then return end
    BattleScene.HideItemTargetPanel()

    local battle = BattleManager.GetBattle()
    if not battle then return end

    -- 判断是否捕捉类道具：始终从模板获取 effect（不信任存档数据）
    local tmpl = nil
    if item then
        if item.id then tmpl = ItemData.GetItemTemplate(item.id) end
        if not tmpl and item.name then tmpl = ItemData.GetItemTemplateByName(item.name) end
        -- 用模板 effect 覆盖（确保数据正确）
        if tmpl and tmpl.effect then
            item.effect = tmpl.effect
            if not item.id then item.id = tmpl.id end
        end
    end

    -- 兼容 ShopData effect 格式（{type="heal_hp/heal_mp",value=N}）→ 标准格式（{hp/mp=N}）
    if item and item.effect and not item.effect.hp and not item.effect.mp then
        if item.effect.type == "heal_hp" and item.effect.value then
            item.effect.hp = item.effect.value
        elseif item.effect.type == "heal_mp" and item.effect.value then
            item.effect.mp = item.effect.value
        end
    end

    -- 捕兽网类道具：复用"捕捉"模式（选敌方目标）
    local isCaptureItem = (tmpl and tmpl.effect and tmpl.effect.capture)
        or (item and item.effect and item.effect.capture)
    if isCaptureItem then
        actionMode_ = "capture"
        captureBagIndex_ = bagIndex
        BattleScene.RefreshActionPanel()
        return
    end

    -- 判断是否为复活道具
    local isReviveItem = (tmpl and tmpl.effect and (tmpl.effect.revive or tmpl.effect.type == "revive"))
        or (item and item.effect and (item.effect.revive or item.effect.type == "revive"))

    -- 收集目标：复活道具选阵亡单位，其他道具选存活单位
    local targets = {}
    for i, u in ipairs(battle.playerTeam) do
        if isReviveItem then
            if not u.alive and not u.captured then
                table.insert(targets, { idx = i, unit = u })
            end
        else
            if u.alive then
                table.insert(targets, { idx = i, unit = u })
            end
        end
    end

    if #targets == 0 then
        if isReviveItem then
            UI.Toast.Show("没有阵亡的队友需要复活", { variant = "warning" })
        else
            UI.Toast.Show("没有可用目标", { variant = "error" })
        end
        return
    end

    -- 如果只有一个目标，直接使用
    if #targets == 1 then
        actionSubmittedThisFrame_ = true
        BattleScene.HideActionButtons()
        BattleManager.ExecutePlayerAction({ type = "item", bagIndex = bagIndex, targetIdx = targets[1].idx })
        return
    end

    -- 判断是否MP药品
    local isMpItem = item and item.effect and item.effect.mp

    local targetRows = {}
    for _, t in ipairs(targets) do
        local u = t.unit
        local label = u.isPet and ("宠物 " .. u.name) or u.name
        local hpPct = math.floor(u.hp / math.max(1, u.maxHp) * 100)
        local mpPct = math.floor((u.mp or 0) / math.max(1, u.maxMp or 1) * 100)

        -- 阵亡单位（复活道具目标）用不同样式
        local rowBg = isReviveItem and {60, 40, 40, 220} or {245, 240, 230, 240}
        local nameFc = isReviveItem and {255, 200, 200, 255} or {60, 50, 30, 255}
        local statusChildren = {}
        if isReviveItem then
            -- 阵亡状态标记
            table.insert(statusChildren, UI.Label {
                text = "[阵亡] 复活",
                fontSize = 11,
                fontColor = {255, 100, 100, 255},
                fontWeight = "bold",
                pointerEvents = "none",
            })
        elseif isMpItem then
            -- MP条（回蓝药品）
            table.insert(statusChildren, UI.Panel {
                width = 80,
                pointerEvents = "none",
                children = {
                    UI.ProgressBar {
                        value = u.mp or 0, max = u.maxMp or 1,
                        height = 8,
                        width = 80,
                        fillColor = mpPct > 50 and {60, 120, 220, 255} or (mpPct > 25 and {100, 100, 200, 255} or {160, 60, 200, 255}),
                        backgroundColor = {0, 0, 0, 60},
                        borderRadius = 4,
                    },
                },
            })
            -- MP文本
            table.insert(statusChildren, UI.Label {
                text = (u.mp or 0) .. "/" .. (u.maxMp or 0),
                fontSize = 10,
                fontColor = {80, 100, 200, 220},
                pointerEvents = "none",
                width = 60,
                textAlign = "right",
            })
        else
            -- HP条
            table.insert(statusChildren, UI.Panel {
                width = 80,
                pointerEvents = "none",
                children = {
                    UI.ProgressBar {
                        value = u.hp, max = u.maxHp,
                        height = 8,
                        width = 80,
                        fillColor = hpPct > 50 and {80, 200, 80, 255} or (hpPct > 25 and {220, 180, 40, 255} or {220, 60, 50, 255}),
                        backgroundColor = {0, 0, 0, 60},
                        borderRadius = 4,
                    },
                },
            })
            -- HP文本
            table.insert(statusChildren, UI.Label {
                text = u.hp .. "/" .. u.maxHp,
                fontSize = 10,
                fontColor = {120, 100, 80, 220},
                pointerEvents = "none",
                width = 60,
                textAlign = "right",
            })
        end

        table.insert(targetRows, UI.Panel {
            width = "100%",
            flexDirection = "row",
            alignItems = "center",
            gap = 8,
            paddingVertical = 8,
            paddingHorizontal = 12,
            borderRadius = 8,
            backgroundColor = rowBg,
            borderWidth = 1,
            borderColor = isReviveItem and {180, 80, 80, 180} or GOLD_UI.BORDER_DK,
            marginBottom = 4,
            onClick = function(self)
                actionSubmittedThisFrame_ = true
                BattleScene.HideItemTargetPanel()
                BattleScene.HideActionButtons()
                BattleManager.ExecutePlayerAction({ type = "item", bagIndex = bagIndex, targetIdx = t.idx })
            end,
            children = {
                -- 名称
                UI.Label {
                    text = label,
                    fontSize = 13,
                    fontColor = nameFc,
                    fontWeight = "bold",
                    pointerEvents = "none",
                    flex = 1, flexBasis = 0,
                },
                table.unpack(statusChildren),
            },
        })
    end

    -- 取消按钮
    table.insert(targetRows, UI.Panel {
        width = "100%",
        height = 32,
        borderRadius = 6,
        backgroundColor = {120, 100, 80, 180},
        justifyContent = "center",
        alignItems = "center",
        marginTop = 4,
        onClick = function(self)
            BattleScene.HideItemTargetPanel()
        end,
        children = {
            UI.Label {
                text = "取消",
                fontSize = 12,
                fontColor = {240, 240, 230, 255},
                fontWeight = "bold",
                pointerEvents = "none",
            },
        },
    })

    -- 遮罩
    local backdrop = UI.Panel {
        position = "absolute",
        top = 0, left = 0, right = 0, bottom = 0,
        backgroundColor = {0, 0, 0, 120},
        onClick = function(self)
            BattleScene.HideItemTargetPanel()
        end,
    }

    refs_.itemTargetOverlay = UI.Panel {
        position = "absolute",
        top = 0, left = 0, right = 0, bottom = 0,
        justifyContent = "center",
        alignItems = "center",
        children = {
            backdrop,
            UI.Panel {
                position = "absolute",
                width = "60%",
                maxWidth = 280,
                backgroundColor = {250, 245, 235, 250},
                borderRadius = 12,
                borderWidth = 2,
                borderColor = GOLD_UI.BORDER,
                paddingHorizontal = 12,
                paddingVertical = 12,
                boxShadow = {
                    { x = 0, y = 4, blur = 16, spread = 2, color = {0, 0, 0, 80} },
                },
                children = {
                    UI.Label {
                        text = "使用 " .. item.name .. " - 选择目标",
                        fontSize = 14,
                        fontColor = {80, 60, 30, 255},
                        fontWeight = "bold",
                        textAlign = "center",
                        alignSelf = "center",
                        marginBottom = 8,
                    },
                    UI.Panel {
                        width = "100%",
                        gap = 2,
                        children = targetRows,
                    },
                },
            },
        },
    }

    root_:AddChild(refs_.itemTargetOverlay)
end

function BattleScene.HideItemTargetPanel()
    if refs_.itemTargetOverlay and root_ then
        root_:RemoveChild(refs_.itemTargetOverlay)
        refs_.itemTargetOverlay = nil
    end
end

-- ============================================================================
-- 刷新UI
-- ============================================================================

--- 隐藏操作按钮（选完操作后调用，等下回合 player_turn 事件再显示）
--- 自动战斗时保留"自动"按钮，方便玩家随时中断
function BattleScene.HideActionButtons()
    if refs_.actionContainer then
        refs_.actionContainer:RemoveAllChildren()
        -- 自动战斗模式下保留自动按钮，方便中断
        if autoBattle_ then
            local autoBg = GOLD_UI.BTN_ACTIVE
            local autoBtn = BattleScene.CreateActionIcon(
                "自动", autoBg, nil,
                function()
                    autoBattle_ = false
                    autoBattlePersist_ = false
                    autoBattleRoundsLeft_ = 0
                    BattleScene.UpdateAutoBattleLabel()
                    BattleScene.RefreshActionPanel()
                end
            )
            autoBtnRef_ = autoBtn
            refs_.actionContainer:AddChild(autoBtn)
        end
    end
    BattleScene.HideSkillPanel()
    BattleScene.HideBagPanel()
    -- 选完操作后取消敌人发光
    BattleScene.ResetEnemyHighlight()
end

function BattleScene.RefreshActionPanel()
    BattleScene.HideSkillPanel()
    BattleScene.HideBagPanel()
    if actionMode_ == "main" then
        BattleScene.FillMainActions()
    elseif actionMode_ == "target" or actionMode_ == "capture" then
        BattleScene.FillTargetActions()
    end
end

function BattleScene.RefreshAllUnits()
    local battle = BattleManager.GetBattle()
    if not battle then return end

    local roundText = "第 " .. BattleManager.GetRound() .. " 回合"
    if refs_.roundLabel then
        refs_.roundLabel:SetText(roundText)
    end
    if refs_.battleRoundBanner then
        refs_.battleRoundBanner:SetText(roundText)
    end
    -- 更新行动提示（显示当前谁在选择）
    if refs_.battleActionHint then
        if BattleManager.IsPlayerTurn() and not isAnimating_ then
            local unit = BattleManager.GetCurrentUnit()
            if unit then
                local who = unit.isPet and "当前宠物选择" or "当前人物选择"
                refs_.battleActionHint:SetText(who)
                if unit.isPet then
                    refs_.battleActionHint:SetStyle({
                        fontSize = 13,
                        fontColor = {120, 220, 255, 255},
                        textShadow = { offsetX = 0, offsetY = 0, blur = 10, color = {80, 180, 255, 200} },
                    })
                else
                    refs_.battleActionHint:SetStyle({
                        fontSize = 13,
                        fontColor = {255, 230, 140, 255},
                        textShadow = { offsetX = 0, offsetY = 0, blur = 10, color = {255, 200, 60, 200} },
                    })
                end
            else
                refs_.battleActionHint:SetText("请选择技能或攻击方式")
                refs_.battleActionHint:SetStyle({
                    fontSize = 11,
                    fontColor = {255, 255, 200, 200},
                    textShadow = { offsetX = 0, offsetY = 1, blur = 3, color = {0, 0, 0, 200} },
                })
            end
        else
            refs_.battleActionHint:SetText("")
        end
    end

    for i, panel in pairs(refs_.enemyPanels or {}) do
        local enemy = battle.enemyTeam[i]
        if enemy then
            BattleScene.RefreshUnitPanel(panel, enemy)
        end
    end

    for i, panel in pairs(refs_.playerPanels or {}) do
        local unit = battle.playerTeam[i]
        if unit then
            BattleScene.RefreshUnitPanel(panel, unit)
        end
    end

    -- 刷新顶部信息栏的 HP/MP 条
    local playerUnit = nil
    for _, u in ipairs(battle.playerTeam) do
        if u.isPlayer and not u.isPet then playerUnit = u; break end
    end
    if playerUnit then
        local hpR = playerUnit.maxHp > 0 and (playerUnit.hp / playerUnit.maxHp) or 0
        local mpR = playerUnit.maxMp > 0 and (playerUnit.mp / playerUnit.maxMp) or 0
        if refs_.topHpBar then
            refs_.topHpBar:SetValue(hpR)
            refs_.topHpBar:SetStyle({ fillColor = hpR > 0.3 and {195, 40, 30, 255} or {220, 50, 30, 255} })
        end
        if refs_.topHpText then
            refs_.topHpText:SetText(playerUnit.hp .. "/" .. playerUnit.maxHp)
        end
        if refs_.topMpBar then refs_.topMpBar:SetValue(mpR) end
        if refs_.topMpText then refs_.topMpText:SetText(playerUnit.mp .. "/" .. playerUnit.maxMp) end
    end
end

function BattleScene.RefreshUnitPanel(panel, unit)
    if not panel or not unit then return end

    -- 被捕获的怪物：立即从UI树移除，跳过所有后续更新
    -- （放在最前面，确保不会被后续 SetStyle 覆盖）
    if unit.captured then
        panel._captured = true  -- 标记面板已捕获，供动画系统跳过
        if panel.root and not panel._removed then
            panel._removed = true
            panel.root:Remove()  -- 从UI树彻底移除，不会被其他代码意外显示
        end
        return
    end

    local hpRatio = unit.maxHp > 0 and (unit.hp / unit.maxHp) or 0
    local mpRatio = unit.maxMp > 0 and (unit.mp / unit.maxMp) or 0

    if panel.hpBar then
        panel.hpBar:SetValue(hpRatio)
        panel.hpBar:SetStyle({ fillColor = hpRatio > 0.3 and {80, 200, 120, 255} or {220, 60, 50, 255} })
    end
    if panel.hpText then
        panel.hpText:SetText(unit.hp .. "/" .. unit.maxHp)
    end
    if panel.mpBar then
        panel.mpBar:SetValue(mpRatio)
    end

    -- 死亡状态（保持可见，不降低透明度）
    if not unit.alive then
        if panel.nameLabel then
            panel.nameLabel:SetText(unit.name .. " [阵亡]")
        end
        -- 帧动画角色：播放死亡动画（只触发一次，防止 RefreshAllUnits 重复调用）
        if panel.useFrameAnim and not panel._deathAnimPlayed then
            panel._deathAnimPlayed = true
            playFrameAnim(panel.avatarPanel, "death")
            AudioManager.PlaySFX(AudioManager.SFX.UNIT_DEATH)
        end
    end

    -- Buff图标
    if panel.buffPanel then
        panel.buffPanel:RemoveAllChildren()
        local activeBuffs = BuffSystem.GetActiveBuffs(unit)
        for _, buff in ipairs(activeBuffs) do
            panel.buffPanel:AddChild(UI.Panel {
                width = 10, height = 10,
                borderRadius = 5,
                backgroundColor = buff.color or {120, 160, 140, 255},
            })
        end
    end
end

-- ============================================================================
-- 动画系统
-- ============================================================================

function BattleScene.FindUnitPanel(unit)
    if not unit then return nil end
    local battle = BattleManager.GetBattle()
    if not battle then return nil end

    for i, u in ipairs(battle.playerTeam) do
        if u.id == unit.id then
            return refs_.playerPanels[i]
        end
    end
    for i, u in ipairs(battle.enemyTeam) do
        if u.id == unit.id then
            return refs_.enemyPanels[i]
        end
    end
    return nil
end

function BattleScene.StartActionAnim(events)
    if not events or #events == 0 then
        BattleManager.RequestContinue()
        return
    end

    local firstEvt = events[1]

    -- 防御动作：不需要冲击动画，快速跳过
    if firstEvt.eventType == "action_defend" then
        local actor = firstEvt.data and firstEvt.data.actor
        local actorName = actor and actor.name or "???"
        print("[BattleScene] Defend action by " .. actorName .. " - quick skip")
        AudioManager.PlaySFX(AudioManager.SFX.DEFEND)
        BattleScene.RefreshAllUnits()
        BattleScene.AppendLogFromManager()
        -- 不播动画，直接判断是否还有队列
        if #animQueue_ == 0 then
            BattleManager.RequestContinue()
        end
        return
    end

    -- 动画开始，清除行动提示
    if refs_.battleActionHint then
        refs_.battleActionHint:SetText("")
    end

    currentAnimEvents_ = events
    animElapsed_ = 0
    animHitShown_ = false
    isAnimating_ = true
    animActorPanel_ = nil
    animOrigPos_ = nil
    animTargetPos_ = nil

    local actor = firstEvt.data and firstEvt.data.actor
    local actorPanel = BattleScene.FindUnitPanel(actor)

    if actorPanel then
        animActorPanel_ = actorPanel

        -- 记录原始位置
        local origPos = actorPanel.origPos
        if origPos then
            animOrigPos_ = { left = origPos.left, top = origPos.top }
        end

        -- 帧动画角色：播放对应动画 + 音效
        if actorPanel.useFrameAnim then
            if firstEvt.eventType == "action_attack" then
                playFrameAnim(actorPanel.avatarPanel, "attack")
                AudioManager.PlaySFX(AudioManager.SFX.ATTACK_PHYSICAL)
            elseif firstEvt.eventType == "action_skill" then
                playFrameAnim(actorPanel.avatarPanel, "skill")
                AudioManager.PlaySFX(AudioManager.SFX.SKILL_CAST)
            elseif firstEvt.eventType == "action_heal" then
                playFrameAnim(actorPanel.avatarPanel, "skill")
                AudioManager.PlaySFX(AudioManager.SFX.SKILL_HEAL)
            elseif firstEvt.eventType == "action_buff" then
                playFrameAnim(actorPanel.avatarPanel, "skill")
                AudioManager.PlaySFX(AudioManager.SFX.BUFF_APPLY)
            end
        else
            -- 非帧动画角色也播放音效
            if firstEvt.eventType == "action_attack" then
                AudioManager.PlaySFX(AudioManager.SFX.ATTACK_PHYSICAL)
            elseif firstEvt.eventType == "action_skill" then
                AudioManager.PlaySFX(AudioManager.SFX.SKILL_CAST)
            elseif firstEvt.eventType == "action_heal" then
                AudioManager.PlaySFX(AudioManager.SFX.SKILL_HEAL)
            elseif firstEvt.eventType == "action_buff" then
                AudioManager.PlaySFX(AudioManager.SFX.BUFF_APPLY)
            end
        end

        -- 攻击：冲到敌人身边再打；技能：原地施展，不冲过去
        if firstEvt.eventType == "action_attack" then
            local target = firstEvt.data and firstEvt.data.target
            local targetPanel = BattleScene.FindUnitPanel(target)
            if targetPanel and not targetPanel._captured and targetPanel.origPos and animOrigPos_ then
                local tPos = targetPanel.origPos
                -- 停在目标旁边（稍微偏移，不完全重叠）
                local offsetLeft = actorPanel.isPlayerSide and 6 or -6
                local offsetTop  = actorPanel.isPlayerSide and 4 or -4
                animTargetPos_ = {
                    left = tPos.left + offsetLeft,
                    top  = tPos.top + offsetTop,
                }
            end
        end
        -- action_skill: animTargetPos_ 保持 nil，不移动
    end
end

function BattleScene.UpdateActionAnim()
    if not currentAnimEvents_ then return end

    -- 冲击移动：平滑 lerp 到目标位置
    if animActorPanel_ and animOrigPos_ and animTargetPos_ then
        local panel = animActorPanel_
        local orig = animOrigPos_
        local dest = animTargetPos_

        if animElapsed_ < ANIM_RUSH_TIME then
            -- 阶段1：冲向目标
            local t = animElapsed_ / ANIM_RUSH_TIME
            t = t * t * (3 - 2 * t)  -- smoothstep 缓动
            local curLeft = orig.left + (dest.left - orig.left) * t
            local curTop  = orig.top  + (dest.top  - orig.top)  * t
            panel.root:SetStyle({ left = curLeft .. "%", top = curTop .. "%" })
        elseif animElapsed_ < ANIM_RETURN_TIME then
            -- 阶段2：停在目标位置
            panel.root:SetStyle({ left = dest.left .. "%", top = dest.top .. "%" })
        elseif animElapsed_ < ANIM_DURATION then
            -- 阶段3：返回原位
            local t = (animElapsed_ - ANIM_RETURN_TIME) / (ANIM_DURATION - ANIM_RETURN_TIME)
            t = t * t * (3 - 2 * t)  -- smoothstep
            local curLeft = dest.left + (orig.left - dest.left) * t
            local curTop  = dest.top  + (orig.top  - dest.top)  * t
            panel.root:SetStyle({ left = curLeft .. "%", top = curTop .. "%" })
        else
            -- 还原到原始位置
            panel.root:SetStyle({ left = orig.left .. "%", top = orig.top .. "%" })
        end
    end

    -- 命中特效
    if animElapsed_ >= ANIM_HIT_TIME and not animHitShown_ then
        animHitShown_ = true
        BattleScene.ShowAnimHitEffects(currentAnimEvents_)
        BattleScene.RefreshAllUnits()
        BattleScene.AppendLogFromManager()
    end

    -- 动画结束
    if animElapsed_ >= ANIM_DURATION then
        BattleScene.EndActionAnim()
    end
end

function BattleScene.ShowAnimHitEffects(events)
    for _, evt in ipairs(events) do
        local data = evt.data
        if data then
            local target = data.target
            -- 跳过已被捕获的目标（面板已隐藏）
            if target and target.captured then
                -- skip
            else
                local targetPanel = BattleScene.FindUnitPanel(target)

                if evt.eventType == "action_attack" or evt.eventType == "action_skill" then
                    local dmg = data.damage or 0
                    local isCrit = data.isCrit
                    if targetPanel and dmg > 0 then
                        BattleScene.AddFloatingNumber(targetPanel, "-" .. dmg, isCrit and {255, 60, 30, 255} or {255, 120, 80, 255}, isCrit)
                        -- 受击音效
                        AudioManager.PlaySFX(AudioManager.SFX.ATTACK_HIT)
                        if isCrit then
                            AudioManager.PlaySFX(AudioManager.SFX.CRITICAL_HIT, 0.8)
                        end
                    end
                    -- 受击：帧动画角色播放 hit 动画，普通角色红色发光
                    if targetPanel then
                        if targetPanel.useFrameAnim then
                            playFrameAnim(targetPanel.avatarPanel, "hit")
                        else
                            targetPanel.avatarPanel:SetStyle({
                                boxShadow = {
                                    { x = 0, y = 0, blur = 18, spread = 6, color = {255, 50, 30, 150} },
                                    { x = 0, y = 2, blur = 6, spread = 0, color = {0, 0, 0, 120} },
                                },
                            })
                        end
                        -- 技能特效：显示在被命中的敌人身上（特效类型由施法者决定）
                        if evt.eventType == "action_skill" then
                            local actor = data.actor
                            showSkillFxOverlay(targetPanel, actor)
                            -- 技能元素音效
                            local skill = data.skill
                            local elem = skill and skill.element
                            if elem == "fire" then
                                AudioManager.PlaySFX(AudioManager.SFX.SKILL_FIRE, 0.7)
                            elseif elem == "water" or elem == "ice" then
                                AudioManager.PlaySFX(AudioManager.SFX.SKILL_WATER, 0.7)
                            end
                        end
                    end

                elseif evt.eventType == "action_heal" then
                    local heal = data.heal or 0
                    if targetPanel and heal > 0 then
                        BattleScene.AddFloatingNumber(targetPanel, "+" .. heal, {80, 220, 120, 255}, data.isCrit)
                    end

                elseif evt.eventType == "action_buff" then
                    local skill = data.skill
                    if targetPanel and skill then
                        BattleScene.AddFloatingNumber(targetPanel, skill.name, {120, 200, 255, 255}, false)
                    end
                end
            end
        end
    end

    floatTimer_ = 0
end

function BattleScene.AddFloatingNumber(panel, text, color, isCrit)
    if not panel or not panel.root then return end

    local fontSize = isCrit and 22 or 18
    local label = UI.Label {
        text = text,
        fontSize = fontSize,
        fontColor = color,
        fontWeight = "bold",
        textAlign = "center",
        textShadow = { offsetX = 1, offsetY = 1, blur = 4, color = {0, 0, 0, 220} },
        position = "absolute",
        top = -12 - (#floatingWidgets_ * 20),
        left = 0, right = 0,
        pointerEvents = "none",
    }

    panel.root:AddChild(label)
    table.insert(floatingWidgets_, { widget = label, parent = panel.root })
end

function BattleScene.ClearFloatingWidgets()
    for _, item in ipairs(floatingWidgets_) do
        if item.parent and item.widget then
            item.parent:RemoveChild(item.widget)
        end
    end
    floatingWidgets_ = {}
    floatTimer_ = 0

    -- 恢复受击单位的头像阴影（跳过帧动画角色，它们无 boxShadow）
    for _, panel in pairs(refs_.enemyPanels or {}) do
        if not panel.useFrameAnim then
            local elemInfo = ElementConfig.GetElement(panel.unit and panel.unit.element or "")
            local ec = elemInfo and elemInfo.color or {120, 180, 160, 255}
            panel.avatarPanel:SetStyle({
                boxShadow = {
                    { x = 0, y = 4, blur = 12, spread = 2, color = {0, 0, 0, 100} },
                    { x = 0, y = 0, blur = 16, spread = 4, color = {ec[1], ec[2], ec[3], 25} },
                },
            })
        end
    end
    for _, panel in pairs(refs_.playerPanels or {}) do
        if not panel.useFrameAnim then
            local elemInfo = ElementConfig.GetElement(panel.unit and panel.unit.element or "")
            local ec = elemInfo and elemInfo.color or {120, 180, 160, 255}
            panel.avatarPanel:SetStyle({
                boxShadow = {
                    { x = 0, y = 4, blur = 12, spread = 2, color = {0, 0, 0, 100} },
                    { x = 0, y = 0, blur = 16, spread = 4, color = {ec[1], ec[2], ec[3], 25} },
                },
            })
        end
    end
end

function BattleScene.EndActionAnim()
    -- 清理技能特效叠加层
    removeSkillFxOverlay()

    -- 确保角色位置还原
    if animActorPanel_ and animOrigPos_ then
        animActorPanel_.root:SetStyle({
            left = animOrigPos_.left .. "%",
            top  = animOrigPos_.top .. "%",
        })
        -- 帧动画角色回到待机
        if animActorPanel_.useFrameAnim then
            setFrameAnimIdle(animActorPanel_.avatarPanel)
        end
    end

    isAnimating_ = false
    currentAnimEvents_ = nil
    animElapsed_ = 0
    animActorPanel_ = nil
    animOrigPos_ = nil
    animTargetPos_ = nil

    if #animQueue_ == 0 then
        print("[BattleScene] Anim queue empty -> RequestContinue")
        BattleManager.RequestContinue()
    else
        print("[BattleScene] Anim queue remaining: " .. #animQueue_)
    end
end

function BattleScene.AutoAction(force)
    if not force and not autoBattle_ then return end
    local battle = BattleManager.GetBattle()
    if not battle then return end

    -- 找第一个存活敌人作为默认目标
    local targetIdx = nil
    for i, enemy in ipairs(battle.enemyTeam) do
        if enemy.alive then
            targetIdx = i
            break
        end
    end
    if not targetIdx then return end

    skillPanelOpen_ = false
    actionSubmittedThisFrame_ = true
    BattleScene.HideActionButtons()

    -- 当前行动单位
    local unit = BattleManager.GetCommandingUnit()
    if not unit then
        BattleManager.ExecutePlayerAction({ type = "attack", targetIdx = targetIdx })
        return
    end

    -- 尝试使用真正的伤害技能（跳过普攻和防御，只选有MP消耗的技能）
    if unit.skills then
        for _, skill in ipairs(unit.skills) do
            -- 跳过普攻、防御等无消耗的基础指令
            if (skill.mpCost or 0) > 0 and
               (skill.type == "physical" or skill.type == "magic") and
               (skill.currentCooldown or 0) <= 0 and
               unit.mp >= skill.mpCost then
                -- 找到可用技能，使用它
                if skill.target == "all_enemy" then
                    BattleManager.ExecutePlayerAction({ type = "skill", skillId = skill.id, targetIdx = nil })
                else
                    BattleManager.ExecutePlayerAction({ type = "skill", skillId = skill.id, targetIdx = targetIdx })
                end
                return
            end
        end
    end

    -- 没有可用技能或蓝不够 → 普通攻击
    BattleManager.ExecutePlayerAction({ type = "attack", targetIdx = targetIdx })
end

--- 增量追加日志
function BattleScene.AppendLogFromManager()
    if not refs_.logContainer then return end

    local logs = BattleManager.GetLog()
    local lastCount = refs_.lastLogCount or 0

    for i = lastCount + 1, #logs do
        local msg = logs[i]
        local color = {140, 160, 150, 180}
        if string.find(msg, "胜利") then
            color = {80, 220, 120, 255}
        elseif string.find(msg, "失败") then
            color = {220, 60, 50, 255}
        elseif string.find(msg, "暴击") then
            color = {255, 180, 60, 255}
        elseif string.find(msg, "回合") then
            color = {180, 220, 200, 200}
        elseif string.find(msg, "治疗") or string.find(msg, "恢复") then
            color = {80, 200, 120, 255}
        end

        refs_.logContainer:AddChild(UI.Label {
            text = msg,
            fontSize = 9,
            fontColor = color,
        })
    end
    refs_.lastLogCount = #logs

    local maxVisible = 15
    while refs_.logContainer:GetNumChildren() > maxVisible do
        local oldest = refs_.logContainer:GetChildAt(1)
        if oldest then
            refs_.logContainer:RemoveChild(oldest)
        else
            break
        end
    end
end

-- ============================================================================
-- 结果弹窗
-- ============================================================================

function BattleScene.ShowResultModal(isVictory, rewards)
    -- 战斗结果音效
    if isVictory then
        AudioManager.PlaySFX(AudioManager.SFX.BATTLE_VICTORY)
    else
        AudioManager.PlaySFX(AudioManager.SFX.BATTLE_DEFEAT)
    end

    -- 顶部横幅显示奖励（非弹窗模式）
    local accentColor = isVictory and {80, 180, 120, 255} or {180, 60, 50, 255}

    local bannerChildren = {}

    -- 结果文字（简短）
    local resultText = isVictory and "胜利" or "失败"
    table.insert(bannerChildren, UI.Label {
        text = resultText,
        fontSize = S.FONT_SUBTITLE,
        fontColor = accentColor,
        fontWeight = "bold",
        textShadow = { offsetX = 0, offsetY = 1, blur = 4, color = {0, 0, 0, 200} },
    })

    -- 分隔线
    table.insert(bannerChildren, UI.Panel {
        width = 1, height = 20,
        backgroundColor = {255, 255, 255, 60},
        marginHorizontal = 6,
    })

    if isVictory and rewards then
        -- 经验
        if rewards.exp and rewards.exp > 0 then
            table.insert(bannerChildren, UI.Label {
                text = "经验+" .. rewards.exp,
                fontSize = S.FONT_SMALL,
                fontColor = C.EXP_YELLOW or {255, 230, 100, 255},
                fontWeight = "bold",
                marginRight = 8,
            })
        end
        -- 铜钱
        if rewards.copper and rewards.copper > 0 then
            table.insert(bannerChildren, UI.Label {
                text = "铜钱+" .. rewards.copper,
                fontSize = S.FONT_SMALL,
                fontColor = C.GOLD_ACCENT or {212, 170, 80, 255},
                fontWeight = "bold",
                marginRight = 8,
            })
        end
        -- 掉落物品（显示物品名称+图标+数量）
        if rewards.drops and #rewards.drops > 0 then
            for _, drop in ipairs(rewards.drops) do
                local tmpl = ItemData.GetItemTemplate(drop.id)
                local itemName = tmpl and tmpl.name or drop.id
                local itemIcon = tmpl and tmpl.icon or nil

                local dropChildren = {}
                if itemIcon then
                    table.insert(dropChildren, UI.Panel {
                        width = 18, height = 18,
                        marginRight = 2,
                        backgroundImage = itemIcon,
                        borderRadius = 3,
                    })
                end
                table.insert(dropChildren, UI.Label {
                    text = itemName .. "x" .. drop.count,
                    fontSize = S.FONT_SMALL,
                    fontColor = C.QUALITY_GREEN or {100, 220, 100, 255},
                    fontWeight = "bold",
                })

                table.insert(bannerChildren, UI.Panel {
                    flexDirection = "row",
                    alignItems = "center",
                    marginRight = 8,
                    children = dropChildren,
                })
            end
        end
    else
        table.insert(bannerChildren, UI.Label {
            text = "生命恢复30%",
            fontSize = S.FONT_SMALL,
            fontColor = C.TEXT_HINT or {180, 180, 180, 255},
        })
    end

    -- 横幅容器：顶部居中，半透明背景
    local banner = UI.Panel {
        position = "absolute",
        top = 10,
        left = "10%", width = "80%",
        flexDirection = "row",
        justifyContent = "center",
        alignItems = "center",
        flexWrap = "wrap",
        paddingVertical = 8,
        paddingHorizontal = 16,
        backgroundColor = {20, 25, 20, 220},
        borderRadius = 10,
        borderWidth = 1,
        borderColor = {accentColor[1], accentColor[2], accentColor[3], 100},
        children = bannerChildren,
    }

    if root_ then
        root_:AddChild(banner)
    end
    refs_.resultBanner = banner

    -- 2秒后自动返回主界面
    resultAutoCloseTimer_ = 2.0
    resultAutoCloseModal_ = nil  -- 不再使用 modal
end

return BattleScene

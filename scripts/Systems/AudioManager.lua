-- ============================================================================
-- AudioManager.lua - 问道仙境 音频管理器
-- 统一管理BGM、音效播放，支持音量控制和淡入淡出
-- ============================================================================

local M = {}

---@type Scene
local scene_ = nil
---@type Node
local bgmNode_ = nil
---@type SoundSource
local bgmSource_ = nil
---@type Node
local sfxNode_ = nil

-- 音量设置
local masterVolume_ = 1.0
local bgmVolume_ = 0.6
local sfxVolume_ = 0.8
local muted_ = false
local prevVolumes_ = { master = 1.0, bgm = 0.6, sfx = 0.8 }

-- BGM 淡入淡出
local bgmFading_ = false
local bgmFadeDir_ = 0        -- -1=淡出, 1=淡入
local bgmFadeTime_ = 0
local bgmFadeDuration_ = 0.8
local bgmPendingPath_ = nil  -- 淡出后要播放的新BGM

-- 当前播放的BGM路径
local currentBGM_ = nil

-- ============================================================================
-- 音效路径常量
-- ============================================================================
M.SFX = {
    -- 战斗
    ATTACK_PHYSICAL  = "Sounds/SFX/attack_physical.ogg",
    ATTACK_HIT       = "Sounds/SFX/attack_hit.ogg",
    SKILL_CAST       = "Sounds/SFX/skill_cast.ogg",
    SKILL_FIRE       = "Sounds/SFX/skill_fire.ogg",
    SKILL_WATER      = "Sounds/SFX/skill_water.ogg",
    SKILL_HEAL       = "Sounds/SFX/skill_heal.ogg",
    BUFF_APPLY       = "Sounds/SFX/buff_apply.ogg",
    DEFEND           = "Sounds/SFX/defend.ogg",
    UNIT_DEATH       = "Sounds/SFX/unit_death.ogg",
    BATTLE_VICTORY   = "Sounds/SFX/battle_victory.ogg",
    BATTLE_DEFEAT    = "Sounds/SFX/battle_defeat.ogg",
    BATTLE_START     = "Sounds/SFX/battle_start.ogg",
    CRITICAL_HIT     = "Sounds/SFX/critical_hit.ogg",

    -- UI
    BUTTON_CLICK     = "Sounds/SFX/button_click.ogg",
    BUTTON_CANCEL    = "Sounds/SFX/button_cancel.ogg",
    DIALOG_OPEN      = "Sounds/SFX/dialog_open.ogg",
    DIALOG_CLOSE     = "Sounds/SFX/dialog_close.ogg",
    TAB_SWITCH       = "Sounds/SFX/tab_switch.ogg",

    -- 系统
    LEVEL_UP         = "Sounds/SFX/level_up.ogg",
    ITEM_GET         = "Sounds/SFX/item_get.ogg",
    EQUIP_ON         = "Sounds/SFX/equip_on.ogg",
    COIN_GET         = "Sounds/SFX/coin_get.ogg",
    QUEST_COMPLETE   = "Sounds/SFX/quest_complete.ogg",
    QUEST_ACCEPT     = "Sounds/SFX/quest_accept.ogg",
    TELEPORT         = "Sounds/SFX/teleport.ogg",
    ENCOUNTER        = "Sounds/SFX/encounter.ogg",
    ERROR_BUZZ       = "Sounds/SFX/error_buzz.ogg",
}

M.BGM = {
    TOWN             = "Sounds/BGM/bgm_town.ogg",
    FIELD            = "Sounds/BGM/bgm_field.ogg",
    BATTLE           = "Sounds/BGM/bgm_battle.ogg",
    BOSS             = "Sounds/BGM/bgm_boss.ogg",
    DUNGEON          = "Sounds/BGM/bgm_dungeon.ogg",
    LOGIN            = "Sounds/BGM/bgm_login.ogg",
    MARKET           = "Sounds/BGM/bgm_market.ogg",
    GUILD            = "Sounds/BGM/bgm_guild.ogg",
    WEDDING          = "Sounds/BGM/bgm_wedding.ogg",
    WORLD_BOSS       = "Sounds/BGM/bgm_worldboss.ogg",
    TOWER            = "Sounds/BGM/bgm_tower.ogg",
}

-- 地图类型 → BGM 映射
local MAP_TYPE_BGM = {
    login = M.BGM.LOGIN, town = M.BGM.TOWN, city = M.BGM.TOWN, market = M.BGM.MARKET, guild = M.BGM.GUILD, wedding = M.BGM.WEDDING,
    field = M.BGM.FIELD, wild = M.BGM.FIELD, battle = M.BGM.BATTLE, boss = M.BGM.BOSS, worldboss = M.BGM.WORLD_BOSS,
    dungeon = M.BGM.DUNGEON, tower = M.BGM.TOWER, tongtian = M.BGM.TOWER,
}

-- ============================================================================
-- 初始化
-- ============================================================================
function M.Init(gameScene)
    scene_ = gameScene
    if not scene_ then return end

    -- BGM 节点
    bgmNode_ = scene_:CreateChild("BGMNode")
    bgmSource_ = bgmNode_:CreateComponent("SoundSource")
    bgmSource_.soundType = "Music"
    bgmSource_.gain = bgmVolume_ * masterVolume_

    -- SFX 节点
    sfxNode_ = scene_:CreateChild("SFXNode")

    -- 设置主音量
    audio:SetMasterGain("Master", masterVolume_)
    audio:SetMasterGain("Music", bgmVolume_)
    audio:SetMasterGain("Effect", sfxVolume_)

    print("[AudioManager] Initialized")
end

-- ============================================================================
-- 音效播放
-- ============================================================================

--- 播放一次性音效
---@param path string 音效资源路径
---@param gain? number 音量倍率 (默认1.0)
function M.PlaySFX(path, gain)
    if muted_ then return end
    if not sfxNode_ then return end
    if not path or path == "" then return end

    local sound = cache:GetResource("Sound", path)
    if not sound then
        print("[AudioManager] SFX not found: " .. path)
        return
    end

    local source = sfxNode_:CreateComponent("SoundSource")
    source.soundType = "Effect"
    source.gain = (gain or 1.0) * sfxVolume_ * masterVolume_
    source.autoRemoveMode = REMOVE_COMPONENT
    source:Play(sound)
end

--- 播放UI按钮点击音效
function M.PlayClick()
    M.PlaySFX(M.SFX.BUTTON_CLICK, 0.7)
end

-- ============================================================================
-- BGM 播放
-- ============================================================================

--- 播放背景音乐（带淡入淡出切换）
---@param path string BGM资源路径
---@param fade? boolean 是否淡入淡出 (默认true)
function M.PlayBGM(path, fade)
    if muted_ then return end
    if not bgmSource_ then return end
    if not path or path == "" then return end
    if currentBGM_ == path then return end  -- 已经在播放

    if fade == nil then fade = true end

    if fade and currentBGM_ and bgmSource_:IsPlaying() then
        -- 先淡出当前BGM，再播放新的
        bgmPendingPath_ = path
        bgmFading_ = true
        bgmFadeDir_ = -1
        bgmFadeTime_ = 0
    else
        -- 直接播放
        M._PlayBGMDirect(path)
    end
end

function M._PlayBGMDirect(path)
    if not bgmSource_ then return end

    local sound = cache:GetResource("Sound", path)
    if not sound then
        print("[AudioManager] BGM not found: " .. path)
        return
    end

    sound.looped = true
    bgmSource_:Play(sound)
    bgmSource_.gain = bgmVolume_ * masterVolume_
    currentBGM_ = path
    print("[AudioManager] BGM playing: " .. path)
end

--- 停止背景音乐
---@param fade? boolean 是否淡出 (默认true)
function M.StopBGM(fade)
    if not bgmSource_ then return end
    if fade == nil then fade = true end

    if fade and bgmSource_:IsPlaying() then
        bgmPendingPath_ = nil
        bgmFading_ = true
        bgmFadeDir_ = -1
        bgmFadeTime_ = 0
    else
        bgmSource_:Stop()
        currentBGM_ = nil
    end
end

--- 根据地图类型自动播放对应BGM
---@param mapType string 地图类型 ("town"/"field"/"dungeon")
function M.PlayBGMForMapType(mapType)
    local bgm = MAP_TYPE_BGM[mapType] or M.BGM.FIELD
    M.PlayBGM(bgm)
end
function M.SwitchScene(sceneName) M.PlayBGMForMapType(sceneName) end
function M.PlayBattleBGM(isBoss) M.PlayBGM(isBoss and M.BGM.BOSS or M.BGM.BATTLE) end
function M.RestoreMapBGM(mapType) M.PlayBGMForMapType(mapType or "field") end

-- ============================================================================
-- 音量控制
-- ============================================================================
function M.SetMasterVolume(v)
    masterVolume_ = math.max(0, math.min(1, v or 0))
    if audio then audio:SetMasterGain("Master", muted_ and 0 or masterVolume_) end
    if bgmSource_ then
        bgmSource_.gain = bgmVolume_ * masterVolume_
    end
end

function M.SetBGMVolume(v)
    bgmVolume_ = math.max(0, math.min(1, v or 0))
    if audio then audio:SetMasterGain("Music", muted_ and 0 or bgmVolume_) end
    if bgmSource_ then
        bgmSource_.gain = bgmVolume_ * masterVolume_
    end
end

function M.SetSFXVolume(v)
    sfxVolume_ = math.max(0, math.min(1, v or 0))
    if audio then audio:SetMasterGain("Effect", muted_ and 0 or sfxVolume_) end
end
function M.SetMuted(muted)
    muted_ = muted and true or false
    if muted_ then
        prevVolumes_ = { master = masterVolume_, bgm = bgmVolume_, sfx = sfxVolume_ }
        if bgmSource_ then bgmSource_.gain = 0 end
        if audio then audio:SetMasterGain("Master",0); audio:SetMasterGain("Music",0); audio:SetMasterGain("Effect",0) end
    else
        if audio then audio:SetMasterGain("Master",masterVolume_); audio:SetMasterGain("Music",bgmVolume_); audio:SetMasterGain("Effect",sfxVolume_) end
        if bgmSource_ then bgmSource_.gain = bgmVolume_ * masterVolume_ end
    end
end
function M.ToggleMute() M.SetMuted(not muted_); return muted_ end
function M.IsMuted() return muted_ end
function M.GetSettings() return { master = masterVolume_, bgm = bgmVolume_, sfx = sfxVolume_, muted = muted_, currentBGM = currentBGM_ } end

function M.GetMasterVolume() return masterVolume_ end
function M.GetBGMVolume() return bgmVolume_ end
function M.GetSFXVolume() return sfxVolume_ end

-- ============================================================================
-- 每帧更新（处理BGM淡入淡出）
-- ============================================================================
function M.Update(dt)
    dt = dt or 0
    if not bgmFading_ then return end

    bgmFadeTime_ = bgmFadeTime_ + dt
    local progress = math.min(1.0, bgmFadeTime_ / bgmFadeDuration_)

    if bgmFadeDir_ == -1 then
        -- 淡出
        local vol = (1.0 - progress) * bgmVolume_ * masterVolume_
        if bgmSource_ then bgmSource_.gain = vol end

        if progress >= 1.0 then
            if bgmSource_ then bgmSource_:Stop() end
            currentBGM_ = nil
            bgmFading_ = false

            -- 如果有待播放的新BGM
            if bgmPendingPath_ then
                local newPath = bgmPendingPath_
                bgmPendingPath_ = nil
                M._PlayBGMDirect(newPath)
                -- 启动淡入
                bgmFading_ = true
                bgmFadeDir_ = 1
                bgmFadeTime_ = 0
                if bgmSource_ then bgmSource_.gain = 0 end
            end
        end
    elseif bgmFadeDir_ == 1 then
        -- 淡入
        local vol = progress * bgmVolume_ * masterVolume_
        if bgmSource_ then bgmSource_.gain = vol end

        if progress >= 1.0 then
            bgmFading_ = false
        end
    end
end

-- ============================================================================
-- 清理
-- ============================================================================
function M.Cleanup()
    if bgmSource_ then bgmSource_:Stop() end
    currentBGM_ = nil
    bgmFading_ = false
    print("[AudioManager] Cleanup")
end

return M

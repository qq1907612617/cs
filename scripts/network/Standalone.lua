-- ============================================================================
-- Standalone.lua - 问道仙境 单机模式入口
-- 保持现有单机逻辑完全不变，仅作为模式分发的目标
-- ============================================================================

local Standalone = {}

require "LuaScripts/Utilities/Sample"

local UI = require("urhox-libs/UI")

-- 加载核心模块
require "Core.GameState"
require "Core.PlayerData"
local Save = require "Core.SaveSystem"
local AudioManager = require "Systems.AudioManager"
local IsoMapEditor = require "IsoMapEditor"

function Standalone.Start()
    SampleStart()
    graphics.windowTitle = "问道仙境"

    -- 初始化 UI 系统（与原 main.lua 一致）
    UI.Init({
        fonts = {
            { family = "sans", weights = {
                normal = "Fonts/ChillKai.ttf",
                bold   = "Fonts/ChillKai.ttf",
            } },
        },
        scale = UI.Scale.DEFAULT,
        theme = {
            colors = {
                surface      = {235, 222, 195, 255},
                surfaceHover = {225, 210, 180, 255},
                text          = {45, 30, 18, 255},
                textSecondary = {140, 120, 90, 255},
                border      = {170, 145, 100, 255},
                borderFocus = {195, 150, 55, 255},
            },
        },
    })

    -- 初始化状态机
    GameState.Init()
    GameState.Register("LOGIN", require "UI.LoginScene")
    GameState.Register("CHAR_CREATE", require "UI.CharCreateScene")
    GameState.Register("MAIN_SCENE", require "UI.MainScene")
    GameState.Register("BATTLE", require "UI.BattleScene")
    GameState.Register("BAG", require "UI.BagScene")
    GameState.Register("CHAR_INFO", require "UI.CharInfoScene")
    GameState.Register("PET", require "UI.PetScene")
    GameState.Register("SKILL", require "UI.SkillScene")
    GameState.Register("QUEST", require "UI.QuestScene")
    GameState.Register("SHOP", require "UI.ShopScene")
    GameState.Register("SOCIAL", require "UI.SocialScene")
    GameState.Register("GUILD", require "UI.GuildScene")
    GameState.Register("ARENA", require "UI.ArenaScene")
    GameState.Register("FORGE", require "UI.ForgeScene")
    GameState.Register("AUCTION", require "UI.AuctionScene")
    GameState.Register("ACHIEVEMENT", require "UI.AchievementScene")
    GameState.Register("WORLD_BOSS", require "UI.WorldBossScene")
    GameState.Register("PET_TRANSMUTE", require "UI.PetTransmuteScene")
    GameState.Register("PET_ENLIGHTEN", require "UI.PetEnlightenScene")
    GameState.Register("PET_EVOLVE", require "UI.PetEvolveScene")
    GameState.Register("PET_ENHANCE", require "UI.PetEnhanceScene")
    GameState.Register("STAT_POINT", require "UI.StatPointScene")
    GameState.Register("DAO_XING", require "UI.DaoxingScene")
    GameState.Register("TIAN_XING", require "UI.TianXingScene")
    GameState.Register("ACTIVITY", require "UI.ActivityScene")
    GameState.Register("SKILL_LEARN", require "UI.SkillLearnScene")
    GameState.Register("PHASE", require "UI.PhaseScene")
    GameState.Register("ARTIFACT", require "UI.ArtifactScene")
    GameState.Register("JEWELRY", require "UI.JewelryScene")
    GameState.Register("WUSHENSHAN", require "UI.WuShenShanScene")
    GameState.Register("STORAGE", require "UI.StorageScene")
    GameState.Register("DUNGEON", require "UI.DungeonScene")
    GameState.Register("ASCEND", require "UI.AscendScene")
    GameState.Register("FAIRY_TASK", require "UI.FairyTaskScene")
    GameState.Register("FAIRY_WEAPON", require "UI.FairyWeaponScene")
    GameState.Register("ESCORT", require "UI.EscortScene")
    GameState.Register("HOUSE", require "UI.HouseScene")
    GameState.Register("MARRIAGE", require "UI.MarriageScene")
    GameState.Register("BABY", require "UI.BabyScene")
    GameState.Register("GUARDIAN", require "UI.GuardianScene")
    GameState.Register("NASCENT", require "UI.NascentScene")
    GameState.Register("LEADER", require "UI.LeaderScene")
    GameState.Register("ZHENG_DAO", require "UI.ZhengDaoScene")
    GameState.Register("HERO_ASSEMBLY", require "UI.HeroAssemblyScene")
    GameState.Register("MAP_GUARDIAN", require "UI.MapGuardianScene")
    GameState.Register("TEAM", require "UI.TeamScene")
    GameState.Register("RANKING", require "UI.RankingScene")
    GameState.Register("WU_DAO", require "UI.WuDaoScene")
    GameState.Register("SOUL", require "UI.SoulScene")
    GameState.Register("GEM", require "UI.GemScene")
    GameState.Register("GUIDE", require "UI.GuideScene")
    GameState.Register("TONGTAIN", require "UI.TongtianScene")
    GameState.Register("TONGTIAN", require "UI.TongtianScene")

    print("[Standalone] Loaded " .. GameState.CountStates() .. " scenes")

    -- 启动时立即触发云端存档加载（clientCloud 在 Standalone 模式下可用）
    Save.Load(function(player, source)
        print("[Standalone] Save loaded, source=" .. source)
        -- 通知 LoginScene 刷新 UI（如果当前在登录界面）
        if GameState.GetCurrent() == "LOGIN" then
            local LoginScene = require "UI.LoginScene"
            if LoginScene.OnCloudDataReady then
                LoginScene.OnCloudDataReady()
            end
        end
    end)

    -- 进入登录界面
    GameState.ChangeState("LOGIN")

    -- 初始化音频管理器
    AudioManager.Init(scene_)

    -- 初始化地图编辑器
    IsoMapEditor.Init({
        tileFolder = "Tiles",
        buttonSize = 50,
        buttonRight = 10,
        buttonBottom = 70,
        buttonLabel = "地图",
        autoSave = true,
    })

    -- 初始化反作弊时间基准（SERVER_DATE）
    -- 单机模式下每帧更新确保一致性，客户端篡改系统时钟后最多在当前帧内短暂生效
    _G.SERVER_DATE = os.date("%Y%m%d")
    local serverDateTimer_ = 0

    print("[Standalone] SERVER_DATE initialized: " .. tostring(_G.SERVER_DATE))

    -- 订阅更新事件
    SubscribeToEvent("Update", "HandleUpdate")
    SubscribeToEvent("KeyDown", "HandleKeyDown")

    print("=== [WenDaoXianJing] Game Started (Standalone Mode) ===")
end

function Standalone.Stop()
    GameState.Cleanup()
    UI.Shutdown()
    print("=== [WenDaoXianJing] Game Stopped ===")
end

---@param eventType string
---@param eventData UpdateEventData
function HandleUpdate(eventType, eventData)
    local dt = eventData["TimeStep"]:GetFloat()

    -- 地图编辑器更新
    IsoMapEditor.Update(dt)
    if IsoMapEditor.IsActive() then return end

    GameState.Update(dt)
    AudioManager.Update(dt)

    -- SaveSystem 处理加载超时 + 自动存档
    Save.Update(dt)

    -- 反作弊：定期重刷 SERVER_DATE（每秒最多刷新一次）
    serverDateTimer_ = serverDateTimer_ + dt
    if serverDateTimer_ >= 1.0 then
        serverDateTimer_ = 0
        local newDate = os.date("%Y%m%d")
        if _G.SERVER_DATE ~= newDate then
            _G.SERVER_DATE = newDate
            print("[Standalone] SERVER_DATE auto-refreshed: " .. tostring(_G.SERVER_DATE))
        end
    end
end

---@param eventType string
---@param eventData KeyDownEventData
function HandleKeyDown(eventType, eventData)
    local key = eventData["Key"]:GetInt()
    if IsoMapEditor.HandleKeyDown(key) then return end
end

--- 暴露给 MainScene 使用的地图编辑器入口
function Standalone.GetMapEditor()
    return IsoMapEditor
end

return Standalone

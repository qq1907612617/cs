-- ============================================================================
-- LoginScene.lua - 登录界面
-- 仙侠风全屏背景 + 游戏Logo + 金色渐变按钮
-- 存档加载由 SaveSystem（clientCloud 直连）处理，超时/回退已内置
-- ============================================================================

local UI = require("urhox-libs/UI")
local GameConfig = require "Config.GameConfig"
local PlayerData = require "Core.PlayerData"
local Save       = require "Core.SaveSystem"
local C = GameConfig.Colors
local S = GameConfig.Sizes

---@class LoginScene
LoginScene = {}

local root_ = nil
local btnRef_ = nil         -- 主按钮引用，用于动态更新文本
local statusRef_ = nil      -- 状态提示 Label 引用
local waitingCloud_ = false -- 是否正在等待云端数据

-- ============================================================================
-- 内部：构建 UI
-- ============================================================================

--- 根据当前数据状态确定按钮文本和点击行为
local function GetLoginState()
    -- SaveSystem 正在加载中 → 等待
    if Save.IsLoading() then
        return "waiting", ""
    end

    -- 检查内存中是否已有角色数据
    local p = PlayerData.GetPlayer()
    if p and p.name and p.name ~= "" then
        return "enter", p.name
    else
        return "create", ""
    end
end

local function BuildUI()
    local state, playerName = GetLoginState()

    local btnText, statusText
    if state == "waiting" then
        btnText = "连接服务器中..."
        statusText = "正在加载云端存档数据..."
        waitingCloud_ = true
    elseif state == "enter" then
        btnText = "进入游戏 - " .. playerName
        statusText = nil
        waitingCloud_ = false
    else
        btnText = "点击开始游戏"
        statusText = nil
        waitingCloud_ = false
    end

    local bottomChildren = {}

    -- 状态提示（等待中显示）
    if statusText then
        statusRef_ = UI.Label {
            id = "loginStatus",
            text = statusText,
            fontSize = S.FONT_SMALL or 12,
            fontColor = {220, 200, 160, 200},
            marginBottom = 8,
        }
        table.insert(bottomChildren, statusRef_)
    else
        statusRef_ = nil
    end

    -- 主按钮
    btnRef_ = UI.Button {
        id = "loginBtn",
        text = btnText,
        width = 220,
        height = 48,
        fontSize = S.FONT_BODY,
        textColor = C.TEXT_WHITE,
        backgroundColor = state == "waiting" and {120, 110, 90, 180} or C.GOLD_PRIMARY,
        hoverBackgroundColor = C.GOLD_ACCENT,
        pressedBackgroundColor = C.GOLD_DARK,
        borderRadius = S.RADIUS_LG,
        backgroundGradient = state ~= "waiting" and {
            type = "linear",
            direction = "to-bottom",
            from = C.GOLD_ACCENT,
            to = C.GOLD_PRIMARY,
        } or nil,
        boxShadow = state ~= "waiting" and {
            { x = 0, y = 3, blur = 10, spread = 0, color = {160, 110, 40, 120} },
        } or nil,
        transition = "scale 0.15s easeOut",
        disabled = (state == "waiting"),
        onClick = function(self)
            if state == "waiting" then return end
            if state == "enter" then
                GameState.ChangeState("MAIN_SCENE")
            else
                GameState.ChangeState("CHAR_CREATE")
            end
        end,
    }
    table.insert(bottomChildren, btnRef_)

    -- 版本号
    table.insert(bottomChildren, UI.Label {
        text = "v1.0.0",
        fontSize = S.FONT_TINY,
        fontColor = {200, 190, 170, 120},
        marginTop = 20,
    })

    root_ = UI.Panel {
        width = "100%", height = "100%",
        children = {
            -- 全屏背景图
            UI.Panel {
                width = "100%", height = "100%",
                position = "absolute", top = 0, left = 0,
                backgroundImage = GameConfig.Assets.LOGIN_BG,
                backgroundFit = "cover",
            },

            -- 半透明遮罩层 (让文字更清晰)
            UI.Panel {
                width = "100%", height = "100%",
                position = "absolute", top = 0, left = 0,
                backgroundGradient = {
                    type = "linear",
                    direction = "to-bottom",
                    from = {0, 0, 0, 30},
                    to = {0, 0, 0, 120},
                },
                pointerEvents = "none",
            },

            -- 主内容区
            UI.Panel {
                width = "100%", height = "100%",
                justifyContent = "center",
                alignItems = "center",
                gap = 20,
                pointerEvents = "box-none",
                children = {
                    -- 游戏 Logo
                    UI.Panel {
                        width = 220, height = 110,
                        backgroundImage = GameConfig.Assets.GAME_LOGO,
                        backgroundFit = "contain",
                        marginBottom = 30,
                    },

                    -- 副标题
                    UI.Label {
                        text = "修仙问道，征战仙境",
                        fontSize = S.FONT_SUBTITLE,
                        fontColor = C.TEXT_GOLD,
                        textShadow = { offsetX = 1, offsetY = 2, blur = 3, color = {0, 0, 0, 160} },
                    },
                },
            },

            -- 底部按钮区
            UI.Panel {
                width = "100%",
                position = "absolute",
                bottom = 80, left = 0,
                alignItems = "center",
                gap = 16,
                pointerEvents = "box-none",
                children = bottomChildren,
            },
        },
    }

    UI.SetRoot(root_, true)
end

-- ============================================================================
-- 公开 API
-- ============================================================================

function LoginScene.OnEnter()
    print("[LoginScene] Enter")

    -- 兜底：确保 SaveSystem 已触发加载（防止入口遗漏调用 Save.Load()）
    -- Save.Load() 内部有防重入：已加载完则直接回调、正在加载则仅替换回调
    if not Save.IsLoaded() and not Save.IsLoading() then
        print("[LoginScene] SaveSystem not started yet, triggering Load()")
        Save.Load(function(player, source)
            print("[LoginScene] Save.Load callback, source=" .. source)
            if root_ then
                waitingCloud_ = false
                BuildUI()
            end
        end)
    end

    BuildUI()
end

function LoginScene.OnExit()
    print("[LoginScene] Exit")
    root_ = nil
    btnRef_ = nil
    statusRef_ = nil
    waitingCloud_ = false
end

--- 云端数据加载完毕后由 Client.lua 调用，刷新登录界面
function LoginScene.OnCloudDataReady()
    print("[LoginScene] Cloud data ready, refreshing UI")
    if root_ then
        waitingCloud_ = false
        BuildUI()
    end
end

function LoginScene.OnUpdate(dt)
    if not waitingCloud_ then return end

    -- SaveSystem 内部已处理超时（3 秒），这里只需轮询检测状态变化即可
    if not Save.IsLoading() then
        print("[LoginScene] SaveSystem loading finished, refreshing UI")
        waitingCloud_ = false
        BuildUI()
    end
end

return LoginScene

-- ============================================================================
-- GameState.lua - 场景状态机
-- 管理游戏场景切换 (登录/创角/主界面/战斗等)
-- ============================================================================

local UI = require("urhox-libs/UI")

---@class GameState
GameState = GameState or {}

local states_ = {}
local currentState_ = nil
local currentName_ = ""
local initialized_ = false
local changingState_ = false  -- 重入保护

function GameState.Init()
    states_ = {}
    currentState_ = nil
    currentName_ = ""
    initialized_ = true
    print("[GameState] Initialized")
end

function GameState.Register(name, handler)
    if not initialized_ then
        GameState.Init()
    end
    states_[name] = handler
    print("[GameState] Registered state: " .. name)
end

function GameState.ChangeState(newState, ...)
    if not states_[newState] then
        print("[GameState] ERROR: State not found: " .. newState)
        return
    end

    -- 重入保护：防止 OnExit/OnEnter 内部再次调用 ChangeState 导致递归
    if changingState_ then
        print("[GameState] WARNING: Reentrant ChangeState blocked! current=" .. currentName_ .. " requested=" .. newState)
        return
    end
    changingState_ = true

    -- 退出当前状态
    if currentState_ and currentState_.OnExit then
        print("[GameState] Exiting: " .. currentName_)
        currentState_.OnExit()
    end

    -- 清理残留的 overlay（Modal 等）—— UI.SetRoot 不会自动清理 overlayStack_，
    -- 残留的 overlay 会在新场景中拦截所有输入导致卡死
    local overlayStack = UI.GetOverlayStack()
    if overlayStack and #overlayStack > 0 then
        print("[GameState] Clearing " .. #overlayStack .. " stale overlay(s) before entering " .. newState)
        while #overlayStack > 0 do
            local top = overlayStack[#overlayStack]
            if top and top.Close then
                top:Close()  -- Modal:Close 内部会调用 PopOverlay
            else
                UI.PopOverlay()  -- 非 Modal overlay 直接弹出
            end
        end
    end

    -- 进入新状态
    currentName_ = newState
    currentState_ = states_[newState]

    if currentState_.OnEnter then
        print("[GameState] Entering: " .. newState)
        currentState_.OnEnter(...)
    end

    changingState_ = false
end

function GameState.Update(dt)
    if currentState_ and currentState_.OnUpdate then
        currentState_.OnUpdate(dt)
    end
end


function GameState.HasState(name)
    return states_[name] ~= nil
end

function GameState.CountStates()
    local count = 0
    for _ in pairs(states_) do count = count + 1 end
    return count
end

function GameState.GetCurrent()
    return currentName_
end

function GameState.Cleanup()
    if currentState_ and currentState_.OnExit then
        currentState_.OnExit()
    end
    -- 清理残留 overlay
    local overlayStack = UI.GetOverlayStack()
    if overlayStack then
        while #overlayStack > 0 do
            local top = overlayStack[#overlayStack]
            if top and top.Close then
                top:Close()
            else
                UI.PopOverlay()
            end
        end
    end
    states_ = {}
    currentState_ = nil
    currentName_ = ""
    initialized_ = false
    print("[GameState] Cleaned up")
end

return GameState

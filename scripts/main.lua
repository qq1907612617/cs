-- ============================================================================
-- main.lua - 问道仙境 入口文件
-- 根据运行模式分发到 Server / Client / Standalone
-- ============================================================================

local Settings = require("network.Settings")

---@type table
local Module = nil

function Start()
    if Settings.IsServer() then
        -- 服务端模式（Headless，无渲染）
        print("[Main] Starting in SERVER mode")
        Module = require("network.Server")
    elseif Settings.IsClient() then
        -- 客户端模式（联网）
        print("[Main] Starting in CLIENT mode")
        Module = require("network.Client")
    else
        -- 单机模式（默认，保持原有逻辑）
        print("[Main] Starting in STANDALONE mode")
        Module = require("network.Standalone")
    end

    if Module then
        Module.Start()
    end
end

function Stop()
    if Module and Module.Stop then
        Module.Stop()
    end
end

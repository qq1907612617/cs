---
name: persistent-world-guide
description: >
  UrhoX persistent_world 多人游戏开发避坑指南。
  Use when users need to (1) 开发 persistent_world 常驻服多人游戏,
  (2) 解决多人游戏连接/身份/存档问题,
  (3) 排查 ClientConnected/ClientIdentity 时序问题,
  (4) 配置 serverCloud 数据持久化,
  (5) 处理 persistent_world 模式下脚本加载时序,
  (6) 实现多人游戏的玩家数据存读档。
---

# Persistent World 多人游戏开发避坑指南

> 本指南总结了 persistent_world 模式下开发多人游戏的核心陷阱和解决方案。
> **读完本文可避免 90% 的多人游戏连接/存档 Bug。**

---

## 坑 #1: ClientConnected 中拿不到 userId（最致命）

### 问题

`ClientConnected` 事件触发时，玩家身份信息（identity）**尚未注入**。此时读取 `connection.identity["user_id"]` 会得到 nil 或空值。

### 正确做法

```
事件时序: ClientConnected → ClientIdentity → (可用 userId)
                ↑                    ↑
          仅 TCP 连接建立       身份认证完成，userId 可用
```

```lua
-- ❌ 错误：在 ClientConnected 中读 userId
function HandleClientConnected(eventType, eventData)
    local conn = eventData["Connection"]:GetPtr("Connection")
    local userId = conn.identity["user_id"]:GetInt64()  -- nil/crash\!
end

-- ✅ 正确：在 ClientIdentity 中读 userId
function HandleClientIdentity(eventType, eventData)
    local conn = eventData["Connection"]:GetPtr("Connection")
    local identity = conn:GetIdentity()
    local userIdVar = identity and identity["user_id"]
    if userIdVar and not userIdVar:IsEmpty() then
        local userId = userIdVar:GetInt64()
        -- ✅ 现在可以安全使用 userId
    end
end
```

### 订阅方式

```lua
function Start()
    SubscribeToEvent("ClientConnected", "HandleClientConnected")       -- 仅做连接记录
    SubscribeToEvent("ClientIdentity", "HandleClientIdentity")         -- ✅ 在这里获取 userId
    SubscribeToEvent("ClientDisconnected", "HandleClientDisconnected")
end
```

### 规则

- **ClientConnected**: 只做连接登记（记录 connection 对象），**不要读 identity**
- **ClientIdentity**: 获取 userId，触发数据加载
- **identity 访问必须做空值检查**：`userIdVar:IsEmpty()` 防止空 Variant 调用 `GetInt64()` 崩溃

---

## 坑 #2: persistent_world 脚本加载晚于连接建立

### 问题

persistent_world 模式下，服务器持续运行，玩家随时加入退出。**关键问题**：

```
普通匹配模式:        服务器启动 → 脚本加载 → 玩家连接    (时序正确)
persistent_world:   服务器启动 → 玩家连接 → 脚本加载    (时序反了！)
```

服务端和客户端脚本的 `Start()` 执行时，`ClientConnected` 和 `ClientIdentity` 事件**可能已经触发过了**，`SubscribeToEvent` 订阅不到。

### 正确做法：三重保险

```lua
function ServerStart()
    -- 第 1 重：订阅未来的事件
    SubscribeToEvent("ClientConnected", "HandleClientConnected")
    SubscribeToEvent("ClientIdentity", "HandleClientIdentity")
    SubscribeToEvent("CLIENT_READY", "HandleClientReady")   -- 自定义备用握手

    -- 第 2 重：扫描已连接的客户端（处理脚本加载前就连上的玩家）
    local existingClients = network:GetClientConnections()
    if existingClients then
        for _, conn in ipairs(existingClients) do
            -- 尝试读取 identity（可能已可用）
            local identity = conn:GetIdentity()
            local userIdVar = identity and identity["user_id"]
            if userIdVar and not userIdVar:IsEmpty() then
                local userId = userIdVar:GetInt64()
                if userId and userId ~= 0 then
                    -- ✅ 已有 userId，直接处理
                    RegisterPlayer(conn, userId)
                end
            end
            -- 如果 userId 还没有，等待 ClientIdentity 或 CLIENT_READY
        end
    end
end
```

**客户端同理**：

```lua
function ClientStart()
    -- 检查是否已经连接到服务器
    local existingConn = network:GetServerConnection()
    if existingConn then
        -- ✅ persistent_world 模式：连接已存在
        serverConnection_ = existingConn
        -- 延迟发送 CLIENT_READY，给服务端脚本初始化时间
        clientReadyDelay_ = 0.5
    end

    -- 同时订阅正常连接事件（防止重连）
    SubscribeToEvent("ServerConnected", "HandleServerConnected")
end
```

### 第 3 重保险：CLIENT_READY 握手

客户端主动发一个自定义事件通知服务器"我准备好了"：

```lua
-- 客户端：延迟 0.5 秒后发送
function Client.SendClientReady()
    if clientReadySent_ then return end
    clientReadySent_ = true
    local data = VariantMap()
    serverConnection_:SendRemoteEvent("CLIENT_READY", true, data)
end

-- 服务端：收到后再次尝试获取 userId
function HandleClientReady(eventType, eventData)
    local conn = eventData["Connection"]:GetPtr("Connection")
    local identity = conn:GetIdentity()
    -- 此时 identity 大概率已可用
    local userIdVar = identity and identity["user_id"]
    if userIdVar and not userIdVar:IsEmpty() then
        local userId = userIdVar:GetInt64()
        RegisterPlayer(conn, userId)
    end
end
```

### 规则

- **永远不要只依赖事件订阅**，必须在 Start() 中主动扫描已有连接
- **客户端**用 `network:GetServerConnection()` 检查已有连接
- **服务端**用 `network:GetClientConnections()` 扫描已连接的客户端
- **CLIENT_READY 握手**是第三重保险，覆盖前两种都失败的极端情况

---

## 坑 #3: clientCloud 在 persistent_world 中不可用

### 问题

`clientCloud` 是引擎在客户端注入的云存储全局变量。但在 **persistent_world 模式**下，`clientCloud` 始终为 `nil`。

```lua
-- ❌ persistent_world 模式下永远是 nil
if clientCloud then
    clientCloud:Set("score", 100)  -- 永远不会执行
end
```

### 正确做法：serverCloud 中继架构

persistent_world 必须用 **serverCloud**（服务端云存储），通过 Remote Events 中继数据：

```
客户端                          服务端
  |                               |
  |  SaveRequest (Remote Event)   |
  | ----------------------------->|
  |                               |  serverCloud:BatchSet(userId, data)
  |                               |  serverCloud:BatchCommit()
  |  SaveResponse (Remote Event)  |
  | <-----------------------------|
  |                               |
  |  (页面刷新/重连)               |
  |                               |
  |  CLIENT_READY                 |
  | ----------------------------->|
  |                               |  serverCloud:BatchGet(userId)
  |  LOAD_RESULT (Remote Event)   |
  | <-----------------------------|
```

**服务端存档**：

```lua
function HandleSaveRequest(eventType, eventData)
    local conn = eventData["Connection"]:GetPtr("Connection")
    local userId = GetUserIdByConnection(conn)
    if not userId then return end  -- 未知客户端，拒绝

    local jsonStr = eventData["Data"]:GetString()

    -- 使用 serverCloud 存储
    serverCloud:Set(userId, "player_data", jsonStr, {
        onSuccess = function()
            local resp = VariantMap()
            resp["Success"] = Variant(true)
            conn:SendRemoteEvent("SAVE_RESPONSE", true, resp)
        end,
        onError = function(err)
            local resp = VariantMap()
            resp["Success"] = Variant(false)
            resp["Error"] = Variant(err)
            conn:SendRemoteEvent("SAVE_RESPONSE", true, resp)
        end
    })
    serverCloud:BatchCommit("save player " .. tostring(userId))
end
```

**服务端读档**：

```lua
function LoadAndSendPlayerData(conn, userId)
    serverCloud:Get(userId, "player_data", {
        onSuccess = function(value)
            local resp = VariantMap()
            resp["Success"] = Variant(true)
            if value and value ~= "" then
                resp["HasData"] = Variant(true)
                resp["Data"] = Variant(value)
            else
                resp["HasData"] = Variant(false)
            end
            conn:SendRemoteEvent("LOAD_RESULT", true, resp)
        end,
        onError = function(err)
            local resp = VariantMap()
            resp["Success"] = Variant(false)
            conn:SendRemoteEvent("LOAD_RESULT", true, resp)
        end
    })
    serverCloud:BatchCommit("load player " .. tostring(userId))
end
```

### 规则

| 模式 | 存档方案 |
|------|---------|
| 单机模式 | 本地 File 读写（`recipes/file-storage.md`） |
| 匹配模式 | `clientCloud`（客户端直接操作） |
| **persistent_world** | **`serverCloud` + Remote Events 中继** |

---

## 坑 #4: 重复加载/发送数据

### 问题

由于三重保险机制，同一个客户端可能触发多次 `LoadAndSendPlayerData`（比如 ClientIdentity 和 CLIENT_READY 都成功拿到了 userId）。

### 正确做法：去重表

```lua
local dataSent_ = {}  -- connKey -> true

function LoadAndSendPlayerData(conn, connKey, userId)
    if dataSent_[connKey] then
        print("[Server] Already sent to " .. connKey .. ", skip")
        return
    end
    dataSent_[connKey] = true
    -- ... 执行实际加载逻辑
end

-- 断开连接时清理
function HandleClientDisconnected(eventType, eventData)
    local conn = eventData["Connection"]:GetPtr("Connection")
    local key = ConnKey(conn)
    dataSent_[key] = nil
    -- ... 其他清理
end
```

---

## 坑 #5: Lua local 函数定义顺序

### 问题

Lua 的 `local function` 必须在引用它的函数**之前**定义，否则闭包捕获不到。

```lua
-- ❌ 错误：ConnKey 在 ServerStart 之后定义
function ServerStart()
    local key = ConnKey(conn)  -- ConnKey 是 nil！
end

local function ConnKey(conn)
    return tostring(conn:GetAddress()) .. ":" .. tostring(conn:GetPort())
end
```

### 正确做法

```lua
-- ✅ 正确：工具函数放在最前面
local function ConnKey(conn)
    return tostring(conn:GetAddress()) .. ":" .. tostring(conn:GetPort())
end

local function FindConnectionByUserId(targetUserId)
    -- ...
end

-- 然后再定义使用它们的函数
function ServerStart()
    local key = ConnKey(conn)  -- ✅ 正常工作
end
```

---

## 坑 #6: identity 访问的空值防护

### 问题

`connection:GetIdentity()` 返回 VariantMap，但 `identity["user_id"]` 可能是空 Variant。直接调用 `GetInt64()` 会崩溃。

### 正确做法：完整的空值检查链

```lua
local function SafeGetUserId(connection)
    local identity = connection:GetIdentity()
    if not identity then return nil end

    local userIdVar = identity["user_id"]
    if not userIdVar then return nil end
    if userIdVar:IsEmpty() then return nil end

    local userId = userIdVar:GetInt64()
    if userId == 0 then return nil end

    return userId
end
```

### 规则

- **永远不要** `identity["user_id"]:GetInt64()` 一行写完
- **必须** 先检查 `identity`、`userIdVar`、`IsEmpty()`、`userId ~= 0`

---

## 坑 #7: 构建入口配置

### 问题

persistent_world 项目通常有 `main.lua`（全局入口）、`Client.lua`、`Server.lua` 多个文件。构建时的入口必须是包含全局 `Start()` 函数的文件。

### 正确做法

```lua
-- main.lua 中包含全局 Start()
function Start()
    if PERSISTENT_WORLD_KEY and PERSISTENT_WORLD_KEY ~= "" then
        require("network.Server").Start()   -- 服务端逻辑
    else
        require("network.Client").Start()   -- 客户端逻辑
    end
end
```

构建配置使用 `entry: "main.lua"`，**不要** 用 `entry_client` / `entry_server`。

---

## 完整架构模板

```
scripts/
├── main.lua                 # 全局 Start()，分发到 Server/Client
├── network/
│   ├── Shared.lua           # 共享事件名、常量、注册函数
│   ├── Server.lua           # 服务端逻辑（ServerStart + serverCloud）
│   └── Client.lua           # 客户端逻辑（ClientStart + UI）
├── Core/
│   ├── PlayerData.lua       # 玩家数据结构
│   └── SaveSystem.lua       # 存读档系统（封装 Remote Events）
└── Scenes/
    └── ...                  # 场景模块
```

---

## 检查清单

开发 persistent_world 多人游戏前，对照检查：

- [ ] userId 在 `ClientIdentity` 事件中获取，不是 `ClientConnected`
- [ ] Start() 中扫描了已连接的客户端（`network:GetClientConnections()`）
- [ ] 客户端 Start() 检查了已有连接（`network:GetServerConnection()`）
- [ ] 有 CLIENT_READY 备用握手机制
- [ ] 使用 `serverCloud` 而非 `clientCloud` 做数据持久化
- [ ] 有去重机制防止重复加载/发送数据
- [ ] identity 访问有完整的空值检查链
- [ ] local 工具函数定义在引用它们的函数之前
- [ ] 构建入口是包含全局 `Start()` 的 `main.lua`
- [ ] Remote Events 在接收方已 `RegisterRemoteEvent()`

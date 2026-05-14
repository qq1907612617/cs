# Persistent World 调试排查流程

## 存档不生效排查流程

```
症状：刷新页面后，玩家数据丢失（回到创建角色界面）
  │
  ├─ 检查 1: 服务端日志有没有 "ClientIdentity: userId=xxx"？
  │   ├─ 没有 → 坑 #1/#2：userId 获取失败
  │   │   ├─ 检查是否订阅了 ClientIdentity 事件
  │   │   ├─ 检查 Start() 是否扫描了已连接客户端
  │   │   └─ 检查 CLIENT_READY 备用机制是否存在
  │   │
  │   └─ 有 → 继续检查 2
  │
  ├─ 检查 2: 服务端日志有没有 "SaveRequest OK"？
  │   ├─ 没有 → 存档请求未到达服务端
  │   │   ├─ 客户端是否发送了 SaveRequest Remote Event？
  │   │   ├─ 服务端是否 RegisterRemoteEvent 了该事件？
  │   │   └─ 是否有 "SaveRequest from unknown client" → userId 映射表问题
  │   │
  │   └─ 有 → 继续检查 3
  │
  ├─ 检查 3: 重连后服务端日志有没有 "hasData=true"？
  │   ├─ 没有 (hasData=false) → serverCloud 数据未写入/读取失败
  │   │   ├─ BatchCommit 是否调用了？
  │   │   ├─ serverCloud:Set 的 key 和 serverCloud:Get 的 key 是否一致？
  │   │   └─ 检查 onError 回调是否有错误信息
  │   │
  │   └─ 有 → 继续检查 4
  │
  └─ 检查 4: 客户端日志有没有 "LOAD_RESULT received: success=true hasData=true"？
      ├─ 没有 → Remote Event 传输问题
      │   ├─ 客户端是否 RegisterRemoteEvent 了 LOAD_RESULT？
      │   └─ 数据是否超过 Remote Event 大小限制？
      │
      └─ 有但仍创建角色 → 客户端数据解析/状态判断逻辑问题
          ├─ JSON 解析是否成功？
          ├─ 状态机是否正确跳转到主场景而非创建角色？
          └─ PlayerData 是否正确初始化？
```

## 关键日志点

在开发阶段，建议在以下位置添加日志：

### 服务端必加日志

```lua
-- 1. 连接阶段
print("[Server] Client connected: " .. key)
print("[Server] ClientIdentity: userId=" .. tostring(userId))
print("[Server] CLIENT_READY from " .. key)

-- 2. 数据加载阶段
print("[Server] Loading data for userId=" .. tostring(userId))
print("[Server] Sent player data: hasData=" .. tostring(hasData))

-- 3. 数据保存阶段
print("[Server] SaveRequest from " .. key .. " userId=" .. tostring(userId))
print("[Server] SaveRequest OK: userId=" .. tostring(userId))
print("[Server] SaveRequest FAILED: " .. tostring(err))

-- 4. 断开连接
print("[Server] Client disconnected: " .. key .. " userId=" .. tostring(userId))
```

### 客户端必加日志

```lua
-- 1. 连接阶段
print("[Client] Already connected (persistent_world)")
print("[Client] Sent CLIENT_READY")

-- 2. 数据接收阶段
print("[Client] LOAD_RESULT: success=" .. tostring(success) .. " hasData=" .. tostring(hasData))

-- 3. 数据发送阶段
print("[Client] Sending SaveRequest, dataSize=" .. tostring(#jsonStr))
print("[Client] SaveResponse: success=" .. tostring(success))
```

## 超时参数参考

| 参数 | 建议值 | 说明 |
|------|--------|------|
| CLIENT_READY 延迟 | 0.3~0.5 秒 | 等待服务端脚本初始化 |
| 数据加载超时 | 5~8 秒 | 包含握手延迟 + serverCloud 请求时间 |
| 自动保存间隔 | 30~60 秒 | 避免过于频繁的 serverCloud 写入 |
| 脏数据检测间隔 | 每次数据变更时标记 | 只在数据变更时触发保存 |

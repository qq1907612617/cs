-- ============================================================================
-- SocialScene.lua - 社交界面（添加好友 / 好友列表 / 聊天）
-- 仙侠古卷风格，参照添加好友 UI 参考图
-- ============================================================================

local UI = require("urhox-libs/UI")
local GameConfig    = require "Config.GameConfig"
local PlayerData    = require "Core.PlayerData"
local SocialManager = require "Systems.SocialManager"
local ElementConfig = require "Config.ElementConfig"
local ActionClient  = require "network.ActionClient"

local C = GameConfig.Colors
local S = GameConfig.Sizes

---@class SocialScene
SocialScene = {}

local root_ = nil
local currentTab_ = "friends"
local chatChannel_ = "world"
local chatInput_ = ""
local selectedFriend_ = nil
local searchText_ = ""
local chatTarget_ = nil  -- 私聊对象 { id, name, ... }

-- ============================================================================
-- 仙侠古卷配色
-- ============================================================================
local PARCHMENT       = {225, 210, 180, 255}
local PARCHMENT_LIGHT = {235, 222, 195, 255}
local FRAME_BROWN     = {140, 100, 50, 255}
local FRAME_DARK      = {100, 65, 30, 255}
local FRAME_LIGHT     = {185, 150, 95, 255}
local TITLE_BAR_BG    = {145, 105, 50, 255}
local TEXT_DARK        = {45, 30, 18, 255}
local TEXT_BROWN       = {90, 60, 35, 255}
local TEXT_GOLD_BRIGHT = {220, 185, 60, 255}
local CARD_BG          = {215, 198, 168, 255}
local CARD_BORDER      = {175, 140, 85, 255}
local BTN_GOLD         = {195, 150, 55, 255}
local BTN_GOLD_DARK    = {165, 120, 40, 255}
local BTN_TEAL         = {75, 155, 145, 255}
local BTN_TEAL_DARK    = {55, 125, 115, 255}
local SEARCH_BG        = {200, 185, 155, 255}
local SEARCH_BORDER    = {170, 145, 100, 255}
local OVERLAY_BG       = {0, 0, 0, 120}
local DIVIDER_COLOR    = {170, 145, 100, 80}
local RED_BADGE        = {210, 55, 45, 255}
local ONLINE_GREEN     = {60, 180, 60, 255}
local OFFLINE_GRAY     = {140, 125, 100, 255}

-- ============================================================================
-- 头像映射：每个好友 id → 头像贴图路径
-- ============================================================================
local FriendAvatarMap = {
    ["npc_001"] = "image/friend_avatar_05_20260429124329.png",  -- 剑意无双 - 武将
    ["npc_002"] = "image/friend_avatar_02_20260429124107.png",  -- 云中仙 - 蓝色仙女
    ["npc_003"] = "image/friend_avatar_04_20260429124258.png",  -- 落花流水 - 紫衣少女
    ["npc_004"] = "image/friend_avatar_03_20260429124231.png",  -- 烈焰狂刀 - 白衣书生(暂)
    ["npc_005"] = "image/friend_avatar_01_20260429124023.png",  -- 厚土真人 - 粉衣仙女
    ["npc_006"] = "image/friend_avatar_02_20260429124107.png",  -- 明月清风
    ["npc_007"] = "image/friend_avatar_03_20260429124231.png",  -- 逍遥散人
    ["npc_008"] = "image/friend_avatar_04_20260429124258.png",  -- 碧落仙子
}

local DefaultAvatar = "image/friend_avatar_01_20260429124023.png"

local function GetFriendAvatar(friendId)
    return FriendAvatarMap[friendId] or DefaultAvatar
end

-- ============================================================================
-- 标签配置
-- ============================================================================
local TabList = {
    { key = "friends", label = "好友" },
    { key = "black",   label = "黑名" },
    { key = "chat",    label = "聊天" },
    { key = "guild",   label = "帮派" },
}

local ChatChannels = {
    { key = "world",  label = "世界" },
    { key = "guild",  label = "帮派" },
    { key = "team",   label = "队伍" },
    { key = "system", label = "系统" },
}

-- ============================================================================
-- 辅助函数
-- ============================================================================
local function ShowToast(msg, variant)
    UI.Toast.Show(msg, { variant = variant or "info" })
end

local function ElementName(elem)
    local e = ElementConfig.GetElement(elem)
    return e and e.fullName or elem or ""
end

local function StatusColor(status)
    if status == "online" then return ONLINE_GREEN end
    if status == "busy"   then return {220, 180, 40, 255} end
    return OFFLINE_GRAY
end

local function StatusText(status)
    if status == "online" then return "在线" end
    if status == "busy"   then return "忙碌" end
    return "离线"
end

-- 门派映射（根据五行元素）
local function GetFaction(element)
    local factions = {
        gold  = "金光洞",
        wood  = "万木林",
        water = "碧波潭",
        fire  = "赤炎殿",
        earth = "厚土宗",
    }
    return factions[element] or "散修"
end

-- ============================================================================
-- 顶部标题栏（仿参考图：棕底金字 + 关闭按钮）
-- ============================================================================
local function CreateTitleBar(titleText)
    return UI.Panel {
        width = "100%",
        height = 50,
        flexDirection = "row",
        alignItems = "center",
        justifyContent = "center",
        backgroundColor = TITLE_BAR_BG,
        borderBottomWidth = 2,
        borderColor = FRAME_DARK,
        children = {
            -- 返回按钮
            UI.Panel {
                position = "absolute",
                left = 8, top = 0,
                height = 50,
                justifyContent = "center",
                children = {
                    UI.Button {
                        text = "< 返回",
                        variant = "text",
                        size = "sm",
                        fontColor = {255, 245, 220, 255},
                        onClick = function()
                            if GameState then
                                GameState.ChangeState("MAIN_SCENE")
                            end
                        end,
                    },
                },
            },
            -- 标题
            UI.Label {
                text = titleText or "社交",
                fontSize = 22,
                color = {255, 245, 220, 255},
                fontWeight = "bold",
            },
            -- 关闭按钮
            UI.Panel {
                position = "absolute",
                right = 10, top = 0,
                height = 50,
                justifyContent = "center",
                children = {
                    UI.Panel {
                        width = 32, height = 32,
                        justifyContent = "center",
                        alignItems = "center",
                        borderRadius = 16,
                        onClick = function()
                            if GameState then
                                GameState.ChangeState("MAIN_SCENE")
                            end
                        end,
                        children = {
                            UI.Label {
                                text = "X",
                                fontSize = 18,
                                color = {255, 240, 210, 220},
                                fontWeight = "bold",
                            },
                        },
                    },
                },
            },
        },
    }
end

-- ============================================================================
-- 标签栏（仿参考图底部三标签）
-- ============================================================================
local function CreateTabBar()
    local tabs = {}
    for _, t in ipairs(TabList) do
        local isActive = t.key == currentTab_
        local extra = ""
        if t.key == "friends" then
            local online = SocialManager.GetOnlineCount()
            extra = "(" .. online .. ")"
        end

        table.insert(tabs, UI.Panel {
            flex = 1,
            height = 40,
            justifyContent = "center",
            alignItems = "center",
            backgroundColor = isActive and BTN_GOLD or {180, 160, 125, 180},
            borderRadius = 6,
            borderWidth = isActive and 2 or 1,
            borderColor = isActive and FRAME_DARK or CARD_BORDER,
            onClick = function()
                if currentTab_ ~= t.key then
                    currentTab_ = t.key
                    selectedFriend_ = nil
                    if t.key == "chat" then
                        chatChannel_ = "world"
                        chatTarget_ = nil
                    end
                    SocialScene.RebuildUI()
                end
            end,
            children = {
                UI.Label {
                    text = t.label .. extra,
                    fontSize = isActive and 16 or 15,
                    color = isActive and {255, 250, 235, 255} or TEXT_BROWN,
                    fontWeight = isActive and "bold" or "normal",
                },
            },
        })
    end

    return UI.Panel {
        width = "100%",
        flexDirection = "row",
        gap = 6,
        paddingHorizontal = 10,
        paddingVertical = 6,
        children = tabs,
    }
end

-- ============================================================================
-- 搜索栏（仿参考图：输入框 + 搜索按钮）
-- ============================================================================
local function CreateSearchBar()
    return UI.Panel {
        width = "100%",
        flexDirection = "row",
        alignItems = "center",
        gap = 8,
        paddingHorizontal = 12,
        paddingVertical = 8,
        children = {
            -- 搜索输入框
            UI.Panel {
                flex = 1,
                height = 38,
                flexDirection = "row",
                alignItems = "center",
                backgroundColor = SEARCH_BG,
                borderRadius = 19,
                borderWidth = 1.5,
                borderColor = SEARCH_BORDER,
                paddingHorizontal = 12,
                children = {
                    -- 搜索图标
                    UI.Label {
                        text = "🔍",
                        fontSize = 15,
                        marginRight = 6,
                    },
                    UI.TextField {
                        flex = 1,
                        placeholder = "搜索好友...",
                        value = searchText_,
                        fontSize = 14,
                        onChange = function(self, text)
                            searchText_ = text or ""
                        end,
                    },
                },
            },
            -- 搜索按钮
            UI.Panel {
                width = 60, height = 38,
                justifyContent = "center",
                alignItems = "center",
                backgroundColor = BTN_GOLD,
                borderRadius = 19,
                borderWidth = 1.5,
                borderColor = BTN_GOLD_DARK,
                onClick = function()
                    if searchText_ and #searchText_ > 0 then
                        ShowToast("搜索: " .. searchText_, "info")
                    end
                    SocialScene.RebuildUI()
                end,
                children = {
                    UI.Label {
                        text = "搜索",
                        fontSize = 14,
                        color = {255, 250, 235, 255},
                        fontWeight = "bold",
                    },
                },
            },
            -- 添加好友按钮
            UI.Panel {
                width = 60, height = 38,
                justifyContent = "center",
                alignItems = "center",
                backgroundColor = BTN_TEAL,
                borderRadius = 19,
                borderWidth = 1.5,
                borderColor = BTN_TEAL_DARK,
                onClick = function()
                    if not searchText_ or #searchText_ == 0 then ShowToast("请输入好友ID或昵称", "warning"); return end
                    ActionClient.SocialAddFriend(searchText_, function(ok, msg)
                        ShowToast(msg or (ok and "添加成功" or "添加失败"), ok and "success" or "error")
                        if ok then searchText_ = "" end
                        SocialScene.RebuildUI()
                    end)
                end,
                children = { UI.Label { text = "添加", fontSize = 14, color = {255, 250, 235, 255}, fontWeight = "bold" } },
            },
        },
    }
end

-- ============================================================================
-- 好友卡片（仿参考图：头像 + 名字/门派 + 等级）
-- ============================================================================
local function CreateFriendCard(friend)
    local isSelected = selectedFriend_ and selectedFriend_.id == friend.id
    local isOnline = friend.status == "online"
    local avatarPath = GetFriendAvatar(friend.id)
    local faction = GetFaction(friend.element)

    return UI.Panel {
        width = "100%",
        flexDirection = "row",
        alignItems = "center",
        padding = 10,
        marginBottom = 6,
        marginHorizontal = 12,
        backgroundColor = isSelected and {240, 228, 200, 255} or CARD_BG,
        borderRadius = 10,
        borderWidth = isSelected and 2.5 or 1.5,
        borderColor = isSelected and BTN_GOLD or CARD_BORDER,
        boxShadow = {
            { x = 0, y = 1, blur = 4, spread = 0, color = {0, 0, 0, 30} },
        },
        onClick = function()
            selectedFriend_ = (selectedFriend_ and selectedFriend_.id == friend.id) and nil or friend
            SocialScene.RebuildUI()
        end,
        children = {
            -- 头像容器（金色边框方形头像）
            UI.Panel {
                width = 52, height = 52,
                borderRadius = 6,
                borderWidth = 2,
                borderColor = BTN_GOLD,
                overflow = "hidden",
                backgroundColor = {180, 160, 130, 255},
                children = {
                    UI.Panel {
                        width = 52, height = 52,
                        backgroundImage = avatarPath,
                        backgroundFit = "cover",
                    },
                    -- 在线状态小点（右下角）
                    UI.Panel {
                        position = "absolute",
                        right = 2, bottom = 2,
                        width = 10, height = 10,
                        borderRadius = 5,
                        backgroundColor = StatusColor(friend.status),
                        borderWidth = 1,
                        borderColor = {255, 255, 255, 200},
                    },
                },
            },

            -- 名字与门派信息
            UI.Panel {
                flex = 1,
                marginLeft = 10,
                children = {
                    -- 名字行
                    UI.Label {
                        text = friend.name,
                        fontSize = 17,
                        color = isOnline and TEXT_DARK or OFFLINE_GRAY,
                        fontWeight = "bold",
                    },
                    -- 门派行
                    UI.Label {
                        text = "门派: " .. faction,
                        fontSize = 13,
                        color = TEXT_BROWN,
                        marginTop = 3,
                    },
                },
            },

            -- 等级标签
            UI.Panel {
                paddingHorizontal = 10,
                paddingVertical = 4,
                backgroundColor = {180, 155, 110, 200},
                borderRadius = 10,
                borderWidth = 1,
                borderColor = CARD_BORDER,
                children = {
                    UI.Label {
                        text = tostring(friend.level or 1) .. "级",
                        fontSize = 14,
                        color = TEXT_DARK,
                        fontWeight = "bold",
                    },
                },
            },
        },
    }
end

-- ============================================================================
-- 好友详情操作面板（选中好友后底部显示）
-- ============================================================================
local function CreateFriendActionBar()
    if not selectedFriend_ then return nil end

    return UI.Panel {
        width = "100%",
        flexDirection = "row",
        gap = 10,
        paddingHorizontal = 16,
        paddingVertical = 10,
        backgroundColor = {205, 190, 160, 255},
        borderTopWidth = 1.5,
        borderColor = CARD_BORDER,
        children = {
            -- 私聊按钮
            UI.Panel {
                flex = 1,
                height = 42,
                justifyContent = "center",
                alignItems = "center",
                backgroundColor = BTN_GOLD,
                borderRadius = 8,
                borderWidth = 1.5,
                borderColor = BTN_GOLD_DARK,
                onClick = function()
                    chatTarget_ = selectedFriend_
                    currentTab_ = "chat"
                    chatChannel_ = "private"
                    -- 生成私聊消息
                    local p = PlayerData.GetPlayer()
                    if p and chatTarget_ then
                        SocialManager.GeneratePrivateChat(p, chatTarget_.name)
                    end
                    selectedFriend_ = nil
                    SocialScene.RebuildUI()
                end,
                children = {
                    UI.Label {
                        text = "私聊",
                        fontSize = 16,
                        color = {255, 250, 235, 255},
                        fontWeight = "bold",
                    },
                },
            },
            -- 组队邀请按钮
            UI.Panel {
                flex = 1,
                height = 42,
                justifyContent = "center",
                alignItems = "center",
                backgroundColor = BTN_TEAL,
                borderRadius = 8,
                borderWidth = 1.5,
                borderColor = BTN_TEAL_DARK,
                onClick = function()
                    ActionClient.TeamInvite(selectedFriend_.id, function(ok, msg)
                        ShowToast(msg or (ok and "已发送组队邀请" or "邀请失败"), ok and "success" or "error")
                    end)
                end,
                children = { UI.Label { text = "组队", fontSize = 16, color = {255, 250, 235, 255}, fontWeight = "bold" } },
            },
            -- 拉黑按钮
            UI.Panel {
                flex = 1,
                height = 42,
                justifyContent = "center",
                alignItems = "center",
                backgroundColor = {185, 80, 65, 255},
                borderRadius = 8,
                borderWidth = 1.5,
                borderColor = {145, 55, 45, 255},
                onClick = function()
                    local name = selectedFriend_.name
                    ActionClient.Request("social_add_blacklist", { friendId = selectedFriend_.id, targetName = name }, function(ok, msg)
                        if ok then selectedFriend_ = nil end
                        ShowToast(msg or (ok and "已加入黑名单" or "拉黑失败"), ok and "success" or "error")
                        SocialScene.RebuildUI()
                    end)
                end,
                children = { UI.Label { text = "拉黑", fontSize = 16, color = {255, 250, 235, 255}, fontWeight = "bold" } },
            },
            -- 删除按钮
            UI.Panel {
                flex = 1,
                height = 42,
                justifyContent = "center",
                alignItems = "center",
                backgroundColor = BTN_TEAL,
                borderRadius = 8,
                borderWidth = 1.5,
                borderColor = BTN_TEAL_DARK,
                onClick = function()
                    local name = selectedFriend_.name
                    ActionClient.SocialRemoveFriend(selectedFriend_.id, function(ok, msg)
                        if ok then
                            selectedFriend_ = nil
                            ShowToast("已删除好友: " .. name, "info")
                        else
                            ShowToast(msg or "删除失败", "error")
                        end
                        SocialScene.RebuildUI()
                    end)
                end,
                children = {
                    UI.Label {
                        text = "删除",
                        fontSize = 16,
                        color = {255, 250, 235, 255},
                        fontWeight = "bold",
                    },
                },
            },
        },
    }
end

-- ============================================================================
-- 好友列表页
-- ============================================================================
local function BuildFriendsTab()
    local friends = SocialManager.GetFriends()
    local count, limit = SocialManager.GetFriendCount()

    -- 搜索过滤
    local filtered = {}
    for _, f in ipairs(friends) do
        if searchText_ == "" or string.find(f.name, searchText_, 1, true) then
            table.insert(filtered, f)
        end
    end

    -- 分组: 在线 -> 忙碌 -> 离线
    local online  = {}
    local busy    = {}
    local offline = {}
    for _, f in ipairs(filtered) do
        if f.status == "online" then
            table.insert(online, f)
        elseif f.status == "busy" then
            table.insert(busy, f)
        else
            table.insert(offline, f)
        end
    end

    local children = {}

    -- 好友数量统计条
    table.insert(children, UI.Panel {
        width = "100%",
        flexDirection = "row",
        justifyContent = "space-between",
        alignItems = "center",
        paddingHorizontal = 14,
        paddingVertical = 4,
        children = {
            UI.Label {
                text = "好友 " .. count .. "/" .. limit,
                fontSize = 13,
                color = TEXT_BROWN,
            },
            UI.Label {
                text = "在线 " .. SocialManager.GetOnlineCount() .. " 人",
                fontSize = 13,
                color = ONLINE_GREEN,
            },
        },
    })

    -- 分隔线
    table.insert(children, UI.Panel {
        width = "92%",
        height = 1,
        backgroundColor = DIVIDER_COLOR,
        alignSelf = "center",
        marginVertical = 4,
    })

    -- 在线好友
    for _, f in ipairs(online) do
        table.insert(children, CreateFriendCard(f))
    end
    -- 忙碌好友
    for _, f in ipairs(busy) do
        table.insert(children, CreateFriendCard(f))
    end
    -- 离线好友
    if #offline > 0 and (#online > 0 or #busy > 0) then
        table.insert(children, UI.Panel {
            width = "92%",
            height = 1,
            backgroundColor = DIVIDER_COLOR,
            alignSelf = "center",
            marginVertical = 4,
        })
        table.insert(children, UI.Label {
            text = "-- 离线 --",
            fontSize = 12,
            color = OFFLINE_GRAY,
            textAlign = "center",
            marginBottom = 4,
        })
    end
    for _, f in ipairs(offline) do
        table.insert(children, CreateFriendCard(f))
    end

    -- 空列表
    if #filtered == 0 then
        table.insert(children, UI.Panel {
            width = "100%",
            padding = 30,
            justifyContent = "center",
            alignItems = "center",
            children = {
                UI.Label {
                    text = searchText_ ~= "" and "未找到匹配的好友" or "暂无好友",
                    fontSize = 16,
                    color = TEXT_BROWN,
                },
                UI.Label {
                    text = "在世界频道结交志同道合的仙友吧",
                    fontSize = 13,
                    color = OFFLINE_GRAY,
                    marginTop = 6,
                },
            },
        })
    end

    return children
end

-- ============================================================================
-- 黑名单页
-- ============================================================================
local function BuildBlacklistTab()
    local list = SocialManager.GetBlacklist()
    local children = {}
    table.insert(children, UI.Label { text = "黑名单 " .. tostring(#list) .. " 人", fontSize = 16, color = TEXT_DARK, fontWeight = "bold", marginLeft = 14, marginTop = 10, marginBottom = 6 })
    for _, b in ipairs(list) do
        table.insert(children, UI.Panel {
            width = "92%", alignSelf = "center", padding = 10, marginBottom = 6,
            flexDirection = "row", alignItems = "center", backgroundColor = CARD_BG,
            borderRadius = 8, borderWidth = 1.5, borderColor = CARD_BORDER,
            children = {
                UI.Label { flex = 1, text = tostring(b.name or b.id), fontSize = 15, color = TEXT_DARK, fontWeight = "bold" },
                UI.Panel { width = 70, height = 34, justifyContent = "center", alignItems = "center", backgroundColor = BTN_GOLD, borderRadius = 7,
                    onClick = function()
                        ActionClient.Request("social_remove_blacklist", { friendId = b.id }, function(ok, msg)
                            ShowToast(msg or (ok and "已移出黑名单" or "操作失败"), ok and "success" or "error")
                            SocialScene.RebuildUI()
                        end)
                    end,
                    children = { UI.Label { text = "移出", fontSize = 14, color = {255,250,235,255}, fontWeight = "bold" } },
                },
            },
        })
    end
    if #list == 0 then
        table.insert(children, UI.Panel { width = "100%", padding = 30, alignItems = "center", children = { UI.Label { text = "暂无黑名单", fontSize = 16, color = TEXT_BROWN } } })
    end
    return children
end

-- ============================================================================
-- 帮派Tab
-- ============================================================================
local function BuildGuildTab()
    local GuildManager = require "Systems.GuildManager"
    local p = PlayerData.GetPlayer()
    if not p then return {} end
    GuildManager.EnsureGuildData(p)

    local inGuild = GuildManager.IsInGuild()
    local children = {}

    if inGuild then
        table.insert(children, UI.Panel {
            width = "92%",
            padding = 14,
            backgroundColor = CARD_BG,
            borderRadius = 10,
            borderWidth = 1.5,
            borderColor = CARD_BORDER,
            alignSelf = "center",
            marginTop = 10,
            children = {
                UI.Label { text = "我的帮派", fontSize = 18, color = TEXT_DARK, fontWeight = "bold" },
                UI.Label { text = "帮派信息加载中...", fontSize = 13, color = TEXT_BROWN, marginTop = 4 },
                UI.Panel {
                    width = "100%",
                    height = 40,
                    justifyContent = "center",
                    alignItems = "center",
                    backgroundColor = BTN_GOLD,
                    borderRadius = 8,
                    marginTop = 10,
                    onClick = function() GameState.ChangeState("GUILD") end,
                    children = {
                        UI.Label { text = "前往帮派", fontSize = 16, color = {255, 250, 235, 255}, fontWeight = "bold" },
                    },
                },
            },
        })
    else
        local GuildData = require "Config.GuildData"
        local npcGuilds = GuildData.NPCGuilds or {}
        table.insert(children, UI.Label {
            text = "加入帮派",
            fontSize = 18,
            color = TEXT_DARK,
            fontWeight = "bold",
            marginLeft = 14,
            marginTop = 10,
            marginBottom = 6,
        })

        for _, guild in ipairs(npcGuilds) do
            table.insert(children, UI.Panel {
                width = "92%",
                padding = 10,
                backgroundColor = CARD_BG,
                borderRadius = 8,
                borderWidth = 1.5,
                borderColor = CARD_BORDER,
                marginBottom = 6,
                alignSelf = "center",
                flexDirection = "row",
                alignItems = "center",
                children = {
                    UI.Label { text = guild.name, fontSize = 16, color = TEXT_DARK, fontWeight = "bold", flex = 1 },
                    UI.Label { text = "成员:" .. (guild.memberCount or 0) .. "/" .. (guild.maxMembers or 30), fontSize = 13, color = TEXT_BROWN },
                    UI.Panel {
                        width = 52, height = 32,
                        justifyContent = "center",
                        alignItems = "center",
                        backgroundColor = BTN_GOLD,
                        borderRadius = 6,
                        marginLeft = 8,
                        onClick = function()
                            ActionClient.GuildJoin(guild.id, function(ok, msg)
                                UI.Toast.Show(msg or (ok and "加入成功" or "加入失败"), { variant = ok and "success" or "error" })
                                if ok then SocialScene.RebuildUI() end
                            end)
                        end,
                        children = {
                            UI.Label { text = "加入", fontSize = 14, color = {255, 250, 235, 255}, fontWeight = "bold" },
                        },
                    },
                },
            })
        end
    end

    return children
end

-- ============================================================================
-- 聊天消息气泡（仿参考图：左侧好友头像+气泡 / 右侧自己气泡+头像）
-- ============================================================================

-- 自己的头像（用玩家头像）
local SelfAvatar = "image/friend_avatar_05_20260429124329.png"

-- 根据发送者名字查找头像
local SenderAvatarMap = {
    ["剑意无双"] = "image/friend_avatar_05_20260429124329.png",
    ["云中仙"]   = "image/friend_avatar_02_20260429124107.png",
    ["落花流水"] = "image/friend_avatar_04_20260429124258.png",
    ["烈焰狂刀"] = "image/friend_avatar_03_20260429124231.png",
    ["厚土真人"] = "image/friend_avatar_01_20260429124023.png",
    ["明月清风"] = "image/friend_avatar_02_20260429124107.png",
    ["逍遥散人"] = "image/friend_avatar_03_20260429124231.png",
    ["碧落仙子"] = "image/friend_avatar_04_20260429124258.png",
    ["帮主"]     = "image/friend_avatar_05_20260429124329.png",
    ["长老"]     = "image/friend_avatar_03_20260429124231.png",
    ["队友甲"]   = "image/friend_avatar_01_20260429124023.png",
    ["队友乙"]   = "image/friend_avatar_02_20260429124107.png",
}

local function GetSenderAvatar(senderName)
    return SenderAvatarMap[senderName] or DefaultAvatar
end

-- 气泡颜色
local BUBBLE_SELF_BG     = {195, 165, 115, 255}    -- 自己的气泡：偏金棕色
local BUBBLE_SELF_BORDER = {170, 135, 80, 255}
local BUBBLE_OTHER_BG    = {245, 238, 222, 255}     -- 对方气泡：浅米白色
local BUBBLE_OTHER_BORDER= {200, 180, 145, 255}
local AVATAR_SIZE        = 48                        -- 头像尺寸

-- 创建单条聊天消息行
local function CreateMessageRow(msg)
    local isSelf = msg.isSelf or false
    local avatarPath = isSelf and SelfAvatar or GetSenderAvatar(msg.sender)
    local senderName = isSelf and "我" or (msg.sender or "???")
    local bubbleBg = isSelf and BUBBLE_SELF_BG or BUBBLE_OTHER_BG
    local bubbleBorder = isSelf and BUBBLE_SELF_BORDER or BUBBLE_OTHER_BORDER
    local textColor = isSelf and {255, 248, 230, 255} or TEXT_DARK
    local nameColor = isSelf and BUBBLE_SELF_BORDER or TEXT_BROWN

    -- isSelf: row-reverse 让头像到右边，气泡靠右
    return UI.Panel {
        width = "100%",
        flexDirection = isSelf and "row-reverse" or "row",
        alignItems = "flex-start",
        paddingHorizontal = 10,
        marginBottom = 10,
        gap = 8,
        children = {
            -- 头像
            UI.Panel {
                width = 42, height = 42,
                minWidth = 42,
                borderRadius = 6,
                borderWidth = 2,
                borderColor = BTN_GOLD,
                overflow = "hidden",
                backgroundColor = {180, 160, 130, 255},
                children = {
                    UI.Panel {
                        width = 42, height = 42,
                        backgroundImage = avatarPath,
                        backgroundFit = "cover",
                    },
                },
            },
            -- 内容区
            UI.Panel {
                flexShrink = 1,
                flexGrow = 1,
                alignItems = isSelf and "flex-end" or "flex-start",
                children = {
                    -- 名字 + 时间
                    UI.Panel {
                        width = "100%",
                        flexDirection = isSelf and "row-reverse" or "row",
                        justifyContent = "space-between",
                        alignItems = "center",
                        marginBottom = 3,
                        children = {
                            UI.Label {
                                text = senderName,
                                fontSize = 13,
                                color = nameColor,
                                fontWeight = "bold",
                            },
                            UI.Label {
                                text = msg.time or "",
                                fontSize = 11,
                                color = OFFLINE_GRAY,
                            },
                        },
                    },
                    -- 气泡（alignSelf 控制气泡靠左/靠右）
                    UI.Panel {
                        alignSelf = isSelf and "flex-end" or "flex-start",
                        maxWidth = "90%",
                        padding = 10,
                        backgroundColor = bubbleBg,
                        borderRadius = 10,
                        borderWidth = 1.5,
                        borderColor = bubbleBorder,
                        children = {
                            UI.Label {
                                text = msg.text or "",
                                fontSize = 15,
                                color = textColor,
                            },
                        },
                    },
                },
            },
        },
    }
end

-- ============================================================================
-- 聊天频道子标签栏（世界/帮派/队伍/系统）
-- ============================================================================
local function CreateChannelBar()
    if chatTarget_ then return nil end  -- 私聊模式不显示频道栏

    local tabs = {}
    for _, ch in ipairs(ChatChannels) do
        local isActive = ch.key == chatChannel_
        table.insert(tabs, UI.Panel {
            flex = 1,
            height = 32,
            justifyContent = "center",
            alignItems = "center",
            backgroundColor = isActive and {175, 140, 85, 255} or {200, 185, 155, 180},
            borderRadius = 5,
            borderWidth = isActive and 1.5 or 1,
            borderColor = isActive and FRAME_DARK or CARD_BORDER,
            onClick = function()
                if chatChannel_ ~= ch.key then
                    chatChannel_ = ch.key
                    chatTarget_ = nil
                    SocialScene.RebuildUI()
                end
            end,
            children = {
                UI.Label {
                    text = ch.label,
                    fontSize = isActive and 14 or 13,
                    color = isActive and {255, 250, 235, 255} or TEXT_BROWN,
                    fontWeight = isActive and "bold" or "normal",
                },
            },
        })
    end

    return UI.Panel {
        width = "100%",
        flexDirection = "row",
        gap = 4,
        paddingHorizontal = 10,
        paddingVertical = 5,
        backgroundColor = {210, 195, 165, 200},
        children = tabs,
    }
end

-- ============================================================================
-- 聊天页
-- ============================================================================
local function BuildChatTab()
    local messages = {}

    if chatChannel_ == "private" and chatTarget_ then
        local p = PlayerData.GetPlayer()
        if p then
            SocialManager.GeneratePrivateChat(p, chatTarget_.name)
        end
        messages = SocialManager.GetPrivateChatHistory(chatTarget_.name)
        print("[SocialScene] Private chat with " .. chatTarget_.name .. ", msgs=" .. #messages)
    else
        messages = SocialManager.GetChatHistory(chatChannel_)
        print("[SocialScene] " .. chatChannel_ .. " chat, msgs=" .. #messages)
    end

    local children = {}

    if #messages == 0 then
        table.insert(children, UI.Panel {
            width = "100%",
            padding = 40,
            justifyContent = "center",
            alignItems = "center",
            children = {
                UI.Label { text = "暂无消息", fontSize = 17, color = TEXT_BROWN },
                UI.Label { text = "发送第一条消息开始聊天吧", fontSize = 14, color = OFFLINE_GRAY, marginTop = 6 },
            },
        })
    else
        for i = math.max(1, #messages - 49), #messages do
            local msg = messages[i]
            if msg then
                table.insert(children, CreateMessageRow(msg))
            end
        end
    end

    return children
end

-- ============================================================================
-- 聊天输入栏（仿参考图：表情按钮 + 输入框 + 表情 + 发送按钮）
-- ============================================================================
local function CreateChatInputBar()
    if currentTab_ ~= "chat" then return nil end

    return UI.Panel {
        width = "100%",
        flexDirection = "row",
        alignItems = "center",
        gap = 8,
        paddingHorizontal = 10,
        paddingVertical = 10,
        backgroundColor = {210, 195, 165, 255},
        borderTopWidth = 2,
        borderColor = FRAME_LIGHT,
        children = {
            -- 左侧表情按钮（圆形）
            UI.Panel {
                width = 38, height = 38,
                minWidth = 38,
                justifyContent = "center",
                alignItems = "center",
                borderRadius = 19,
                borderWidth = 1.5,
                borderColor = CARD_BORDER,
                backgroundColor = PARCHMENT_LIGHT,
                onClick = function()
                    ShowToast("表情功能开发中", "info")
                end,
                children = {
                    UI.Label {
                        text = "😊",
                        fontSize = 20,
                    },
                },
            },
            -- 输入框（圆角）
            UI.Panel {
                flex = 1,
                height = 38,
                flexDirection = "row",
                alignItems = "center",
                backgroundColor = PARCHMENT_LIGHT,
                borderRadius = 19,
                borderWidth = 1.5,
                borderColor = SEARCH_BORDER,
                paddingHorizontal = 14,
                children = {
                    UI.TextField {
                        flex = 1,
                        placeholder = "输入消息...",
                        value = chatInput_,
                        fontSize = 15,
                        onChange = function(self, text)
                            chatInput_ = text
                        end,
                    },
                },
            },
            -- 右侧表情图标
            UI.Panel {
                width = 34, height = 34,
                minWidth = 34,
                justifyContent = "center",
                alignItems = "center",
                onClick = function()
                    ShowToast("表情功能开发中", "info")
                end,
                children = {
                    UI.Label {
                        text = "💬",
                        fontSize = 18,
                    },
                },
            },
            -- 发送按钮（金色圆角）
            UI.Panel {
                width = 62, height = 38,
                minWidth = 62,
                justifyContent = "center",
                alignItems = "center",
                backgroundColor = BTN_GOLD,
                borderRadius = 8,
                borderWidth = 1.5,
                borderColor = BTN_GOLD_DARK,
                boxShadow = {
                    { x = 0, y = 1, blur = 3, spread = 0, color = {0, 0, 0, 40} },
                },
                onClick = function()
                    if chatInput_ and #chatInput_ > 0 then
                        local msgText = chatInput_
                        local channel = chatChannel_
                        if channel == "private" and chatTarget_ then
                            channel = "private:" .. chatTarget_.name
                        end
                        ActionClient.SocialSendChat(channel, msgText, function(ok, msg)
                            if ok then
                                chatInput_ = ""
                                ShowToast(msg or "发送成功", "success")
                                SocialScene.RebuildUI()
                            else
                                ShowToast(msg or "发送失败", "error")
                            end
                        end)
                    else
                        ShowToast("请输入消息内容", "warning")
                    end
                end,
                children = {
                    UI.Label {
                        text = "发送",
                        fontSize = 15,
                        color = {255, 250, 235, 255},
                        fontWeight = "bold",
                    },
                },
            },
        },
    }
end

-- ============================================================================
-- 场景生命周期
-- ============================================================================
function SocialScene.OnEnter()
    print("[SocialScene] Enter")
    currentTab_ = "friends"
    chatChannel_ = "world"
    chatInput_ = ""
    selectedFriend_ = nil
    searchText_ = ""
    chatTarget_ = nil

    local p = PlayerData.GetPlayer()
    if p then
        SocialManager.EnsureSocialData(p)
        SocialManager.GenerateNPCFriends(p)
        SocialManager.GenerateSystemMessages(p)
        SocialManager.GenerateWorldChat(p)
    end

    SocialScene.RebuildUI()
end

function SocialScene.RebuildUI()
    -- 构建内容区
    local contentChildren
    if currentTab_ == "friends" then
        contentChildren = BuildFriendsTab()
    elseif currentTab_ == "black" then
        contentChildren = BuildBlacklistTab()
    elseif currentTab_ == "guild" then
        contentChildren = BuildGuildTab()
    else
        contentChildren = BuildChatTab()
    end

    -- 确定标题
    local titleText = "社交"
    if currentTab_ == "friends" then
        titleText = "好友列表"
    elseif currentTab_ == "black" then
        titleText = "黑名单"
    elseif currentTab_ == "chat" then
        if chatChannel_ == "private" and chatTarget_ then
            titleText = "与" .. chatTarget_.name .. "聊天"
        else
            titleText = "好友聊天"
        end
    elseif currentTab_ == "guild" then
        titleText = "帮派"
    end

    -- 用 table.insert 构建 children，避免 nil 空洞
    -- （ipairs 遇到 nil 会停止遍历，导致后续元素全部丢失）
    local rootChildren = {}
    table.insert(rootChildren, CreateTitleBar(titleText))
    table.insert(rootChildren, CreateTabBar())

    if currentTab_ == "friends" then
        table.insert(rootChildren, CreateSearchBar())
    elseif currentTab_ == "chat" then
        local channelBar = CreateChannelBar()
        if channelBar then
            table.insert(rootChildren, channelBar)
        end
    end

    table.insert(rootChildren, UI.ScrollView {
        flex = 1, flexBasis = 0,
        width = "100%",
        scrollDirection = "vertical",
        children = {
            UI.Panel {
                width = "100%",
                paddingVertical = 4,
                children = contentChildren,
            },
        },
    })

    if currentTab_ == "friends" then
        local actionBar = CreateFriendActionBar()
        if actionBar then
            table.insert(rootChildren, actionBar)
        end
    end

    if currentTab_ == "chat" then
        local inputBar = CreateChatInputBar()
        if inputBar then
            table.insert(rootChildren, inputBar)
        end
    end

    root_ = UI.Panel {
        width = "100%", height = "100%",
        backgroundColor = PARCHMENT,
        children = rootChildren,
    }

    UI.SetRoot(root_)
end

function SocialScene.OnExit()
    print("[SocialScene] Exit")
    selectedFriend_ = nil
    chatInput_ = ""
    searchText_ = ""
    chatTarget_ = nil
    root_ = nil
end

function SocialScene.OnUpdate(dt)
    -- 无需持续更新
end

return SocialScene

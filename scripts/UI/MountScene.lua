-- ============================================================================
-- MountScene.lua - 坐骑系统界面（竖屏适配 + MountManager对接）
-- 坐骑列表/骑乘/培养/技能
-- ============================================================================
local UI = require("urhox-libs/UI")
local GameState = require("Core.GameState")
local PlayerData = require("Core.PlayerData")
local MountManager = require("Systems.MountManager")
local ActionClient = require("network.ActionClient")
local AudioManager = require("Systems.AudioManager")

local MountScene = {}
local root_ = nil

local PANEL_BG        = {228, 215, 188, 255}
local PANEL_BORDER    = {135, 95, 48, 255}
local TITLE_BG        = {118, 78, 35, 255}
local TITLE_BORDER    = {90, 58, 25, 255}
local TITLE_TEXT      = {255, 245, 218, 255}
local CONTENT_BG      = {238, 228, 208, 255}
local TEXT_DARK       = {42, 28, 15, 255}
local TEXT_BROWN      = {88, 58, 32, 255}
local TEXT_LIGHT      = {255, 248, 228, 255}
local TEXT_GOLD       = {215, 185, 110, 255}
local TEXT_GREEN      = {50, 180, 50, 255}
local TEXT_RED        = {200, 50, 50, 255}
local BTN_GOLD_BG     = {215, 170, 55, 255}
local BTN_GOLD_BORDER = {185, 142, 35, 255}
local BTN_BROWN_BG    = {135, 92, 50, 255}
local BTN_BROWN_BORDER = {105, 68, 32, 255}
local CLOSE_BG        = {180, 50, 35, 240}

local FONT_TITLE   = 18
local FONT_SECTION = 15
local FONT_BODY    = 13
local FONT_BTN     = 14
local FONT_SMALL   = 11

local function ShowToast(msg, v)
    if UI.ShowToast then UI.ShowToast(msg, v or "info") end
end

local function CreateTitleBar()
    return UI.Panel {
        width = "100%", height = 42,
        flexDirection = "row", alignItems = "center", justifyContent = "center",
        backgroundColor = TITLE_BG, borderBottomWidth = 2, borderColor = TITLE_BORDER,
        children = {
            UI.Label { text = "坐骑", fontSize = FONT_TITLE, color = TITLE_TEXT, fontWeight = "bold" },
            UI.Panel {
                position = "absolute", right = 6, top = 5,
                width = 32, height = 32, justifyContent = "center", alignItems = "center",
                borderRadius = 16, backgroundColor = CLOSE_BG,
                onClick = function() GameState.ChangeState("MAIN_SCENE") end,
                children = { UI.Label { text = "X", fontSize = 14, color = {255,255,255,255} } },
            },
        },
    }
end

local function CreateMountCard(mount, isActive, mountDef)
    local activeColor = isActive and TEXT_GREEN or TEXT_BROWN
    return UI.Panel {
        width = "100%", backgroundColor = CONTENT_BG, borderRadius = 8,
        borderWidth = 1, borderColor = isActive and {80, 180, 80, 255} or PANEL_BORDER,
        padding = 10, gap = 6,
        children = {
            UI.Panel {
                width = "100%", flexDirection = "row", justifyContent = "space-between", alignItems = "center",
                children = {
                    UI.Panel { flexDirection = "row", gap = 6, alignItems = "center", children = {
                        UI.Label { text = mountDef and mountDef.name or "未知", fontSize = FONT_SECTION, color = activeColor, fontWeight = "bold" },
                        UI.Label { text = "Lv." .. (mount.level or 1), fontSize = FONT_BODY, color = TEXT_BROWN },
                    }},
                    UI.Label { text = isActive and "骑乘中" or "", fontSize = FONT_SMALL, color = TEXT_GREEN },
                },
            },
            UI.Label { text = (mountDef and mountDef.desc) or "", fontSize = FONT_SMALL, color = TEXT_BROWN },
            UI.Panel {
                width = "100%", flexDirection = "row", gap = 6, justifyContent = "center",
                children = {
                    UI.Panel {
                        flex = 1, height = 34, justifyContent = "center", alignItems = "center",
                        backgroundColor = isActive and {150,150,150,255} or BTN_GOLD_BG,
                        borderRadius = 6, borderWidth = 1,
                        borderColor = isActive and {120,120,120,255} or BTN_GOLD_BORDER,
                        onClick = function()
                            if isActive then ShowToast("已骑乘此坐骑", "info"); return end
                            ActionClient.Request("mount_equip", { mountId = mount.id }, function(ok, msg)
                                ShowToast(msg or (ok and "骑乘成功" or "骑乘失败"), ok and "success" or "error")
                                MountScene.RebuildUI()
                            end)
                        end,
                        children = { UI.Label { text = isActive and "已骑乘" or "骑乘", fontSize = FONT_BTN, color = TEXT_DARK, fontWeight = "bold" } },
                    },
                    UI.Panel {
                        flex = 1, height = 34, justifyContent = "center", alignItems = "center",
                        backgroundColor = {160, 140, 110, 255}, borderRadius = 6, borderWidth = 1,
                        borderColor = {130, 110, 80, 255},
                        onClick = function()
                            if not isActive then ShowToast("请先骑乘坐骑", "info"); return end
                            ActionClient.Request("mount_unequip", {}, function(ok, msg)
                                ShowToast(msg or (ok and "收起成功" or "收起失败"), ok and "success" or "error")
                                MountScene.RebuildUI()
                            end)
                        end,
                        children = { UI.Label { text = "收起", fontSize = FONT_BTN, color = TEXT_LIGHT } },
                    },
                },
            },
        },
    }
end

local function CreateBuyPanel()
    local p = PlayerData.GetPlayer()
    local mountDefs = {}
    for _, mt in ipairs(MountManager.MOUNT_TYPES or {}) do
        local has = MountManager.HasMount(p, mt.id)
        if not has then table.insert(mountDefs, mt) end
    end
    if #mountDefs == 0 then return nil end
    local buyCards = {}
    for _, mt in ipairs(mountDefs) do
        table.insert(buyCards, UI.Panel {
            width = "100%", backgroundColor = {220, 208, 180, 255}, borderRadius = 6,
            borderWidth = 1, borderColor = PANEL_BORDER, padding = 8, gap = 4,
            children = {
                UI.Panel {
                    width = "100%", flexDirection = "row", justifyContent = "space-between", alignItems = "center",
                    children = {
                        UI.Label { text = mt.name .. "·" .. mt.desc, fontSize = FONT_BODY, color = TEXT_DARK, fontWeight = "bold" },
                        UI.Label { text = mt.cost.amount .. (mt.cost.type == "silver" and "银元宝" or "金元宝"), fontSize = FONT_SMALL, color = TEXT_GOLD },
                    },
                },
                UI.Label { text = "需求等级Lv." .. (mt.levelReq or 1) .. " 速度+" .. mt.speed, fontSize = FONT_SMALL, color = TEXT_BROWN },
                UI.Panel {
                    width = "100%", alignItems = "center",
                    children = {
                        UI.Panel {
                            width = "60%", height = 34, justifyContent = "center", alignItems = "center",
                            backgroundColor = BTN_BROWN_BG, borderRadius = 6, borderWidth = 1, borderColor = BTN_BROWN_BORDER,
                            onClick = function()
                                ActionClient.Request("mount_buy", { mountId = mt.id }, function(ok, msg)
                                    ShowToast(msg or (ok and "购买成功" or "购买失败"), ok and "success" or "error")
                                    MountScene.RebuildUI()
                                end)
                            end,
                            children = { UI.Label { text = "购买", fontSize = FONT_BTN, color = TEXT_LIGHT, fontWeight = "bold" } },
                        },
                    },
                },
            },
        })
    end
    return UI.Panel {
        width = "100%", gap = 6,
        children = {
            UI.Label { text = "坐骑商店", fontSize = FONT_SECTION, color = TEXT_GOLD, fontWeight = "bold" },
            table.unpack(buyCards),
        },
    }
end

function MountScene.RebuildUI()
    local p = PlayerData.GetPlayer()
    local info = MountManager.GetInfo(p)
    local ownedMounts = info.ownedMounts or {}
    local activeId = info.activeMount or ""

    local mountCards = {}
    for _, mount in ipairs(ownedMounts) do
        local mtDef = MountManager.GetMountDef(mount.id)
        local isActive = mount.id == activeId
        table.insert(mountCards, CreateMountCard(mount, isActive, mtDef))
    end

    local children = {}
    table.insert(children, CreateTitleBar())
    table.insert(children, UI.Panel {
        width = "100%", padding = 10, gap = 8,
        children = {
            UI.Panel {
                width = "100%", backgroundColor = CONTENT_BG, borderRadius = 8,
                padding = 8, gap = 4,
                children = {
                    UI.Label { text = "当前骑乘", fontSize = FONT_SECTION, color = TEXT_GOLD, fontWeight = "bold" },
                    UI.Label { text = "速度加成: +" .. (info.speedBonus or 0), fontSize = FONT_BODY, color = TEXT_GREEN },
                    UI.Label {
                        text = "战斗加成: 攻击+" .. ((info.combatBonus or {}).attack or 0) ..
                               " 防御+" .. ((info.combatBonus or {}).defense or 0) ..
                               " 生命+" .. ((info.combatBonus or {}).maxHp or 0),
                        fontSize = FONT_SMALL, color = TEXT_BROWN,
                    },
                },
            },
            table.unpack(mountCards),
            CreateBuyPanel(),
        },
    })

    root_ = UI.Panel {
        width = "100%", height = "100%",
        children = {
            UI.Panel { position = "absolute", left = 0, top = 0, right = 0, bottom = 0, backgroundColor = {20, 15, 10, 200} },
            UI.SafeAreaView {
                width = "100%", height = "100%", justifyContent = "center", alignItems = "center",
                children = {
                    UI.Panel {
                        width = "88%", maxHeight = "88%", backgroundColor = PANEL_BG,
                        borderRadius = 10, borderWidth = 2.5, borderColor = PANEL_BORDER, overflow = "hidden",
                        children = {
                            UI.ScrollView { flex = 1, flexBasis = 0, width = "100%", scrollDirection = "vertical",
                                children = { UI.Panel { width = "100%", children = children } },
                            },
                        },
                    },
                },
            },
        },
    }
    UI.SetRoot(root_, true)
end

function MountScene.OnEnter()
    MountScene.RebuildUI()
end
function MountScene.OnExit()
    root_ = nil
end

return MountScene

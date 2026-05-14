-- ============================================================================
-- ArtifactScene.lua - 法宝装备/升级界面（杂货商人仙侠风）
-- 12种法宝：装备/充灵升级/查看效果
-- ============================================================================

local UI = require("urhox-libs/UI")
local GameState = require "Core.GameState"
local GameConfig = require "Config.GameConfig"
local PlayerData = require "Core.PlayerData"
local ArtifactManager = require "Systems.ArtifactManager"
local ActionClient = require "network.ActionClient"

local ArtifactScene = {}

local root_ = nil

local PANEL_BG       = {228, 215, 188, 255}
local PANEL_BORDER   = {135, 95, 48, 255}
local TITLE_BG       = {118, 78, 35, 255}
local TITLE_TEXT     = {255, 245, 218, 255}
local TEXT_DARK      = {42, 28, 15, 255}
local TEXT_BROWN     = {88, 58, 32, 255}
local CONTENT_BG     = {238, 228, 208, 255}
local CONTENT_BORDER = {195, 172, 130, 255}
local CARD_BG        = {215, 195, 165, 220}
local CARD_BORDER    = {170, 145, 105, 150}
local BTN_GOLD       = {215, 170, 55, 255}
local BTN_GOLD_BORDER = {185, 142, 35, 255}
local FONT_TITLE     = 20

local QUALITY_COLORS = { ["凡品"] = {180,180,180,255}, ["灵品"] = {80,180,80,255}, ["仙品"] = {180,120,220,255}, ["神品"] = {255,165,0,255} }

function ArtifactScene.ShowToast(msg, v)
    if UI.ShowToast then UI.ShowToast(msg, v or "info") end
end

function ArtifactScene.OnEnter()
    ArtifactScene.RebuildUI()
end

function ArtifactScene.OnExit()
    if root_ then root_:Destroy() end
end
function ArtifactScene.OnUpdate(dt) end

function ArtifactScene.RebuildUI()
    if root_ then root_:Destroy() end
    local p = PlayerData.GetPlayer()
    ArtifactManager.EnsureData(p)
    local equippedId = p.artifactData.equipped
    local owned = p.artifactData.owned or {}

    local cards = {}
    for _, a in ipairs(ArtifactManager.Artifacts) do
        local isOwned = false
        local oLevel = 0
        local oSpirit = 0
        for _, o in ipairs(owned) do
            if o.id == a.id then isOwned = true; oLevel = o.level; oSpirit = o.spirit or 0; break end
        end
        local isEquipped = (equippedId == a.id)
        local qColor = QUALITY_COLORS[a.quality] or {180,180,180,255}

        local needSpirit = a.upgradeCost * oLevel

        table.insert(cards, UI.Panel {
            width = "100%", padding = 8, marginBottom = 4,
            backgroundColor = isEquipped and {200, 225, 200, 240} or CARD_BG,
            borderRadius = 8, borderWidth = isEquipped and 2 or 1.5,
            borderColor = isEquipped and {80, 200, 80, 200} or CARD_BORDER,
            children = {
                -- 名称+品质行
                UI.Panel { flexDirection = "row", justifyContent = "space-between",
                    children = {
                        UI.Panel { flexDirection = "row", gap = 4,
                            children = {
                                UI.Label { text = a.name, fontSize = 14, fontColor = TEXT_DARK, fontWeight = "bold" },
                                UI.Label { text = a.quality, fontSize = 11, fontColor = qColor },
                            },
                        },
                        UI.Label { text = isEquipped and "已装备" or "", fontSize = 11, fontColor = {80,200,80,255}, fontWeight = "bold" },
                    },
                },
                UI.Label { text = a.desc .. " 需求Lv." .. a.level, fontSize = 10, fontColor = TEXT_BROWN, marginTop = 2 },
                UI.Panel { flexDirection = "row", justifyContent = "space-between", marginTop = 4, children = {
                    UI.Label { text = isOwned and ("Lv." .. oLevel) or "未拥有", fontSize = 11, fontColor = isOwned and TEXT_DARK or {140,120,100,255} },
                    UI.Label { text = isOwned and ("灵气" .. (oSpirit or 0) .. "/" .. (needSpirit or 1)) or "", fontSize = 10, fontColor = {100,160,220,255} },
                }},
                -- 按钮行
                UI.Panel { flexDirection = "row", gap = 4, marginTop = 4, children = {
                    -- 装备/卸下
                    UI.Panel {
                        width = isOwned and 50 or 70, height = 28,
                        justifyContent = "center", alignItems = "center",
                        backgroundColor = isEquipped and {180,80,80,255} or (isOwned and BTN_GOLD or BTN_GOLD),
                        borderRadius = 4, borderWidth = 1, borderColor = BTN_GOLD_BORDER,
                        enabled = isOwned or (p.level >= a.level),
                        onClick = function()
                            if isEquipped then
                                ActionClient.Request("artifact_unequip", {}, function(ok, msg)
                                    ArtifactScene.ShowToast(msg or "已卸下法宝", ok and "info" or "error")
                                    if ok then ArtifactScene.RebuildUI() end
                                end)
                            elseif isOwned then
                                ActionClient.Request("artifact_equip", { artifactId = a.id }, function(ok, msg)
                                    ArtifactScene.ShowToast(msg or (ok and "装备成功" or "装备失败"), ok and "success" or "error")
                                    if ok then ArtifactScene.RebuildUI() end
                                end)
                            else
                                ActionClient.Request("artifact_acquire", { artifactId = a.id }, function(ok, msg)
                                    ArtifactScene.ShowToast(msg or (ok and "获取成功" or "获取失败"), ok and "success" or "error")
                                    if ok then ArtifactScene.RebuildUI() end
                                end)
                            end
                        end,
                        children = {
                            UI.Label { text = isEquipped and "卸下" or (isOwned and "装备" or "获取"),
                                fontSize = 10, fontColor = {255,255,255,255}, fontWeight = "bold" },
                        },
                    },
                    -- 充灵升级
                    isOwned and UI.Panel {
                        width = 50, height = 28,
                        justifyContent = "center", alignItems = "center",
                        backgroundColor = {80, 160, 220, 255}, borderRadius = 4,
                        onClick = function()
                            ActionClient.ArtifactUpgrade(a.id, function(ok, msg)
                                ArtifactScene.ShowToast(msg or (ok and "充灵成功" or "充灵失败"), ok and "success" or "error")
                                if ok then ArtifactScene.RebuildUI() end
                            end)
                        end,
                        children = { UI.Label { text = "充灵", fontSize = 10, fontColor = {255,255,255,255}, fontWeight = "bold" } },
                    } or nil,
                }},
            },
        })
    end

    root_ = UI.Panel {
        width = "100%", height = "100%", backgroundColor = PANEL_BG,
        children = {
            UI.SafeAreaView { width = "100%", height = "100%", flexDirection = "column", children = {
                -- 标题
                UI.Panel { width = "100%", height = 44, flexDirection = "row", alignItems = "center", justifyContent = "center",
                    backgroundGradient = { type = "linear", direction = "to-bottom", from = {145, 100, 45, 255}, to = {90, 58, 25, 255} },
                    borderBottomWidth = 3, borderColor = {195, 155, 75, 255},
                    children = {
                        UI.Panel { position = "absolute", left = 6, top = 6, width = 34, height = 34,
                            justifyContent = "center", alignItems = "center", borderRadius = 17,
                            backgroundColor = {178, 155, 115, 255}, borderWidth = 1.5, borderColor = {148, 125, 85, 255},
                            onClick = function() GameState.ChangeState("MAIN_SCENE") end,
                            children = { UI.Label { text = "←", fontSize = 18, fontColor = {70, 48, 22, 255}, fontWeight = "bold" } },
                        },
                        UI.Label { text = "✦", fontSize = 14, fontColor = {215, 185, 110, 180}, marginRight = 6 },
                        UI.Label { text = "法宝系统（70级开启）", fontSize = FONT_TITLE, fontColor = TITLE_TEXT, fontWeight = "bold" },
                        UI.Label { text = "✦", fontSize = 14, fontColor = {215, 185, 110, 180}, marginLeft = 6 },
                    },
                },
                -- 已装备信息
                p.artifactData.equipped and UI.Panel { width = "100%", paddingHorizontal = 8, paddingVertical = 4,
                    backgroundColor = {80, 200, 80, 40},
                    children = { UI.Label { text = "已装备法宝，战斗中自动触发效果", fontSize = 11, fontColor = {60, 160, 60, 255} } },
                } or nil,
                -- 列表
                UI.Panel { flex = 1, flexBasis = 0, width = "100%", marginHorizontal = 6, marginBottom = 6,
                    backgroundColor = PANEL_BORDER, borderRadius = 8, borderWidth = 2, borderColor = CONTENT_BORDER,
                    children = {
                        UI.ScrollView { flex = 1, flexBasis = 0, width = "100%", scrollDirection = "vertical",
                            children = { UI.Panel { width = "100%", padding = 6, gap = 2, backgroundColor = CONTENT_BG, children = cards } },
                        },
                    },
                },
            }},
        },
    }
end

return ArtifactScene

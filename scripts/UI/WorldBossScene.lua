-- ============================================================================
-- WorldBossScene.lua - 世界BOSS界面（弹窗式·青绿仙侠统一风格 v5）
-- 与角色面板/加点等界面保持一致的淡青绿配色
-- v5: 字体放大·图标放大·精简按钮·显示等级需求
-- ============================================================================

local UI = require("urhox-libs/UI")
local GameConfig        = require "Config.GameConfig"
local WorldBossManager  = require "Systems.WorldBossManager"
local PlayerData        = require "Core.PlayerData"
local AssetHelper       = require "Core.AssetHelper"
local ItemData          = require "Systems.ItemData"
local GameState         = require "Core.GameState"

local C = GameConfig.Colors
local S = GameConfig.Sizes
local A = GameConfig.Assets

-- BOSS头像映射（静态备用）
local BOSS_ICONS = {
    boss_qiongqi  = A.BOSS_QIONGQI,
    boss_taowu    = A.BOSS_TAOWU,
    boss_yinglong = A.BOSS_YINGLONG,
}

-- BOSS idle帧动画数据（待机动作，循环播放）
local BOSS_IDLE_ANIMS = {
    boss_qiongqi  = { folder = "Textures/Boss/boss_qiongqi/idle_enemy",  prefix = "", count = 6, fps = 6 },
    boss_taowu    = { folder = "Textures/Boss/boss_taowu/idle_enemy",    prefix = "", count = 6, fps = 6 },
    boss_yinglong = { folder = "Textures/Boss/boss_yinglong/idle_enemy", prefix = "", count = 6, fps = 6 },
}

-- 帧动画实例列表 { panel, anim, frame, elapsed }
local bossAnimInstances_ = {}

-- 生成帧图片路径
local function getBossFramePath(anim, frameIdx)
    return string.format("%s/%s%04d.png", anim.folder, anim.prefix, frameIdx)
end

-- 预加载帧动画（防闪烁）
local bossPreloadedCache_ = {}
local function preloadBossFrames(anim)
    if not anim then return end
    local key = anim.folder
    if bossPreloadedCache_[key] then return end
    for i = 1, anim.count do
        cache:GetResource("Texture2D", getBossFramePath(anim, i))
    end
    bossPreloadedCache_[key] = true
end

-- 驱动所有BOSS帧动画
local function updateBossAnims(dt)
    for i = #bossAnimInstances_, 1, -1 do
        local inst = bossAnimInstances_[i]
        if not inst.panel then
            table.remove(bossAnimInstances_, i)
        else
            inst.elapsed = inst.elapsed + dt
            local interval = 1.0 / inst.anim.fps
            if inst.elapsed >= interval then
                inst.elapsed = inst.elapsed - interval
                inst.frame = inst.frame + 1
                if inst.frame > inst.anim.count then
                    inst.frame = 1
                end
                inst.panel:SetStyle({ backgroundImage = getBossFramePath(inst.anim, inst.frame) })
            end
        end
    end
end

-- ============================================================================
-- 掉落物品信息映射（补全 WorldBossManager 中的 drop id）
-- ============================================================================
local DROP_ITEM_INFO = {
    equip_sword_epic = {
        name = "斩仙剑",
        icon = "Textures/Icons/equip_weapon.png",
        quality = 5,   -- 传说橙
        desc = "上古仙剑，蕴含无穷灵力",
    },
    equip_ring_epic = {
        name = "九转玄戒",
        icon = "Textures/Icons/equip_ring.png",
        quality = 5,
        desc = "九转淬炼的神秘戒指",
    },
    mat_spirit = {
        name = "灵魄石",
        icon = "Textures/Icons/mat_spirit.png",
        quality = 2,   -- 优秀绿
        desc = "蕴含灵气的石头",
    },
    mat_essence = {
        name = "聚灵精华",
        icon = "Textures/Icons/mat_core.png",
        quality = 3,   -- 精良蓝
        desc = "凝聚天地灵气的精华",
    },
}

-- 品质颜色快查
local QUALITY_COLORS = {
    [1] = C.QUALITY_WHITE,
    [2] = C.QUALITY_GREEN,
    [3] = C.QUALITY_BLUE,
    [4] = C.QUALITY_PURPLE,
    [5] = C.QUALITY_ORANGE,
    [6] = C.QUALITY_RED,
}

-- 品质名称
local QUALITY_NAMES = {
    [1] = "普通", [2] = "优秀", [3] = "精良",
    [4] = "史诗", [5] = "传说", [6] = "神话",
}

-- ============================================================================
-- 配色（杂货商人风格）
-- ============================================================================
local BG_MAIN        = {228, 215, 188, 255}
local BG_INNER       = {238, 228, 208, 255}
local BG_OVERLAY     = {0, 0, 0, 120}
local FRAME_BORDER   = {135, 95, 48, 255}
local FRAME_INNER_BD = {195, 172, 130, 200}
local TITLE_COLOR    = {42, 28, 15, 255}
local LABEL_COLOR    = {88, 58, 32, 255}
local VALUE_COLOR    = {35, 28, 20, 255}
local HINT_COLOR     = {120, 105, 85, 255}
local DIVIDER_GOLD   = {215, 170, 55, 255}
local CARD_BG        = {238, 228, 208, 255}
local CARD_BORDER    = {195, 172, 130, 255}
local BTN_BG         = {215, 170, 55, 255}
local BTN_BORDER     = {165, 142, 95, 255}
local BTN_TEXT       = {65, 38, 10, 255}
local BTN_DISABLED   = {195, 190, 180, 255}
local HP_GREEN       = {76, 160, 80, 255}
local HP_YELLOW      = {210, 170, 40, 255}
local HP_RED         = {200, 60, 50, 255}
local GOLD_TEXT      = {215, 170, 55, 255}
local BOSS_NAME_CLR  = {130, 55, 30, 255}
local SKILL_CLR      = {120, 60, 150, 255}
local ALIVE_CLR      = {50, 140, 70, 255}
local DEAD_CLR       = {180, 60, 50, 255}
local CLOSE_BG       = {180, 50, 35, 240}

---@class WorldBossScene
WorldBossScene = {}

local root_ = nil
local currentBossIdx_ = 1
local battleResult_ = nil

-- ============================================================================
-- 辅助函数
-- ============================================================================
local function ShowToast(msg, variant)
    UI.Toast.Show(msg, { variant = variant or "info" })
end

local function FormatHP(hp)
    if hp >= 10000 then return string.format("%.1f万", hp / 10000) end
    return tostring(hp)
end

local function GetBossInfo(bossId)
    for _, boss in ipairs(WorldBossManager.Bosses) do
        if boss.id == bossId then return boss end
    end
    return nil
end

-- 获取掉落物品的显示信息
local function GetDropDisplayInfo(dropId)
    -- 先查本地映射表
    local info = DROP_ITEM_INFO[dropId]
    if info then return info end
    -- 再查 ItemData
    local tpl = ItemData.GetItemTemplate(dropId)
    if tpl then
        return {
            name = tpl.name,
            icon = tpl.icon,
            quality = tpl.quality or 1,
            desc = tpl.desc or "",
        }
    end
    -- fallback
    return { name = dropId, icon = "", quality = 1, desc = "" }
end

-- ============================================================================
-- 装饰组件（统一风格·从 CharInfoScene 提取）
-- ============================================================================

--- 渐变金色横线
local function GoldGradientLine(direction, opts)
    opts = opts or {}
    local fromA = direction == "to-right" and 0 or 255
    local toA = direction == "to-right" and 255 or 0
    return UI.Panel {
        flex = opts.flex or nil,
        width = opts.width or nil,
        height = opts.height or 1.5,
        backgroundGradient = {
            type = "linear", direction = direction,
            from = {178, 158, 120, fromA}, to = {178, 158, 120, toA},
        },
    }
end

--- 对称装饰分隔线 ── ◆ 标题 ◆ ──
local function CreateDivider(title, opts)
    opts = opts or {}
    return UI.Panel {
        width = "100%",
        flexDirection = "row",
        alignItems = "center",
        paddingHorizontal = opts.padH or 16,
        marginVertical = opts.marginV or 6,
        gap = 8,
        children = {
            GoldGradientLine("to-right", { flex = 1 }),
            UI.Panel {
                flexDirection = "row", alignItems = "center", gap = 5,
                children = {
                    UI.Label { text = "◆", fontSize = 9, fontColor = DIVIDER_GOLD },
                    UI.Label {
                        text = title,
                        fontSize = opts.fontSize or 15,
                        fontColor = LABEL_COLOR,
                        fontWeight = "bold",
                    },
                    UI.Label { text = "◆", fontSize = 9, fontColor = DIVIDER_GOLD },
                },
            },
            GoldGradientLine("to-left", { flex = 1 }),
        },
    }
end

--- 装饰顶部横条（上下双线）
local function TitleDecoLine(width)
    return UI.Panel {
        width = width or "60%", height = 2,
        alignSelf = "center",
        backgroundGradient = {
            type = "linear", direction = "to-right",
            from = {178, 158, 120, 0}, to = {178, 158, 120, 255},
        },
    }
end

--- 统一风格圆角按钮（金色渐变·阴影）
local function StyledButton(text, onClick, opts)
    opts = opts or {}
    local disabled = opts.disabled or false
    return UI.Button {
        width = opts.width or nil, flex = opts.flex or nil,
        height = opts.height or 46,
        backgroundColor = disabled and BTN_DISABLED or nil,
        backgroundGradient = not disabled and {
            type = "linear", direction = "to-bottom",
            from = {240, 220, 170, 255}, to = {210, 185, 130, 255},
        } or nil,
        borderRadius = opts.borderRadius or 21,
        borderWidth = disabled and 1 or 2,
        borderColor = disabled and {175, 170, 160, 200} or {180, 155, 90, 255},
        justifyContent = "center", alignItems = "center",
        disabled = disabled,
        onClick = onClick,
        boxShadow = disabled and {} or {
            { x = 0, y = 2, blur = 5, spread = 0, color = {0, 0, 0, 40} },
            { x = 0, y = 1, blur = 2, spread = 0, color = {255, 255, 220, 50}, inset = true },
        },
        children = {
            UI.Label {
                text = text,
                fontSize = opts.fontSize or 18,
                fontWeight = "bold",
                fontColor = disabled and HINT_COLOR or BTN_TEXT,
                textShadow = not disabled and { offsetX = 0, offsetY = 1, blur = 2, color = {255, 255, 240, 60} } or nil,
            },
        },
    }
end

--- 属性行：标签+值
local function InfoRow(label, value, valueColor, iconText)
    return UI.Panel {
        width = "100%", flexDirection = "row", alignItems = "center",
        justifyContent = "space-between",
        paddingVertical = 3,
        children = {
            UI.Panel {
                flexDirection = "row", alignItems = "center", gap = 4,
                children = {
                    iconText and UI.Label { text = iconText, fontSize = 14, fontColor = DIVIDER_GOLD } or nil,
                    UI.Label { text = label, fontSize = 15, fontColor = HINT_COLOR },
                },
            },
            UI.Label { text = value, fontSize = 16, fontColor = valueColor or VALUE_COLOR, fontWeight = "bold" },
        },
    }
end

-- ============================================================================
-- BOSS切换标签栏（精致标签页）
-- ============================================================================
local function BossSwitcher(bossList, currentIdx, onSelect)
    local tabs = {}
    for i, bs in ipairs(bossList) do
        local isActive = (i == currentIdx)
        local bossInfo = GetBossInfo(bs.id)
        local bName = bossInfo and bossInfo.name or bs.name
        table.insert(tabs, UI.Button {
            flex = 1, height = 42,
            backgroundColor = isActive and nil or BG_INNER,
            backgroundGradient = isActive and {
                type = "linear", direction = "to-bottom",
                from = {240, 225, 190, 255}, to = {220, 200, 155, 255},
            } or nil,
            borderRadius = 8,
            borderWidth = isActive and 2 or 1,
            borderColor = isActive and FRAME_BORDER or FRAME_INNER_BD,
            justifyContent = "center", alignItems = "center",
            boxShadow = isActive and {
                { x = 0, y = 2, blur = 4, spread = 0, color = {0, 0, 0, 30} },
            } or {},
            onClick = function() onSelect(i) end,
            children = {
                UI.Label {
                    text = bName,
                    fontSize = 16, fontWeight = isActive and "bold" or "normal",
                    fontColor = isActive and BOSS_NAME_CLR or HINT_COLOR,
                },
                -- 存活状态小圆点
                UI.Panel {
                    position = "absolute", right = 4, top = 4,
                    width = 7, height = 7, borderRadius = 4,
                    backgroundColor = bs.isAlive and ALIVE_CLR or DEAD_CLR,
                    borderWidth = 1, borderColor = {255, 255, 255, 180},
                },
            },
        })
    end
    return UI.Panel {
        width = "100%", flexDirection = "row", gap = 8,
        paddingHorizontal = 12, paddingVertical = 6,
        children = tabs,
    }
end

-- ============================================================================
-- BOSS展示卡（大图 + 详细信息面板）
-- ============================================================================
local function BossCard(bossInfo, bossStatus)
    local iconPath = BOSS_ICONS[bossInfo.id]
    local isAlive = bossStatus.isAlive
    local hpPercent = bossStatus.maxHp > 0 and (bossStatus.hp / bossStatus.maxHp) or 0
    local hpBarColor = HP_GREEN
    if hpPercent < 0.3 then hpBarColor = HP_RED
    elseif hpPercent < 0.6 then hpBarColor = HP_YELLOW end

    -- 掉落物品预览（最多显示3个小图标）
    local dropPreviewChildren = {}
    if bossInfo.drops then
        for di, drop in ipairs(bossInfo.drops) do
            if di > 3 then break end
            local dInfo = GetDropDisplayInfo(drop.id)
            local qColor = QUALITY_COLORS[dInfo.quality] or QUALITY_COLORS[1]
            table.insert(dropPreviewChildren, UI.Panel {
                width = 42, height = 42,
                borderRadius = 8,
                borderWidth = 2.5,
                borderColor = qColor,
                backgroundColor = {35, 25, 18, 220},
                justifyContent = "center", alignItems = "center",
                boxShadow = {
                    { x = 0, y = 0, blur = 6, spread = 1, color = {qColor[1], qColor[2], qColor[3], 60} },
                },
                children = {
                    dInfo.icon ~= "" and UI.Panel {
                        width = 32, height = 32,
                        backgroundImage = dInfo.icon,
                        backgroundFit = "contain",
                    } or UI.Label { text = "?", fontSize = 18, fontColor = {150, 130, 100, 200} },
                },
            })
        end
    end

    return UI.Panel {
        width = "100%",
        paddingHorizontal = 12,
        children = {
            -- 外层卡片（双层嵌套，和 CharInfoScene 一致）
            UI.Panel {
                width = "100%",
                backgroundColor = BG_MAIN,
                borderRadius = 10,
                borderWidth = 2,
                borderColor = FRAME_BORDER,
                overflow = "hidden",
                boxShadow = {
                    { x = 0, y = 2, blur = 10, spread = 1, color = {0, 0, 0, 35} },
                },
                children = {
                    -- 内层
                    UI.Panel {
                        width = "100%",
                        backgroundColor = BG_INNER,
                        borderRadius = 6,
                        margin = 3,
                        borderWidth = 1,
                        borderColor = FRAME_INNER_BD,
                        overflow = "hidden",
                        children = {
                            -- ===== BOSS 大图展示区 =====
                            UI.Panel {
                                width = "100%", height = 148,
                                justifyContent = "center", alignItems = "center",
                                backgroundColor = CARD_BG,
                                borderBottomWidth = 1, borderBottomColor = FRAME_INNER_BD,
                                overflow = "hidden",
                                children = {
                                    -- 背景装饰光晕
                                    UI.Panel {
                                        position = "absolute",
                                        width = 132, height = 132, borderRadius = 66,
                                        backgroundColor = {195, 210, 200, 120},
                                        boxShadow = {
                                            { x = 0, y = 0, blur = 60, spread = 20, color = {180, 200, 188, 60} },
                                        },
                                    },
                                    -- 内圈装饰
                                    UI.Panel {
                                        position = "absolute",
                                        width = 128, height = 128, borderRadius = 80,
                                        borderWidth = 1, borderColor = {178, 158, 120, 50},
                                    },
                                    -- BOSS图片（帧动画）
                                    (function()
                                        local anim = BOSS_IDLE_ANIMS[bossInfo.id]
                                        if anim then
                                            preloadBossFrames(anim)
                                            local firstFrame = getBossFramePath(anim, 1)
                                            local imgPanel = UI.Panel {
                                                width = 128, height = 128,
                                                backgroundImage = firstFrame,
                                                backgroundFit = "contain",
                                                opacity = isAlive and 1.0 or 0.3,
                                            }
                                            table.insert(bossAnimInstances_, {
                                                panel = imgPanel,
                                                anim = anim,
                                                frame = 1,
                                                elapsed = 0,
                                            })
                                            return imgPanel
                                        elseif iconPath then
                                            return UI.Panel {
                                                width = 128, height = 128,
                                                backgroundImage = iconPath,
                                                backgroundFit = "contain",
                                                opacity = isAlive and 1.0 or 0.3,
                                            }
                                        else
                                            return UI.Panel {
                                                width = 104, height = 104,
                                                justifyContent = "center", alignItems = "center",
                                                borderWidth = 2, borderColor = FRAME_BORDER,
                                                borderRadius = 52, backgroundColor = BG_MAIN,
                                                children = {
                                                    UI.Label { text = bossInfo.name, fontSize = 26, fontWeight = "bold", fontColor = BOSS_NAME_CLR },
                                                },
                                            }
                                        end
                                    end)(),
                                    -- 已击败叠加
                                    not isAlive and UI.Panel {
                                        position = "absolute",
                                        width = "100%", height = "100%",
                                        justifyContent = "center", alignItems = "center",
                                        backgroundColor = {225, 220, 210, 160},
                                        children = {
                                            UI.Panel {
                                                paddingHorizontal = 20, paddingVertical = 8,
                                                borderWidth = 3, borderColor = DEAD_CLR,
                                                borderRadius = 4,
                                                backgroundColor = {255, 245, 238, 230},
                                                transform = { { rotate = "-8deg" } },
                                                children = {
                                                    UI.Label { text = "已 击 败", fontSize = 24, fontWeight = "bold", fontColor = DEAD_CLR },
                                                },
                                            },
                                        },
                                    } or nil,
                                    -- 左上：等级标签
                                    UI.Panel {
                                        position = "absolute", left = 8, top = 8,
                                        backgroundColor = {255, 250, 240, 240},
                                        borderRadius = 12,
                                        borderWidth = 1.5, borderColor = FRAME_BORDER,
                                        paddingHorizontal = 10, paddingVertical = 4,
                                        boxShadow = { { x = 0, y = 1, blur = 3, spread = 0, color = {0, 0, 0, 25} } },
                                        children = {
                                            UI.Label { text = "Lv." .. bossInfo.level, fontSize = 15, fontWeight = "bold", fontColor = BOSS_NAME_CLR },
                                        },
                                    },
                                    -- 右上：状态标签
                                    UI.Panel {
                                        position = "absolute", right = 8, top = 8,
                                        backgroundColor = isAlive and {230, 248, 235, 250} or {255, 238, 235, 250},
                                        borderRadius = 12,
                                        borderWidth = 1.5, borderColor = isAlive and ALIVE_CLR or DEAD_CLR,
                                        paddingHorizontal = 10, paddingVertical = 4,
                                        boxShadow = { { x = 0, y = 1, blur = 3, spread = 0, color = {0, 0, 0, 25} } },
                                        children = {
                                            UI.Label { text = isAlive and "活跃中" or "已击败", fontSize = 14, fontWeight = "bold", fontColor = isAlive and ALIVE_CLR or DEAD_CLR },
                                        },
                                    },
                                },
                            },

                            -- ===== 信息面板 =====
                            UI.Panel {
                                width = "100%", padding = 12, gap = 6,
                                children = {
                                    -- 名称 + 技能
                                    UI.Panel {
                                        width = "100%", flexDirection = "row", alignItems = "center",
                                        children = {
                                            UI.Label { text = bossInfo.name, fontSize = 24, fontWeight = "bold", fontColor = BOSS_NAME_CLR },
                                            UI.Panel { flex = 1 },
                                            UI.Panel {
                                                paddingHorizontal = 10, paddingVertical = 3,
                                                borderRadius = 12, borderWidth = 1,
                                                borderColor = {SKILL_CLR[1], SKILL_CLR[2], SKILL_CLR[3], 120},
                                                backgroundColor = {SKILL_CLR[1], SKILL_CLR[2], SKILL_CLR[3], 20},
                                                children = {
                                                    UI.Label { text = "必杀 " .. bossInfo.skill, fontSize = 13, fontColor = SKILL_CLR, fontWeight = "bold" },
                                                },
                                            },
                                        },
                                    },

                                    -- HP 条
                                    UI.Panel {
                                        width = "100%", flexDirection = "row", alignItems = "center", marginTop = 6,
                                        children = {
                                            UI.Panel {
                                                paddingHorizontal = 8, paddingVertical = 2,
                                                backgroundColor = {60, 45, 30, 200},
                                                borderRadius = 8,
                                                marginRight = 8,
                                                children = {
                                                    UI.Label { text = "HP", fontSize = 12, fontWeight = "bold", fontColor = {255, 220, 130, 255} },
                                                },
                                            },
                                            UI.Panel {
                                                flex = 1, height = 20,
                                                backgroundColor = {190, 200, 195, 255},
                                                borderRadius = 8,
                                                borderWidth = 1.5, borderColor = CARD_BORDER,
                                                overflow = "hidden",
                                                children = {
                                                    UI.Panel {
                                                        width = math.max(1, math.floor(hpPercent * 100)) .. "%",
                                                        height = "100%",
                                                        borderRadius = 8,
                                                        backgroundGradient = {
                                                            type = "linear", direction = "to-right",
                                                            from = hpBarColor,
                                                            to = {math.min(255, hpBarColor[1] + 40), math.min(255, hpBarColor[2] + 30), hpBarColor[3], 255},
                                                        },
                                                    },
                                                    -- HP文字叠加
                                                    UI.Panel {
                                                        position = "absolute", width = "100%", height = "100%",
                                                        justifyContent = "center", alignItems = "center",
                                                        children = {
                                                            UI.Label {
                                                                text = FormatHP(bossStatus.hp) .. " / " .. FormatHP(bossStatus.maxHp),
                                                                fontSize = 12, fontColor = {255, 255, 255, 230}, fontWeight = "bold",
                                                                textShadow = { offsetX = 0, offsetY = 1, blur = 2, color = {0, 0, 0, 150} },
                                                            },
                                                        },
                                                    },
                                                },
                                            },
                                        },
                                    },

                                    -- 属性行（攻击 / 防御）
                                    UI.Panel {
                                        width = "100%", flexDirection = "row", gap = 12, marginTop = 6,
                                        children = {
                                            UI.Panel {
                                                flex = 1,
                                                flexDirection = "row", alignItems = "center",
                                                justifyContent = "space-between",
                                                paddingHorizontal = 10, paddingVertical = 6,
                                                backgroundColor = {245, 235, 225, 200},
                                                borderRadius = 8,
                                                borderWidth = 1, borderColor = {210, 195, 170, 200},
                                                children = {
                                                    UI.Label { text = "攻击", fontSize = 15, fontColor = HINT_COLOR },
                                                    UI.Label { text = tostring(bossInfo.attack), fontSize = 17, fontColor = HP_RED, fontWeight = "bold" },
                                                },
                                            },
                                            UI.Panel {
                                                flex = 1,
                                                flexDirection = "row", alignItems = "center",
                                                justifyContent = "space-between",
                                                paddingHorizontal = 10, paddingVertical = 6,
                                                backgroundColor = {235, 240, 245, 200},
                                                borderRadius = 8,
                                                borderWidth = 1, borderColor = {190, 200, 210, 200},
                                                children = {
                                                    UI.Label { text = "防御", fontSize = 15, fontColor = HINT_COLOR },
                                                    UI.Label { text = tostring(bossInfo.defense), fontSize = 17, fontColor = {80, 130, 180, 255}, fontWeight = "bold" },
                                                },
                                            },
                                        },
                                    },

                                    -- 分隔线 ── 掉落预览 ──
                                    CreateDivider("掉落预览", { padH = 0, marginV = 6, fontSize = 14 }),

                                    -- 掉落物品图标行
                                    UI.Panel {
                                        width = "100%", flexDirection = "row", alignItems = "center", gap = 12,
                                        justifyContent = "center",
                                        paddingVertical = 4,
                                        children = dropPreviewChildren,
                                    },

                                    -- 击杀奖励
                                    UI.Panel {
                                        width = "100%", flexDirection = "row", alignItems = "center",
                                        justifyContent = "center", gap = 20, marginTop = 6,
                                        children = {
                                            UI.Panel {
                                                flexDirection = "row", alignItems = "center", gap = 6,
                                                children = {
                                                    AssetHelper.CreateIcon(A.CURRENCY_SILVER, 20),
                                                    UI.Label { text = FormatHP(bossInfo.rewardSilver), fontSize = 16, fontColor = {180, 200, 220, 255}, fontWeight = "bold" },
                                                },
                                            },
                                            UI.Panel {
                                                flexDirection = "row", alignItems = "center", gap = 6,
                                                children = {
                                                    AssetHelper.CreateIcon(A.CURRENCY_GOLD, 20),
                                                    UI.Label { text = tostring(bossInfo.rewardGold), fontSize = 16, fontColor = GOLD_TEXT, fontWeight = "bold" },
                                                },
                                            },
                                        },
                                    },
                                },
                            },
                        },
                    },
                },
            },
        },
    }
end

-- ============================================================================
-- 奖励预览弹窗（带物品图标和品质颜色）
-- ============================================================================
local function ShowRewardPreview(bossInfo)
    local dropItems = {}
    if bossInfo.drops then
        for _, drop in ipairs(bossInfo.drops) do
            local dInfo = GetDropDisplayInfo(drop.id)
            local qColor = QUALITY_COLORS[dInfo.quality] or QUALITY_COLORS[1]
            local qName = QUALITY_NAMES[dInfo.quality] or ""

            table.insert(dropItems, UI.Panel {
                width = "100%", flexDirection = "row", alignItems = "center",
                paddingVertical = 6,
                borderBottomWidth = 1, borderBottomColor = FRAME_INNER_BD,
                gap = 8,
                children = {
                    -- 物品图标（带品质框）
                    AssetHelper.CreateQualityIcon(dInfo.icon, 44, qColor),
                    -- 物品名称 + 描述
                    UI.Panel {
                        flex = 1, gap = 2,
                        children = {
                            UI.Panel {
                                flexDirection = "row", alignItems = "center", gap = 4,
                                children = {
                                    UI.Label { text = dInfo.name, fontSize = 14, fontColor = qColor, fontWeight = "bold" },
                                    drop.count and UI.Panel {
                                        paddingHorizontal = 5, paddingVertical = 1,
                                        backgroundColor = {60, 45, 30, 180},
                                        borderRadius = 8,
                                        children = {
                                            UI.Label { text = "x" .. drop.count, fontSize = 10, fontColor = {255, 220, 140, 255}, fontWeight = "bold" },
                                        },
                                    } or nil,
                                },
                            },
                            dInfo.desc ~= "" and UI.Label {
                                text = dInfo.desc, fontSize = 11, fontColor = HINT_COLOR,
                            } or nil,
                        },
                    },
                    -- 掉率
                    UI.Panel {
                        paddingHorizontal = 8, paddingVertical = 3,
                        backgroundColor = {245, 238, 220, 255},
                        borderRadius = 10,
                        borderWidth = 1, borderColor = DIVIDER_GOLD,
                        children = {
                            UI.Label { text = math.floor(drop.rate * 100) .. "%", fontSize = 12, fontColor = GOLD_TEXT, fontWeight = "bold" },
                        },
                    },
                },
            })
        end
    end

    local modal = UI.Modal {
        title = bossInfo.name .. " · 奖励预览",
        size = "sm",
        showCloseButton = true,
        closeOnOverlay = true,
    }
    modal:AddContent(UI.Panel {
        width = "100%", gap = 10,
        children = {
            -- 基础奖励
            UI.Panel {
                width = "100%", padding = 12,
                backgroundColor = BG_INNER,
                borderRadius = 8, borderWidth = 1, borderColor = FRAME_INNER_BD,
                children = {
                    UI.Panel {
                        width = "100%", flexDirection = "row", alignItems = "center", marginBottom = 8,
                        children = {
                            UI.Label { text = "◆", fontSize = 10, fontColor = DIVIDER_GOLD },
                            UI.Label { text = " 基础奖励", fontSize = 15, fontColor = TITLE_COLOR, fontWeight = "bold" },
                        },
                    },
                    UI.Panel {
                        width = "100%", flexDirection = "row", gap = 20,
                        justifyContent = "center",
                        children = {
                            UI.Panel {
                                flexDirection = "row", alignItems = "center", gap = 6,
                                children = {
                                    AssetHelper.CreateIcon(A.CURRENCY_SILVER, 22),
                                    UI.Panel { gap = 0, children = {
                                        UI.Label { text = "银元宝", fontSize = 11, fontColor = HINT_COLOR },
                                        UI.Label { text = FormatHP(bossInfo.rewardSilver), fontSize = 16, fontColor = VALUE_COLOR, fontWeight = "bold" },
                                    }},
                                },
                            },
                            UI.Panel {
                                flexDirection = "row", alignItems = "center", gap = 6,
                                children = {
                                    AssetHelper.CreateIcon(A.CURRENCY_GOLD, 22),
                                    UI.Panel { gap = 0, children = {
                                        UI.Label { text = "金元宝", fontSize = 11, fontColor = HINT_COLOR },
                                        UI.Label { text = tostring(bossInfo.rewardGold), fontSize = 16, fontColor = GOLD_TEXT, fontWeight = "bold" },
                                    }},
                                },
                            },
                        },
                    },
                },
            },
            -- 掉落物品
            #dropItems > 0 and UI.Panel {
                width = "100%", padding = 12,
                backgroundColor = BG_INNER,
                borderRadius = 8, borderWidth = 1, borderColor = FRAME_INNER_BD,
                children = {
                    UI.Panel {
                        width = "100%", flexDirection = "row", alignItems = "center", marginBottom = 6,
                        children = {
                            UI.Label { text = "◆", fontSize = 10, fontColor = DIVIDER_GOLD },
                            UI.Label { text = " 掉落物品", fontSize = 15, fontColor = TITLE_COLOR, fontWeight = "bold" },
                        },
                    },
                    UI.Panel { width = "100%", children = dropItems },
                },
            } or nil,
        },
    })
    modal:Open()
end

-- ============================================================================
-- 伤害排行弹窗
-- ============================================================================
local function ShowDamageRank(bossInfo)
    local rank = WorldBossManager.GetDamageRank(bossInfo.id)
    local myDamage = WorldBossManager.GetPlayerDamage(bossInfo.id)

    local rankRows = {}
    if #rank == 0 then
        table.insert(rankRows, UI.Panel {
            width = "100%", height = 60,
            justifyContent = "center", alignItems = "center",
            children = { UI.Label { text = "暂无伤害记录", fontSize = 14, fontColor = HINT_COLOR } },
        })
    else
        local medalIcons = { "🥇", "🥈", "🥉" }
        for i, entry in ipairs(rank) do
            local mText = medalIcons[i] or ("#" .. i)
            local mColor = i <= 3 and GOLD_TEXT or HINT_COLOR
            local rowBg = (i % 2 == 0) and {0, 0, 0, 0} or {0, 0, 0, 10}
            table.insert(rankRows, UI.Panel {
                width = "100%", flexDirection = "row", alignItems = "center",
                paddingVertical = 7, paddingHorizontal = 4,
                backgroundColor = rowBg,
                borderBottomWidth = (i < #rank) and 1 or 0,
                borderBottomColor = FRAME_INNER_BD,
                children = {
                    UI.Label { text = mText, fontSize = i <= 3 and 18 or 14, width = 30, textAlign = "center" },
                    UI.Label { text = entry.playerName or entry.name or "道友", fontSize = 14, fontColor = LABEL_COLOR, flex = 1 },
                    UI.Label { text = FormatHP(entry.damage), fontSize = 14, fontColor = mColor, fontWeight = "bold" },
                },
            })
        end
    end

    local modal = UI.Modal {
        title = bossInfo.name .. " · 伤害排行",
        size = "sm",
        showCloseButton = true,
        closeOnOverlay = true,
    }
    modal:AddContent(UI.Panel {
        width = "100%", gap = 10,
        children = {
            UI.Panel {
                width = "100%", padding = 12,
                backgroundColor = BG_INNER,
                borderRadius = 8, borderWidth = 1, borderColor = FRAME_INNER_BD,
                children = {
                    -- 表头
                    UI.Panel {
                        width = "100%", flexDirection = "row", alignItems = "center",
                        paddingBottom = 6, borderBottomWidth = 1.5, borderBottomColor = DIVIDER_GOLD,
                        marginBottom = 4,
                        children = {
                            UI.Label { text = "排名", fontSize = 12, fontColor = HINT_COLOR, width = 30, textAlign = "center" },
                            UI.Label { text = "玩家", fontSize = 12, fontColor = HINT_COLOR, flex = 1 },
                            UI.Label { text = "伤害", fontSize = 12, fontColor = HINT_COLOR, textAlign = "right" },
                        },
                    },
                    UI.Panel { width = "100%", children = rankRows },
                },
            },
            -- 我的伤害
            UI.Panel {
                width = "100%", padding = 12,
                backgroundColor = {245, 238, 225, 255},
                borderRadius = 8, borderWidth = 1.5, borderColor = DIVIDER_GOLD,
                flexDirection = "row", justifyContent = "space-between", alignItems = "center",
                boxShadow = { { x = 0, y = 1, blur = 4, spread = 0, color = {0, 0, 0, 20} } },
                children = {
                    UI.Panel {
                        flexDirection = "row", alignItems = "center", gap = 6,
                        children = {
                            UI.Label { text = "⚔", fontSize = 16 },
                            UI.Label { text = "我的总伤害", fontSize = 14, fontColor = LABEL_COLOR, fontWeight = "bold" },
                        },
                    },
                    UI.Label { text = FormatHP(myDamage), fontSize = 20, fontColor = GOLD_TEXT, fontWeight = "bold" },
                },
            },
        },
    })
    modal:Open()
end

-- ============================================================================
-- RebuildUI - 主界面构建
-- ============================================================================
function WorldBossScene.RebuildUI()
    if not root_ then return end
    bossAnimInstances_ = {}
    root_:RemoveAllChildren()

    local p = PlayerData.GetPlayer()
    WorldBossManager.InitNewCharacter(p)

    local bossList = WorldBossManager.GetBossList()
    local totalBosses = #bossList

    if currentBossIdx_ < 1 then currentBossIdx_ = 1 end
    if currentBossIdx_ > totalBosses then currentBossIdx_ = totalBosses end

    local bossStatus = bossList[currentBossIdx_]
    local bossInfo = GetBossInfo(bossStatus.id)

    local pLevel = p and p.level or 1
    local isActive = WorldBossManager.IsBossActive(bossStatus.id)
    local canChallenge = bossStatus.isAlive and isActive and pLevel >= (bossInfo.level - 10)
    local todayKills = p and p.worldBossData and p.worldBossData.todayBossKills or 0

    -- 弹窗式布局：半透明遮罩 + 居中面板（双层嵌套框架）
    local layout = UI.Panel {
        width = "100%", height = "100%",
        backgroundColor = BG_OVERLAY,
        justifyContent = "center", alignItems = "center",
        children = {
            -- ====== 主面板（外框·棕色边） ======
            UI.Panel {
                width = "92%", height = "92%",
                backgroundColor = BG_MAIN,
                borderRadius = 12,
                borderWidth = 3,
                borderColor = FRAME_BORDER,
                overflow = "hidden",
                boxShadow = {
                    { x = 0, y = 4, blur = 20, spread = 3, color = {0, 0, 0, 60} },
                },
                children = {
                    -- 内框（浅色底）
                    UI.Panel {
                        width = "100%", height = "100%",
                        backgroundColor = BG_INNER,
                        borderRadius = 8,
                        margin = 4,
                        borderWidth = 1,
                        borderColor = FRAME_INNER_BD,
                        children = {
                            -- ======== 顶部标题栏 ========
                            UI.Panel {
                                width = "100%",
                                paddingVertical = 12,
                                alignItems = "center",
                                children = {
                                    -- 上装饰线
                                    TitleDecoLine("55%"),
                                    -- 标题
                                    UI.Label {
                                        text = "世 界 B O S S",
                                        fontSize = 22, fontWeight = "bold",
                                        fontColor = TITLE_COLOR,
                                        marginVertical = 6,
                                        textShadow = { offsetX = 1, offsetY = 2, blur = 3, color = {255, 255, 240, 100} },
                                    },
                                    -- 下装饰线（对称菱形）
                                    UI.Panel {
                                        width = "60%", height = 12,
                                        flexDirection = "row", alignItems = "center", justifyContent = "center",
                                        alignSelf = "center",
                                        children = {
                                            GoldGradientLine("to-right", { flex = 1 }),
                                            UI.Panel {
                                                width = 8, height = 8,
                                                backgroundColor = DIVIDER_GOLD,
                                                borderRadius = 1,
                                                marginHorizontal = 6,
                                                transform = { { rotate = "45deg" } },
                                            },
                                            GoldGradientLine("to-left", { flex = 1 }),
                                        },
                                    },
                                    -- 关闭按钮
                                    UI.Panel {
                                        position = "absolute", right = 10, top = 10,
                                        width = 32, height = 32, borderRadius = 16,
                                        backgroundColor = CLOSE_BG,
                                        justifyContent = "center", alignItems = "center",
                                        borderWidth = 1.5, borderColor = {200, 100, 80, 255},
                                        boxShadow = { { x = 0, y = 2, blur = 4, spread = 0, color = {0, 0, 0, 50} } },
                                        onClick = function()
                                            GameState.ChangeState("MAIN_SCENE")
                                        end,
                                        children = {
                                            UI.Label { text = "✕", fontSize = 14, fontColor = {255, 240, 230, 255}, fontWeight = "bold" },
                                        },
                                    },
                                    -- 刷新按钮
                                    UI.Button {
                                        position = "absolute", left = 10, top = 10,
                                        paddingHorizontal = 10, paddingVertical = 5,
                                        borderRadius = 12,
                                        backgroundGradient = {
                                            type = "linear", direction = "to-bottom",
                                            from = {235, 220, 180, 255}, to = {210, 190, 145, 255},
                                        },
                                        borderWidth = 1, borderColor = BTN_BORDER,
                                        boxShadow = { { x = 0, y = 1, blur = 3, spread = 0, color = {0, 0, 0, 25} } },
                                        onClick = function()
                                            WorldBossManager.RefreshBosses()
                                            battleResult_ = nil
                                            ShowToast("世界BOSS已刷新", "success")
                                            WorldBossScene.RebuildUI()
                                        end,
                                        children = {
                                            UI.Label { text = "刷新", fontSize = 14, fontColor = BTN_TEXT, fontWeight = "bold" },
                                        },
                                    },
                                },
                            },

                            -- ======== BOSS切换标签 ========
                            BossSwitcher(bossList, currentBossIdx_, function(idx)
                                currentBossIdx_ = idx
                                battleResult_ = nil
                                WorldBossScene.RebuildUI()
                            end),

                            -- ======== 滚动内容区 ========
                            UI.ScrollView {
                                width = "100%", flex = 1,
                                paddingTop = 4, paddingBottom = 8,
                                children = {
                                    -- BOSS展示卡
                                    BossCard(bossInfo, bossStatus),

                                    -- 挑战时间
                                    UI.Panel {
                                        width = "100%", paddingHorizontal = 16, paddingTop = 10,
                                        children = {
                                            UI.Panel {
                                                width = "100%",
                                                flexDirection = "row", alignItems = "center", justifyContent = "center",
                                                paddingVertical = 8,
                                                backgroundColor = {245, 240, 228, 255},
                                                borderRadius = 8,
                                                borderWidth = 1, borderColor = {220, 210, 190, 255},
                                                gap = 8,
                                                children = {
                                                    UI.Label { text = "⏰", fontSize = 16 },
                                                    UI.Label { text = "挑战时间", fontSize = 15, fontColor = HINT_COLOR },
                                                    UI.Label { text = "18:00 - 20:00", fontSize = 16, fontColor = LABEL_COLOR, fontWeight = "bold" },
                                                },
                                            },
                                        },
                                    },

                                    -- 战斗结果
                                    battleResult_ and UI.Panel {
                                        width = "100%", paddingHorizontal = 16, paddingTop = 6,
                                        children = {
                                            UI.Panel {
                                                width = "100%",
                                                backgroundColor = {250, 245, 230, 255},
                                                borderRadius = 8,
                                                borderWidth = 1.5, borderColor = DIVIDER_GOLD,
                                                padding = 10,
                                                flexDirection = "row", alignItems = "center", gap = 6,
                                                children = {
                                                    UI.Label { text = "⚔", fontSize = 18 },
                                                    UI.Label { text = battleResult_, fontSize = 15, fontColor = BOSS_NAME_CLR, flex = 1 },
                                                },
                                            },
                                        },
                                    } or nil,

                                    -- 今日击杀统计
                                    UI.Panel {
                                        width = "100%", paddingHorizontal = 16, paddingTop = 6,
                                        children = {
                                            UI.Panel {
                                                width = "100%", flexDirection = "row", alignItems = "center", justifyContent = "center", gap = 4,
                                                children = {
                                                    UI.Label { text = "今日击杀：", fontSize = 15, fontColor = HINT_COLOR },
                                                    UI.Label { text = tostring(todayKills), fontSize = 18, fontColor = GOLD_TEXT, fontWeight = "bold" },
                                                    UI.Label { text = " 次", fontSize = 15, fontColor = HINT_COLOR },
                                                },
                                            },
                                        },
                                    },
                                },
                            },

                            -- ======== 底部操作栏 ========
                            UI.Panel {
                                width = "100%",
                                paddingHorizontal = 14, paddingVertical = 10,
                                borderTopWidth = 1.5, borderTopColor = DIVIDER_GOLD,
                                backgroundColor = BG_MAIN,
                                children = {
                                    UI.Panel {
                                        width = "100%", flexDirection = "row", gap = 12,
                                        children = {
                                            StyledButton(
                                                canChallenge and "前往挑战" or ((not bossStatus.isAlive) and "已击败" or ((not isActive) and "未刷新" or ("需Lv." .. (bossInfo.level - 10)))),
                                                function()
                                                    if not canChallenge then
                                                        if not bossStatus.isAlive then
                                                            ShowToast(bossInfo.name .. "已被击败，等待刷新", "warning")
                                                        elseif not isActive then
                                                            local st = bossInfo.spawnTime
                                                            local timeText = st and string.format("%02d:%02d", st.hour or 0, st.min or 0) or "活动时间"
                                                            ShowToast(bossInfo.name .. "将在 " .. timeText .. " 前后刷新", "warning")
                                                        else
                                                            ShowToast("等级不足，需要达到 Lv." .. (bossInfo.level - 10) .. " 才能挑战", "warning")
                                                        end
                                                        return
                                                    end
                                                    local ok, msg = WorldBossManager.ChallengeBoss(bossStatus.id)
                                                    if ok then
                                                        battleResult_ = msg or "进入BOSS战斗！"
                                                        ShowToast(battleResult_, "success")
                                                        GameState.ChangeState("BATTLE")
                                                    else
                                                        ShowToast(msg or "挑战失败", "error")
                                                        WorldBossScene.RebuildUI()
                                                    end
                                                end,
                                                { flex = 1, disabled = not canChallenge }
                                            ),
                                            StyledButton("伤害排行", function()
                                                ShowDamageRank(bossInfo)
                                            end, { flex = 1 }),
                                        },
                                    },
                                },
                            },
                        },
                    },
                },
            },
        },
    }

    root_:AddChild(layout)
end

-- ============================================================================
-- 场景生命周期
-- ============================================================================
function WorldBossScene.OnEnter()
    currentBossIdx_ = 1
    battleResult_ = nil

    root_ = UI.SafeAreaView {
        width = "100%", height = "100%",
        backgroundColor = BG_OVERLAY,
    }
    UI.SetRoot(root_)
    WorldBossScene.RebuildUI()
    print("[WorldBossScene] OnEnter")
end

function WorldBossScene.OnExit()
    bossAnimInstances_ = {}
    if root_ then root_:RemoveAllChildren() end
    root_ = nil
    battleResult_ = nil
    print("[WorldBossScene] OnExit")
end

function WorldBossScene.OnUpdate(dt)
    updateBossAnims(dt)
end

return WorldBossScene

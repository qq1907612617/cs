-- LeaderScene.lua - 掌门挑战界面（竖屏适配 + LeaderManager对接）
local UI = require("urhox-libs/UI")
local GameState = require "Core.GameState"
local PlayerData = require "Core.PlayerData"
local LeaderManager = require "Systems.LeaderManager"
local BattleManager = require "Battle.BattleManager"
local ElementConfig = require "Config.ElementConfig"

local LeaderScene = {}
local root_ = nil

-- ==============================
-- 仙侠古卷配色
-- ==============================
local PANEL_BG        = {228, 215, 188, 255}
local PANEL_BORDER    = {135, 95, 48, 255}
local TITLE_BG        = {118, 78, 35, 255}
local TITLE_BORDER    = {90, 58, 25, 255}
local TITLE_TEXT      = {255, 245, 218, 255}
local CONTENT_BG      = {238, 228, 208, 255}
local CONTENT_BORDER  = {195, 172, 130, 255}
local TEXT_DARK       = {42, 28, 15, 255}
local TEXT_BROWN      = {88, 58, 32, 255}
local TEXT_LIGHT      = {255, 248, 228, 255}
local TEXT_GOLD       = {215, 185, 110, 255}
local BTN_GOLD_BG     = {215, 170, 55, 255}
local BTN_GOLD_BORDER = {185, 142, 35, 255}
local BTN_BROWN_BG    = {135, 92, 50, 255}
local BTN_BROWN_BORDER= {105, 68, 32, 255}
local BTN_TEXT        = {65, 38, 10, 255}
local CARD_BG         = {215, 195, 165, 220}
local CARD_BORDER     = {170, 145, 105, 150}
local OVERLAY_BG      = {0, 0, 0, 120}

-- ==============================
-- 字体常量
-- ==============================
local FONT_TITLE     = 18
local FONT_SUBTITLE  = 15
local FONT_SECTION   = 14
local FONT_BODY      = 13
local FONT_BTN       = 14
local FONT_SMALL     = 11
local FONT_TINY      = 10

function LeaderScene.ShowToast(m, v) if UI.ShowToast then UI.ShowToast(m, v or "info") end end
function LeaderScene.OnEnter() LeaderScene.RebuildUI() end
function LeaderScene.OnExit() root_ = nil end
function LeaderScene.OnUpdate(dt) end

function LeaderScene.RebuildUI()
    root_ = nil
    local p = PlayerData.GetPlayer()
    local allLeaders = LeaderManager.GetAllLeaders()
    local children = {}

    table.insert(children, UI.Panel {
        width = "100%", padding = 10, marginBottom = 6,
        backgroundColor = CONTENT_BG, borderRadius = 8, borderWidth = 1.5, borderColor = CONTENT_BORDER,
        children = {
            UI.Label { text = "掌门挑战（全门派唯一老大）", fontSize = FONT_SECTION, fontColor = TEXT_DARK, fontWeight = "bold", textAlign = "center", marginBottom = 5 },
            UI.Label { text = "需要等级：" .. LeaderManager.CHALLENGE_LEVEL_REQ .. "级  每天1次", fontSize = FONT_SMALL, fontColor = TEXT_BROWN, textAlign = "center" },
            UI.Label { text = "费用：铜钱" .. LeaderManager.CHALLENGE_COST_COPPER .. "  银元宝" .. LeaderManager.CHALLENGE_COST_SILVER, fontSize = FONT_SMALL, fontColor = TEXT_BROWN, textAlign = "center" },
        },
    })

    local elements = ElementConfig.Elements
    for _, elem in ipairs(elements) do
        local leader = allLeaders[elem.id]
        local isCurrentLeader = leader and leader.playerName == p.name
        local elemColor = elem.color or {200,200,200,255}

        table.insert(children, UI.Panel {
            width = "100%", padding = 8, marginBottom = 4,
            backgroundColor = CONTENT_BG, borderRadius = 6, borderWidth = 1.5,
            borderColor = isCurrentLeader and TEXT_GOLD or CONTENT_BORDER,
            flexDirection = "row", alignItems = "center", gap = 8,
            children = {
                UI.Panel { width = 40, height = 40, borderRadius = 20, backgroundColor = elemColor,
                    justifyContent = "center", alignItems = "center",
                    children = { UI.Label { text = elem.name, fontSize = 18, fontColor = TEXT_LIGHT, fontWeight = "bold" } },
                },
                UI.Panel { flex = 1, gap = 2, children = {
                    UI.Label { text = elem.fullName, fontSize = FONT_BODY, fontColor = TEXT_DARK, fontWeight = "bold" },
                    UI.Label { text = leader and ("掌门：" .. leader.playerName .. " Lv." .. leader.level) or "暂无掌门",
                        fontSize = FONT_SMALL, fontColor = TEXT_BROWN },
                }},
                UI.Panel { width = 56, height = 36, justifyContent = "center", alignItems = "center",
                    backgroundColor = isCurrentLeader and {140,120,100,200} or BTN_GOLD_BG, borderRadius = 6,
                    onClick = function()
                        if isCurrentLeader then LeaderScene.ShowToast("你已是本派掌门！", "info"); return end
                        local SkillSystem = require "Systems.SkillSystem"
                        local PetManager = require "Systems.PetManager"
                        local enemyLevel = leader and leader.level or math.min(p.level + 5, 150)
                        local multiplier = 1.0 + (leader and leader.challengeWins or 0) * 0.05
                        local playerUnit = {
                            id = "player_" .. p.name, name = p.name, level = p.level,
                            element = p.element or "GOLD", isPlayer = true, isPet = false,
                            maxHp = p.maxHp or 1000, hp = p.hp or p.maxHp or 1000,
                            maxMp = p.maxMp or 500, mp = p.mp or p.maxMp or 500,
                            attack = p.attack or 50, defense = p.defense or 30,
                            magicAtk = p.magicAtk or 50, magicDef = p.magicDef or 30,
                            speed = p.speed or 30,
                            critRate = p.critRate or 0.05, critDmg = p.critDmg or 1.5,
                            skills = SkillSystem.BuildBattleSkills(p, p.element),
                            buffs = {}, alive = true, defending = false,
                        }
                        local team = { playerUnit }
                        local petUnit = PetManager.GetActivePetBattleUnit()
                        if petUnit then table.insert(team, petUnit) end
                        local bossUnit = {
                            id = "leader_" .. elem.id, name = leader and leader.playerName or "前任掌门",
                            level = enemyLevel, element = elem.id, isPlayer = false, isPet = false,
                            maxHp = math.floor(8000 * multiplier), hp = math.floor(8000 * multiplier),
                            maxMp = 1000, mp = 1000,
                            attack = math.floor(150 * multiplier), defense = math.floor(80 * multiplier),
                            magicAtk = math.floor(150 * multiplier), magicDef = math.floor(80 * multiplier),
                            speed = math.floor(50 * multiplier),
                            skills = {
                                { id = "leader_skill_1", name = "掌门之力", type = "physical", power = 1.5, mpCost = 0, target = "single" },
                                { id = "leader_skill_2", name = "门派绝技", type = "magic", power = 1.8, mpCost = 50, target = "single" },
                            },
                            buffs = {}, alive = true, defending = false,
                        }
                        BattleManager.StartBattle(team, {bossUnit}, "main_city", "leader_challenge")
                        BattleManager.AddOnFinish(function(isVictory)
                            if isVictory then
                                LeaderManager.OnVictory(p, elem.id)
                            else
                                LeaderManager.OnDefeat(p, elem.id)
                            end
                            LeaderScene.RebuildUI()
                        end)
                        GameState.ChangeState("BATTLE")
                    end,
                    children = {
                        UI.Label { text = isCurrentLeader and "在任" or "挑战", fontSize = FONT_SMALL,
                            fontColor = TEXT_LIGHT, fontWeight = "bold" },
                    },
                },
            },
        })
    end

    table.insert(children, UI.Panel {
        width = "100%", height = 38, marginTop = 6,
        backgroundColor = BTN_BROWN_BG, borderRadius = 6, borderWidth = 1.5, borderColor = BTN_BROWN_BORDER,
        justifyContent = "center", alignItems = "center",
        onClick = function() GameState.ChangeState("MAIN_SCENE") end,
        children = { UI.Label { text = "返回", fontSize = FONT_SECTION, fontColor = TEXT_LIGHT, fontWeight = "bold" } },
    })

    root_ = UI.Panel { width = "100%", height = "100%", justifyContent = "center", alignItems = "center",
        backgroundColor = OVERLAY_BG,
        children = {
            UI.Panel { width = "88%", maxHeight = "88%", backgroundColor = PANEL_BG, borderRadius = 12,
                borderWidth = 2.5, borderColor = PANEL_BORDER, overflow = "hidden",
                children = {
                    UI.Panel { width = "100%", height = 48, backgroundColor = TITLE_BG,
                        justifyContent = "center", alignItems = "center",
                        children = { UI.Label { text = "掌门挑战", fontSize = FONT_TITLE, fontColor = TITLE_TEXT, fontWeight = "bold" } },
                    },
                    UI.ScrollView { flex = 1, flexBasis = 0, width = "100%", scrollDirection = "vertical",
                        children = { UI.Panel { width = "100%", padding = 10, children = children } },
                    },
                },
            },
        },
    }
    UI.SetRoot(root_, true)
end

return LeaderScene

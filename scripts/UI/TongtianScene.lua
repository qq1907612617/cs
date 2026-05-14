-- TongtianScene.lua - 通天塔场景（问道官方一比一·星君挑战）
local UI = require("urhox-libs/UI")
local GameState = require "Core.GameState"
local PlayerData = require "Core.PlayerData"
local TongtianManager = require "Systems.TongtianManager"

local TongtianScene = {}
local root_ = nil
local currentFloor_ = 1

-- ==============================
-- 通天塔暗色调配色（维持原有暗色氛围）
-- ==============================
local PANEL_BG        = {30, 25, 20, 255}
local PANEL_BORDER    = {80, 60, 40, 255}
local TITLE_BG        = {50, 35, 20, 240}
local TITLE_BORDER    = {185, 142, 35, 255}
local TITLE_TEXT      = {255, 230, 170, 255}
local CONTENT_BG      = {55, 45, 35, 230}
local CONTENT_BORDER  = {100, 80, 60, 255}
local TEXT_DARK       = {220, 200, 170, 255}
local TEXT_BROWN      = {160, 140, 120, 255}
local TEXT_LIGHT      = {255, 248, 228, 255}
local TEXT_GOLD       = {215, 170, 55, 255}
local BTN_GOLD_BG     = {215, 170, 55, 255}
local BTN_GOLD_BORDER = {185, 142, 35, 255}
local BTN_BROWN_BG    = {100, 70, 40, 255}
local BTN_BROWN_BORDER= {60, 40, 20, 255}
local BTN_TEXT        = {65, 38, 10, 255}
local CARD_BG         = {55, 45, 35, 230}
local CARD_BORDER     = {100, 80, 60, 255}
local GREEN_ONLINE    = {60, 180, 60, 255}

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

local function ShowToast(m,v) if UI.ShowToast then UI.ShowToast(m,v or "info") end end

function TongtianScene.OnEnter()
    local p = PlayerData.GetPlayer()
    if not p then return end
    currentFloor_ = TongtianManager.GetFloor(p)
    if currentFloor_ > TongtianManager.MAX_DAILY_FLOORS then currentFloor_ = TongtianManager.MAX_DAILY_FLOORS end
    TongtianScene.RebuildUI()
end

function TongtianScene.OnExit()
    if root_ then root_:Destroy() end
end

function TongtianScene.OnUpdate(dt) end

local function GetXingjunColor(xjId)
    local colors = {
        tianshu = {200,180,100,255}, tianxuan = {100,150,200,255},
        tianji = {180,100,180,255}, tianquan = {200,80,80,255},
        yuheng = {200,50,50,255}, kaiyang = {100,100,220,255},
        yaoguang = {220,200,50,255},
    }
    return colors[xjId] or {200,200,200,255}
end

function TongtianScene.RebuildUI()
    if root_ then root_:Destroy() end
    local p = PlayerData.GetPlayer()
    if not p then return end

    TongtianManager.InitNewCharacter(p)
    local info = TongtianManager.GetInfo(p)
    local floorInfo = TongtianManager.GetCurrentFloorInfo(p, currentFloor_)
    local children = {}

    -- 塔层顶栏
    table.insert(children, UI.Panel { width="100%", height=48,
        backgroundColor=TITLE_BG, borderBottomWidth=2, borderBottomColor=TITLE_BORDER,
        flexDirection="row", justifyContent="center", alignItems="center",
        children={
            UI.Label { text="通天塔 · 第" .. currentFloor_ .. "层", fontSize=FONT_TITLE, fontColor=TITLE_TEXT, fontWeight="bold" },
        }
    })

    -- 阶段+层数信息
    local phaseText = info.phase == "xiulian" and "修炼阶段" or "突 破 阶 段"
    local phaseColor = info.phase == "xiulian" and {100,200,255,255} or TEXT_GOLD
    local targetText = info.targetFloor > 0 and ("目标层: " .. info.targetFloor .. "层") or "目标层: 自动"

    table.insert(children, UI.Panel { width="100%", padding=8, marginBottom=5,
        backgroundColor=CONTENT_BG, borderRadius=6, borderWidth=1, borderColor=CONTENT_BORDER,
        flexDirection="row", justifyContent="space-between", alignItems="center",
        children={
            UI.Label { text=phaseText, fontSize=FONT_SECTION, fontColor=phaseColor, fontWeight="bold" },
            UI.Label { text=targetText, fontSize=FONT_SMALL, fontColor=TEXT_BROWN },
            UI.Label { text=info.clearedToday and "今日完成" or ("剩余" .. math.max(0, (info.maxAttempts or 3) - (info.attempts or 0)) .. "次"), fontSize=FONT_SMALL, fontColor=info.clearedToday and GREEN_ONLINE or TEXT_GOLD },
        }
    })

    if floorInfo and floorInfo.xingjun then
        -- 星君卡片
        local xj = floorInfo.xingjun
        local pet = floorInfo.pet
        local xjColor = GetXingjunColor(xj.id)
        local isCleared = floorInfo.isCleared

        table.insert(children, UI.Panel { width="100%", padding=12, marginBottom=5,
            backgroundColor=isCleared and {40,50,40,230} or {55,45,35,230}, borderRadius=10,
            borderWidth=2, borderColor=isCleared and {80,120,80,255} or xjColor,
            flexDirection="row", gap=12, alignItems="center",
            children={
                -- 星君头像
                UI.Panel { width=64, height=64, borderRadius=32,
                    backgroundColor=xjColor, borderWidth=2, borderColor={255,200,100,200},
                    justifyContent="center", alignItems="center",
                    children={ UI.Label { text="星", fontSize=26, fontColor={255,255,255,255}, fontWeight="bold" } }
                },
                -- 星君信息
                UI.Panel { flex=1, gap=3,
                    children={
                        UI.Panel { flexDirection="row", justifyContent="space-between",
                            children={
                                UI.Label { text=xj.name, fontSize=FONT_SECTION, fontColor=xjColor, fontWeight="bold" },
                                UI.Label { text=floorInfo.isTargetFloor and "★目标层" or "", fontSize=FONT_SMALL, fontColor=TEXT_GOLD, fontWeight="bold" },
                            }
                        },
                        UI.Label { text=xj.desc, fontSize=FONT_SMALL, fontColor=TEXT_BROWN },
                        UI.Label { text="携宠: " .. pet.name .. "(" .. pet.desc .. ")", fontSize=FONT_SMALL, fontColor={200,150,100,255} },
                        UI.Panel { width=128, height=36, marginTop=4, justifyContent="center", alignItems="center",
                            backgroundColor=isCleared and {60,80,60,200} or {180,80,40,255}, borderRadius=6,
                            borderWidth=1, borderColor=isCleared and {80,120,80,255} or {220,120,60,255},
                            onClick=function()
                                if isCleared then ShowToast("该层星君已被击败", "info"); return end
                                if info.clearedToday then ShowToast("今日通天塔已完成", "info"); return end
                                local ok, msg = TongtianManager.StartBattle(p, currentFloor_)
                                if ok then
                                    GameState.ChangeState("BATTLE")
                                else
                                    ShowToast(msg or "挑战失败", "error")
                                end
                            end,
                            children={ UI.Label { text=isCleared and "已击败 ✓" or "挑 战", fontSize=FONT_BTN, fontColor={255,255,255,255}, fontWeight="bold" } }
                        },
                    }
                },
            }
        })
    end

    -- 已挑战记录
    local records = p.tongtianData and p.tongtianData.starRecords or {}
    local totalCleared = 0
    for _, _ in pairs(records) do totalCleared = totalCleared + 1 end

    if totalCleared > 0 then
        table.insert(children, UI.Label { text="今日已挑战: " .. totalCleared .. "层", fontSize=FONT_SECTION, fontColor=TEXT_GOLD, fontWeight="bold", textAlign="center", marginBottom=3 })
        local recentKeys = {}
        for k, _ in pairs(records) do table.insert(recentKeys, tonumber(k)) end
        table.sort(recentKeys)
        local maxShow = math.min(#recentKeys, 8)
        for i = #recentKeys - maxShow + 1, #recentKeys do
            local key = tostring(recentKeys[i])
            local rec = records[key]
            local xjName = ""
            for _, xj in ipairs(TongtianManager.XINGJUN) do
                if xj.id == rec.xingjunId then xjName = xj.name; break end
            end
            table.insert(children, UI.Panel { width="100%", padding=6, marginBottom=2,
                backgroundColor=CONTENT_BG, borderRadius=4, borderWidth=0.5, borderColor=CONTENT_BORDER,
                flexDirection="row", justifyContent="space-between",
                children={
                    UI.Label { text="第" .. recentKeys[i] .. "层", fontSize=FONT_SMALL, fontColor=TEXT_DARK },
                    UI.Label { text=xjName, fontSize=FONT_SMALL, fontColor={200,150,100,255} },
                    UI.Label { text="已击败", fontSize=FONT_SMALL, fontColor=GREEN_ONLINE },
                }
            })
        end
    end

    -- 操作按钮
    table.insert(children, UI.Panel { width="100%", flexDirection="row", gap=8, marginTop=6,
        children={
            UI.Panel { flex=1, height=40, justifyContent="center", alignItems="center",
                backgroundColor=BTN_GOLD_BG, borderRadius=6, borderWidth=1, borderColor=BTN_GOLD_BORDER,
                onClick=function()
                    if not floorInfo or floorInfo.isCleared then
                        ShowToast("该层已击败，自动进入下一层", "info")
                        currentFloor_ = currentFloor_ + 1
                        TongtianScene.RebuildUI()
                        return
                    end
                end,
                children={ UI.Label { text="下一层", fontSize=FONT_BTN, fontColor=BTN_TEXT, fontWeight="bold" } }
            },
            UI.Panel { flex=1, height=40, justifyContent="center", alignItems="center",
                backgroundColor=BTN_BROWN_BG, borderRadius=6, borderWidth=1, borderColor=BTN_BROWN_BORDER,
                onClick=function() GameState.ChangeState("MAIN_SCENE") end,
                children={ UI.Label { text="退出", fontSize=FONT_BTN, fontColor=TITLE_TEXT, fontWeight="bold" } }
            },
        }
    })

    root_ = UI.Panel { width="100%", height="100%",
        justifyContent="center", alignItems="center",
        backgroundColor=PANEL_BG,
        children={ UI.Panel { width="100%", height="100%",
            backgroundImage="Textures/Scenes/scene_tower.png", backgroundFit="cover",
            children={
                UI.Panel { width="100%", height="100%", backgroundColor={0,0,0,100},
                    children={
                        UI.ScrollView { width="100%", height="100%", scrollDirection="vertical",
                            children={ UI.Panel { width="100%", padding=8, children=children } }
                        },
                    }
                },
            }
        }}
    }
    UI.SetRoot(root_, true)
end

return TongtianScene

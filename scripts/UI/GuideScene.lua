-- GuideScene.lua - 新手引导/功能介绍界面（仙侠古卷风格）
local UI = require("urhox-libs/UI")
local GameState = require "Core.GameState"
local PlayerData = require "Core.PlayerData"
local GuideManager = require "Systems.GuideManager"
local ActionClient = require "network.ActionClient"

local GuideScene = {}
local root_ = nil
local currentIndex_ = 1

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
local DIVIDER_GOLD    = {215, 170, 55, 255}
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

function GuideScene.ShowToast(m,v) if UI.ShowToast then UI.ShowToast(m,v or "info") end end

function GuideScene.OnEnter()
    currentIndex_ = 1
    GuideScene.RebuildUI()
end

function GuideScene.OnExit()
    if root_ then root_:Destroy() end
end

function GuideScene.OnUpdate(dt) end

function GuideScene.RebuildUI()
    if root_ then root_:Destroy() end
    local p = PlayerData.GetPlayer()
    local steps = GuideManager.GuideSteps
    local total = #steps
    local step = steps[currentIndex_]
    local completedCount = GuideManager.GetCompletedCount(p)
    local progress = GuideManager.GetGuideProgress(p)
    local children = {}

    -- 进度条
    table.insert(children, UI.Panel { width="100%", padding=8, marginBottom=5,
        backgroundColor=CONTENT_BG, borderRadius=6, borderWidth=1, borderColor=CONTENT_BORDER,
        children={
            UI.Panel { flexDirection="row", justifyContent="space-between", marginBottom=3,
                children={
                    UI.Label { text="修仙指南", fontSize=FONT_SECTION, fontColor=TEXT_DARK, fontWeight="bold" },
                    UI.Label { text=completedCount.."/"..total, fontSize=FONT_SMALL, fontColor=TEXT_BROWN },
                }
            },
            UI.Panel { width="100%", height=8, backgroundColor={180,165,140,200}, borderRadius=4,
                children={ UI.Panel { width=progress.."%", height="100%", backgroundColor=BTN_GOLD_BG, borderRadius=4 } }
            },
        }
    })

    if not step then
        table.insert(children, UI.Panel { width="100%", padding=20, alignItems="center", gap=10,
            children={
                UI.Label { text="🎉", fontSize=44 },
                UI.Label { text="恭喜完成全部引导！", fontSize=FONT_TITLE, fontColor=TEXT_DARK, fontWeight="bold" },
                UI.Label { text="你已经掌握了修仙世界的所有基础知识。\n现在，开始你的问道之旅吧！", fontSize=FONT_BODY, fontColor=TEXT_BROWN, textAlign="center" },
            }
        })
    else
        table.insert(children, UI.Panel { width="100%", padding=12, marginBottom=5,
            backgroundColor=CONTENT_BG, borderRadius=8, borderWidth=2, borderColor=BTN_GOLD_BORDER,
            children={
                UI.Label { text=step.icon.." "..step.title, fontSize=FONT_SUBTITLE, fontColor=TEXT_DARK, fontWeight="bold", textAlign="center", marginBottom=6 },
                UI.Panel { width=36, height=2, backgroundColor=BTN_GOLD_BORDER, marginBottom=6, marginLeft="auto", marginRight="auto" },
                UI.Label { text=step.desc, fontSize=FONT_BODY, fontColor=TEXT_BROWN, textAlign="center", lineHeight=20 },
            }
        })

        -- 导航按钮
        table.insert(children, UI.Panel { width="100%", flexDirection="row", gap=8, marginBottom=5,
            children={
                UI.Panel { flex=1, height=40, justifyContent="center", alignItems="center",
                    backgroundColor=currentIndex_ > 1 and BTN_GOLD_BG or {180,165,140,200}, borderRadius=6, borderWidth=1, borderColor=BTN_GOLD_BORDER,
                    onClick=function()
                        if currentIndex_ > 1 then
                            currentIndex_ = currentIndex_ - 1
                            GuideScene.RebuildUI()
                        end
                    end,
                    children={ UI.Label { text="上一步", fontSize=FONT_BTN, fontColor=currentIndex_ > 1 and BTN_TEXT or {160,150,130,255}, fontWeight="bold" } }
                },
                UI.Panel { flex=1, height=40, justifyContent="center", alignItems="center",
                    backgroundColor=BTN_GOLD_BG, borderRadius=6, borderWidth=1, borderColor=BTN_GOLD_BORDER,
                    onClick=function()
                        local function advance()
                            if currentIndex_ < total then
                                currentIndex_ = currentIndex_ + 1
                            else
                                GuideScene.ShowToast("所有引导已完成！", "success")
                                GameState.ChangeState("MAIN_SCENE")
                                return
                            end
                            GuideScene.RebuildUI()
                        end
                        if step then
                            ActionClient.Request("guide_complete", { stepId = step.id }, function(ok, msg)
                                if ok then GuideScene.ShowToast(msg or "引导步骤完成", "success") end
                                advance()
                            end)
                        else
                            advance()
                        end
                    end,
                    children={ UI.Label { text=currentIndex_ < total and "下一步" or "完成", fontSize=FONT_BTN, fontColor=BTN_TEXT, fontWeight="bold" } }
                },
            }
        })
    end

    table.insert(children, UI.Panel { width="100%", height=38, marginTop=4,
        backgroundColor=BTN_BROWN_BG, borderRadius=6, borderWidth=1.5, borderColor=BTN_BROWN_BORDER,
        justifyContent="center", alignItems="center",
        onClick=function() GameState.ChangeState("MAIN_SCENE") end,
        children={ UI.Label { text="返回", fontSize=FONT_SECTION, fontColor=TEXT_LIGHT, fontWeight="bold" } }
    })

    root_ = UI.Panel { width="100%", height="100%", justifyContent="center", alignItems="center", backgroundColor=OVERLAY_BG,
        children={ UI.Panel { width="85%", maxWidth=360, backgroundColor=PANEL_BG, borderRadius=12, borderWidth=2.5, borderColor=PANEL_BORDER, overflow="hidden",
            children={
                UI.Panel { width="100%", height=48, backgroundColor=TITLE_BG, justifyContent="center", alignItems="center",
                    children={ UI.Label { text=step and ("引导 "..currentIndex_.."/"..total) or "修仙指南", fontSize=FONT_TITLE, fontColor=TITLE_TEXT, fontWeight="bold" } }
                },
                UI.ScrollView { width="100%", maxHeight=460, scrollDirection="vertical",
                    children={ UI.Panel { width="100%", padding=10, children=children } }
                },
            }
        }}
    }
    UI.SetRoot(root_, true)
end

return GuideScene

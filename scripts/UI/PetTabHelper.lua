-- ============================================================================
-- PetTabHelper.lua - 宠物系列界面共用左侧标签页组件
-- 提供统一的竖排标签：宠物 / 羽化 / 点化 / 进化
-- 当前激活页高亮，其他页可点击跳转
-- ============================================================================

local UI = require("urhox-libs/UI")

---@class PetTabHelper
local PetTabHelper = {}

-- ============================================================================
-- 配色 / 尺寸（与 ShopScene / PetScene 统一仙侠风）
-- ============================================================================
local TAB_ACTIVE_BG       = {215, 195, 155, 255}
local TAB_ACTIVE_BORDER   = {165, 130, 70, 255}
local TAB_INACTIVE_BG     = {178, 155, 115, 255}
local TAB_INACTIVE_BORDER = {148, 125, 85, 255}
local TAB_TEXT_ACTIVE     = {55, 32, 12, 255}
local TAB_TEXT_INACTIVE   = {85, 65, 40, 255}

local TAB_W   = 48
local TAB_H   = 68
local TAB_GAP = 8
local FONT_TAB = 15

-- ============================================================================
-- 标签定义（key 对应 GameState 的状态名）
-- ============================================================================
local TabList = {
    { key = "PET",            chars = {"宠", "物"} },
    { key = "PET_ENHANCE",    chars = {"强", "化"} },
    { key = "PET_TRANSMUTE",  chars = {"羽", "化"} },
    { key = "PET_ENLIGHTEN",  chars = {"点", "化"} },
    { key = "PET_EVOLVE",     chars = {"进", "化"} },
}

-- ============================================================================
--- 创建左侧标签栏
--- @param activeKey string 当前激活的标签 key，例如 "PET" / "PET_TRANSMUTE"
--- @return table UI.Panel
-- ============================================================================
function PetTabHelper.CreateLeftTabs(activeKey)
    local tabChildren = {}

    for _, tab in ipairs(TabList) do
        local isActive = (tab.key == activeKey)

        -- 竖排字符
        local charLabels = {}
        for _, ch in ipairs(tab.chars) do
            table.insert(charLabels, UI.Label {
                text = ch,
                fontSize = FONT_TAB,
                fontColor = isActive and TAB_TEXT_ACTIVE or TAB_TEXT_INACTIVE,
                fontWeight = "bold",
                textAlign = "center",
            })
        end

        table.insert(tabChildren, UI.Panel {
            width = TAB_W,
            height = TAB_H,
            backgroundColor = isActive and TAB_ACTIVE_BG or TAB_INACTIVE_BG,
            borderWidth = 2,
            borderColor = isActive and TAB_ACTIVE_BORDER or TAB_INACTIVE_BORDER,
            borderRadius = 8,
            borderTopRightRadius = 0,
            borderBottomRightRadius = 0,
            justifyContent = "center",
            alignItems = "center",
            gap = 2,
            paddingVertical = 6,
            boxShadow = {
                { x = -2, y = 1, blur = 4, spread = 0, color = {0, 0, 0, 40} },
            },
            onClick = isActive and nil or function()
                GameState.ChangeState(tab.key)
            end,
            children = charLabels,
        })
    end

    return UI.Panel {
        width = TAB_W,
        paddingTop = 12,
        gap = TAB_GAP,
        alignItems = "flex-end",
        children = tabChildren,
    }
end

--- 返回 TAB_W，方便外部计算弹窗宽度
function PetTabHelper.GetTabWidth()
    return TAB_W
end

return PetTabHelper

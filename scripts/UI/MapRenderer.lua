-- ============================================================================
-- MapRenderer.lua — 轻量级只读等距瓦片地图渲染器
-- 从 assets/Maps/{map_id}.json 加载 v4 格式地图数据，
-- 通过 NanoVG 自定义 Widget 渲染等距菱形瓦片到 MainScene 地图面板。
-- ============================================================================

local MapRenderer = {}

-- 等距投影常量
local BASE_TILE_W_HALF = 32
local BASE_TILE_H_HALF = 16
local BASE_PX_PER_TILE = 128   -- 128px 图片 = 1 个等距格子宽度

-- 翻转标志位
local FLIP_H_BIT   = 0x4000
local BASE_ID_MASK  = 0x3FFF

-- NanoVG 图片缓存（全局共享，跨地图复用同一份瓦片图）
local imageCache = {}       -- imagePath → nvgHandle
local imageSizeCache = {}   -- nvgHandle → { w, h }

-- ============================================================================
-- 内部工具函数
-- ============================================================================

-- 位运算辅助函数（Lua 5.1 不支持 & 运算符）
local function bit_and(a, b)
    local r, bit = 0, 1
    while a > 0 and b > 0 do
        if a % 2 == 1 and b % 2 == 1 then r = r + bit end
        a = math.floor(a / 2)
        b = math.floor(b / 2)
        bit = bit * 2
    end
    return r
end

local function getBaseID(tileID)
    return bit_and(tileID or 0, BASE_ID_MASK)
end

local function isFlippedH(tileID)
    return bit_and(tileID or 0, FLIP_H_BIT) ~= 0
end

--- 加载或获取缓存的 NanoVG 图片句柄
local function getOrLoadImage(nvg, imagePath)
    if imageCache[imagePath] then return imageCache[imagePath] end
    local handle = nvgCreateImage(nvg, imagePath, 0)
    imageCache[imagePath] = handle
    return handle
end

--- 地图坐标(1-based) → 屏幕坐标（菱形中心点）
local function mapToScreen(mx, my, tileWH, tileHH, camX, camY)
    local ix = mx - 1
    local iy = my - 1
    local sx = (ix - iy) * tileWH + camX
    local sy = (ix + iy) * tileHH + camY
    return sx, sy
end

--- 绘制等距菱形（纯色填充，用于缺失图片时的后备）
local function drawDiamond(nvg, cx, cy, r, g, b, a, tileWH, tileHH)
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, cx,          cy - tileHH)
    nvgLineTo(nvg, cx + tileWH, cy)
    nvgLineTo(nvg, cx,          cy + tileHH)
    nvgLineTo(nvg, cx - tileWH, cy)
    nvgClosePath(nvg)
    nvgFillColor(nvg, nvgRGBA(r, g, b, a))
    nvgFill(nvg)
end

--- 绘制图片瓦片（底部锚定到菱形底点）
local function drawImageTile(nvg, cx, cy, imagePath, flipH, tileWH, tileHH)
    local handle = getOrLoadImage(nvg, imagePath)
    if handle == 0 then
        drawDiamond(nvg, cx, cy, 100, 100, 100, 200, tileWH, tileHH)
        return
    end

    if not imageSizeCache[handle] then
        local w, h = nvgImageSize(nvg, handle)
        imageSizeCache[handle] = { w = w, h = h }
    end
    local imgInfo = imageSizeCache[handle]

    local oneTileW = tileWH * 2
    local pxScale = oneTileW / BASE_PX_PER_TILE
    local drawW = imgInfo.w * pxScale
    local drawH = imgInfo.h * pxScale

    -- 底部锚定：图片底边对齐菱形底点
    local drawX = cx - oneTileW / 2
    local drawY = (cy + tileHH) - drawH

    if flipH then
        local imgCenterX = drawX + drawW / 2
        nvgSave(nvg)
        nvgTranslate(nvg, imgCenterX, 0)
        nvgScale(nvg, -1, 1)
        nvgTranslate(nvg, -imgCenterX, 0)
    end

    local paint = nvgImagePattern(nvg, drawX, drawY, drawW, drawH, 0, handle, 1.0)
    nvgBeginPath(nvg)
    nvgRect(nvg, drawX, drawY, drawW, drawH)
    nvgFillPaint(nvg, paint)
    nvgFill(nvg)

    if flipH then
        nvgRestore(nvg)
    end
end

-- ============================================================================
-- 地图数据加载
-- ============================================================================

--- 从 assets/Maps/ 加载地图 JSON
---@param mapId string 地图 ID（如 "starter_village"）
---@return table|nil mapInfo 解析后的地图数据
function MapRenderer.LoadMap(mapId)
    local resPath = "Maps/" .. mapId .. ".json"
    local file = cache:GetFile(resPath)
    if not file then
        print("[MapRenderer] 地图文件未找到: " .. resPath)
        return nil
    end
    local jsonStr = file:ReadString()
    file:Close()

    local ok, data = pcall(cjson.decode, jsonStr)
    if not ok or not data then
        print("[MapRenderer] JSON 解析失败: " .. resPath)
        return nil
    end

    -- 构建 tileID → imagePath 查找表
    local tileTypes = {}
    if data.imageRegistry then
        for _, reg in ipairs(data.imageRegistry) do
            tileTypes[reg.id] = {
                name = reg.name,
                imagePath = reg.imagePath,
                tag = reg.tag,
            }
        end
    end

    -- 构建层数据为 2D 稀疏表（高效查找）
    local layers = {}
    if data.layers then
        for li, layerData in ipairs(data.layers) do
            local grid = {}
            if layerData.tiles then
                for _, t in ipairs(layerData.tiles) do
                    local key = t.x .. "," .. t.y
                    grid[key] = t.id
                end
            end
            layers[li] = {
                name = layerData.name,
                visible = layerData.visible ~= false,
                opacity = layerData.opacity or 1.0,
                grid = grid,
            }
        end
    end

    local mapInfo = {
        id = mapId,
        width = data.width or 20,
        height = data.height or 20,
        tileTypes = tileTypes,
        layers = layers,
        layerCount = #layers,
    }

    print(string.format("[MapRenderer] 已加载地图: %s (%dx%d, %d层)",
        mapId, mapInfo.width, mapInfo.height, mapInfo.layerCount))
    return mapInfo
end

-- ============================================================================
-- 自定义渲染 Widget
-- ============================================================================

--- 创建瓦片地图渲染面板
---@param UI table UI 模块引用
---@param mapInfo table 由 LoadMap 返回的地图数据
---@param opts table|nil 可选参数 { bgColor }
---@return table widget 可直接作为 MainScene 的 mapBgPanel_ 使用
function MapRenderer.CreatePanel(UI, mapInfo, opts)
    opts = opts or {}
    local Widget = require("urhox-libs/UI/Core/Widget")
    local MapWidget = Widget:Extend("MapRendererWidget")

    -- 获取地图瓦片
    local function getTile(mx, my, layerIdx)
        local layer = mapInfo.layers[layerIdx]
        if not layer then return 0 end
        return layer.grid[mx .. "," .. my] or 0
    end

    function MapWidget:Render(nvg)
        -- 先渲染背景
        self:RenderFullBackground(nvg)

        local l = self:GetAbsoluteLayout()
        if l.w <= 0 or l.h <= 0 then return end

        nvgSave(nvg)
        nvgIntersectScissor(nvg, l.x, l.y, l.w, l.h)

        local mapW = mapInfo.width
        local mapH = mapInfo.height
        local totalTiles = mapW + mapH

        -- ============================================================
        -- 自动缩放：cover 模式（铺满面板，允许超出裁剪）
        -- 等距地图边界框：宽 = totalTiles * tileWH, 高 = totalTiles * tileHH
        -- 由于 tileHH = tileWH/2，从宽度和高度分别反推 tileWH 取最大值
        -- ============================================================
        local tileWH_fromW = l.w / totalTiles
        local tileWH_fromH = (l.h / totalTiles) * 2   -- tileHH = tileWH/2
        local tileWH = math.max(tileWH_fromW, tileWH_fromH) * 1.05  -- 略微放大确保完全覆盖
        local tileHH = tileWH / 2

        -- 计算相机偏移使地图居中于面板
        local centerIsoX = ((mapW - 1) / 2 - (mapH - 1) / 2) * tileWH
        local centerIsoY = ((mapW - 1) / 2 + (mapH - 1) / 2) * tileHH
        local camX = l.w / 2 - centerIsoX
        local camY = l.h / 2 - centerIsoY

        local ox = l.x
        local oy = l.y

        -- 视口裁剪边界（屏幕坐标），带一些余量避免边缘闪烁
        local margin = tileWH * 2
        local vpLeft   = l.x - margin
        local vpRight  = l.x + l.w + margin
        local vpTop    = l.y - margin
        local vpBottom = l.y + l.h + margin

        -- 可见性检查
        local function isVisible(cx, cy)
            return cx >= vpLeft and cx <= vpRight and cy >= vpTop and cy <= vpBottom
        end

        -- ============================================================
        -- Pass 1: 地面层 (layer 1) — 对角线迭代保证正确遮挡
        -- ============================================================
        if mapInfo.layerCount >= 1 and mapInfo.layers[1].visible then
            local layer1 = mapInfo.layers[1]
            nvgGlobalAlpha(nvg, layer1.opacity)

            for diag = 0, mapW + mapH - 2 do
                for ix = 0, diag do
                    local iy = diag - ix
                    if ix < mapW and iy < mapH then
                        local mx = ix + 1
                        local my = iy + 1
                        local tileID = getTile(mx, my, 1)
                        if tileID > 0 then
                            local sx, sy = mapToScreen(mx, my, tileWH, tileHH, camX, camY)
                            local cx = sx + ox
                            local cy = sy + oy

                            if isVisible(cx, cy) then
                                local baseID = getBaseID(tileID)
                                local tt = mapInfo.tileTypes[baseID]
                                if tt and tt.imagePath then
                                    drawImageTile(nvg, cx, cy, tt.imagePath, isFlippedH(tileID), tileWH, tileHH)
                                else
                                    drawDiamond(nvg, cx, cy, 76, 175, 80, 200, tileWH, tileHH)
                                end
                            end
                        end
                    end
                end
            end
            nvgGlobalAlpha(nvg, 1.0)
        end

        -- ============================================================
        -- Pass 2: 物体层 (layer 2+) — 脚底点排序
        -- ============================================================
        if mapInfo.layerCount >= 2 then
            local sortList = {}
            local sortN = 0

            for li = 2, mapInfo.layerCount do
                local layer = mapInfo.layers[li]
                if layer and layer.visible then
                    local alpha = layer.opacity

                    for my = 1, mapH do
                        for mx = 1, mapW do
                            local tileID = getTile(mx, my, li)
                            if tileID > 0 then
                                local sx, sy = mapToScreen(mx, my, tileWH, tileHH, camX, camY)
                                local cx = sx + ox
                                local cy = sy + oy
                                -- 只收集可见区域内的瓦片
                                if isVisible(cx, cy) then
                                    local footY = cy + tileHH
                                    sortN = sortN + 1
                                    sortList[sortN] = {
                                        cx = cx, cy = cy,
                                        footY = footY,
                                        footX = cx,
                                        li = li,
                                        id = tileID,
                                        alpha = alpha,
                                    }
                                end
                            end
                        end
                    end
                end
            end

            -- 按脚底 Y 排序（深度排序）
            table.sort(sortList, function(a, b)
                if a.footY ~= b.footY then return a.footY < b.footY end
                if a.footX ~= b.footX then return a.footX < b.footX end
                return a.li < b.li
            end)

            -- 按排序顺序绘制
            for i = 1, sortN do
                local item = sortList[i]
                nvgGlobalAlpha(nvg, item.alpha)
                local baseID = getBaseID(item.id)
                local tt = mapInfo.tileTypes[baseID]
                if tt and tt.imagePath then
                    drawImageTile(nvg, item.cx, item.cy, tt.imagePath, isFlippedH(item.id), tileWH, tileHH)
                else
                    drawDiamond(nvg, item.cx, item.cy, 100, 100, 100, 200, tileWH, tileHH)
                end
                nvgGlobalAlpha(nvg, 1.0)
            end
        end

        nvgRestore(nvg)
    end

    -- 构建 Widget
    local bgColor = opts.bgColor or { 20, 28, 20, 255 }
    local panel = MapWidget {
        id = "mapRenderer_" .. mapInfo.id,
        width = "100%",
        flex = 1,
        backgroundColor = bgColor,
    }

    return panel
end

-- ============================================================================
-- 地图 ID → JSON 文件映射
-- 只有 assets/Maps/ 中存在 JSON 文件的地图才使用瓦片渲染
-- ============================================================================

MapRenderer.TILE_MAP_IDS = {
    ["starter_village"] = true,
    ["main_city"]       = true,
    ["qingqiu_forest"]  = true,
    ["longquan_cave"]   = true,
    ["yunmeng_swamp"]    = true,
    ["minghai_coast"]    = true,
    ["lingxu_peak"]     = true,
}

--- 检查指定地图是否有瓦片地图数据
---@param mapId string
---@return boolean
function MapRenderer.HasTileMap(mapId)
    return MapRenderer.TILE_MAP_IDS[mapId] == true
end

-- 已加载地图的缓存
local loadedMaps = {}

--- 获取或加载地图数据（带缓存）
---@param mapId string
---@return table|nil
function MapRenderer.GetOrLoadMap(mapId)
    if loadedMaps[mapId] then return loadedMaps[mapId] end
    local info = MapRenderer.LoadMap(mapId)
    if info then
        loadedMaps[mapId] = info
    end
    return info
end

--- 清除缓存
function MapRenderer.ClearCache()
    loadedMaps = {}
end

return MapRenderer

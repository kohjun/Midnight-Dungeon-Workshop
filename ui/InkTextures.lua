-- ui/InkTextures.lua
-- 먹선 VFX 텍스처 뱅크 (패치 F — 수치 data/ink_vfx.lua, 폴백 생성 ui/InkShapes). ui/ShopIcons 와 같은 PNG 훅:
--   assets/vfx/ink/<id>.png 가 있으면 그 그림(밉맵 · 선형 필터 — 흰 마스크 + 먹선, 사람이 그려 넣는다), 없거나 깨졌거나
--   --missing-assets 면 InkShapes 가 만든 단단한 경계의 ImageData. 한 번 찾은 결과는 reload() 전까지 그대로 쓴다.
--   InkTextures.get(id) · image(id) · source(id)("image" | "generated" | "none") · reload() · set_enabled(on) · status()
--   InkTextures.tone(color)  : 이벤트 색 → 먹선 색 (채도를 누르고 밝기 상한 — 형광 억제)
--   InkTextures.draw(id, x, y, angle, w, h, color, alpha, outline, raw)
--       텍스처 가운데를 (x, y) 에 w x h 로 — 먼저 먹색으로 8방향 outline_px 씩 비켜 찍은 밑그림(먹 외곽, 알파 = outline), 그 위에 색.
--       raw = true 면 색을 tone 하지 않는다 (팔레트 색). 혼합 모드는 호출 측이 "alpha" 로 둔다.

local InkShapes = require("ui.InkShapes")
local INK = require("data.ink_vfx")

local InkTextures = {}

local LG = love.graphics
local D = math.sqrt(0.5)
local RING = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 }, { D, D }, { -D, D }, { D, -D }, { -D, -D } }
local _images = {}          -- id -> Image | false (사람이 그려 넣은 PNG)
local _generated = {}       -- id -> Image | false (폴백 생성 — 데이터만으로 정해지므로 reload 해도 다시 만들 필요 없다)
local _disabled = false

function InkTextures.path(id)
    return INK.dir .. "/" .. id .. ".png"
end

function InkTextures.image(id)
    if INK.textures[id] == nil then
        return nil
    end
    local image = _images[id]
    if image == nil then
        image = false
        local path = InkTextures.path(id)
        if love.filesystem.getInfo(path, "file") ~= nil then
            local ok, loaded = pcall(LG.newImage, path, { mipmaps = true })
            if ok then
                loaded:setFilter("linear", "linear")
                pcall(loaded.setMipmapFilter, loaded, "linear")
                image = loaded
            else
                print("[InkTextures] failed to load " .. path .. ": " .. tostring(loaded))
            end
        end
        _images[id] = image
    end
    return image or nil
end

local function generated(id)
    local image = _generated[id]
    if image == nil then
        image = false
        local spec = INK.textures[id]
        local data = spec and InkShapes.build(id, spec.size)
        if data ~= nil then
            local ok, made = pcall(LG.newImage, data, { mipmaps = true })
            if ok then
                made:setFilter("linear", "linear")
                pcall(made.setMipmapFilter, made, "linear")
                image = made
            end
        end
        _generated[id] = image
    end
    return image or nil
end

function InkTextures.get(id)
    if _disabled or INK.textures[id] == nil then
        return nil
    end
    return InkTextures.image(id) or generated(id)
end

function InkTextures.source(id)
    if _disabled or INK.textures[id] == nil then
        return "none"
    end
    if InkTextures.image(id) ~= nil then
        return "image"
    end
    return generated(id) ~= nil and "generated" or "none"
end

function InkTextures.reload()
    _images = {}
end

function InkTextures.set_enabled(on)
    _disabled = not on
end

function InkTextures.status()
    local list = {}
    for _, id in ipairs(INK.order) do
        local image = InkTextures.get(id)
        list[#list + 1] = { id = id, source = InkTextures.source(id), path = InkTextures.path(id),
            width = image and image:getWidth() or 0, height = image and image:getHeight() or 0 }
    end
    return list
end

function InkTextures.tone(color)
    local t = INK.tone
    local r, g, b = color[1] or 1, color[2] or 1, color[3] or 1
    local l = r * 0.299 + g * 0.587 + b * 0.114
    r, g, b = l + (r - l) * t.saturation, l + (g - l) * t.saturation, l + (b - l) * t.saturation
    local m = math.max(r, g, b)
    if m > t.value then
        local k = t.value / m
        r, g, b = r * k, g * k, b * k
    end
    return r, g, b
end

-- 텍스처를 못 만든 환경: 같은 자리에 각진 다각형 (원 · 글로우 없음)
local function fallback(x, y, angle, w, h, r, g, b, alpha, outline)
    LG.push()
    LG.translate(x, y)
    LG.rotate(angle or 0)
    local hw, hh = w / 2, h / 2
    local points = { hw, 0, hw * 0.1, -hh * 0.9, -hw * 0.8, -hh * 0.5, -hw, hh * 0.3, -hw * 0.1, hh }
    if outline > 0 then
        local ink = INK.palette.ink
        LG.setColor(ink[1], ink[2], ink[3], alpha * outline)
        LG.setLineWidth(INK.outline_px * 2)
        LG.polygon("line", points)
    end
    LG.setColor(r, g, b, alpha)
    LG.polygon("fill", points)
    LG.pop()
end

function InkTextures.draw(id, x, y, angle, w, h, color, alpha, outline, raw)
    alpha = alpha or 1
    outline = outline or INK.outline
    local r, g, b
    if raw then
        r, g, b = color[1], color[2], color[3]
    else
        r, g, b = InkTextures.tone(color)
    end
    local image = InkTextures.get(id)
    if image == nil then
        fallback(x, y, angle, w, h, r, g, b, alpha, outline)
        return false
    end
    local iw, ih = image:getDimensions()
    if outline > 0 then
        -- 먹 외곽: 같은 그림을 먹색으로 8방향 outline_px 씩 비켜 찍는다 (오목한 붓터치 · 초승달 안쪽까지 고르게 — 크기와 무관한 화면 두께).
        -- 작은 파편은 외곽을 줄이고(먹 덩어리로 뭉개지지 않게), 겹쳐 찍히는 몫만큼 한 번의 알파를 낮춰 흐려질 때 외곽만 남지 않게
        local px = math.min(INK.outline_px, math.min(math.abs(w), math.abs(h)) * 0.22)
        local ink = INK.palette.ink
        LG.setColor(ink[1], ink[2], ink[3], 1 - (1 - math.min(1, alpha * outline)) ^ (1 / 3))
        for _, o in ipairs(RING) do
            LG.draw(image, x + o[1] * px, y + o[2] * px, angle or 0, w / iw, h / ih, iw / 2, ih / 2)
        end
    end
    LG.setColor(r, g, b, alpha)
    LG.draw(image, x, y, angle or 0, w / iw, h / ih, iw / 2, ih / 2)
    return true
end

return InkTextures

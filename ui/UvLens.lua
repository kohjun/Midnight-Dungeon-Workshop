-- ui/UvLens.lua
-- UV 돋보기 그림 (패치 F — 설정 data/art.lua 의 uv_lens, 색 data/ink_vfx.lua 의 palette). ui/BenchTools 가 부른다. 규칙 계산 없음.
--   PNG 훅 (ui/ShopIcons 와 같은 방식 — image() · source() · reload()): assets/ui/tools/uv_lens.png 가 있으면 코드 테두리 대신 그 그림을
--   그린다 — 그림 안 렌즈 유리 가운데(glass_cx · glass_cy)가 실제 UV 스캔 판정 중심(포인터)에, 유리 반지름(glass_radius_ratio × 그림
--   너비)이 스캔 반경에 맞게 (placement). 없거나 깨졌거나 --missing-assets 면 먹선 외곽(#120E0B) + 낡은 황동 이중 테두리 + 짧은 눈금 +
--   투박한 손잡이의 코드 돋보기.
--   안쪽(draw_inside): 형광 보라 글로우 없이 어두운 남보라 틴트 + 미세한 먹선 빗금 · 천천히 내려가는 빗금 띠 — 숨은 결함만 또렷하게.

local Draw = require("ui.Draw")
local ItemRenderer = require("ui.ItemRenderer")
local ART = require("data.art")
local INK = require("data.ink_vfx")

local UvLens = {}

local LG = love.graphics
local P = INK.palette
local TINT = { 0.09, 0.06, 0.16 }                  -- 어두운 남보라 (스캔 영역 바탕)
local HATCH = { 0.52, 0.44, 0.70 }                 -- 빗금 · 눈금 (흐린 남보라)
local BRASS_DARK = { 0.40, 0.30, 0.15 }
local LEATHER = { 0.34, 0.21, 0.12 }
local _image = nil

function UvLens.path()
    return ART.uv_lens.path
end

function UvLens.image()
    if _image == nil then
        _image = false
        local path = UvLens.path()
        if love.filesystem.getInfo(path, "file") ~= nil then
            local ok, loaded = pcall(LG.newImage, path, { mipmaps = true })
            if ok then
                loaded:setFilter("linear", "linear")
                pcall(loaded.setMipmapFilter, loaded, "linear")
                _image = loaded
            else
                print("[UvLens] failed to load " .. path .. ": " .. tostring(loaded))
            end
        end
    end
    return _image or nil
end

function UvLens.source()
    return UvLens.image() ~= nil and "image" or "vector"
end

function UvLens.reload()
    _image = nil
end

-- 그림을 놓을 자리: 왼쪽 위 x, y · 배율 · 그 배율에서 유리 가운데가 오는 화면 좌표 (= px, py)
function UvLens.placement(px, py, radius, image)
    image = image or UvLens.image()
    if image == nil then
        return nil
    end
    local spec = ART.uv_lens
    local iw, ih = image:getDimensions()
    local scale = radius / (spec.glass_radius_ratio * iw)
    local x, y = px - spec.glass_cx * iw * scale, py - spec.glass_cy * ih * scale
    return x, y, scale, x + spec.glass_cx * iw * scale, y + spec.glass_cy * ih * scale
end

local function code_frame(px, py, radius, alpha)
    local a = ART.uv_lens.handle_angle
    local ca, sa = math.cos(a), math.sin(a)
    local r0, r1, half = radius + 5, radius + 5 + radius * 0.95, math.max(5, radius * 0.16)
    local handle = { px + ca * r0 - sa * half, py + sa * r0 + ca * half, px + ca * r1 - sa * half * 1.15, py + sa * r1 + ca * half * 1.15,
        px + ca * r1 + sa * half * 1.15, py + sa * r1 - ca * half * 1.15, px + ca * r0 + sa * half, py + sa * r0 - ca * half }
    LG.setLineJoin("miter")
    Draw.set_color(P.ink, alpha)                                  -- 투박한 손잡이: 먹선 외곽 + 가죽 + 황동 고리
    LG.setLineWidth(4)
    LG.polygon("line", handle)
    Draw.set_color(LEATHER, alpha)
    LG.polygon("fill", handle)
    Draw.set_color(P.brass, alpha)
    LG.setLineWidth(4)
    LG.line(px + ca * (r0 + 4) - sa * half, py + sa * (r0 + 4) + ca * half, px + ca * (r0 + 4) + sa * half, py + sa * (r0 + 4) - ca * half)
    Draw.set_color(P.ink, alpha)                                  -- 굵은 먹 외곽 → 낡은 황동 이중 테두리
    LG.setLineWidth(8)
    LG.circle("line", px, py, radius + 3, 56)
    Draw.set_color(P.brass, alpha)
    LG.setLineWidth(3)
    LG.circle("line", px, py, radius + 3, 56)
    Draw.set_color(BRASS_DARK, alpha)
    LG.setLineWidth(1.5)
    LG.circle("line", px, py, radius - 1.5, 56)
    Draw.set_color(P.ink, alpha)                                  -- 짧은 눈금
    LG.setLineWidth(1.5)
    for i = 1, ART.uv_lens.ticks do
        local t = i / ART.uv_lens.ticks * math.pi * 2
        local inner = i % 3 == 0 and radius - 8 or radius - 5
        LG.line(px + math.cos(t) * (radius - 1), py + math.sin(t) * (radius - 1), px + math.cos(t) * inner, py + math.sin(t) * inner)
    end
    LG.setLineWidth(1)
end

-- 테두리: 그려 넣은 PNG 가 있으면 그 그림(유리 가운데 = 포인터), 없으면 코드 돋보기
function UvLens.draw_frame(px, py, radius, alpha)
    local image = UvLens.image()
    if image ~= nil then
        local x, y, scale = UvLens.placement(px, py, radius, image)
        LG.setColor(1, 1, 1, alpha)
        LG.draw(image, x, y, 0, scale, scale)
        return "image"
    end
    code_frame(px, py, radius, alpha)
    return "vector"
end

-- 켜진 렌즈 안쪽: 원형 스텐실 안에서만 남보라 틴트 · 진짜 등급과 결함(투시) · 먹선 빗금
function UvLens.draw_inside(item, px, py, radius, area, center, time)
    LG.stencil(function()
        LG.circle("fill", px, py, radius, 56)
    end, "replace", 1)
    LG.setStencilTest("greater", 0)
    Draw.set_color(TINT, 0.94)
    LG.rectangle("fill", area.x, area.y, area.w, area.h)
    if item ~= nil then
        ItemRenderer.draw_xray(item, center.x, center.y, center.size, time)
    end
    LG.setBlendMode("alpha")
    Draw.set_color(HATCH, 0.12)                                   -- 미세한 먹선 빗금
    LG.setLineWidth(1)
    for k = -radius * 2, radius * 2, 7 do
        LG.line(px + k - radius, py - radius, px + k + radius, py + radius)
    end
    local band = py - radius + ((time * 0.55) % 1) * radius * 2   -- 천천히 내려가는 빗금 띠 (스캔 중)
    Draw.set_color(HATCH, 0.22)
    for k = -radius, radius, 4 do
        LG.line(px + k, band - 5, px + k + 6, band + 5)
    end
    LG.setStencilTest()
end

return UvLens

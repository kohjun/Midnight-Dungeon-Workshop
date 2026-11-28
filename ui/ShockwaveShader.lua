-- ui/ShockwaveShader.lua
-- 방사형 충격파 · 먹물 파동 셰이더 래퍼 (shaders/impact_ring.glsl).
-- ui/Effects 의 확산 링과 ui/CursorFx 의 클릭 파동이 공유한다.
-- 셰이더 컴파일에 실패하거나 비활성이면 false 를 돌려주어 호출 측이 기존 circle("line") 폴백을 그린다.

local UI = require("data.ui")

local ShockwaveShader = {}

local LG = love.graphics
local SHADER_PATH = "shaders/impact_ring.glsl"

local _shader = nil
local _failed = false
local _enabled = true
local _pixel = nil

local function pixel()
    if _pixel == nil and love.image ~= nil and love.image.newImageData ~= nil then
        local ok, data = pcall(love.image.newImageData, 1, 1)
        if ok then
            data:setPixel(0, 0, 1, 1, 1, 1)
            local ok_img, img = pcall(LG.newImage, data)
            _pixel = ok_img and img or false
        else
            _pixel = false
        end
    end
    return _pixel or nil
end

local function shader()
    if not _enabled then
        return nil
    end
    if _shader == nil and not _failed then
        local ok, result = pcall(LG.newShader, SHADER_PATH)
        if ok then
            _shader = result
        else
            _failed = true
            print("[ShockwaveShader] shader unavailable - circle fallback: " .. tostring(result))
        end
    end
    return _shader
end

function ShockwaveShader.available()
    return shader() ~= nil and pixel() ~= nil
end

function ShockwaveShader.set_enabled(on)
    _enabled = on and true or false
end

-- 어두운 색(먹물 파동 등)인지 판별: 밝기가 낮으면 alpha 먹물 링, 밝으면 add 발광 충격파
local function is_ink_color(color)
    local lum = (color[1] or 1) * 0.299 + (color[2] or 1) * 0.587 + (color[3] or 1) * 0.114
    return lum < 0.14
end

-- (x, y) 중심 · 반지름 radius · progress(0~1) · width(px). opts: { seed, ink, intensity }
function ShockwaveShader.draw(x, y, radius, color, alpha, progress, width, opts)
    local effect, quad = shader(), pixel()
    if effect == nil or quad == nil or radius <= 1 then
        return false
    end
    opts = opts or {}
    local ink = opts.ink
    if ink == nil then
        ink = is_ink_color(color)
    end
    local pad = math.max(10, (width or 4) * 2.4)
    local outer = radius + pad
    local thickness = math.max(0.035, math.min(0.28, (width or 4) / outer * 1.35))
    local intensity = (opts.intensity or 1) * (UI.fx and UI.fx.shader_intensity or 1)
    effect:send("progress", math.max(0, math.min(1, progress or 0)))
    effect:send("thickness", thickness)
    effect:send("seed", opts.seed or 0)
    effect:send("ink_mode", ink and 1 or 0)
    effect:send("intensity", intensity)
    local prev_blend = LG.getBlendMode()
    LG.setShader(effect)
    LG.setBlendMode(ink and "alpha" or "add")
    LG.setColor(color[1], color[2], color[3], (color[4] or 1) * (alpha or 1))
    LG.draw(quad, x - outer, y - outer, 0, outer * 2, outer * 2)
    LG.setShader()
    LG.setBlendMode(prev_blend)
    return true
end

return ShockwaveShader

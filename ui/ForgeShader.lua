-- ui/ForgeShader.lua
-- 용광로 오버클럭 가열 아지랑이 · 파괴 균열 셰이더 래퍼 (shaders/forge_heat.glsl).
-- ui/ForgeDrama 가 사용하며, 셰이더를 못 쓰면 false 를 돌려 기존 도형/직선 연출로 폴백한다.

local UI = require("data.ui")

local ForgeShader = {}

local LG = love.graphics
local SHADER_PATH = "shaders/forge_heat.glsl"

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
            print("[ForgeShader] shader unavailable - shape fallback: " .. tostring(result))
        end
    end
    return _shader
end

function ForgeShader.available()
    return shader() ~= nil and pixel() ~= nil
end

function ForgeShader.set_enabled(on)
    _enabled = on and true or false
end

function ForgeShader.draw_heat(x, y, w, h, progress, time)
    local effect, quad = shader(), pixel()
    if effect == nil or quad == nil then
        return false
    end
    effect:send("mode", 0)
    effect:send("progress", math.max(0, math.min(1, progress or 0)))
    effect:send("time", time or 0)
    effect:send("intensity", UI.fx and UI.fx.shader_intensity or 1)
    local prev = LG.getBlendMode()
    LG.setShader(effect)
    LG.setBlendMode("add")
    LG.setColor(1, 1, 1, 0.92)
    LG.draw(quad, x, y, 0, w, h)
    LG.setShader()
    LG.setBlendMode(prev)
    return true
end

function ForgeShader.draw_shatter(cx, cy, radius, progress, time)
    local effect, quad = shader(), pixel()
    if effect == nil or quad == nil then
        return false
    end
    local fade = math.max(0, 1 - progress)
    if fade <= 0.01 then
        return true
    end
    -- 그을린 먹빛 중심 원(알파)을 깔고 그 위에 용암 균열 셰이더(가산)를 올린다
    local prev = LG.getBlendMode()
    LG.setBlendMode("alpha")
    LG.setColor(0.05, 0.02, 0.02, 0.55 * fade)
    LG.circle("fill", cx, cy, radius * 0.58, 28)
    effect:send("mode", 1)
    effect:send("progress", math.max(0, math.min(1, progress or 0)))
    effect:send("time", time or 0)
    effect:send("intensity", UI.fx and UI.fx.shader_intensity or 1)
    LG.setShader(effect)
    LG.setBlendMode("add")
    LG.setColor(1, 1, 1, 1)
    LG.draw(quad, cx - radius, cy - radius, 0, radius * 2, radius * 2)
    LG.setShader()
    LG.setBlendMode(prev)
    return true
end

return ForgeShader

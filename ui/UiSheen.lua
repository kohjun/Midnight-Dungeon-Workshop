-- ui/UiSheen.lua
-- UI 금속 광택 · 대각선 스윕 셰이더 래퍼 (shaders/ui_sheen.glsl).
-- 핵심 진행 버튼(ButtonDecor.emphasis) · 호버/클릭 스윕(Button) · 돌파 각성 카드(ForgeAwakenModal) ·
-- 토스트 배너(ToastStack)에 가산 블렌딩으로 부드러운 금속 빛줄기와 테두리 광택을 얹는다.
-- 셰이더를 못 쓰면 조용히 false 를 돌려주어 기존 렌더링을 유지한다.

local UI = require("data.ui")

local UiSheen = {}

local LG = love.graphics
local SHADER_PATH = "shaders/ui_sheen.glsl"
local GOLD = { 1.0, 0.86, 0.42 }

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
            print("[UiSheen] shader unavailable - sheen disabled: " .. tostring(result))
        end
    end
    return _shader
end

function UiSheen.available()
    return shader() ~= nil and pixel() ~= nil
end

function UiSheen.set_enabled(on)
    _enabled = on and true or false
end

-- opts: { corner, sweep, band, rim, tint, alpha, time }
function UiSheen.draw(x, y, w, h, opts)
    local effect, quad = shader(), pixel()
    if effect == nil or quad == nil or w <= 2 or h <= 2 then
        return false
    end
    opts = opts or {}
    local strength = UI.fx and UI.fx.ui_sheen or 1
    if strength <= 0.001 then
        return false
    end
    local tint = opts.tint or GOLD
    local t = opts.time or (love.timer and love.timer.getTime() or 0)
    local sweep = opts.sweep
    if sweep == nil then
        -- 3.4초마다 한 번 부드럽게 지나간다
        local cycle = (t * 0.29) % 1
        sweep = -0.35 + math.min(1, cycle * 2.1) * 1.8
    end
    effect:send("rect_size", { w, h })
    effect:send("corner", opts.corner or 8)
    effect:send("sweep", sweep)
    effect:send("band_alpha", (opts.band or 0.26) * strength)
    effect:send("rim_alpha", (opts.rim or 0.22) * strength)
    effect:send("time", t)
    effect:send("tint", { tint[1], tint[2], tint[3] })
    local prev_blend = LG.getBlendMode()
    LG.setShader(effect)
    LG.setBlendMode("add")
    LG.setColor(1, 1, 1, opts.alpha or 1)
    LG.draw(quad, x, y, 0, w, h)
    LG.setShader()
    LG.setBlendMode(prev_blend)
    return true
end

return UiSheen

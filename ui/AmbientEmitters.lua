-- ui/AmbientEmitters.lua
-- LÖVE GPU 배칭 love.graphics.newParticleSystem 기반 상시 환경 이미터 (ui/AmbientEffects 가 소유).
--   낮 공방 : 부드럽게 반짝이며 떠오르는 황금 먼지 · 용광로 바닥 은은한 화로 불티
--   밤 포탈 : 던전 포탈 둘레에서 소용돌이치며 솟는 보라·황금 마력 불티
-- ParticleSystem 은 LÖVE 내부 GPU 이미터라 core/RNG 게임 난수 스트림을 건드리지 않는다.
-- 생성에 실패하거나 비활성화면 조용히 건너뛰어 기존 코드 연출이 폴백한다.

local Class = require("lib.classic")
local Viewport = require("core.Viewport")
local ParticleBrushes = require("ui.ParticleBrushes")
local ANIM = require("data.animations")
local LAYOUT = require("data.layout")
local UI = require("data.ui")

local AmbientEmitters = Class:extend()

local LG = love.graphics
local AMBIENT = ANIM.ambient

local function make_ps(brush_name, buffer)
    if LG.newParticleSystem == nil then
        return nil
    end
    local img = ParticleBrushes.get(brush_name)
    if img == nil then
        return nil
    end
    local ok, ps = pcall(LG.newParticleSystem, img, buffer)
    return ok and ps or nil
end

local function setup_motes(sw, sh)
    local ps = make_ps("glow", 96)
    if ps == nil then
        return nil
    end
    local spec = AMBIENT.motes
    local c = spec.color
    ps:setPosition(sw * 0.5, sh * 0.55)
    ps:setEmissionArea("uniform", sw * 0.48, sh * 0.42)
    ps:setParticleLifetime(4.0, 8.5)
    ps:setEmissionRate(10)
    ps:setDirection(-math.pi / 2)
    ps:setSpread(0.75)
    ps:setSpeed(6, 16)
    ps:setLinearAcceleration(-3, -2, 3, 1)
    ps:setSizes(0.08, 0.16, 0.11, 0.04)
    ps:setSizeVariation(0.55)
    ps:setColors(
        c[1], c[2], c[3], 0.0,
        c[1], c[2], c[3], spec.alpha * 1.15,
        1.0, 0.94, 0.72, spec.alpha * 0.9,
        c[1], c[2], c[3], 0.0
    )
    ps:start()
    -- 첫 프레임부터 공방에 먼지가 퍼져 있도록 사전 진행
    for _ = 1, 24 do
        ps:update(0.25)
    end
    return ps
end

local function setup_furnace()
    local ps = make_ps("spark", 48)
    if ps == nil then
        return nil
    end
    local slot = LAYOUT.day.furnace_slot
    ps:setPosition(slot.x + slot.w * 0.5, slot.y + slot.h * 0.84)
    ps:setEmissionArea("uniform", slot.w * 0.34, 8)
    ps:setParticleLifetime(0.65, 1.5)
    ps:setEmissionRate(8)
    ps:setDirection(-math.pi / 2)
    ps:setSpread(0.55)
    ps:setSpeed(18, 52)
    ps:setLinearAcceleration(-14, -26, 14, -8)
    ps:setRelativeRotation(true)
    ps:setSizes(0.11, 0.15, 0.06)
    ps:setSizeVariation(0.45)
    ps:setColors(
        1.0, 0.92, 0.65, 0.0,
        1.0, 0.64, 0.22, 0.85,
        0.95, 0.30, 0.10, 0.45,
        0.65, 0.15, 0.06, 0.0
    )
    ps:start()
    for _ = 1, 10 do
        ps:update(0.12)
    end
    return ps
end

local function setup_portal()
    local ps = make_ps("glow", 96)
    if ps == nil then
        return nil
    end
    local portal, field = LAYOUT.night.portal, LAYOUT.night.field
    local cy = field.y + field.h / 2 - portal.size * 0.18
    ps:setPosition(portal.x, cy)
    ps:setEmissionArea("ellipse", portal.size * 0.20, portal.size * 0.32)
    ps:setParticleLifetime(0.85, 1.75)
    ps:setEmissionRate(AMBIENT.portal.embers_per_second)
    ps:setDirection(-math.pi / 2)
    ps:setSpread(1.4)
    ps:setSpeed(14, 54)
    ps:setTangentialAcceleration(-24, 24)
    ps:setLinearAcceleration(-10, -45, 10, -15)
    ps:setSizes(0.09, 0.20, 0.14, 0.04)
    ps:setSizeVariation(0.5)
    ps:setColors(
        1.0, 0.72, 1.0, 0.0,
        0.82, 0.38, 1.0, 0.85,
        1.0, 0.55, 0.25, 0.55,
        0.55, 0.20, 0.85, 0.0
    )
    ps:start()
    return ps
end

function AmbientEmitters:new()
    local sw, sh = Viewport.width(), Viewport.height()
    self._motes = setup_motes(sw, sh)
    self._furnace = setup_furnace()
    self._portal = setup_portal()
end

function AmbientEmitters:available()
    return self._motes ~= nil and self._portal ~= nil
end

function AmbientEmitters:update(dt, phase)
    local density = UI.fx and UI.fx.particle_density or 1
    if phase == "night" then
        if self._portal ~= nil then
            self._portal:setEmissionRate(AMBIENT.portal.embers_per_second * density)
            self._portal:update(dt)
        end
    else
        if self._motes ~= nil then
            self._motes:setEmissionRate(10 * density)
            self._motes:update(dt)
        end
        if self._furnace ~= nil then
            self._furnace:setEmissionRate(8 * density)
            self._furnace:update(dt)
        end
    end
end

function AmbientEmitters:draw_motes()
    if self._motes == nil then
        return false
    end
    LG.setBlendMode("add")
    LG.setColor(1, 1, 1, 1)
    LG.draw(self._motes)
    if self._furnace ~= nil then
        LG.draw(self._furnace)
    end
    LG.setBlendMode("alpha")
    return true
end

function AmbientEmitters:draw_portal()
    if self._portal == nil then
        return false
    end
    LG.setBlendMode("add")
    LG.setColor(1, 1, 1, 1)
    LG.draw(self._portal)
    LG.setBlendMode("alpha")
    return true
end

function AmbientEmitters:counts()
    return (self._motes and self._motes:getCount() or 0)
        + (self._furnace and self._furnace:getCount() or 0)
        + (self._portal and self._portal:getCount() or 0)
end

return AmbientEmitters

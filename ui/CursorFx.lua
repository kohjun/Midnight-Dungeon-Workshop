-- ui/CursorFx.lua
-- 클릭 파티클 · 충격파 파동 · 고속 이동 잔광 (ui/CursorManager 가 소유·호출).
--   클릭 시: 순간 코어 섬광(glow) + 먹물/상태색 이중 충격파(ui/ShockwaveShader) + 물리 기반 클릭 파티클
--           (망치 = 금빛 불티·결정·먹물, 호버 = 황동 별빛, 감정 = UV 보라 결정, 집기 = 먼지/불티, 거미줄 = 은빛 참격 스파크)
--   고속 이동 시: 드래그(grabbing) · UV 감정(appraise) · 거미줄(web_cut) 상태에서 은은한 잔광 입자.
-- 난수는 core/RNG("fx") 스트림만 사용한다.

local RNG = require("core.RNG")
local ParticleBrushes = require("ui.ParticleBrushes")
local ShockwaveShader = require("ui.ShockwaveShader")
local CURSORS = require("data.cursors")
local UI = require("data.ui")

local CursorFx = {}

local LG = love.graphics
local TWO_PI = math.pi * 2
local GOLDEN_TURN = 2.39996
local MAX_PARTICLES = 96
local TRAIL_SPEED = 420
local TRAIL_STATES = { grabbing = true, appraise = true, web_cut = true }

local _rng = RNG.stream("fx")
local _ripples = {}
local _particles = {}
local _turn = 0
local _trail_acc = 0

local function push_particle(p)
    while #_particles >= MAX_PARTICLES do
        table.remove(_particles, 1)
    end
    _particles[#_particles + 1] = p
end

local function spawn_click_particles(x, y, name, ripple, is_hammer)
    local density = UI.fx and UI.fx.particle_density or 1
    local count = math.max(2, math.floor((ripple.sparks + (is_hammer and 3 or 2)) * density + 0.5))
    local color = ripple.color
    local bright = { 1.0, 0.97, 0.86 }
    local base_speed = is_hammer and 135 or (name == "hover" and 165 or 145)

    for i = 1, count do
        local angle = _turn + (i / count) * TWO_PI + _rng:float(-0.24, 0.24)
        local speed = _rng:float(base_speed * 0.55, base_speed * 1.25)
        local shape = "spark"
        local gravity = is_hammer and 260 or 110
        local blend = "add"
        local p_color = (i % 3 == 0) and bright or color
        if name == "hover" and i % 2 == 0 then
            shape, gravity = "shard", 50
        elseif name == "appraise" then
            shape = (i % 2 == 0) and "shard" or "glow"
            gravity = -95
        elseif name == "grab" or name == "grabbing" then
            shape = (i % 3 == 0) and "smoke" or "spark"
            blend = shape == "smoke" and "alpha" or "add"
            gravity = shape == "smoke" and -40 or 140
        elseif name == "web_cut" then
            angle = -0.65 + (i % 2 == 0 and 0 or math.pi) + _rng:float(-0.28, 0.28)
            speed = speed * 1.35
            shape, gravity = "spark", 70
        elseif is_hammer and i == count then
            shape, blend, p_color, gravity = "ink", "alpha", ripple.ink, 310
        end
        local life = _rng:float(0.18, math.min(0.40, CURSORS.ripple.life * 0.92))
        push_particle({
            x = x + math.cos(angle) * 2.5, y = y + math.sin(angle) * 2.5,
            vx = math.cos(angle) * speed, vy = math.sin(angle) * speed - (is_hammer and 38 or 12),
            life = life, max_life = life,
            size = _rng:float(shape == "smoke" and 4.5 or 2.4, shape == "smoke" and 7.5 or 4.8),
            color = p_color, shape = shape, blend = blend,
            gravity = gravity, drag = shape == "smoke" and 4.5 or 6.2,
            rot = angle, vrot = _rng:float(-7, 7),
        })
    end
end

function CursorFx.spawn_click(x, y, name, ripple, is_hammer)
    _turn = _turn + GOLDEN_TURN
    _ripples[#_ripples + 1] = {
        x = x, y = y, t = 0, spec = ripple, turn = _turn, seed = _turn, hammer = is_hammer and true or false,
    }
    while #_ripples > CURSORS.ripple.max do
        table.remove(_ripples, 1)
    end
    spawn_click_particles(x, y, name, ripple, is_hammer)
end

-- 고속 이동 잔광: 드래그 · UV 감정 · 거미줄 절단 상태에서 포인터가 빠르게 움직일 때만 은은하게 뿌린다
function CursorFx.emit_trail(x, y, speed, name, dt)
    if not TRAIL_STATES[name] or speed < TRAIL_SPEED then
        _trail_acc = 0
        return
    end
    local density = UI.fx and UI.fx.particle_density or 1
    _trail_acc = _trail_acc + dt * math.min(28, (speed - TRAIL_SPEED) * 0.032) * density
    while _trail_acc >= 1 do
        _trail_acc = _trail_acc - 1
        local spec = CURSORS.states[name] or CURSORS.states.default
        local color = spec.ripple and spec.ripple.color or { 1, 0.84, 0.36 }
        local angle = _rng:float(0, TWO_PI)
        local life = _rng:float(0.16, 0.28)
        push_particle({
            x = x + _rng:float(-3, 3), y = y + _rng:float(-3, 3),
            vx = math.cos(angle) * 18, vy = math.sin(angle) * 18 - 14,
            life = life, max_life = life,
            size = _rng:float(2.0, 3.6),
            color = color, shape = name == "appraise" and "shard" or "glow", blend = "add",
            gravity = -20, drag = 4.0, rot = angle, vrot = _rng:float(-5, 5),
        })
    end
end

function CursorFx.update(dt)
    local life = CURSORS.ripple.life
    for i = #_ripples, 1, -1 do
        local ripple = _ripples[i]
        ripple.t = ripple.t + dt
        if ripple.t >= life then
            table.remove(_ripples, i)
        end
    end
    for i = #_particles, 1, -1 do
        local p = _particles[i]
        p.life = p.life - dt
        if p.life <= 0 then
            table.remove(_particles, i)
        else
            local damp = math.max(0, 1 - p.drag * dt)
            p.vx = p.vx * damp
            p.vy = p.vy * damp + p.gravity * dt
            p.x = p.x + p.vx * dt
            p.y = p.y + p.vy * dt
            p.rot = p.rot + p.vrot * dt
        end
    end
end

local function draw_ripple(ripple)
    local cfg, spec = CURSORS.ripple, ripple.spec
    local p = ripple.t / cfg.life
    local eased = 1 - (1 - p) ^ 3
    local radius = spec.radius * (0.28 + 0.82 * eased)
    local alpha = 1 - p
    local half = ParticleBrushes.size() / 2

    -- 1) 클릭 순간 백열 코어 섬광 (첫 25% 수명)
    if p < 0.28 then
        local glow = ParticleBrushes.get("glow")
        local f = 1 - p / 0.28
        if glow ~= nil then
            LG.setBlendMode("add")
            LG.setColor(spec.color[1], spec.color[2], spec.color[3], 0.85 * f)
            local s = (spec.radius * (0.45 + 0.5 * (1 - f))) / half
            LG.draw(glow, ripple.x, ripple.y, 0, s, s, half, half)
            LG.setColor(1, 0.98, 0.92, 0.75 * f * f)
            LG.draw(glow, ripple.x, ripple.y, 0, s * 0.45, s * 0.45, half, half)
            LG.setBlendMode("alpha")
        end
    end

    -- 2) 먹물 내측 고리 + 발광 외측 충격파 (셰이더 우선, 폴백 시 기존 circle)
    local ink_ok = ShockwaveShader.draw(ripple.x, ripple.y, radius * 0.82, spec.ink, 0.62 * alpha, p, cfg.width + 1.5,
        { seed = ripple.seed, ink = true })
    local ring_ok = ShockwaveShader.draw(ripple.x, ripple.y, radius, spec.color, alpha, p, cfg.width * (1 - 0.55 * p) + 0.6,
        { seed = ripple.seed + 3.1, ink = false, intensity = ripple.hammer and 1.15 or 1.0 })
    if not (ink_ok and ring_ok) then
        LG.setColor(spec.ink[1], spec.ink[2], spec.ink[3], 0.6 * alpha)
        LG.setLineWidth(cfg.width + 2)
        LG.circle("line", ripple.x, ripple.y, radius * 0.8, 32)
        LG.setColor(spec.color[1], spec.color[2], spec.color[3], alpha)
        LG.setLineWidth(cfg.width * (1 - 0.6 * p))
        LG.circle("line", ripple.x, ripple.y, radius, 32)
    end
end

local function draw_particle(p)
    local t = p.life / p.max_life
    local brush = ParticleBrushes.get(p.shape)
    local half = ParticleBrushes.size() / 2
    if brush ~= nil then
        LG.setBlendMode(p.blend == "add" and "add" or "alpha")
        local alpha = p.shape == "smoke" and (t * 0.55) or math.min(1, t * 1.15)
        LG.setColor(p.color[1], p.color[2], p.color[3], alpha)
        if p.shape == "spark" then
            local speed = math.sqrt(p.vx * p.vx + p.vy * p.vy)
            local angle = speed > 1 and math.atan2(p.vy, p.vx) or p.rot
            local len = math.max(p.size * 2.2, math.min(18, speed * 0.05 + p.size * 1.6))
            LG.draw(brush, p.x, p.y, angle, len / half, (p.size * (0.45 + 0.55 * t)) / half, half, half)
        else
            local grow = p.shape == "smoke" and (0.9 + (1 - t) * 1.1) or (0.35 + 0.75 * t)
            local s = (p.size * grow * 1.5) / half
            LG.draw(brush, p.x, p.y, p.rot, s, s, half, half)
        end
        LG.setBlendMode("alpha")
        return
    end
    LG.setColor(p.color[1], p.color[2], p.color[3], t)
    LG.circle("fill", p.x, p.y, p.size * t, 8)
end

function CursorFx.draw()
    for _, ripple in ipairs(_ripples) do
        draw_ripple(ripple)
    end
    for _, p in ipairs(_particles) do
        draw_particle(p)
    end
end

function CursorFx.ripple_count() return #_ripples end
function CursorFx.particle_count() return #_particles end

function CursorFx.clear()
    _ripples, _particles, _trail_acc = {}, {}, 0
end

return CursorFx

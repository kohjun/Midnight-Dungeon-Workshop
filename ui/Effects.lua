-- ui/Effects.lua
-- 손맛 연출 엔진: 화면 흔들림(trauma), 파티클, 확산 링, 떠오르는 텍스트, 화면/영역 플래시, 빛기둥.
-- 게임 규칙과 무관하다. 무엇을 언제 보여줄지는 ui/Feedback.lua 가 결정한다.
-- 패치 F: 파티클은 먹선 텍스처로 그리고(ui/EffectsParticles), 먹선 파편 · 스탬프 조합은 fx.ink(ui/InkFx) · fx:ink_fx(name, …).
-- 화면 흔들림은 환경 설정의 강도(100% / 50% / 끄기)를 곱해 적용한다.

local Class = require("lib.classic")
local RNG = require("core.RNG")
local Viewport = require("core.Viewport")
local Settings = require("systems.Settings")
local VfxPlayer = require("systems.VfxPlayer")
local Draw = require("ui.Draw")
local VfxSprites = require("ui.VfxSprites")
local ShockwaveShader = require("ui.ShockwaveShader")
local EffectsParticles = require("ui.EffectsParticles")
local InkFx = require("ui.InkFx")
local InkRecipes = require("ui.InkRecipes")
local LightBeam = require("ui.LightBeam")
local UI = require("data.ui")

local Effects = Class:extend()
local _current = nil            -- 가장 최근에 갱신된 Effects (개발용 --tune [테스트] 데모가 지금 화면에 먹선 이펙트를 띄운다)

local INK = { 0.02, 0.015, 0.02 }
-- 굵은 검은 외곽선 (crit · shock 글자): 8 방향 2px
local OUTLINE = { { -2, 0 }, { 2, 0 }, { 0, -2 }, { 0, 2 }, { -2, -2 }, { 2, -2 }, { -2, 2 }, { 2, 2 } }

function Effects:new()
    self._rng = RNG.stream("fx")
    self._particles = {}
    self._rings = {}
    self._texts = {}
    self._rect_flashes = {}
    self._beams = {}
    self._vfx = VfxPlayer()
    self.ink = InkFx(self._rng)          -- 먹선 파편 · 스탬프 (패치 F — ui/InkRecipes 가 조합)
    self._flash = { color = { 1, 1, 1 }, alpha = 0, decay = 1 }
    self._trauma = 0
    self.offset_x, self.offset_y = 0, 0
end

-- amount: 0~1 누적 (제곱으로 체감 강도 결정)
function Effects:shake(amount)
    self._trauma = math.min(1, self._trauma + amount)
end

-- opts: count, color | colors, speed_min/max, life_min/max, size_min/max, gravity, drag, angle, spread, shape, blend, spin
function Effects:burst(x, y, opts)
    local rng = self._rng
    local limit = UI.fx.max_particles
    local spread = opts.spread or math.pi
    local density = UI.fx.particle_density or 1
    local count = math.max(1, math.floor((opts.count or 12) * density + 0.5))
    for _ = 1, count do
        if #self._particles >= limit then
            break
        end
        local angle = (opts.angle or 0) + rng:float(-spread, spread)
        local speed = rng:float(opts.speed_min or 60, opts.speed_max or 220)
        local life = rng:float(opts.life_min or 0.35, opts.life_max or 0.8)
        local color = opts.colors and rng:pick(opts.colors) or opts.color or { 1, 1, 1 }
        local shape = opts.shape or "circle"
        local spin = opts.spin or ((shape == "smoke" or shape == "shard" or shape == "square" or shape == "ink") and 5 or 0)
        self._particles[#self._particles + 1] = {
            x = x, y = y,
            vx = math.cos(angle) * speed, vy = math.sin(angle) * speed,
            life = life, max_life = life,
            size = rng:float(opts.size_min or 2, opts.size_max or 5),
            color = color, gravity = opts.gravity or 0, drag = opts.drag or 2.5,
            shape = shape, blend = opts.blend,
            rot = rng:float(0, math.pi * 2),
            vrot = spin > 0 and rng:float(-spin, spin) or 0,
        }
    end
end

-- 확산 링: opts: from, to, life, width, ink
function Effects:ring(x, y, color, opts)
    opts = opts or {}
    local life = opts.life or 0.45
    self._rings[#self._rings + 1] = {
        x = x, y = y, color = color, from = opts.from or 8, to = opts.to or 60,
        life = life, max_life = life, width = opts.width or 3,
        seed = self._rng:float(0, 62.8), ink = opts.ink,
    }
end

-- 떠오르는 텍스트: opts: size, life, rise
function Effects:float_text(x, y, text, color, opts)
    opts = opts or {}
    local life = opts.life or UI.fx.float_life
    self._texts[#self._texts + 1] = {
        x = x, y = y, text = text, color = color, size = opts.size or UI.font_size.body,
        life = life, max_life = life, rise = opts.rise or UI.fx.float_rise, style = opts.style,
    }
end

-- 화면 전체 플래시
function Effects:flash(color, alpha, duration)
    if alpha >= self._flash.alpha then
        self._flash.color = color
        self._flash.alpha = alpha
        self._flash.decay = alpha / math.max(duration, 0.01)
    end
end

-- 영역 플래시 (방벽 피격 등)
function Effects:flash_rect(x, y, w, h, color, duration)
    self._rect_flashes[#self._rect_flashes + 1] = { x = x, y = y, w = w, h = h, color = color, life = duration, max_life = duration }
end

-- 솟는 빛기둥: (x, y) = 기둥 바닥 가운데, w · h px, duration 초 (ui/LightBeam — 감정 전설 등급 판명)
function Effects:beam(x, y, w, h, color, duration)
    self._beams[#self._beams + 1] = { x = x, y = y, w = w, h = h, color = color, life = duration, max_life = duration }
end

-- 2D VFX 스프라이트 시트 재생 (에셋이 없거나 꺼져 있으면 false → 호출 측이 기존 코드 연출로 폴백)
function Effects:vfx(id, x, y, opts)
    return VfxSprites.play(self._vfx, id, x, y, opts)
end

-- 먹선 이펙트 조합 (ui/InkRecipes 의 name — hero_strike · shield_break · cursor_click · sigil_burst)
function Effects:ink_fx(name, x, y, opts)
    local recipe = InkRecipes[name]
    assert(recipe ~= nil, "Effects: unknown ink recipe '" .. tostring(name) .. "'")
    recipe(self.ink, x, y, opts or {})
end

function Effects.current()
    return _current
end

local function age(list, dt)
    for i = #list, 1, -1 do
        local entry = list[i]
        entry.life = entry.life - dt
        if entry.life <= 0 then
            list[i] = list[#list]
            list[#list] = nil
        end
    end
end

function Effects:update(dt)
    for _, p in ipairs(self._particles) do
        local damping = math.max(0, 1 - p.drag * dt)
        p.vx = p.vx * damping
        p.vy = p.vy * damping + p.gravity * dt
        p.x = p.x + p.vx * dt
        p.y = p.y + p.vy * dt
        p.rot = (p.rot or 0) + (p.vrot or 0) * dt
    end
    age(self._particles, dt)
    age(self._rings, dt)
    age(self._texts, dt)
    age(self._rect_flashes, dt)
    age(self._beams, dt)
    self._vfx:update(dt)
    self.ink:update(dt)
    _current = self

    self._flash.alpha = math.max(0, self._flash.alpha - self._flash.decay * dt)
    self._trauma = math.max(0, self._trauma - UI.fx.shake_decay * dt)
    local power = self._trauma * self._trauma * UI.fx.max_shake * Settings.get("shake")
    self.offset_x = power * self._rng:float(-1, 1)
    self.offset_y = power * self._rng:float(-1, 1)
end

function Effects:push_shake()
    love.graphics.push()
    love.graphics.translate(self.offset_x, self.offset_y)
end

function Effects:pop_shake()
    love.graphics.pop()
end

-- 떠오르는 글자. style: nil(그림자) | "crit"(굵은 검은 외곽선 + 크게 튀었다 자리 잡는 바운스)
--                      | "shock"(외곽선 + 지직거리는 떨림)
local function draw_text(text)
    local t = 1 - text.life / text.max_life
    local alpha = math.min(1, (1 - t) * 2.2)
    local pop, dx, dy = 1 + 0.35 * math.max(0, 1 - t * 6), 0, 0
    if text.style == "crit" then
        pop = 1 + 0.75 * math.exp(-t * 9) * math.cos(t * 24)
    elseif text.style == "shock" and t < 0.7 then
        dx, dy = math.sin(text.life * 97) * 2.4, math.cos(text.life * 71) * 1.6
    end
    love.graphics.push()
    love.graphics.translate(text.x + dx, text.y + dy - text.rise * (1 - (1 - t) * (1 - t)))
    love.graphics.scale(pop)
    local height = Draw.font(text.size):getHeight()
    if text.style ~= nil then
        for _, o in ipairs(OUTLINE) do
            Draw.text(text.text, -200 + o[1], -height / 2 + o[2], 400, "center", text.size, INK, alpha)
        end
        Draw.text(text.text, -200, -height / 2, 400, "center", text.size, text.color, alpha)
    else
        Draw.shadow_text(text.text, -200, -height / 2, 400, "center", text.size, text.color, alpha)
    end
    love.graphics.pop()
end

function Effects:draw()
    for _, f in ipairs(self._rect_flashes) do
        Draw.set_color(f.color, f.life / f.max_life * 0.7)
        love.graphics.rectangle("fill", f.x, f.y, f.w, f.h)
    end
    for _, beam in ipairs(self._beams) do
        LightBeam.draw(beam)
    end
    EffectsParticles.draw_all(self._particles)          -- 먹선 파편 · 비말 · 목판 연기 (ui/EffectsParticles)
    for _, r in ipairs(self._rings) do
        local t = 1 - r.life / r.max_life
        local eased = 1 - (1 - t) * (1 - t)
        local radius = r.from + (r.to - r.from) * eased
        local width = r.width * (1 - t) + 0.5
        if not ShockwaveShader.draw(r.x, r.y, radius, r.color, 1 - t, t, width, { seed = r.seed, ink = r.ink }) then
            Draw.set_color(r.color, 1 - t)
            love.graphics.setLineWidth(width)
            love.graphics.circle("line", r.x, r.y, radius, 40)
        end
    end
    VfxSprites.draw(self._vfx)
    self.ink:draw()
    for _, text in ipairs(self._texts) do
        draw_text(text)
    end
end

-- 흔들림과 무관한 화면 전체 플래시 (가장 마지막에 그린다)
function Effects:draw_flash()
    if self._flash.alpha > 0 then
        Draw.set_color(self._flash.color, self._flash.alpha)
        love.graphics.rectangle("fill", 0, 0, Viewport.width(), Viewport.height())
    end
end

function Effects:particle_count()
    return #self._particles
end

function Effects:vfx_count()
    return self._vfx:count()
end

function Effects:ink_count()
    return self.ink:bit_count() + self.ink:stamp_count()
end

return Effects

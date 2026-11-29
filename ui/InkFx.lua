-- ui/InkFx.lua
-- 먹선 이펙트 엔진 (패치 F): 텍스처 파편(bit)과 스탬프(stamp)를 띄우고 그린다 — 그림은 ui/InkTextures, 조합은 ui/InkRecipes.
-- ui/Effects 가 하나(fx.ink), ui/CursorFx 가 하나 가진다. 규칙과 무관하고 난수는 넘겨받은 "fx" 스트림만 쓴다.
--   bit(tex, x, y, opts)   : 중력 · 마찰을 받으며 돌고 날아가는 각진 파편 · 비말 · 먼지
--                            opts: angle · speed · size(긴 변 px) · aspect(짧은 변 / 긴 변) · color · raw · life · gravity · drag ·
--                                  spin · align(속도 방향으로 눕힌다) · grow(수명 동안 커지는 몫, 먼지) · outline
--   stamp(tex, x, y, opts) : 톡 찍혔다 사라지는 그림 (임팩트 균열 · 붓터치 호 · 결계 문양)
--                            opts: size · aspect · rot · sweep(수명 동안 도는 각) · flip(-1 = 좌우 뒤집기) · squash(바닥에 납작하게) ·
--                                  pop(처음 크기 몫) · hold(다 보이는 몫) · color · raw · life · outline
-- 혼합은 언제나 "alpha" (가산 혼합 없음 — 먹선이 일러스트 위에 붙어 보이게).

local Class = require("lib.classic")
local InkTextures = require("ui.InkTextures")

local InkFx = Class:extend()

local LG = love.graphics
local MAX_BITS, MAX_STAMPS = 700, 64

function InkFx:new(rng)
    self.rng = rng
    self._bits, self._stamps = {}, {}
end

function InkFx:bit(tex, x, y, opts)
    if #self._bits >= MAX_BITS then
        return
    end
    local angle, speed = opts.angle or 0, opts.speed or 0
    local life = opts.life or 0.4
    self._bits[#self._bits + 1] = {
        tex = tex, x = x, y = y, vx = math.cos(angle) * speed, vy = math.sin(angle) * speed,
        rot = opts.rot or angle, vrot = opts.spin or 0, w = opts.size or 8, aspect = opts.aspect or 1,
        color = opts.color, raw = opts.raw, life = life, max_life = life, gravity = opts.gravity or 0, drag = opts.drag or 0,
        align = opts.align, grow = opts.grow or 0, outline = opts.outline, alpha = opts.alpha or 1,
    }
end

function InkFx:stamp(tex, x, y, opts)
    if #self._stamps >= MAX_STAMPS then
        table.remove(self._stamps, 1)
    end
    local life = opts.life or 0.12
    self._stamps[#self._stamps + 1] = {
        tex = tex, x = x, y = y, w = opts.size or 40, aspect = opts.aspect or 1, rot = opts.rot or 0, sweep = opts.sweep or 0,
        flip = opts.flip or 1, squash = opts.squash, pop = opts.pop or 0.6, hold = opts.hold or 0.55, color = opts.color,
        raw = opts.raw, life = life, max_life = life, outline = opts.outline, alpha = opts.alpha or 1,
    }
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

function InkFx:update(dt)
    for _, b in ipairs(self._bits) do
        local damp = math.max(0, 1 - b.drag * dt)
        b.vx = b.vx * damp
        b.vy = b.vy * damp + b.gravity * dt
        b.x = b.x + b.vx * dt
        b.y = b.y + b.vy * dt
        b.rot = b.rot + b.vrot * dt
    end
    age(self._bits, dt)
    age(self._stamps, dt)
end

local function draw_bit(b)
    local t = b.life / b.max_life                                  -- 1 → 0
    local alpha = b.alpha * math.min(1, t * 2.2)
    local w = b.w * (b.grow > 0 and (1 + b.grow * (1 - t)) or (0.55 + 0.45 * t))
    local rot = b.rot
    if b.align then
        local speed = b.vx * b.vx + b.vy * b.vy
        rot = speed > 1 and math.atan2(b.vy, b.vx) or rot
    end
    InkTextures.draw(b.tex, b.x, b.y, rot, w, w * b.aspect, b.color, alpha, b.outline, b.raw)
end

local function ease_out(k)
    return 1 - (1 - k) * (1 - k)
end

local function draw_stamp(s)
    local k = 1 - s.life / s.max_life                              -- 0 → 1
    local scale = s.pop + (1 - s.pop) * ease_out(math.min(1, k / 0.3))
    local alpha = s.alpha * (k < s.hold and 1 or math.max(0, (1 - k) / (1 - s.hold)))
    local w = s.w * scale
    local rot = s.rot + s.sweep * ease_out(k)
    if s.squash ~= nil then                                        -- 바닥에 납작하게: 바닥 평면 안에서 돈다
        LG.push()
        LG.translate(s.x, s.y)
        LG.scale(1, s.squash)
        InkTextures.draw(s.tex, 0, 0, rot, w * s.flip, w * s.aspect, s.color, alpha, s.outline, s.raw)
        LG.pop()
        return
    end
    InkTextures.draw(s.tex, s.x, s.y, rot, w * s.flip, w * s.aspect, s.color, alpha, s.outline, s.raw)
end

function InkFx:draw()
    if #self._bits == 0 and #self._stamps == 0 then
        return
    end
    LG.setBlendMode("alpha")
    for _, s in ipairs(self._stamps) do
        draw_stamp(s)
    end
    for _, b in ipairs(self._bits) do
        draw_bit(b)
    end
end

function InkFx:bit_count()
    return #self._bits
end

function InkFx:stamp_count()
    return #self._stamps
end

function InkFx:clear()
    self._bits, self._stamps = {}, {}
end

return InkFx

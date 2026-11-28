-- ui/DragVisual.lua
-- 유물 드래그 앤 드롭 물리 연출 (ui/WorkshopInput 이 소유):
--   집어 올리는 순간 탄성 스프링 리프트(scale 1.0 → 1.18, 높이 떠오름) · 이동 속도에 따라 관성으로 기우는 스웨이(tilt) ·
--   들린 높이에 비례해 벌어지고 옅어지는 그림자 · 등급/강화 유물 은은한 발광 오라와 미세 반짝임 입자.

local Class = require("lib.classic")
local RNG = require("core.RNG")
local Draw = require("ui.Draw")
local Slots = require("ui.Slots")
local ItemRenderer = require("ui.ItemRenderer")
local ParticleBrushes = require("ui.ParticleBrushes")
local ITEMS = require("data.items")

local DragVisual = Class:extend()

local LG = love.graphics
local DRAG_SCALE = 1.18
local LIFT_TIME = 0.14
local MAX_TILT = 0.25

local function clamp(v, lo, hi)
    return math.max(lo, math.min(hi, v))
end

function DragVisual:new()
    self._rng = RNG.stream("fx")
    self._t = 0
    self._tilt = 0
    self._vx = 0
    self._last_x = nil
    self._glints = {}
    self._emit = 0
end

function DragVisual:begin(x)
    self._t, self._tilt, self._vx, self._last_x = 0, 0, 0, x
    self._glints, self._emit = {}, 0
end

function DragVisual:stop()
    self._t, self._tilt, self._vx, self._last_x = 0, 0, 0, nil
    self._glints, self._emit = {}, 0
end

function DragVisual:update(dt, drag, px, py)
    for i = #self._glints, 1, -1 do
        local g = self._glints[i]
        g.life = g.life - dt
        if g.life <= 0 then
            table.remove(self._glints, i)
        else
            g.x = g.x + g.vx * dt
            g.y = g.y + g.vy * dt
            g.rot = g.rot + g.vrot * dt
        end
    end
    if drag == nil then
        return
    end
    self._t = self._t + dt
    if self._last_x ~= nil and dt > 0 then
        local raw_vx = (px - self._last_x) / dt
        self._vx = self._vx + (raw_vx - self._vx) * math.min(1, dt * 14)
    end
    self._last_x = px
    local target = clamp(self._vx * 0.00048, -MAX_TILT, MAX_TILT)
    self._tilt = self._tilt + (target - self._tilt) * math.min(1, dt * 12)

    local rate = (drag.item.level >= 5 or drag.item.grade == "legendary") and 12 or 5
    self._emit = self._emit + dt * rate
    while self._emit >= 1 do
        self._emit = self._emit - 1
        local color = drag.item.revealed.grade and ITEMS.grades[drag.item.grade].color or { 1.0, 0.86, 0.42 }
        self._glints[#self._glints + 1] = {
            x = px + drag.offset_x + self._rng:float(-18, 18),
            y = py + drag.offset_y + self._rng:float(-14, 14),
            vx = self._rng:float(-14, 14) - self._vx * 0.06,
            vy = self._rng:float(-36, -14),
            life = 0.32, max_life = 0.32,
            size = self._rng:float(2.2, 4.0), color = color,
            rot = self._rng:float(0, 6.28), vrot = self._rng:float(-5, 5),
        }
    end
end

function DragVisual:draw(drag, px, py, time)
    local brush = ParticleBrushes.get("shard")
    local half = ParticleBrushes.size() / 2
    if #self._glints > 0 then
        LG.setBlendMode("add")
        for _, g in ipairs(self._glints) do
            local t = g.life / g.max_life
            Draw.set_color(g.color, t * 0.85)
            if brush ~= nil then
                local s = (g.size * (0.4 + 0.8 * t) * 1.5) / half
                LG.draw(brush, g.x, g.y, g.rot, s, s, half, half)
            else
                LG.circle("fill", g.x, g.y, g.size * t, 6)
            end
        end
        LG.setBlendMode("alpha")
    end
    if drag == nil then
        return
    end
    local p = math.min(1, self._t / LIFT_TIME)
    -- out_back 느낌으로 톡 들려 올라간다
    local lift = 1 - (1 - p) ^ 3 + 0.14 * math.sin(p * math.pi)
    local scale = 1 + (DRAG_SCALE - 1) * lift
    local base_size = Slots.item_size(drag.area)
    local size = base_size * scale
    local x, y = px + drag.offset_x, py + drag.offset_y
    local hover_y = -6 * lift + math.sin(time * 7.5) * 2.2
    local glow_color = drag.item.revealed.grade and ITEMS.grades[drag.item.grade].color or { 1.0, 0.84, 0.36 }

    -- 들린 높이에 비례해 아래로 벌어지는 그림자 + 은은한 등급 빛
    LG.setColor(0, 0, 0, 0.34 - 0.08 * lift)
    LG.ellipse("fill", x + 5 + 3 * lift, y + size * 0.44 + 4 * lift, size * (0.36 + 0.06 * lift), size * 0.11, 20)
    Draw.glow(x, y + hover_y, size * 0.65, glow_color, 0.24 * lift)

    LG.push()
    LG.translate(x, y + hover_y)
    LG.rotate(self._tilt)
    ItemRenderer.draw(drag.item, 0, 0, size, { time = time })
    LG.pop()
end

return DragVisual

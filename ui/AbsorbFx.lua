-- ui/AbsorbFx.lua
-- 무기 흡수 진화의 빨려 들어가는 그림 (ui/AbsorbSelect 가 시간과 흡수 순간을 맡는다 — 수치 data/animations.lua 의 absorb). 규칙 없음.
--   pose(ghost, tx, ty) : 재료 유령의 지금 자세 — 앞 lift 몫은 제자리에서 떨며 부풀고, 그 뒤 나선을 그리며 기준 쪽으로
--                         가속해 늘어나고 작아진다. 반환 x, y, scale, spin, dir(기준 쪽 각도), pull(0~1 빨려 든 몫)
--   draw_ghost(ghost, tx, ty, time) : 지나온 자리를 잇는 빛줄기 꼬리(속성 색 + 흰 심, 가산) + 늘어난 유물 그림
--   draw_vortex(tx, ty, strength, time) : 기준 무기 둘레에서 안으로 조여 드는 소용돌이 호 + 빛
-- ghost = { item, x, y(출발), size, t(출발 뒤 흐른 초, 음수 = 대기), side(나선 방향 ±1), trail = {} }

local Draw = require("ui.Draw")
local ItemRenderer = require("ui.ItemRenderer")
local ANIM = require("data.animations")
local ITEMS = require("data.items")
local EVOLUTION = require("data.weapon_evolution")

local AbsorbFx = {}

local LG = love.graphics
local TAU = math.pi * 2
local GOLD = EVOLUTION.colors.star
local ARCS = 4

function AbsorbFx.color(item)
    local element = ITEMS.elements[item.element]
    return element and element.color or GOLD
end

function AbsorbFx.pose(ghost, tx, ty)
    local A = ANIM.absorb
    local p = math.max(0, math.min(1, ghost.t / A.pull))
    local dx, dy = tx - ghost.x, ty - ghost.y
    local distance = math.sqrt(dx * dx + dy * dy)
    local dir = distance > 0.5 and math.atan2(dy, dx) or -math.pi / 2
    if p <= A.lift then                                            -- 붙잡힌 순간: 제자리에서 떨며 부푼다
        local k = A.lift > 0 and p / A.lift or 1
        local shake = math.sin(ghost.t * 70) * 2.2 * k
        return ghost.x + shake, ghost.y - 5 * k, 1 + 0.14 * math.sin(k * math.pi * 0.5), 0, dir, 0
    end
    local k = (p - A.lift) / (1 - A.lift)
    local e = k * k * k                                            -- 갈수록 빠르게
    local bend = math.sin(k * math.pi) * A.swirl * ghost.side * math.min(1, distance / 160)
    local x = ghost.x + dx * e - math.sin(dir) * bend
    local y = ghost.y - 5 * (1 - e) + dy * e + math.cos(dir) * bend
    return x, y, 1.14 + (A.shrink - 1.14) * e, A.spin * k * k * ghost.side, dir, e
end

-- 꼬리: 지나온 자리를 trail 개까지 기억한다 (update 때)
function AbsorbFx.remember(ghost, tx, ty)
    if ghost.t <= 0 then
        return
    end
    local x, y = AbsorbFx.pose(ghost, tx, ty)
    table.insert(ghost.trail, 1, { x = x, y = y })
    ghost.trail[ANIM.absorb.trail + 1] = nil
end

function AbsorbFx.draw_ghost(ghost, tx, ty, time)
    local x, y, scale, spin, dir, pull = AbsorbFx.pose(ghost, tx, ty)
    local color, count = AbsorbFx.color(ghost.item), #ghost.trail
    if pull > 0 then
        LG.setBlendMode("add")
        local px, py = x, y
        for i, point in ipairs(ghost.trail) do
            local fade = 1 - i / (count + 1)
            local width = math.max(1.5, ghost.size * 0.3 * (0.4 + 0.6 * scale) * fade)
            Draw.set_color(color, 0.55 * fade)
            LG.setLineWidth(width)
            LG.line(px, py, point.x, point.y)
            LG.circle("fill", point.x, point.y, width / 2, 12)
            LG.setColor(1, 1, 1, 0.5 * fade)
            LG.setLineWidth(math.max(1, width * 0.28))
            LG.line(px, py, point.x, point.y)
            px, py = point.x, point.y
        end
        LG.setLineWidth(1)
        LG.setBlendMode("alpha")
    end
    Draw.glow(x, y, ghost.size * (0.5 + 0.3 * scale), color, ghost.t > 0 and 0.35 + 0.4 * pull or 0.12)
    local stretch = ANIM.absorb.stretch * pull
    LG.push()
    LG.translate(x, y)
    LG.rotate(dir)
    LG.scale(1 + stretch, 1 - 0.45 * stretch)                      -- 기준 쪽으로 길게 늘어난다
    LG.rotate(spin - dir)
    ItemRenderer.draw(ghost.item, 0, 0, ghost.size * scale, { badges = false, time = time })
    LG.pop()
    LG.setColor(1, 1, 1, 1)
end

function AbsorbFx.draw_vortex(tx, ty, strength, time)
    if strength <= 0.01 then
        return
    end
    local radius = ANIM.absorb.vortex
    Draw.glow(tx, ty, radius * 0.95, GOLD, 0.4 * strength)
    LG.setBlendMode("add")
    for k = 1, ARCS do
        local phase = (time * 1.5 + k / ARCS) % 1                  -- 0 = 바깥 → 1 = 가운데
        local r = radius * (1 - phase) + 8
        local start = time * 7 + k * TAU / ARCS + phase * 4
        Draw.set_color(GOLD, 0.75 * strength * math.sin(phase * math.pi))
        LG.setLineWidth(1.5 + 2.5 * phase)
        LG.arc("line", "open", tx, ty, r, start, start + 1.5, 18)
    end
    LG.setBlendMode("alpha")
    LG.setLineWidth(1)
    LG.setColor(1, 1, 1, 1)
end

return AbsorbFx

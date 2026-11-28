-- ui/StatusVfx.lua
-- 밤 전투 레인 몬스터 상태이상(화상 · 둔화/서리 · 감전) 전용 HD 오버레이 연출 (ui/LaneView 가 호출).
-- 규칙 계산 없음 — 몬스터의 상태만 읽고 ParticleBrushes + 다분절 전격 아크로 가독성 높게 그린다.

local Draw = require("ui.Draw")
local ParticleBrushes = require("ui.ParticleBrushes")
local LAYOUT = require("data.layout")

local StatusVfx = {}

local LG = love.graphics
local NIGHT = LAYOUT.night
local BURN_HOT = { 1.0, 0.78, 0.28 }
local BURN_CORE = { 1.0, 0.36, 0.10 }
local FROST_COLOR = { 0.56, 0.90, 1.0 }
local FROST_CORE = { 0.92, 0.98, 1.0 }
local SHOCK_COLOR = { 0.58, 0.80, 1.0 }
local SHOCK_CORE = { 0.96, 0.98, 1.0 }

-- 화상: 몬스터 실루엣 둘레에서 춤추며 피어오르는 주황·금빛 화염 불티
local function draw_burn(monster, r, time)
    local glow = ParticleBrushes.get("glow")
    local spark = ParticleBrushes.get("spark")
    local half = ParticleBrushes.size() / 2
    local seed = monster.anim or 0
    LG.setBlendMode("add")
    if glow ~= nil then
        local pulse = 0.45 + 0.15 * math.sin(time * 8 + seed)
        Draw.set_color(BURN_CORE, pulse)
        local bg = (r * 0.95) / half
        LG.draw(glow, monster.x, monster.y + r * 0.1, 0, bg, bg * 1.15, half, half)
    end
    for i = 1, 6 do
        local phase = (time * 1.45 + seed * 0.3 + i * 0.17) % 1
        local x = monster.x + math.sin(time * 4.2 + i * 1.9 + seed) * r * 0.65
        local y = monster.y + r * 0.58 - phase * r * 1.65
        local fade = math.sin(phase * math.pi)
        local c = (i % 2 == 0) and BURN_HOT or BURN_CORE
        Draw.set_color(c, 0.88 * fade)
        if glow ~= nil then
            local s = (r * (0.44 - 0.18 * phase)) / half
            LG.draw(glow, x, y, 0, s, s * 1.45, half, half)
        else
            LG.circle("fill", x, y, r * 0.18 * fade, 8)
        end
        if spark ~= nil and i <= 4 then
            Draw.set_color(BURN_HOT, 0.95 * fade)
            local ss = (r * 0.34 * (1 - phase * 0.35)) / half
            LG.draw(spark, x, y - r * 0.12, -math.pi / 2 + math.sin(time * 5 + i) * 0.25, ss, ss * 0.5, half, half)
        end
    end
    LG.setBlendMode("alpha")
end

-- 둔화/서리: 발밑 서리 안개 + 느리게 공전하는 육각/마름모 빙결 결정
local function draw_slow(monster, r, time)
    local smoke = ParticleBrushes.get("smoke")
    local shard = ParticleBrushes.get("shard")
    local half = ParticleBrushes.size() / 2
    local seed = monster.anim or 0
    LG.setBlendMode("add")
    if smoke ~= nil then
        Draw.set_color(FROST_COLOR, 0.28 + 0.08 * math.sin(time * 3 + seed))
        local sx = (r * 1.25) / half
        local sy = (r * 0.48) / half
        LG.draw(smoke, monster.x, monster.y + r * 0.72, math.sin(time * 0.8 + seed) * 0.2, sx, sy, half, half)
    end
    for i = 1, 3 do
        local a = time * 1.4 + seed + i * (math.pi * 2 / 3)
        local cx = monster.x + math.cos(a) * r * 0.86
        local cy = monster.y + math.sin(a) * r * 0.36 + r * 0.15
        local pulse = 0.72 + 0.28 * math.sin(time * 5 + i)
        Draw.set_color(i == 1 and FROST_CORE or FROST_COLOR, 0.85 * pulse)
        if shard ~= nil then
            local s = (r * 0.26) / half
            LG.draw(shard, cx, cy, time * 1.8 + i, s, s, half, half)
        else
            LG.circle("fill", cx, cy, r * 0.12, 6)
        end
    end
    LG.setBlendMode("alpha")
end

-- 감전: 몸 둘레를 지직거리며 감싸는 다분절 전격 아크
local function draw_shock(monster, r, time)
    local seed = monster.anim or 0
    local step = math.floor(time * 18)
    LG.setBlendMode("add")
    for i = 0, 2 do
        local a1 = time * 4.5 + i * 2.09 + seed
        local a2 = a1 + 1.05 + 0.25 * math.sin(step * 1.7 + i * 3.1)
        local x1, y1 = monster.x + math.cos(a1) * r * 0.85, monster.y + math.sin(a1) * r * 0.85
        local x2, y2 = monster.x + math.cos(a2) * r * 0.95, monster.y + math.sin(a2) * r * 0.95
        local mx, my = (x1 + x2) * 0.5, (y1 + y2) * 0.5
        local nx, ny = -(y2 - y1), (x2 - x1)
        local len = math.max(1, math.sqrt(nx * nx + ny * ny))
        local j1 = math.sin(step * 7.3 + i * 5.1 + seed) * r * 0.26
        local j2 = math.cos(step * 5.9 + i * 2.7 + seed) * r * 0.22
        local p1x = (x1 + mx) * 0.5 + (nx / len) * j1
        local p1y = (y1 + my) * 0.5 + (ny / len) * j1
        local p2x = (mx + x2) * 0.5 + (nx / len) * j2
        local p2y = (my + y2) * 0.5 + (ny / len) * j2
        Draw.set_color(SHOCK_COLOR, 0.52)
        LG.setLineWidth(4.0)
        LG.line(x1, y1, p1x, p1y, p2x, p2y, x2, y2)
        Draw.set_color(SHOCK_CORE, 0.92)
        LG.setLineWidth(1.4)
        LG.line(x1, y1, p1x, p1y, p2x, p2y, x2, y2)
    end
    LG.setBlendMode("alpha")
end

function StatusVfx.draw(monster, time)
    local r = monster.radius * NIGHT.sprite_scale
    if monster:is_slowed() then
        draw_slow(monster, r, time)
    end
    if monster:is_burning() then
        draw_burn(monster, r, time)
    end
    if monster:is_shocked() then
        draw_shock(monster, r, time)
    end
end

return StatusVfx

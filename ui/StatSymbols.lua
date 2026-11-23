-- ui/StatSymbols.lua
-- 스탯 · 상태 심볼 (툴팁 칩 · 장비창 요약 줄 — ui/TooltipBox 의 chips 줄, ui/HeroEquipView). 굵은 먹 외곽선 + 채색 코드 벡터.
--   heart(체력) · sword(공격력) · shield(방어력) · boot(이동속도) · snow(둔화) · flame(화상) · stun(경직) — 그 밖의 이름은
--   ui/HudSymbols 의 심볼(bolt · hourglass · ward · check …)을 그대로 쓴다. StatSymbols.draw(name, cx, cy, size)

local Draw = require("ui.Draw")
local HudSymbols = require("ui.HudSymbols")

local StatSymbols = {}

local LG = love.graphics
local INK = { 0.04, 0.03, 0.03 }

local function fill_outlined(points, color, s)
    Draw.set_color(INK)
    LG.setLineWidth(math.max(2, s * 0.24))
    LG.setLineJoin("bevel")
    LG.polygon("line", points)
    Draw.set_color(color)
    for _, triangle in ipairs(love.math.triangulate(points)) do
        LG.polygon("fill", triangle)
    end
end

local SHAPES = {}

function SHAPES.heart(s)               -- 체력: 붉은 하트 + 빛 반사
    Draw.set_color(INK)
    LG.circle("fill", -s * 0.42, -s * 0.22, s * 0.52, 16)
    LG.circle("fill", s * 0.42, -s * 0.22, s * 0.52, 16)
    LG.polygon("fill", -s * 0.92, -s * 0.05, s * 0.92, -s * 0.05, 0, s * 0.98)
    Draw.set_color({ 0.88, 0.18, 0.20 })
    LG.circle("fill", -s * 0.42, -s * 0.22, s * 0.38, 16)
    LG.circle("fill", s * 0.42, -s * 0.22, s * 0.38, 16)
    LG.polygon("fill", -s * 0.78, -s * 0.08, s * 0.78, -s * 0.08, 0, s * 0.78)
    Draw.set_color({ 1, 1, 1 }, 0.6)
    LG.circle("fill", -s * 0.5, -s * 0.32, s * 0.12, 8)
end

function SHAPES.sword(s)               -- 공격력: 비스듬한 강철 검 + 황동 코등이
    LG.rotate(-math.pi / 4)
    fill_outlined({ -s * 0.14, -s * 0.98, s * 0.14, -s * 0.98, s * 0.14, s * 0.3, -s * 0.14, s * 0.3 }, { 0.82, 0.84, 0.88 }, s)
    fill_outlined({ -s * 0.5, s * 0.28, s * 0.5, s * 0.28, s * 0.5, s * 0.46, -s * 0.5, s * 0.46 }, { 0.86, 0.66, 0.28 }, s)
    fill_outlined({ -s * 0.1, s * 0.46, s * 0.1, s * 0.46, s * 0.1, s * 0.92, -s * 0.1, s * 0.92 }, { 0.46, 0.28, 0.16 }, s)
end

function SHAPES.shield(s)
    HudSymbols.draw("ward", 0, 0, s * 2)
end

function SHAPES.boot(s)                -- 이동속도: 가죽 장화 + 날개 줄
    fill_outlined({ -s * 0.42, -s * 0.9, s * 0.12, -s * 0.9, s * 0.12, s * 0.2, s * 0.86, s * 0.4, s * 0.86, s * 0.86, -s * 0.42, s * 0.86 },
        { 0.62, 0.38, 0.20 }, s)
    Draw.set_color({ 0.98, 0.86, 0.52 })
    LG.setLineWidth(math.max(1.5, s * 0.14))
    LG.line(-s * 0.95, -s * 0.4, -s * 0.55, -s * 0.4)
    LG.line(-s * 0.95, -s * 0.05, -s * 0.55, -s * 0.05)
end

function SHAPES.snow(s)                -- 둔화 · 빙결: 육각 눈송이
    for i = 0, 2 do
        local a = i * math.pi / 3
        local dx, dy = math.cos(a) * s * 0.9, math.sin(a) * s * 0.9
        Draw.set_color(INK)
        LG.setLineWidth(math.max(3, s * 0.34))
        LG.line(-dx, -dy, dx, dy)
        Draw.set_color({ 0.62, 0.88, 1.0 })
        LG.setLineWidth(math.max(1.5, s * 0.16))
        LG.line(-dx, -dy, dx, dy)
    end
end

function SHAPES.flame(s)               -- 화상: 주황 불꽃
    fill_outlined({ 0, -s * 0.95, s * 0.55, -s * 0.1, s * 0.62, s * 0.4, 0, s * 0.92, -s * 0.62, s * 0.4, -s * 0.5, -s * 0.15,
        -s * 0.2, s * 0.05 }, { 1.0, 0.52, 0.16 }, s)
    Draw.set_color({ 1.0, 0.86, 0.36 })
    LG.circle("fill", 0, s * 0.35, s * 0.3, 10)
end

function SHAPES.stun(s)                -- 경직: 노란 별
    local pts = {}
    for i = 0, 9 do
        local r = (i % 2 == 0) and s * 0.95 or s * 0.42
        local a = -math.pi / 2 + i * math.pi / 5
        pts[#pts + 1], pts[#pts + 2] = math.cos(a) * r, math.sin(a) * r
    end
    fill_outlined(pts, { 1.0, 0.86, 0.30 }, s)
end

function StatSymbols.has(name)
    return SHAPES[name] ~= nil or HudSymbols.has(name)
end

function StatSymbols.draw(name, cx, cy, size)
    local shape = SHAPES[name]
    if shape == nil then
        HudSymbols.draw(name, cx, cy, size)
        return
    end
    LG.push("all")
    LG.translate(cx, cy)
    shape(size / 2)
    LG.pop()
end

-- 칩 줄 하나: { { symbol, text, color }, … } 를 x 부터 그리고 끝 x 를 돌려준다 (size = 글자 크기 spec, icon = 심볼 크기)
function StatSymbols.row(chips, x, y, size, icon, default_color, alpha, gap)
    local font = Draw.font(size)
    local h = math.max(icon, font:getHeight())
    for _, chip in ipairs(chips) do
        StatSymbols.draw(chip.symbol, x + icon / 2, y + h / 2, icon)
        Draw.text(chip.text, x + icon + 4, y + (h - font:getHeight()) / 2, font:getWidth(chip.text) + 4, "left", size,
            chip.color or default_color, alpha)
        x = x + icon + 4 + font:getWidth(chip.text) + (gap or 14)
    end
    return x
end

-- 칩 줄의 폭
function StatSymbols.width(chips, size, icon, gap)
    local font, w = Draw.font(size), 0
    for i, chip in ipairs(chips) do
        w = w + icon + 4 + font:getWidth(chip.text) + (i < #chips and (gap or 14) or 0)
    end
    return w
end

return StatSymbols

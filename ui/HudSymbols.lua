-- ui/HudSymbols.lua
-- 상단 HUD 상태 칩의 전용 심볼 (ui/HudStatus 가 쓴다) — 굵은 먹 외곽선 + 2~3톤 채색 + 하이라이트의 코드 벡터 그림. 규칙 계산 없음.
--   HudSymbols.draw(name, cx, cy, size, time)
--   name: calendar(일수) · coin(골드) · ward(방벽 방패) · seal(결계 유지비 밀랍 인장) · whetstone(연마석) · lens(UV 배터리)
--         · drop(정화수) · sun · moon(낮/밤) · guest(남은 손님) · hourglass(새벽까지) · bolt(과부하) · check(완납)
-- 그림은 size 한 변 안에 들어간다 (s = size / 2 = 반지름 단위).

local Draw = require("ui.Draw")

local HudSymbols = {}

local LG = love.graphics
local INK = { 0.04, 0.03, 0.03 }
local WHITE = { 1, 1, 1 }

local function outline(width)
    Draw.set_color(INK)
    LG.setLineWidth(width or 2)
end

local SHAPES = {}

function SHAPES.calendar(s)            -- 일수: 링 두 개로 묶인 양피지 달력 + 붉은 머리띠 + 날짜 칸
    Draw.set_color(INK)
    LG.rectangle("fill", -s * 0.86, -s * 0.74, s * 1.72, s * 1.62, s * 0.2, s * 0.2)
    Draw.set_color({ 0.93, 0.86, 0.68 })
    LG.rectangle("fill", -s * 0.72, -s * 0.6, s * 1.44, s * 1.34, s * 0.12, s * 0.12)
    Draw.set_color({ 0.70, 0.16, 0.12 })
    LG.rectangle("fill", -s * 0.72, -s * 0.6, s * 1.44, s * 0.42, s * 0.12, s * 0.12)
    Draw.set_color(INK, 0.8)
    for row = 0, 1 do
        for col = -1, 1 do
            LG.rectangle("fill", col * s * 0.42 - s * 0.12, s * 0.02 + row * s * 0.36, s * 0.24, s * 0.2)
        end
    end
    for _, dx in ipairs({ -0.4, 0.4 }) do                      -- 황동 링
        Draw.set_color(INK)
        LG.circle("fill", dx * s, -s * 0.74, s * 0.17, 10)
        Draw.set_color({ 0.86, 0.68, 0.32 })
        LG.circle("fill", dx * s, -s * 0.74, s * 0.1, 10)
    end
end

function SHAPES.coin(s)                -- 골드: 테두리 홈 · 새긴 초승달 · 빛 반사
    Draw.set_color(INK)
    LG.circle("fill", 0, 0, s * 0.94, 24)
    Draw.set_color({ 0.78, 0.53, 0.12 })
    LG.circle("fill", 0, 0, s * 0.82, 24)
    Draw.set_color({ 0.98, 0.78, 0.26 })
    LG.circle("fill", -s * 0.05, -s * 0.05, s * 0.68, 24)
    Draw.set_color({ 0.72, 0.48, 0.10 })
    LG.setLineWidth(math.max(1, s * 0.1))
    LG.arc("line", "open", 0, 0, s * 0.42, math.pi * 0.35, math.pi * 1.65, 12)
    Draw.set_color(WHITE, 0.7)
    LG.arc("line", "open", -s * 0.05, -s * 0.05, s * 0.56, math.pi * 1.1, math.pi * 1.45, 6)
end

function SHAPES.ward(s)                -- 방벽: 강철 방패 + 황동 테 + 푸른 결계 룬
    local pts = { 0, -s * 0.92, s * 0.82, -s * 0.6, s * 0.7, s * 0.25, 0, s * 0.95, -s * 0.7, s * 0.25, -s * 0.82, -s * 0.6 }
    Draw.set_color(INK)
    LG.setLineWidth(math.max(2, s * 0.28))
    LG.setLineJoin("bevel")
    LG.polygon("line", pts)
    Draw.set_color({ 0.84, 0.64, 0.30 })
    LG.polygon("fill", pts)
    local inner = {}
    for i = 1, #pts do
        inner[i] = pts[i] * 0.76
    end
    Draw.set_color({ 0.30, 0.34, 0.42 })
    LG.polygon("fill", inner)
    Draw.set_color({ 0.55, 0.88, 1.0 })
    LG.setLineWidth(math.max(1.2, s * 0.13))
    LG.line(0, -s * 0.48, 0, s * 0.5)
    LG.line(-s * 0.3, -s * 0.12, 0, s * 0.12, s * 0.3, -s * 0.12)
end

function SHAPES.seal(s)                -- 결계 유지비: 리본 두 갈래 + 붉은 밀랍 인장 + 결계 표식
    Draw.set_color(INK)
    LG.polygon("fill", -s * 0.5, s * 0.2, -s * 0.15, s * 0.3, -s * 0.4, s * 1.0, -s * 0.62, s * 0.78)
    LG.polygon("fill", s * 0.5, s * 0.2, s * 0.15, s * 0.3, s * 0.4, s * 1.0, s * 0.62, s * 0.78)
    Draw.set_color({ 0.86, 0.68, 0.30 })
    LG.polygon("fill", -s * 0.42, s * 0.28, -s * 0.22, s * 0.34, -s * 0.42, s * 0.86, -s * 0.54, s * 0.74)
    LG.polygon("fill", s * 0.42, s * 0.28, s * 0.22, s * 0.34, s * 0.42, s * 0.86, s * 0.54, s * 0.74)
    Draw.set_color(INK)
    LG.circle("fill", 0, -s * 0.12, s * 0.78, 9)                 -- 9각형이라 밀랍이 고르지 않게 보인다
    Draw.set_color({ 0.62, 0.10, 0.10 })
    LG.circle("fill", 0, -s * 0.12, s * 0.66, 9)
    Draw.set_color({ 0.42, 0.05, 0.06 })
    LG.circle("fill", 0, -s * 0.12, s * 0.44, 18)
    Draw.set_color({ 0.98, 0.62, 0.52 }, 0.9)
    LG.setLineWidth(math.max(1, s * 0.1))
    LG.circle("line", 0, -s * 0.12, s * 0.24, 12)
    LG.line(0, -s * 0.42, 0, s * 0.18)
end

function SHAPES.whetstone(s)           -- 연마석: 두툼한 숫돌 덩이 (밝은 윗면 · 어두운 옆면 · 돌 알갱이) + 반짝임
    local top = { -s * 0.86, -s * 0.12, -s * 0.2, -s * 0.5, s * 0.86, -s * 0.18, s * 0.2, s * 0.2 }
    local body = { -s * 0.86, -s * 0.12, s * 0.2, s * 0.2, s * 0.86, -s * 0.18, s * 0.86, s * 0.3, s * 0.2, s * 0.72,
        -s * 0.86, s * 0.36 }
    Draw.set_color(INK)
    LG.setLineWidth(math.max(2, s * 0.24))
    LG.setLineJoin("bevel")
    LG.polygon("line", body)
    LG.polygon("line", top)
    Draw.set_color({ 0.34, 0.38, 0.46 })
    for _, triangle in ipairs(love.math.triangulate(body)) do
        LG.polygon("fill", triangle)
    end
    Draw.set_color({ 0.62, 0.70, 0.80 })
    LG.polygon("fill", top)
    Draw.set_color(INK, 0.55)
    for _, p in ipairs({ { -0.5, 0.25 }, { -0.1, 0.42 }, { 0.45, 0.3 }, { 0.15, 0.55 } }) do
        LG.circle("fill", p[1] * s, p[2] * s, math.max(0.8, s * 0.06), 5)
    end
    Draw.set_color(WHITE, 0.95)
    LG.setLineWidth(math.max(1, s * 0.1))
    local x, y, r = s * 0.5, -s * 0.62, s * 0.3
    LG.line(x - r, y, x + r, y)
    LG.line(x, y - r, x, y + r)
end

function SHAPES.lens(s, time)          -- UV 배터리: 황동 테 확대경 + 보라 유리(은은한 맥동) + 손잡이
    Draw.set_color(INK)
    LG.setLineWidth(math.max(3, s * 0.42))
    LG.line(s * 0.3, s * 0.3, s * 0.9, s * 0.9)
    Draw.set_color({ 0.46, 0.28, 0.14 })
    LG.setLineWidth(math.max(2, s * 0.24))
    LG.line(s * 0.34, s * 0.34, s * 0.86, s * 0.86)
    Draw.set_color(INK)
    LG.circle("fill", -s * 0.12, -s * 0.12, s * 0.74, 22)
    Draw.set_color({ 0.86, 0.66, 0.30 })
    LG.circle("fill", -s * 0.12, -s * 0.12, s * 0.62, 22)
    local pulse = 0.8 + 0.2 * math.sin((time or 0) * 3)
    Draw.set_color({ 0.42 * pulse, 0.20, 0.78 * pulse })
    LG.circle("fill", -s * 0.12, -s * 0.12, s * 0.46, 22)
    Draw.set_color({ 0.85, 0.65, 1.0 }, 0.85)
    LG.arc("fill", -s * 0.22, -s * 0.22, s * 0.2, math.pi, math.pi * 1.5, 6)
end

function SHAPES.drop(s)                -- 정화수: 물방울 + 안쪽 물결 + 반사
    Draw.set_color(INK)
    LG.circle("fill", 0, s * 0.22, s * 0.72, 20)
    LG.polygon("fill", 0, -s * 0.98, s * 0.66, s * 0.0, -s * 0.66, s * 0.0)
    Draw.set_color({ 0.20, 0.52, 0.86 })
    LG.circle("fill", 0, s * 0.22, s * 0.58, 20)
    LG.polygon("fill", 0, -s * 0.78, s * 0.52, s * 0.04, -s * 0.52, s * 0.04)
    Draw.set_color({ 0.48, 0.82, 1.0 })
    LG.circle("fill", 0, s * 0.32, s * 0.34, 16)
    Draw.set_color(WHITE, 0.85)
    LG.ellipse("fill", -s * 0.22, -s * 0.05, s * 0.1, s * 0.2, 8)
end

function SHAPES.sun(s)
    Draw.set_color({ 1.0, 0.72, 0.26 })
    LG.setLineWidth(math.max(1, s * 0.16))
    for i = 0, 7 do
        local a = i * math.pi / 4
        LG.line(math.cos(a) * s * 0.62, math.sin(a) * s * 0.62, math.cos(a) * s * 0.95, math.sin(a) * s * 0.95)
    end
    Draw.set_color(INK)
    LG.circle("fill", 0, 0, s * 0.55, 16)
    Draw.set_color({ 1.0, 0.80, 0.32 })
    LG.circle("fill", 0, 0, s * 0.43, 16)
end

function SHAPES.moon(s)
    Draw.set_color(INK)
    LG.circle("fill", 0, 0, s * 0.86, 20)
    Draw.set_color({ 0.90, 0.84, 1.0 })
    LG.circle("fill", 0, 0, s * 0.74, 20)
    Draw.set_color({ 0.16, 0.10, 0.24 })
    LG.circle("fill", s * 0.34, -s * 0.22, s * 0.62, 20)
end

function SHAPES.guest(s)               -- 남은 손님: 두건 쓴 모험가 머리 · 어깨
    Draw.set_color(INK)
    LG.circle("fill", 0, -s * 0.28, s * 0.5, 16)
    LG.rectangle("fill", -s * 0.8, s * 0.12, s * 1.6, s * 0.8, s * 0.35, s * 0.35)
    Draw.set_color({ 0.88, 0.74, 0.52 })
    LG.circle("fill", 0, -s * 0.28, s * 0.38, 16)
    LG.rectangle("fill", -s * 0.66, s * 0.24, s * 1.32, s * 0.6, s * 0.28, s * 0.28)
    Draw.set_color({ 0.22, 0.15, 0.10 })
    LG.circle("fill", 0, -s * 0.2, s * 0.22, 12)
end

function SHAPES.hourglass(s)           -- 새벽까지: 나무 틀 모래시계
    Draw.set_color(INK)
    LG.rectangle("fill", -s * 0.66, -s * 0.92, s * 1.32, s * 0.26)
    LG.rectangle("fill", -s * 0.66, s * 0.66, s * 1.32, s * 0.26)
    LG.polygon("fill", -s * 0.55, -s * 0.7, s * 0.55, -s * 0.7, 0, 0)
    LG.polygon("fill", -s * 0.55, s * 0.7, s * 0.55, s * 0.7, 0, 0)
    Draw.set_color({ 0.58, 0.40, 0.24 })
    LG.rectangle("fill", -s * 0.58, -s * 0.86, s * 1.16, s * 0.14)
    LG.rectangle("fill", -s * 0.58, s * 0.72, s * 1.16, s * 0.14)
    Draw.set_color({ 0.98, 0.80, 0.42 })
    LG.polygon("fill", -s * 0.2, -s * 0.36, s * 0.2, -s * 0.36, 0, -s * 0.06)
    LG.polygon("fill", -s * 0.42, s * 0.64, s * 0.42, s * 0.64, 0, s * 0.24)
end

function SHAPES.bolt(s)                -- 과부하: 붉은 주황 번개
    local pts = { s * 0.2, -s * 0.95, -s * 0.55, s * 0.12, -s * 0.02, s * 0.12, -s * 0.22, s * 0.95, s * 0.58, -s * 0.18,
        s * 0.05, -s * 0.18 }
    Draw.set_color(INK)
    LG.setLineWidth(math.max(2, s * 0.25))
    LG.setLineJoin("bevel")
    LG.polygon("line", pts)
    Draw.set_color({ 1.0, 0.48, 0.16 })
    for _, triangle in ipairs(love.math.triangulate(pts)) do
        LG.polygon("fill", triangle)
    end
end

function SHAPES.check(s)               -- 완납: 초록 체크
    outline(math.max(3, s * 0.5))
    LG.line(-s * 0.62, 0, -s * 0.15, s * 0.5, s * 0.7, -s * 0.55)
    Draw.set_color({ 0.46, 0.86, 0.46 })
    LG.setLineWidth(math.max(2, s * 0.28))
    LG.line(-s * 0.62, 0, -s * 0.15, s * 0.5, s * 0.7, -s * 0.55)
end

function HudSymbols.has(name)
    return SHAPES[name] ~= nil
end

-- name 심볼을 (cx, cy) 가운데에 size 크기로 (time = 맥동하는 심볼의 시계)
function HudSymbols.draw(name, cx, cy, size, time)
    local shape = SHAPES[name]
    assert(shape ~= nil, "HudSymbols: unknown symbol '" .. tostring(name) .. "'")
    LG.push("all")
    LG.translate(cx, cy)
    shape(size / 2, time)
    LG.pop()
end

return HudSymbols

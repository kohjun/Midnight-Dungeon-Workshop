-- ui/InkStroke.lua
-- 먹선 붓질 도구 (패치 F — ui/InkBuffs 가 쓴다). 두께가 점마다 다른 리본을 사각형 조각으로 그리고, 먼저 먹색 외곽(굵게) →
-- 그 위에 색 심지를 얹는다. 원 · 글로우 · 가산 혼합 없음.
--   bezier(x0, y0, cx, cy, x1, y1, t0, t1, n) → 점 목록 (2차 베지어의 t0 ~ t1 구간)
--   arc(cx, cy, rx, ry, a0, a1, n)            → 점 목록 (타원 호)
--   taper(n, width, power)                    → 양끝이 뾰족한 두께 목록 (sin(πu)^power)
--   ribbon(points, widths, color, alpha, outline)
--   bracket(points, width, color, alpha, outline) → 꺾인 철제 꺾쇠 (먹 외곽 + 색)

local INK = require("data.ink_vfx")

local InkStroke = {}

local LG = love.graphics

function InkStroke.bezier(x0, y0, cx, cy, x1, y1, t0, t1, n)
    local points = {}
    for i = 0, n do
        local t = t0 + (t1 - t0) * i / n
        local a, b, c = (1 - t) * (1 - t), 2 * (1 - t) * t, t * t
        points[#points + 1] = a * x0 + b * cx + c * x1
        points[#points + 1] = a * y0 + b * cy + c * y1
    end
    return points
end

function InkStroke.arc(cx, cy, rx, ry, a0, a1, n)
    local points = {}
    for i = 0, n do
        local a = a0 + (a1 - a0) * i / n
        points[#points + 1] = cx + math.cos(a) * rx
        points[#points + 1] = cy + math.sin(a) * ry
    end
    return points
end

-- seed 를 주면 붓털처럼 점마다 두께가 조금씩 들쭉날쭉하다 (고정 해시 — 난수 없음)
function InkStroke.taper(n, width, power, seed)
    local widths = {}
    for i = 1, n do
        local u = n > 1 and (i - 1) / (n - 1) or 0.5
        local rough = 1
        if seed ~= nil then
            local v = math.sin(i * 12.9898 + seed * 78.233) * 43758.5453
            rough = 0.78 + 0.4 * (v - math.floor(v))
        end
        widths[i] = width * math.sin(math.pi * u) ^ (power or 0.7) * rough
    end
    return widths
end

local function pass(points, widths, nx, ny, extra)
    local n = #points / 2
    for i = 1, n - 1 do
        local w0, w1 = widths[i] / 2 + extra, widths[i + 1] / 2 + extra
        if w0 > 0.05 or w1 > 0.05 then
            local x0, y0, x1, y1 = points[2 * i - 1], points[2 * i], points[2 * i + 1], points[2 * i + 2]
            LG.polygon("fill", x0 + nx[i] * w0, y0 + ny[i] * w0, x1 + nx[i + 1] * w1, y1 + ny[i + 1] * w1,
                x1 - nx[i + 1] * w1, y1 - ny[i + 1] * w1, x0 - nx[i] * w0, y0 - ny[i] * w0)
        end
    end
end

function InkStroke.ribbon(points, widths, color, alpha, outline)
    local n = #points / 2
    if n < 2 or alpha <= 0 then
        return
    end
    local nx, ny = {}, {}
    for i = 1, n do
        local i0, i1 = math.max(1, i - 1), math.min(n, i + 1)
        local dx, dy = points[2 * i1 - 1] - points[2 * i0 - 1], points[2 * i1] - points[2 * i0]
        local len = math.sqrt(dx * dx + dy * dy)
        if len < 1e-6 then len = 1 end
        nx[i], ny[i] = -dy / len, dx / len
    end
    outline = outline or INK.outline
    if outline > 0 then
        local ink = INK.palette.ink
        LG.setColor(ink[1], ink[2], ink[3], alpha * outline)
        pass(points, widths, nx, ny, INK.outline_px)
    end
    LG.setColor(color[1], color[2], color[3], alpha)
    pass(points, widths, nx, ny, 0)
end

function InkStroke.bracket(points, width, color, alpha, outline)
    LG.setLineJoin("miter")
    outline = outline or INK.outline
    if outline > 0 then
        local ink = INK.palette.ink
        LG.setColor(ink[1], ink[2], ink[3], alpha * outline)
        LG.setLineWidth(width + INK.outline_px * 2)
        LG.line(points)
    end
    LG.setColor(color[1], color[2], color[3], alpha)
    LG.setLineWidth(width)
    LG.line(points)
    LG.setLineWidth(1)
end

return InkStroke

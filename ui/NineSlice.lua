-- ui/NineSlice.lua
-- 9-슬라이스 이미지 렌더러 (ui/UiSkin 이 쓴다): 원본을 여백(left · right · top · bottom)으로 3x3 조각을 내 모서리는 그대로,
-- 위아래 변은 가로로, 좌우 변은 세로로 늘리고, 가운데는 양쪽으로 늘려 (x, y, w, h)를 채운다. top · bottom 이 0 이면 가로 3-슬라이스.
-- 칸이 여백보다 작으면 모서리를 비율대로 줄인다(겹치지 않게). 쿼드는 이미지 · 여백마다 한 번 만들어 둔다.
--   NineSlice.draw(image, x, y, w, h, insets, scale) — 색 · 투명도는 호출하는 쪽의 setColor 를 따른다
--   NineSlice.clear() — 쿼드 캐시 비우기 (스킨 다시 읽기)

local NineSlice = {}

local LG = love.graphics
local _quads = setmetatable({}, { __mode = "k" })     -- image -> 여백 키 -> 쿼드 9개

local function cuts(size, a, b)
    a, b = math.max(0, math.min(a, size)), math.max(0, math.min(b, size))
    if a + b > size then
        local k = size / (a + b)
        a, b = math.floor(a * k), size - math.floor(a * k)
    end
    return { 0, a, size - b, size }
end

local function quads(image, insets)
    local iw, ih = image:getDimensions()
    local key = string.format("%d:%d:%d:%d", insets.left or 0, insets.right or 0, insets.top or 0, insets.bottom or 0)
    local by_image = _quads[image]
    if by_image == nil then
        by_image = {}
        _quads[image] = by_image
    end
    local cached = by_image[key]
    if cached ~= nil then
        return cached
    end
    local xs, ys = cuts(iw, insets.left or 0, insets.right or 0), cuts(ih, insets.top or 0, insets.bottom or 0)
    cached = { xs = xs, ys = ys, cells = {} }
    for row = 1, 3 do
        for col = 1, 3 do
            local sw, sh = xs[col + 1] - xs[col], ys[row + 1] - ys[row]
            if sw > 0 and sh > 0 then
                cached.cells[#cached.cells + 1] = { row = row, col = col, sw = sw, sh = sh,
                    quad = LG.newQuad(xs[col], ys[row], sw, sh, iw, ih) }
            end
        end
    end
    by_image[key] = cached
    return cached
end

-- 화면 쪽 경계: 모서리 크기(원본 × scale)를 칸에 맞게 줄인 3구간
local function spans(origin, size, first, last)
    if first + last > size then
        local k = size / math.max(1, first + last)
        first, last = first * k, last * k
    end
    return { origin, origin + first, origin + size - last, origin + size }
end

function NineSlice.draw(image, x, y, w, h, insets, scale)
    if w <= 0 or h <= 0 then
        return
    end
    scale = scale or 1
    local q = quads(image, insets)
    local xs = spans(x, w, (q.xs[2] - q.xs[1]) * scale, (q.xs[4] - q.xs[3]) * scale)
    local ys = spans(y, h, (q.ys[2] - q.ys[1]) * scale, (q.ys[4] - q.ys[3]) * scale)
    for _, cell in ipairs(q.cells) do
        local dw, dh = xs[cell.col + 1] - xs[cell.col], ys[cell.row + 1] - ys[cell.row]
        if dw > 0 and dh > 0 then
            LG.draw(image, cell.quad, xs[cell.col], ys[cell.row], 0, dw / cell.sw, dh / cell.sh)
        end
    end
end

function NineSlice.clear()
    _quads = setmetatable({}, { __mode = "k" })
end

return NineSlice

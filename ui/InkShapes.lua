-- ui/InkShapes.lua
-- 먹선 VFX 텍스처 6종의 폴백 생성기 (ui/InkTextures 가 PNG 가 없을 때 부른다 — 수치 data/ink_vfx.lua).
-- 모두 단단한 경계: 각 픽셀을 2x2 표본으로 '안인가'만 묻고 그 몫을 알파로 쓴다 (가장자리 1px 만 부드럽고, 가우시안 · 원형 그라데이션 없음).
-- 색은 흰 마스크(호출 측이 색을 곱한다)에 마른 붓 · 목판 결 · 금속 면의 회색 결(tone)만 넣는다.
-- 난수 없이 고정 해시로 모양을 정해 매번 같은 그림이 나온다.
--   InkShapes.build(id, size) → ImageData | nil

local InkShapes = {}

local TAU = math.pi * 2
local SAMPLES = { { -0.25, -0.25 }, { 0.25, -0.25 }, { -0.25, 0.25 }, { 0.25, 0.25 } }

local function hash(i, seed)
    local v = math.sin(i * 12.9898 + (seed or 0) * 78.233) * 43758.5453
    return v - math.floor(v)
end

local function wrap(a)
    return (a + math.pi) % TAU - math.pi
end

local function in_poly(x, y, poly)
    local inside, n = false, #poly
    local j = n - 1
    for i = 1, n, 2 do
        local xi, yi, xj, yj = poly[i], poly[i + 1], poly[j], poly[j + 1]
        if (yi > y) ~= (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi) + xi then
            inside = not inside
        end
        j = i
    end
    return inside
end

local SHAPES = {}

-- 날카롭고 불규칙한 각진 파편: +x 가 뾰족한 앞 · 위아래 두 면(금속 면 결) · 가운데 금 한 줄
local SHARD = { 0.96, 0.03, 0.42, -0.24, 0.12, -0.36, -0.30, -0.22, -0.74, -0.44, -0.92, 0.02, -0.62, 0.30, -0.20, 0.26,
    0.18, 0.34, 0.46, 0.14 }
SHAPES.ink_shard = {
    inside = function(x, y) return in_poly(x, y, SHARD) end,
    tone = function(x, y)
        if math.abs(y - 0.18 * x + 0.02) < 0.035 then return 0.55 end      -- 금 (꺾인 결)
        return y < 0.18 * x - 0.02 and 1 or 0.8                             -- 위 면 밝게 · 아래 면 어둡게
    end,
}

-- 거친 붓끝 잉크 얼룩: 들쭉날쭉한 테두리 + 뾰족한 붓털 가시 + 떨어진 비말 세 점
local DROPS = { { 0.78, -0.42, 0.09 }, { -0.70, 0.58, 0.07 }, { 0.36, 0.80, 0.06 } }
SHAPES.ink_blot = {
    inside = function(x, y)
        local r, a = math.sqrt(x * x + y * y), math.atan2(y, x)
        local edge = 0.56 + 0.09 * math.sin(a * 3 + 0.7) + 0.06 * math.sin(a * 5 + 2.1) + 0.04 * math.sin(a * 11 + 1.3)
        for k = 1, 6 do                                                       -- 붓털 가시 (삼각 단면 — 끝이 뾰족하다)
            local d = math.abs(wrap(a - k * 1.07 - 0.4)) / 0.13
            if d < 1 then edge = math.max(edge, (0.56 + 0.34 * hash(k, 3)) * (1 - d) + edge * d) end
        end
        if r <= edge then return true end
        for _, drop in ipairs(DROPS) do
            local dx, dy = x - drop[1], y - drop[2]
            if dx * dx + dy * dy <= drop[3] * drop[3] then return true end
        end
        return false
    end,
    tone = function(x, y) return hash(math.floor((x + 1) * 9) + math.floor((y + 1) * 9) * 31, 5) < 0.18 and 0.82 or 1 end,
}

-- 양끝이 뾰족하게 가늘어지는 붓터치 호: 위쪽 반원 (왼 → 오른쪽), 두께 = sin(πt) — 끝으로 갈수록 눌러 굵어졌다가 뾰족하게 빠진다 ·
-- 가장자리 붓털 · 마른 붓 결
SHAPES.brush_arc = {
    inside = function(x, y)
        local cy, R = 0.24, 0.7
        local d, a = math.sqrt(x * x + (y - cy) ^ 2), math.atan2(y - cy, x)
        if a > 0.08 then return false end
        local t = (a + math.pi) / (math.pi + 0.08)
        local h = 0.115 * math.sin(math.pi * t) ^ 0.55 * (0.55 + 0.7 * t) * (0.86 + 0.14 * hash(math.floor(t * 44), 7))
        return math.abs(d - R) <= h
    end,
    tone = function(x, y)
        local d = math.sqrt(x * x + (y - 0.24) ^ 2)
        local band = math.floor((d - 0.55) * 40)
        return hash(band, 11) < 0.3 and 0.62 or 1                            -- 마른 붓 결 (호를 따라 흐린 줄)
    end,
}

-- 만화식 방사 타격 균열: 길이가 다른 가시 9개(삼각 단면) + 들쭉날쭉한 가운데
SHAPES.impact_cross = {
    inside = function(x, y)
        local r, a = math.sqrt(x * x + y * y), math.atan2(y, x)
        if r <= 0.17 + 0.05 * math.sin(a * 7 + 0.5) then return true end
        for k = 1, 9 do
            local main = k % 2 == 1
            local ak = k * TAU / 9 + (hash(k, 13) - 0.5) * 0.35
            local width = main and 0.2 or 0.12
            local d = math.abs(wrap(a - ak)) / width
            local length = main and (0.78 + 0.2 * hash(k, 17)) or (0.45 + 0.2 * hash(k, 19))
            if d < 1 and r <= length * (1 - d) then return true end
        end
        return false
    end,
}

-- 각진 목판화풍 연기 덩어리: 불규칙 다각형 다섯 개의 합 + 비스듬한 판 결
local PUFFS = {}
for p = 1, 5 do
    local a0 = p * TAU / 5 + 0.3
    local cx, cy, rad = math.cos(a0) * 0.34, math.sin(a0) * 0.26 - 0.04, 0.34 + 0.12 * hash(p, 23)
    local poly = {}
    for v = 1, 7 do
        local a = v * TAU / 7 + hash(p * 7 + v, 29) * 0.4
        local rr = rad * (0.72 + 0.32 * hash(p * 7 + v, 31))
        poly[#poly + 1], poly[#poly + 2] = cx + math.cos(a) * rr, cy + math.sin(a) * rr * 0.86
    end
    PUFFS[p] = poly
end
SHAPES.rough_smoke = {
    inside = function(x, y)
        for _, poly in ipairs(PUFFS) do
            if in_poly(x, y, poly) then return true end
        end
        return false
    end,
    tone = function(x, y)
        local groove = (x * 0.7 + y) * 6
        return (groove - math.floor(groove)) < 0.16 and 0.68 or 1           -- 목판 끌 자국
    end,
}

-- 손그림 원형 결계 문양: 굵기가 들쭉날쭉한 바깥 고리(붓이 끊긴 틈) + 끊긴 안쪽 고리 + 룬 눈금 8개 + 가운데 삼각
local TRI = { 0, -0.3, 0.26, 0.15, -0.26, 0.15 }
local TRI_IN = { 0, -0.2, 0.17, 0.1, -0.17, 0.1 }
SHAPES.ink_sigil = {
    inside = function(x, y)
        local r, a = math.sqrt(x * x + y * y), math.atan2(y, x)
        local h = 0.065 + 0.035 * math.sin(a * 3 + 1) + 0.02 * math.sin(a * 7)
        if math.abs(r - 0.8) <= h and hash(math.floor((a + math.pi) * 3.2), 37) > 0.1 then return true end
        if math.abs(r - 0.54) <= 0.03 and math.sin(a * 3) > -0.55 then return true end
        for k = 1, 8 do
            local ak = k * TAU / 8 + 0.2
            if math.abs(wrap(a - ak)) * r < 0.028 and r > 0.58 and r < 0.72 then return true end
        end
        return in_poly(x, y, TRI) and not in_poly(x, y, TRI_IN)
    end,
}

function InkShapes.ids()
    local ids = {}
    for id in pairs(SHAPES) do ids[#ids + 1] = id end
    table.sort(ids)
    return ids
end

function InkShapes.build(id, size)
    local shape = SHAPES[id]
    if shape == nil or love.image == nil or love.image.newImageData == nil then
        return nil
    end
    local ok, data = pcall(love.image.newImageData, size, size)
    if not ok then
        return nil
    end
    local half = size / 2
    data:mapPixel(function(px, py)
        local hits = 0
        for _, s in ipairs(SAMPLES) do
            if shape.inside((px + 0.5 + s[1] - half) / half, (py + 0.5 + s[2] - half) / half) then
                hits = hits + 1
            end
        end
        if hits == 0 then
            return 1, 1, 1, 0
        end
        local v = shape.tone and shape.tone((px + 0.5 - half) / half, (py + 0.5 - half) / half) or 1
        return v, v, v, hits / #SAMPLES
    end)
    return data
end

return InkShapes

-- ui/ParticleBrushes.lua
-- 회화풍 프로시저럴 파티클 브러시 텍스처 캐시 (외부 PNG 없음 — --missing-assets 에서도 동일하게 동작).
--   glow  : 부드러운 가우시안 광원 (Draw.glow · 마력 불티 · 먼지)
--   spark : 진행 방향으로 뻗는 백열 불티 궤적 (강화 · 타격 · 클릭 스파크)
--   smoke : 구름/먹번짐 질감의 부드러운 연기 입자 (강화 실패 · 넉백 · 과부하 증기)
--   shard : 마름모 결정 조각 (서리 · 금화 반짝임 · 각성 · 클릭 글린트)
--   ink   : 유기적인 검은 먹물 방울 (저주 · UV 적발 낙인 · 다크 판타지 타격)

local ParticleBrushes = {}

local LG = love.graphics
local SIZE = 64
local HALF = SIZE / 2
local NAMES = { "glow", "spark", "smoke", "shard", "ink" }

local _cache = {}
local _disabled = false

local function clamp(v, lo, hi)
    return math.max(lo, math.min(hi, v))
end

local function smoothstep(e0, e1, x)
    local t = clamp((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)
end

local GENERATORS = {}

function GENERATORS.glow(nx, ny)
    local d = math.sqrt(nx * nx + ny * ny)
    if d >= 1 then
        return 1, 1, 1, 0
    end
    local edge = 1 - smoothstep(0.68, 1.0, d)
    local core = math.exp(-d * d * 4.4)
    local hot = math.exp(-d * d * 16.0) * 0.35
    return 1, 1, 1, clamp((core + hot) * edge, 0, 1)
end

function GENERATORS.spark(nx, ny)
    -- +x 가 진행 방향 앞머리(둥글고 밝음), -x 가 길게 가늘어지는 꼬리
    local taper = nx < 0 and (1 - clamp(-nx, 0, 1) * 0.72) or (1 - clamp(nx, 0, 1) * 0.35)
    local ax = (nx - 0.16) / 0.82
    local ay = ny / math.max(0.08, 0.24 * taper)
    local d = math.sqrt(ax * ax + ay * ay)
    if d >= 1 then
        return 1, 1, 1, 0
    end
    local body = math.exp(-d * d * 3.0) * (1 - smoothstep(0.7, 1.0, d))
    local head = math.exp(-((nx - 0.32) ^ 2 * 10 + ny ^ 2 * 26)) * 0.55
    return 1, 1, 1, clamp(body + head, 0, 1)
end

function GENERATORS.smoke(nx, ny)
    local r = math.sqrt(nx * nx + ny * ny)
    if r >= 1 then
        return 1, 1, 1, 0
    end
    local a = math.atan2(ny, nx)
    local lobe = 0.80 + 0.11 * math.sin(a * 3 + 0.4) + 0.07 * math.cos(a * 5 - 1.1) + 0.04 * math.sin(a * 2 + 2.0)
    local d = r / lobe
    local wisp = 0.88 + 0.12 * math.sin(nx * 5.2 + ny * 3.7) * math.cos(ny * 4.8 - nx * 2.9)
    local alpha = (1 - smoothstep(0.15, 1.0, d)) * (1 - smoothstep(0.72, 1.0, r)) * wisp
    return 1, 1, 1, clamp(alpha * 0.88, 0, 1)
end

function GENERATORS.shard(nx, ny)
    -- 4각 별빛·결정: 안쪽은 단단하고 꼭짓점으로 날카롭게 뻗는다
    local ax, ay = math.abs(nx), math.abs(ny)
    local diamond = (ax ^ 0.82) + (ay ^ 0.82)
    local star = math.min(1, math.sqrt((ax * 2.6) ^ 2 + (ay * 0.9) ^ 2))
    local star2 = math.min(1, math.sqrt((ax * 0.9) ^ 2 + (ay * 2.6) ^ 2))
    local rays = (1 - smoothstep(0.45, 1.0, math.min(star, star2))) * 0.72
    local gem = 1 - smoothstep(0.55, 0.92, diamond)
    return 1, 1, 1, clamp(math.max(gem, rays), 0, 1)
end

function GENERATORS.ink(nx, ny)
    local r = math.sqrt(nx * nx + ny * ny)
    if r >= 1 then
        return 1, 1, 1, 0
    end
    local a = math.atan2(ny, nx)
    local edge = 0.76 + 0.13 * math.sin(a * 3 + 0.9) + 0.08 * math.cos(a * 4 - 0.6) + 0.05 * math.sin(a * 7 + 1.4)
    local alpha = 1 - smoothstep(edge - 0.12, edge + 0.02, r)
    return 1, 1, 1, clamp(alpha, 0, 1)
end

local function build(name)
    local gen = GENERATORS[name]
    if gen == nil or love.image == nil or love.image.newImageData == nil then
        return false
    end
    local ok, data = pcall(love.image.newImageData, SIZE, SIZE)
    if not ok then
        return false
    end
    data:mapPixel(function(x, y)
        local nx = (x + 0.5 - HALF) / HALF
        local ny = (y + 0.5 - HALF) / HALF
        return gen(nx, ny)
    end)
    local ok_img, img = pcall(LG.newImage, data)
    if not ok_img then
        return false
    end
    img:setFilter("linear", "linear")
    return img
end

function ParticleBrushes.get(name)
    if _disabled then
        return nil
    end
    local cached = _cache[name]
    if cached == nil then
        cached = build(name)
        _cache[name] = cached
    end
    return cached or nil
end

function ParticleBrushes.names()
    return NAMES
end

function ParticleBrushes.size()
    return SIZE
end

-- 스모크 테스트용: 브러시 비활성화(도형 폴백 검증)
function ParticleBrushes.set_enabled(on)
    _disabled = not on
end

return ParticleBrushes

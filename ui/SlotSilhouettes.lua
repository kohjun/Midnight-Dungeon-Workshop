-- ui/SlotSilhouettes.lua
-- 빈 장비 칸의 부위별 실루엣 아이콘 (주인공 장비창 — ui/HeroEquipView). 규칙 없음, 그리기 전용.
--   부위(weapon · helmet · chest · boots)마다 단순한 한 덩어리 도형을 한 번만 불투명하게 캐시 캔버스에 그리고(눈 틈 · 목둘레 ·
--   솔기 같은 홈은 스텐실로 파낸다), 그 캔버스를 낮은 채도의 먹빛으로 칸 가운데에 찍는다 — 겹친 반투명 도형이 덧칠되며 생기던
--   얼룩 · 잘린 조각이 없고, 그릴 때는 스텐실이 필요 없다. 1px 아래로 어두운 판을 먼저 찍어 금속판에 새긴 듯한 음각으로 보인다.
--   SlotSilhouettes.draw(slot, x, y, w, h, alpha) — 칸 사각형 안쪽 여백(fill 비율)을 두고 가운데 정렬

local SlotSilhouettes = {}

local LG = love.graphics
local RES = 128                              -- 캐시 캔버스 한 변 (화면에는 줄여 그린다 — HiDPI 에서도 매끈하게)
local FILL = 0.64                            -- 칸 한 변 대비 실루엣 크기
local TONE = { 0.58, 0.53, 0.46 }            -- 낮은 채도의 바랜 황동 · 양피지 톤
local TONE_ALPHA = 0.42
local SHADE = { 0.0, 0.0, 0.0 }
local SHADE_ALPHA = 0.42

local _cache = {}

local function triangles(points)
    for _, tri in ipairs(love.math.triangulate(points)) do
        LG.polygon("fill", tri)
    end
end

local BOOT = { -0.13, -0.4, 0.09, -0.4, 0.09, 0.1, 0.3, 0.2, 0.32, 0.34, -0.15, 0.34 }   -- 장화 한 짝 (발끝이 오른쪽)

-- 단위 좌표(-0.5 ~ 0.5, y 아래로) — body = 채울 도형, holes = 파낼 홈 (각각 push / pop 안에서 부른다)
local SHAPES = {
    weapon = {
        body = function()
            LG.rotate(math.pi / 4)
            LG.polygon("fill", 0, -0.6, 0.09, -0.46, 0.09, 0.14, -0.09, 0.14, -0.09, -0.46)   -- 칼날
            LG.rectangle("fill", -0.25, 0.12, 0.5, 0.1, 0.04, 0.04)                           -- 코등이
            LG.rectangle("fill", -0.05, 0.21, 0.1, 0.21)                                      -- 손잡이
            LG.circle("fill", 0, 0.47, 0.085, 24)                                             -- 폼멜
        end,
        holes = function()
            LG.rotate(math.pi / 4)
            LG.rectangle("fill", -0.1, 0.105, 0.2, 0.012)                                     -- 칼날과 코등이 사이 틈
        end,
    },
    helmet = {
        body = function()
            LG.arc("fill", 0, -0.04, 0.36, math.pi, 2 * math.pi, 32)                          -- 투구 정수리
            triangles({ -0.36, -0.05, 0.36, -0.05, 0.33, 0.3, 0.12, 0.42, -0.12, 0.42, -0.33, 0.3 })
        end,
        holes = function()
            LG.rectangle("fill", -0.27, 0.06, 0.21, 0.06)                                     -- 눈 틈 (가운데 코 가리개는 남긴다)
            LG.rectangle("fill", 0.06, 0.06, 0.21, 0.06)
            LG.rectangle("fill", -0.012, -0.36, 0.024, 0.18)                                  -- 정수리 능선
        end,
    },
    chest = {
        body = function()
            triangles({ -0.44, -0.3, -0.2, -0.4, -0.1, -0.3, 0.1, -0.3, 0.2, -0.4, 0.44, -0.3, 0.4, -0.04,
                0.29, -0.02, 0.27, 0.36, 0, 0.45, -0.27, 0.36, -0.29, -0.02, -0.4, -0.04 })
        end,
        holes = function()
            LG.circle("fill", 0, -0.33, 0.11, 24)                                             -- 목둘레
            LG.rectangle("fill", -0.012, -0.16, 0.024, 0.5)                                   -- 가운데 솔기
            LG.rectangle("fill", -0.22, 0.08, 0.44, 0.022)                                    -- 허리띠 선
        end,
    },
    boots = {
        body = function()
            LG.translate(-0.085, 0.03)                                                        -- 장화 한 짝을 칸 가운데로
            triangles(BOOT)
        end,
        holes = function()
            LG.translate(-0.085, 0.03)
            LG.rectangle("fill", -0.13, -0.31, 0.22, 0.04)                                    -- 목 띠
            LG.rectangle("fill", -0.15, 0.25, 0.47, 0.035)                                    -- 밑창 선
        end,
    },
}
SlotSilhouettes.SLOTS = { "weapon", "helmet", "chest", "boots" }

-- 부위 실루엣 캐시 캔버스 (흰색 · 불투명 — 그릴 때 색을 곱한다). 만들 수 없으면 nil
local function canvas(slot)
    if _cache[slot] ~= nil then
        return _cache[slot] or nil
    end
    local shape = SHAPES[slot]
    if shape == nil then
        return nil
    end
    local ok, result = pcall(function()
        local made, c = pcall(LG.newCanvas, RES, RES, { mipmaps = "auto" })   -- 작게 줄여 그려도 계단 · 번짐이 덜하게
        if made then
            c:setMipmapFilter("linear")
        else
            c = LG.newCanvas(RES, RES)
        end
        LG.push("all")
        LG.setCanvas({ c, stencil = true })
        LG.setScissor()
        LG.clear(0, 0, 0, 0)
        LG.origin()
        LG.translate(RES / 2, RES / 2)
        LG.scale(RES * 0.9)
        LG.stencil(function() LG.push(); shape.holes(); LG.pop() end, "replace", 1)   -- stencil 은 변환을 되돌리지 않는다
        LG.setStencilTest("equal", 0)
        LG.setColor(1, 1, 1, 1)
        LG.push()
        shape.body()
        LG.pop()
        LG.pop()
        return c
    end)
    _cache[slot] = ok and result or false
    return ok and result or nil
end

function SlotSilhouettes.has(slot)
    return canvas(slot) ~= nil
end

function SlotSilhouettes.draw(slot, x, y, w, h, alpha)
    local c = canvas(slot)
    if c == nil then
        return false
    end
    alpha = alpha or 1
    local size = math.min(w, h) * FILL
    local scale = size / RES
    local cx, cy = x + w / 2 - size / 2, y + h / 2 - size / 2
    LG.setColor(SHADE[1], SHADE[2], SHADE[3], SHADE_ALPHA * alpha)                            -- 음각 그늘 (1px 아래 · 오른쪽)
    LG.draw(c, cx + 1, cy + 1, 0, scale, scale)
    LG.setColor(TONE[1], TONE[2], TONE[3], TONE_ALPHA * alpha)
    LG.draw(c, cx, cy, 0, scale, scale)
    return true
end

-- 스모크 · 언어 전환과 무관 — 캐시 비우기 (창 모드 전환으로 캔버스를 잃었을 때 등)
function SlotSilhouettes.reset()
    _cache = {}
end

return SlotSilhouettes

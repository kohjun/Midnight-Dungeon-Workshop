-- ui/LightBeam.lua
-- 솟는 빛기둥 한 개 그리기 (ui/Effects:beam 이 수명을 관리한다 — 감정 전설 등급 판명 같은 큰 순간).
-- 가운데가 밝고 양옆 · 위로 갈수록 흐려지는 메시. 처음 0.2 동안 폭이 펴지고, 남은 수명 동안 가늘어지며 흐려진다.
-- 메시를 만들 수 없으면 겹친 사각형 폴백.

local Draw = require("ui.Draw")

local LightBeam = {}

local LG = love.graphics
local _mesh, _tried = nil, false

-- 단위 메시: x -1 ~ 1 (가운데 밝음, 양옆 투명), y 0(바닥 — 옅게) → -0.16(가장 밝음) → -1(위 — 투명)
local ROWS = { { 0, 0.15 }, { -0.16, 1 }, { -1, 0 } }
local function mesh()
    if not _tried then
        _tried = true
        local vertices = {}
        for _, row in ipairs(ROWS) do
            for _, x in ipairs({ -1, 0, 1 }) do
                vertices[#vertices + 1] = { x, row[1], 0, 0, 1, 1, 1, x == 0 and row[2] or 0 }
            end
        end
        local ok, made = pcall(LG.newMesh, vertices, "triangles", "static")
        if ok then          -- 줄 둘 × 왼쪽 · 오른쪽 사각형 (삼각형 둘씩)
            made:setVertexMap(1, 2, 5, 1, 5, 4, 2, 3, 6, 2, 6, 5, 4, 5, 8, 4, 8, 7, 5, 6, 9, 5, 9, 8)
            _mesh = made
        end
    end
    return _mesh
end

-- beam = { x, y(바닥), w, h, color, life, max_life }
function LightBeam.draw(beam)
    local t = 1 - beam.life / beam.max_life
    local open = math.sin(math.min(1, t / 0.2) * math.pi / 2)
    local width = beam.w * open * (1 - 0.45 * t)
    local alpha = (1 - t) ^ 1.4
    local unit = mesh()
    if unit ~= nil then
        Draw.set_color(beam.color, alpha)
        LG.draw(unit, beam.x, beam.y, 0, width / 2, beam.h)
        Draw.set_color({ 1, 1, 1 }, alpha * 0.8)          -- 가운데 흰 심
        LG.draw(unit, beam.x, beam.y, 0, width / 7, beam.h * 0.92)
        return
    end
    for k = 1, 4 do                                        -- 폴백: 가늘어지는 겹 사각형
        local w = width * (1 - (k - 1) * 0.22)
        Draw.set_color(beam.color, alpha * 0.22)
        LG.rectangle("fill", beam.x - w / 2, beam.y - beam.h, w, beam.h)
    end
end

return LightBeam

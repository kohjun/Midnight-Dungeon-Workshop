-- ui/CursorFx.lua
-- 커서 클릭 · 고속 이동 먹선 연출 (ui/CursorManager 가 소유 · 호출, 창 좌표 최상위 층에 그린다).
-- 패치 F: 반투명 동심원 파동 · 둥근 글로우 · 가산 불티를 걷어 내고 먹선 그래픽노블 화풍으로 —
--   클릭 시: 0.18~0.26초 안에 사라지는 작은 붓터치 반원 1 + 황동 · 먹 외곽 각진 금속 파편 4~6 + 미세 먼지 2
--            (ui/InkRecipes.cursor_click — 상태 색: 망치 · 호버 = 황동 · 감정 = 남보라 · 거미줄 절단 = 강철)
--   고속 이동 시: 드래그 · UV 감정 · 거미줄 절단 상태에서 작은 먹선 파편이 흩날린다.
-- ripple_count() = 붓터치 호 수 · particle_count() = 파편 · 먼지 수. 난수는 core/RNG("fx") 스트림만 쓴다.

local RNG = require("core.RNG")
local InkFx = require("ui.InkFx")
local InkRecipes = require("ui.InkRecipes")
local INK = require("data.ink_vfx")
local UI = require("data.ui")

local CursorFx = {}

local TWO_PI = math.pi * 2
local GOLDEN_TURN = 2.39996
local TRAIL_SPEED = 420
local TRAIL_STATES = { grabbing = true, appraise = true, web_cut = true }
local P = INK.palette
local STATE_COLOR = { appraise = P.indigo, web_cut = P.steel, grab = P.brass, grabbing = P.brass }

local _ink = InkFx(RNG.stream("fx"))
local _turn = 0
local _trail_acc = 0

local function color_for(name, ripple)
    return STATE_COLOR[name] or (ripple and ripple.color) or P.brass
end

-- name: 커서 상태 · ripple: data/cursors 의 파동 색(상태 색 폴백) · is_hammer: 망치 커서
function CursorFx.spawn_click(x, y, name, ripple, is_hammer)
    _turn = _turn + GOLDEN_TURN
    local tilt = (_turn % 1) - 0.5                                    -- 호 방향을 매번 조금씩 다르게 (-0.5 ~ 0.5 라디안)
    InkRecipes.cursor_click(_ink, x, y, { color = is_hammer and P.brass or color_for(name, ripple), turn = tilt })
end

-- 고속 이동 먹선 파편: 드래그 · UV 감정 · 거미줄 절단 상태에서 포인터가 빠르게 움직일 때만
function CursorFx.emit_trail(x, y, speed, name, dt)
    if not TRAIL_STATES[name] or speed < TRAIL_SPEED then
        _trail_acc = 0
        return
    end
    local density = (UI.fx and UI.fx.particle_density or 1) * INK.density
    _trail_acc = _trail_acc + dt * math.min(24, (speed - TRAIL_SPEED) * 0.028) * density
    local rng = _ink.rng
    while _trail_acc >= 1 do
        _trail_acc = _trail_acc - 1
        local angle = rng:float(0, TWO_PI)
        _ink:bit("ink_shard", x + rng:float(-3, 3), y + rng:float(-3, 3), { angle = angle, speed = 20, size = rng:float(4, 6),
            aspect = 0.5, color = color_for(name), raw = true, alpha = 0.7, outline = 0.6, life = rng:float(0.16, 0.26),
            gravity = 60, drag = 4, spin = rng:float(-6, 6) })
    end
end

function CursorFx.update(dt)
    _ink:update(dt)
end

function CursorFx.draw()
    _ink:draw()
end

function CursorFx.ripple_count() return _ink:stamp_count() end
function CursorFx.particle_count() return _ink:bit_count() end

function CursorFx.clear()
    _ink:clear()
    _trail_acc = 0
end

return CursorFx

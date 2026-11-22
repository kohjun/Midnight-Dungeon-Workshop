-- systems/PortalPhysics.lua
-- 포탈 결투장의 2.5D 바닥 기하 (순수 함수 — 수치 data/portal_combat.lua 의 arena, 화면 크기 data/layout.lua 의 screen).
-- 좌표는 논리 화면 픽셀이고, 모든 몸체의 위치 (x, y) 는 "발끝" — y 가 클수록 화면 앞쪽(깊이)이다.
--   bounds()            : 이동 가능한 바닥 x1, y1, x2, y2 (화면 X 6%~94% · Y 54%~88%)
--   clamp(x, y)         : 바닥 안으로 자른 좌표
--   depth_ok(ya, yb, d) : Y 깊이 차가 허용치(기본 arena.depth = 44px) 안인지 — 벨트 스크롤의 "같은 줄" 판정
--   overlap(xa, wa, xb, wb) : X 히트박스(가운데 x, 폭 w) 겹침
--   hits_box(...)       : X 겹침 + Y 깊이 — 근접 타격 · 돌진 · 투사체 판정은 모두 이것을 쓴다
--   in_ellipse(x, y, cx, cy, r) : 원형 장판(바닥에 납작하게 깔린 타원, 세로 = r × squash) 안인지
--   in_lane(y, lane_y, half)    : 가로 레인(띠) 안인지
--   direction(dx, dy)   : 정규화한 방향 (0 이면 0, 0)

local PORTAL = require("data.portal_combat")
local LAYOUT = require("data.layout")

local PortalPhysics = {}

local ARENA = PORTAL.arena
local W, H = LAYOUT.screen.w, LAYOUT.screen.h
local X1, X2 = ARENA.bounds.x1 * W, ARENA.bounds.x2 * W
local Y1, Y2 = ARENA.bounds.y1 * H, ARENA.bounds.y2 * H

PortalPhysics.DEPTH = ARENA.depth
PortalPhysics.SQUASH = ARENA.squash

function PortalPhysics.bounds()
    return X1, Y1, X2, Y2
end

function PortalPhysics.clamp(x, y)
    return math.max(X1, math.min(X2, x)), math.max(Y1, math.min(Y2, y))
end

-- 화면 비율 좌표 → 바닥 위 픽셀 좌표 (시작 위치 등)
function PortalPhysics.at(fx, fy)
    return PortalPhysics.clamp(fx * W, fy * H)
end

function PortalPhysics.depth_ok(ya, yb, depth)
    return math.abs(ya - yb) <= (depth or ARENA.depth)
end

function PortalPhysics.overlap(xa, wa, xb, wb)
    return math.abs(xa - xb) <= (wa + wb) / 2
end

function PortalPhysics.hits_box(xa, ya, wa, xb, yb, wb, depth)
    return PortalPhysics.overlap(xa, wa, xb, wb) and PortalPhysics.depth_ok(ya, yb, depth)
end

function PortalPhysics.in_ellipse(x, y, cx, cy, r)
    local dx, dy = (x - cx) / r, (y - cy) / (r * ARENA.squash)
    return dx * dx + dy * dy <= 1
end

function PortalPhysics.in_lane(y, lane_y, half)
    return math.abs(y - lane_y) <= half
end

function PortalPhysics.direction(dx, dy)
    local len = math.sqrt(dx * dx + dy * dy)
    if len < 1e-6 then
        return 0, 0
    end
    return dx / len, dy / len
end

-- 앞쪽 사각형(근접 공격 범위): 몸 가운데 x 에서 facing 쪽으로 reach 만큼 — 가운데 x, 폭
function PortalPhysics.front_box(x, facing, reach)
    return x + facing * reach / 2, reach
end

return PortalPhysics

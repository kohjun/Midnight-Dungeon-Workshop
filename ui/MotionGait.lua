-- ui/MotionGait.lua
-- 밤 몬스터의 보행 사이클 (ui/EntityMotion 이 부른다 — 규칙 없음, 수치 data/animations.lua 의 gaits).
-- 걸음은 시계가 아니라 실제로 방벽 쪽으로 움직인 거리로 진행한다: 둔화 · 경직 · 멈춰 선 포격술사 · 방벽에 붙은 마물은 다리도
-- 멈추고(제자리걸음 · 미끄러짐 없음), 넉백으로 뒤로 밀릴 때는 걸음을 세지 않는다. 속도 몫(지금 속도 ÷ 스펙 속도)이 기울기 ·
-- 튀어 오름을 키우고, 그 몫은 부드럽게 따라가 출발 · 멈춤이 툭 끊기지 않는다.
--   advance(state, monster, dt) → 발을 디딘 순간이면 true (heavy · charge 먼지)
--   pose(state, monster, gait, time) → dy, rot, sx, sy (반경 기준 · 방벽 쪽 = 왼쪽이 앞)

local ANIM = require("data.animations")
local RIGS = require("data.monster_rigs")

local MotionGait = {}

local GAITS = ANIM.gaits
local TAU = math.pi * 2

-- 이번 틱 이동을 걸음에 반영한다. 반환: 발을 디딘 순간(한 걸음 끝)인가
function MotionGait.advance(state, monster, gait, dt)
    local spec = GAITS[gait] or GAITS.light
    local last = state.last_x or monster.x
    local moved = math.max(0, last - monster.x)                 -- 방벽 쪽으로 간 거리만 (넉백은 세지 않는다)
    state.last_x = monster.x
    local speed = dt > 0 and moved / dt or 0
    local ratio = math.min(1.5, speed / math.max(1, monster.speed))
    local k = dt > 0 and (1 - math.exp(-dt / math.max(0.01, spec.follow or 0.15))) or 0
    state.speed_ratio = (state.speed_ratio or 0) + (ratio - (state.speed_ratio or 0)) * k
    local before = state.stride or 0
    local rig = RIGS[monster.art_id or monster.type_id]
    local stride = rig and rig.stride or spec.stride or 1.4
    state.stride = before + moved / math.max(1, stride * monster.radius)
    return math.floor(state.stride * 2) ~= math.floor(before * 2)      -- 반 사이클마다 한 발
end

-- 매끄러운 튀어 오름 0 → 1 → 0 (발 디딤 순간 0, 기울기도 0 — |sin| 의 뾰족한 바닥 없음)
local function hop_curve(phase)
    return (1 - math.cos(phase * TAU)) * 0.5
end

function MotionGait.pose(state, monster, gait, time)
    local spec = GAITS[gait] or GAITS.light
    local r = monster.radius
    local go = math.min(1, state.speed_ratio or 0)
    local phase = (state.stride or 0) * 2 % 1                   -- 반 사이클 = 한 발
    if gait == "float" then
        local bob = math.sin(time * spec.speed + (monster.anim or 0)) * spec.bob * r
        return bob, -spec.lean * go, 1, 1
    elseif gait == "heavy" then
        local lift = hop_curve(phase)
        local land = (1 - lift) ^ 6 * spec.squash * go            -- 내려앉는 순간 짓눌림
        return -lift * spec.lift * r * go, -spec.lean * go + 0.025 * math.sin(phase * TAU) * go, 1 + land * 0.7, 1 - land
    elseif gait == "charge" then
        local push = hop_curve(phase)
        return -push * spec.hop * r * go, -spec.lean * go, 1 + push * spec.stretch * go, 1 - push * spec.stretch * 0.5 * go
    end
    local hop = hop_curve(phase)                                 -- light
    local contact = (1 - hop) ^ 8 * spec.contact * go
    return -hop * spec.hop * r * go, -spec.lean * (0.55 + 0.45 * hop) * go, 1 + contact * 0.6, 1 - contact + 0.06 * hop * go
end

return MotionGait

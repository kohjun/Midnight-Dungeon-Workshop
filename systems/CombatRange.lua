-- systems/CombatRange.lua
-- 밤 레인 사거리 규칙 (그리기 없음 — 바닥 표시는 ui/LaneRangeMarker). 수치 data/combat.lua 의 range.
--   사거리 몫 = base(0.5 — 레인 가운데) + [공방 개조] '조준 증폭' range_bonus, max 에서 멈춘다.
--   한계선 x = 방벽 충돌선 + (포탈 아치 중심 − 방벽 충돌선) × 사거리 몫. 이 x 보다 왼쪽(방벽 쪽)에 온 몬스터만
--   진열장 무기(Combat:nearest_monster) · 주인공(LaneHeroAI)이 노리고, 넉백(ImpactEffects)도 이 선 너머로는 밀지 않는다.
--   밤 동안 개조는 바뀌지 않으므로 Combat 이 밤마다 한 번 계산해 combat.range_x 로 들고 있다.

local COMBAT = require("data.combat")
local LAYOUT = require("data.layout")

local CombatRange = {}

local NIGHT = LAYOUT.night
local RANGE = COMBAT.range
CombatRange.WALL_X = NIGHT.wall.x + NIGHT.wall.w
CombatRange.PORTAL_X = NIGHT.portal.x

-- 방벽 충돌선에서 포탈 아치 중심까지 (px)
function CombatRange.span()
    return CombatRange.PORTAL_X - CombatRange.WALL_X
end

-- 공방 개조로 더해진 사거리 몫 (없으면 0)
function CombatRange.bonus(workshop)
    if workshop == nil or workshop.upgrades == nil then
        return 0
    end
    return workshop.upgrades:stat("range_bonus", 0)
end

-- 사거리 몫 0 ~ max (0.5 = 레인 가운데)
function CombatRange.fraction(workshop)
    return math.min(RANGE.max, RANGE.base + CombatRange.bonus(workshop))
end

-- 한계선 x — 이보다 왼쪽에 온 몬스터를 노린다
function CombatRange.limit_x(workshop)
    return CombatRange.WALL_X + CombatRange.span() * CombatRange.fraction(workshop)
end

return CombatRange

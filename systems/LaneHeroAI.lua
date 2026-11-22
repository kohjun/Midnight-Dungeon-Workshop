-- systems/LaneHeroAI.lua
-- 일반 밤 레인의 주인공 자동 요격 — 돌길을 좌우로 달려 근접으로 친다 (systems/HeroCombat 이 소유 · 갱신, 수치 data/hero.lua 의 lane).
--   위치 x(발 중심) · facing(1 = 오른쪽 포탈 쪽, -1 = 왼쪽 방벽 쪽) · moving · target. 몬스터는 주인공을 노리지 않는다.
--   목표 우선순위 (pick):
--     1) 방벽 코앞 위협 — 방벽에서 threat_range 안: 고속 돌격형(role rusher · 이동속도 fast_speed 이상)을 먼저, 같으면 방벽에 가까운 쪽
--     2) 레인 중단~후방에 멈춰 서서 포격하는 포격술사(role artillery, anchored) — 주인공에게 가까운 쪽
--     3) 방벽에 가장 가까운 선두 마물 (탱커 · 선두)
--     목표가 없으면 방벽 앞 대기 지점(home)으로 돌아간다. 조준 구역(포탈 앞 target_margin) 안의 마물만 쫓는다.
--   이동 속도 = speed × 주인공 이동속도 배율(신발) × field_scale. 목표 바로 앞(방벽 쪽)에 서고, 손이 닿으면(reach) in_reach
-- 그리기 없음 (ui/LaneHero 가 x · facing · moving 을 읽어 그린다).

local Class = require("lib.classic")
local HERO = require("data.hero")
local COMBAT = require("data.combat")
local LAYOUT = require("data.layout")

local LaneHeroAI = Class:extend()

local LANE = HERO.lane
local NIGHT = LAYOUT.night
local FIELD_SCALE = NIGHT.field_scale
local WALL_X = NIGHT.wall.x + NIGHT.wall.w
local HOME_X = WALL_X + LANE.home
local MAX_X = NIGHT.lane.x + NIGHT.lane.w - COMBAT.projectiles.target_margin * FIELD_SCALE

function LaneHeroAI.home()
    return HOME_X
end

function LaneHeroAI:new(combat)
    self._combat = combat
    self:reset()
end

function LaneHeroAI:reset()
    self.x, self.facing, self.moving, self.target = HOME_X, 1, false, nil
end

function LaneHeroAI:pick()
    local threat, threat_score = nil, -math.huge
    local gunner, gunner_gap = nil, math.huge
    local front, front_x = nil, math.huge
    for _, monster in ipairs(self._combat.monsters) do
        if not monster.dead and monster.x < MAX_X then
            local gap = monster.x - monster.radius - WALL_X
            if gap <= LANE.threat_range * FIELD_SCALE then
                local fast = (monster.spec.role == "rusher" or monster.speed >= LANE.fast_speed * FIELD_SCALE) and 1e4 or 0
                if fast - gap > threat_score then
                    threat, threat_score = monster, fast - gap
                end
            end
            if monster.spec.role == "artillery" and monster.anchored and math.abs(monster.x - self.x) < gunner_gap then
                gunner, gunner_gap = monster, math.abs(monster.x - self.x)
            end
            if monster.x < front_x then
                front, front_x = monster, monster.x
            end
        end
    end
    return threat or gunner or front
end

-- 한 틱: 목표를 고르고 그쪽으로 달린다. 반환: 목표(또는 nil), 손이 닿는가
function LaneHeroAI:update(dt, stats)
    local target = self:pick()
    self.target = target
    local reach = LANE.reach * FIELD_SCALE
    local goal = HOME_X
    if target ~= nil then
        goal = math.max(HOME_X, math.min(MAX_X, target.x - target.radius - reach * 0.4))
    end
    local dx = goal - self.x
    local step = LANE.speed * FIELD_SCALE * stats.move_speed * dt
    self.moving = math.abs(dx) > 1
    if self.moving then
        self.x = self.x + math.max(-step, math.min(step, dx))
        self.facing = dx > 0 and 1 or -1
    end
    if target == nil then
        return nil, false
    end
    local tx = target.x - self.x
    if math.abs(tx) > 2 then
        self.facing = tx > 0 and 1 or -1
    end
    return target, math.abs(tx) <= target.radius + reach
end

-- 방벽 가까이(guard_range 안) 있어 방벽 피격을 막을 수 있는가
function LaneHeroAI:near_wall()
    return self.x - HOME_X <= LANE.guard_range * FIELD_SCALE
end

return LaneHeroAI

-- systems/LaneHeroAI.lua
-- 일반 밤 레인의 주인공 자동 요격 — 감지 범위 안의 적만 쫓아 근접으로 친다 (systems/HeroCombat 이 소유 · 갱신, 수치 data/hero.lua 의 lane).
--   위치 x(발 중심) · facing(1 = 오른쪽 포탈 쪽, -1 = 왼쪽 방벽 쪽) · moving · target. 몬스터는 주인공을 노리지 않는다.
--   감지 범위: 주인공 x 에서 오른쪽 detect 안의 적 + 주인공보다 왼쪽(방벽 쪽)의 적 전부 — 주인공을 지나쳐 방벽으로 파고드는
--   마물은 거리와 상관없이 범위 안으로 본다. 범위 밖의 적에게는 반응하지 않는다.
--   목표 우선순위 (pick): 1) 주인공보다 방벽 쪽으로 들어온 적 — 고속 돌격형(role rusher · 이동속도 fast_speed 이상) 먼저,
--     같으면 방벽에 가까운 쪽 · 2) 범위 안에 멈춰 서서 포격하는 포격술사(role artillery, anchored) · 3) 범위 안에서 가장 가까운 적.
--   목표가 없으면 그 자리에서 멈춰 기다린다 (공방 문 앞으로 돌아가지 않는다 — 포탈 쪽을 본다). 밤이 시작되면(reset) 공방 문
--   안쪽(door)에서 나와 대기 지점 home 까지 걸어 나온 뒤(exiting — 그동안은 치지 않는다) 싸운다. 공격은 근접뿐(원거리 없음). 이동 속도 = speed × 주인공 이동속도 배율(신발) × field_scale, 목표 바로 앞에 서고 손이 닿으면(reach) in_reach.
--   조준 구역(포탈 앞 target_margin) 밖의 마물은 쫓지 않는다.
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
local DOOR_X = WALL_X + LANE.door                -- 밤이 시작될 때 주인공이 서 있는 공방 문 안쪽
local MAX_X = NIGHT.lane.x + NIGHT.lane.w - COMBAT.projectiles.target_margin * FIELD_SCALE

function LaneHeroAI.home()
    return HOME_X
end

function LaneHeroAI.door()
    return DOOR_X
end

-- 감지 범위 오른쪽 끝까지의 거리 (px, field_scale 반영 — bonus = 공방 개조 '야간 경계'의 detect_bonus)
function LaneHeroAI.detect_range(bonus)
    return (LANE.detect + (bonus or 0)) * FIELD_SCALE
end

function LaneHeroAI:new(combat)
    self._combat = combat
    self:reset()
end

-- 밤 시작: 공방 문 안쪽에서 출발해 대기 지점까지 걸어 나온다
function LaneHeroAI:reset()
    self.x, self.facing, self.moving, self.target, self.exiting = DOOR_X, 1, false, nil, true
end

-- 감지 범위 안인가: 주인공보다 방벽 쪽이면 언제나, 포탈 쪽이면 detect 안
function LaneHeroAI:in_range(monster)
    local gap = (monster.x - monster.radius) - self.x
    local workshop = self._combat._workshop
    return gap <= LaneHeroAI.detect_range(workshop ~= nil and workshop.upgrades:stat("detect_bonus", 0) or 0)
end

function LaneHeroAI:pick()
    local behind, behind_score = nil, -math.huge
    local gunner, gunner_gap = nil, math.huge
    local near, near_gap = nil, math.huge
    for _, monster in ipairs(self._combat.monsters) do
        if not monster.dead and monster.x < MAX_X and self:in_range(monster) then
            local gap = math.abs(monster.x - self.x)
            if monster.x < self.x then                          -- 주인공을 지나쳐 방벽 쪽으로: 빠른 것 먼저, 방벽에 가까운 쪽
                local fast = (monster.spec.role == "rusher" or monster.speed >= LANE.fast_speed * FIELD_SCALE) and 1e4 or 0
                local score = fast - (monster.x - WALL_X)
                if score > behind_score then
                    behind, behind_score = monster, score
                end
            end
            if monster.spec.role == "artillery" and monster.anchored and gap < gunner_gap then
                gunner, gunner_gap = monster, gap
            end
            if gap < near_gap then
                near, near_gap = monster, gap
            end
        end
    end
    return behind or gunner or near
end

-- 한 틱: 범위 안의 목표를 고르고 그쪽으로 달린다 (없으면 제자리). 반환: 목표(또는 nil), 손이 닿는가
function LaneHeroAI:update(dt, stats)
    if self.exiting then                                        -- 공방 문을 나서는 중: 대기 지점까지 걷기만 한다
        local step = LANE.speed * LANE.exit_speed * FIELD_SCALE * stats.move_speed * dt
        self.x, self.moving, self.facing, self.target = math.min(HOME_X, self.x + step), true, 1, nil
        self.exiting = self.x < HOME_X
        self.moving = self.exiting
        return nil, false
    end
    local target = self:pick()
    self.target = target
    if target == nil then
        self.moving, self.facing = false, 1                     -- 처치한 자리에서 멈춰 포탈 쪽을 보며 기다린다
        return nil, false
    end
    local reach = LANE.reach * FIELD_SCALE
    local side = target.x >= self.x and -1 or 1                 -- 지금 있는 쪽에서 다가가 목표 바로 앞에 선다
    local goal = math.max(HOME_X, math.min(MAX_X, target.x + side * (target.radius + reach * 0.4)))
    local dx = goal - self.x
    local step = LANE.speed * FIELD_SCALE * stats.move_speed * dt
    self.moving = math.abs(dx) > 1
    if self.moving then
        self.x = self.x + math.max(-step, math.min(step, dx))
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

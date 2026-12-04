-- systems/LaneHeroAI.lua
-- 일반 밤 레인의 주인공 — 전진하며 근접으로 친다 (systems/HeroCombat 이 소유 · 갱신, 수치 data/hero.lua 의 lane).
--   위치 x(발 중심) · facing(1 = 오른쪽 포탈 쪽, -1 = 왼쪽 방벽 쪽) · moving · mode · target. 몬스터는 주인공을 노리지 않는다.
--   밤이 시작되면(reset) 공방 문 안쪽(door)에서 home 까지 걸어 나온다(mode "exit" — 그동안은 치지 않는다). 그 뒤 매 틱:
--     1) 방벽에 붙어 치고 있는 마물(systems/WallSiege 의 monster.sieging)이 있으면 가장 가까운 것에게 달려 돌아간다 (mode "defend")
--     2) 아니면 앞뒤 engage(+ 공방 개조 '야간 경계' detect_bonus) 안의 가장 가까운 마물에게 다가가 친다 (mode "fight")
--     3) 둘 다 없으면 포탈 쪽으로 천천히 전진한다 (mode "advance", speed × advance — 전선까지, 거기서는 제자리.
--        전선 = 사거리 한계선(systems/CombatRange — 기본 레인 가운데) − front)
--   달리기 = speed × 주인공 이동속도 배율(신발) × field_scale, 목표 바로 앞에 서고 손이 닿으면(reach) in_reach.
--   공격은 근접뿐(원거리 없음). 사거리 한계선 밖(포탈 쪽)의 마물은 쫓지 않는다.
-- 그리기 없음 (ui/LaneHero 가 x · facing · moving · mode 를 읽어 그린다).

local Class = require("lib.classic")
local CombatRange = require("systems.CombatRange")
local HERO = require("data.hero")
local LAYOUT = require("data.layout")

local LaneHeroAI = Class:extend()

local LANE = HERO.lane
local NIGHT = LAYOUT.night
local FIELD_SCALE = NIGHT.field_scale
local WALL_X = NIGHT.wall.x + NIGHT.wall.w
local HOME_X = WALL_X + LANE.home
local DOOR_X = WALL_X + LANE.door                -- 밤이 시작될 때 주인공이 서 있는 공방 문 안쪽

function LaneHeroAI.home()
    return HOME_X
end

function LaneHeroAI.door()
    return DOOR_X
end

-- 전진이 멈추는 전선 (그 공방의 사거리 한계선 − front, 공방 문 앞보다 뒤로는 가지 않는다)
function LaneHeroAI.front(workshop)
    return math.max(HOME_X, CombatRange.limit_x(workshop) - LANE.front * FIELD_SCALE)
end

-- 이 밤의 사거리 한계선 (Combat 이 밤마다 잰 값 — 없으면 공방에서 다시 잰다)
function LaneHeroAI:max_x()
    return self._combat.range_x or CombatRange.limit_x(self._combat._workshop)
end

-- 교전 범위 (주인공 앞뒤 px, field_scale 반영 — bonus = 공방 개조 '야간 경계'의 detect_bonus)
function LaneHeroAI.engage_range(bonus)
    return (LANE.engage + (bonus or 0)) * FIELD_SCALE
end

function LaneHeroAI:new(combat)
    self._combat = combat
    self:reset()
end

-- 밤 시작: 공방 문 안쪽에서 출발해 home 까지 걸어 나온다
function LaneHeroAI:reset()
    self.x, self.facing, self.moving, self.target, self.mode = DOOR_X, 1, false, nil, "exit"
end

-- 교전 범위 안인가: 주인공 앞뒤 engage 안 (몸 가장자리까지의 거리)
function LaneHeroAI:in_range(monster)
    local workshop = self._combat._workshop
    local range = LaneHeroAI.engage_range(workshop ~= nil and workshop.upgrades:stat("detect_bonus", 0) or 0)
    return math.abs(monster.x - self.x) - monster.radius <= range
end

-- 목표: 방벽을 치는 마물(가장 가까운 것) → 교전 범위 안의 가장 가까운 마물. 반환: 목표, mode
function LaneHeroAI:pick()
    local siege, siege_gap = nil, math.huge
    local near, near_gap = nil, math.huge
    local max_x = self:max_x()
    for _, monster in ipairs(self._combat.monsters) do
        if not monster.dead and monster.x < max_x then
            local gap = math.abs(monster.x - self.x)
            if monster.sieging and gap < siege_gap then
                siege, siege_gap = monster, gap
            elseif self:in_range(monster) and gap < near_gap then
                near, near_gap = monster, gap
            end
        end
    end
    if siege ~= nil then
        return siege, "defend"
    end
    return near, near and "fight" or "advance"
end

local function step_toward(self, goal, speed, dt)
    local dx = goal - self.x
    self.moving = math.abs(dx) > 1
    if self.moving then
        self.facing = dx > 0 and 1 or -1
    end
    local step = speed * dt
    self.x = math.abs(dx) <= step and goal or self.x + (dx > 0 and step or -step)     -- 마지막 걸음은 목표에 딱 맞춘다
end

-- 한 틱: 목표를 고르고 다가가거나 전진한다. 반환: 목표(또는 nil), 손이 닿는가
function LaneHeroAI:update(dt, stats)
    local run = LANE.speed * FIELD_SCALE * stats.move_speed
    if self.mode == "exit" then                                 -- 공방 문을 나서는 중: home 까지 걷기만 한다
        step_toward(self, HOME_X, run * LANE.exit_speed, dt)
        self.facing, self.target = 1, nil
        if self.x >= HOME_X then
            self.mode = "advance"
        end
        return nil, false
    end
    local target, mode = self:pick()
    self.target, self.mode = target, mode
    local max_x = self:max_x()
    if target == nil then                                       -- 포탈 쪽으로 천천히 전진 (전선에서는 제자리, 포탈 쪽을 본다)
        local front = math.max(HOME_X, max_x - LANE.front * FIELD_SCALE)
        step_toward(self, math.max(self.x, front), run * LANE.advance, dt)
        self.facing = 1
        return nil, false
    end
    local reach = LANE.reach * FIELD_SCALE
    local side = target.x >= self.x and -1 or 1                 -- 지금 있는 쪽에서 다가가 목표 바로 앞에 선다
    step_toward(self, math.max(HOME_X - LANE.home * FIELD_SCALE * 0.5, math.min(max_x, target.x + side * (target.radius + reach * 0.4))),
        run, dt)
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

-- 연출용 접근 예측. 실제 조준선/피해 판정은 update만 결정한다.
local function incoming_speed(monster)
    if monster.anchored or monster.stagger_time > 0 then
        return 0
    end
    return monster.speed * monster.slow_factor * (monster.boost_time > 0 and monster.boost_mult or 1)
end

function LaneHeroAI:approach(seconds, move_speed)
    local target = self.target
    local reach = LANE.reach * FIELD_SCALE
    local run = LANE.speed * FIELD_SCALE * move_speed
    if target ~= nil and not target.dead then
        local dx = target.x - self.x
        local gap = math.abs(dx) - target.radius - reach
        if gap <= 0 then
            return 0, target
        end
        local closing = run + (dx > 0 and 1 or -1) * incoming_speed(target)
        if closing > 0 then
            return gap / closing, target
        end
    elseif self.mode == "advance" then
        -- 전선에서 기다리면 적이 조준선을 넘는 프레임에 이미 근접 거리 안일 수 있다.
        local limit = self:max_x()
        local soonest, next_target = seconds, nil
        for _, enemy in ipairs(self._combat.monsters) do
            if not enemy.dead and enemy.x >= limit then
                local speed = incoming_speed(enemy)
                if speed > 0 then
                    local crossing = (enemy.x - limit) / speed
                    local gap = limit - self.x - enemy.radius - reach
                    local contact = crossing + math.max(0, gap) / (run + speed)
                    if contact < soonest then
                        soonest, next_target = contact, enemy
                    end
                end
            end
        end
        if next_target ~= nil then
            return soonest, next_target
        end
    end
end

return LaneHeroAI

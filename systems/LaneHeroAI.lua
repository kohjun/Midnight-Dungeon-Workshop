-- systems/LaneHeroAI.lua
-- 일반 밤 레인의 주인공 — 전진하며 근접으로 친다 (systems/HeroCombat 이 소유 · 갱신, 수치 data/hero.lua 의 lane).
--   위치 x(발 중심) · facing(1 = 오른쪽 포탈 쪽, -1 = 왼쪽 방벽 쪽) · moving · mode · target. 몬스터는 주인공을 노리지 않는다.
--   밤이 시작되면(reset) 공방 문 안쪽(door)에서 home 까지 걸어 나온다(mode "exit" — 그동안은 치지 않는다). 그 뒤 매 틱:
--     1) 방벽에 붙어 치고 있는 마물(systems/WallSiege 의 monster.sieging)이 있으면 가장 가까운 것에게 달려 돌아간다 (mode "defend")
--     2) 아니면 앞뒤 engage(+ 공방 개조 '야간 경계' detect_bonus) 안의 가장 가까운 마물에게 다가가 친다 (mode "fight")
--     3) 둘 다 없으면 포탈 쪽으로 천천히 전진한다 (mode "advance", speed × advance — 전선 FRONT_X 까지, 거기서는 제자리)
--   달리기 = speed × 주인공 이동속도 배율(신발) × field_scale, 목표 바로 앞에 서고 손이 닿으면(reach) in_reach.
--   공격은 근접뿐(원거리 없음). 조준 구역(포탈 앞 target_margin) 밖의 마물은 쫓지 않는다.
-- 그리기 없음 (ui/LaneHero 가 x · facing · moving · mode 를 읽어 그린다).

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
local FRONT_X = MAX_X - LANE.front * FIELD_SCALE  -- 전진이 멈추는 전선

function LaneHeroAI.home()
    return HOME_X
end

function LaneHeroAI.door()
    return DOOR_X
end

function LaneHeroAI.front()
    return FRONT_X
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
    for _, monster in ipairs(self._combat.monsters) do
        if not monster.dead and monster.x < MAX_X then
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
    if target == nil then                                       -- 포탈 쪽으로 천천히 전진 (전선에서는 제자리, 포탈 쪽을 본다)
        step_toward(self, math.max(self.x, FRONT_X), run * LANE.advance, dt)
        self.facing = 1
        return nil, false
    end
    local reach = LANE.reach * FIELD_SCALE
    local side = target.x >= self.x and -1 or 1                 -- 지금 있는 쪽에서 다가가 목표 바로 앞에 선다
    step_toward(self, math.max(HOME_X - LANE.home * FIELD_SCALE * 0.5, math.min(MAX_X, target.x + side * (target.radius + reach * 0.4))),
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

return LaneHeroAI

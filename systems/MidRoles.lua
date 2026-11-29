-- systems/MidRoles.lua
-- 밤 레인 중간급 3역할의 행동 (Combat 이 소유 · 갱신 — combat.roles, 수치 data/enemies.lua 의 roles · 스펙 tier = "mid").
--   rusher · tank : 스펙(빠름 · 고체력 · 넉백/경직 저항)만으로 움직인다 — 여기서 따로 하는 일은 없다
--   artillery     : 레인 가로 stop_min~stop_max 비율 지점(포격술사마다 "combat" 난수)에 멈춰 선다(monster.anchored) →
--                   first 초 뒤 charge 초 동안 보라 충전(role_state.charge 0 → 1 — ui 예고) → 방벽으로 균열탄 → cooldown 초 → 다시 충전.
--                   경직(주인공 타격) 중에는 충전이 멈추고, 주인공이 치면(interrupt) 충전이 처음부터 → "combat:charge_broken"
--   균열탄(bolts) : 왼쪽으로 날아가 방벽 충돌선에 닿으면 몬스터 damage(그 밤 일반 몬스터 피해 배율 포함) 피해 — 주인공이 방벽
--                   가까이 있으면 방어력만큼 막는다(HeroCombat:guard). 방벽 피해 원인은 "bolt"(몬스터 쪽 — 밸런스 보고가 따로 센다) → "combat:bolt_hit"
-- 이벤트: "combat:charge_started" { monster, x, y } · "combat:bolt_fired" { monster, bolt, x, y } · "combat:bolt_hit" { monster, damage, x, y }
--        · "combat:charge_broken" { monster, x, y }. 그리기 없음 (ui/LaneView · ui/FeedbackBoss 가 그린다).

local Class = require("lib.classic")
local EventBus = require("core.EventBus")
local RNG = require("core.RNG")
local MonsterBuffs = require("systems.MonsterBuffs")
local ENEMIES = require("data.enemies")
local LAYOUT = require("data.layout")

local MidRoles = Class:extend()

local ARTILLERY = ENEMIES.roles.artillery
local NIGHT = LAYOUT.night
local WALL_X = NIGHT.wall.x + NIGHT.wall.w

function MidRoles:new(workshop, combat)
    self._workshop = workshop
    self._combat = combat
    self:reset()
end

-- 밤이 시작될 때
function MidRoles:reset()
    self.bolts = {}
    self.fired, self.broken = 0, 0          -- 이번 밤 균열탄 수 · 주인공이 끊은 충전 수 (밸런스 보고 · 스모크)
end

local function emit(name, monster, extra)
    local payload = extra or {}
    payload.monster, payload.x, payload.y = monster, monster.x, monster.y
    EventBus.emit(name, payload)
end

function MidRoles:_fire(monster)
    local bolt = { x = monster.x - monster.radius, y = monster.y - monster.radius * 0.4, monster = monster, damage = monster.damage * MonsterBuffs.dealt_mult(monster),
        speed = ARTILLERY.bolt_speed * NIGHT.field_scale, radius = ARTILLERY.bolt_radius * NIGHT.field_scale, age = 0 }
    self.bolts[#self.bolts + 1] = bolt
    self.fired = self.fired + 1
    emit("combat:bolt_fired", monster, { bolt = bolt })
end

function MidRoles:_artillery(monster, dt)
    local state = monster.role_state
    if state == nil then
        local lane = NIGHT.lane
        state = { phase = "walk", timer = 0, charge = 0,
            stop_x = lane.x + lane.w * RNG.stream("combat"):float(ARTILLERY.stop_min, ARTILLERY.stop_max) }
        monster.role_state = state
    end
    if state.phase == "walk" then
        if monster.x <= state.stop_x then
            monster.anchored = true
            state.phase, state.timer = "wait", ARTILLERY.first
        end
        return
    end
    if monster.stagger_time > 0 then                -- 경직: 충전이 멈춘다
        return
    end
    state.timer = state.timer - dt
    if state.phase == "wait" and state.timer <= 0 then
        state.phase, state.timer, state.charge = "charge", ARTILLERY.charge, 0
        emit("combat:charge_started", monster)
    elseif state.phase == "charge" then
        state.charge = math.min(1, 1 - math.max(0, state.timer) / ARTILLERY.charge)
        if state.timer <= 0 then
            self:_fire(monster)
            state.phase, state.timer, state.charge = "wait", ARTILLERY.cooldown, 0
        end
    end
end

-- 주인공 근접 타격: 포격술사의 충전을 처음부터 (충전 중이었으면 "combat:charge_broken")
function MidRoles:interrupt(monster)
    local state = monster.role_state
    if monster.spec.role ~= "artillery" or state == nil or state.phase == "walk" then
        return false
    end
    local charging = state.phase == "charge"
    state.phase, state.timer, state.charge = "wait", ARTILLERY.first, 0
    if charging then
        self.broken = self.broken + 1
        emit("combat:charge_broken", monster)
    end
    return charging
end

function MidRoles:_bolt_hit(bolt)
    local damage = self._combat.hero:guard(bolt.monster, bolt.damage)
    local amount = self._workshop:damage_hp(math.max(1, math.floor(damage + 0.5)), "bolt")      -- 몬스터 쪽 피해 (보고에서 따로 센다)
    EventBus.emit("combat:bolt_hit", { monster = bolt.monster, damage = amount, x = WALL_X, y = bolt.y })
end

function MidRoles:update(dt)
    for _, monster in ipairs(self._combat.monsters) do
        if not monster.dead and monster.spec.role == "artillery" then
            self:_artillery(monster, dt)
        end
    end
    local flying = {}
    for _, bolt in ipairs(self.bolts) do
        bolt.x, bolt.age = bolt.x - bolt.speed * dt, bolt.age + dt
        if bolt.x - bolt.radius <= WALL_X then
            self:_bolt_hit(bolt)
        else
            flying[#flying + 1] = bolt
        end
    end
    self.bolts = flying
end

return MidRoles

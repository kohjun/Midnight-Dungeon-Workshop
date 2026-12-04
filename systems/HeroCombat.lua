-- systems/HeroCombat.lua
-- 일반 밤 레인에서 주인공의 실전 전투 (Combat 이 소유 · 갱신, 수치 data/hero.lua · 스탯 systems/HeroStats).
--   자동 요격 : 주인공은 돌길을 좌우로 달린다 (systems/LaneHeroAI — 방벽 코앞 위협 → 포격술사 → 선두). 손이 닿는 목표를
--               strike_interval 초마다 근접으로 친다 (원거리 무기도 밤 레인에서는 근접) — 피해 = 주인공 공격력
--               (맨손 기본 + 장착 무기 공격력 × attack_share) × 치명타(투구가 확률을 올린다). 장착 무기의 피해 속성으로
--               Combat:damage_monster 에 들어가므로 면역·방어력 규칙을 그대로 따른다. → "combat:hero_strike"
--               맞은 마물은 lane.stagger 초 경직(저항만큼 짧게)되고, 포격술사는 충전이 끊긴다 (systems/MidRoles:interrupt)
--   방어      : 주인공이 방벽 가까이(lane.guard_range) 있을 때만 방벽 피격을 방어력만큼 막는다 (guard = 방어력 × per_defense,
--               상한) → "combat:hero_guard". 몬스터는 주인공을 노리지 않는다 (일반 밤에는 피격되지 않는다)
--   반격      : 막은 직후 주인공의 손이 닿는(lane.reach) 가장 가까운 마물에게만 공격력 × counter(신발의 이동속도가 올린다) — 원거리 없음
--   마모      : 장착 4부위는 밤 전투 중 초당 조금씩, 무기는 타격마다 · 방어구는 방어마다 더 닳는다 (+10 불멸 면역).
--               30% 이하 "hero:gear_wear_warning" · 0% "hero:gear_worn_out" — 0% 장비는 스탯에서 빠진다 (HeroStats).
-- 연출(포즈 · 망치 궤적 · 룬 방패)은 ui/LaneHero 가 이 이벤트를 받아 그린다.

local Class = require("lib.classic")
local EventBus = require("core.EventBus")
local RNG = require("core.RNG")
local HeroStats = require("systems.HeroStats")
local LaneHeroAI = require("systems.LaneHeroAI")
local HERO = require("data.hero")
local DURABILITY = require("data.durability")
local LAYOUT = require("data.layout")

local HeroCombat = Class:extend()

local NIGHT = LAYOUT.night
local WALL_X = NIGHT.wall.x + NIGHT.wall.w
local WEAR = DURABILITY.wear

function HeroCombat:new(workshop, combat)
    self._workshop = workshop
    self._combat = combat
    self.ai = LaneHeroAI(combat)                 -- 돌길 위 위치 · 목표 (ui/LaneHero 가 그린다)
    self:reset()
end

-- 밤이 시작될 때
function HeroCombat:reset()
    self._cooldown = HERO.melee.interval * 0.5
    self.strikes, self.blocked = 0, 0             -- 이번 밤 타격 수 · 막아 낸 방벽 피해 (밸런스 보고 · 정산)
    self._stats, self._stats_timer = nil, 0
    self.ai:reset()
end

-- 주인공 스탯 (0.25초마다 다시 계산 — 밤 사이 마모로 0% 가 된 장비도 곧 빠진다)
function HeroCombat:stats(dt)
    self._stats_timer = self._stats_timer - (dt or 0)
    if self._stats == nil or self._stats_timer <= 0 then
        self._stats, self._stats_timer = HeroStats.compute(self._workshop), 0.25
    end
    return self._stats
end

-- 주인공 손이 닿는 거리(lane.reach) 안에서 가장 가까운 살아 있는 마물 (없으면 nil — 반격은 근접만)
function HeroCombat:reach_monster()
    local reach = HERO.lane.reach * NIGHT.field_scale
    local best, best_gap = nil, math.huge
    for _, monster in ipairs(self._combat.monsters) do
        local gap = math.abs(monster.x - self.ai.x)
        if not monster.dead and gap <= monster.radius + reach and gap < best_gap then
            best, best_gap = monster, gap
        end
    end
    return best
end

local function wears(item)
    return item ~= nil and item.durability > 0 and not item:is_immortal()
end

function HeroCombat:_wear(item, slot, amount)
    if not wears(item) or amount <= 0 then
        return
    end
    local before = item.durability
    item.durability = math.max(0, before - amount * item:wear_mult() * self._workshop.upgrades:stat("wear_mult", 1))
    if item.durability <= 0 then
        EventBus.emit("hero:gear_worn_out", { item = item, slot = slot })
    elseif before > DURABILITY.warn_below and item.durability <= DURABILITY.warn_below then
        EventBus.emit("hero:gear_wear_warning", { item = item, slot = slot, durability = item.durability })
    end
end

function HeroCombat:_strike(monster, stats, mult, counter)
    local weapon = self._workshop:hero_gear().weapon
    local crit = RNG.stream("combat"):chance(stats.crit)
    local damage = stats.attack * mult * (crit and stats.crit_mult or 1)
    self.strikes = self.strikes + 1
    EventBus.emit("combat:hero_strike", {
        monster = monster, damage = damage, crit = crit, counter = counter == true, item = weapon, x = monster.x, y = monster.y,
        hero_x = self.ai.x,
    })
    self._combat:damage_monster(monster, damage, weapon, false, stats.damage_type, false, crit, "hero")
    self:_wear(weapon, "weapon", WEAR.per_shot * HERO.wear.per_strike)
end

function HeroCombat:update(dt)
    local gear = self._workshop:hero_gear()
    for _, slot in ipairs(HERO.slots) do
        self:_wear(gear[slot], slot, WEAR.per_second * HERO.wear.per_second * dt)
    end
    self._cooldown = math.max(0, self._cooldown - dt)
    local stats = self:stats(dt)
    local target, in_reach = self.ai:update(dt, stats)
    if target ~= nil and in_reach and self._cooldown <= 0 then
        self:_strike(target, stats, 1, false)
        target:stagger(HERO.lane.stagger)
        self._combat.roles:interrupt(target)
        self._cooldown = stats.strike_interval
    end
end

-- 인자 없이 부르면 사거리 안의 타이머. 연출은 접근 중인 첫 목표도 미리 받아 망치를 든다.
function HeroCombat:next_strike_in(lookahead)
    local ai = self.ai
    if lookahead ~= nil then
        local eta, enemy = ai:approach(lookahead, self._stats and self._stats.move_speed or 1)
        if enemy ~= nil then
            return math.max(self._cooldown, eta), enemy
        end
        return nil
    end
    local target = ai.target
    if target == nil or target.dead then
        return nil
    end
    if math.abs(target.x - ai.x) > target.radius + HERO.lane.reach * NIGHT.field_scale then
        return nil
    end
    return self._cooldown
end

-- 방벽이 damage 만큼 맞는다: 주인공이 방벽 가까이 있으면 막고 남은 피해를 돌려준다 (그리고 반격)
function HeroCombat:guard(monster, damage)
    if not self.ai:near_wall() then
        return damage
    end
    local stats = HeroStats.compute(self._workshop)       -- 방어는 드물다: 방금 바꾼 장비까지 반영해 새로 계산
    self._stats, self._stats_timer = stats, 0.25
    local blocked = damage * stats.guard
    if blocked > 0 then
        self.blocked = self.blocked + blocked
        local gear = self._workshop:hero_gear()
        for _, slot in ipairs(HERO.slots) do
            if slot ~= "weapon" then
                self:_wear(gear[slot], slot, HERO.wear.per_block)
            end
        end
        EventBus.emit("combat:hero_guard", { monster = monster, blocked = blocked, damage = damage - blocked, x = WALL_X, y = monster.y })
    end
    local target = self:reach_monster()
    if target ~= nil and target ~= monster then
        self:_strike(target, stats, stats.counter, true)
    end
    return damage - blocked
end

return HeroCombat

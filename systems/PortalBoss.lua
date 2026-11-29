-- systems/PortalBoss.lua
-- 포탈 결투의 보스 (systems/PortalCombat 이 소유 — 수치 data/portal_combat.lua 의 bosses, 패턴 systems/PortalPatterns).
--   쉬는 동안(gap 초) 주인공과 keep 거리를 두고 같은 줄로 다가간 뒤, 가중치로 패턴을 고른다 (같은 패턴 연속은 피한다 · "portal" 난수).
--   경직(stagger): 저스트 가드 충격파 · 묵직한 강타에 짧게 멈춘다 (진행 중인 패턴도 멈춘다) / 둔화 · 화상(Q 스킬)
--   균열 아이기스(스승만): 체력이 aegis.at 이하로 처음 내려가면 보랏빛 보호막(받는 피해 x(1 - reduction)) — 과부하 각성 중의 타격
--   (감쇄 전 피해 / 최대 체력 × gauge.overdrive), 저스트 가드(gauge.just_guard), Q 스킬 적중(gauge.skill)이 파훼 게이지를 채우고
--   1 이 되면 깨지며 groggy 초 그로기(멈춤 · 받는 피해 x groggy_mult) → 2페이즈(쉬는 시간 x phase2_gap)
-- 버프 스킬(패치 E — systems/MonsterBuffs, data/monster_buffs.lua 의 portal): 아군이 없으니 자신에게 차례로 건다 — 1회 방어막
--   (다음 타격 1회 흡수) · 공격 2배 · 받는 피해 절반 · 자기 강화. 경직 · 그로기가 예고를 끊고, 저스트 가드는 활성 버프 하나를 푼다
-- 이벤트: "portal:aegis_raised" · "portal:aegis_broken" · "portal:groggy_ended" · "portal:boss_down" · "portal:boss_pattern"

local Class = require("lib.classic")
local EventBus = require("core.EventBus")
local RNG = require("core.RNG")
local Physics = require("systems.PortalPhysics")
local PortalPatterns = require("systems.PortalPatterns")
local MonsterBuffs = require("systems.MonsterBuffs")
local PORTAL = require("data.portal_combat")
local BUFFS = require("data.monster_buffs")

local PortalBoss = Class:extend()

function PortalBoss:new(combat, id)
    local spec = PORTAL.bosses[id]
    assert(spec ~= nil, "PortalBoss: unknown boss '" .. tostring(id) .. "'")
    self._combat, self.id, self.spec = combat, id, spec
    self.x, self.y = Physics.at(PORTAL.arena.boss_start.x, PORTAL.arena.boss_start.y)
    self.facing = -1
    self.max_hp = spec.hp * (combat.hp_mult or 1) * (combat.hp_ramp or 1)
    self.hp = self.max_hp
    self.width, self.height = spec.width, spec.height
    self.state, self.timer, self.run, self.pattern, self.last = "idle", spec.gap[2], nil, nil, nil
    self.stagger, self.groggy, self.slow_mult, self.slow_time, self.burn_dps, self.burn_time = 0, 0, 1, 0, 0, 0
    self.aegis, self.aegis_done, self.phase, self.airborne, self.dead = nil, false, 1, false, false
    self._rng = RNG.stream("portal")
    self._buff_list, self._buff_index = BUFFS.enabled and BUFFS.portal[id] or {}, 0
    self._buff_ctx = { rng = RNG.stream("buffs"), engaged = true, portal = true, cooldown_mult = BUFFS.portal.cooldown_mult }
    self:_next_skill()
end

-- 다음 버프 스킬로 (delay = 그 스킬까지 기다릴 초, 생략하면 스킬의 first 범위)
function PortalBoss:_next_skill(delay)
    if #self._buff_list == 0 then
        return
    end
    self._buff_index = self._buff_index % #self._buff_list + 1
    MonsterBuffs.give_skill(self, self._buff_list[self._buff_index], self._buff_ctx.rng, delay)
end

function PortalBoss:slow(mult, time)
    self.slow_mult, self.slow_time = mult, time
end

function PortalBoss:burn(dps, time)
    self.burn_dps, self.burn_time = dps, time
end

function PortalBoss:hit_stagger(time)
    if not self.dead and self.groggy <= 0 then
        self.stagger = math.max(self.stagger, time)
    end
end

-- 받는 피해 배율 (아이기스 · 그로기)
function PortalBoss:damage_mult()
    if self.aegis ~= nil then
        return 1 - self.spec.aegis.reduction
    elseif self.groggy > 0 then
        return self.spec.aegis.groggy_mult
    end
    return 1
end

-- 파훼 게이지 (0~1). 1 이 되면 아이기스가 깨지고 그로기
function PortalBoss:add_gauge(amount)
    if self.aegis == nil or amount <= 0 then
        return
    end
    self.aegis.gauge = math.min(1, self.aegis.gauge + amount)
    if self.aegis.gauge >= 1 then
        local aegis = self.spec.aegis
        self.aegis, self.groggy, self.state, self.run, self.phase = nil, aegis.groggy, "idle", nil, 2
        self._combat:clear_hazards()
        EventBus.emit("portal:aegis_broken", { x = self.x, y = self.y, groggy = aegis.groggy })
    end
end

-- 실제로 깎인 체력을 돌려준다. opts.overdrive = 과부하 각성 중의 타격, opts.skill = Q 스킬
function PortalBoss:take_damage(amount, opts)
    if self.dead or amount <= 0 then
        return 0
    end
    if MonsterBuffs.consume_shield(self) then                 -- 1회 방어막: 이 타격은 통째로 막힌다
        EventBus.emit("monster:shield_broken", { monster = self, x = self.x, y = self.y - self.height * 0.55, portal = true })
        return 0
    end
    local dealt = amount * self:damage_mult() * MonsterBuffs.taken_mult(self)
    self.hp = math.max(0, self.hp - dealt)
    if self.aegis ~= nil then
        local gauge = self.spec.aegis.gauge
        self:add_gauge((opts.overdrive and amount / (self.max_hp * gauge.overdrive) or 0) + (opts.skill and gauge.skill or 0))
    end
    local aegis = self.spec.aegis
    if aegis ~= nil and not self.aegis_done and self.hp > 0 and self.hp <= self.max_hp * aegis.at then
        self.aegis_done, self.aegis = true, { gauge = 0 }
        EventBus.emit("portal:aegis_raised", { x = self.x, y = self.y })
    end
    if self.hp <= 0 then
        self.dead, self.run, self.aegis, self.groggy = true, nil, nil, 0
        self._combat:clear_hazards()
        EventBus.emit("portal:boss_down", { x = self.x, y = self.y, id = self.id })
    end
    return dealt
end

function PortalBoss:_pick()
    local entries = {}
    for _, pattern in ipairs(self.spec.patterns) do
        if pattern.id ~= self.last or #self.spec.patterns == 1 then
            entries[#entries + 1] = pattern
        end
    end
    return self._rng:weighted_pick(entries)
end

function PortalBoss:_gap()
    local gap = self.spec.gap
    local mult = self.phase == 2 and self.spec.aegis and self.spec.aegis.phase2_gap or 1
    return self._rng:float(gap[1], gap[2]) * mult
end

-- 쉬는 동안: 주인공과 keep 거리 · 같은 줄로
function PortalBoss:_approach(dt)
    local hero = self._combat.hero
    local side = self.x >= hero.x and 1 or -1
    local tx, ty = hero.x + side * self.spec.keep, hero.y
    local dx, dy = Physics.direction(tx - self.x, (ty - self.y) * 1.5)
    local speed = self.spec.speed * self.slow_mult
    if math.abs(tx - self.x) + math.abs(ty - self.y) > 12 then
        self.x, self.y = Physics.clamp(self.x + dx * speed * dt, self.y + dy * speed * dt)
    end
    self.facing = hero.x >= self.x and 1 or -1
end

function PortalBoss:_tick(dt)
    self.slow_time = math.max(0, self.slow_time - dt)
    if self.slow_time <= 0 then
        self.slow_mult = 1
    end
    if self.burn_time > 0 then
        self.burn_time = math.max(0, self.burn_time - dt)
        self.hp = math.max(1, self.hp - self.burn_dps * dt * self:damage_mult() * MonsterBuffs.taken_mult(self))
    end
    MonsterBuffs.update(self, dt)
    local ctx = self._buff_ctx
    ctx.interrupted = self.stagger > 0 or self.groggy > 0
    if self.skill ~= nil and MonsterBuffs.tick_skill(self, dt, ctx) == "cast" then
        self:_next_skill(BUFFS.skills[self.skill.id].cooldown * ctx.cooldown_mult)
    end
end

function PortalBoss:update(dt)
    if self.dead then
        return
    end
    self:_tick(dt)
    if self.groggy > 0 then
        self.groggy = math.max(0, self.groggy - dt)
        if self.groggy <= 0 then
            self.timer = self:_gap()
            EventBus.emit("portal:groggy_ended", { x = self.x, y = self.y })
        end
        return
    end
    if self.stagger > 0 then
        self.stagger = math.max(0, self.stagger - dt)
        return
    end
    if self.state == "pattern" then
        local done, rest = PortalPatterns.update(self.pattern.id, self, self._combat, self.pattern, self.run, dt * self.slow_mult)
        if done then
            self.state, self.run, self.timer = "idle", nil, (rest or 0) + self:_gap()
        end
        return
    end
    self:_approach(dt)
    self.timer = self.timer - dt
    if self.timer <= 0 then
        self.pattern = self:_pick()
        self.last, self.state = self.pattern.id, "pattern"
        self.run = PortalPatterns.start(self.pattern.id, self, self._combat, self.pattern)
        EventBus.emit("portal:boss_pattern", { id = self.pattern.id, x = self.x, y = self.y })
    end
end

return PortalBoss

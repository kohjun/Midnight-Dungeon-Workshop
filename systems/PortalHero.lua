-- systems/PortalHero.lua
-- 포탈 결투장의 주인공 (systems/PortalCombat 이 소유 — 수치 data/portal_combat.lua 의 hero, 스탯 systems/HeroStats).
-- 진열장 · 방벽과 무관하게 주인공 HP 와 장착 4부위(강화 · 내구도 반영)만 쓴다. 장비가 비어 있어도 맨손 망치 · 구르기 · 방어 ·
-- R 과부하 각성으로 싸울 수 있다 (소프트락 없음).
--   intent (매 틱 조종기 — 키보드 · 시뮬 AI): { move_x, move_y (-1~1), attack, block(누르고 있음), roll, skill("q"|"e"|"r") }
--   이동   : 8방향, 속도 = hero.speed × 이동속도(신발) × 과부하 각성 배율, 위아래는 depth_speed 배 · 진행 방향으로 좌우 반전
--   구르기 : Space — 이동 방향(정지면 바라보는 방향)으로 roll.distance, 무적 = HeroStats.roll_invuln(기본 0.30 + 신발),
--            쿨타임 = HeroStats.roll_cooldown(기본 1.3 × (1 - 신발))
--   공격   : 근접 무기 = 3타 콤보(앞쪽 reach × Y 깊이), 원거리 무기(shapes) = 단발 투사 — 피해 = 포탈 공격력 × 콤보 배율 × 치명타(투구)
--   방어   : 누르고 있으면 보스 쪽을 보고 정면 피해 70% 경감. 누른 지 just_window 초 안에 맞으면 저스트 가드(95% + 충격파 반격)
--   피격   : 방어력 → 피해 감소, E 스킬(경감 · 보호막 · 반사), 균열 침식(저주 저항이 줄인다), 경직 · 짧은 무적, 방어구 마모

local Class = require("lib.classic")
local EventBus = require("core.EventBus")
local RNG = require("core.RNG")
local HeroStats = require("systems.HeroStats")
local Physics = require("systems.PortalPhysics")
local PORTAL = require("data.portal_combat")
local HERO_DATA = require("data.hero")
local DURABILITY = require("data.durability")

local PortalHero = Class:extend()

local SPEC = PORTAL.hero
local ARMOR_SLOTS = { "helmet", "chest", "boots" }

-- 포탈 스탯: HeroStats + 포탈 공격력(피해 속성 배율) · 원거리 무기 여부 · 피해 감소율
function PortalHero.compute_stats(workshop)
    local stats = HeroStats.compute(workshop)
    local weapon = workshop:hero_gear().weapon
    local working = weapon ~= nil and not weapon:is_worn_out()
    local type_mult = SPEC.type_mult[stats.damage_type] or 1
    stats.attack = (HERO_DATA.base.attack + (working and weapon:attack() * HERO_DATA.weapon.attack_share * type_mult or 0))
        * stats.awaken.attack_mult                                  -- 강화 돌파 각성 (systems/ForgeAwaken.hero_mods)
    stats.ranged = working and SPEC.ranged.shapes[weapon.proto.shape] == true
    stats.reduction = math.min(SPEC.defense.cap, stats.defense * SPEC.defense.per_point)
    return stats
end

function PortalHero:new(combat, workshop)
    self._combat, self._workshop = combat, workshop
    self.x, self.y = Physics.at(PORTAL.arena.hero_start.x, PORTAL.arena.hero_start.y)
    self.facing = 1
    self.stats = PortalHero.compute_stats(workshop)
    self.hp, self.max_hp = self.stats.max_hp, self.stats.max_hp
    self.roll_time, self.roll_cd, self.invuln, self.mercy, self.hitstun = 0, 0, 0, 0, 0
    self.swing, self.swing_total, self.combo, self.combo_timer, self._swing_hit = 0, 0, 0, 0, true
    self.blocking, self.block_started = false, -math.huge
    self.overdrive, self.guard, self.guard_ratio, self.shield, self.shield_time = 0, 0, 0, 0, 0
    self.reflect, self.reflect_time, self.steady, self.erosion, self.erosion_dps = 0, 0, false, 0, 0
    self.dash = nil
    self.moving, self.dead = false, false
end

function PortalHero:refresh()
    local ratio = self.hp / self.max_hp
    self.stats = PortalHero.compute_stats(self._workshop)
    self.max_hp = self.stats.max_hp
    self.hp = math.min(self.max_hp, math.max(self.hp, 0) > 0 and ratio * self.max_hp or 0)
end

function PortalHero:is_overdrive()
    return self.overdrive > 0
end

function PortalHero:attack_power()
    return self.stats.attack * (self:is_overdrive() and self.stats.skills.r.power or 1)
end

-- 지금 포즈 (화면용): "roll" | "attack" | "block" | "hurt" | "idle"
function PortalHero:pose()
    if self.roll_time > 0 or self.dash ~= nil then
        return "roll"
    elseif self.swing > 0 then
        return "attack"
    elseif self.blocking then
        return "block"
    elseif self.hitstun > 0 then
        return "hurt"
    end
    return "idle"
end

-- 장착 부위 마모 (+10 불멸 면역 · 과부하 각성 중 x overdrive). 30% 아래 · 0% 가 되는 순간 이벤트
function PortalHero:wear(slot, amount)
    local item = self._workshop:hero_gear()[slot]
    if item == nil or item.durability <= 0 or item:is_immortal() then
        return
    end
    local before = item.durability
    local mult = (self:is_overdrive() and SPEC.wear.overdrive or 1) * item:wear_mult() * self._workshop.upgrades:stat("wear_mult", 1)
    item.durability = math.max(0, before - amount * mult)
    if item.durability <= 0 then
        EventBus.emit("portal:gear_worn_out", { item = item, slot = slot })
        self:refresh()
    elseif before > DURABILITY.warn_below and item.durability <= DURABILITY.warn_below then
        EventBus.emit("portal:gear_wear_warning", { item = item, slot = slot, durability = item.durability })
    end
end

function PortalHero:_face_boss()
    local boss = self._combat.boss
    if boss ~= nil and math.abs(boss.x - self.x) > 4 then
        self.facing = boss.x > self.x and 1 or -1
    end
end

function PortalHero:_start_roll(intent)
    local dx, dy = Physics.direction(intent.move_x or 0, intent.move_y or 0)
    if dx == 0 and dy == 0 then
        dx = self.facing
    end
    self.roll_dir = { dx, dy * SPEC.depth_speed }
    self.roll_time, self.roll_cd = SPEC.roll.time, self.stats.roll_cooldown
    self.invuln = math.max(self.invuln, self.stats.roll_invuln)
    self.swing, self.blocking = 0, false
    EventBus.emit("portal:roll", { x = self.x, y = self.y, dx = dx, dy = dy })
end

function PortalHero:_start_swing()
    local haste = self:is_overdrive() and PORTAL.skills.overdrive.haste or 1
    if self.stats.ranged then
        self.combo = 1
        self.swing = SPEC.ranged.interval / haste
    else
        self.combo = self.combo_timer > 0 and self.combo % #SPEC.melee.combo + 1 or 1
        self.swing = SPEC.melee.swing / haste
    end
    self.swing_total, self._swing_hit = self.swing, false
    self:_face_boss()
    EventBus.emit("portal:hero_attack", { x = self.x, y = self.y, facing = self.facing, combo = self.combo, ranged = self.stats.ranged })
    self:wear("weapon", SPEC.wear.swing)
end

-- 공격이 들어가는 순간 (휘두른 뒤 active 비율 지점)
function PortalHero:_swing_lands()
    self._swing_hit = true
    local power = self:attack_power()
    if self.stats.ranged then
        self._combat:spawn_shot(self.x + self.facing * 30, self.y, self.facing, power * SPEC.ranged.mult)
        return
    end
    local cx, w = Physics.front_box(self.x, self.facing, SPEC.melee.reach)
    self._combat:strike_area(cx, self.y, w, Physics.DEPTH, power * SPEC.melee.combo[self.combo], { source = "attack", combo = self.combo })
end

function PortalHero:roll_crit()
    if RNG.stream("portal"):chance(self.stats.crit) then
        return self.stats.crit_mult, true
    end
    return 1, false
end

local function tick(value, dt)
    return math.max(0, value - dt)
end

function PortalHero:_tick_timers(dt)
    self.roll_cd, self.invuln, self.mercy, self.hitstun = tick(self.roll_cd, dt), tick(self.invuln, dt), tick(self.mercy, dt), tick(self.hitstun, dt)
    self.overdrive, self.guard, self.shield_time, self.reflect_time = tick(self.overdrive, dt), tick(self.guard, dt), tick(self.shield_time, dt), tick(self.reflect_time, dt)
    self.combo_timer = tick(self.combo_timer, dt)
    if self.shield_time <= 0 then
        self.shield = 0
    end
    if self.erosion > 0 then
        self.erosion = tick(self.erosion, dt)
        self:_lose(self.erosion_dps * dt)
    end
end

function PortalHero:update(dt, intent)
    if self.dead then
        return
    end
    self:_tick_timers(dt)
    if self.dash ~= nil then
        self._combat.skills:update_dash(self, dt)
        return
    end
    if self.roll_time > 0 then
        self.roll_time = tick(self.roll_time, dt)
        local step = SPEC.roll.distance / SPEC.roll.time * dt
        self.x, self.y = Physics.clamp(self.x + self.roll_dir[1] * step, self.y + self.roll_dir[2] * step)
        return
    end
    if self.swing > 0 then
        self.swing = tick(self.swing, dt)
        if not self._swing_hit and self.swing <= self.swing_total * (1 - SPEC.melee.land) then
            self:_swing_lands()
        end
        if self.swing <= 0 then
            self.combo_timer = SPEC.melee.combo_window
        end
    end
    local was_blocking = self.blocking
    self.blocking = intent.block == true and self.hitstun <= 0 and self.swing <= 0
    if self.blocking and not was_blocking then
        self.block_started = self._combat.time
    end
    if self.hitstun > 0 then
        return
    end
    if intent.roll and self.roll_cd <= 0 then
        return self:_start_roll(intent)
    end
    if intent.skill ~= nil then
        self._combat.skills:cast(intent.skill)
    end
    if intent.attack and self.swing <= 0 and not self.blocking and self.dash == nil then
        self:_start_swing()
    end
    self:_move(dt, intent)
end

function PortalHero:_move(dt, intent)
    local dx, dy = Physics.direction(intent.move_x or 0, intent.move_y or 0)
    self.moving = dx ~= 0 or dy ~= 0
    if self.blocking then
        self:_face_boss()
    elseif dx ~= 0 and self.swing <= 0 then
        self.facing = dx > 0 and 1 or -1
    end
    local speed = SPEC.speed * self.stats.move_speed * (self:is_overdrive() and PORTAL.skills.overdrive.speed or 1)
    if self.blocking then
        speed = speed * SPEC.block_speed
    elseif self.swing > 0 then
        speed = speed * 0.3
    end
    self.x, self.y = Physics.clamp(self.x + dx * speed * dt, self.y + dy * speed * SPEC.depth_speed * dt)
end

function PortalHero:_lose(amount)
    self.hp = math.max(0, self.hp - amount)
    if self.hp <= 0 and not self.dead then
        self.dead = true
        EventBus.emit("portal:hero_down", { x = self.x, y = self.y })
    end
end

-- 보스 공격을 맞는다. hit = { damage, x(공격이 온 곳), blockable, erosion, kind }. 반환: "dodged" | "just" | "blocked" | "hit"
function PortalHero:take_hit(hit)
    if self.dead or self.invuln > 0 or self.mercy > 0 or (self.dash ~= nil and self.dash.invuln) then
        return "dodged"
    end
    local damage, result = hit.damage, "hit"
    local front = (hit.x - self.x) * self.facing >= -8
    if self.blocking and hit.blockable and front then
        local just = self._combat.time - self.block_started <= SPEC.block.just_window
        damage = damage * (1 - (just and SPEC.block.just_reduction or math.min(0.9, SPEC.block.reduction + self.stats.awaken.block_bonus)))
        result = just and "just" or "blocked"
    end
    damage = damage * (1 - self.stats.reduction) * (1 - (self.guard > 0 and self.guard_ratio or 0))
    if self.shield > 0 then
        local absorbed = math.min(self.shield, damage)
        self.shield, damage = self.shield - absorbed, damage - absorbed
    end
    if self.reflect_time > 0 and hit.damage > 0 then
        self._combat:reflect(hit.damage * self.reflect)
    end
    if self.stats.awaken.thorns > 0 and hit.damage > 0 then        -- 각성: 피격 시 반격 충격파
        self._combat:reflect(self:attack_power() * self.stats.awaken.thorns)
    end
    self:_lose(damage)
    if hit.erosion and result == "hit" then
        local resist = 1 - self.stats.resist
        self.erosion, self.erosion_dps = PORTAL.erosion.time, PORTAL.erosion.dps * resist
    end
    for _, slot in ipairs(ARMOR_SLOTS) do
        self:wear(slot, SPEC.wear.hit * (result == "hit" and 1 or 0.5))
    end
    if result == "hit" then
        self.hitstun = (self.steady and self.guard > 0) and 0 or SPEC.hitstun
        self.mercy, self.swing, self.blocking = SPEC.mercy, 0, false
    end
    EventBus.emit("portal:hero_hit", { result = result, damage = damage, x = self.x, y = self.y, kind = hit.kind })
    return result
end

return PortalHero

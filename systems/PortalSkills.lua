-- systems/PortalSkills.lua
-- 포탈 결투의 액티브 스킬 Q / E / R 실전 발동 (systems/PortalCombat 이 소유). 이름 · 쿨타임 · 위력은 HeroStats 가 계산한 그대로
-- (data/hero.lua · data/armors.lua — 쿨타임은 투구의 스킬 쿨타임 감소가 줄인다), 실전 효과는 data/portal_combat.lua 의 skills.
--   Q (장착 무기 — 피해 속성별): 화염 전방 강타(화상) · 번개 관통 쇄도(무적 돌진) · 서리 주변 빙결 파동(둔화) ·
--      물리 묵직한 지면 강타(경직) · 저주 흡혈 참격 · 맨손 망치 휘두르기. 무기 마모 wear.skill
--   E (장착 갑옷): 버티기(경감 + 회복) · 길드 방진(큰 경감 + 경직 없음) · 룬 공명 방벽(보호막) · 균열 장막(경감 + 반사) ·
--      갑옷 없음 = 숨 고르기(회복). 갑옷 마모 wear.skill
--   R (공방주 과부하 각성 — 장비와 무관): duration 초 동안 공격력 x power · 이동 x speed · 공격 속도 x haste, 장비 마모 2배
-- 발동 = "portal:skill" { key, id, x, y }, 쿨타임이 남아 있으면 "portal:skill_blocked".

local Class = require("lib.classic")
local EventBus = require("core.EventBus")
local Physics = require("systems.PortalPhysics")
local PORTAL = require("data.portal_combat")
local ARMORS = require("data.armors")

local PortalSkills = Class:extend()

local SKILLS = PORTAL.skills
local WEAR = PORTAL.hero.wear
PortalSkills.KEYS = { "q", "e", "r" }

function PortalSkills:new(combat)
    self._combat = combat
    self.cooldowns = { q = 0, e = 0, r = 0 }
    self.casts = { q = 0, e = 0, r = 0 }
end

function PortalSkills:update(dt)
    for key, left in pairs(self.cooldowns) do
        self.cooldowns[key] = math.max(0, left - dt)
    end
end

-- 남은 쿨타임 비율 0~1 (HUD 오버레이)
function PortalSkills:charge(key)
    local spec = self._combat.hero.stats.skills[key]
    local left = self.cooldowns[key]
    return left <= 0 and 1 or 1 - left / math.max(0.01, spec.cooldown)
end

function PortalSkills:ready(key)
    return self.cooldowns[key] <= 0
end

local Q, E = {}, {}

function Q.smash(combat, hero, spec, effect)
    local cx, w = Physics.front_box(hero.x, hero.facing, effect.reach)
    combat:strike_area(cx, hero.y, w, effect.depth, hero:attack_power() * spec.power, {
        source = "skill", burn = effect.burn, stagger = effect.stagger, lifesteal = effect.lifesteal,
    })
end

function Q.dash(combat, hero, spec, effect)
    hero.dash = { dir = hero.facing, time = effect.time, speed = effect.distance / effect.time, depth = effect.depth,
        damage = hero:attack_power() * spec.power, hit = false, invuln = true }
end

function Q.nova(combat, hero, spec, effect)
    local boss = combat.boss
    if Physics.in_ellipse(boss.x, boss.y, hero.x, hero.y, effect.radius) then
        combat:strike_boss(hero:attack_power() * spec.power, { source = "skill" })
        boss:slow(effect.slow.mult, effect.slow.time)
    end
end

function E.guard(hero, spec, effect, ratio)
    hero.guard, hero.guard_ratio = spec.duration or 0, ratio or 0
    hero.steady = effect.steady == true
end

function E.heal(hero, ratio)
    if (ratio or 0) > 0 then
        hero.hp = math.min(hero.max_hp, hero.hp + hero.max_hp * ratio)
    end
end

local function cast_e(hero, spec)
    local effect = SKILLS[spec.id] or {}
    local armor = ARMORS.skills[spec.id] or {}
    if spec.id == "rune_aegis" then
        hero.shield, hero.shield_time = hero.max_hp * armor.shield, armor.duration
    elseif spec.id == "rift_shroud" then
        E.guard(hero, spec, effect, effect.reduction)
        hero.reflect, hero.reflect_time = armor.reflect, armor.duration
    elseif armor.reduction ~= nil then
        E.guard(hero, spec, effect, armor.reduction)
    end
    E.heal(hero, effect.heal)
end

function PortalSkills:cast(key)
    local combat = self._combat
    local hero = combat.hero
    local spec = hero.stats.skills[key]
    if spec == nil or hero.dead then
        return false
    end
    if self.cooldowns[key] > 0 then
        EventBus.emit("portal:skill_blocked", { key = key, left = self.cooldowns[key] })
        return false
    end
    self.cooldowns[key] = spec.cooldown
    self.casts[key] = self.casts[key] + 1
    hero.swing, hero.blocking = 0, false
    if key == "q" then
        local effect = SKILLS[spec.id] or SKILLS.bare_swing
        hero:_face_boss()
        Q[effect.kind](combat, hero, spec, effect)
        hero:wear("weapon", WEAR.skill)
    elseif key == "e" then
        cast_e(hero, spec)
        hero:wear("chest", WEAR.skill)
    else
        hero.overdrive = spec.duration
    end
    EventBus.emit("portal:skill", { key = key, id = spec.id, x = hero.x, y = hero.y, facing = hero.facing })
    return true
end

-- Q 관통 쇄도: 무적 돌진 — 지나가며 보스와 겹치면 한 번 친다
function PortalSkills:update_dash(hero, dt)
    local dash = hero.dash
    local step = math.min(dash.time, dt)
    dash.time = dash.time - dt
    hero.x, hero.y = Physics.clamp(hero.x + dash.dir * dash.speed * step, hero.y)
    local boss = self._combat.boss
    if not dash.hit and Physics.hits_box(hero.x, hero.y, PORTAL.hero.width * 2, boss.x, boss.y, boss.width, dash.depth) then
        dash.hit = true
        self._combat:strike_boss(dash.damage, { source = "skill" })
    end
    if dash.time <= 0 then
        hero.dash = nil
    end
end

return PortalSkills

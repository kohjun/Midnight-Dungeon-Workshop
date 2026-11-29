-- systems/PortalCombat.lua
-- 포탈 내부 2.5D 1:1 결투장 (그리기 없음 — 화면 states/PortalBattleState · ui/PortalArenaView, 시뮬 tools/BalancePortal).
-- 진열장 투사체 · 시너지 · 방벽 · 몬스터 스폰 · 과부하는 하나도 쓰지 않는다: 주인공(systems/PortalHero — HP 와 장착 4부위)과
-- 보스(systems/PortalBoss) 둘, 바닥 예고 장판 · 투사체(combat.hazards — systems/PortalPatterns), 주인공의 원거리 탄(combat.shots)뿐.
--   update(dt, intent) : 등장 연출(arena.intro 초) 동안은 멈춰 있고, 그 뒤 스킬 쿨타임 → 주인공 → 보스 → 탄 → 장판 순
--   outcome            : nil(진행 중) | "won"(보스 격파) | "lost"(주인공 HP 0) — 정해지는 순간 "portal:ended"
--   타격 판정          : X 히트박스 겹침 + Y 깊이 허용치(systems/PortalPhysics) — 공중에 뜬 보스(도약 중)는 맞지 않는다
--   저스트 가드         : 황금 충격파(주인공 공격력 x shock_mult, shock_range 안) + 보스 경직 + 아이기스 파훼 게이지 + 공명 게이지 ·
--                        스타일 점수. 되받아칠 수 있는 탄(reflectable)이면 탄이 황금빛으로 보스에게 되돌아간다(parry → parry_hit:
--                        반사 피해 · 경직 · 아이기스 큰 파쇄 · 공명 게이지)
--   공명 필살기         : combat.resonance (systems/PortalResonance — intent.ultimate 로 발동, 발동 순간 freeze 초 결투 정지)
--   스타일 등급         : combat.style (systems/PortalStyle — 타격 · 스킬 · 저스트 가드 · 반사 · 공명으로 오르고 피격 · 비전투로 내린다)
-- 이벤트(연출 · 효과음): "portal:hit" { target("boss"|"hero"), amount, crit, source, x, y } · "portal:just_guard" ·
--   "portal:hero_attack" · "portal:roll" · "portal:skill" · "portal:aegis_*" · "portal:gear_*" · "portal:ended" { outcome }

local Class = require("lib.classic")
local EventBus = require("core.EventBus")
local Physics = require("systems.PortalPhysics")
local PortalHero = require("systems.PortalHero")
local PortalBoss = require("systems.PortalBoss")
local PortalSkills = require("systems.PortalSkills")
local PortalPatterns = require("systems.PortalPatterns")
local PortalResonance = require("systems.PortalResonance")
local PortalStyle = require("systems.PortalStyle")
local DayHpRamp = require("systems.DayHpRamp")
local MonsterBuffs = require("systems.MonsterBuffs")
local PORTAL = require("data.portal_combat")

local PortalCombat = Class:extend()

local BLOCK = PORTAL.hero.block
local RANGED = PORTAL.hero.ranged
local PARRY = PORTAL.parry

-- expedition: data/portal_combat.lua 의 expeditions 항목 { day, boss, kind, final } — 심연 무한 모드 정예 결전은
--   systems/EndlessMode.elite_offer 의 표 (hp_mult = 보스 체력 배율 · damage_mult = 보스가 주는 피해 배율)
function PortalCombat:new(workshop, expedition)
    self.workshop, self.expedition = workshop, expedition
    self.hp_mult, self.damage_mult = expedition.hp_mult or 1, expedition.damage_mult or 1
    self.hp_ramp = DayHpRamp.portal(workshop.difficulty_id, expedition.day or workshop.day)     -- 패치 E 일차 체력 곡선 몫
    self.time, self.intro = 0, PORTAL.arena.intro
    self.hazards, self.shots = {}, {}
    self.outcome = nil
    self.stats = { hits_taken = 0, damage_taken = 0, just_guards = 0, blocks = 0, dodges = 0, damage_dealt = 0, strikes = 0 }
    self.hero = PortalHero(self, workshop)
    self.boss = PortalBoss(self, expedition.boss)
    self.skills = PortalSkills(self)
    self.resonance = PortalResonance(self)
    self.style = PortalStyle()
end

function PortalCombat:in_intro()
    return self.intro > 0
end

function PortalCombat:update(dt, intent)
    if self.outcome ~= nil then
        return
    end
    if self.intro > 0 then
        self.intro = math.max(0, self.intro - dt)
        return
    end
    local resonance = self.resonance
    if resonance.freeze > 0 then                                -- 공명 필살기 발동 순간: 암전 · 정지
        resonance.freeze = math.max(0, resonance.freeze - dt)
        return
    end
    if intent ~= nil and intent.ultimate and resonance:fire() then
        self.style:add("resonance")
        return
    end
    self.time = self.time + dt
    self.skills:update(dt)
    self.hero:update(dt, intent or {})
    self.boss:update(dt)
    self:_update_shots(dt)
    PortalPatterns.update_hazards(self, dt)
    resonance:update(dt)
    self.style:update(dt)
    if self.hero.dead then
        self:_finish("lost")
    elseif self.boss.dead then
        self:_finish("won")
    end
end

function PortalCombat:_finish(outcome)
    self.outcome = outcome
    self.style:finish()
    EventBus.emit("portal:ended", { outcome = outcome, boss = self.expedition.boss, time = self.time, finisher = self.finisher })
end

-- 보스를 친다 (치명타 · 추가 효과). 실제로 깎인 체력
function PortalCombat:strike_boss(damage, opts)
    local boss, hero = self.boss, self.hero
    if boss.dead or boss.airborne then
        return 0
    end
    opts = opts or {}
    local mult, crit = 1, false
    if opts.source ~= "reflect" then
        mult, crit = hero:roll_crit()
    end
    local dealt = boss:take_damage(damage * mult, { overdrive = hero:is_overdrive(), skill = opts.source == "skill" })
    if opts.burn ~= nil then
        boss:burn(hero:attack_power() * opts.burn.share, opts.burn.time)
    end
    if opts.stagger ~= nil then
        boss:hit_stagger(opts.stagger)
    end
    if opts.lifesteal ~= nil then
        hero.hp = math.min(hero.max_hp, hero.hp + dealt * opts.lifesteal)
    end
    self.stats.damage_dealt, self.stats.strikes = self.stats.damage_dealt + dealt, self.stats.strikes + 1
    if boss.dead and self.finisher == nil then
        self.finisher = opts.source or "attack"          -- 마무리 타격 (도전과제 — 공명 필살기로 끝냄)
    end
    if dealt > 0 then
        self.resonance:on_strike(opts.source, opts.combo)
        self.style:on_strike(opts.source, opts.combo)
    end
    EventBus.emit("portal:hit", { target = "boss", amount = dealt, crit = crit, source = opts.source or "attack", combo = opts.combo,
        x = boss.x, y = boss.y - boss.height * 0.55, aegis = boss.aegis ~= nil })
    return dealt
end

-- 사각 범위(가운데 cx, 폭 w, 깊이 depth) 안에 보스가 있으면 친다
function PortalCombat:strike_area(cx, cy, w, depth, damage, opts)
    local boss = self.boss
    if not boss.dead and not boss.airborne and Physics.hits_box(cx, cy, w, boss.x, boss.y, boss.width, depth) then
        self:strike_boss(damage, opts)
        return true
    end
    return false
end

function PortalCombat:spawn_shot(x, y, dir, damage)
    self.shots[#self.shots + 1] = { x = x, y = y, dir = dir, damage = damage, travelled = 0 }
end

function PortalCombat:_update_shots(dt)
    local kept, boss = {}, self.boss
    for _, shot in ipairs(self.shots) do
        local step = RANGED.speed * dt
        shot.x, shot.travelled = shot.x + shot.dir * step, shot.travelled + step
        local hit = not boss.dead and not boss.airborne
            and Physics.hits_box(shot.x, shot.y, RANGED.radius * 2, boss.x, boss.y, boss.width, Physics.DEPTH)
        if hit then
            self:strike_boss(shot.damage, { source = "attack" })
        end
        local x1, _, x2 = Physics.bounds()
        if not hit and shot.travelled < RANGED.range and shot.x > x1 - 30 and shot.x < x2 + 30 then
            kept[#kept + 1] = shot
        end
    end
    self.shots = kept
end

-- 보스 공격이 주인공에게 닿았다. 반환: "dodged" | "just" | "blocked" | "hit"
function PortalCombat:hit_hero(hit)
    local hp = self.hero.hp
    hit.damage = (hit.damage or 0) * self.damage_mult * MonsterBuffs.dealt_mult(self.boss)     -- 공격 버프 atk_x2
    local result = self.hero:take_hit(hit)
    local stats = self.stats
    stats.damage_taken = stats.damage_taken + (hp - self.hero.hp)
    if result == "hit" then
        stats.hits_taken = stats.hits_taken + 1
        self.style:on_hurt(hp - self.hero.hp, self.hero.max_hp)
    elseif result == "blocked" then
        stats.blocks = stats.blocks + 1
    elseif result == "dodged" then
        stats.dodges = stats.dodges + 1
    elseif result == "just" then
        stats.just_guards = stats.just_guards + 1
        self:just_guard()
    end
    return result
end

-- 저스트 가드: 보스의 활성 버프 하나 해제(방어막부터 — 패치 E) + 황금 충격파 반격 + 보스 경직 + 아이기스 파훼 게이지
function PortalCombat:just_guard()
    local hero, boss = self.hero, self.boss
    EventBus.emit("portal:just_guard", { x = hero.x, y = hero.y, facing = hero.facing, bx = boss.x, by = boss.y })
    local dispelled = MonsterBuffs.dispel_one(boss)
    if dispelled ~= nil then
        EventBus.emit("monster:buff_dispelled", { monster = boss, buff = dispelled, x = boss.x, y = boss.y - boss.height * 0.6, portal = true })
    end
    self.resonance:gain("just_guard")
    self.style:add("just_guard")
    if math.abs(boss.x - hero.x) <= BLOCK.shock_range and Physics.depth_ok(hero.y, boss.y, Physics.DEPTH * 2) then
        self:strike_boss(hero:attack_power() * BLOCK.shock_mult, { source = "guard" })
        boss:hit_stagger(BLOCK.stagger)
    end
    if boss.spec.aegis ~= nil then
        boss:add_gauge(boss.spec.aegis.gauge.just_guard)
    end
end

-- 저스트 가드로 막은 탄을 되받아친다: 황금빛으로 보스에게 되돌아간다 (systems/PortalPatterns 가 부른다)
function PortalCombat:parry(h)
    local boss = self.boss
    local dx, dy = Physics.direction(boss.x - h.x, boss.y - h.y)
    local speed = math.sqrt(h.vx * h.vx + h.vy * h.vy) * PARRY.speed
    h.vx, h.vy, h.reflected, h.done, h.life = dx * speed, dy * speed, true, false, 3
    self.stats.parries = (self.stats.parries or 0) + 1
    EventBus.emit("portal:reflected", { x = h.x, y = h.y })
end

-- 되받아친 탄이 보스에 닿았다: 반사 피해 · 경직 · 아이기스 큰 파쇄
function PortalCombat:parry_hit(h)
    local dealt = self:strike_boss(self.hero:attack_power() * PARRY.attack_mult + h.damage * PARRY.bullet_mult,
        { source = "parry", stagger = PARRY.stagger })
    self.boss:add_gauge(PARRY.aegis_gauge)
    EventBus.emit("portal:parry_hit", { x = self.boss.x, y = self.boss.y - self.boss.height * 0.5, amount = dealt })
end

-- 균열 장막(E): 받은 피해의 일부를 보스에게 되돌린다
function PortalCombat:reflect(amount)
    self:strike_boss(amount, { source = "reflect" })
end

-- 그로기 · 격파: 깔려 있던 장판 · 탄막을 거둔다
function PortalCombat:clear_hazards()
    self.hazards = {}
end

return PortalCombat

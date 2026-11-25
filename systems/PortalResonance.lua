-- systems/PortalResonance.lua
-- 진열장 공명 필살기 (systems/PortalCombat 이 소유 — combat.resonance, 수치 data/portal_combat.lua 의 resonance). 그리기 금지.
--   포탈 안에서는 진열장이 쏘지 않는다. 대신 주인공의 활약(gain — 기본 공격 적중 · 콤보 3타 · 스킬 적중 · 저스트 가드 · 반사 적중)이
--   공명 게이지(0 ~ full)를 채우고, 가득 차면 fire() — freeze 초 동안 결투가 멈추고(암전) 그 뒤 공방 5x5 진열장의 작동 중인 무기들이
--   주인공 등 뒤에 영체(spirits)로 줄지어 떠올라(rise) spacing 초 간격으로 보스에게 날아간다(travel).
--   한 발 = 그 무기의 공격력(Item:attack — 등급 · 세척 · 강화) × share, 봉인 공명 슬롯이 점화된 칸이면 x lit_mult (영체도 황금빛).
--   진열장에 무기가 하나도 없으면(빈 진열장 · --portal gear=none) 공방 영체 망치 fallback.count 발 = 주인공 공격력 × fallback.mult.
--   발마다 보스의 균열 아이기스 파훼 게이지 aegis_gauge (스승 2페이즈 돌파 수단).
-- 이벤트: "portal:resonance_fired" { count, x, y, fallback } · "portal:resonance_hit" { lit, x, y } (피해는 portal:hit source "resonance")

local Class = require("lib.classic")
local EventBus = require("core.EventBus")
local Grid = require("systems.Grid")
local PORTAL = require("data.portal_combat")
local EVOLUTION = require("data.weapon_evolution")

local PortalResonance = Class:extend()

local SPEC = PORTAL.resonance

function PortalResonance:new(combat)
    self._combat = combat
    self.gauge, self.freeze, self.fired = 0, 0, 0
    self.spirits = {}           -- { item?, lit, damage, delay, t, x, y, slot, state = "rise" | "fly" | "done" }
end

function PortalResonance:ready()
    return self.gauge >= SPEC.full and #self.spirits == 0
end

function PortalResonance:ratio()
    return math.min(1, self.gauge / SPEC.full)
end

-- 게이지를 채운다 (kind = data 의 gain 키)
function PortalResonance:gain(kind, times)
    local amount = (SPEC.gain[kind] or 0) * (times or 1)
    if amount > 0 and #self.spirits == 0 then
        self.gauge = math.min(SPEC.full, self.gauge + amount)
    end
end

-- 기본 공격 적중 (콤보 3타 덤) · 스킬 적중 · 반사 적중
function PortalResonance:on_strike(source, combo)
    if source == "attack" then
        self:gain("attack")
        if combo == #PORTAL.hero.melee.combo then
            self:gain("combo")
        end
    elseif source == "skill" then
        self:gain("skill")
    elseif source == "parry" then
        self:gain("reflect")
    end
end

-- 공방 진열장 무기 → 영체 목록 { item, lit, damage } (공격력 순, max_spirits 개)
function PortalResonance.volley(workshop, hero_attack)
    local list, trace = {}, workshop.master_trace
    for index = 1, Grid.SIZE do
        local item = workshop.inventory:get("grid", index)
        if item ~= nil and item:is_weapon() and not item:is_worn_out() then
            local lit = trace ~= nil and trace:is_lit(index)
            local star = EVOLUTION.resonance[item:star_level()] or 1          -- 4 · 5성 무기의 영체는 더 세다
            list[#list + 1] = { item = item, lit = lit, index = index,
                damage = item:attack() * SPEC.share * (lit and SPEC.lit_mult or 1) * star }
        end
    end
    table.sort(list, function(a, b) return a.damage > b.damage or (a.damage == b.damage and a.index < b.index) end)
    while #list > SPEC.max_spirits do
        table.remove(list)
    end
    if #list == 0 then
        for _ = 1, SPEC.fallback.count do
            list[#list + 1] = { item = nil, lit = false, damage = hero_attack * SPEC.fallback.mult, fallback = true }
        end
    end
    return list
end

-- 발동. 성공 여부 (게이지가 덜 찼거나 결투가 끝났으면 false)
function PortalResonance:fire()
    local combat = self._combat
    if not self:ready() or combat.outcome ~= nil or combat.hero.dead then
        return false
    end
    local hero = combat.hero
    local list = PortalResonance.volley(combat.workshop, hero:attack_power())
    for i, spirit in ipairs(list) do
        spirit.slot, spirit.t, spirit.state = i, 0, "rise"
        spirit.delay = SPEC.rise + (i - 1) * SPEC.spacing
        spirit.x, spirit.y = hero.x, hero.y
        self.spirits[#self.spirits + 1] = spirit
    end
    self.gauge, self.freeze, self.fired = 0, SPEC.freeze, self.fired + 1
    EventBus.emit("portal:resonance_fired", { count = #list, x = hero.x, y = hero.y, fallback = list[1].fallback == true })
    return true
end

-- 진행 (freeze 동안은 PortalCombat 이 결투를 멈춘다)
function PortalResonance:update(dt)
    local combat, kept = self._combat, {}
    for _, spirit in ipairs(self.spirits) do
        spirit.t = spirit.t + dt
        if spirit.state == "rise" and spirit.t >= spirit.delay then
            spirit.state, spirit.t = "fly", 0
        elseif spirit.state == "fly" and spirit.t >= SPEC.travel then
            spirit.state = "done"
            local boss = combat.boss
            if not boss.dead then
                combat:strike_boss(spirit.damage, { source = "resonance" })
                boss:add_gauge(SPEC.aegis_gauge)
                EventBus.emit("portal:resonance_hit", { lit = spirit.lit, x = boss.x, y = boss.y - boss.height * 0.5 })
            end
        end
        if spirit.state ~= "done" then
            kept[#kept + 1] = spirit
        end
    end
    self.spirits = kept
end

-- 그림용: 영체의 지금 위치 (등 뒤 줄 → 보스)
function PortalResonance:spirit_position(spirit)
    local hero, boss = self._combat.hero, self._combat.boss
    local row, col = (spirit.slot - 1) % 4, math.floor((spirit.slot - 1) / 4)
    local hx = hero.x - hero.facing * (40 + col * 34)
    local hy = hero.y - 150 - row * 34 + col * 10
    if spirit.state == "rise" then
        local k = math.min(1, spirit.t / math.max(0.01, spirit.delay))
        return hx, hero.y - 60 + (hy - hero.y + 60) * (1 - (1 - k) ^ 3), 0
    end
    local k = math.min(1, spirit.t / SPEC.travel)
    local bx, by = boss.x, boss.y - boss.height * 0.5
    return hx + (bx - hx) * k, hy + (by - hy) * k - math.sin(k * math.pi) * 40, k
end

return PortalResonance

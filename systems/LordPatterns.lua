-- systems/LordPatterns.lua
-- 분기 군주 (패치 G — 30 · 60 · 90 · 120일 …의 대보스 자리, 수치 data/enemies.lua 의 lord_patterns). 그리기 없음.
-- systems/BossPatterns 가 PATTERNS.lord 를 다른 보스 패턴과 같은 수명주기(init · update · damaged · killed)로 돌린다.
--   능력 줄(kind): seal(진열장 무기 칸 봉인 — combat.webs, 골렘 거미줄과 같은 클릭 해제) · aura(주변 아군 + 자신에게 버프 —
--   systems/MonsterBuffs) · summon(소환) · hex(끈끈이 / 저주 낙인 — combat.buffs.hexes:throw) · reflect(받는 피해 일부를 방벽으로) ·
--   regen(최대 체력 비율 회복) · immune(물리 ↔ 원소 면역 교대). 간격은 그 달 기믹 강도로 나누고, 격노(체력 enrage.at 이하) 뒤
--   x haste 로 더 짧아지며 이동 x speed.
-- 이벤트: "boss:lord_ability" { monster, kind, buff?, hex?, count, x, y } · "boss:lord_enraged" { monster, x, y } ·
--         "combat:lord_slain" { monster, stones, gold, catalyst, x, y } (그 밖: boss:web_spun · boss:summoned · boss:reflected ·
--         boss:immunity_changed · monster:hex_thrown 은 기존 연출을 그대로 쓴다)

local EventBus = require("core.EventBus")
local Grid = require("systems.Grid")
local MonsterBuffs = require("systems.MonsterBuffs")
local Calendar = require("systems.Calendar")
local ENEMIES = require("data.enemies")

local LordPatterns = { PATTERNS = {} }

local DATA = ENEMIES.lord_patterns

local function abilities(monster)
    return DATA[monster.type_id] or {}
end

local function emit(monster, kind, extra)
    local payload = { monster = monster, kind = kind, x = monster.x, y = monster.y }
    for key, value in pairs(extra or {}) do
        payload[key] = value
    end
    EventBus.emit("boss:lord_ability", payload)
end

local ACT = {}

function ACT.seal(self, monster, spec)
    local combat, inventory, sealed = self._combat, self._workshop.inventory, 0
    for _ = 1, spec.count do
        local candidates = {}
        for index = 1, Grid.SIZE do
            local item = inventory:get("grid", index)
            if item ~= nil and item:is_weapon() and combat.webs[index] == nil then
                candidates[#candidates + 1] = index
            end
        end
        local index = self._rng:pick(candidates)
        if index ~= nil then
            combat:spin_web(index, spec.clicks, spec.duration)
            sealed = sealed + 1
            local x, y = Grid.cell_center(index)
            EventBus.emit("boss:web_spun", { index = index, x = x, y = y, clicks = spec.clicks, from_x = monster.x, from_y = monster.y })
        end
    end
    return sealed > 0
end

function ACT.aura(self, monster, spec)
    local allies = self._combat.buffs:allies(monster, spec.radius)
    self._rng:shuffle(allies)
    MonsterBuffs.apply(monster, spec.buff)
    for i = 1, math.min(spec.count, #allies) do
        MonsterBuffs.apply(allies[i], spec.buff)
    end
    emit(monster, "aura", { buff = spec.buff, count = math.min(spec.count, #allies) + 1 })
    return true
end

function ACT.summon(self, monster, spec)
    local raised = 0
    for i = 1, spec.count do
        local offset = (i - (spec.count + 1) / 2) * monster.radius * 1.4
        raised = raised + (self._combat:summon(spec.type, monster.x + monster.radius, monster.y + offset) and 1 or 0)
    end
    if raised > 0 then
        EventBus.emit("boss:summoned", { count = raised, x = monster.x, y = monster.y })
    end
    return raised > 0
end

function ACT.hex(self, monster, spec)
    local thrown = 0
    for _ = 1, spec.count do
        thrown = thrown + (self._combat.buffs.hexes:throw(monster, spec.hex) and 1 or 0)
    end
    return thrown > 0
end

function ACT.reflect(_, monster, spec, state)
    monster.shield_time = spec.time
    state.reflect_ratio, state.reflect_left = spec.ratio, spec.cap * (monster.intensity or 1)
    EventBus.emit("boss:shield_raised", { monster = monster, time = spec.time, x = monster.x, y = monster.y })
    return true
end

function ACT.regen(_, monster, spec)
    if monster.hp >= monster.max_hp then
        return false
    end
    monster.hp = math.min(monster.max_hp, monster.hp + monster.max_hp * spec.ratio)
    emit(monster, "regen", { count = 1 })
    return true
end

function ACT.immune(_, monster)
    monster.immunity = monster.immunity == "physical" and "elemental" or "physical"
    EventBus.emit("boss:immunity_changed", { monster = monster, immunity = monster.immunity, x = monster.x, y = monster.y })
    return true
end

LordPatterns.PATTERNS.lord = {
    init = function(_, state, monster)
        state.timers, state.enraged = {}, false
        for i, spec in ipairs(abilities(monster)) do
            state.timers[i] = spec.first or spec.every
            if spec.kind == "immune" then
                monster.immunity = "physical"
            end
        end
    end,
    update = function(self, monster, state, dt)
        local enrage = DATA.enrage
        if not state.enraged and monster.hp <= monster.max_hp * enrage.at then
            state.enraged = true
            monster.speed = monster.speed * enrage.speed
            EventBus.emit("boss:lord_enraged", { monster = monster, x = monster.x, y = monster.y })
        end
        local haste = (state.enraged and enrage.haste or 1) / (monster.intensity or 1)
        for i, spec in ipairs(abilities(monster)) do
            state.timers[i] = state.timers[i] - dt
            if state.timers[i] <= 0 then
                state.timers[i] = spec.every * haste
                ACT[spec.kind](self, monster, spec, state)
            end
        end
    end,
    damaged = function(self, monster, state, amount)
        if (monster.shield_time or 0) > 0 and amount > 0 and (state.reflect_left or 0) > 0 then
            local reflected = math.min(amount * state.reflect_ratio, state.reflect_left)
            state.reflect_left = state.reflect_left - reflected
            self._reflected = self._reflected + reflected
            if self._reflected >= 1 then
                local whole = math.floor(self._reflected)
                self._reflected = self._reflected - whole
                self._workshop:damage_hp(whole, "reflect")
                EventBus.emit("boss:reflected", { amount = whole, x = monster.x, y = monster.y })
            end
        end
    end,
    killed = function(self, monster)
        local reward, workshop = DATA.reward, self._workshop
        local gold = math.floor((reward.gold + reward.gold_per_month * (Calendar.month(workshop.day) - 1)) * workshop:gold_growth() + 0.5)
        workshop:add_stones(reward.stones, "drop")
        workshop:add_gold(gold, "lord")
        if workshop.evolution ~= nil and reward.catalyst ~= nil then
            workshop.evolution:add_catalyst(reward.catalyst, 1)
        end
        EventBus.emit("combat:lord_slain", { monster = monster, stones = reward.stones, gold = gold, catalyst = reward.catalyst,
            x = monster.x, y = monster.y })
    end,
}

return LordPatterns

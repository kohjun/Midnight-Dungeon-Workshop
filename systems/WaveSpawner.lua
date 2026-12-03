-- systems/WaveSpawner.lua
-- 밤 웨이브 스폰 스케줄 (data/waves.lua · 몬스터 스펙 data/enemies.lua).
--   일반 스폰: 실효 일차(wave_day = 1 + (일차-1) × 난이도 pace)에 따라 간격·체력·구성·동시 출현 수가 변한다
--   밤 길이(duration — 실효 일차 · 난이도 night_bonus, systems/WaveCrowd)의 스폰 창을 파도형 4단(data/waves.lua 의 phases:
--   선봉 → 고속 · 원거리 러시 → 중장갑 압박 → 새벽 직전 총공세)으로 나눠, 단계마다 스폰 간격 · 구성(mix)이 바뀌고
--   단계가 시작될 때 돌격 무리(Pack Burst)가 포탈에서 한꺼번에 나온다 (wave_marks = 2~4단 시작 시각 — 새벽 막대 눈금).
--   중간급 3역할(tier = "mid")은 난이도 night.mid_mix 배 가중치로 섞이고, 일반 · 무리 몬스터는 variance 만큼 이동속도 · 체력이 흩어진다.
--   월말(10·20·30…일) 대보스 · 월 중순(5·15·25…일) 중간 보스: 각각 4종을 차례로 돈다. 달이 지날수록 체력·기믹 강도 상승 (monster.intensity).
-- 날마다 강해지는 마물 (systems/WaveCrowd.threat): 첫날부터 매 밤 체력 · 방벽 피해 · 이동속도가 오르고(실효 일차 late.from 뒤로는
--   late 배율까지), 우두머리는 그 밤의 체력 배율 × 달별 escalation 체력 · 방벽 피해는 달별 배율만 · 이동속도는 원래대로.
-- 하룻밤 상한(systems/WaveCrowd): 일반 스폰 + 돌격 무리가 crowd_cap 을 넘으면 마릿수를 줄이고 정예 비중·개별 체력으로 메운다
-- 수정자: 겨울 · 포탈 간섭(체력·방어력 defense = 받는 피해 감소). make(type, x, y) 는 소환(해골·졸개)용.
-- 속성 저항 개체(systems/MonsterResist): 일반 · 무리 · 소환 몬스터 중 그 밤 비중(resist_share — 달력 일차)만큼이 종류별 저항을 받는다.

local Class = require("lib.classic")
local Monster = require("entities.Monster")
local Calendar = require("systems.Calendar")
local WaveCrowd = require("systems.WaveCrowd")
local MonsterResist = require("systems.MonsterResist")
local ENEMIES = require("data.enemies")
local WAVES = require("data.waves")
local LAYOUT = require("data.layout")

local WaveSpawner = Class:extend()

local PORTAL = LAYOUT.night.portal            -- 몬스터는 포탈 아치 중심에서 나온다
local FIELD = LAYOUT.night.field              -- 몬스터가 걷는 길 (스폰 Y 범위)
local FIELD_SCALE = LAYOUT.night.field_scale  -- 넓어진 밤 레인만큼 몬스터 크기·속도 배율

local function cycle_pick(list, day, spec)
    if day < math.max(1, spec.offset) or (day - spec.offset) % spec.every ~= 0 then
        return nil
    end
    local index = math.floor((day - spec.offset) / spec.every) + (spec.offset > 0 and 1 or 0)
    if index < 1 then
        return nil
    end
    return list[(index - 1) % #list + 1]
end

-- 그 일차의 분기 군주 (30 · 60 · 90 · 120 …일 — data/waves.lua 의 lord, 없으면 nil)
function WaveSpawner.lord_for(day)
    local spec = WAVES.lord
    if spec ~= nil and day >= spec.every and day % spec.every == 0 then
        return WAVES.lord_cycle[(math.floor(day / spec.every) - 1) % #WAVES.lord_cycle + 1]
    end
end

-- 그 일차의 월말 대보스 (10·20·30…일, 없으면 nil — 분기 군주의 날은 군주가 그 자리에 나오고, 대보스 순번에서 빠진다:
-- 10 골렘 · 20 약탈자 · 30 군주 · 40 사령술사 · 50 균열 군주 · 60 군주 … — 60일 계약에도 4종이 모두 나온다)
function WaveSpawner.boss_for(day)
    local lord = WaveSpawner.lord_for(day)
    if lord ~= nil or cycle_pick(WAVES.boss_cycle, day, WAVES.boss) == nil then
        return lord
    end
    local lords = WAVES.lord ~= nil and math.floor(day / WAVES.lord.every) or 0
    local index = math.floor((day - WAVES.boss.offset) / WAVES.boss.every) - lords
    return WAVES.boss_cycle[(index - 1) % #WAVES.boss_cycle + 1]
end

-- 그 일차의 월 중순 중간 보스 (5·15·25…일, 없으면 nil)
function WaveSpawner.midboss_for(day)
    return cycle_pick(WAVES.midboss_cycle, day, WAVES.midboss)
end

-- 그 밤의 우두머리: 종류, "boss" | "midboss" (없으면 nil)
function WaveSpawner.headliner(day)
    local boss = WaveSpawner.boss_for(day)
    if boss ~= nil then return boss, "boss" end
    local midboss = WaveSpawner.midboss_for(day)
    return midboss, midboss and "midboss" or nil
end

-- 그 일차의 보스·중간 보스 기믹 강도 (1 = 첫 달)
function WaveSpawner.intensity(day)
    local esc = WAVES.escalation
    return math.min(esc.max, 1 + esc.per_month * (Calendar.month(day) - 1))
end

-- schedule: { boss = { at, hp_mult }, midboss = { at, hp_mult }, rules = 난이도 규칙(rules.night = { bonus, mid_mix, variance }) }
-- modifiers: { hp_mult, speed_mult, defense } (없으면 nil), wave_day: 웨이브 강도의 실효 일차 (생략하면 day)
function WaveSpawner:new(day, rng, schedule, modifiers, wave_day)
    modifiers = modifiers or {}
    wave_day = wave_day or day
    self._rng = rng
    self._headliner = nil
    local kind_type, kind = WaveSpawner.headliner(day)
    local rules = schedule and kind and schedule[kind]
    local difficulty = schedule and schedule.rules and schedule.rules.night or {}
    if rules ~= nil then
        local esc = WAVES.escalation
        local months = Calendar.month(day) - 1
        local lord = ENEMIES.monsters[kind_type].lord and WAVES.lord or {}             -- 분기 군주: 그 위에 더 곱한다
        self._headliner = { at = rules.at, type = kind_type, kind = kind, intensity = WaveSpawner.intensity(day),
            hp_mult = (rules.hp_mult or 1) * (1 + esc.hp_per_month * months) * (lord.hp_mult or 1),
            damage_mult = (rules.damage_mult or 1) * (1 + (esc.damage_per_month or 0) * months) * (lord.damage_mult or 1) }
    end
    self.duration = WaveCrowd.night_duration(wave_day, difficulty.bonus)    -- 새벽 시각 (Combat 이 읽는다)
    self._window = WaveCrowd.spawn_window(self.duration)
    local variance = WAVES.variance
    self._variance = math.min(variance.max, variance.base + variance.per_wave_day * (wave_day - 1)) * (difficulty.variance or 1)
    self._interval = WaveCrowd.interval(wave_day)
    self._timer = WAVES.first_delay
    self._elapsed = 0
    self.threat = WaveCrowd.threat(wave_day, modifiers.endless, (modifiers.hp_ramp or 1) * (modifiers.month_hp or 1))    -- 날마다 강해지는 마물 (밤 시작 알림 · 새벽 막대가 읽는다)
    self._hp_scale = self.threat.hp * (modifiers.hp_mult or 1)
    self._damage_scale = self.threat.damage * (modifiers.damage_mult or 1)
    self._speed_mult = modifiers.speed_mult or 1
    self._defense = modifiers.defense or 0
    self._group = WaveCrowd.group(wave_day)
    self._quota = 0                       -- 상한 때 일반 스폰 몫을 고르게 나누는 누적 몫 (난수 없음)
    self._wave_day = wave_day
    self._phase = 0
    self.spawned = 0                      -- 이번 밤에 나온 일반·무리 몬스터 수 (스모크 테스트·밸런스 보고)
    self.resist_share = MonsterResist.share(day, schedule and schedule.rules and schedule.rules.days)
    self._resist = MonsterResist.Ledger(self.resist_share)

    self._entries = {}
    for _, id in ipairs(ENEMIES.monster_order) do
        local spec = ENEMIES.monsters[id]
        if wave_day >= spec.min_day then
            local mix = spec.tier == "mid" and (difficulty.mid_mix or 1) * (modifiers.endless and modifiers.endless.mid_mix or 1) or 1
            self._entries[#self._entries + 1] = { id = id, weight = (spec.weight + spec.weight_growth * (wave_day - 1)) * mix }
        end
    end
    self.crowd = WaveCrowd.apply(self._entries, wave_day, self.duration)
    self:_enter_phase(1)
end

-- index 번째 웨이브 단계로: 스폰 간격 배율 · 구성 가중치(mix)를 바꾼다
function WaveSpawner:_enter_phase(index)
    local phase = WAVES.phases[index]
    local mix = phase.mix or {}
    self._phase, self._phase_interval, self._phase_entries = index, self._interval * phase.interval, {}
    for _, entry in ipairs(self._entries) do
        self._phase_entries[#self._phase_entries + 1] = { id = entry.id, weight = entry.weight * (mix[entry.id] or 1) }
    end
end

-- 2~4단 웨이브가 시작되는 시각(초) 목록 — 밤 화면 새벽 막대의 눈금 (ui/DawnBar)
function WaveSpawner:wave_marks()
    local marks = {}
    for index = 2, #WAVES.phases do
        marks[#marks + 1] = WAVES.phases[index].from * self._window
    end
    return marks
end

-- 그 밤의 예상 구성 (난수 없음 — 생성자가 만든 표 그대로: 단계마다 스폰 간격 · 구성 가중치 · 돌격 무리 · 하룻밤 상한).
-- 낮 웨이브 제보(systems/WaveIntel)가 쓴다. { counts = { [id] = 예상 마릿수 }, total, headliner = { type, kind } | nil }
function WaveSpawner:plan()
    local counts, total = {}, 0
    local function spread(entries, amount)
        local sum = 0
        for _, entry in ipairs(entries) do
            sum = sum + entry.weight
        end
        for _, entry in ipairs(sum > 0 and entries or {}) do
            local share = amount * entry.weight / sum
            counts[entry.id], total = (counts[entry.id] or 0) + share, total + share
        end
    end
    for index, phase in ipairs(WAVES.phases) do
        self:_enter_phase(index)
        local following = WAVES.phases[index + 1]
        local seconds = ((following and following.from or 1) - phase.from) * self._window
        if phase.pack ~= nil then
            local pool = {}
            for _, entry in ipairs(self._entries) do
                for _, id in ipairs(phase.pack.types) do
                    pool[#pool + 1] = entry.id == id and entry or nil
                end
            end
            spread(#pool > 0 and pool or self._entries, math.floor(WaveCrowd.pack_size(phase.pack, self._wave_day) / self.crowd.ratio))
        end
        spread(self._phase_entries, seconds / self._phase_interval * self._group / self.crowd.ratio)
    end
    self:_enter_phase(1)
    local scale = total > self.crowd.cap and self.crowd.cap / total or 1
    for id, count in pairs(counts) do
        counts[id] = count * scale
    end
    local head = self._headliner
    return { counts = counts, total = total * scale, headliner = head and { type = head.type, kind = head.kind } or nil }
end

function WaveSpawner:has_boss_pending()
    return self._headliner ~= nil
end

-- 이번 밤에 더 나올 몬스터가 없다 (스폰 창·돌격 무리가 지났고 우두머리도 나왔다). 소환(해골·졸개)은 우두머리가 살아 있는 동안만
function WaveSpawner:is_done()
    return self._headliner == nil and self._elapsed > self._window and self._phase >= #WAVES.phases
end

-- 겨울 방어력 (받는 피해 감소, systems/DamageRules) + 분기 군주의 고정 방어력(spec.armor)
function WaveSpawner:_armor(monster)
    local defense = self._defense + (monster.spec.armor or 0)
    if defense > 0 then
        monster.defense = defense
    end
    return monster
end

-- damage_mult: 방벽 피해 배율 (생략하면 그 밤 일반 몬스터 배율 · 위협 이동속도, 우두머리는 달별 배율 · 원래 속도)
function WaveSpawner:_spawn(id, x, y, hp_mult, damage_mult)
    local speed = self._speed_mult * (damage_mult and 1 or self.threat.speed)
    local monster = Monster(id, x, y, self._hp_scale * (hp_mult or 1), self._rng:float(0, math.pi * 2), speed, FIELD_SCALE)
    monster.damage = monster.damage * (damage_mult or self._damage_scale)
    monster.threat, monster.threat_percent = self.threat.visual, self.threat.percent    -- 위협 연출 · 툴팁 (ui/LaneView · MonsterTooltip)
    if damage_mult == nil then            -- 우두머리는 저항이 없다
        self._resist:apply(monster)
    end
    return self:_armor(monster)
end

-- 이번 프레임에 새로 등장한 몬스터 목록 (없으면 nil)
function WaveSpawner:update(dt)
    self._elapsed = self._elapsed + dt
    local spawned = {}
    local head = self._headliner
    if head ~= nil and self._elapsed >= head.at then
        self._headliner = nil
        local radius = ENEMIES.monsters[head.type].radius * FIELD_SCALE
        local monster = self:_spawn(head.type, PORTAL.x + radius * 0.5, FIELD.y + FIELD.h / 2, head.hp_mult, head.damage_mult)
        monster.intensity = head.intensity
        spawned[#spawned + 1] = monster
    end
    local following = WAVES.phases[self._phase + 1]
    if following ~= nil and self._elapsed >= following.from * self._window then
        self:_enter_phase(self._phase + 1)
        if following.pack ~= nil then
            self:_spawn_pack(following.pack, spawned)
        end
    end
    if self._elapsed <= self._window then
        self._timer = self._timer - dt
        if self._timer <= 0 then
            self._timer = self._timer + self._phase_interval
            self._quota = self._quota + self._group / self.crowd.ratio
            local count = math.floor(self._quota + 1e-9)
            self._quota = self._quota - count
            for order = 1, math.min(count, self.crowd.cap - self.spawned) do
                spawned[#spawned + 1] = self:_spawn_one(order)
            end
        end
    end
    return #spawned > 0 and spawned or nil
end

-- 돌격 무리: 정해진 종류 중 지금 나올 수 있는 것(없으면 웨이브 구성)에서 골라 포탈 앞에 한 줄로
function WaveSpawner:_spawn_pack(pack, out)
    local count = math.min(math.floor(WaveCrowd.pack_size(pack, self._wave_day) / self.crowd.ratio), self.crowd.cap - self.spawned)
    local pool = {}
    for _, entry in ipairs(self._entries) do
        for _, id in ipairs(pack.types) do
            if entry.id == id then
                pool[#pool + 1] = entry
            end
        end
    end
    if #pool == 0 then
        pool = self._entries
    end
    for i = 1, count do
        local id = self._rng:weighted_pick(pool).id
        local y = FIELD.y + FIELD.h * ((i - 0.5) / count) + self._rng:float(-8, 8)
        out[#out + 1] = self:_vary(self:_spawn(id, PORTAL.x + (i % 3) * WAVES.pack_spacing, y, self.crowd.hp_mult))
        self.spawned = self.spawned + 1
    end
end

-- 소환 몬스터 (같은 밤의 체력·속도 배율)
function WaveSpawner:make(type_id, x, y)
    assert(ENEMIES.monsters[type_id] ~= nil, "WaveSpawner: unknown monster '" .. tostring(type_id) .. "'")
    return self:_spawn(type_id, x, y)
end

-- 일반 · 무리 몬스터의 이동속도 · 체력 편차 (실효 일차 · 난이도만큼 넓어진다)
function WaveSpawner:_vary(monster)
    local spread = self._variance
    if spread > 0 then
        monster.speed = monster.speed * (1 + self._rng:float(-spread, spread))
        local hp = 1 + self._rng:float(-spread, spread)
        monster.max_hp, monster.hp = monster.max_hp * hp, monster.hp * hp
    end
    return monster
end

function WaveSpawner:_spawn_one(order)
    local id = self._rng:weighted_pick(self._phase_entries).id
    local radius = ENEMIES.monsters[id].radius * FIELD_SCALE
    local x = PORTAL.x + (order - 1) * radius * 2.5
    local y = self._rng:float(FIELD.y, FIELD.y + FIELD.h)
    self.spawned = self.spawned + 1
    return self:_vary(self:_spawn(id, x, y, self.crowd.hp_mult))
end

return WaveSpawner

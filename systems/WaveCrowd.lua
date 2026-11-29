-- systems/WaveCrowd.lua
-- 하룻밤 몬스터 수 상한 (data/waves.lua 의 crowd_cap) — systems/WaveSpawner 가 부른다.
--   밤 길이(night_duration — 실효 일차 · 난이도 보너스) · 스폰 창 · 웨이브 단계 구간(phase_span)도 여기서 계산한다.
--   계획 물량 = 일반 스폰(단계마다 구간 ÷ 단계 간격 × 한 번에 나오는 수) + 단계 돌격 무리. 상한 per_night 를 넘으면 넘는 비율
--   r = 계획 / 상한 만큼 마릿수를 1/r 로 줄이고, 대신 정예 가중치를 x(1 + elite_weight × (r - 1)) 로 올린 뒤
--   개별 체력 배율 hp_mult = 1 + hp_share × (r × 원래 평균 체력 / 정예를 늘린 평균 체력 - 1) 을 곱한다. hp_share = 1 이면 그 밤의
--   총 체력(계획 물량 × 평균 체력)이 그대로다 — 다만 적고 단단한 몬스터는 연쇄·범위 무기에 덜 맞아 더 어려워지므로, 밸런스 시뮬로
--   맞춘 hp_share(1 보다 작게)로 실제 전투 난이도를 예전과 같게 둔다. 우두머리는 상한 밖, 소환은 그 밤 전체 total 까지 (Combat:summon).
--   상한 안의 밤(r = 1)은 예전과 똑같이 나온다 (마릿수 · 구성 · 체력 · 난수 소비 모두).

local ENEMIES = require("data.enemies")
local WAVES = require("data.waves")

local WaveCrowd = {}

-- 그 실효 일차 밤의 마물 강화 (첫날부터 매 밤 오른다 — data/waves.lua 의 hp_growth · threat · late):
--   { hp, damage, speed (배율), percent = 화면 "위협도 N%"(체력 배율 × 100), visual = 위협 연출 0~1 }
--   endless: 심연 무한 모드 강화 { hp, damage } (systems/EndlessMode.night_scaling — 계약 런은 nil)
--   ramp: 일차 체력 곡선 배율 (systems/DayHpRamp — 생략하면 1)
function WaveCrowd.threat(wave_day, endless, ramp)
    local grow, threat = math.max(0, wave_day - 1), WAVES.threat
    local late = math.max(0, wave_day - WAVES.late.from)
    local hp = (1 + WAVES.hp_growth * grow) * (1 + WAVES.late.hp * late) * (endless and endless.hp or 1) * (ramp or 1)
    return {
        hp = hp,
        damage = (1 + threat.damage_growth * grow) * (1 + WAVES.late.damage * late) * (endless and endless.damage or 1),
        speed = 1 + math.min(threat.speed_max, threat.speed_growth * grow),
        percent = math.floor(hp * 100 + 0.5),
        visual = math.min(1, grow / threat.visual_full),
    }
end

-- 일반 스폰 간격(초)과 한 번에 나오는 수
function WaveCrowd.interval(wave_day)
    return math.max(WAVES.interval_min, WAVES.interval_start - WAVES.interval_decay * (wave_day - 1))
end

function WaveCrowd.group(wave_day)
    return 1 + math.floor((wave_day - 1) / WAVES.group_every_days)
end

-- 돌격 무리 하나의 계획 마릿수 (상한 전)
function WaveCrowd.pack_size(pack, wave_day)
    return math.floor(pack.count + pack.per_day * (wave_day - 1))
end

-- 밤 길이(새벽 시각, 초): 실효 일차가 오를수록 길어지고(상한 night.max) 난이도 night_bonus 를 더한다
function WaveCrowd.night_duration(wave_day, bonus)
    local night = WAVES.night
    return math.min(night.max, night.base + night.per_wave_day * (wave_day - 1)) + (bonus or 0)
end

function WaveCrowd.spawn_window(duration)
    return duration * WAVES.spawn_share
end

-- index 번째 웨이브 단계가 차지하는 스폰 창 구간 [from, to) 초
function WaveCrowd.phase_span(index, window)
    local following = WAVES.phases[index + 1]
    return WAVES.phases[index].from * window, following and following.from * window or window
end

-- 그 실효 일차 밤의 계획 물량 (일반 + 단계 돌격 무리, 상한 전 — 우두머리·소환 제외). duration 을 빼면 기본 밤 길이
function WaveCrowd.planned(wave_day, duration)
    local window = WaveCrowd.spawn_window(duration or WaveCrowd.night_duration(wave_day))
    local interval, events, packs, phase = WaveCrowd.interval(wave_day), 0, 0, 1
    local at = WAVES.first_delay                  -- 다음 일반 스폰 시각 (WaveSpawner:update 와 같은 순서: 단계 전환 → 그 단계 간격)
    while at <= window do
        while WAVES.phases[phase + 1] ~= nil and at >= WAVES.phases[phase + 1].from * window do
            phase = phase + 1
        end
        events = events + 1
        at = at + interval * WAVES.phases[phase].interval
    end
    for _, step in ipairs(WAVES.phases) do
        if step.pack ~= nil then
            packs = packs + WaveCrowd.pack_size(step.pack, wave_day)
        end
    end
    return events * WaveCrowd.group(wave_day) + packs
end

-- 가중치로 본 평균 기본 체력 (entries = { { id, weight } })
local function average_hp(entries)
    local hp, weight = 0, 0
    for _, entry in ipairs(entries) do
        hp = hp + entry.weight * ENEMIES.monsters[entry.id].hp
        weight = weight + entry.weight
    end
    return weight > 0 and hp / weight or 1
end

-- 그 밤의 상한 계획 { planned, cap, ratio, elite_mult, hp_mult }. entries(웨이브 구성)의 정예 가중치를 그 자리에서 올린다
function WaveCrowd.apply(entries, wave_day, duration)
    local cap = WAVES.crowd_cap
    local planned = WaveCrowd.planned(wave_day, duration)
    local ratio = math.max(1, planned / cap.per_night)
    if ratio <= 1 then
        return { planned = planned, cap = cap.per_night, ratio = 1, elite_mult = 1, hp_mult = 1 }
    end
    local elite_mult = 1 + cap.elite_weight * (ratio - 1)
    local base = average_hp(entries)
    for _, entry in ipairs(entries) do
        if ENEMIES.monsters[entry.id].elite then
            entry.weight = entry.weight * elite_mult
        end
    end
    return { planned = planned, cap = cap.per_night, ratio = ratio, elite_mult = elite_mult,
        hp_mult = 1 + cap.hp_share * (ratio * base / average_hp(entries) - 1) }
end

return WaveCrowd

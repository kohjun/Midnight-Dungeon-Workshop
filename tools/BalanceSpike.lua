-- tools/BalanceSpike.lua
-- 밸런스 시뮬레이터의 '폭발력 · 체험판 이정표' 기록과 보고 (tools/BalanceReport 가 track · report 를 부른다). 읽기만 한다.
--   폭발 : 한 밤에 BURST_WINDOW 초 안에 BURST_KILLS 마리 이상이 쓰러지는 순간(웨이브가 통째로 증발하는 장면) — 밤당 횟수 ·
--          그런 순간이 있었던 밤의 몫 · 처음 나온 일차
--   화력 : 밤이 시작될 때 진열장의 실효 화력(무기마다 공격력 × 연사 — 시너지 · 강화 · 세척 배율이 실린 Grid 통계)을
--          그 밤 마물 체력 배율(WaveCrowd.threat.hp)로 나눈 값. 런마다 최고값을 모아 P50 · P90 과 그 비(P90 / P50)
--          = 같은 계약 안에서 강한 빌드와 보통 빌드의 차이 (클수록 '사기 빌드'가 난다)
--   체험판 이정표(30일 안): 처음 +5 · 처음 각성 · 감정 적발(위조 · 저주 · 균열) 수 · 10 · 20 · 30일 대보스 처치
-- 실험: BALANCE_CEILING=1 이면 tools/BalanceForge 가 +10 까지 파괴 위험을 감수하고 키운다 (천장 측정 — 수치는 바꾸지 않는다).

local BalanceSpike = {}

local CHAIN = require("data.ui").chain           -- 화면의 연쇄 카운터와 같은 폭발 기준
local BURST_KILLS, BURST_WINDOW = CHAIN.burst, CHAIN.window
local DEMO_DAYS = 30
local BOSS_DAYS = { 10, 20, 30 }

local function showcase_power(w)
    local grid, sum = w:grid_stats(), 0
    for _, item in ipairs(grid.order) do
        local stat = grid.stats[item]
        if item:is_weapon() and stat ~= nil then
            sum = sum + (stat.attack or 0) * (stat.fire_rate or 0)
        end
    end
    return sum
end

local function first(record, key, day)
    if record[key] == nil then
        record[key] = day
    end
end

function BalanceSpike.track(w, record, on)
    local kills = {}
    record.bursts, record.burst_nights, record.catches, record.peak_power = 0, 0, 0, 0
    record.boss_days, record._burst_night, record._burst_until = {}, false, -1
    on("phase:night_started", function()
        kills, record._burst_night, record._burst_until = {}, false, -1
        local threat = w.combat.threat and w.combat.threat.hp or 1
        record.peak_power = math.max(record.peak_power, showcase_power(w) / math.max(0.01, threat))
    end)
    on("combat:monster_killed", function(p)
        local now = w.combat.elapsed or 0
        kills[#kills + 1] = now
        while #kills > 0 and now - kills[1] > BURST_WINDOW do
            table.remove(kills, 1)
        end
        if #kills >= BURST_KILLS and now > record._burst_until then
            record.bursts = record.bursts + 1
            record._burst_until = now + BURST_WINDOW
            first(record, "first_burst", w.day)
            if not record._burst_night then
                record._burst_night = true
                record.burst_nights = record.burst_nights + 1
            end
        end
        if p.monster ~= nil and p.monster:is_boss() then
            record.boss_days[w.day] = true
        end
    end)
    on("forge:succeeded", function(p)
        if p.level >= 5 then
            first(record, "first_plus5", w.day)
        end
    end)
    on("forge:awakened", function() first(record, "first_awaken", w.day) end)
    for _, event in ipairs({ "appraisal:flaw_revealed", "appraisal:forgery_revealed" }) do
        on(event, function()
            if w.day <= DEMO_DAYS then
                record.catches = record.catches + 1
            end
        end)
    end
end

local function quantile(sorted, q)
    if #sorted == 0 then
        return 0
    end
    return sorted[math.max(1, math.min(#sorted, math.floor(q * (#sorted - 1) + 1.5)))]
end

local function share(records, test)
    local n = 0
    for _, r in ipairs(records) do
        if test(r) then
            n = n + 1
        end
    end
    return #records > 0 and math.floor(n / #records * 100 + 0.5) or 0
end

local function median_of(records, key)
    local list = {}
    for _, r in ipairs(records) do
        if r[key] ~= nil then
            list[#list + 1] = r[key]
        end
    end
    table.sort(list)
    return #list > 0 and quantile(list, 0.5) or nil
end

function BalanceSpike.report(emit, records)
    local nights, bursts, peaks = 0, 0, {}
    for _, r in ipairs(records) do
        nights, bursts = nights + (r.crowd_nights or 0), bursts + (r.bursts or 0)
        peaks[#peaks + 1] = r.peak_power or 0
    end
    table.sort(peaks)
    local p50, p90 = quantile(peaks, 0.5), quantile(peaks, 0.9)
    local burst_nights = 0
    for _, r in ipairs(records) do
        burst_nights = burst_nights + (r.burst_nights or 0)
    end
    emit("spike: bursts/night %.2f (%d+ kills in %.1fs) | nights with a burst %d%% | first burst day median %s | "
        .. "peak power/threat P50 %.0f P90 %.0f (spread x%.2f)", nights > 0 and bursts / nights or 0, BURST_KILLS, BURST_WINDOW,
        nights > 0 and math.floor(burst_nights / nights * 100 + 0.5) or 0, tostring(median_of(records, "first_burst") or "-"),
        p50, p90, p50 > 0 and p90 / p50 or 0)
    local bosses = {}
    for _, day in ipairs(BOSS_DAYS) do
        bosses[#bosses + 1] = string.format("D%d %d%%", day, share(records, function(r) return (r.boss_days or {})[day] end))
    end
    local catches = 0
    for _, r in ipairs(records) do
        catches = catches + (r.catches or 0)
    end
    emit("demo (first %d days): +5 %d%% (median day %s) | awakening %d%% (median day %s) | UV catches/run %.1f | burst %d%% | "
        .. "big bosses %s", DEMO_DAYS,
        share(records, function(r) return r.first_plus5 ~= nil and r.first_plus5 <= DEMO_DAYS end),
        tostring(median_of(records, "first_plus5") or "-"),
        share(records, function(r) return r.first_awaken ~= nil and r.first_awaken <= DEMO_DAYS end),
        tostring(median_of(records, "first_awaken") or "-"), #records > 0 and catches / #records or 0,
        share(records, function(r) return r.first_burst ~= nil and r.first_burst <= DEMO_DAYS end), table.concat(bosses, " "))
end

return BalanceSpike

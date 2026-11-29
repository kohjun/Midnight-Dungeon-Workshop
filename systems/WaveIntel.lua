-- systems/WaveIntel.lua
-- 낮 웨이브 제보: 오늘 밤 몰려올 웨이브의 핵심 특성 (수치 data/wave_intel.lua — 화면 ui/WaveIntelView). 그리기 금지.
--   실제 밤과 같은 인자(systems/Combat:start — 일차 · 보스 일정 · 밤 수정자 · 실효 일차)로 WaveSpawner 를 만들어 plan() 의
--   예상 마릿수를 읽는다 — 생성자는 난수를 쓰지 않으므로 게임 난수 스트림 · 결정론과 무관하고, 표가 실제 밤과 100% 같다.
--   today(workshop): 그날 낮의 제보 (일차 · 포탈 원정 여부로 캐시). 포탈 원정 밤(PortalExpedition.tonight)이면 nil.
--   report = { day, total, duration, threat, counts, top = { { id, count, share } }, groups = { [특성] = 비중 | 마릿수 },
--              traits = { 주 특성, 부 특성? }, advice, headliner = { type, kind } | nil,
--              resists = { { kind, share } } (속성 저항 개체 비중 큰 순 — systems/MonsterResist.forecast),
--              resist = 지배적 저항 속성 kind | nil (비중 INTEL.resist.share 이상) }

local WaveSpawner = require("systems.WaveSpawner")
local MonsterResist = require("systems.MonsterResist")
local LaneBuffSkills = require("systems.LaneBuffSkills")
local PortalExpedition = require("systems.PortalExpedition")
local ENEMIES = require("data.enemies")
local INTEL = require("data.wave_intel")

local WaveIntel = {}

-- 그날 밤의 웨이브 생성기 (Combat:start 와 같은 인자, rng 없음 — plan · 표 읽기 전용)
function WaveIntel.spawner(workshop, day)
    day = day or workshop.day
    local schedule = { boss = workshop.boss_rules, midboss = workshop.midboss_rules, rules = workshop.rules }
    local wave_day = workshop.wave_day and workshop:wave_day(day) or day
    return WaveSpawner(day, nil, schedule, workshop:night_modifiers(), wave_day)
end

local function group_count(counts, id)
    local sum = 0
    for _, monster in ipairs(INTEL.groups[id] or {}) do
        sum = sum + (counts[monster] or 0)
    end
    return sum
end

-- plan(WaveSpawner:plan()) → 특성 · 권장 · 상위 구성 · 속성 저항 (resist_share: 그 밤 저항 개체 비중 — 생략하면 0)
function WaveIntel.analyze(plan, resist_share)
    local total = math.max(plan.total, 1e-9)
    local report = { total = plan.total, counts = plan.counts, groups = {}, traits = {}, top = {}, headliner = plan.headliner }
    report.resists = MonsterResist.forecast(plan.counts, resist_share or 0)
    local lead = report.resists[1]
    report.resist = lead ~= nil and lead.share >= INTEL.resist.share and lead.kind or nil
    for _, trait in ipairs(INTEL.traits) do
        local count = group_count(plan.counts, trait.id)
        local value = trait.count ~= nil and count or count / total
        report.groups[trait.id] = value
        if value >= (trait.count or trait.share) and #report.traits < 2 then
            report.traits[#report.traits + 1] = trait.id
            report.advice = report.advice or trait.advice
        end
    end
    if #report.traits == 0 then
        report.traits[1], report.advice = INTEL.fallback.id, INTEL.fallback.advice
    end
    local head = plan.headliner
    if head ~= nil then                     -- 우두머리 밤: 그 패턴의 권장이 먼저
        local pattern = ENEMIES.monsters[head.type].pattern
        report.advice = INTEL.headliner[head.kind] and INTEL.headliner[head.kind][pattern] or report.advice
    end
    for _, id in ipairs(ENEMIES.monster_order) do
        local count = plan.counts[id] or 0
        if count > 0 then
            report.top[#report.top + 1] = { id = id, count = count, share = count / total }
        end
    end
    table.sort(report.top, function(a, b)
        if a.count ~= b.count then
            return a.count > b.count
        end
        return a.id < b.id
    end)
    while #report.top > INTEL.top do
        table.remove(report.top)
    end
    return report
end

-- 그날 낮의 제보 (포탈 원정 밤 · 밤 · 결과가 난 공방이면 nil)
function WaveIntel.today(workshop)
    if workshop.phase ~= "day" or workshop.result ~= nil or PortalExpedition.tonight(workshop) ~= nil then
        return nil
    end
    local cache = workshop._wave_intel
    if cache ~= nil and cache.day == workshop.day then
        return cache.report
    end
    local spawner = WaveIntel.spawner(workshop)
    local report = WaveIntel.analyze(spawner:plan(), spawner.resist_share)
    report.day, report.duration, report.threat = workshop.day, spawner.duration, spawner.threat.percent
    report.casters = LaneBuffSkills.expected(report.counts or {}, workshop.day, report.headliner and report.headliner.type)
    workshop._wave_intel = { day = workshop.day, report = report }
    return report
end

return WaveIntel

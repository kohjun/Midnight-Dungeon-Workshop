-- systems/MonsterResist.lua
-- 몬스터 속성 저항 (종류별 저항 data/enemies.lua 의 resist · 그 밤 저항 개체 비중 data/waves.lua 의 resist). 그리기 금지.
--   share(day, contract_days) : 그 밤 저항 개체 비중 0~1 — 1 ~ early_days 일은 early_share, 그 뒤 ramp 일까지 full_share 로 오른다
--   Ledger(share) : 종류마다 누적 몫으로 고르게 저항 개체를 정한다 (난수 없음 — 웨이브 난수 소비 순서는 그대로) — ledger:apply(monster)
--   cut(monster, kind) : 그 몬스터가 그 피해 종류에서 깎는 비율 (0 = 저항 없음 — 면역은 없다, systems/DamageRules 가 쓴다)
--   forecast(counts, share) : 예상 구성(WaveSpawner:plan 의 counts)의 속성별 저항 개체 비중 { { kind, share }, … } (큰 순) —
--     낮 웨이브 제보(systems/WaveIntel)가 쓴다

local Class = require("lib.classic")
local ENEMIES = require("data.enemies")
local WAVES = require("data.waves")

local MonsterResist = {}

local RULES = WAVES.resist

-- 그 일차 밤의 저항 개체 비중 (contract_days: 계약 일수 — 무한 모드에서 계약 뒤는 full_share)
function MonsterResist.share(day, contract_days)
    if day <= RULES.early_days then
        return RULES.early_share
    end
    local finish = math.max(RULES.ramp_min, math.floor((contract_days or RULES.ramp_min) * RULES.ramp_share + 0.5))
    local t = math.min(1, (day - RULES.early_days) / math.max(1, finish - RULES.early_days))
    return RULES.early_share + (RULES.full_share - RULES.early_share) * t
end

function MonsterResist.kinds()
    return RULES.kinds
end

local Ledger = Class:extend()

function Ledger:new(share)
    self._share = share or 0
    self._acc = {}
end

-- 저항이 있는 종류면 누적 몫이 1 을 넘을 때마다 그 개체가 저항을 받는다 (monster.resist = { kind, cut })
function Ledger:apply(monster)
    local resist = monster.spec.resist
    if resist == nil or self._share <= 0 then
        return monster
    end
    local acc = (self._acc[monster.type_id] or RULES.first) + self._share
    if acc >= 1 then
        acc = acc - 1
        monster.resist = resist
    end
    self._acc[monster.type_id] = acc
    return monster
end

MonsterResist.Ledger = Ledger

function MonsterResist.cut(monster, kind)
    local resist = monster.resist
    return (resist ~= nil and resist.kind == kind) and resist.cut or 0
end

-- counts: { [몬스터 id] = 예상 마릿수 } → 속성별 저항 개체 비중(전체 마릿수 대비) 큰 순
function MonsterResist.forecast(counts, share)
    local by_kind, total = {}, 0
    for _, id in ipairs(ENEMIES.monster_order) do
        local count = counts[id] or 0
        local resist = ENEMIES.monsters[id].resist
        total = total + count
        if resist ~= nil then
            by_kind[resist.kind] = (by_kind[resist.kind] or 0) + count * share
        end
    end
    local list = {}
    for order, kind in ipairs(RULES.kinds) do
        if (by_kind[kind] or 0) > 0 then
            list[#list + 1] = { kind = kind, share = by_kind[kind] / math.max(1, total), order = order }
        end
    end
    table.sort(list, function(a, b)
        if a.share ~= b.share then
            return a.share > b.share
        end
        return a.order < b.order
    end)
    return list
end

return MonsterResist

-- systems/UpgradeEffects.lua
-- 공방 개조 트리의 전투 · 진열장 수정자 (systems/WorkshopUpgrades 가 생성자에서 subscribe — owner = 개조 객체). 그리기 금지.
--   synergy_mult        : "grid:compute_stats" — 그 공방 진열장 유물의 시너지 보너스 몫(attack · rate · income 배율 − 1, 1 보다 클 때만 —
--                         저주 인접 x0.75 같은 감소는 그대로, effects/Helpers 의 scaled 와 같은 규칙)을 키운다 (유물 효과 수정자 뒤에 — priority -10)
--   overclock_wear_cut  : "combat:wear_check" — 그 공방의 과부하 마모 가속분 extra 에 곱한다
--   wall_guard          : "combat:wall_hit" — 그 공방 방벽에 부딪힌 몬스터 피해를 그 비율만큼 줄인다
-- 나머지 효과(UV · 정화수 · 흥정 · 희귀 등장 · 강화 보정 · 내구도 · 주인공)는 각 시스템이 WorkshopUpgrades:stat 로 직접 읽는다.

local EventBus = require("core.EventBus")

local UpgradeEffects = {}

function UpgradeEffects.subscribe(upgrades, workshop)
    EventBus.subscribe("grid:compute_stats", function(p)
        local mult = upgrades:stat("synergy_mult", 1)
        if mult == 1 or p.inventory ~= workshop.inventory then
            return
        end
        local function boost(value)
            return value > 1 and 1 + (value - 1) * mult or value
        end
        for _, stat in pairs(p.stats) do
            stat.attack_mult, stat.rate_mult, stat.income_mult = boost(stat.attack_mult), boost(stat.rate_mult), boost(stat.income_mult)
        end
    end, { owner = upgrades, priority = -10 })
    EventBus.subscribe("combat:wear_check", function(p)
        if p.workshop == workshop then
            p.extra = p.extra * upgrades:stat("overclock_wear_cut", 1)
        end
    end, { owner = upgrades })
    EventBus.subscribe("combat:wall_hit", function(p)
        if p.combat ~= nil and p.combat == workshop.combat then
            p.damage = p.damage * (1 - upgrades:stat("wall_guard", 0))
        end
    end, { owner = upgrades })
end

return UpgradeEffects

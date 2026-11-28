-- systems/effects/ImpactEffects.lua
-- 타격감 효과 (무기 원형의 effects 에서 쓴다, 직접 타격에만):
--   knockback : 중량 물리 무기 — 맞은 적을 포탈 쪽(오른쪽)으로 distance(× field_scale) 밀어낸다.
--               정예·보스는 data/combat.lua 의 knockback 저항만큼 덜 밀리고(Monster:knock_back), 사거리 한계선 밖으로는 밀리지 않는다
--   splash    : 화염 무기 — 맞은 지점 반경 radius(× field_scale) 안의 다른 적에게 이번 피해의 ratio 만큼 화염 피해 (Combat:splash_from)
-- 수정자(priority ≥ 0)가 피해를 확정한 뒤에 실행되도록 낮은 우선순위로 구독한다.

local EventBus = require("core.EventBus")
local CombatRange = require("systems.CombatRange")
local LAYOUT = require("data.layout")

local ImpactEffects = {}

local FIELD_SCALE = LAYOUT.night.field_scale
local PRIORITY = -20

-- 넉백 한계 = 그 밤의 사거리 한계선 (systems/CombatRange — 사거리 밖으로 밀어내 교착되지 않게)
local function push_limit(combat)
    if combat ~= nil and combat.range_x ~= nil then
        return combat.range_x
    end
    return CombatRange.limit_x(combat and combat._workshop)
end

function ImpactEffects.knockback(item, effect)
    return { {
        event = "combat:hit",
        priority = PRIORITY,
        fn = function(payload)
            local monster = payload.monster
            if payload.item == item and not payload.chained and not monster.dead then
                local moved = monster:knock_back(effect.distance * FIELD_SCALE, push_limit(payload.combat))
                if moved > 0 then
                    EventBus.emit("combat:knockback", { monster = monster, distance = moved, x = monster.x, y = monster.y, item = item })
                end
            end
        end,
    } }
end

function ImpactEffects.splash(item, effect)
    return { {
        event = "combat:hit",
        priority = PRIORITY,
        fn = function(payload)
            if payload.item == item and not payload.chained then
                payload.combat:splash_from(payload.monster, payload.damage * effect.ratio, effect.radius, item)
            end
        end,
    } }
end

return ImpactEffects

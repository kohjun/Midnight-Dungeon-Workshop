-- systems/effects/EvolutionEffects.lua
-- 무기 진화 3성 분기(data/weapon_evolution.lua 의 branches)의 진열장 효과 핸들러. 분기 효과는 Item:effects() 가 원형 효과 뒤에 붙여
-- ItemEffects 가 그리드 배치 중에 구독한다 (분기 중 splash · chance_chain · knockback · kill_gold_burst 는 기존 핸들러를 그대로 쓴다).
--   evo_hit_bonus   : 이 무기의 직접 타격 피해 x (1 + ratio) — vs 가 있으면 그 상태의 적에게만 ("burning" · "shocked" · "slowed")
--   evo_burn_spread : 이 무기가 친 적 둘레 radius 안의 다른 적에게 화상(dps × 강화 배율 · duration) 전이
-- 4성 액티브 스킬은 systems/WeaponSkills (Combat 소유)가 쏜다.

local LAYOUT = require("data.layout")

local EvolutionEffects = {}

local FIELD_SCALE = LAYOUT.night.field_scale
local STATES = {
    burning = function(m) return m:is_burning() end,
    shocked = function(m) return m:is_shocked() end,
    slowed = function(m) return m:is_slowed() end,
}

function EvolutionEffects.evo_hit_bonus(item, effect)
    local check = effect.vs and STATES[effect.vs] or nil
    return { {
        event = "combat:hit",
        priority = 6,
        fn = function(p)
            if p.item == item and not p.chained and (check == nil or check(p.monster)) then
                p.damage = p.damage * (1 + effect.ratio)
            end
        end,
    } }
end

function EvolutionEffects.evo_burn_spread(item, effect)
    return { {
        event = "combat:hit",
        priority = -12,
        fn = function(p)
            if p.item ~= item or p.chained then
                return
            end
            local radius = effect.radius * FIELD_SCALE
            for _, monster in ipairs(p.combat.monsters) do
                local dx, dy = monster.x - p.monster.x, monster.y - p.monster.y
                if monster ~= p.monster and not monster.dead and dx * dx + dy * dy <= (radius + monster.radius) ^ 2 then
                    monster:apply_burn(effect.dps * item:power_mult(), effect.duration, item)
                end
            end
        end,
    } }
end

return EvolutionEffects

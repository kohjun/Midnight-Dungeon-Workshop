-- systems/effects/AwakenEffects.lua
-- 강화 돌파 각성 특성(data/awakening.lua)의 진열장 효과 핸들러. 각성 특성의 effects 는 Item:effects() 가 원형 효과 뒤에 붙여
-- ItemEffects 가 그리드 배치 중에 함께 구독한다 (주인공 장착 보정은 systems/ForgeAwaken.hero_mods → HeroStats).
--   self_boost      : 이 유물 자신의 공격 · 연사 · 일일 수익 배율 (강화 배율로 키우지 않는다)
--   awaken_adjacent : 상하좌우 대상(target) 칸의 공격 · 연사 · 수익 배율 (고정 몫 — 증폭기처럼 강화 배율이 붙지 않는다)
--   grid_aura       : 진열장의 모든 무기 공격 · 모든 유물 수익 배율
--   extra_shot      : 발사할 때 chance 로 다른 적에게 공격력 × ratio 의 추가 투사체
--   chance_chain    : 직접 타격 chance 로 번개 연쇄 (count · range · 피해 × ratio)
--   chance_burn     : 직접 타격 chance 로 화상 (dps × 강화 배율)
--   kill_gold_burst : 이 무기로 처치한 몬스터 골드 × mult
--   kill_repair     : 이 무기로 처치하면 chance 로 방벽 +amount
--   doom_blast      : every 번째 발사마다 표적 자리에 반경 radius 폭발 (공격력 × mult)
--   morning_supply  : 진열 중인 아침마다 UV 배터리 · 정화수 +amount%
-- 난수는 "combat" 스트림(시드 결정론).

local EventBus = require("core.EventBus")
local RNG = require("core.RNG")
local Grid = require("systems.Grid")
local Helpers = require("systems.effects.Helpers")
local Projectiles = require("systems.Projectiles")

local AwakenEffects = {}

local function multiply(stat, effect)
    stat.attack_mult = stat.attack_mult * (effect.attack_mult or 1)
    stat.rate_mult = stat.rate_mult * (effect.rate_mult or 1)
    stat.income_mult = stat.income_mult * (effect.income_mult or 1)
end

function AwakenEffects.self_boost(item, effect)
    return { {
        event = "grid:compute_stats",
        priority = 8,
        fn = function(payload)
            local stat = payload.stats[item]
            if stat ~= nil then
                multiply(stat, effect)
            end
        end,
    } }
end

function AwakenEffects.awaken_adjacent(item, effect, ctx)
    return { {
        event = "grid:compute_stats",
        priority = 9,
        fn = function(payload)
            local index = Helpers.grid_index(ctx.inventory, item)
            for _, neighbor in ipairs(index and Grid.neighbors(index) or {}) do
                local target = ctx.inventory:get("grid", neighbor)
                local stat = target and payload.stats[target]
                if stat ~= nil and (effect.target == nil or target.category == effect.target) then
                    multiply(stat, effect)
                    Helpers.add_label_bonus(stat, item, effect)
                    payload.links[#payload.links + 1] = { from = index, to = neighbor, kind = "boost" }
                end
            end
        end,
    } }
end

function AwakenEffects.grid_aura(item, effect)
    return { {
        event = "grid:compute_stats",
        priority = 6,
        fn = function(payload)
            for other, stat in pairs(payload.stats) do
                stat.income_mult = stat.income_mult * (effect.income_mult or 1)
                if other:is_weapon() then
                    stat.attack_mult = stat.attack_mult * (effect.attack_mult or 1)
                    Helpers.add_label_bonus(stat, item, effect)
                end
            end
        end,
    } }
end

function AwakenEffects.extra_shot(item, effect, ctx)
    return { {
        event = "combat:fired",
        priority = -20,
        fn = function(p)
            if p.item ~= item or p.extra or not RNG.stream("combat"):chance(effect.chance) then
                return
            end
            local combat, stat = p.combat, ctx.workshop:grid_stats().stats[item]
            local target = stat and combat:nearest_monster(p.x, p.y, p.target)
            if target == nil then
                return
            end
            local damage = stat.attack * effect.ratio
            if item.proto.projectile == "laser" then
                Projectiles.add_beam(combat, p.x, p.y, target.x, target.y, p.color, nil, item)
                combat:damage_monster(target, damage, item, false, nil, true)
            else
                Projectiles.add_bullet(combat, item, p.x, p.y, target, damage, p.color)
            end
            EventBus.emit("combat:fired", { item = item, x = p.x, y = p.y, tx = target.x, ty = target.y, color = p.color,
                combat = combat, target = target, extra = true })
        end,
    } }
end

function AwakenEffects.chance_chain(item, effect)
    return { {
        event = "combat:hit",
        priority = -11,
        fn = function(p)
            if p.item == item and not p.chained and RNG.stream("combat"):chance(effect.chance) then
                p.combat:chain_from(p.monster, effect.count, effect.range, p.damage * effect.ratio, item)
            end
        end,
    } }
end

function AwakenEffects.chance_burn(item, effect)
    return { {
        event = "combat:hit",
        fn = function(p)
            if p.item == item and not p.chained and RNG.stream("combat"):chance(effect.chance) then
                p.monster:apply_burn(effect.dps * item:power_mult() * (p.burn_mult or 1), effect.duration, item)
            end
        end,
    } }
end

function AwakenEffects.kill_gold_burst(item, effect)
    return { {
        event = "combat:monster_killed",
        priority = 4,
        fn = function(p)
            if p.item == item then
                p.gold = p.gold * effect.mult
            end
        end,
    } }
end

function AwakenEffects.kill_repair(item, effect, ctx)
    return { {
        event = "combat:monster_killed",
        priority = -5,
        fn = function(p)
            if p.item == item and RNG.stream("combat"):chance(effect.chance) then
                ctx.workshop:heal(effect.amount, "awaken")
            end
        end,
    } }
end

function AwakenEffects.doom_blast(item, effect, ctx)
    local shots = 0
    return { {
        event = "combat:fired",
        priority = -21,
        fn = function(p)
            if p.item ~= item or p.extra then
                return
            end
            shots = shots + 1
            local stat = ctx.workshop:grid_stats().stats[item]
            if shots % effect.every == 0 and stat ~= nil then
                p.combat:damage_area(p.tx, p.ty, effect.radius, stat.attack * effect.power, item)
            end
        end,
    } }
end

function AwakenEffects.morning_supply(_, effect, ctx)
    return { {
        event = "phase:day_started",
        priority = -5,
        fn = function()
            ctx.workshop.supplies:add("uv", effect.amount, "awaken")
            ctx.workshop.supplies:add("water", effect.amount, "awaken")
        end,
    } }
end

return AwakenEffects

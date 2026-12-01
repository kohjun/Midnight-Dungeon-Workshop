-- ui/ItemChips.lua
-- 유물 툴팁의 심볼 칩 (ui/ItemTooltip — 방어구 스탯 칩과 같은 결: 심볼 + 숫자 / 짧은 낱말, 그리기는 ui/TooltipBox · ui/StatSymbols).
--   무기     : [검] 공격력 · [연사] 회/초 · [별] 진화 게이지
--   상태     : [모래시계] 마모 위험 · 완전 마모 · 불멸 (그 밖에는 없다 — 내구도 % 는 적지 않는다) · [경고] 결함 이름 / [체크] 결함 없음 / [?] 미확인
--   결함 효과 : data/items.lua 의 flaws (방어구 저주는 data/armors.lua 의 curse)에서 읽은 배율 — 가치 · 공격 · 스탯 · 마모 · 인접 · 흡수
--   가치     : [금화] 기준 가치 · [돈주머니] 처분가 · [해] 일일 수익(황금/상인 유물만) / 손님 유물 [손님] 제시 가격
--   등급 효과 : [별] 등급 효과 xN (효과 영역 맨 위 — 설명의 수치는 희귀 기준, entities/GradeEffects)
--   시너지   : [검] 공격 · [연사] 연사 · [해] 수익 · [모래시계] 마모 배율

local I18n = require("systems.I18n")
local ItemValuation = require("systems.ItemValuation")
local DayCycle = require("systems.DayCycle")
local GradeEffects = require("entities.GradeEffects")
local ARMORS = require("data.armors")
local EVOLUTION = require("data.weapon_evolution")
local UI = require("data.ui")

local ItemChips = {}

local C = UI.color
local ATTACK = { 1.0, 0.86, 0.56 }
local RATE = { 0.56, 0.90, 0.98 }
local DURABILITY = { low = C.danger, broken = C.danger, immortal = C.gold }
local EPS = 0.005

local function chip(symbol, text, color)
    return { symbol = symbol, text = text, color = color }
end

local function t(key, vars)
    return I18n.t("tooltip.chip." .. key, vars)
end

-- 배율 글자: 1.60 → "1.6", 1.35 → "1.35"
local function number(value)
    local text = string.format("%.2f", value):gsub("0+$", ""):gsub("%.$", "")
    return text
end

local function signed_percent(mult)
    local p = math.floor((mult - 1) * 100 + 0.5)
    return (p > 0 and "+" or "") .. p
end

local function gold(value)
    return math.floor(value + 0.5)
end

-- 무기 능력치 칩 (무기가 아니면 nil)
function ItemChips.weapon(item, stat)
    if not item:is_weapon() then
        return nil
    end
    local attack = stat and stat.attack or item:attack()
    local rate = stat and stat.fire_rate or item:fire_rate()
    local star, gauge = item:star_level(), nil
    if star >= EVOLUTION.max_star then
        gauge = I18n.t("evolution.max")
    elseif star >= item:max_star() then
        gauge = I18n.t("evolution.capped")
    else
        gauge = I18n.t("tooltip.gauge_value", { gauge = math.floor(item.evo_gauge or 0), need = EVOLUTION.need[star] })
    end
    return {
        chip("sword", string.format("%.1f", attack), ATTACK),
        chip("rate", I18n.t("tooltip.fire_rate_value", { value = number(rate) }), RATE),
        chip("stun", gauge, EVOLUTION.colors.star),
    }
end

-- 내구도 상태 (마모 위험 · 완전 마모 · 불멸만) + 결함
function ItemChips.state(item)
    local chips = {}
    local state = item.owned and item:durability_state() or nil
    if DURABILITY[state] ~= nil then
        chips[#chips + 1] = chip("hourglass", I18n.t("tooltip.durability_state." .. state), DURABILITY[state])
    end
    if item.flaw ~= nil and item.revealed.flaw then
        chips[#chips + 1] = chip("warn", I18n.t("flaws." .. item.flaw .. ".name"), C.danger)
    elseif item.revealed.complete then
        chips[#chips + 1] = chip("check", t("flaw_none"), C.good)
    else
        chips[#chips + 1] = chip("unknown", t("flaw_unknown"), C.text_dim)
    end
    return chips
end

-- 드러난 결함의 효과 칩 (데이터 배율에서 — 드러나지 않았으면 빈 표)
function ItemChips.flaw(item)
    local flaw = item.revealed.flaw and item:flaw_info() or nil
    if flaw == nil then
        return {}
    end
    local chips = {}
    if math.abs((flaw.value_mult or 1) - 1) > EPS then
        chips[#chips + 1] = chip("coin", t("value_pct", { value = signed_percent(flaw.value_mult) }), C.danger)
    end
    if item:is_armor() then
        local stat = (item.flaw == "curse" and ARMORS.curse.stat_mult or 1) * (flaw.attack_mult or 1)
        if math.abs(stat - 1) > EPS then
            chips[#chips + 1] = chip("shield", t("stats", { value = number(stat) }), stat > 1 and C.good or C.danger)
        end
    elseif item:is_weapon() and math.abs((flaw.attack_mult or 1) - 1) > EPS then
        chips[#chips + 1] = chip("sword", t("attack", { value = number(flaw.attack_mult) }), C.danger)
    end
    local wear = item:wear_mult()
    if math.abs(wear - 1) > EPS then
        chips[#chips + 1] = chip("hourglass", t("wear", { value = number(wear) }), C.danger)
    end
    if not item:is_armor() then                  -- 인접 효과는 진열장 위에서만 (방어구는 진열장에 못 놓는다)
        for _, effect in ipairs(flaw.effects or {}) do
            if effect.type == "adjacent_curse" then
                local key = effect.target == "weapon" and "near_weapon_attack" or "near_attack"
                chips[#chips + 1] = chip("sword", t(key, { value = signed_percent(effect.attack_mult or 1) }), C.link_boost)
            end
        end
        if math.abs((flaw.neighbor_wear or 1) - 1) > EPS then
            local key = flaw.neighbor_target == "weapon" and "near_weapon_wear" or "near_wear"
            chips[#chips + 1] = chip("hourglass", t(key, { value = number(flaw.neighbor_wear) }), C.danger)
        end
    end
    if item:is_weapon() then                     -- 흡수 진화 재료로서
        if flaw.no_absorb then
            chips[#chips + 1] = chip("stun", t("no_absorb"), C.danger)
        elseif flaw.absorb_ratio ~= nil then
            chips[#chips + 1] = chip("stun", t("absorb", { value = gold(flaw.absorb_ratio * 100) }), C.danger)
        end
    end
    return chips
end

-- 가치: 내 유물 = 기준 가치 · 처분가 · 일일 수익 / 손님 유물 = 제시 가격
function ItemChips.price(item, stat, workshop)
    if not item.owned then
        return { chip("guest", t("asking", { value = gold(item:asking_price()) }), C.gold) }
    end
    local chips = {
        chip("coin", t("value", { value = gold(ItemValuation.base_value(item)) }), C.gold),
        chip("bag", t("sale", { value = gold(workshop:sale_price(item)) }), C.gold),
    }
    if item:has_income() then                    -- 진열 일일 수익은 황금/상인 유물만 (balance.economy.income_archetypes)
        local stored = stat == nil and workshop.inventory:locate(item) == "storage" and DayCycle.storage_income(workshop, item) or 0
        local earning = stat ~= nil or stored > 0                -- 보관함은 공방 개조 '보관함 수익'이 있을 때만 번다
        local income = stat and stat.income or (stored > 0 and stored or item:base_income())
        chips[#chips + 1] = chip("sun", t(earning and "income" or "income_shelf", { value = gold(income) }), C.gold)
    end
    return chips
end

-- 등급 효과 배율 (희귀 = x1 은 적지 않는다 · 감정 전에는 진짜 등급이 새지 않게 없음) — 설명의 수치는 희귀 기준
function ItemChips.grade_effect(item)
    local mult = GradeEffects.mult(item.grade)
    if not item.revealed.grade or #(item.proto.effects or {}) == 0 or math.abs(mult - 1) < EPS then
        return nil
    end
    return { chip("stun", t("grade_effect", { value = number(mult) }), item:grade_info().color) }
end

local function mult_chip(symbol, mult, good_up)
    local color = ((mult > 1) == good_up) and C.link_boost or C.danger
    return chip(symbol, I18n.t("tooltip.mult_value", { value = number(mult) }), color)
end

-- 진열장 시너지 배율 (공격 · 연사 · 수익 · 마모) — wear = 이웃 결함이 준 마모 배율
function ItemChips.synergy(item, stat, wear)
    local chips = {}
    for _, entry in ipairs({ { "attack_mult", "sword" }, { "rate_mult", "rate" }, { "income_mult", "sun" } }) do
        local mult = stat[entry[1]] or 1
        local shown = entry[1] == "income_mult" and item:has_income() or (entry[1] ~= "income_mult" and item:is_weapon())
        if shown and math.abs(mult - 1) > EPS then
            chips[#chips + 1] = mult_chip(entry[2], mult, true)
        end
    end
    if wear > 1 + EPS then
        chips[#chips + 1] = mult_chip("hourglass", wear, false)
    end
    return chips
end

return ItemChips

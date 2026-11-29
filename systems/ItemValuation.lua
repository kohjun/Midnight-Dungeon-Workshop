-- systems/ItemValuation.lua
-- 유물의 기준 가치(정가)와 판매가 — 모든 매매가 같은 공식을 쓴다 (수치 data/balance.lua 의 economy · data/forge.lua · data/weapon_evolution.lua).
--   성급 기본가   = 원형 가치 × 진짜 등급 배율 × 세척 배율 × 결함 가치 배율 × 성급 배율(무기 1 · 3 · 9 · 36 · 180, 유물 · 방어구 1)
--   기대 강화 비용 = Σ(+1 ~ 지금 단계) (골드 + 연마석 × stone_gold) / 기본 성공률   (난이도 · 개조 보정 없는 data/forge.lua 값)
--   기준 가치     = 성급 기본가 + 기대 강화 비용 누적합
--   일반 판매가   = 기준 가치 × sale_ratio (작업대 [판매] · 처분 — 상인의 저울 · 거래 수완은 Workshop:sale_price 가 그 위에)
--   경매 시세     = 기준 가치 × 시세 비율 (systems/GuildAuction)
-- 그리기 · 이벤트 없음.

local ITEMS = require("data.items")
local FORGE = require("data.forge")
local EVOLUTION = require("data.weapon_evolution")
local ECONOMY = require("data.balance").economy

local ItemValuation = {}

-- 등급별 용광로 골드 비용 배율 (모르는 등급 · nil = 1)
function ItemValuation.grade_cost(grade)
    return (FORGE.grade_cost or {})[grade or "common"] or 1
end

-- +level 까지의 기대 강화 비용 누적합 (grade 를 주면 골드 몫에 그 등급 배율 — 생략하면 일반 등급)
function ItemValuation.forge_expectation(level, grade)
    local total, mult = 0, ItemValuation.grade_cost(grade)
    for k = 1, math.min(level or 0, FORGE.max_level) do
        local spec = FORGE.levels[k]
        total = total + (spec.gold * mult + spec.stones * ECONOMY.stone_gold) / spec.chance
    end
    return total
end

-- 성급 기본가 (grade 를 주면 그 등급으로 — 손님이 주장한 등급 추정 등, clean 을 주면 그 세척 배율로)
function ItemValuation.star_base(item, grade, clean)
    local star = EVOLUTION.value_mult[item:star_level()] or 1
    local quality = item:quality_mult()
    if grade ~= nil or clean ~= nil then
        quality = ITEMS.grades[grade or item.grade].mult * (clean or quality / ITEMS.grades[item.grade].mult)
    end
    return item.proto.value * ECONOMY.value_scale * quality * item:flaw_value_mult() * star
end

function ItemValuation.base_value(item)
    return ItemValuation.star_base(item) + ItemValuation.forge_expectation(item.level, item.grade)
end

-- 일반 판매가 (정수, 최소 1)
function ItemValuation.sale_value(item)
    return math.max(1, math.floor(ItemValuation.base_value(item) * ECONOMY.sale_ratio + 0.5))
end

-- 시세 비율 ratio 의 경매 값 (정수, 최소 1)
function ItemValuation.market_price(item, ratio)
    return math.max(1, math.floor(ItemValuation.base_value(item) * ratio + 0.5))
end

return ItemValuation

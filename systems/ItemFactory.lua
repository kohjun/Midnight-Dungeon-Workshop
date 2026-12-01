-- systems/ItemFactory.lua
-- 손님이 가져오는 미확인 유물 생성 (원형·등급·주장 등급·결함·오염도).
-- 손님은 고유 모험가 6인 중 한 명(data/adventurers.lua)이고, 그 성향(선호 아키타입·분류·모양, 오염도 범위,
-- 결함·저주·위조 확률, 전설 등급 운, 흥정 = 제시가 배율)이 유물에 반영된다.
-- 방어구(data/armors.lua)는 ARMORS.share 확률로 나온다 (등급 열 가중치 tiers — 진열장 무기·유물 수급을 해치지 않는 선).
-- 난수 소비 순서가 결정론에 영향을 주므로 원형/결함 목록은 정렬된 키로 순회한다.

local Item = require("entities.Item")
local ITEMS = require("data.items")
local ARMORS = require("data.armors")
local BALANCE = require("data.balance")
local ADVENTURERS = require("data.adventurers")
local HISTORY = require("data.customer_history")
local EVOLUTION = require("data.weapon_evolution")

local ItemFactory = {}

local function sorted_keys(map)
    local keys = {}
    for key in pairs(map) do
        keys[#keys + 1] = key
    end
    table.sort(keys)
    return keys
end

local PROTO_IDS = sorted_keys(ITEMS.prototypes)
local FLAW_IDS = sorted_keys(ITEMS.flaws)
local BASE_IDS = {}
for _, id in ipairs(PROTO_IDS) do
    if not ITEMS.prototypes[id].special then
        BASE_IDS[#BASE_IDS + 1] = id
    end
end

local ARMOR_ENTRIES = {}
for _, id in ipairs(sorted_keys(ARMORS.prototypes)) do
    ARMOR_ENTRIES[#ARMOR_ENTRIES + 1] = { id = id, weight = ARMORS.tiers[ARMORS.prototypes[id].tier].weight }
end

-- 방어구 원형 id 목록 (정렬)
function ItemFactory.armor_ids()
    local ids = {}
    for i, entry in ipairs(ARMOR_ENTRIES) do
        ids[i] = entry.id
    end
    return ids
end

-- 이번 아이템이 방어구면 그 원형 id, 아니면 nil (share = 방어구 비중, mult = 모험가 성향 배율)
local function roll_armor(rng, mult)
    if rng:chance(math.min(0.9, ARMORS.share * (mult or 1))) then
        return rng:weighted_pick(ARMOR_ENTRIES).id
    end
    return nil
end

-- 전체 원형 (특수 유물 포함)
function ItemFactory.prototype_ids()
    return PROTO_IDS
end

-- 기본 원형 24종 (특수 유물 제외)
function ItemFactory.base_ids()
    return BASE_IDS
end

-- 특수 유물(special)은 업적으로 해금된 것(unlocked[id] == true)만 나온다
function ItemFactory.available(id, unlocked)
    local proto = ITEMS.prototypes[id]
    return proto == nil or not proto.special or (unlocked ~= nil and unlocked[id] == true)       -- 방어구는 언제나 나온다
end

-- 감정·세척이 끝난 보유 유물 한 점 (시작 지급품 등)
-- 그 성급을 담을 수 있는 가장 낮은 등급 (grade 이상 — 등급 상한 data/items.lua 의 grades[].max_star)
function ItemFactory.grade_for_star(grade, star)
    for _, id in ipairs(ITEMS.grade_order) do
        local spec = ITEMS.grades[id]
        if spec.rank >= ITEMS.grades[grade].rank and (spec.max_star or 5) >= star then
            return id
        end
    end
    return ITEMS.grade_order[#ITEMS.grade_order]
end

function ItemFactory.make_ready(id, grade, level)
    local item = Item(id, { grade = grade, contamination = 0 })
    item.owned = true
    item.level = level or 0
    item.revealed.grade, item.revealed.flaw, item.revealed.complete = true, true, true
    for i = 1, 16 do
        item.scan_points[i] = true
    end
    return item
end

-- 무작위 보유 유물 (상점·봉인 상자 보상). 고유 저주 원형은 제외한다
-- allow_armor = false 면 방어구는 나오지 않는다 (둘 자리가 없을 때)
function ItemFactory.ready_item(rng, grade, level, unlocked, allow_armor)
    local armor = allow_armor ~= false and roll_armor(rng) or nil
    if armor ~= nil then
        return ItemFactory.make_ready(armor, grade, level)
    end
    local entries = {}
    for _, id in ipairs(PROTO_IDS) do
        local proto = ITEMS.prototypes[id]
        if proto.innate_flaw == nil and ItemFactory.available(id, unlocked) then
            entries[#entries + 1] = { id = id, weight = proto.weight or 1 }
        end
    end
    return ItemFactory.make_ready(rng:weighted_pick(entries).id, grade, level)
end

-- 난이도 customer 규칙이 있으면 우선, 없으면 data/balance.lua 기본값
local function setting(rules, key)
    local value = rules and rules[key]
    if value == nil then
        value = BALANCE.customer[key]
    end
    return value
end

-- 방문할 모험가 id (난이도 customer.adventurer_weights 가 방문 가중치에 곱해진다)
function ItemFactory.pick_adventurer(rng, rules)
    local bias = setting(rules, "adventurer_weights") or {}
    local entries = {}
    for _, id in ipairs(ADVENTURERS.order) do
        entries[#entries + 1] = { id = id, weight = ADVENTURERS.list[id].weight * (bias[id] or 1) }
    end
    return rng:weighted_pick(entries).id
end

local PREFERENCE_FIELDS = { archetypes = "archetype", categories = "category", shapes = "shape" }

-- 선호 분류(categories)는 세부 구분으로 견준다: 증폭기는 subtype, 그 밖에는 category
local function preferred(adventurer, proto)
    local prefers = adventurer and adventurer.prefers
    if prefers == nil then
        return false
    end
    for list_key, field in pairs(PREFERENCE_FIELDS) do
        local own = field == "category" and (proto.subtype or proto.category) or proto[field]
        for _, value in ipairs(prefers[list_key] or {}) do
            if own == value then
                return true
            end
        end
    end
    return false
end

local function trait(adventurer, key)
    return adventurer and adventurer[key] or 1
end

local function pick_prototype(rng, rules, unlocked, adventurer)
    local armor = not (rules and rules.no_armor) and roll_armor(rng, adventurer and adventurer.armor_mult) or nil
    if armor ~= nil then          -- no_armor: 주인공 장비창이 아직 잠겨 있다 (systems/RunUnlock — 3일차 아침부터 방어구 손님)
        return armor
    end
    local cursed_mult = (setting(rules, "cursed_proto_mult") or 1) * trait(adventurer, "curse_mult")
    local entries = {}
    for _, id in ipairs(PROTO_IDS) do
        local proto = ITEMS.prototypes[id]
        local weight = proto.weight or 1
        if proto.innate_flaw == "curse" then
            weight = weight * cursed_mult
        end
        if preferred(adventurer, proto) then
            weight = weight * adventurer.prefers.mult
        end
        if ItemFactory.available(id, unlocked) then
            entries[#entries + 1] = { id = id, weight = weight }
        end
    end
    return rng:weighted_pick(entries).id
end

-- 등급 가중치 진행도 0~1: 1일차 0 → grade_ramp.full_day 일차 1 (곡선 curve — 처음엔 천천히)
local function ramp_progress(day)
    local ramp = ITEMS.grade_ramp
    local p = math.max(0, math.min(1, ((day or 1) - 1) / math.max(1, ramp.full_day - 1)))
    return p ^ ramp.curve
end

local function grade_entries(day, rules, adventurer)
    local legendary_mult = (setting(rules, "legendary_mult") or 1) * trait(adventurer, "legendary_mult")
    local progress = ramp_progress(day)
    local entries = {}
    for _, id in ipairs(ITEMS.grade_order) do
        local grade = ITEMS.grades[id]
        local weight = math.max(0, grade.weight + (grade.weight_late - grade.weight) * progress)
        if id == "legendary" then
            weight = weight * legendary_mult
        end
        if grade.rank >= 2 then                                    -- 공방 개조: 고급 · 희귀 유물 등장률
            weight = weight * (rules and rules.rare_mult or 1)
        end
        entries[#entries + 1] = { id = id, weight = weight }
    end
    return entries
end

-- 손님 유물의 등급별 확률 { common = 0.72, … } (day 일차, 난이도 규칙 · 모험가 id 반영)
function ItemFactory.grade_odds(day, rules, adventurer_id)
    local entries = grade_entries(day, rules, adventurer_id and ADVENTURERS.list[adventurer_id] or nil)
    local total, odds = 0, {}
    for _, entry in ipairs(entries) do
        total = total + entry.weight
    end
    for _, entry in ipairs(entries) do
        odds[entry.id] = entry.weight / total
    end
    return odds
end

local function pick_grade(rng, day, rules, adventurer)
    return rng:weighted_pick(grade_entries(day, rules, adventurer)).id
end

local function shift_grade(grade, delta)
    local order = ITEMS.grade_order
    local rank = math.max(1, math.min(#order, ITEMS.grades[grade].rank + delta))
    return order[rank]
end

-- 사기일 때 결함 종류: 균열 · 저주 · 위조 (data/customer_history.lua 의 defects × 모험가 성향 · 난이도 flaw_weights)
local function roll_defect(rng, rules, adventurer)
    local weights = setting(rules, "flaw_weights") or {}
    local bias = { crack = trait(adventurer, "flaw_mult"), curse = trait(adventurer, "curse_mult"),
        forged = 1 / math.max(0.2, trait(adventurer, "honest_mult")) }
    local entries = {}
    for _, id in ipairs(FLAW_IDS) do
        entries[#entries + 1] = { id = id, weight = (HISTORY.defects[id] or 1) * (weights[id] or 1) * bias[id] }
    end
    return rng:weighted_pick(entries).id
end

-- 후반 · 무한 모드 손님 무기의 성급 (data/weapon_evolution.lua 의 late_stars — 일차가 모자라면 1성)
local function roll_star(rng, proto, day, endless)
    local late = EVOLUTION.late_stars
    if proto.category ~= "weapon" or (day < late.from_day and not endless) then
        return 1
    end
    for _, entry in ipairs(late.chances) do
        if rng:chance(entry.chance * (endless and late.endless_bonus or 1)) then
            return entry.star
        end
    end
    return 1
end
ItemFactory.roll_star = roll_star

local function make_grime(rng)
    local range = BALANCE.customer.grime_spots
    local spots = {}
    for i = 1, rng:int(range.min, range.max) do
        spots[i] = { x = rng:float(-0.38, 0.38), y = rng:float(-0.42, 0.42), r = rng:float(0.07, 0.17) }
    end
    return spots
end

-- rng: RNG 스트림, day: 현재 일차 (전설 확률 상승), rules: 난이도 customer 규칙 (없으면 기본값),
-- unlocked: 해금된 특수 유물 id 집합 (Workshop.unlocked_relics), adventurer_id: 방문한 모험가 (없으면 성향 없음),
-- fraud: 이번 유물이 숨은 결함(균열 · 저주) · 위조일 확률 (그 모험가의 전과 — systems/CustomerHistory, 0 이면 언제나 정직),
-- endless: 심연 무한 모드 (후반 성급 무기가 더 자주)
-- 손님은 주장 등급을 그대로 말한다 — 위조품만 진짜 등급이 한 단계 낮다. 고유 저주 원형(저주받은 단검 등)은 밝히고 판다(declared)
function ItemFactory.customer_item(rng, day, rules, unlocked, adventurer_id, fraud, endless)
    local adventurer = adventurer_id and ADVENTURERS.list[adventurer_id] or nil
    local proto_id = pick_prototype(rng, rules, unlocked, adventurer)
    local proto = Item.prototype(proto_id)
    local claimed = pick_grade(rng, day, rules, adventurer)
    local defect = rng:chance(fraud or 0) and roll_defect(rng, rules, adventurer) or nil
    local discount = HISTORY.uv_discount
    local uv_discount = rng:float(discount.min, discount.max)
    local star = roll_star(rng, proto, day, endless)
    local flaw_mark = { x = rng:float(-0.3, 0.3), y = rng:float(-0.3, 0.3) }
    local contamination = adventurer and adventurer.contamination or BALANCE.customer.contamination
    if proto.innate_flaw ~= nil then
        defect = nil
    end
    return Item(proto_id, {
        adventurer = adventurer_id,
        ask_mult = (adventurer and adventurer.haggle or 1) * (rules and rules.upgrade_ask_mult or 1),
        grade = defect == "forged" and shift_grade(claimed, -1) or claimed,
        claimed_grade = claimed,
        flaw = defect or proto.innate_flaw,
        declared = proto.innate_flaw ~= nil or nil,
        uv_discount = uv_discount,
        star = star,
        flaw_mark = flaw_mark,
        contamination = rng:int(contamination.min, contamination.max),
        grime = make_grime(rng),
    })
end

return ItemFactory

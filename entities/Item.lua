-- entities/Item.lua
-- 유물 인스턴스: 감정 상태, 오염도, 강화 단계(+0 ~ +10), 내구도(0 ~ 100%)와 파생 스탯·가격 계산.
-- 이름·설명 문구는 여기 두지 않는다 — proto_id 로 systems/I18n (I18n.item_name) 에서 조회한다.
-- 원형 수치는 data/items.lua (방어구는 data/armors.lua), 강화 배율은 data/forge.lua, 내구도 규칙은 data/durability.lua,
-- 무기 성급(1 ~ 5성 흡수 진화 — star · evo_gauge · evo_branch · evo_offer)은 data/weapon_evolution.lua, 그 밖의 배율은 data/balance.lua.
-- 기준 가치 · 판매가는 systems/ItemValuation (entities 는 systems 를 require 할 수 없다).
-- 3분류 category: "weapon"(진열장 + 주인공 무기 슬롯) · "armor"(주인공 전용, equip_slot = helmet | chest | boots) ·
--   "relic"(진열장 전용 — 증폭기는 subtype = "amplifier"). role() = 세부 구분 (weapon | amplifier | relic | armor).

local Class = require("lib.classic")
local ITEMS = require("data.items")
local ARMORS = require("data.armors")
local BALANCE = require("data.balance")
local FORGE = require("data.forge")
local DURABILITY = require("data.durability")
local AWAKENING = require("data.awakening")
local EVOLUTION = require("data.weapon_evolution")
local ItemPricing = require("entities.ItemPricing")
local GradeEffects = require("entities.GradeEffects")

local Item = Class:extend()
ItemPricing.install(Item)

local _next_uid = 0

-- 원형 표 (유물·무기 = data/items.lua, 방어구 = data/armors.lua). 없으면 nil
function Item.prototype(proto_id)
    return ITEMS.prototypes[proto_id] or ARMORS.prototypes[proto_id]
end

-- 저장된 런을 복원할 때(systems/RunSave): 새로 만드는 유물 번호가 복원한 유물 번호와 겹치지 않게
function Item.reserve_uid(uid)
    _next_uid = math.max(_next_uid, uid)
end

-- spec: { grade, claimed_grade, flaw, flaw_mark = {x, y}, contamination, grime = { {x, y, r}, ... }, star, uv_discount }
-- flaw_mark·grime 좌표는 유물 크기 1 기준 정규화 좌표 (-0.5 ~ 0.5)
function Item:new(proto_id, spec)
    local proto = Item.prototype(proto_id)
    assert(proto ~= nil, "Item: unknown prototype '" .. tostring(proto_id) .. "'")
    spec = spec or {}
    _next_uid = _next_uid + 1

    self.uid = _next_uid
    self.proto_id = proto_id
    self.proto = proto
    self.category = proto.category
    self.subtype = proto.subtype
    self.equip_slot = proto.equip_slot or (proto.category == "weapon" and "weapon" or nil)     -- 주인공 장비창 칸 (유물은 nil)
    self.element = proto.element

    self.grade = spec.grade or "common"
    self.claimed_grade = spec.claimed_grade or self.grade
    self.flaw = spec.flaw or proto.innate_flaw   -- 원형 고유 결함(저주받은 단검 등)은 항상 적용
    self.flaw_mark = spec.flaw_mark or { x = 0, y = 0 }
    self.contamination = spec.contamination or 0
    self.cleaned = self.contamination <= 0
    self.grime = spec.grime or {}
    self.adventurer = spec.adventurer             -- 가져온 모험가 id (data/adventurers.lua, 없으면 nil)
    self.ask_mult = spec.ask_mult or 1            -- 모험가의 흥정 성향 (제시가 배율)
    self.uv_discount = spec.uv_discount or 0      -- UV 로 저주 · 균열을 확인하면 제시가 할인 비율 (data/customer_history.lua)
    self.declared = spec.declared                 -- 고유 저주 원형을 손님이 밝히고 판다 (전과 아님 · 할인 없음)
    self.special_visit = spec.special_visit       -- 돌발 이벤트 손님 (하루 손님 상한에 들지 않는다)
    if self.category == "weapon" then             -- 무기 성급 1 ~ 등급 상한 (흡수 진화 게이지 — systems/WeaponEvolution)
        self.star, self.evo_gauge = math.min(spec.star or 1, ITEMS.grades[self.grade].max_star or EVOLUTION.max_star), 0
    end

    self.level = 0
    self.owned = false
    self.revealed = { grade = false, flaw = self.declared == true, complete = false }     -- 밝히고 파는 고유 저주는 처음부터 보인다
    self.scan_points = {}

    self.max_durability = DURABILITY.max              -- 0 ~ 100% (밤 전투 마모, 강화 성공으로만 100% 복구)
    self.durability = DURABILITY.max
    -- 감정 시점의 등급 배율 (강화는 data/forge.lua 의 power 배율을 따로 곱한다)
    self._grade_mult = ITEMS.grades[self.grade].mult
end

function Item:grade_info()
    return ITEMS.grades[self.grade]
end

function Item:claimed_grade_info()
    return ITEMS.grades[self.claimed_grade]
end

-- 오를 수 있는 최고 성급: 무기는 진짜 등급의 상한(data/items.lua 의 grades[].max_star — 일반 1 · 희귀 2 · 유니크 3 · 전설 5), 그 밖은 1
function Item:max_star()
    if self.category ~= "weapon" then
        return 1
    end
    return math.min(EVOLUTION.max_star, ITEMS.grades[self.grade].max_star or EVOLUTION.max_star)
end

function Item:element_info()
    return ITEMS.elements[self.element]
end

function Item:flaw_info()
    return self.flaw and ITEMS.flaws[self.flaw] or nil
end

function Item:is_weapon()
    return self.category == "weapon"
end

function Item:is_armor()
    return self.category == "armor"
end

-- 세부 구분: "weapon" | "amplifier" | "relic" | "armor"
function Item:role()
    return self.subtype or self.category
end

-- 방어구 스탯 배율: 등급 · 세척 · 강화 배율의 stat_share 몫 (저주 결함은 x curse.stat_mult · 위조는 x 위조 화력 배율)
function Item:gear_mult()
    local mult = 1 + (self:quality_mult() * self:forge_power() - 1) * ARMORS.stat_share
    return (self.flaw == "curse" and mult * ARMORS.curse.stat_mult or mult) * self:forged_mult()
end

-- 성급 (무기만 1 ~ 5, 유물 · 방어구는 1 — 예전 저장의 무기는 star 가 없어 1성)
function Item:star_level()
    return self.category == "weapon" and (self.star or 1) or 1
end

-- 위조 결함의 화력 배율 (위조가 아니면 1)
function Item:forged_mult()
    local flaw = self:flaw_info()
    return flaw and flaw.attack_mult or 1
end

function Item:is_forged()
    return self.flaw == "forged"
end

-- 방어구가 주는 스탯 { crit = …, defense = … } (배율 적용, 0% 완전 마모면 빈 표). 방어구가 아니면 nil
function Item:gear_stats()
    if not self:is_armor() then
        return nil
    end
    local stats = {}
    if not self:is_worn_out() then
        local mult = self:gear_mult()
        for key, value in pairs(self.proto.stats) do
            stats[key] = value * mult
        end
    end
    return stats
end

-- 강화 배율 (+0 = 1, +10 = x4.8) — 화력·판매가·증폭기 시너지에 곱한다
function Item:forge_power()
    return FORGE.power[self.level] or 1
end

-- 등급 × 세척 — 가치(판매가 · 기준 가치 · 일일 수익)와 방어구 스탯에 곱한다
function Item:quality_mult()
    local clean = self.cleaned and (self.clean_mult or BALANCE.appraisal.clean_mult) or 1
    return self._grade_mult * clean
end

-- 등급 × 강화 배율 — 화력(공격 · 화상 · 범위 피해)에 곱한다. 세척 배율은 화력에 붙지 않는다 (가치만)
function Item:power_mult()
    return self._grade_mult * self:forge_power()
end

-- ── 내구도 (data/durability.lua) ─────────────────────────────
-- +10 '불멸 각인': 내구도 100% 고정 · 마모 면역
function Item:is_immortal()
    return self.level >= DURABILITY.immortal_level
end

-- 0% 완전 마모 = 작동 정지 (공격·증폭·시너지·일일 수익 없음)
function Item:is_worn_out()
    return not self:is_immortal() and self.durability <= 0
end

-- "immortal" | "broken"(0%) | "low"(마모 위험, warn_below 이하) | "mid" | "ok"
function Item:durability_state()
    if self:is_immortal() then
        return "immortal"
    elseif self.durability <= 0 then
        return "broken"
    elseif self.durability <= DURABILITY.warn_below then
        return "low"
    elseif self.durability < DURABILITY.mid_below then
        return "mid"
    end
    return "ok"
end

-- 마모 속도 배율 (균열 결함은 빨리 닳는다)
function Item:wear_mult()
    local flaw = self:flaw_info()
    local mult = flaw and flaw.wear_mult or 1
    return self:is_armor() and self.flaw == "curse" and mult * ARMORS.curse.wear_mult or mult
end

-- 강화 성공: 100% 로 되돌린다
function Item:restore_durability()
    self.durability = self.max_durability
end

-- 내구도 amount %p 회복 (100% 상한 — 강화 성공의 단계별 회복, data/forge.lua 의 restore). 실제로 오른 양
function Item:repair_durability(amount)
    local before = self.durability
    self.durability = math.min(self.max_durability, self.durability + math.max(0, amount or 0))
    return self.durability - before
end

-- 위조는 화력을 크게 낮춘다 (저주 결함은 자신이 아니라 인접한 무기를 강화한다 — ItemEffects 의 adjacent_curse) · 성급 배율
function Item:attack()
    local star = EVOLUTION.attack_mult[self:star_level()] or 1
    return (self.proto.attack or 0) * self:power_mult() * self:forged_mult() * star
end

-- 초당 발사 수
function Item:fire_rate()
    return self.proto.fire_rate or 0
end

function Item:flaw_value_mult()
    local flaw = self:flaw_info()
    return flaw and flaw.value_mult or 1
end

-- 손님 제시가 (list_price · asking_price · is_forgery_revealed · is_defect_revealed) · 일일 수익(has_income · base_income)은
-- entities/ItemPricing 믹스인
-- 유물(relic — 증폭기 · 성배 · 계약서 등)은 용광로에 올릴 수 없다 (내구도는 같은 유물을 흡수해 되살린다 — systems/WeaponEvolution)
function Item:can_forge()
    return self.category ~= "relic" and self.level < FORGE.max_level
end

-- 다음 단계 강화표 (data/forge.lua 의 levels[다음 단계], +10 · 유물이면 nil)
function Item:next_forge()
    return self.category ~= "relic" and FORGE.levels[self.level + 1] or nil
end

-- 강화할 수 없는 사유 키 (할 수 있으면 nil)
function Item:forge_block()
    if self.category == "relic" then
        return "disabled.relic_no_forge"
    end
    return self.level >= FORGE.max_level and "disabled.forge_max" or nil
end

function Item:forge_chance()
    local spec = self:next_forge()
    return spec and spec.chance or 0
end

-- 진화 분기 · 4성 스킬 효과 (3성 = 고른 분기, 5성 = 두 분기 모두 — 스킬은 systems/WeaponSkills 가 쏜다)
local function evolution_effects(self, list)
    local branches = EVOLUTION.branches[self.proto.archetype]
    local star = self:star_level()
    if branches == nil or star < 3 then
        return
    end
    for _, id in ipairs(EVOLUTION.branch_order) do
        if star >= EVOLUTION.max_star or self.evo_branch == id then
            for _, effect in ipairs(branches[id]) do
                list[#list + 1] = effect
            end
        end
    end
end

-- 원형 효과 + 결함 효과 + 강화 각성 특성 + 진화 분기의 진열장 효과 (ItemEffects 가 그리드 배치 중에 구독한다).
-- 1성 무기는 원형 효과가 잠긴다 (locked_exempt — 저주 대가는 남는다)
function Item:effects()
    local list = {}
    local locked = self.category == "weapon" and self:star_level() < EVOLUTION.unlock_star
    local grade = GradeEffects.mult(self.grade)          -- 등급이 높을수록 원형 효과가 세다 (entities/GradeEffects)
    for _, effect in ipairs(self.proto.effects or {}) do
        if not locked or EVOLUTION.locked_exempt[effect.type] then
            list[#list + 1] = GradeEffects.scale(effect, grade)
        end
    end
    evolution_effects(self, list)
    local flaw = self:flaw_info()
    if flaw ~= nil then
        for _, effect in ipairs(flaw.effects or {}) do
            list[#list + 1] = effect
        end
    end
    for _, id in ipairs(self.awakenings or {}) do       -- 돌파 각성 (data/awakening.lua, systems/ForgeAwaken)
        for _, effect in ipairs(AWAKENING.traits[id].effects or {}) do
            list[#list + 1] = effect
        end
    end
    return list
end

function Item:__tostring()
    return string.format("Item(%s #%d)", self.proto_id, self.uid)
end

return Item

-- systems/WeaponEvolution.lua
-- 무기 전용 1 ~ 5성 흡수 진화 (workshop.evolution — 수치 data/weapon_evolution.lua). 그리기 금지.
--   흡수: 작업대 · 임시 거치대의 내 무기(재료)를 이미 가진 무기(기준) 위에 끌어 놓으면 Workshop:move_item 이 absorb 를 부른다 —
--         같은 원형 = unit[재료 성급] · 같은 계열(archetype)의 다른 무기 = x kin_ratio · 균열 재료 = x crack_ratio (곱한 뒤 올림) ·
--         위조 재료 = 흡수 불가(거절 토스트) · 다른 계열이면 흡수가 아니라 평소처럼 맞바꾼다. 기준 무기의 +강화 · 각성 · 내구도는 그대로.
--   골라 흡수 (ui/AbsorbSelect — 우클릭 [흡수] · 진열장/장비창 무기 끌어 놓기): can_target(item) · candidates(target) = 작업대 · 거치대 ·
--         진열장 · 장비창 · 용광로의 흡수 재료 목록 · preview(target, points) = 그만큼 채운 뒤의 성급 · 게이지 · absorb_owned(재료, 기준).
--   gain(item, points): 게이지가 need[성급] 을 넘으면 성급이 오르고 남은 몫은 이어진다 (등급 상한 — Item:max_star, 일반 1 · 희귀 2 ·
--         유니크 3 · 전설 5성 — 에 닿으면 게이지 0, 상한인 무기는 흡수 · 촉매의 기준이 될 수 없다).
--         3성에 처음 닿으면 item.evo_offer = true — 화면은 ui/EvolutionBranchModal 이 분기 2택1을 반드시 고르게 한다
--         (헤드리스 시뮬은 tools/BalanceEvolve 가 고른다). choose_branch(item, "focus" | "spread").
--   진화 촉매: catalysts = { mid, high } (포탈 결투 A / S · 고위 의뢰 · 경매) — use_catalyst(item) 가 중급부터 하나 쓴다.
--   환급: +1 이상 재료 = 기대 강화 비용 × refund_ratio 골드 (그 재료의 일반 판매가 이하 — refund(material), reason "evolution_refund").
--   유물 수선: 유물은 강화하지 않는다 — 작업대 · 거치대의 같은 원형 유물을 내 유물 위에 놓으면 재료의 내구도만큼(100% 까지) 되살린다
--         (mend_amount · wants_mend · mend → "evolution:mended" { item, material, amount, durability }).
--   이벤트: "evolution:absorbed"(refund 포함) · "evolution:star_up" · "evolution:branch_offered" · "evolution:branch_chosen" ·
--           "evolution:catalyst_gained" · "evolution:catalyst_used" · "evolution:changed"(ItemEffects 재구독 · 진열장 스탯 캐시)
-- 저장: catalysts 는 하위 시스템 값, 성급 · 게이지 · 분기는 유물의 평범한 값 (예전 저장의 무기는 star 가 없어 1성 · 게이지 0).

local Class = require("lib.classic")
local EventBus = require("core.EventBus")
local I18n = require("systems.I18n")
local ItemValuation = require("systems.ItemValuation")
local EVOLUTION = require("data.weapon_evolution")

local WeaponEvolution = Class:extend()

local SOURCES = { bench = true, storage = true }
local AREAS = { "furnace", "bench", "grid", "storage", "hero" }
local PICK_AREAS = { "bench", "storage", "grid", "hero", "furnace" }

function WeaponEvolution:new(workshop)
    self._workshop = workshop
    self.catalysts = { mid = 0, high = 0 }
end

local function reject(key, vars)
    EventBus.emit("ui:message", { text = I18n.t(key, vars), kind = "warn" })
    EventBus.emit("evolution:rejected", { reason = key })
    return false
end

-- 재료(material)를 기준(target)에 흡수하면 채워지는 게이지 (흡수할 사이가 아니면 nil, 위조면 0 · "msg.evo_forged")
function WeaponEvolution.material_points(material, target)
    if material == nil or target == nil or material == target or not material:is_weapon() or not target:is_weapon() then
        return nil
    end
    local same = material.proto_id == target.proto_id
    if not same and material.proto.archetype ~= target.proto.archetype then
        return nil
    end
    local flaw = material:flaw_info()
    if flaw ~= nil and flaw.no_absorb then
        return 0, "msg.evo_forged"
    end
    local points = EVOLUTION.unit[material:star_level()] or EVOLUTION.unit[1]
    if not same then
        points = points * EVOLUTION.kin_ratio
    end
    if flaw ~= nil and flaw.absorb_ratio ~= nil then
        points = points * flaw.absorb_ratio
    end
    return math.ceil(points - 1e-9)
end

-- 지금 성급에서 다음 성급까지 필요한 게이지 (등급 상한 — 일반 1 · 희귀 2 · 유니크 3 · 전설 5성 — 에 닿았으면 nil)
function WeaponEvolution.need(item)
    local star = item:star_level()
    return star < item:max_star() and EVOLUTION.need[star] or nil
end

-- move_item 이 흡수로 처리해야 하는가: 작업대 · 거치대의 내 무기를 같은 계열의 내 무기 위에 놓았다
function WeaponEvolution:wants_absorb(item, from_area, target)
    return SOURCES[from_area] == true and target ~= nil and target.owned and item.owned
        and WeaponEvolution.material_points(item, target) ~= nil
end

-- 유물 수선: 같은 원형의 유물(재료)이 기준 유물에 채워 주는 내구도 %p (재료의 내구도, 100% 까지 — 수선할 사이가 아니면 nil)
function WeaponEvolution.mend_amount(material, target)
    if material == nil or target == nil or material == target or material.category ~= "relic" or target.category ~= "relic"
        or material.proto_id ~= target.proto_id then
        return nil
    end
    return math.max(0, math.min(target.max_durability - target.durability, material.durability))
end

-- move_item 이 수선으로 처리해야 하는가: 작업대 · 거치대의 내 유물을 같은 원형의 내 유물 위에 놓았다
function WeaponEvolution:wants_mend(item, from_area, target)
    return SOURCES[from_area] == true and target ~= nil and target.owned and item.owned
        and WeaponEvolution.mend_amount(item, target) ~= nil
end

-- 재료 유물을 없애고 기준 유물의 내구도를 그만큼 되살린다 (가득 · 불멸이면 거절). 성공 여부
function WeaponEvolution:mend(material, target)
    local amount = WeaponEvolution.mend_amount(material, target)
    if amount == nil then
        return false
    elseif target:is_immortal() or amount <= 0 then
        return reject("msg.relic_mend_full")
    end
    self._workshop.inventory:remove(material)
    target.durability = target.durability + amount
    EventBus.emit("evolution:mended", { item = target, material = material, amount = amount, durability = target.durability })
    EventBus.emit("evolution:changed", { item = target, star = target:star_level() })      -- 0% 에서 살아나면 효과 다시 구독
    return true
end

-- 흡수의 기준이 될 수 있는가: 내 무기 · 등급 상한 미만 · 용광로 작업 중이 아님
function WeaponEvolution:can_target(item)
    return item ~= nil and item.owned == true and item:is_weapon() and item:star_level() < item:max_star()
        and not self._workshop.forge:is_locked(item)
end

-- target 에 흡수할 사이인 내 무기 목록 { item, area, index, points, reason } (위조 = points 0 · reason 거절 사유)
function WeaponEvolution:candidates(target)
    local inventory, list = self._workshop.inventory, {}
    for _, area in ipairs(PICK_AREAS) do
        for index = 1, inventory:size(area) do
            local item = inventory:get(area, index)
            if item ~= nil and item.owned and not self._workshop.forge:is_locked(item) then
                local points, reason = WeaponEvolution.material_points(item, target)
                if points ~= nil then
                    list[#list + 1] = { item = item, area = area, index = index, points = points, reason = reason }
                end
            end
        end
    end
    return list
end

-- 게이지를 points 만큼 채운 뒤의 성급 · 게이지 · 다음 성급까지 필요한 게이지(등급 상한이면 nil) — 유물은 바꾸지 않는다
function WeaponEvolution.preview(item, points)
    local cap = item:max_star()
    local star, gauge = item:star_level(), (item.evo_gauge or 0) + (points or 0)
    while star < cap and gauge >= EVOLUTION.need[star] do
        gauge, star = gauge - EVOLUTION.need[star], star + 1
    end
    return star, star >= cap and 0 or gauge, star < cap and EVOLUTION.need[star] or nil
end

-- 화면에서 고른 재료 하나를 흡수 (낮 · 둘 다 아직 칸에 있는 내 무기 · 어느 칸이든). 성공 여부
function WeaponEvolution:absorb_owned(material, target)
    local w = self._workshop
    if not w:is_day() or not self:can_target(target) or material == nil or not material.owned or w.forge:is_locked(material)
        or w.inventory:locate(material) == nil or w.inventory:locate(target) == nil then
        return false
    end
    return self:absorb(material, target)
end

-- 강화된 재료의 환급 골드: 기대 강화 비용 × refund_ratio (그 재료의 일반 판매가 이하, +0 이면 0)
function WeaponEvolution.refund(material)
    local level = material.level or 0
    if level <= 0 then
        return 0
    end
    local refund = math.floor(ItemValuation.forge_expectation(level, material.grade) * EVOLUTION.refund_ratio + 0.5)
    return math.max(0, math.min(refund, ItemValuation.sale_value(material)))
end

-- 재료를 없애고 기준 무기에 게이지를 더한다 (+1 이상 재료면 강화 비용 일부를 골드로 환급). 성공 여부 (거절이면 토스트)
function WeaponEvolution:absorb(material, target)
    local points, reason = WeaponEvolution.material_points(material, target)
    if points == nil then
        return false
    elseif reason ~= nil then
        return reject(reason)
    elseif target:star_level() >= target:max_star() then
        return reject("msg.evo_max", { max = target:max_star() })
    end
    local refund = WeaponEvolution.refund(material)
    self._workshop.inventory:remove(material)
    if refund > 0 then
        self._workshop:add_gold(refund, "evolution_refund")
    end
    EventBus.emit("evolution:absorbed", { item = target, material = material, points = points, refund = refund })
    self:gain(target, points)
    return true
end

function WeaponEvolution:gain(item, points)
    item.star, item.evo_gauge = item:star_level(), (item.evo_gauge or 0) + points
    local rose, cap = false, item:max_star()
    while item.star < cap and item.evo_gauge >= EVOLUTION.need[item.star] do
        item.evo_gauge = item.evo_gauge - EVOLUTION.need[item.star]
        item.star = item.star + 1
        rose = true
        EventBus.emit("evolution:star_up", { item = item, star = item.star })
        if item.star == 3 and item.evo_branch == nil then
            item.evo_offer = true
            EventBus.emit("evolution:branch_offered", { item = item })
        end
    end
    if item.star >= cap then                                -- 등급 상한: 게이지는 더 차지 않는다 (유니크 3성은 분기 제안이 그대로 남는다)
        item.evo_gauge = 0
    end
    if item.star >= EVOLUTION.max_star then                 -- 5성은 두 분기 모두 — 고를 것이 없다
        item.evo_offer = nil
    end
    EventBus.emit("evolution:changed", { item = item, star = item.star, rose = rose })
end

-- 3성 분기 고르기. 성공 여부
function WeaponEvolution:choose_branch(item, id)
    if item == nil or not item.evo_offer or EVOLUTION.branches[item.proto.archetype] == nil then
        return false
    end
    if EVOLUTION.branches[item.proto.archetype][id] == nil then
        return false
    end
    item.evo_branch, item.evo_offer = id, nil
    EventBus.emit("evolution:branch_chosen", { item = item, branch = id })
    EventBus.emit("evolution:changed", { item = item, star = item:star_level() })
    return true
end

-- 아직 분기를 고르지 않은 내 무기 (용광로 → 작업대 → 진열장 → 거치대 → 장비창, 없으면 nil)
function WeaponEvolution:pending()
    local inventory = self._workshop.inventory
    for _, area in ipairs(AREAS) do
        for index = 1, inventory:size(area) do
            local item = inventory:get(area, index)
            if item ~= nil and item.owned and item.evo_offer then
                return item
            end
        end
    end
    return nil
end

function WeaponEvolution:catalyst_total()
    return self.catalysts.mid + self.catalysts.high
end

function WeaponEvolution:add_catalyst(kind, count)
    if EVOLUTION.catalysts[kind] == nil or (count or 1) <= 0 then
        return
    end
    self.catalysts[kind] = self.catalysts[kind] + (count or 1)
    EventBus.emit("evolution:catalyst_gained", { kind = kind, count = count or 1 })
end

-- 촉매 하나를 그 무기에 (중급부터). 성공 여부
function WeaponEvolution:use_catalyst(item)
    if item == nil or not item.owned or not item:is_weapon() then
        return false
    elseif item:star_level() >= item:max_star() then
        return reject("msg.evo_max", { max = item:max_star() })
    end
    for _, kind in ipairs(EVOLUTION.catalyst_order) do
        if self.catalysts[kind] > 0 then
            self.catalysts[kind] = self.catalysts[kind] - 1
            EventBus.emit("evolution:catalyst_used", { item = item, kind = kind, points = EVOLUTION.catalysts[kind] })
            self:gain(item, EVOLUTION.catalysts[kind])
            return true
        end
    end
    return reject("msg.evo_no_catalyst")
end

return WeaponEvolution

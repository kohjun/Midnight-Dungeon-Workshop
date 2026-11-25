-- systems/SpecialBuyer.lua
-- 돌발 용사: 낮 영업 중 진열장의 유물 하나를 지목해 고가 매입을 제안하는 특별 방문 (workshop.buyer — 수치 data/special_buyers.lua,
-- 창 ui/SpecialBuyerModal). 그리기 금지.
--   아침(phase:day_started)마다 "buyers" 난수로 오늘 올지 · 몇 번째 거래 뒤에 올지 정한다(planned). 정규 손님 거래(매입 · 돌려보냄)를
--   세다가 그 수에 닿은 뒤, 낮 · 작업대가 비었고 · 진열장에 기준 가치 min_value 이상 유물이 있는 첫 순간 offer 를 건다(buyer:arrived).
--   special_visit — 하루 정규 손님 상한 · 호출 비용 · 손님 이력과 무관하다 (workshop.summons_today 를 건드리지 않는다).
--   accept(): 그 유물을 진열장에서 빼고 제안가를 바로 지급(buyer:accepted) / decline(): 유물은 그대로, 방문만 끝(buyer:declined).
--   밤이 시작되면 아직 답하지 않은 제안은 사라진다. 튜토리얼 동안에는 오지 않는다.
-- 저장: planned · deals · visited · offer (offer.item 은 진열장 유물을 가리킨다 — systems/RunSave 가 같은 객체로 되살린다).

local Class = require("lib.classic")
local EventBus = require("core.EventBus")
local RNG = require("core.RNG")
local ItemValuation = require("systems.ItemValuation")
local BUYERS = require("data.special_buyers")

local SpecialBuyer = Class:extend()

function SpecialBuyer:new(workshop)
    self._workshop = workshop
    self.planned, self.deals, self.visited, self.offer = nil, 0, false, nil
    self.accepted, self.declined = 0, 0          -- 이번 런의 응답 수 (밸런스 보고)
    local function on(event, fn)
        EventBus.subscribe(event, fn, { owner = self, priority = -60 })
    end
    on("phase:day_started", function() self:new_day() end)
    on("phase:night_starting", function() self.offer = nil end)
    for _, event in ipairs({ "appraisal:item_bought", "appraisal:customer_left" }) do
        on(event, function(p)
            if p.item ~= nil and not p.item.special_visit then
                self.deals = self.deals + 1
            end
            self:try_visit()
        end)
    end
    on("inventory:changed", function() self:try_visit() end)
end

function SpecialBuyer:destroy()
    EventBus.unsubscribe_owner(self)
end

-- 아침: 오늘 올지 정한다
function SpecialBuyer:new_day()
    local w = self._workshop
    self.planned, self.deals, self.visited, self.offer = nil, 0, false, nil
    local rng = RNG.stream("buyers")
    if w.day >= BUYERS.min_day and rng:chance(BUYERS.chance) then
        self.planned = rng:int(BUYERS.after_deals[1], BUYERS.after_deals[2])
    end
end

-- 지목할 수 있는 진열장 유물 { item, value } 목록 (진열장 칸 순서)
function SpecialBuyer:candidates()
    local w, list = self._workshop, {}
    for index = 1, w.inventory:size("grid") do
        local item = w.inventory:get("grid", index)
        if item ~= nil and item.owned then
            local value = ItemValuation.base_value(item)
            if value >= BUYERS.min_value then
                list[#list + 1] = { item = item, value = value }
            end
        end
    end
    return list
end

function SpecialBuyer:try_visit()
    local w = self._workshop
    if self.planned == nil or self.visited or self.offer ~= nil or self.deals < self.planned or not w:is_day()
        or w.appraisal:bench_item() ~= nil or (w.tutorial ~= nil and w.tutorial:is_active()) then
        return false
    end
    local list = self:candidates()
    if #list == 0 then
        return false
    end
    local rng = RNG.stream("buyers")
    local pick = rng:weighted_pick(list, "value")
    local ratio = rng:float(BUYERS.ratio[1], BUYERS.ratio[2])
    local hero = BUYERS.heroes[rng:int(1, #BUYERS.heroes)]
    self.visited = true
    self.offer = { item = pick.item, value = pick.value, ratio = ratio, price = math.floor(pick.value * ratio + 0.5),
        hero = hero.id, special_visit = true }
    EventBus.emit("buyer:arrived", { offer = self.offer })
    return true
end

-- 제안이 아직 유효한지 (유물이 진열장에 그대로 있는지)
function SpecialBuyer:pending()
    local offer = self.offer
    if offer == nil then
        return nil
    end
    local area = self._workshop.inventory:locate(offer.item)
    if area ~= "grid" or not self._workshop:is_day() then
        self.offer = nil
        return nil
    end
    return offer
end

function SpecialBuyer:accept()
    local offer = self:pending()
    if offer == nil then
        return false
    end
    local w = self._workshop
    self.offer, self.accepted = nil, self.accepted + 1
    w.inventory:remove(offer.item)
    w:add_gold(offer.price, "special_buyer")
    EventBus.emit("buyer:accepted", { item = offer.item, price = offer.price, ratio = offer.ratio, hero = offer.hero })
    return true
end

function SpecialBuyer:decline()
    local offer = self:pending()
    if offer == nil then
        return false
    end
    self.offer, self.declined = nil, self.declined + 1
    EventBus.emit("buyer:declined", { item = offer.item, price = offer.price, hero = offer.hero })
    return true
end

return SpecialBuyer

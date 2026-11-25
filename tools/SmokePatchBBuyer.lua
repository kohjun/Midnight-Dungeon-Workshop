-- tools/SmokePatchBBuyer.lua
-- 개편 패치 B ④ 돌발 용사 진열장 고가 매입 검사 (tools/SmokePatchB 가 부른다 — systems/SpecialBuyer · ui/SpecialBuyerModal):
--   정규 손님 거래(돌려보냄)가 정한 수에 닿고 작업대가 비면 제안 · special_visit · 하루 손님 수 · 남은 손님 그대로 · 기준 가치 × 1.2~1.6 ·
--   Enter 수락 = 진열장에서 빠지고 제안가만큼 골드 · Esc 거절 = 유물 · 골드 그대로 · 200번 제안 모두 범위 안 · 아침 확률 ≈ data 의 chance ·
--   진열장이 비었거나 튜토리얼 중이면 오지 않는다. (--shots: smoke_special_buyer.png)

local SmokePatchBBuyer = {}

local function check(condition, message)
    if not condition then
        error("SmokePatchBBuyer: " .. message, 2)
    end
end

function SmokePatchBBuyer.run(K, shots)
    local Workshop, Item = require("systems.Workshop"), require("entities.Item")
    local ItemValuation, Modal = require("systems.ItemValuation"), require("ui.SpecialBuyerModal")
    local BUYERS = require("data.special_buyers")
    local w = Workshop({ difficulty = "broker", starter = true })
    w.day = 5
    K.ready(w, "frost_crossbow", 4, 13)
    local summons, left = w.summons_today, w.appraisal:visits_left()
    w.buyer.planned, w.buyer.deals, w.buyer.visited = 1, 0, false
    w.appraisal:present_customer(Item("mana_crystal", { grade = "rare", adventurer = "bern" }))
    check(w.buyer:pending() == nil, "no offer while a guest is at the counter")
    w.appraisal:dismiss()
    local offer = w.buyer:pending()
    check(offer ~= nil and offer.special_visit and w.inventory:locate(offer.item) == "grid", "after the deal the hero points at a showcase relic")
    check(w.summons_today == summons and w.appraisal:visits_left() == left, "the special visit does not use the daily guest cap")
    check(offer.ratio >= BUYERS.ratio[1] and offer.ratio <= BUYERS.ratio[2] and offer.value == ItemValuation.base_value(offer.item)
        and offer.price == math.floor(offer.value * offer.ratio + 0.5), "offer = base value x 1.2~1.6")
    check(Modal.wants(w), "the offer window wants to open")
    local modal = Modal.open(w)
    modal:update(0.5, 0, 0)
    K.render("smoke_special_buyer.png", shots, function() modal:draw() end)
    local gold, item = w.gold, offer.item
    modal:keypressed("return")
    check(modal.closed and w.inventory:locate(item) == nil and w.gold == gold + offer.price and w.buyer:pending() == nil,
        "accepting removes the relic from the showcase and pays the offer")
    w.buyer.visited = false
    check(w.buyer:try_visit(), "another offer for the remaining relic")
    local second, gold2 = w.buyer:pending(), w.gold
    local decline = Modal.open(w)
    decline:keypressed("escape")
    check(decline.closed and w.inventory:locate(second.item) == "grid" and w.gold == gold2 and w.buyer:pending() == nil,
        "declining keeps the relic and the gold")
    for _ = 1, 200 do
        w.buyer.visited, w.buyer.offer = false, nil
        check(w.buyer:try_visit(), "the hero keeps coming while a relic is on show")
        local o = w.buyer.offer
        check(o.ratio >= BUYERS.ratio[1] and o.ratio <= BUYERS.ratio[2], "every offer stays within 120~160%")
    end
    w.buyer.offer = nil
    local planned = 0
    for day = 1, 2000 do
        w.day = BUYERS.min_day + day
        w.buyer:new_day()
        planned = planned + (w.buyer.planned ~= nil and 1 or 0)
        check(w.buyer.planned == nil or (w.buyer.planned >= BUYERS.after_deals[1] and w.buyer.planned <= BUYERS.after_deals[2]),
            "the visit waits for 1~3 deals")
    end
    check(math.abs(planned / 2000 - BUYERS.chance) < 0.04, string.format("morning odds %.3f ~ %.2f", planned / 2000, BUYERS.chance))
    w.day = 1
    w.buyer:new_day()
    check(w.buyer.planned == nil, "no hero on day 1")
    for index = 1, w.inventory:size("grid") do
        local relic = w.inventory:get("grid", index)
        if relic ~= nil then
            w.inventory:remove(relic)
        end
    end
    w.buyer.planned, w.buyer.deals, w.buyer.visited = 1, 1, false
    check(not w.buyer:try_visit(), "an empty showcase draws no hero")
    w:destroy()
    local tutorial = Workshop({ difficulty = "apprentice", tutorial = true })
    tutorial.tutorial:start()
    tutorial.day = 3
    K.ready(tutorial, "flame_sword", 2, 13)
    tutorial.buyer.planned, tutorial.buyer.deals = 1, 1
    check(not tutorial.buyer:try_visit(), "no hero during the tutorial")
    tutorial:destroy()
end

return SmokePatchBBuyer

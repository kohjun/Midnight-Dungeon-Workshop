-- tools/SmokeAuctionHistory.lua
-- 손님 이력 · 정가 · 길드 경매 검사 (SmokeTest 가 SmokeEvolution 다음에 실행 — systems/CustomerHistory · ItemValuation · GuildAuction,
-- 수치 data/customer_history.lua · data/balance.lua · data/auction.lua):
--   ① 이력: 최근 10회만 · 전과 0 = 언제나 정직(300개 — 숨은 결함 · 위조 없음) · 전과가 늘수록 결함 확률이 오른다(30 → 50 → 70 → 85%+) ·
--      전과 4 = 균열 · 저주 · 위조가 섞인다 · UV 로 찾은 저주 · 균열 = 제시가 10 ~ 30% 할인 · 감정 없이 사면 정체가 바로 드러난다
--      (appraisal:identity_revealed — 숨긴 결함이면 적발) · 매입 · 돌려보내기가 이력에 쌓인다 · [이력] 버튼 · 장부 창
--   ② 정가: 작업대 [판매] = 기준 가치 × 50%
--   ③ 경매: [경매 시작] 하루 1번 · 카운트다운 중 손님 호출 등 다른 일 · 매물 게시 · 팝니다 구매(골드 · 자동 배치 / 촉매) ·
--      삽니다 판매(일반 처분가보다 비싸게) · 시간이 다 되면 마감 · 밤이 시작되면 마감 · 다음 날 다시 · [길드] 배지 = 남은 초
--   (--shots: smoke_history_modal.png · smoke_guild_auction.png)

local SmokeAuctionHistory = {}

local function check(condition, message)
    if not condition then
        error("SmokeAuctionHistory: " .. message, 2)
    end
end

local function set_priors(history, id, count)
    local list = {}
    for i = 1, 10 do
        list[i] = { day = 0, proto = "flame_sword", verdict = i <= count and "crack" or "clean" }
    end
    history.records[id] = list
end

local function check_history(Workshop, shots)
    local RNG, ItemFactory = require("core.RNG"), require("systems.ItemFactory")
    local HISTORY = require("data.customer_history")
    local w = Workshop({ difficulty = "broker" })
    local history, rules = w.history, w:customer_rules()
    for id, list in pairs(history.records) do
        check(#list == HISTORY.size, id .. " starts with 10 past deals")
    end
    set_priors(history, "bern", 0)
    check(history:fraud_chance("bern", rules) == 0, "no priors = never a hidden defect")
    local rng = RNG.stream("smoke_history")
    for _ = 1, 300 do
        local item = ItemFactory.customer_item(rng, 10, rules, nil, "bern", history:fraud_chance("bern", rules))
        check(item.flaw == nil or item.declared, "a clean ledger brings honest relics only")
        check(item.claimed_grade == item.grade, "honest guests name the true grade")
    end
    local expect = { 0.30, 0.50, 0.70, 0.85 }             -- 기준 정직도: 1 · 2 · 3 · 4 회 = 30 · 50 · 70 · 85% (4회 이상 85 ~ 95%)
    for priors = 1, 5 do
        set_priors(history, "kain", priors)
        local chance = history:fraud_chance("kain", nil)
        check(expect[priors] == nil and chance >= 0.85 and chance <= 0.95 or math.abs(chance - expect[priors]) < 1e-9,
            "defect odds by priors (" .. priors .. ": " .. chance .. ")")
        check(history:fraud_chance("kain", rules) >= chance, "a harsher contract never lowers the odds")
    end
    set_priors(history, "kain", 4)
    local kinds = {}
    for _ = 1, 400 do
        local item = ItemFactory.customer_item(rng, 10, rules, nil, "kain", history:fraud_chance("kain", rules))
        if item.flaw ~= nil and not item.declared then
            kinds[item.flaw] = (kinds[item.flaw] or 0) + 1
            check(item.uv_discount >= HISTORY.uv_discount.min and item.uv_discount <= HISTORY.uv_discount.max, "UV discount 10~30%")
        end
    end
    check((kinds.crack or 0) > 0 and (kinds.curse or 0) > 0 and (kinds.forged or 0) > 0, "priors bring cracks, curses and fakes")
    -- UV 할인 · [바로 매입] 정체 공개
    local Item, EventBus = require("entities.Item"), require("core.EventBus")
    w.gold = 10000
    local cracked = Item("flame_sword", { grade = "rare", flaw = "crack", flaw_mark = { x = 0, y = 0 }, adventurer = "kain", uv_discount = 0.2 })
    w.appraisal:present_customer(cracked)
    local list_price = cracked:asking_price()
    require("systems.Scanner").reveal_flaw(cracked, 0, 0, 100)
    check(math.abs(cracked:asking_price() - list_price * 0.8) <= 1, "UV-found crack = its 20% discount")
    w.appraisal:dismiss()
    local caught = nil
    local probe = {}
    EventBus.subscribe("appraisal:identity_revealed", function(p) caught = p end, { owner = probe })
    local blind = Item("flame_sword", { grade = "rare", flaw = "curse", flaw_mark = { x = 0, y = 0 }, adventurer = "cedric" })
    w.appraisal:present_customer(blind)
    local input = require("ui.WorkshopInput")(w)
    input:update(0.1)
    check(input:button("history"):is_visible() and input:button("buy"):label_text():find(tostring(blind:asking_price()), 1, true),
        "[History] and [Buy blind] show for a guest relic")
    local modal = require("ui.CustomerHistoryModal").open(w)
    modal:update(0.3, 0, 0)
    require("tools.SmokeTraceBattle").kit.render("smoke_history_modal.png", shots, function() modal:draw() end)
    check(modal.adventurer == "cedric" and not modal.closed, "the ledger opens for the guest")
    input:destroy()
    check(w.appraisal:buy() and blind.revealed.flaw and blind.revealed.complete and caught ~= nil and caught.hidden
        and caught.verdict == "curse", "a blind buy reveals the hidden curse at once")
    local entries = history:list("cedric")
    check(#entries == HISTORY.size and entries[#entries].verdict == "curse" and entries[#entries].day == w.day,
        "the deal lands in the ledger (still 10 entries)")
    -- 정가: 작업대 [판매] = 기준 가치 × 50%
    local gold = w.gold
    local price = w:sale_price(blind)
    check(w.appraisal:sell() and w.gold == gold + price
        and price == math.floor(require("systems.ItemValuation").base_value(blind) * 0.5 + 0.5), "a general sale pays 50%")
    EventBus.unsubscribe_owner(probe)
    w:destroy()
end

local function check_auction(Workshop, shots)
    local AUCTION = require("data.auction")
    local ItemValuation = require("systems.ItemValuation")
    local w = Workshop({ difficulty = "broker" })
    w.gold = 50000
    local auction = w.auction
    check(auction:block() == nil and not auction.active, "the auction waits for [Open auction]")
    check(auction:start() and auction.active and auction.time_left == AUCTION.duration, "the session opens with its countdown")
    check(not auction:start() and auction:block() == "auction.running", "one session at a time")
    auction:update(AUCTION.first_post + 0.01)
    check(#auction.listings >= 1, "lots get posted")
    local input = require("ui.WorkshopInput")(w)
    input:update(0.1)
    check(input:button("guild")._opts.badge() == math.ceil(auction.time_left), "the [Guild] badge counts the seconds left")
    w.appraisal:dismiss()
    check(w.appraisal:summon_customer() and auction.active, "other work goes on while the timer runs")
    input:destroy()
    local bought, sold = false, false
    for _ = 1, 400 do
        auction:update(0.1)
        for i = #auction.listings, 1, -1 do
            local listing = auction.listings[i]
            if not bought and listing.kind == "sell" then
                local gold, catalysts = w.gold, w.evolution:catalyst_total()
                check(auction:buy(i) and w.gold == gold - listing.price, "buying a lot pays its price")
                check(listing.catalyst == nil or w.evolution:catalyst_total() == catalysts + 1, "a catalyst lot adds a catalyst")
                check(listing.item == nil or w.inventory:locate(listing.item) ~= nil, "a bought item is placed")
                bought = true
            elseif not sold and listing.kind == "buy" then
                local item = require("systems.ItemFactory").make_ready(listing.proto_id, "rare", 0)
                if item:star_level() >= listing.min_star then
                    w.inventory:place(item, "storage", w.inventory:find_empty("storage") or 1)
                    local gold, price = w.gold, auction:offer_price(i)
                    check(price ~= nil and auction:sell(i) and w.gold == gold + price and price > ItemValuation.sale_value(item) * 1.5,
                        "a matching item sells above the general sale price")
                    sold = true
                end
            end
        end
        if not auction.active then
            break
        end
    end
    check(bought and sold, "the session posted both buy and sell lots")
    check(not auction.active and #auction.listings == 0, "time out closes the session")
    check(auction:block() == "auction.used", "one session per day")
    local tab = require("ui.GuildAuctionTab")(w, require("ui.GuildClerkView")(w))
    require("tools.SmokeTraceBattle").kit.render(nil, false, function() tab:draw() end)
    auction.used_today = 0
    auction:start()
    auction:update(AUCTION.first_post + 6)
    local view = require("ui.GuildModalView").open(w, "auction")
    view:update(0.4, 0, 0)
    require("tools.SmokeTraceBattle").kit.render("smoke_guild_auction.png", shots, function() view:draw() end)
    check(view.tab == "auction", "the guild window opens on the auction tab")
    check(w:start_night() and not auction.active, "night closes the auction")
    w.combat:skip_to_dawn()
    require("systems.DayCycle").finish_night(w)
    if w.phase == "shop" then
        w:close_shop()
    end
    check(auction:block() == nil, "next morning the auction can open again")
    w:destroy()
end

function SmokeAuctionHistory.run(log, shots)
    local Workshop = require("systems.Workshop")
    check_history(Workshop, shots)
    check_auction(Workshop, shots)
    log("auction & history ok (10-deal ledger, 0 priors = honest, odds rise with priors, crack/curse/forged mix, UV 10~30%% discount, "
        .. "blind buy reveals + ledger entry, [History] + ledger window, 50%% sale; auction: manual start, countdown + badge, other work "
        .. "goes on, lots posted, buy/sell above the 50%% price, time-out close, once a day, night close, next-morning reset)")
end

return SmokeAuctionHistory

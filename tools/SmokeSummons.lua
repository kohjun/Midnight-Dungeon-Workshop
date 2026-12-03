-- tools/SmokeSummons.lua
-- 하루 손님 5명 검사 (SmokeTest 가 SmokeEconomy 다음에 실행 — 규칙 systems/CustomerVisits, 수치 data/balance.lua 의 workshop.summon):
--   아침 무료 손님 1명이 저절로 온다(begin · 다음 날 아침) · 무료 몫(0 G) → 유료 호출 = paid_costs 차례(50 → 80 → 120 → 150 G) ·
--   하루 daily_cap(5)명 — 다 부르면 손님도 차감도 없고 [손님 호출]은 "5/5 마감"으로 어둡게 · 골드가 모자라면 손님이 오지 않음 ·
--   다음 날 아침 0명 · 무료 손님으로 초기화 · 돌발 이벤트 손님(present_special)은 상한을 쓰지 않음 · 방어구 손님도 같은 요금 ·
--   버튼 라벨 "손님 호출 N G · n/5" · 호버 툴팁 = 다음 비용 · 무료 몫 · 유료 비용 차례 · 오늘 수 ·
--   손님 유물 등급 = 높은 등급일수록 드물고 날이 지날수록 오른다 (data/items.lua 의 grade_ramp)

local SmokeSummons = {}

local function check(condition, message)
    if not condition then
        error("SmokeSummons: " .. message, 2)
    end
end

local function clear_bench(w)
    local item = w.appraisal:bench_item()
    if item ~= nil and not item.owned then
        w.appraisal:dismiss()
    elseif item ~= nil then
        w.inventory:remove(item)
    end
end

local function next_morning(w)
    w.gold = math.max(w.gold, 5000)
    clear_bench(w)
    check(w:start_night(), "night starts")
    w.combat:skip_to_dawn()
    require("systems.DayCycle").finish_night(w)
    if w.phase == "shop" then
        w:close_shop()
    end
end

local function check_rules(BALANCE, Workshop)
    local S = BALANCE.workshop.summon
    local w = Workshop({ difficulty = "broker" })
    local a = w.appraisal
    w:begin()
    check(a:has_customer() and w.summons_today == 1 and w.gold == require("data.difficulties").modes.broker.start_gold,
        "the first guest walks in free every morning")
    local P = S.paid_costs
    check(a:summon_cost(0) == 0 and a:summon_cost(1) == P[1] and a:summon_cost(2) == P[2] and a:summon_cost(9) == P[#P],
        "free share = 0 G, paid calls follow paid_costs, past the list = the last cost")
    check(S.daily_cap == 5 and S.free_visits == 1 and #P == S.daily_cap - S.free_visits, "5 guests a day: 1 free + 4 paid")
    for i = 2, #P do
        check(P[i] > P[i - 1], "each paid call costs more than the one before")
    end
    w.gold = 5000
    local paid, gold = {}, w.gold
    for n = 2, S.daily_cap do
        local cost = a:summon_cost()
        clear_bench(w)
        check(a:summon_customer() and w.gold == gold - cost and a:bench_item() ~= nil, "call " .. n .. " charges its cost")
        paid[n], gold = cost, w.gold
    end
    check(paid[2] == P[1] and paid[3] == P[2] and paid[4] == P[3] and paid[5] == P[4], "paid calls charge 50 / 80 / 120 / 150")
    clear_bench(w)
    check(a:visits_left() == 0 and not a:summon_customer() and a:bench_item() == nil and w.gold == gold,
        "after 5 guests: no guest, no charge")
    local special = require("entities.Item")("flame_sword", { grade = "common" })
    check(a:present_special(special) and special.special_visit and w.summons_today == S.daily_cap,
        "special visits do not count toward the cap")
    next_morning(w)
    check(w.summons_today == 1 and a:has_customer() and a:summon_cost() == P[1], "next morning: a free guest, paid calls reset")
    clear_bench(w)
    w.gold = a:summon_cost() - 1
    check(not a:summon_customer() and a:bench_item() == nil and w.gold == a:summon_cost() - 1, "not enough gold: no guest, no charge")
    w:destroy()
end

-- 방어구 손님도 같은 요금 (덤 방문 없음)
local function check_armor_guests(Workshop)
    local w = Workshop({ difficulty = "broker" })
    local armor, other = 0, 0
    for _ = 1, 300 do
        w.gold, w.summons_today = 5000, 1
        local cost = w.appraisal:summon_cost()
        clear_bench(w)
        check(w.appraisal:summon_customer() and w.gold == 5000 - cost and w.summons_today == 2, "every paid guest is paid for")
        local guest = w.appraisal:bench_item()
        armor, other = armor + (guest:is_armor() and 1 or 0), other + (guest:is_armor() and 0 or 1)
    end
    check(armor > 30 and other > 200, "armor guests come through the same paid call")
    w:destroy()
end

-- 손님 유물 등급: 높은 등급일수록 드물고, 날이 지날수록 높은 등급이 오른다 (grade_ramp.full_day 뒤로는 그대로)
local function check_grade_odds()
    local ItemFactory, ITEMS, RNG = require("systems.ItemFactory"), require("data.items"), require("core.RNG")
    local full, previous = ITEMS.grade_ramp.full_day, nil
    for _, day in ipairs({ 1, 10, 30, full }) do
        local odds = ItemFactory.grade_odds(day)
        check(odds.common > odds.rare and odds.rare > odds.unique and odds.unique > odds.legendary,
            "higher grades are rarer on day " .. day)
        check(previous == nil or (odds.common < previous.common and odds.unique > previous.unique
            and odds.legendary > previous.legendary), "high grades come more often by day " .. day)
        previous = odds
    end
    check(ItemFactory.grade_odds(1).legendary < 0.03 and previous.legendary > 0.08, "legendary: rare on day 1, regular by full_day")
    check(math.abs(ItemFactory.grade_odds(full + 60).legendary - previous.legendary) < 1e-9, "the ramp stops at full_day")
    check(ItemFactory.grade_odds(30, { legendary_mult = 2.5 }).legendary > ItemFactory.grade_odds(30).legendary * 2,
        "contract legendary_mult still applies")
    local rng, early, late = RNG.stream("smoke_grades"), 0, 0
    for _ = 1, 2000 do
        early = early + (ItemFactory.customer_item(rng, 1, nil, nil, "bern", 0).claimed_grade == "legendary" and 1 or 0)
        late = late + (ItemFactory.customer_item(rng, full, nil, nil, "bern", 0).claimed_grade == "legendary" and 1 or 0)
    end
    check(early < 70 and late > early * 3, string.format("rolled legendaries rise with days (%d -> %d of 2000)", early, late))
end

local function check_ui(BALANCE, Workshop, shots)
    local I18n, WorkshopInput, HoverTooltip = require("systems.I18n"), require("ui.WorkshopInput"), require("ui.HoverTooltip")
    local S = BALANCE.workshop.summon
    local w = Workshop({ difficulty = "broker" })
    w.summons_today = 1
    local input = WorkshopInput(w)
    input:update(0.1)
    local button = input:button("summon")
    check(button:is_visible() and button:label_text() == I18n.t("buttons.summon", { cost = S.paid_costs[1], count = 2, cap = S.daily_cap }),
        "the empty counter shows [Call Guest N G · 2/5]")
    local Button, overflow = require("ui.Button"), {}                -- 두 줄 라벨이 버튼 안에 (가장 비싼 호출 · ko / en)
    Button.watch_overflow(overflow)
    for _, code in ipairs({ "ko", "en" }) do
        require("systems.Settings").set("language", code)
        w.summons_today = S.daily_cap - 1
        input:update(0.1)
        require("tools.SmokeTraceBattle").kit.render(code == "ko" and "smoke_summon_button.png" or nil, shots, function() button:draw() end)
    end
    require("systems.Settings").set("language", "ko")
    Button.watch_overflow(nil)
    check(#overflow == 0, "the call guest label fits inside its button (" .. tostring(overflow[1] and overflow[1].label) .. ")")
    w.summons_today = 1
    input:update(0.1)
    w.gold = S.paid_costs[1] - 1
    input:update(0.1)
    check(not button:is_enabled(), "too little gold dims the call button")
    w.gold, w.summons_today = 5000, S.daily_cap
    input:update(0.1)
    check(not button:is_enabled() and button:label_text() == I18n.t("buttons.summon_closed", { count = S.daily_cap, cap = S.daily_cap }),
        "5/5: the call button closes for the day")
    w.gold, w.summons_today = 500, 1
    local hover = HoverTooltip(w)
    local r = button.rect
    hover:update(0.5, { x = r.x + r.w / 2, y = r.y + r.h / 2 }, false)
    hover:update(0.5, { x = r.x + r.w / 2, y = r.y + r.h / 2 }, false)
    local title, lines = hover:content()
    check(hover:visible_id() == "summon" and title == I18n.t("hover.summon.title", { cost = S.paid_costs[1] })
        and lines[2][1]:find(table.concat(S.paid_costs, " → "), 1, true), "the call tooltip lists the paid costs in order")
    input:destroy()
    w:destroy()
end

function SmokeSummons.run(log, shots)
    local BALANCE, Workshop = require("data.balance"), require("systems.Workshop")
    check_rules(BALANCE, Workshop)
    check_armor_guests(Workshop)
    check_grade_odds()
    check_ui(BALANCE, Workshop, shots)
    local S = BALANCE.workshop.summon
    local first, last = require("systems.ItemFactory").grade_odds(1), require("systems.ItemFactory").grade_odds(60)
    log(string.format("summons ok (%d guests/day: %d free each morning + paid %s G, cap closes the button, "
        .. "no gold = no guest, morning reset, special visits outside the cap, armor guests paid too, label + tooltip, "
        .. "legendary %.1f/100 on day 1 -> %.1f/100 on day 60)",
        S.daily_cap, S.free_visits, table.concat(S.paid_costs, "/"), first.legendary * 100, last.legendary * 100))
end

return SmokeSummons

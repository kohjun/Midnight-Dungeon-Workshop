-- tools/SmokeSummons.lua
-- 하루 손님 5명 검사 (SmokeTest 가 SmokeEconomy 다음에 실행 — 규칙 systems/CustomerVisits, 수치 data/balance.lua 의 workshop.summon):
--   아침 무료 손님 1명이 저절로 온다(begin · 다음 날 아침) · 무료 몫(0 G) → 유료 1회차 = base_cost(100 G) → step 씩 비싸짐 ·
--   하루 daily_cap(5)명 — 다 부르면 손님도 차감도 없고 [손님 호출]은 "5/5 마감"으로 어둡게 · 골드가 모자라면 손님이 오지 않음 ·
--   다음 날 아침 0명 · 무료 손님으로 초기화 · 돌발 이벤트 손님(present_special)은 상한을 쓰지 않음 · 방어구 손님도 같은 요금 ·
--   버튼 라벨 "손님 호출 N G · n/5" · 호버 툴팁 = 다음 비용 · 무료 몫 · 오르는 폭 · 오늘 수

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
    check(a:summon_cost(0) == 0 and a:summon_cost(1) == S.base_cost and a:summon_cost(2) == S.base_cost + S.step_cost,
        "free share = 0 G, paid call 1 = base, call 2 = base + step")
    check(S.base_cost >= 100 and S.daily_cap == 5 and S.free_visits == 1, "5 guests a day: 1 free + 4 paid from 100 G")
    w.gold = 5000
    local paid, gold = {}, w.gold
    for n = 2, S.daily_cap do
        local cost = a:summon_cost()
        clear_bench(w)
        check(a:summon_customer() and w.gold == gold - cost and a:bench_item() ~= nil, "call " .. n .. " charges its cost")
        paid[n], gold = cost, w.gold
    end
    check(paid[2] == S.base_cost and paid[3] == S.base_cost + S.step_cost and paid[5] == S.base_cost + 3 * S.step_cost,
        "paid calls rise by step")
    clear_bench(w)
    check(a:visits_left() == 0 and not a:summon_customer() and a:bench_item() == nil and w.gold == gold,
        "after 5 guests: no guest, no charge")
    local special = require("entities.Item")("flame_sword", { grade = "common" })
    check(a:present_special(special) and special.special_visit and w.summons_today == S.daily_cap,
        "special visits do not count toward the cap")
    next_morning(w)
    check(w.summons_today == 1 and a:has_customer() and a:summon_cost() == S.base_cost, "next morning: a free guest, paid calls reset")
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

local function check_ui(BALANCE, Workshop)
    local I18n, WorkshopInput, HoverTooltip = require("systems.I18n"), require("ui.WorkshopInput"), require("ui.HoverTooltip")
    local S = BALANCE.workshop.summon
    local w = Workshop({ difficulty = "broker" })
    w.summons_today = 1
    local input = WorkshopInput(w)
    input:update(0.1)
    local button = input:button("summon")
    check(button:is_visible() and button:label_text() == I18n.t("buttons.summon", { cost = S.base_cost, count = 2, cap = S.daily_cap }),
        "the empty counter shows [Call Guest N G · 2/5]")
    w.gold = S.base_cost - 1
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
    check(hover:visible_id() == "summon" and title == I18n.t("hover.summon.title", { cost = S.base_cost })
        and lines[2][1]:find(tostring(S.step_cost), 1, true), "the call tooltip names the next cost and the rise")
    input:destroy()
    w:destroy()
end

function SmokeSummons.run(log)
    local BALANCE, Workshop = require("data.balance"), require("systems.Workshop")
    check_rules(BALANCE, Workshop)
    check_armor_guests(Workshop)
    check_ui(BALANCE, Workshop)
    local S = BALANCE.workshop.summon
    log(string.format("summons ok (%d guests/day: %d free each morning + paid from %d G, +%d G per call, cap closes the button, "
        .. "no gold = no guest, morning reset, special visits outside the cap, armor guests paid too, label + tooltip)",
        S.daily_cap, S.free_visits, S.base_cost, S.step_cost))
end

return SmokeSummons

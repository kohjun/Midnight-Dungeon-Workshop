-- tools/SmokeSummons.lua
-- 유료 손님 호출 검사 (SmokeTest 가 SmokeEconomy 다음에 실행 — 규칙 systems/Appraisal, 수치 data/balance.lua 의 workshop.summon):
--   무료 손님 없음(규칙에 하루 무료 수 · 남은 수 · 무료 호출 함수가 없다) · 1회차부터 골드 차감 · 부를 때마다 step 씩 비싸짐 ·
--   max_cost 에서 고정 · 골드가 모자라면 손님이 오지 않고 [손님 호출] 버튼이 어두워짐 · 다음 날 아침 1회차 비용으로 초기화 ·
--   방어구 손님도 같은 요금 (덤 방문 없음) · 버튼 라벨 = "손님 호출 N G" · 호버 툴팁 = 다음 비용 · 오르는 폭 · 상한 · 아침 초기화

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

local function check_rules(BALANCE, Workshop)
    local S = BALANCE.workshop.summon
    local w = Workshop({ difficulty = "broker" })
    local a = w.appraisal
    check(BALANCE.workshop.customers_per_day == nil and w.customers_left == nil and a.new_customer == nil,
        "no free customers left in the rules")
    check(a:summon_cost() == S.base_cost and a:summon_cost(1) == S.base_cost + S.step_cost, "call 1 = base, call 2 = base + step")
    w.gold = 5000
    local paid, gold = {}, w.gold
    for n = 1, 8 do
        local cost = a:summon_cost()
        clear_bench(w)
        check(a:summon_customer() and w.gold == gold - cost and a:bench_item() ~= nil, "call " .. n .. " charges its cost and brings a guest")
        paid[n], gold = cost, w.gold
    end
    check(paid[1] == S.base_cost and paid[2] > paid[1] and paid[7] == S.max_cost and paid[8] == S.max_cost
        and a:summon_cost() == S.max_cost, "costs rise per call and stop at the cap")
    clear_bench(w)
    w.gold = a:summon_cost() - 1
    check(not a:summon_customer() and a:bench_item() == nil and w.gold == a:summon_cost() - 1, "not enough gold: no guest, no charge")
    w.gold = 5000
    check(w:start_night(), "night starts")
    w.combat:skip_to_dawn()
    require("systems.DayCycle").finish_night(w)
    if w.phase == "shop" then
        w:close_shop()
    end
    check(w.summons_today == 0 and a:summon_cost() == S.base_cost, "next morning the call cost resets to the base")
    w:destroy()
end

-- 방어구 손님도 같은 요금: 호출할 때마다 오른다 (덤 방문 없음)
local function check_armor_guests(Workshop)
    local w = Workshop({ difficulty = "broker" })
    local armor, other = 0, 0
    for _ = 1, 300 do
        w.gold, w.summons_today = 5000, 0
        local cost = w.appraisal:summon_cost()
        clear_bench(w)
        check(w.appraisal:summon_customer() and w.gold == 5000 - cost and w.summons_today == 1, "every called guest is paid for")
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
    local input = WorkshopInput(w)
    input:update(0.1)
    local button = input:button("summon")
    check(button:is_visible() and button:label_text() == I18n.t("buttons.summon", { cost = S.base_cost }), "the empty counter shows [Call Guest N G]")
    w.gold = S.base_cost - 1
    input:update(0.1)
    check(not button:is_enabled(), "too little gold dims the call button")
    w.gold = 500
    local hover = HoverTooltip(w)
    local r = button.rect
    hover:update(0.5, { x = r.x + r.w / 2, y = r.y + r.h / 2 }, false)
    hover:update(0.5, { x = r.x + r.w / 2, y = r.y + r.h / 2 }, false)
    local title, lines = hover:content()
    check(hover:visible_id() == "summon" and title == I18n.t("hover.summon.title", { cost = S.base_cost })
        and lines[2][1]:find(tostring(S.max_cost), 1, true), "the call tooltip names the next cost, the rise and the cap")
    input:destroy()
    w:destroy()
end

function SmokeSummons.run(log)
    local BALANCE, Workshop = require("data.balance"), require("systems.Workshop")
    check_rules(BALANCE, Workshop)
    check_armor_guests(Workshop)
    check_ui(BALANCE, Workshop)
    local S = BALANCE.workshop.summon
    log(string.format("summons ok (no free guests, call 1 = %d G, +%d G per call, cap %d G, no gold = no guest + dimmed button, "
        .. "reset next morning, armor guests paid too, button label + tooltip)", S.base_cost, S.step_cost, S.max_cost))
end

return SmokeSummons

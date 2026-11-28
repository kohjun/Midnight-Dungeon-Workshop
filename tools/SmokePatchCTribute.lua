-- tools/SmokePatchCTribute.lua
-- 개편 패치 C ④ D-0 낮 결계 유지비 (tools/SmokePatchC 가 부른다):
--   징수일 전날 = 낼 것 없음 · [유지비 납부] 숨김 → D-0 낮 = 버튼이 보이고 골드가 모자라면 어둡게 · [영업 마감] = 퇴거 경고 창(밤을
--   막는다) · [자금 마련] = 창만 닫고 낮 그대로 → 골드를 채우면 [유지비 납부] = 납부 · 다음 징수일 · 칩 D-10 → 밤 → 새벽 길드 상점 →
--   다음 날 / 받을 의뢰 보상은 [영업 마감] 자동 납부 전에 정산 / [퇴거 확정] = 파산 · tribute_missed / 예전(버전 12) 저장의
--   징수일 상점 단계 = 이미 낸 날 · 낮 단계 = 그날 낼 것
--   (--shots: smoke_patchc_d0.png · smoke_patchc_eviction.png)

local SmokePatchCTribute = {}

local function check(condition, message)
    if not condition then
        error("SmokePatchCTribute: " .. message, 2)
    end
end

local function day_screen(K, w, input, hud)
    return function()
        require("ui.DayLayoutView").draw(w, input, 1.0, nil)
        hud:draw(w, 1.0)
        input:draw()
    end
end

local function check_flow(K, shots)
    local Workshop, DayCycle, EventBus = require("systems.Workshop"), require("systems.DayCycle"), require("core.EventBus")
    local w = Workshop({ difficulty = "broker", starter = true })
    local opened = nil
    local input, hud = require("ui.WorkshopInput")(w, function(kind) opened = kind end), require("ui.Hud")()
    local pay, close = input:button("pay_tribute"), input:button("start_night")
    w.day, w.gold = 9, 0
    check(w.tribute:due_today(9) == nil and not pay:is_visible(), "the day before: nothing to pay, no [Pay Upkeep]")
    w.day = 10
    local due = w.tribute:due_today(10)
    check(due ~= nil and due > 0 and pay:is_visible() and not pay:is_enabled(), "D-0 short: [Pay Upkeep] shows but stays dark")
    close:press()
    check(opened == "eviction" and w.phase == "day" and w.result == nil, "[Close Shop] while short opens the eviction warning (no night)")
    local EvictionModal = require("ui.EvictionModal")
    local modal = EvictionModal.open(w)
    modal:update(0.5, 0, 0)
    K.render("smoke_patchc_eviction.png", shots, function()
        day_screen(K, w, input, hud)()
        modal:draw()
    end)
    local raise = EvictionModal.button_rect(1)
    modal:mousepressed(raise.x + raise.w / 2, raise.y + raise.h / 2)
    check(modal.closed and w.result == nil and w.phase == "day", "[Raise Funds] closes the warning and keeps the day")
    w.gold = due + 500
    check(pay:is_enabled(), "with enough gold [Pay Upkeep] lights up")
    hud:update(0.3)
    K.render("smoke_patchc_d0.png", shots, day_screen(K, w, input, hud))
    local paid = nil
    local token = EventBus.subscribe("economy:tribute_paid", function(p) paid = p end)
    pay:press()
    EventBus.unsubscribe(token)
    check(paid ~= nil and paid.amount == due and w.gold == 500 and w.tribute:is_paid(10), "[Pay Upkeep] pays the D-0 upkeep")
    check(not pay:is_visible() and w.tribute:next_due(10) == 20 and w.tribute:warning(10) == nil, "paid: the button hides, next due day 20")
    check(w:start_night(), "the paid day's night starts")
    w.combat:skip_to_dawn()
    DayCycle.finish_night(w)
    check(w.phase == "shop" and w.result == nil, "the dawn after a paid upkeep day opens the guild shop")
    w:close_shop()
    check(w.day == 11 and w.phase == "day" and w.tribute:due_today(11) == nil, "day 11: nothing due")
    input:destroy()
    w:destroy()

    local quest = Workshop({ difficulty = "broker" })              -- 받을 의뢰 보상이 모자란 몫을 채운다 (자동 납부 전에 정산)
    quest.day = 10
    quest.quests:post("expose_fraud", 10)
    check(quest.quests:accept(1), "take a request on the upkeep day")
    local held = quest.quests.board[1]
    held.progress = held.target
    quest.quests:_complete(held)
    quest.gold = quest.tribute:due_today(10) - held.reward.gold
    check(quest:start_night() and quest.tribute:is_paid(10) and held.state == "claimed", "[Close Shop] claims the reward, then pays")
    quest:destroy()

    local broke = Workshop({ difficulty = "broker" })
    broke.day, broke.gold = 20, 0
    local missed = nil
    token = EventBus.subscribe("economy:tribute_missed", function(p) missed = p end)
    local evict = EvictionModal.open(broke)
    local confirm = EvictionModal.button_rect(2)
    evict:mousepressed(confirm.x + confirm.w / 2, confirm.y + confirm.h / 2)
    EventBus.unsubscribe(token)
    check(evict.closed and broke.result == "bankrupt" and missed ~= nil and missed.shortfall == missed.amount,
        "[Accept Eviction] bankrupts the run")
    broke:destroy()
end

-- 예전(버전 12 — 새벽 징수) 저장: 징수일 새벽 뒤의 상점 단계 = 이미 낸 날 / 그날 낮 = 오늘 낼 것
local function check_old_saves()
    local Workshop, RunSave = require("systems.Workshop"), require("systems.RunSave")
    for _, phase in ipairs({ "shop", "day" }) do
        local w = Workshop({ difficulty = "broker" })
        w.day, w.phase = 10, phase
        local data = RunSave.snapshot(w)
        w:destroy()
        data.version = 12
        data.systems.tribute._paid = nil
        local back = RunSave.resume(RunSave.deserialize(RunSave.serialize(data)), Workshop)
        if phase == "shop" then
            check(back.tribute:is_paid(10) and back.tribute:due_today(10) == nil, "a v12 save in the upkeep-dawn shop counts as paid")
        else
            check(not back.tribute:is_paid(10) and back.tribute:due_today(10) ~= nil, "a v12 save on the upkeep day still owes it today")
        end
        back:destroy()
    end
end

function SmokePatchCTribute.run(K, shots)
    check_flow(K, shots)
    check_old_saves()
end

return SmokePatchCTribute

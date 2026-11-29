-- tools/SmokeQuests.lua
-- 길드 의뢰 헤드리스 검사 (SmokeTest 가 SmokeGuild 다음에 실행) — 3일 주기 3택1 · 4분야 · 보상 수령 · 위약금 · 이어하기:
--   1일차에는 의뢰가 없고 2 · 4 · 7 · 10일 아침에만 서로 다른 후보 3개 (3일은 그대로 남음 · 밤에도 남음) · 하나를 수락하면 나머지 그
--   주기 마감 · 같은 주기 두 번째 수락 불가 · 다음 갱신 때 지난 주기 의뢰가 진행 중이어도 수락 가능(연속 수락) · 맡은 의뢰 3건이면
--   가득(full) · 기한은 수락한 날부터 · 아침 자동 오픈은 갱신일(고를 후보) · 받을 보상만 · [의뢰] 배지(고를 후보 + 받을 보상)
--   감정 적발: 손님 유물의 등급 위조 · 숨은 저주만 센다 (균열 · 내 유물 X) → 달성(done)해도 보상은 [보상 수령] 때 지급
--   단조 납품: 조건(+강화 · 등급 — 브로커 희귀 +4) 미달이면 [납품] 불가 사유 → 후보 목록 · 고른 유물을 넘기면(후보가 아닌 유물은
--   거절) 사라지고 수령하면 다음 결계 유지비 할인
--   정화 납품: 지정 속성 · 오염도 0% · 과부하 시험: 새벽에 그 밤 과부하 유지 시간 판정 · 보스 토벌: 보스 처치 → 수령하면 긴급 수리
--   기한 초과: 실패(quest:failed) — 위약금 = 그 순간 보유 골드 × penalty_share 즉시, 징수일 새벽이면 그날 유지비 몫은 남기고
--   나머지를 다음 결계 유지비에 가산 → 칸이 바로 비고 다음 아침 목록에서 사라짐 · 이어하기(RunSave) 뒤에도 적발 구독
--   (길드 창 화면 · 아침 자동 오픈 · 엘리나는 tools/SmokeGuildOverhaul)

local SmokeQuests = {}

local function check(condition, message)
    if not condition then
        error("SmokeQuests: " .. message, 2)
    end
end

local function emit(event, payload)
    require("core.EventBus").emit(event, payload)
end

-- 후보로 올려 그날 바로 맡는다 (주기 하나에 하나 제한은 이 검사에서만 풀어 둔다 — 기한은 수락한 날 day 부터)
local function take(w, id, day, options)
    check(w.quests:post(id, day, options) ~= nil, "post " .. id)
    w.day, w.quests.picked_cycle = day, nil
    check(w.quests:accept(#w.quests.offers), "accept " .. id)
    return w.quests.board[#w.quests.board], #w.quests.board
end

local function check_offers()
    local Workshop, QUESTS = require("systems.Workshop"), require("data.quests")
    local w = Workshop({ difficulty = "broker" })
    local q = w.quests
    check(QUESTS.first_day == 2 and QUESTS.cycle_start == 4 and QUESTS.refresh_every == 3 and not q:is_refresh_day(1)
        and q:is_refresh_day(2) and not q:is_refresh_day(3) and q:is_refresh_day(4) and not q:is_refresh_day(5) and q:is_refresh_day(7)
        and q:is_refresh_day(10) and q:next_refresh(1) == 2 and q:next_refresh(2) == 4 and q:next_refresh(3) == 4
        and q:next_refresh(4) == 7 and q:next_refresh(6) == 7 and q:next_refresh(7) == 10 and q:last_refresh(3) == 2
        and q:last_refresh(6) == 4 and q:cycle(3) == 0 and q:cycle(4) == 1 and q:cycle(9) == 2,
        "requests refresh on days 2, then 4, 7, 10, … (none on day 1)")
    check(q:morning(1) == 0 and #q.offers == 0 and not q:morning_attention(1) and q:pending_total() == 0, "day 1: no guild requests yet")
    w.day = 2
    check(q:morning(2) == QUESTS.offer_count and q:morning_attention(2), "day 2 morning: three fresh offers (worth an auto-open)")
    local seen = {}
    for _, offer in ipairs(q.offers) do
        check(not seen[offer.id] and offer.state == "offer", "offers are distinct")
        seen[offer.id] = true
    end
    local first_ids = table.concat({ q.offers[1].id, q.offers[2].id, q.offers[3].id }, "|")
    w.day = 3
    check(q:morning(3) == 0 and #q.offers == 3 and table.concat({ q.offers[1].id, q.offers[2].id, q.offers[3].id }, "|") == first_ids,
        "day 3: no new offers — the day-2 offers are still there")
    check(not q:morning_attention(3) and q:selectable_count() == 3, "day 3 is not a refresh day: no auto-open (offers still pickable)")
    check(q:pending_total() == 1 and q:wants_attention(), "badge: one pick waiting (no black market offers any more)")
    local days = q.offers[2].days
    check(q:accept(2) and q.offers[2].state == "taken" and q.offers[1].state == "closed" and q.offers[3].state == "closed",
        "accepting one closes the other two")
    check(q.board[1].posted == 3 and (q.board[1].kind == "boss" or q.board[1].deadline == math.min(w.max_days, 3 + days - 1)),
        "the deadline counts from the day you accept, not the day it was posted")
    local QuestRules = require("systems.QuestRules")
    w.gold = 1000
    check(QuestRules.penalty_for(w) == math.floor(1000 * QUESTS.penalty_share + 0.5) and QuestRules.penalty_for(w) > 0,
        "the overdue fine is a share of the gold you hold (gold x penalty_share)")
    check(not q:accept(1) and q:pick_block() == "closed" and q:selectable_count() == 0, "only one pick per refresh")
    check(w:start_night() and #q.offers == 3, "offers stay up through the night until the next refresh")
    w.day, w.phase = 4, "day"
    q.board[1].state, q.board[1].deadline = "accepted", 99
    check(q:morning(4) == QUESTS.offer_count and q:pick_block() == nil, "day 4 refresh: new offers, picking opens again")
    check(q:accept(1) and q:active_count() == 2, "keep accepting: last cycle's request is still running and the new one is taken too")
    w.day = 7
    q:morning(7)
    check(q:accept(1) and q:active_count() == 3, "a third request on day 7 (max 3 held)")
    w.day = 10
    q:morning(10)
    check(not q:accept(1) and q:pick_block() == "full", "three requests held: full until one ends")
    q.board[1].state = "done"
    check(q:morning_attention(11) and q:claimable_count() == 1, "a reward to collect also opens the guild in the morning")
    w:destroy()
end

local function check_expose(Item)
    local w = require("systems.Workshop")({ difficulty = "broker" })
    local expose, SPEC = take(w, "expose_fraud", 3), require("data.quests").quests.expose_fraud
    check(expose.target == SPEC.targets[2] and expose.target >= 2 and expose.deadline == 3 + SPEC.days - 1 and expose.category == "appraisal",
        "broker sting: " .. SPEC.targets[2] .. " exposures within " .. SPEC.days .. " days")
    local gold, stones = w.gold, w.tempering_stones
    emit("appraisal:flaw_revealed", { item = Item("flame_sword", { flaw = "crack" }), x = 0, y = 0 })
    local mine = Item("cursed_dagger", { flaw = "curse" })
    mine.owned = true
    emit("appraisal:flaw_revealed", { item = mine, x = 0, y = 0 })
    check(expose.progress == 0, "cracks and own relics do not count")
    emit("appraisal:forgery_revealed", { item = Item("flame_sword", { claimed_grade = "rare" }), x = 0, y = 0 })
    for _ = 2, expose.target - 1 do
        emit("appraisal:flaw_revealed", { item = Item("cursed_dagger", { flaw = "curse" }), x = 0, y = 0 })
    end
    check(expose.progress == expose.target - 1 and expose.state == "accepted", "customer forgeries and hidden curses count")
    emit("appraisal:forgery_revealed", { item = Item("storm_rod", { claimed_grade = "legendary" }), x = 0, y = 0 })
    check(expose.state == "done" and w.gold == gold and w.quests:claimable_count() == 1 and w.quests:wants_attention(),
        "the last exposure completes the request; the reward waits for [Collect]")
    check(w.quests:claim() and expose.state == "claimed" and w.gold == gold + expose.reward.gold
        and w.tempering_stones == stones + expose.reward.stones, "[Collect] pays gold and stones")
    w.quests:roll(4)
    check(#w.quests.board == 0, "collected requests leave the board next morning")
    w:destroy()
end

local function check_deliveries(Item, ItemFactory)
    local w = require("systems.Workshop")({ difficulty = "broker" })
    local forge, index = take(w, "forge_delivery", 2)
    local ratio = require("data.quests").quests.forge_delivery.reward.discount
    check(forge.level == 4 and forge.grade == "rare" and forge.reward.discount == ratio, "broker forged delivery: rare +4 or better")
    check(w.quests:delivery_block(forge) == "quest_ui.deliver_missing", "nothing to deliver yet")
    w.inventory:place(ItemFactory.make_ready("flame_sword", "rare", 3), "storage", 1)
    w.inventory:place(ItemFactory.make_ready("frost_crossbow", "legendary", 6), "grid", 13)
    check(w.quests:delivery_block(forge) == "quest_ui.deliver_missing", "+3 relics and display-case relics do not count")
    local good = ItemFactory.make_ready("storm_rod", "legendary", 4)
    local better = ItemFactory.make_ready("frost_crossbow", "legendary", 5)
    w.inventory:place(good, "storage", 2)
    w.inventory:place(better, "storage", 3)
    local QuestRules = require("systems.QuestRules")
    local list = QuestRules.candidates(w, forge)
    check(#list == 2 and list[1].price <= list[2].price, "the delivery picker lists every matching relic, cheapest first")
    check(not w.quests:deliver(index, w.inventory:get("storage", 1)), "a relic that does not match cannot be handed over")
    local before = w.tribute:amount_for(10)
    check(w.quests:deliver(index, better) and w.inventory:locate(better) == nil and w.inventory:locate(good) ~= nil and forge.state == "done",
        "[Deliver] hands over the relic the player picked (not just the cheapest)")
    w.inventory:remove(good)
    check(w.tribute:amount_for(10) == before and w.quests:claim(index), "the discount waits for [Collect]")
    check(w.tribute:amount_for(10) == before - math.floor(w.tribute:base_for(10) * ratio + 0.5), "reward: next upkeep discount")
    local purify
    purify, index = take(w, "purify_delivery", 2, { element = "frost" })
    local dirty = Item("frost_crossbow", { contamination = 40 })
    dirty.owned = true
    w.inventory:place(dirty, "bench", 1)
    w.inventory:place(ItemFactory.make_ready("flame_sword", "common", 0), "storage", 3)
    check(w.quests:delivery_block(purify) == "quest_ui.deliver_missing", "grimy or wrong-element relics do not count")
    dirty.contamination, dirty.cleaned = 0, true
    check(w.quests:deliver(index) and purify.state == "done" and w.inventory:get("bench", 1) == nil, "a scrubbed frost relic is delivered")
    w:destroy()
end

local function check_combat_quests(Monster)
    local w = require("systems.Workshop")({ difficulty = "veteran" })
    local trial = take(w, "overclock_trial", 2)
    check(trial.target == 18 and trial.reward.stones == 2, "veteran overclock trial: 18 s")
    w.combat.overclock_time = 12
    w.quests:settle_night()
    check(trial.state == "accepted" and trial.progress == 12, "12 s is not enough — try again tomorrow night")
    w.combat.overclock_time = 18.5
    w.quests:settle_night()
    check(trial.state == "done", "holding the lever long enough clears the trial at dawn")
    check(w.quests:claim(), "collect the trial")
    w.day = 9
    local hunt = take(w, "boss_hunt", 9)
    check(hunt.deadline == 10, "the boss hunt is due on the day-10 boss night")
    w:damage_hp(40, "test")
    local hp = w.hp
    emit("combat:monster_killed", { monster = Monster("slime", 0, 0), gold = 0, x = 0, y = 0 })
    check(hunt.state == "accepted", "ordinary kills do not count")
    emit("combat:monster_killed", { monster = Monster("gatekeeper_golem", 0, 0), gold = 0, x = 0, y = 0 })
    check(hunt.state == "done" and w.hp == hp and w.quests:claim() and w.hp > hp, "felling the boss completes it; [Collect] repairs the wall")
    w:destroy()
end

local function check_penalty()
    local EventBus = require("core.EventBus")
    local w = require("systems.Workshop")({ difficulty = "broker" })
    local quest = take(w, "expose_fraud", 3)
    local failed = nil
    local token = EventBus.subscribe("quest:failed", function(p) failed = p end)
    local QUESTS = require("data.quests")
    w.day, w.gold = quest.deadline, 1000
    local fine = math.floor(math.max(1000 * QUESTS.penalty_share, quest.reward.gold * QUESTS.penalty_reward_share) + 0.5)
    w.quests:settle_night()
    check(quest.state == "failed" and failed ~= nil and failed.fine == fine and quest.penalty == fine and failed.paid == fine
        and failed.surcharge == 0 and w.gold == 1000 - fine, "overdue: the request fails and the larger of gold share / reward share is paid")
    check(w.quests:active_count() == 0 and w.quests:pick_block() == nil, "a failed request frees its slot at once")
    local second = take(w, "expose_fraud", 4)
    second.deadline = 6                                       -- 징수일(10일) 전 — 모자란 몫은 그 유지비에 얹힌다
    w.day, w.gold = second.deadline, 10
    local before = w.tribute:amount_for(10)
    local floor_fine = math.floor(second.reward.gold * QUESTS.penalty_reward_share + 0.5)
    w.quests:settle_night()
    check(second.state == "failed" and second.penalty == floor_fine and failed.paid == 10 and w.gold == 0
        and w.tribute:amount_for(10) == before + floor_fine - 10,
        "little gold: the reward-share fine takes what you have, the rest goes onto the next upkeep")
    local early = require("systems.QuestRules").reward_gold(QUESTS.quests.forge_delivery, w, 2)
    local late = require("systems.QuestRules").reward_gold(QUESTS.quests.forge_delivery, w, 52)
    check(late > early * 3, "quest rewards grow with the upkeep (" .. early .. " G on day 2, " .. late .. " G on day 52)")
    local third = take(w, "expose_fraud", 9)
    local due = w.tribute:amount_for(10)
    w.day, w.gold = 9, due + 5                                -- 징수일(D-0) 전날 밤의 새벽: 다음 날 낮 유지비 몫은 남기고 위약금을 받는다
    third.deadline = 9
    w.quests:settle_night()
    check(third.state == "failed" and w.gold == due and failed.paid == 5 and failed.surcharge == third.penalty - 5 and failed.surcharge > 0,
        "the dawn before an upkeep day never eats the upkeep money (the rest of the fine goes onto the next upkeep)")
    EventBus.unsubscribe(token)
    w.day = 11
    w.quests:morning(11)
    for _, held in ipairs(w.quests.board) do
        check(held.state ~= "failed", "failed requests leave the board the next morning")
    end
    w:destroy()
end

local function check_resume(Item)
    local RunSave, Workshop = require("systems.RunSave"), require("systems.Workshop")
    local w = Workshop({ difficulty = "broker" })
    take(w, "expose_fraud", 3)
    local data = RunSave.deserialize(RunSave.serialize(RunSave.snapshot(w)))
    w:destroy()
    local resumed = RunSave.resume(data, Workshop)
    emit("appraisal:forgery_revealed", { item = Item("flame_sword", { claimed_grade = "rare" }), x = 0, y = 0 })
    check(resumed.quests.board[1].state == "accepted" and resumed.quests.board[1].progress == 1,
        "accepted requests keep counting after [Continue]")
    resumed:destroy()
end

function SmokeQuests.run(log)
    local Item, ItemFactory = require("entities.Item"), require("systems.ItemFactory")
    require("core.RNG").set_seed(5151)
    check_offers()
    check_expose(Item)
    check_deliveries(Item, ItemFactory)
    check_combat_quests(require("entities.Monster"))
    check_penalty()
    check_resume(Item)
    log("quests ok (none on day 1, 3 offers on days 2/4/7/10…, offers stay until the next refresh, one pick per refresh, deadline from accepting, keep "
        .. "accepting across cycles, max 3 held, auto-open only on refresh days or rewards, sting counts forgeries/curses, [Collect] pays, "
        .. "picked forged & purified deliveries, overclock trial at dawn, boss hunt + repair, overdue fines/surcharge, resume-safe)")
end

return SmokeQuests

-- tools/SmokeQuests.lua
-- 길드 의뢰 헤드리스 검사 (SmokeTest 가 SmokeGuild 다음에 실행) — 3택1 · 4분야 · 보상 수령 · 위약금 · 이어하기:
--   1일차엔 후보 없음 · 아침마다 서로 다른 후보 3개 · 하나를 수락하면 나머지 마감 · 같은 날 두 번째 수락 불가 · 맡은 의뢰 2건이면
--   가득(full) · 밤이 오면 후보는 조용히 내려감 · [의뢰] 배지(고를 후보 + 받을 보상 + 암시장)
--   감정 적발: 손님 유물의 등급 위조 · 숨은 저주만 센다 (균열 · 내 유물 X) → 달성(done)해도 보상은 [보상 수령] 때 지급
--   단조 납품: 조건(+강화 · 등급 — 브로커 희귀 +4) 미달이면 [납품] 불가 사유 → 맞는 유물을 넘기면 사라지고 수령하면 다음 결계 유지비 -10%
--   정화 납품: 지정 속성 · 오염도 0% · 과부하 시험: 새벽에 그 밤 과부하 유지 시간 판정 · 보스 토벌: 보스 처치 → 수령하면 긴급 수리
--   기한 초과: 위약금 즉시 차감, 모자란 몫은 다음 결계 유지비에 가산 · 이어하기(RunSave) 뒤에도 적발 구독이 그대로 동작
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

-- 후보로 올려 바로 맡는다 (하루 하나 제한은 이 검사에서만 풀어 둔다)
local function take(w, id, day, options)
    check(w.quests:post(id, day, options) ~= nil, "post " .. id)
    w.quests.picked_day = nil
    check(w.quests:accept(#w.quests.offers), "accept " .. id)
    return w.quests.board[#w.quests.board], #w.quests.board
end

local function check_offers()
    local Workshop, QUESTS = require("systems.Workshop"), require("data.quests")
    local w = Workshop({ difficulty = "broker" })
    check(w.quests:roll(1) == 0 and #w.quests.offers == 0, "no guild requests on day 1")
    w.day = 4
    check(w.quests:roll(4) == QUESTS.daily_offers, "three offers every morning")
    local seen = {}
    for _, offer in ipairs(w.quests.offers) do
        check(not seen[offer.id] and offer.state == "offer", "offers are distinct")
        seen[offer.id] = true
    end
    w.black_market:start_event("blood_moon")
    check(w.quests:pending_total() == 2 and w.quests:wants_attention(), "badge: one pick waiting + the black market offer")
    check(w.quests:accept(2) and w.quests.offers[2].state == "taken" and w.quests.offers[1].state == "closed"
        and w.quests.offers[3].state == "closed", "accepting one closes the other two")
    check(not w.quests:accept(1) and w.quests:pick_block() == "closed", "only one pick per day")
    check(w.quests:selectable_count() == 0 and not w.quests:wants_attention(), "nothing more to pick today")
    w.day = 5
    w.quests:roll(5)
    check(w.quests:accept(1) and w.quests:active_count() == 2, "next day: a second request")
    w.day = 6
    w.quests:roll(6)
    check(not w.quests:accept(1) and w.quests:pick_block() == "full", "two requests held: no more picks until one is done")
    w.quests.offers = {}
    w.quests:post("purify_delivery", 6)
    check(w:start_night() and #w.quests.offers == 0, "unpicked offers vanish quietly at nightfall")
    w:destroy()
end

local function check_expose(Item)
    local w = require("systems.Workshop")({ difficulty = "broker" })
    local expose = take(w, "expose_fraud", 3)
    check(expose.target == 3 and expose.deadline == 5 and expose.category == "appraisal", "broker sting: 3 exposures within 3 days")
    local gold, stones = w.gold, w.tempering_stones
    emit("appraisal:forgery_revealed", { item = Item("flame_sword", { claimed_grade = "rare" }), x = 0, y = 0 })
    emit("appraisal:flaw_revealed", { item = Item("cursed_dagger", { flaw = "curse" }), x = 0, y = 0 })
    emit("appraisal:flaw_revealed", { item = Item("flame_sword", { flaw = "crack" }), x = 0, y = 0 })
    local mine = Item("cursed_dagger", { flaw = "curse" })
    mine.owned = true
    emit("appraisal:flaw_revealed", { item = mine, x = 0, y = 0 })
    check(expose.progress == 2 and expose.state == "accepted", "only customer forgeries and hidden curses count (no cracks, no own relics)")
    emit("appraisal:forgery_revealed", { item = Item("storm_rod", { claimed_grade = "legendary" }), x = 0, y = 0 })
    check(expose.state == "done" and w.gold == gold and w.quests:claimable_count() == 1 and w.quests:wants_attention(),
        "the third exposure completes the request; the reward waits for [Collect]")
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
    w.inventory:place(good, "storage", 2)
    local before = w.tribute:amount_for(10)
    check(w.quests:deliver(index) and w.inventory:locate(good) == nil and forge.state == "done", "[Deliver] hands over the forged relic")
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
    local w = require("systems.Workshop")({ difficulty = "broker" })
    local quest = take(w, "expose_fraud", 3)
    w.day, w.gold = quest.deadline, 10
    local before = w.tribute:amount_for(10)
    w.quests:settle_night()
    check(quest.state == "failed" and w.gold == 0 and quest.paid == 10, "overdue: the fine is paid at once")
    check(w.tribute:amount_for(10) == before + quest.penalty - 10, "the unpaid fine is added to the next upkeep")
    w.day = 6
    w.quests:roll(6)
    for _, held in ipairs(w.quests.board) do
        check(held ~= quest, "failed requests leave the board in the morning")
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
    log("quests ok (3 offers a day, one pick closes the rest, max 2 held, quiet expiry, sting counts forgeries/curses, "
        .. "[Collect] pays, forged & purified deliveries, overclock trial at dawn, boss hunt + repair, fine + upkeep surcharge, resume-safe)")
end

return SmokeQuests

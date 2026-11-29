-- tools/SmokeUpgradeTree.lua
-- 공방 개조 설계도 트리 헤드리스 검사 (SmokeTest 가 SmokeSummons 다음에 실행): 32노드 · 91단계 · 끝 노드는 선행 노드 둘 다 ·
-- 새 노드 3종 — 손님 유입(하루 손님 +) · 임시 거치대 확장(칸 +) · 과부하 출력(과부하 연사 배율 +) · 효과 수치는 data 에서 읽는다 ·
-- 새 효과 4종 — 보급 창고(아침 보충 +%p · systems/Supplies) · 길드 장부(새 의뢰 보상 골드 배율 · systems/QuestRules) ·
-- 진열 조명(일일 수익 배율 · systems/DayCycle) · 야간 경계(주인공 감지 범위 · systems/LaneHeroAI) · 끝 노드가 더 센 값으로 덮어쓴다.
-- 제련 · 공방주 연장 가지: 숙련 제련(용광로 골드 비용 배율 · systems/Forge) · 보호 부적(파괴 확률 배율) · 갑주(주인공 방어 · HP) ·
-- 가벼운 걸음(이동속도) · 망치 단련(공격) ⇒ 전설의 장인(보호 부적 + 망치 단련).
-- 예전 저장: 버전 5(목록형 _levels → 트리 · 선행 채움 · 의뢰 게시판 → 진행 중만) · 버전 7(13노드 단계 → 같은 효과 단계)
-- (설계도 창 화면 · 비공개 노드 문구는 tools/SmokeGuildOverhaul)

local SmokeUpgradeTree = {}

local BALANCE = require("data.balance")

local function check(condition, message)
    if not condition then
        error("SmokeUpgradeTree: " .. message, 2)
    end
end

-- 설계도 트리: 32노드 · 91단계, 끝 노드는 선행 둘 다, 새 효과 (아침 보충 · 의뢰 보수 · 진열 수익 · 주인공 감지 범위 · 손님 · 거치대 · 과부하)
local function check_tree_effects()
    local Workshop = require("systems.Workshop")
    local UPGRADES = require("data.upgrades")
    local QuestRules = require("systems.QuestRules")
    local LaneHeroAI = require("systems.LaneHeroAI")
    local ranks = 0
    for _, id in ipairs(UPGRADES.order) do
        ranks = ranks + #UPGRADES.nodes[id].levels
    end
    local N = UPGRADES.nodes
    local function last(id, key) return N[id].levels[#N[id].levels][key] end
    check(#UPGRADES.order == 33 and ranks == 93, "the blueprint has 33 nodes / 93 ranks, got " .. #UPGRADES.order .. " / " .. ranks)
    local w = Workshop({ difficulty = "broker" })
    w.gold = 100000
    local function max_out(id)
        while w.upgrades:next_level(id) ~= nil do
            check(w.upgrades:buy(id), "buy " .. id)
        end
    end
    for _, id in ipairs({ "foundation", "lens_tune", "precision", "haggle", "supply_cache" }) do
        max_out(id)
    end
    max_out("salvage")
    check(not w.upgrades:is_revealed("rare_finds"), "an end node needs both parents (salvage + guild ledger)")
    max_out("guild_ledger")
    check(w.upgrades:is_revealed("rare_finds"), "both parents reveal the end node")
    w.supplies:spend("uv", 100)
    w.supplies:morning_refill()
    check(math.abs(w.supplies.uv - (BALANCE.supplies.morning_refill + last("supply_cache", "refill_bonus"))) < 0.01,
        "supply cache rank 3 refills its bonus each morning")
    local spec = require("data.quests").quests.expose_fraud
    local quest = QuestRules.build("expose_fraud", w, 2, require("core.RNG").stream("quests"))
    local ledger = last("guild_ledger", "quest_reward_mult")
    local plain = math.max(spec.reward.gold, (w.tribute:base_for(w.tribute:next_due(2)) or 0) * spec.reward.share)
    check(quest.reward.gold == math.floor(plain * ledger + 0.5), "the guild ledger raises new request gold x" .. ledger)
    local cap, rack = w.appraisal:daily_cap(), w.inventory:size("storage")
    max_out("customer_flow")
    check(w.appraisal:daily_cap() == cap + last("customer_flow", "summon_cap"), "foot traffic raises the daily guest cap")
    for _, id in ipairs({ "conduit", "synergy", "display_income", "wall", "hero_drill" }) do
        max_out(id)
    end
    check(w.upgrades:stat("income_mult", 1) == last("display_income", "income_mult") and w.upgrades:stat("synergy_mult", 1) == last("synergy", "synergy_mult"),
        "display lamps raise income, synergy boost raises synergy")
    max_out("rack_expand")
    check(w.inventory:size("storage") == rack + last("rack_expand", "storage_bonus"), "the rack extension adds rack slots")
    local rate = w.overclock_rules.rate_mult
    local ai = w.combat.hero.ai
    ai:reset()
    local monster = { x = ai.x + LaneHeroAI.engage_range() + 30, radius = 10 }
    check(not ai:in_range(monster), "a monster just past the base engage range is ignored")
    max_out("night_watch")
    check(ai:in_range(monster), "night watch widens the hero's engage range")
    check(not w.upgrades:is_revealed("vanguard") and not w.upgrades:is_revealed("resonance_core"), "end nodes wait for both parents")
    for _, id in ipairs({ "furnace", "master_forge", "cooling", "durability" }) do
        max_out(id)
    end
    local stones = w.shop:remaining("tempering_stone")
    max_out("stone_supply")
    check(w.shop:remaining("tempering_stone") == stones + last("stone_supply", "stone_limit"), "stone supply raises the daily guild stone limit")
    max_out("overclock_tune")
    check(math.abs(w.overclock_rules.rate_mult - (rate + last("overclock_tune", "overclock_rate_bonus"))) < 1e-9,
        "overclock output raises the lever fire-rate multiplier")
    check(w.upgrades:is_revealed("vanguard") and w.upgrades:is_revealed("resonance_core"), "every end node opens")
    max_out("resonance_core")
    check(w.upgrades:stat("synergy_mult", 1) == last("resonance_core", "synergy_mult") and w.upgrades:stat("wear_mult", 1) == last("resonance_core", "wear_mult")
        and w.upgrades:stat("forge_bonus", 0) == last("master_forge", "forge_bonus"),
        "end nodes override with their stronger values")
    w:destroy()
end

-- 제련 · 공방주 연장 가지: 용광로 비용 x0.85 · 파괴 확률 x0.4(줄어든 몫은 하락) · 주인공 방어 +10 · HP +30 · 이속 +15% · 공격 +6 ·
-- 전설의 장인(보호 부적 + 망치 단련 — 공격 x1.14 · 성공률 +17%p)
local function check_hero_forge_branches()
    local Workshop = require("systems.Workshop")
    local HeroStats = require("systems.HeroStats")
    local FORGE, N = require("data.forge"), require("data.upgrades").nodes
    local function last(id, key) return N[id].levels[#N[id].levels][key] end
    local item = require("systems.ItemFactory").make_ready("flame_sword", "common", 6)
    local w = Workshop({ difficulty = "broker" })
    w.gold = 100000
    local function max_out(id)
        while w.upgrades:next_level(id) ~= nil do
            check(w.upgrades:buy(id), "buy " .. id)
        end
    end
    local gold_before = w.forge:cost(item)
    local destroy_before = w.forge:odds(item).destroy
    local base = HeroStats.compute(w)
    for _, id in ipairs({ "foundation", "wall", "furnace", "master_forge" }) do
        max_out(id)
    end
    check(w.upgrades:is_revealed("forge_thrift") and not w.upgrades:is_revealed("forge_ward"), "the forging branch opens one node at a time")
    max_out("forge_thrift")
    check(w.forge:cost(item) == math.floor(FORGE.levels[7].gold * last("forge_thrift", "forge_cost_mult") + 0.5) and w.forge:cost(item) < gold_before,
        "skilled smelting cuts the furnace gold cost")
    max_out("forge_ward")
    local odds = w.forge:odds(item)
    check(w.forge:destroy_cut() == last("forge_ward", "destroy_cut") and odds.destroy < destroy_before * 0.7, "the ward charm cuts the break chance")
    check(math.abs(odds.success + odds.keep + odds.down + odds.destroy - 1) < 1e-6, "odds still add up to 1 (the cut moves into drops)")
    for _, id in ipairs({ "hero_drill", "night_watch", "hero_armor", "hero_stride" }) do
        max_out(id)
    end
    local after = HeroStats.compute(w)
    check(after.defense >= base.defense + last("hero_armor", "hero_defense") - 1e-6 or after.defense == require("data.hero").caps.defense,
        "owner's mail adds defense")
    check(after.max_hp == base.max_hp + last("hero_drill", "hero_hp") + last("hero_armor", "hero_hp"), "drills and mail raise the hero's HP")
    check(math.abs(after.move_speed / base.move_speed - (1 + last("hero_stride", "hero_speed"))) < 1e-6, "light step adds move speed")
    check(not w.upgrades:is_revealed("legend_smith"), "the legendary artisan needs both the ward charm and hammer drills")
    max_out("vanguard")
    max_out("hero_might")
    check(w.upgrades:is_revealed("legend_smith"), "both parents reveal the legendary artisan")
    local mid = HeroStats.compute(w).attack
    max_out("legend_smith")
    check(math.abs(HeroStats.compute(w).attack / mid - last("legend_smith", "hero_attack_mult") / last("vanguard", "hero_attack_mult")) < 1e-6
        and w.upgrades:stat("forge_bonus", 0) == last("legend_smith", "forge_bonus"), "the legendary artisan overrides hero attack and forge success")
    w:destroy()
end

local function check_migration()
    local RunSave, Workshop = require("systems.RunSave"), require("systems.Workshop")
    local w = Workshop({ difficulty = "broker" })
    local data = RunSave.snapshot(w)
    w:destroy()
    local base_hp = data.fields.max_hp
    data.version = 5
    data.systems.upgrades = { _levels = { grid = 2, lens = 3, brush = 1, furnace = 1, wall = 0 } }
    data.systems.quests = { board = {
        { id = "expose_fraud", kind = "expose", category = "appraisal", risk = "low", state = "pending", progress = 0, target = 3,
            posted = 1, deadline = 3, reward = { gold = 70, stones = 1, discount = 0, repair = 0 }, penalty = 35 },
        { id = "overclock_trial", kind = "overclock", category = "combat", risk = "mid", state = "accepted", progress = 0, target = 14,
            posted = 1, deadline = 2, reward = { gold = 60, stones = 2, discount = 0, repair = 0 }, penalty = 30 },
    } }
    local loaded = RunSave.deserialize(RunSave.serialize(data))
    check(loaded ~= nil and loaded.version == RunSave.VERSION, "a version 5 save still loads")
    local back = RunSave.resume(loaded, Workshop)
    local up = back.upgrades
    check(up:rank("conduit") == 2 and up:rank("lens_tune") == 3 and up:rank("precision") == 3 and up:rank("furnace") == 2
        and up:rank("wall") == 1 and up:rank("foundation") == 1 and back.upgrades:grid_stage() == 3,
        "old upgrade levels map onto the tree (same effects, parents filled in)")
    local N = require("data.upgrades").nodes
    check(back.max_hp == base_hp + N.foundation.levels[1].max_hp_bonus + N.wall.levels[1].max_hp_bonus,
        "filled-in parents add their wall HP (groundwork + wall rank 1)")
    check(#back.quests.board == 1 and back.quests.board[1].state == "accepted" and #back.quests.offers == 0,
        "old quest board keeps only accepted requests")
    back:destroy()
end

-- 버전 7 저장(13노드 · 20단계 트리): 노드 단계를 같은 효과의 단계로 — 방벽 3단계(75) → 5단계 · 용광로 2 → 3 · 흥정 1 → 3
local function check_v7_ranks()
    local RunSave, Workshop = require("systems.RunSave"), require("systems.Workshop")
    local w = Workshop({ difficulty = "broker" })
    local data = RunSave.snapshot(w)
    w:destroy()
    data.version = 7
    data.fields.max_hp = data.fields.max_hp + 85                  -- 예전 기초 정비 10 + 방벽 3단계 75 가 이미 들어간 값
    data.systems.upgrades = { _ranks = { foundation = 1, wall = 3, furnace = 2, lens_tune = 1, haggle = 1, conduit = 1 } }
    local back = RunSave.resume(RunSave.deserialize(RunSave.serialize(data)), Workshop)
    local up, N = back.upgrades, require("data.upgrades").nodes
    check(up:rank("wall") == 5 and up:rank("furnace") == 3 and up:rank("haggle") == 3 and up:rank("lens_tune") == 3
        and up:stat("max_hp_bonus", 0) == N.foundation.levels[1].max_hp_bonus + N.wall.levels[5].max_hp_bonus
        and up:stat("forge_bonus", 0) == N.furnace.levels[3].forge_bonus and back.max_hp == data.fields.max_hp,
        "a version 7 tree keeps the same effects on the bigger tree (no extra HP)")
    back:destroy()
end

function SmokeUpgradeTree.run(log)
    require("core.RNG").set_seed(7272)
    check_tree_effects()
    check_hero_forge_branches()
    check_migration()
    check_v7_ranks()
    log("upgrade tree ok (33 nodes / 93 ranks, stone supply +, end nodes need both parents, morning refill, request gold, daily guests +, rack slots +, "
        .. "overclock rate +, income, engage, end nodes override, forge cost, break guard, hero def/hp/speed/attack, "
        .. "v5 list + v7 tree saves keep their effects)")
end

return SmokeUpgradeTree

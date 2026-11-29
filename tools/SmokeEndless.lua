-- tools/SmokeEndless.lua
-- 심연 무한 모드 (systems/EndlessMode · data/endless.lua): 승리 스냅숏 → 무한 모드 진입(진열장 · 각성 장비 · 개조 · 골드 · 의뢰 그대로 ·
-- 계약 다음 날 아침) · 무한 강화(위협도 · 방벽 피해 · 중간급 비중) · 10일 보스 웨이브 · 결계 유지비 상한 · 20일 포탈 정예 결전
-- (도전 / 건너뜀 · 강화 배율 · 보상 · 패배 = 끝) · 밤 하나를 실제로 치르고 다음 날로 · HUD 표기(ko/en) · 저장/이어하기 왕복 ·
-- 끝나면 최고 도달 일수 기록(신기록만 · progress.txt 내보내기/읽기 · 예전 파일 호환) · 정산 화면 · 결과 화면 [이어하기] 버튼.
-- --shots: smoke_endless_day.png · smoke_endless_result.png · smoke_endless_victory_button.png

local SmokeEndless = {}

local function check(cond, label)
    if not cond then
        error("SmokeEndless: " .. label, 2)
    end
end

local function make_contract()
    local Workshop, ItemFactory = require("systems.Workshop"), require("systems.ItemFactory")
    local w = Workshop({ difficulty = "apprentice", starter = true })
    w.upgrades:buy("foundation")
    w.gold = 100000
    w.upgrades:buy("conduit")
    local sword = ItemFactory.make_ready("flame_sword", "legendary", 10)
    sword.awakenings, sword.awaken_marks = { "keen_edge", "twin_shot" }, { [5] = true, [8] = true }
    w.inventory:remove(w.inventory:get("grid", 12))
    w.inventory:place(sword, "grid", 12)
    w.inventory:place(ItemFactory.make_ready("storm_rod", "rare", 7), "grid", 13)
    w.inventory:place(ItemFactory.make_ready("guild_plate", "rare", 4), "hero", 3)
    w.inventory:place(ItemFactory.make_ready("frost_crossbow", "rare", 2), "storage", 1)
    w.day, w.gold, w.tempering_stones, w.phase = w.max_days, 12345, 9, "night"
    w.max_hp, w.hp = 99999, 99999          -- 흐름 검사용 (밤 하나를 끝까지 치른다 — 밸런스와 무관)
    return w, sword
end

local function check_entry()
    local RunSave, Workshop, EndlessMode = require("systems.RunSave"), require("systems.Workshop"), require("systems.EndlessMode")
    local w = make_contract()
    local ranks = { foundation = w.upgrades:rank("foundation"), conduit = w.upgrades:rank("conduit") }
    local snapshot = RunSave.snapshot(w)
    w:destroy()
    local e = RunSave.resume(snapshot, Workshop, true)
    EndlessMode.begin(e)
    local grid, hero = e.inventory:get("grid", 12), e.inventory:get("hero", 3)
    check(e.endless ~= nil and e.day == 31 and e.phase == "day" and e.result == nil and e.max_days >= 9999, "endless starts the next morning")
    check(e.gold == 12345 and e.tempering_stones == 9, "gold and stones carry over")
    check(grid ~= nil and grid.proto_id == "flame_sword" and grid.level == 10 and #grid.awakenings == 2
        and e.inventory:get("grid", 13).level == 7 and hero.proto_id == "guild_plate" and hero.level == 4
        and e.inventory:get("storage", 1).proto_id == "frost_crossbow", "showcase, awakened gear, hero gear and rack carry over")
    check(e.upgrades:rank("foundation") == ranks.foundation and e.upgrades:rank("conduit") == ranks.conduit, "upgrade tree carries over")
    return e
end

local function check_scaling(e)
    local WaveCrowd, WaveSpawner, RNG = require("systems.WaveCrowd"), require("systems.WaveSpawner"), require("core.RNG")
    local ENDLESS = require("data.endless")
    local s31, s70 = e.endless:night_scaling(31), e.endless:night_scaling(70)
    check(s31.hp > 1 and s70.hp > s31.hp * 2 and s70.damage > s31.damage and s70.mid_mix > s31.mid_mix, "endless threat climbs steeply")
    check(e.endless:night_scaling(9000).hp == ENDLESS.threat.hp_cap, "endless threat has a ceiling (no overflow)")
    local base = WaveCrowd.threat(e:wave_day(70))
    check(WaveCrowd.threat(e:wave_day(70), s70).percent > base.percent * 2, "the threat % shown on screen includes the endless scaling")
    local schedule = { boss = e.boss_rules, midboss = e.midboss_rules, rules = e.rules }
    local plain = WaveSpawner(70, RNG.stream("fx"), schedule, {}, 40)
    local scaled = WaveSpawner(70, RNG.stream("fx"), schedule, { endless = { hp = 1, damage = 1, mid_mix = 2 } }, 40)
    local ENEMIES = require("data.enemies")
    for i, entry in ipairs(plain._entries) do
        local want = ENEMIES.monsters[entry.id].tier == "mid" and entry.weight * 2 or entry.weight
        check(math.abs(scaled._entries[i].weight - want) < 1e-6, "endless mid-tier mix scales only mid-tier weights")
    end
    for _, day in ipairs({ 40, 50, 100 }) do
        local _, kind = WaveSpawner.headliner(day)
        check(kind == "boss", "a big boss wave every 10 days (day " .. day .. ")")
    end
    local tribute = e.tribute
    check(tribute:is_due_day(40) and tribute:amount_for(40) > 0, "upkeep keeps coming every 10 days")
    local far = tribute:base_for(9990)
    check(far ~= nil and far <= ENDLESS.tribute.cap * (e.rules.tribute_mult or 1) * 1.5 and far == far, "far upkeep is capped (no overflow)")
    check(e.tribute:schedule(e.rules.days)[3] == 30, "contract upkeep schedule still ends with the contract")
end

local function check_night(e)
    e.combat:set_dawn_gate(false)
    check(e:start_night(), "an endless night starts")
    check(e.combat.threat.percent > require("systems.WaveCrowd").threat(e:wave_day(31)).percent, "tonight's threat is endless-scaled")
    local guard = 0
    while e.phase == "night" and e.result == nil and guard < 9000 do
        e:update(1 / 30)
        guard = guard + 1
    end
    check(e.result == nil and e.day == 32 and e.phase == "day", string.format("the endless night ends and day 32 begins (result %s, day %d, phase %s, hp %.1f, guard %d, alive %d)",
        tostring(e.result), e.day, e.phase, e.hp, guard, e.combat:alive_count()))
end

local function check_elite(e)
    local PortalExpedition, ENDLESS = require("systems.PortalExpedition"), require("data.endless")
    e.day, e.phase = 40, "day"
    e.gold = math.max(e.gold, 200000)                     -- 40일 = D-0 결계 유지비 (영업 마감 때 자동 납부)
    local offer = e.endless:elite_offer()
    check(offer ~= nil and offer.elite == 1 and offer.boss == "warden" and e.endless:elite_offer(60).boss == "master"
        and e.endless:elite_offer(39) == nil, "elite portal duels every 20 days, warden then master")
    check(PortalExpedition.tonight(e) == nil, "the elite duel is opt-in (default: lane night)")
    check(e.endless:toggle_elite() and PortalExpedition.tonight(e) ~= nil, "accepting the elite duel")
    check(e.endless:toggle_elite() and PortalExpedition.tonight(e) == nil and e.endless:toggle_elite(), "cancel and accept again")
    e.combat:set_dawn_gate(false)
    check(e:start_night() and e.phase == "portal" and e.portal ~= nil, "the elite night enters the portal")
    local boss = e.portal.boss
    local ramp = require("systems.DayHpRamp").portal(e.difficulty_id, e.day)     -- 패치 E 일차 체력 곡선 몫 (포탈 보스)
    check(math.abs(boss.max_hp - require("data.portal_combat").bosses.warden.hp * ENDLESS.portal.hp_base * ramp) < 1e-6
        and e.portal.damage_mult == ENDLESS.portal.damage_base, "the elite warden is empowered")
    e.portal.intro = 0
    boss.hp = 1
    e.portal:strike_boss(50, { source = "attack" })
    e.portal:update(1 / 60, {})
    local stones = e.tempering_stones
    local rewards = PortalExpedition.finish(e)
    check(e.portal == nil and rewards.stones >= ENDLESS.portal.stones and e.tempering_stones >= stones + rewards.stones
        and e.endless.elites.won == 1, "an elite win pays stones and gold")
end

local function check_texts(e, K, shots)
    local I18n, CalendarText = require("systems.I18n"), require("ui.CalendarText")
    I18n.set_language("en")
    check(CalendarText.full(e) == "Day " .. e.day .. " (Endless)", "en endless date")
    I18n.set_language("ko")
    check(CalendarText.full(e) == e.day .. "일 (무한)", "ko endless date")
    local hud = require("ui.Hud")()
    K.render("smoke_endless_day.png", shots, function() hud:draw(e, 1.0) end)
end

local function check_save(e)
    local RunSave = require("systems.RunSave")
    e.day, e.phase = 60, "day"
    e.endless:toggle_elite()
    local text = RunSave.serialize(RunSave.snapshot(e))
    local data = RunSave.deserialize(text)
    check(data ~= nil and data.version == RunSave.VERSION and data.systems.endless ~= nil, "endless save serializes (version " .. RunSave.VERSION .. ")")
    local back = RunSave.resume(data, require("systems.Workshop"))
    check(back.endless ~= nil and back.day == 60 and back.max_days >= 9999 and back.endless:is_accepted(60)
        and back.endless.start_day == 31 and back.endless.elites.won == 1, "endless resume restores the mode, day and elite choice")
    back:destroy()
    local old = RunSave.deserialize((text:gsub('%["version"%]=' .. RunSave.VERSION, '["version"]=9')))
    check(old ~= nil, "version 9 saves still load")
end

local function check_record(e, K, shots)
    local Progress, RunResult = require("systems.Progress"), require("systems.RunResult")
    Progress.use_memory_only()
    e.day = 47
    local result = RunResult.build(e, "defeat")
    check(result.endless ~= nil and result.endless.record and result.endless.day == 47 and result.ending == nil
        and result.endless_snapshot == nil, "an endless defeat records a new best day (no ending)")
    check(Progress.best_endless_day() == 47 and Progress.export():find("best_endless_day=47", 1, true), "best day saved in progress.txt")
    e.day = 40
    check(not RunResult.build(e, "bankrupt").endless.record and Progress.best_endless_day() == 47, "a shorter run keeps the record")
    Progress.import("tutorial_done=1\ncleared=apprentice\n")
    check(Progress.best_endless_day() == 0, "an older progress.txt without the key loads as 0")
    Progress.import(Progress.export():gsub("best_endless_day=0", "best_endless_day=88"))
    check(Progress.best_endless_day() == 88, "best day restores")
    local GameOverState = require("states.GameOverState")
    local screen = GameOverState()
    screen:enter(result)
    screen:update(2)                       -- 페이드 인이 끝난 화면
    K.render("smoke_endless_result.png", shots, function() screen:draw() end)
    local victory = GameOverState()
    victory:enter({ reason = "victory", difficulty = "apprentice", endless_snapshot = {}, rp = { total = 1, days = 0, tributes = 0,
        kills = 0, clear = 0, mult = 1 }, achievements_new = { "first_clear" } })
    victory:update(2)
    check(victory._endless_button ~= nil and screen._endless_button == nil, "only a contract victory offers the endless button")
    K.render("smoke_endless_victory_button.png", shots, function() victory:draw() end)
    Progress.use_memory_only()
end

function SmokeEndless.run(log, shots)
    local K = require("tools.SmokeTraceBattle").kit
    require("systems.MetaProgression").use_memory_only()
    require("systems.Progress").use_memory_only()
    local e = check_entry()
    check_scaling(e)
    check_night(e)
    check_texts(e, K, shots)
    check_elite(e)
    check_save(e)
    check_record(e, K, shots)
    e:destroy()
    log("endless ok (victory snapshot → day 31 with showcase/awakened gear/tree/gold, steep capped threat, mid-tier mix, "
        .. "10-day bosses, capped upkeep, opt-in elite duels, night → day 32, save round trip, best day record, tally screen)")
end

return SmokeEndless

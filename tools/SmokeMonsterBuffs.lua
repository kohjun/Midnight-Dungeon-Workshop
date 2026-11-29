-- tools/SmokeMonsterBuffs.lua
-- 패치 E 검사 (SmokeTest 가 SmokeWaves 다음에 실행 — systems/DayHpRamp · MonsterBuffs · LaneBuffSkills · PortalBoss, data/monster_buffs.lua):
--   ① 일차 체력 곡선: 1 ~ 7일 1.00 · 15일 가운데 · 30일 = 계약 목표(견습 1.3 · 브로커 1.75 · 베테랑 2.2) · 30일 뒤 추가 배율 완충 ·
--      계약 내내 '기존 체력 × 곡선'이 한 번도 줄지 않음 ·
--      그 밤 위협도(WaveCrowd.threat)에 실린다 · 포탈 보스 체력은 hp_ramp_share 몫
--   ② 방어막 부여(ally_shield_3): 반경 안 아군 최대 3마리 · 반경 밖 · 시전자 제외 · 첫 타격 0 피해 + "monster:shield_broken" · 두 번째 정상 ·
--      화상(silent)은 방어막을 깨지 않는다 · 경직이 예고를 끊는다 · 1~7일 잡몹은 스킬이 없다
--   ③ 공격 2배(방벽 피해) · 방어 2배 · 자기 강화 배율 · 같은 버프는 시간만 새로 · 하한 25% · 5초 뒤 풀림 · 체력 65% 자기 강화
--   ④ 포탈 보스: 스스로 버프 · 방어막이 타격 하나를 막음 · 저스트 가드가 버프 하나를 풀고 충격파가 들어간다
--   ⑤ 화면(tools/SmokeMonsterBuffsView): 밤 레인 아이콘 · 링 · 빛줄기 / 포탈 보스 아이콘 — 체력 막대와 겹치지 않음

local SmokeMonsterBuffs = {}

local DT = 1 / 60

local function check(condition, message)
    if not condition then
        error("SmokeMonsterBuffs: " .. message, 2)
    end
end

local function near(a, b, eps)
    return math.abs(a - b) <= (eps or 1e-6)
end

local function check_ramp()
    local DayHpRamp, WaveCrowd = require("systems.DayHpRamp"), require("systems.WaveCrowd")
    local R, MODES = require("data.combat").day_hp_ramp, require("data.difficulties").modes
    for id, target in pairs({ apprentice = 1.3, broker = 1.75, veteran = 2.2, abyss = 2.2, master_trace = 2.2 }) do
        check(MODES[id].hp_ramp == target, id .. " ramps to x" .. target .. " on day 30")
        local at = function(day) return DayHpRamp.for_contract(id, day) end
        check(at(1) == 1 and at(R.start) == 1, id .. ": days 1~" .. R.start .. " stay at 1.00")
        check(at(15) > 1 and at(15) < 1 + (target - 1) * 0.5, id .. ": day 15 is part way, still gentle")
        check(near(at(R.pivot), target), id .. ": day 30 reaches the target")
        local prev, pace, days = 0, MODES[id].pace, MODES[id].days
        for day = 1, days + 60 do
            local hp = WaveCrowd.threat(1 + (day - 1) * pace, nil, at(day)).hp
            check(hp >= prev - 1e-9, id .. ": monster HP never drops (day " .. day .. ")")
            prev = hp
        end
        check(at(45) < target and at(45) > 1 and at(days + 60) >= 1 + (target - 1) * R.tail - 1e-9,
            id .. ": after day 30 the extra eases toward its kept share")
    end
    local w = require("systems.Workshop")({ difficulty = "broker" })
    w.day, w.max_hp, w.hp = 30, 100000, 100000
    w.gold = 1e6
    check(w:start_night(), "night 30 starts")
    local base = WaveCrowd.threat(w:wave_day(30), nil).hp * (w:night_modifiers().hp_mult or 1)
    check(near(w.combat.threat.hp, base * 1.75, 1e-6), "the night's threat carries the x1.75 ramp")
    w:destroy()
    local PORTAL = require("data.portal_combat")
    local camp = require("systems.Workshop")({ difficulty = "master_trace" })
    require("tools.DevPortal").prepare(camp, { boss = "warden", gear = "kit", lit = 4 })
    check(camp:start_night() and camp.portal ~= nil, "the warden duel opens")
    local share = 1 + (DayHpRamp.for_contract("master_trace", camp.day) - 1) * PORTAL.hp_ramp_share
    check(near(camp.portal.boss.max_hp, PORTAL.bosses.warden.hp * share, 1e-6), "the portal boss uses the share of the ramp")
    camp:destroy()
end

local function place(combat, id, x, y)
    local monster = require("entities.Monster")(id, x, y, 1, 0, 1, require("data.layout").night.field_scale)
    monster.speed = 0
    combat.monsters[#combat.monsters + 1] = monster
    return monster
end

local function check_shield()
    local EventBus, MonsterBuffs, LaneBuffSkills = require("core.EventBus"), require("systems.MonsterBuffs"), require("systems.LaneBuffSkills")
    local BUFFS = require("data.monster_buffs")
    local w = require("systems.Workshop")({ difficulty = "broker" })
    w.day, w.gold, w.max_hp, w.hp = 20, 1e6, 100000, 100000
    check(w:start_night(), "night 20 starts")
    local combat = w.combat
    combat.monsters = {}
    local caster = place(combat, "slime", 900, 450)
    local allies = {}
    for i = 1, 5 do
        allies[i] = place(combat, "goblin", 900 + i * 22, 450 + (i % 2) * 30)
    end
    local far = place(combat, "goblin", 900 + BUFFS.skills.ally_shield_3.radius + 60, 450)
    local probe, casts, broken = {}, {}, {}
    EventBus.subscribe("monster:skill_cast", function(p) casts[#casts + 1] = p end, { owner = probe })
    EventBus.subscribe("monster:shield_broken", function(p) broken[#broken + 1] = p.monster end, { owner = probe })
    MonsterBuffs.give_skill(caster, "ally_shield_3", nil, 0)
    caster.stagger_time = 0.2
    combat.buffs:update(DT)
    combat.buffs:update(DT)
    check(caster.skill.state == "cooldown", "a stagger breaks the telegraph")
    caster.stagger_time, caster.skill.timer = 0, 0
    for _ = 1, math.ceil((BUFFS.skills.ally_shield_3.telegraph + 0.05) / DT) do
        combat.buffs:update(DT)
    end
    check(#casts == 1 and #casts[1].targets == 3, "the shield cast picks 3 allies")
    local shielded = 0
    for _, ally in ipairs(allies) do
        shielded = shielded + (MonsterBuffs.has(ally, "shield_1hit") and 1 or 0)
    end
    check(shielded == 3 and not MonsterBuffs.has(far, "shield_1hit") and not MonsterBuffs.has(caster, "shield_1hit"),
        "3 allies in range get a shield, not the caster or the far one")
    local target = casts[1].targets[1]
    local hp = target.hp
    combat:damage_monster(target, 3, nil, true, "fire")
    check(target.hp < hp and MonsterBuffs.has(target, "shield_1hit"), "a burn tick does not break the shield")
    hp = target.hp
    combat:damage_monster(target, 5, nil, false, "physical")
    check(target.hp == hp and #broken == 1 and broken[1] == target and not MonsterBuffs.has(target, "shield_1hit"),
        "the first hit is fully blocked and breaks the shield")
    combat:damage_monster(target, 5, nil, false, "physical")
    check(near(target.hp, hp - 5, 1e-6), "the second hit lands in full")
    check(LaneBuffSkills.share(7, BUFFS.skills.self_fortify_5s.unlock) == 0 and combat.buffs:roll(place(combat, "goblin", 1, 1), 5) == nil,
        "monsters before the unlock days carry no skills")
    EventBus.unsubscribe_owner(probe)
    w:destroy()
end

local function check_mults()
    local EventBus, MonsterBuffs, BUFFS = require("core.EventBus"), require("systems.MonsterBuffs"), require("data.monster_buffs")
    local w = require("systems.Workshop")({ difficulty = "broker" })
    w.day, w.gold, w.max_hp, w.hp = 20, 1e6, 100000, 100000
    check(w:start_night(), "night starts")
    local combat = w.combat
    combat.monsters = {}
    local ogre = place(combat, "ogre", 1000, 450)
    local hits, probe = {}, {}
    EventBus.subscribe("combat:wall_hit", function(p) hits[#hits + 1] = p.damage end, { owner = probe, priority = -100 })
    combat:_hit_wall(ogre)
    MonsterBuffs.apply(ogre, "atk_x2")
    combat:_hit_wall(ogre)
    check(near(hits[2], hits[1] * 2, 1e-6), "attack x2 doubles the wall damage")
    MonsterBuffs.update(ogre, 3)
    MonsterBuffs.apply(ogre, "atk_x2")
    check(near(ogre.buffs.atk_x2.time, BUFFS.buffs.atk_x2.duration) and #MonsterBuffs.active_list(ogre) == 1, "the same buff only refreshes")
    MonsterBuffs.update(ogre, BUFFS.buffs.atk_x2.duration + 0.05)
    check(not MonsterBuffs.has(ogre, "atk_x2") and MonsterBuffs.dealt_mult(ogre) == 1, "buffs run out after 5 seconds")
    local function taken(amount)
        local hp = ogre.hp
        combat:damage_monster(ogre, amount, nil, false, "physical")
        return hp - ogre.hp
    end
    local plain = taken(10)
    MonsterBuffs.apply(ogre, "def_x2")
    check(near(taken(10), plain * 0.5, 1e-6), "defense x2 halves the damage taken")
    MonsterBuffs.apply(ogre, "self_fortify")
    check(near(taken(10), plain * BUFFS.floor, 1e-6), "both together stop at the 25% floor")
    local saved = BUFFS.buffs.def_x2.taken
    BUFFS.buffs.def_x2.taken = 0.2
    check(near(taken(10), plain * BUFFS.floor, 1e-6), "never below the floor, however strong")
    BUFFS.buffs.def_x2.taken = saved
    local tank = place(combat, "mid_tank", 1100, 450)
    MonsterBuffs.give_skill(tank, "self_fortify_5s", nil, 0)
    tank.x = combat.range_x + 200
    combat.buffs:update(DT)
    check(tank.skill.state == "ready", "out of range at full HP, Iron Stance waits")
    tank.hp = tank.max_hp * 0.6
    for _ = 1, 50 do combat.buffs:update(DT) end
    check(MonsterBuffs.has(tank, "self_fortify"), "below 65% HP it fortifies itself")
    EventBus.unsubscribe_owner(probe)
    w:destroy()
end

local function check_portal()
    local EventBus, MonsterBuffs, BUFFS = require("core.EventBus"), require("systems.MonsterBuffs"), require("data.monster_buffs")
    local w = require("systems.Workshop")({ difficulty = "master_trace" })
    require("tools.DevPortal").prepare(w, { boss = "master", gear = "kit", lit = 4 })
    check(w:start_night() and w.portal ~= nil, "the final duel opens")
    local combat = w.portal
    combat.intro, combat.boss.timer = 0, 99
    local boss = combat.boss
    check(boss.skill ~= nil and boss.skill.id == BUFFS.portal.master[1], "the boss starts with its first buff skill")
    local casts, probe = 0, {}
    EventBus.subscribe("monster:skill_cast", function(p) casts = casts + (p.portal and 1 or 0) end, { owner = probe })
    boss.skill.timer = 0
    for _ = 1, 60 do combat:update(DT, {}) end
    check(casts == 1 and #MonsterBuffs.active_list(boss) >= 1 and boss.skill.id == BUFFS.portal.master[2], "the boss buffs itself, then rotates")
    MonsterBuffs.apply(boss, "shield_1hit")
    local hp = boss.hp
    check(combat:strike_boss(100, { source = "attack" }) == 0 and boss.hp == hp and not MonsterBuffs.has(boss, "shield_1hit"),
        "the boss shield blocks one blow")
    local dispelled = {}
    EventBus.subscribe("monster:buff_dispelled", function(p) dispelled[#dispelled + 1] = p.buff end, { owner = probe })
    MonsterBuffs.apply(boss, "shield_1hit")
    MonsterBuffs.apply(boss, "atk_x2")
    combat.hero.x, combat.hero.y = boss.x - 80, boss.y
    combat:just_guard()
    check(dispelled[1] == "shield_1hit" and not MonsterBuffs.has(boss, "shield_1hit") and MonsterBuffs.has(boss, "atk_x2"),
        "a Just Guard dispels one buff, the shield first")
    EventBus.unsubscribe_owner(probe)
    w:destroy()
end

function SmokeMonsterBuffs.run(log, shots)
    check_ramp()
    check_shield()
    check_mults()
    check_portal()
    require("tools.SmokeMonsterBuffsView").run(shots)
    log("monster buffs ok (day HP curve 1.00 to day 7, gentle day 15, x1.3/1.75/2.2 on day 30, eases after, threat + portal "
        .. "share, total HP never drops; shield cast 3 allies in range, first hit blocked, second lands, burns pass, stagger breaks the cast, none before "
        .. "the unlock; attack x2 wall, defense x2 half, 25%% floor, refresh, 5 s expiry, 65%% fortify; portal boss self-buff, shield "
        .. "blocks a blow, Just Guard dispels; lane + portal icons above the bars)")
end

return SmokeMonsterBuffs

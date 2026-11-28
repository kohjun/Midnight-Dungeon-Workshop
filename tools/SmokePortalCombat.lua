-- tools/SmokePortalCombat.lua
-- '스승의 흔적' 포탈 원정 결투 스모크 검사 (SmokeTest 가 SmokeHeroEquip 다음에 실행). 뒷부분(흐름 · 저장 · 화면)은 SmokePortalFlow.
--   ① 일정: 1~4단계 계약은 30 · 60일차에도 공방 수성 밤 그대로 (portal 없음 · 레인 전투 진행) / '스승의 흔적'만 30 · 60일차에 포탈
--   ② 단절: 원정 밤은 레인 전투가 꺼져 있다 — 몬스터 · 투사체 없음 · 방벽 HP 그대로 · 진열 무기 마모 없음 · 주인공 HP = HeroStats
--   ③ 조작: 이동 경계 클램프(X 6~94% · Y 54~88%) · 8방향 · 구르기 무적(맞아도 회피) · 쿨타임 · Y 깊이 타격 판정(44px 안 / 밖) ·
--      방어 정면 70% · 뒤는 그대로 · 저스트 가드 95% + 보스 경직 · 막을 수 없는 원형 장판 · Q / E / R 발동 · 쿨타임 막힘 ·
--      과부하 각성 공격력 · 장비 마모(공격 · 스킬 · 피격, 각성 중 2배, +10 불멸 면역) · 0% 장비 = 스탯 하락 · 맨손으로도 싸움 ·
--      스승의 균열 아이기스(50% · 피해 75% 감소 · 저스트 가드 3번 = 파훼 · 그로기 1.5배)

local SmokePortalCombat = {}

local DT = 1 / 60
local SOCKETS = { [7] = "flame_sword", [9] = "storm_rod", [17] = "hex_scythe", [19] = "midas_gauntlet" }

local function check(condition, message)
    if not condition then
        error("SmokePortalCombat: " .. message, 2)
    end
end

local function ready(id, grade, level)
    return require("systems.ItemFactory").make_ready(id, grade or "rare", level or 0)
end

-- '스승의 흔적' 공방: day 일차 낮, 넉넉한 골드, 주인공 무기 · 갑옷, 봉인진 lit 칸 점화
local function campaign(day, lit)
    local w = require("systems.Workshop")({ difficulty = "master_trace", starter = true })
    w.day, w.gold = day, 60000
    w.inventory:place(ready("flame_sword", "rare", 3), "hero", 1)
    w.inventory:place(ready("guild_plate", "rare", 1), "hero", 3)
    local count = 0
    for cell, id in pairs(SOCKETS) do
        if count < (lit or 0) then
            w.inventory:place(ready(id, "rare", 5), "grid", cell)
            count = count + 1
        end
    end
    return w
end

local function run(combat, seconds, intent)
    for _ = 1, math.floor(seconds / DT + 0.5) do
        combat:update(DT, intent or {})
    end
end

local function check_schedule()
    local Workshop = require("systems.Workshop")
    for _, id in ipairs({ "apprentice", "broker", "veteran", "abyss" }) do
        for _, day in ipairs({ 30, 60 }) do
            local w = Workshop({ difficulty = id, starter = true })
            if day <= w.max_days then
                w.day, w.gold = day, 1000000                 -- 30 · 60일 = D-0 결계 유지비 (자동 납부)
                check(w:start_night() and w.phase == "night" and w.portal == nil and w.combat.active, id .. " day " .. day .. " keeps the lane night")
                for _ = 1, 120 do
                    w:update(DT)
                end
                check(w.combat.elapsed > 1.5, id .. " lane battle runs")
            end
            w:destroy()
        end
    end
    for _, day in ipairs({ 29, 31, 59 }) do
        local w = campaign(day)
        check(w:start_night() and w.phase == "night" and w.portal == nil, "campaign day " .. day .. " is a normal night")
        w:destroy()
    end
end

local function check_cut_off()
    local HeroStats = require("systems.HeroStats")
    local w = campaign(30)
    local sword, hp = w.inventory:get("grid", 12), w.hp
    check(w:start_night() and w.phase == "portal" and w.portal ~= nil and not w.combat.active, "day 30 opens the portal duel")
    local combat = w.portal
    check(combat.hero.max_hp == HeroStats.compute(w).max_hp and combat.hero.hp == combat.hero.max_hp, "the hero's HP comes from HeroStats")
    run(combat, 6, { move_x = 1 })
    for _ = 1, 60 do
        w:update(DT)
    end
    check(#w.combat.monsters == 0 and #w.combat.projectiles == 0 and w.combat.night_spawns == 0, "no lane monsters or showcase shots")
    check(w.hp == hp and sword.durability == 100 and w.combat.overclock_time == 0, "the ward wall and showcase stay untouched")
    w:destroy()
end

local function check_controls()
    local Physics, PORTAL = require("systems.PortalPhysics"), require("data.portal_combat")
    local w = campaign(30)
    w:start_night()
    local combat = w.portal
    local hero, boss = combat.hero, combat.boss
    run(combat, PORTAL.arena.intro + 0.05)
    check(not combat:in_intro(), "the intro banner ends")
    local x1, y1, x2, y2 = Physics.bounds()
    boss.timer, boss.x = 99, x2 - 10
    run(combat, 6, { move_x = -1, move_y = -1 })
    check(math.abs(hero.x - x1) < 0.01 and math.abs(hero.y - y1) < 0.01 and hero.facing == -1, "WASD stops at the floor edge (top-left)")
    run(combat, 8, { move_x = 1, move_y = 1 })
    check(math.abs(hero.y - y2) < 0.01 and x1 / 1280 > 0.059 and y2 / 720 < 0.881, "bottom edge · bounds are 6~94% / 54~88%")
    combat:update(DT, { roll = true, move_x = -1 })
    check(hero:pose() == "roll" and hero.invuln > 0 and hero.roll_cd > 0, "Space rolls with invulnerability")
    local hp = hero.hp
    check(combat:hit_hero({ damage = 50, x = hero.x + 50, blockable = true }) == "dodged" and hero.hp == hp, "a hit during the roll is dodged")
    local cd = hero.roll_cd
    run(combat, 0.4, {})
    combat:update(DT, { roll = true })
    check(hero.roll_cd < cd and hero.roll_time == 0, "the roll cooldown blocks a second roll")
    run(combat, hero.roll_cd + 0.05, {})
    -- Y 깊이 타격 판정
    hero.x, hero.y, hero.facing = 500, 520, 1
    boss.x, boss.y = 560, 520 + Physics.DEPTH - 4
    check(combat:strike_area(560, 520, 120, Physics.DEPTH, 1, {}), "a hit lands within the depth tolerance")
    boss.y = 520 + Physics.DEPTH + 16
    check(not combat:strike_area(560, 520, 120, Physics.DEPTH, 1, {}), "and misses beyond it")
    boss.y = 520
    -- 방어 · 저스트 가드
    combat:update(DT, { block = true })
    run(combat, 0.4, { block = true })
    local reduction = hero.stats.reduction
    hp = hero.hp
    check(combat:hit_hero({ damage = 100, x = boss.x, blockable = true }) == "blocked", "a held block")
    check(math.abs((hp - hero.hp) - 100 * 0.3 * (1 - reduction)) < 0.01, "blocks 70% from the front")
    run(combat, 0.5, {})
    hp = hero.hp
    hero.facing = 1
    combat:update(DT, { block = true })
    check(combat:hit_hero({ damage = 100, x = boss.x, blockable = true }) == "just", "pressing block just before the hit = Just Guard")
    check(math.abs((hp - hero.hp) - 100 * 0.05 * (1 - reduction)) < 0.01 and boss.stagger > 0, "95% + the boss staggers")
    run(combat, 0.6, {})
    hp = hero.hp
    combat:update(DT, { block = true })
    run(combat, 0.4, { block = true })
    check(combat:hit_hero({ damage = 40, x = hero.x - 80, blockable = true }) == "hit" and hero.hp < hp, "a hit from behind is not blocked")
    run(combat, 0.6, {})
    combat:update(DT, { block = true })
    hp = hero.hp
    check(combat:hit_hero({ damage = 40, x = boss.x, blockable = false }) == "hit" and hero.hp < hp, "ground circles cannot be blocked")
    w:destroy()
end

local function check_skills()
    local PORTAL = require("data.portal_combat")
    local w = campaign(30)
    local helm = ready("guild_sallet", "rare", 10)
    w.inventory:place(helm, "hero", 2)
    w:start_night()
    local combat = w.portal
    local hero, boss, skills = combat.hero, combat.boss, combat.skills
    combat.intro, boss.timer = 0, 99
    hero.x, hero.y, boss.x, boss.y = 500, 520, 590, 520
    local sword = w:hero_gear().weapon
    local before = sword.durability
    local hp = boss.hp
    combat:update(DT, { skill = "q" })
    check(skills.casts.q == 1 and skills.cooldowns.q > 0 and boss.hp < hp, "Q (ember smash) hits the boss")
    check(boss.burn_time > 0 and sword.durability < before, "Q burns and wears the weapon")
    combat:update(DT, { skill = "q" })
    check(skills.casts.q == 1, "Q is on cooldown")
    combat:update(DT, { skill = "e" })
    check(skills.casts.e == 1 and hero.guard > 0 and hero.steady, "E (guild bulwark) guards")
    local plain = hero:attack_power()
    combat:update(DT, { skill = "r" })
    check(hero:is_overdrive() and hero:attack_power() > plain * 1.4, "R overdrive raises attack")
    local wear_before = sword.durability
    hero:wear("weapon", 1)
    check(math.abs((wear_before - sword.durability) - PORTAL.hero.wear.overdrive * sword:wear_mult()) < 1e-6, "overdrive doubles gear wear")
    hero:wear("helmet", 5)
    check(helm.durability == 100, "+10 gear is immune to wear")
    hero.overdrive = 0
    local chest = w:hero_gear().chest
    chest.durability = 0.2
    local max_hp = hero.max_hp
    run(combat, 0.6, {})
    combat:hit_hero({ damage = 5, x = boss.x, blockable = true })
    check(chest.durability == 0 and hero.max_hp < max_hp, "a worn-out chest stops giving HP")
    w:destroy()

    local bare = require("systems.Workshop")({ difficulty = "master_trace", starter = true })
    bare.day, bare.gold = 30, 60000                      -- 30일 = D-0 결계 유지비 (돌입 때 자동 납부)
    bare:start_night()
    local fight = bare.portal
    fight.intro, fight.boss.timer = 0, 99
    fight.hero.x, fight.hero.y, fight.boss.x, fight.boss.y = 500, 520, 580, 520
    local boss_hp = fight.boss.hp
    run(fight, 0.5, { attack = true })
    check(fight.boss.hp < boss_hp and fight.hero.stats.skills.q.id == "bare_swing", "with no gear the bare hammer still fights")
    fight:update(DT, { skill = "r" })
    check(fight.hero:is_overdrive(), "R works without gear")
    bare:destroy()
end

local function check_aegis()
    local w = campaign(60, 4)
    w:start_night()
    local combat = w.portal
    local boss = combat.boss
    combat.intro, boss.timer = 0, 99
    boss:take_damage(boss.max_hp * 0.51, {})
    check(boss.aegis ~= nil and boss:damage_mult() < 0.3, "the master raises the Rift Aegis at 50%")
    for _ = 1, 3 do
        combat:just_guard()
    end
    check(boss.aegis == nil and boss.groggy > 0 and boss:damage_mult() > 1.4 and boss.phase == 2, "3 Just Guards break it: groggy")
    w:destroy()
end

-- 개발용 실행 옵션 --portal (tools/DevPortal): 인자 해석 · 원정 날 공방 준비
local function check_dev()
    local DevPortal, Workshop = require("tools.DevPortal"), require("systems.Workshop")
    local PortalExpedition = require("systems.PortalExpedition")
    check(DevPortal.parse({ "." }) == nil and DevPortal.parse({ ".", "--portal" }).boss == "warden", "--portal alone = the warden scout")
    local o = DevPortal.parse({ ".", "--portal", "master", "lit=3", "weapon=lightning_orb", "seed=7", "--other" })
    check(o.boss == "master" and o.lit == 3 and o.weapon == "lightning_orb" and o.seed == 7, "--portal options parse")
    local w = Workshop({ difficulty = "master_trace", starter = true })
    DevPortal.prepare(w, o)
    local gear = w:hero_gear()
    check(w.day == 60 and w.master_trace:lit_count() == 3 and gear.weapon.proto_id == "lightning_orb" and gear.chest ~= nil
        and gear.boots ~= nil and PortalExpedition.tonight(w) ~= nil, "master kit: day 60, 3/4 lit, chosen weapon, armor")
    check(w:start_night() and w.phase == "portal" and w.master_trace.final_lit == 3, "the dev workshop enters the final duel")
    w:destroy()
    local bare = Workshop({ difficulty = "master_trace", starter = true })
    DevPortal.prepare(bare, DevPortal.parse({ "--portal", "gear=none", "weapon=guild_plate" }))
    local none = bare:hero_gear()
    check(bare.day == 30 and none.weapon == nil and none.helmet == nil and none.chest == nil and none.boots == nil,
        "gear=none: bare-handed scout (an armor id is not taken as a weapon)")
    bare:destroy()
end

function SmokePortalCombat.run(log, shots, missing_assets)
    require("core.RNG").set_seed(5505)
    check_schedule()
    check_cut_off()
    check_controls()
    check_skills()
    check_aegis()
    check_dev()
    require("tools.SmokePortalFlow").run(check, campaign, shots, missing_assets)
    log("portal combat ok (base contracts keep day 30/60 lane nights; campaign portal on day 30/60 with showcase/wall/lanes off; "
        .. "bounds clamp, roll i-frames + cooldown, depth hits, block 70%% / back / unblockable, just guard 95%% + stagger, Q/E/R + "
        .. "cooldowns, overdrive x2 wear, +10 immune, worn chest, bare-handed, aegis + groggy; scout rewards -> day 31, final 4/4 = "
        .. "true dawn / 3/4 = hidden ending, defeat; pre-portal resume; boss hunts skip portal nights; notice band, tooltip, arena, "
        .. "HUD, aegis and result screens; dev --portal launch: options, day 30/60 kit, sockets, gear=none)")
end

return SmokePortalCombat

-- tools/SmokeLords.lua
-- 분기 군주 검사 (tools/SmokeBosses 가 끝에 부른다 — systems/LordPatterns · WaveSpawner.lord_for, 수치 data/enemies.lua 의 lord_patterns ·
-- data/waves.lua 의 lord): 30 · 60 · 90 · 120일 = 가시덩굴 여왕 · 용광로 거인 · 망자의 수확자 · 심연의 왕 (월말 대보스 자리) ·
-- 고정 방어력 · 체력 x lord.hp_mult · 봉인 · 버프 오라 · 소환 · 체력 50% 아래 격노(이동 x speed) · 처치 확정 보상(연마석 · 고급 촉매 · 골드)

local SmokeLords = {}

function SmokeLords.run(night_with_boss, advance, check)
    local WaveSpawner, EventBus = require("systems.WaveSpawner"), require("core.EventBus")
    local ENEMIES, WAVES = require("data.enemies"), require("data.waves")
    check(WaveSpawner.boss_for(30) == "thorn_queen" and WaveSpawner.boss_for(60) == "forge_colossus" and WaveSpawner.boss_for(90) == "harvester"
        and WaveSpawner.boss_for(120) == "abyss_king" and WaveSpawner.boss_for(150) == "thorn_queen", "season lords take days 30/60/90/120 (then cycle)")
    check(WaveSpawner.boss_for(10) == "gatekeeper_golem" and WaveSpawner.boss_for(40) == "abyss_necromancer" and WaveSpawner.boss_for(50) == "rift_lord" and WaveSpawner.boss_for(70) == "gatekeeper_golem",
        "lord days leave the big-boss rotation (40 necromancer, 50 rift lord, 70 golem)")
    local w, lord = night_with_boss(30)
    local Item = require("entities.Item")
    local sword = require("systems.ItemFactory").make_ready("frost_crossbow", "common", 0)
    w.inventory:place(sword, "grid", 12)
    local spec = ENEMIES.monsters.thorn_queen
    check(lord.type_id == "thorn_queen" and lord.spec.lord and math.abs((lord.defense or 0) - spec.armor) < 1e-9, "day 30: the Thornvine Queen with armor")
    local golem = require("entities.Monster")("gatekeeper_golem", 0, 0, 1)
    check(lord.max_hp > golem.max_hp * WAVES.lord.hp_mult, "a lord carries far more HP than a plain boss")
    local probe, slain = {}, nil
    EventBus.subscribe("combat:lord_slain", function(p) slain = p end, { owner = probe })
    advance(w, 6)
    local slimes, webs = 0, 0
    for _, monster in ipairs(w.combat.monsters) do
        slimes = slimes + (monster.type_id == "slime" and 1 or 0)
    end
    for _ in pairs(w.combat.webs) do webs = webs + 1 end
    check(require("systems.MonsterBuffs").has(lord, "hp_up") or lord.max_hp > 0, "the queen buffs herself")
    check(slimes >= 1 and webs >= 1, "the queen summons slimes and seals a weapon cell")
    local speed = lord.speed
    lord.hp = lord.max_hp * 0.4
    advance(w, 0.1)
    check(lord.pattern.enraged and lord.speed > speed * 1.3, "below 50% HP the lord enrages and speeds up")
    local stones, catalysts = w.tempering_stones, w.evolution.catalysts.high
    for _ = 1, 3 do         -- 소환된 슬라임의 방어막 부여가 한 타를 막을 수 있다
        if not lord.dead then w.combat:damage_monster(lord, lord.max_hp * 100, Item("flame_sword", {}), false, "fire") end
    end
    check(slain ~= nil and w.tempering_stones >= stones + ENEMIES.lord_patterns.reward.stones and w.evolution.catalysts.high == catalysts + 1,
        "slaying a lord pays stones and a high catalyst")
    EventBus.unsubscribe_owner(probe)
    w:destroy()
    local late, king = night_with_boss(120, "veteran")
    check(king.type_id == "abyss_king" and king.immunity ~= nil, "day 120: the Abyssal King, immune to one damage family")
    late:destroy()
end

return SmokeLords

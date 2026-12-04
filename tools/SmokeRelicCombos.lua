-- 실제 진열장·명중·처치 경로로 자동 연계를 검증한다. 도감은 별도 검사.
local Combos = require("systems.RelicCombos")
local RULES = require("data.relic_combos")
local Workshop = require("systems.Workshop")
local Item = require("entities.Item")
local Monster = require("entities.Monster")
local EventBus = require("core.EventBus")
local RNG = require("core.RNG")
local SmokeRelicCombos = {}

local function near(a, b)
    assert(math.abs(a - b) < 1e-5, ("combo expected %.4f, got %.4f"):format(b, a))
end

local function put(w, id, index, star)
    local item = Item(id, { grade = star and "legendary" or "common", star = star })
    item.owned = true
    w.inventory:place(item, "grid", index)
    return item
end

local function setup(a, b, star)
    local w, events = Workshop({ difficulty = "broker" }), {}
    local left, right = put(w, a, 7, star), put(w, b, 8, star)
    EventBus.subscribe("combat:relic_combo", function(p)
        if p.workshop == w then
            assert(p.a < p.b and p.x and p.y and #p.targets > 0)
            events[#events + 1] = p
        end
    end, { owner = w })
    return w, w.combat, left, right, events
end

local function add(c, x)
    local m = Monster("goblin", x or 680, 430, 20, 0, 1, 1)
    c.monsters[#c.monsters + 1] = m
    return m
end

local function matching()
    for _, id in ipairs(RULES.order) do
        local ids = RULES[id].examples
        local w, c, a, b = setup(ids[1], ids[2], id == "twin" and 5 or nil)
        local pairs = Combos.pairs(w)
        assert(#pairs == 1 and pairs[1].id == id and pairs[1].a == 7 and pairs[1].b == 8)
        c:spin_web(7, 1, 2)
        assert(#Combos.pairs(w) == 0)
        c:hit_web(7)
        a.durability = 0
        assert(#Combos.pairs(w) == 0)
        a.durability = 100
        w.inventory:remove(b)
        w.inventory:place(b, "grid", 13)
        assert(#Combos.pairs(w) == 0, "diagonal")
        w.inventory:remove(b)
        w.inventory:place(b, "grid", 12)
        assert(Combos.pairs(w)[1].id == id, "vertical")
        if id == "twin" then
            a.star = 4
            assert(#Combos.pairs(w) == 0)
        end
        w:destroy()
    end
    local w = setup("flame_sword", "frost_crossbow")
    assert(#Combos.pairs(w) == 0, "frost is not lightning damage")
    local amp = put(w, "mana_crystal", 12)
    assert(#Combos.pairs(w) == 0 and w:grid_stats().stats[w.inventory:get("grid", 7)].attack_mult > 1)
    assert(w.effects:is_active(amp), "ordinary adjacent synergy remains active")
    w:destroy()
end

-- 1성도 조합은 성립한다. 실제 상태는 외부 무기가 부여할 수 있다.
local function outside_shock()
    local w, c, fire, orb, events = setup("flame_sword", "lightning_orb")
    local rod = put(w, "storm_rod", 13, 2)
    assert(w:start_night())
    local m = add(c)
    c:_hit(orb, m, 1)
    c:_hit(fire, m, 1)
    assert(not m:is_shocked() and #events == 0)
    c:_hit(rod, m, 1)
    c:_hit(fire, m, 1)
    assert(#events == 1 and events[1].id == "plasma" and events[1].b == 8)
    w:destroy()
end

local function plasma(id)
    local w, c, fire, lightning, events = setup("flame_sword", id, 2)
    put(w, "storm_rod", 12)
    assert(w:start_night())
    local m = add(c)
    c:damage_monster(m, 10, fire, false, nil, true)
    assert(#events == 0)
    c:_hit(lightning, m, 1)
    assert(m:is_shocked())
    local a, b, third, far = add(c, 690), add(c, 700), add(c, 710), add(c, 1100)
    local before = m.hp
    require("systems.MonsterBuffs").apply(m, "shield_1hit")
    c:damage_monster(m, 10, fire, false, nil, true)
    m.immunity = "elemental"
    c:damage_monster(m, 10, fire, false, nil, true)
    assert(m.hp == before and #events == 0)
    m.immunity = nil
    c:damage_monster(m, 10, fire, false, nil, true)
    near(before - m.hp, 10 * (1 + require("data.combat").damage.shock_bonus) * (1 + RULES.plasma.bonus))
    near(a.max_hp - a.hp, 10 * RULES.plasma.bonus)
    near(b.max_hp - b.hp, 10 * RULES.plasma.bonus)
    assert(third.hp == third.max_hp and far.hp == far.max_hp)
    assert(#events == 1 and events[1].id == "plasma" and events[1].b == 8 and #events[1].targets == 3)
    c:spin_web(7, 1, 2)
    c:damage_monster(m, 10, fire, false, nil, true)
    assert(#events == 1, "locked sender")
    w:destroy()
end

local function shatter(id)
    local w, c, physical, frost, events = setup("coin_golem", id, 2)
    assert(w:start_night())
    local m = add(c)
    c:_hit(frost, m, 1)
    assert(m:is_slowed())
    local before = m.hp
    c:damage_monster(m, 10, physical, false, nil, true)
    near(before - m.hp, 10 * (1 + RULES.shatter.bonus))
    c:damage_monster(m, 10, physical, false, nil, false)
    assert(#events == 1 and events[1].id == "shatter")
    w:destroy()
end

local function kills()
    local w, c, weapon, _, events = setup("cursed_dagger", "golden_chalice")
    put(w, "ember_brazier", 12)
    assert(w:start_night())
    local m, a, b, d, e = add(c), add(c), add(c), add(c), add(c)
    local before, paid = w.gold
    EventBus.subscribe("combat:monster_killed", function(p) paid = p.gold end, { owner = w, priority = -150 })
    c:damage_monster(m, m.hp + 1, weapon)
    assert(#events == 2 and events[1].id == "hellfire" and events[2].id == "harvest")
    assert(events[2].bonus >= 1 and w.gold == before + math.floor(paid + 0.5))
    assert(a:is_burning() and b:is_burning() and d:is_burning() and not e:is_burning())
    near(a.burn_dps, w:grid_stats().stats[weapon].attack * RULES.hellfire.dps)
    near(a.burn_time, RULES.hellfire.duration)
    a.hp = 0.001
    c:_update_monsters(1 / 60)
    assert(a.dead and #events == 2 and not e:is_burning(), "transferred burn cannot chain")
    w:destroy()
end

local function twin()
    local w, c, a, b, events = setup("flame_sword", "flame_sword", 5)
    assert(w:start_night())
    add(c)
    local extra = 0
    EventBus.subscribe("combat:fired", function(p)
        if p.extra then assert(p.item == b) extra = extra + 1 end
    end, { owner = w })
    local pattern = {}
    for i = 1, 48 do
        c._cooldowns[a], c._cooldowns[b], c.projectiles = 0, 100, {}
        c:_update_weapons(1 / 60)
        local count = #c.projectiles
        assert(count == 1 or count == 2)
        pattern[i] = count
        if count == 2 then
            local shot = c.projectiles[2]
            assert(shot.item == b and events[#events].source == 8)
            near(shot.damage, w:grid_stats().stats[b].attack * RULES.twin.power)
        end
    end
    assert(#events > 0 and #events < 48 and #events == extra and b.durability == b.max_durability)
    w:destroy()
    return table.concat(pattern)
end

function SmokeRelicCombos.run(log)
    local state = RNG.get_state()
    matching()
    outside_shock()
    plasma("lightning_orb")
    plasma("storm_rod")
    shatter("frost_crossbow")
    shatter("necro_codex")
    kills()
    RNG.set_seed(124)
    local pattern = twin()
    RNG.set_seed(124)
    assert(twin() == pattern, "seeded twin attacks")
    RNG.set_state(state)
    log("relic combos ok (5 pairs, adjacency, existing amps, locks and wear, shields, area caps, kill credit, seeded twins)")
end

return SmokeRelicCombos

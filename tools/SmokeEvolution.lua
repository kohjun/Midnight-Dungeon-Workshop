-- tools/SmokeEvolution.lua
-- 결함 규칙 · 무기 1 ~ 5성 흡수 진화 검사 (SmokeTest 가 SmokeHeroEquip 다음에 실행 — 규칙 systems/WeaponEvolution · WeaponSkills · Wear,
-- 수치 data/weapon_evolution.lua · data/items.lua 의 flaws):
--   ① 균열: 진열장 상하좌우 이웃의 마모가 neighbor_wear 배로 빨라진다(먼 칸은 그대로) · 툴팁에 이웃 마모 배율 / 위조: 흡수 불가(거절 · 게이지 0)
--   ② 재료 충전량: 같은 원형 1성 100 · 2성 300 · 3성 900 / 균열 45 / 같은 계열 25 / 균열 같은 계열 12 / 다른 계열 = 흡수 아님 · 촉매 300 · 900
--   ③ 1성 = 원형 효과 잠김 → 2성(2개 흡수) = 해금 → 3성 = 분기 2택1 창(반드시 고른다) → 4성 = 액티브 스킬(밤에 실제 시전) →
--      5성 = 두 분기 + 스킬 강화. 기준 무기의 +강화 · 각성은 그대로. 방어구는 흡수 진화하지 않는다(평소처럼 맞바꿈) ·
--      유물은 강화할 수 없고 같은 유물을 흡수하면 내구도를 되살린다(100% 까지 · 가득이면 거절) · 등급 상한 일반 1 · 희귀 2 · 유니크 3 · 전설 5성
--   ④ 저장 왕복(성급 · 게이지 · 분기) · 예전(버전 10) 무기는 star 가 없어도 1성 · 게이지 0
--   (--shots: smoke_evolution_branch.png · smoke_evolution_tooltip.png)

local SmokeEvolution = {}

local function check(condition, message)
    if not condition then
        error("SmokeEvolution: " .. message, 2)
    end
end

local function weapon(w, id, area, index, spec)
    local item = require("entities.Item")(id, spec or { grade = "legendary" })      -- 전설 = 5성까지 (등급 상한은 check_caps)
    item.owned, item.cleaned, item.contamination = true, true, 0
    item.revealed.grade, item.revealed.flaw, item.revealed.complete = true, true, true
    if area ~= nil then
        w.inventory:place(item, area, index)
    end
    return item
end

local function has_effect(item, kind)
    for _, effect in ipairs(item:effects()) do
        if effect.type == kind then
            return true
        end
    end
    return false
end

local function check_defects(Workshop)
    local Wear, WeaponEvolution = require("systems.Wear"), require("systems.WeaponEvolution")
    local FLAWS = require("data.items").flaws
    local w = Workshop({ difficulty = "broker" })
    w.upgrades:buy("foundation")
    for _ = 1, 3 do w.upgrades:buy("conduit") end
    local center = weapon(w, "flame_sword", "grid", 13, { grade = "common", flaw = "crack" })
    local near, far = weapon(w, "flame_sword", "grid", 12), weapon(w, "flame_sword", "grid", 1)
    check(Wear.neighbor_mult(w.inventory, 12) == FLAWS.crack.neighbor_wear and Wear.neighbor_mult(w.inventory, 1) == 1,
        "a crack speeds up its four neighbors only")
    check(w:start_night(), "night starts")
    for _ = 1, 600 do
        w.combat._wear:update(1 / 60, false)
    end
    local near_loss, far_loss = 100 - near.durability, 100 - far.durability
    check(near_loss > far_loss * (FLAWS.crack.neighbor_wear - 0.05) and center.durability < near.durability,
        string.format("neighbors of a crack wear faster (%.2f vs %.2f)", near_loss, far_loss))
    local text = table.concat((function()
        local out = {}
        for _, line in ipairs(require("ui.EvolutionText").stat_lines(near, w)) do out[#out + 1] = line.text end
        return out
    end)(), " / ")
    check(text:find(string.format("%.2f", FLAWS.crack.neighbor_wear), 1, true) ~= nil, "the tooltip names the neighbor wear")
    w:destroy()
    local day = Workshop({ difficulty = "broker" })
    local base = weapon(day, "flame_sword", "grid", 7)
    local fake = weapon(day, "flame_sword", "storage", 1, { grade = "common", flaw = "forged" })
    check(WeaponEvolution.material_points(fake, base) == 0 and not day:move_item("storage", 1, "grid", 7)
        and day.inventory:get("storage", 1) == fake and (base.evo_gauge or 0) == 0, "a forged weapon cannot be absorbed")
    check(fake:attack() < base:attack() * 0.5, "a forged weapon fires far weaker")
    day:destroy()
end

local function check_points(Workshop)
    local WeaponEvolution, EVOLUTION = require("systems.WeaponEvolution"), require("data.weapon_evolution")
    local w = Workshop({ difficulty = "broker" })
    local base = weapon(w, "flame_sword", "grid", 7)
    local function points(id, spec)
        return WeaponEvolution.material_points(weapon(w, id, nil, nil, spec), base)
    end
    check(points("flame_sword") == 100 and points("flame_sword", { grade = "legendary", star = 2 }) == 300
        and points("flame_sword", { grade = "legendary", star = 3 }) == 900, "same weapon: 1-Star 100 · 2-Star 300 · 3-Star 900")
    check(points("flame_sword", { grade = "common", flaw = "crack" }) == 45, "a cracked copy fills 45%")
    check(points("inferno_musket") == 25 and points("inferno_musket", { grade = "common", flaw = "crack" }) == 12,
        "same archetype: 25 (cracked 12)")
    check(points("lightning_orb") == nil, "another archetype is not a material")
    check(EVOLUTION.catalysts.mid == 300 and EVOLUTION.catalysts.high == 900, "catalysts fill 300 / 900")
    w:destroy()
end

local function check_ladder(Workshop, shots)
    local EVOLUTION = require("data.weapon_evolution")
    local EventBus = require("core.EventBus")
    local w = Workshop({ difficulty = "broker" })
    local base = weapon(w, "flame_sword", "grid", 7)
    base.level, base.awakenings = 3, { "keen_edge" }
    check(not has_effect(base, "burn") and has_effect(weapon(w, "cursed_dagger"), "blood_price"), "1-Star: traits locked (costs stay)")
    for _ = 1, 2 do
        weapon(w, "flame_sword", "storage", 1)
        check(w:move_item("storage", 1, "grid", 7) and w.inventory:get("storage", 1) == nil, "dragging a copy onto it absorbs it")
    end
    check(base:star_level() == 2 and (base.evo_gauge or 0) == 0 and has_effect(base, "burn"), "2-Star after two copies: traits unlock")
    check(base.level == 3 and base.awakenings[1] == "keen_edge", "the base weapon keeps its +level and awakenings")
    local offered = false
    local probe = {}
    EventBus.subscribe("evolution:branch_offered", function() offered = true end, { owner = probe })
    w.evolution:add_catalyst("high", 1)
    check(w.evolution:use_catalyst(base) and base:star_level() == 3 and base.evo_offer and offered, "3-Star opens the branch choice")
    local Modal = require("ui.EvolutionBranchModal")
    check(Modal.wants(w), "the branch window wants to open")
    local modal = Modal.open(w)
    modal:update(0.6, 0, 0)
    modal:keypressed("escape")
    check(not modal.closed and not modal:can_cancel(), "the branch window cannot be skipped")
    require("tools.SmokeTraceBattle").kit.render("smoke_evolution_branch.png", shots, function() modal:draw() end)
    modal:keypressed("2")
    check(modal.closed and base.evo_branch == "spread" and has_effect(base, "evo_burn_spread"), "picking spread adds its effect")
    w.evolution:gain(base, EVOLUTION.need[3])
    local WeaponSkills = require("systems.WeaponSkills")
    check(base:star_level() == 4 and WeaponSkills.spec(base) ~= nil, "4-Star: an active skill")
    local cast = 0
    EventBus.subscribe("combat:weapon_skill", function(p) cast = cast + (p.item == base and 1 or 0) end, { owner = probe })
    check(w:start_night(), "night starts")
    w.combat.monsters = { require("entities.Monster")("ogre", 900, 450, 1, 0, 1, require("data.layout").night.field_scale) }
    for _ = 1, 60 * 12 do
        w.combat.skills:update(1 / 60)
    end
    check(cast >= 1, "the 4-Star skill fires on its own at night")
    local _, power4 = WeaponSkills.spec(base)
    w.evolution:gain(base, EVOLUTION.need[4])
    local _, power5 = WeaponSkills.spec(base)
    check(base:star_level() == 5 and has_effect(base, "evo_hit_bonus") and has_effect(base, "evo_burn_spread")
        and power5 > power4, "5-Star: both branches and a stronger skill")
    local lines = require("ui.EvolutionText").effect_lines(base)
    require("tools.SmokeTraceBattle").kit.no_holes(lines, "5-Star tooltip")
    require("tools.SmokeTraceBattle").kit.render("smoke_evolution_tooltip.png", shots, function()
        require("ui.Tooltip").draw(base, w:grid_stats().stats[base], 300, 120, w)
    end)
    EventBus.unsubscribe_owner(probe)
    w:destroy()
    -- 방어구는 진화하지 않는다(맞바꿈) · 유물은 강화할 수 없고 같은 유물을 흡수하면 내구도를 되살린다
    local day = Workshop({ difficulty = "broker" })
    local helm, relic = weapon(day, "kettle_helm", "hero", 2), weapon(day, "mana_crystal", "grid", 8)
    weapon(day, "kettle_helm", "storage", 1)
    local copy = weapon(day, "mana_crystal", "storage", 2)
    check(day:move_item("storage", 1, "hero", 2) and day.inventory:get("storage", 1) == helm, "armor swaps, never absorbs")
    check(not relic:can_forge() and relic:forge_block() == "disabled.relic_no_forge" and day.forge:odds(relic) == nil,
        "relics cannot be forged")
    relic.durability, copy.durability = 30, 50
    check(day:move_item("storage", 2, "grid", 8) and day.inventory:get("storage", 2) == nil and relic.durability == 80
        and relic.star == nil, "dropping the same relic on it mends 50%p (it is used up)")
    local again = weapon(day, "mana_crystal", "storage", 2)
    check(day:move_item("storage", 2, "grid", 8) and relic.durability == 100 and day.inventory:get("storage", 2) == nil,
        "mending stops at 100%")
    weapon(day, "mana_crystal", "storage", 2)
    check(not day:move_item("storage", 2, "grid", 8) and day.inventory:get("storage", 2) ~= nil and again ~= relic,
        "a full relic refuses another copy")
    day:destroy()
end

-- 등급 상한: 일반 1성 · 희귀 2성 · 유니크 3성(분기 제안은 남는다) · 전설 5성
local function check_caps(Workshop)
    local EVOLUTION, WeaponEvolution = require("data.weapon_evolution"), require("systems.WeaponEvolution")
    local w = Workshop({ difficulty = "broker" })
    local common = weapon(w, "flame_sword", "grid", 7, { grade = "common" })
    local rare = weapon(w, "flame_sword", "grid", 8, { grade = "rare" })
    local unique = weapon(w, "flame_sword", "grid", 12, { grade = "unique" })
    check(common:max_star() == 1 and rare:max_star() == 2 and unique:max_star() == 3 and weapon(w, "flame_sword"):max_star() == 5,
        "grade caps 1 / 2 / 3 / 5 stars")
    check(not w.evolution:can_target(common) and WeaponEvolution.need(common) == nil, "a common weapon cannot evolve")
    weapon(w, "flame_sword", "storage", 1)
    check(not w:move_item("storage", 1, "grid", 7) and common:star_level() == 1, "absorbing into a common weapon is refused")
    w.evolution:gain(rare, 5000)
    check(rare:star_level() == 2 and rare.evo_gauge == 0 and WeaponEvolution.need(rare) == nil, "a rare weapon stops at 2-Star")
    w.evolution:gain(unique, 5000)
    check(unique:star_level() == 3 and unique.evo_offer == true and not w.evolution:can_target(unique),
        "a unique weapon stops at 3-Star and still picks its branch")
    check(require("entities.Item")("flame_sword", { grade = "common", star = 3 }):star_level() == 1, "a new common weapon is clamped to 1-Star")
    check(EVOLUTION.max_star == 5, "legendary keeps the full 5 stars")
    w:destroy()
end

local function check_save(Workshop)
    local RunSave = require("systems.RunSave")
    local w = Workshop({ difficulty = "broker" })
    local base = weapon(w, "flame_sword", "grid", 7)
    base.star, base.evo_gauge, base.evo_branch = 3, 240, "focus"
    w.evolution:add_catalyst("mid", 2)
    local data = RunSave.deserialize(RunSave.serialize(RunSave.snapshot(w)))
    w:destroy()
    local back = RunSave.resume(data, Workshop)
    local copy = back.inventory:get("grid", 7)
    check(copy:star_level() == 3 and copy.evo_gauge == 240 and copy.evo_branch == "focus" and back.evolution.catalysts.mid == 2,
        "save round trip keeps star, gauge, branch and catalysts")
    back:destroy()
    local old = setmetatable({ proto_id = "flame_sword", category = "weapon", proto = require("entities.Item").prototype("flame_sword") },
        require("entities.Item"))
    check(old:star_level() == 1 and (old.evo_gauge or 0) == 0, "an old weapon without a star loads as 1-Star, gauge 0")
end

function SmokeEvolution.run(log, shots)
    local Workshop = require("systems.Workshop")
    check_defects(Workshop)
    check_points(Workshop)
    check_ladder(Workshop, shots)
    check_caps(Workshop)
    check_save(Workshop)
    log("evolution ok (crack speeds its 4 neighbors + tooltip, forged no absorb + weak fire; points 100/300/900 · crack 45 · kin 25/12 · "
        .. "catalysts 300/900; 1-Star locked → 2-Star unlock → 3-Star must-pick branch → 4-Star skill fires → 5-Star both + stronger; "
        .. "+level/awakening kept; armor swaps, relics no forge + mend by same relic; grade caps 1/2/3/5; save round trip, old weapons = 1-Star)")
    require("tools.SmokeAbsorb").run(log, shots)        -- 우클릭 흡수 · 여러 재료 고르기 · 빨려 듦 · 경매/용사 호버 · 도구 자동 꺼짐
end

return SmokeEvolution

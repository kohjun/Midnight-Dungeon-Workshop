-- tools/SmokeAwaken.lua
-- 강화 돌파 각성 3택1 (systems/ForgeAwaken · data/awakening.lua · ui/ForgeAwakenModal · ui/AwakenText):
--   +4 → +5 성공 = 그 분류의 서로 다른 특성 3장 제안 · 3택1 창(모든 계약 공통, 반드시 고른다 — ESC 로 안 닫힘) · 1 키 = 첫 카드 선택 ·
--   하락했다 다시 +5 = 제안 없음(중복 방지) · +8 · +10 도 제안 · 후보가 아닌 id 는 거절 · 분류별 풀 8~10종 · 등급 가중치(+5 신화 없음),
--   툴팁 황금 영역(빈 자리표시자 없음) · 저장 왕복(특성 · 돌파 기록 · 고르지 않은 제안),
--   실전: 무기 진열장 공격 +12%(벼린 칼날) · 유물 수익 +50%(상인의 광채) · 방어구 HP +15%(생명의 핵) · 장착 무기 주인공 공격 +12% ·
--   포탈 공격력에도 · 쌍둥이 탄 = 추가 투사체 발사(extra) · 각성 효과는 진열장에서 빠지면 해제
-- --shots: smoke_awaken_modal.png · smoke_awaken_tooltip.png

local SmokeAwaken = {}

local function check(cond, label)
    if not cond then
        error("SmokeAwaken: " .. label, 2)
    end
end

local function ready(id, level, grade)
    return require("systems.ItemFactory").make_ready(id, grade or "rare", level or 0)
end

local function forge_to(w, item, outcome)
    w.forge:start(outcome)
    w.forge:update(1)
    return item.level
end

local function check_offers(K, shots)
    local Workshop, AWAKENING = require("systems.Workshop"), require("data.awakening")
    local ForgeAwakenModal, AwakenText, Tooltip = require("ui.ForgeAwakenModal"), require("ui.AwakenText"), require("ui.Tooltip")
    local counts = {}
    for _, trait in pairs(AWAKENING.traits) do
        counts[trait.category] = (counts[trait.category] or 0) + 1
    end
    check(counts.weapon >= 8 and counts.weapon <= 10 and counts.armor >= 8 and counts.armor <= 10 and counts.relic >= 8
        and #AWAKENING.order == counts.weapon + counts.armor + counts.relic, "pools: 8~10 traits per category, all ordered")
    local w = Workshop({ difficulty = "broker" })
    w.gold, w.tempering_stones = 1e6, 200
    local sword = ready("flame_sword", 4)
    w.inventory:place(sword, "furnace", 1)
    check(forge_to(w, sword, "success") == 5 and sword.awaken_offer ~= nil and sword.awaken_offer.level == 5, "+5 breakthrough offers")
    local choices, seen = sword.awaken_offer.choices, {}
    for _, id in ipairs(choices) do
        local trait = AWAKENING.traits[id]
        check(trait.category == "weapon" and not seen[id] and trait.tier < 3, "3 distinct weapon traits, no mythic at +5")
        seen[id] = true
    end
    check(#choices == 3 and ForgeAwakenModal.wants(w), "three choices and the modal wants to open")
    local modal = ForgeAwakenModal.open(w)
    modal:update(1.0, 0, 0)
    modal:keypressed("escape")
    check(not modal.closed and not modal:can_cancel(), "the awakening must be chosen (ESC does nothing)")
    local data = K.render("smoke_awaken_modal.png", shots, function() modal:draw() end)
    local r = ForgeAwakenModal.card_rect(1)
    check(K.any_pixel(data, r.x + 2, r.y + r.h / 2, 4, function(red, g) return red + g > 0.9 end), "card border is drawn")
    check(not w.awaken:choose(sword, "vital_core"), "a trait that was not offered is refused")
    modal:keypressed("1")
    check(modal.closed and sword.awakenings[1] == choices[1] and sword.awaken_offer == nil, "key 1 takes the first card")
    check(forge_to(w, sword, "down") == 4 and forge_to(w, sword, "success") == 5 and sword.awaken_offer == nil,
        "re-reaching +5 after a drop offers nothing (no duplicates)")
    sword.level = 7
    check(forge_to(w, sword, "success") == 8 and #sword.awaken_offer.choices == 3, "+8 breakthrough offers again")
    for _, id in ipairs(sword.awaken_offer.choices) do
        check(id ~= sword.awakenings[1], "owned traits are never offered twice")
    end
    local pending = sword.awaken_offer.choices[2]
    local lines = AwakenText.tooltip_lines(sword)
    K.no_holes(lines, "awakening tooltip")
    check(lines[1].section == "awaken" and #lines == 3, "tooltip: golden awaken block (title · trait · pending)")
    K.render("smoke_awaken_tooltip.png", shots, function() Tooltip.draw(sword, nil, 200, 160, w) end)
    local RunSave = require("systems.RunSave")
    local back = RunSave.resume(RunSave.deserialize(RunSave.serialize(RunSave.snapshot(w))), Workshop)
    local copy = back.inventory:get("furnace", 1)
    check(copy.awakenings[1] == sword.awakenings[1] and copy.awaken_marks[5] and copy.awaken_marks[8]
        and copy.awaken_offer.choices[2] == pending and back.awaken:pending() == copy, "save round trip keeps traits, marks and the open offer")
    back:destroy()
    check(w.awaken:choose(sword, pending) and #sword.awakenings == 2, "choose the second +8 card")
    for _, id in ipairs(AWAKENING.order) do
        K.no_holes({ AwakenText.desc(id), AwakenText.name(id) }, "trait " .. id)
    end
    w:destroy()
end

local function check_effects()
    local Workshop, EventBus = require("systems.Workshop"), require("core.EventBus")
    local HeroStats, PortalHero, AWAKENING = require("systems.HeroStats"), require("systems.PortalHero"), require("data.awakening")
    local w = Workshop({ difficulty = "broker" })
    local sword, crystal = ready("flame_sword", 0), ready("guardian_crest", 0)
    w.inventory:place(sword, "grid", 7)
    w.inventory:place(crystal, "grid", 19)
    local attack, income = w:grid_stats().stats[sword].attack, w:grid_stats().stats[crystal].income
    local function awaken(item, id)
        item.awakenings = { id }
        EventBus.emit("forge:awakened", { item = item, trait = id, level = 5 })
    end
    awaken(sword, "keen_edge")
    awaken(crystal, "merchant_glow")
    check(math.abs(w:grid_stats().stats[sword].attack - attack * 1.12) < 1e-6, "keen edge: showcase attack +12%")
    check(w:grid_stats().stats[crystal].income > income, "merchant's glow: more daily income")
    local bare = HeroStats.compute(w)
    local helm = ready("kettle_helm", 0)
    w.inventory:place(helm, "hero", 2)
    local plain_hp = HeroStats.compute(w).max_hp
    awaken(helm, "vital_core")
    check(math.abs(HeroStats.compute(w).max_hp - plain_hp * 1.15) < 1e-6, "vital core: hero max HP +15%")
    local blade = ready("flame_sword", 0)
    w.inventory:place(blade, "hero", 1)
    local hero_attack, portal_attack = HeroStats.compute(w).attack, PortalHero.compute_stats(w).attack
    awaken(blade, "keen_edge")
    check(math.abs(HeroStats.compute(w).attack - hero_attack * 1.12) < 1e-6 and bare.attack < hero_attack
        and math.abs(PortalHero.compute_stats(w).attack - portal_attack * 1.12) < 1e-6, "equipped weapon: hero and portal attack +12%")
    local twin = AWAKENING.traits.twin_shot.effects[1]
    local chance = twin.chance
    twin.chance = 1
    awaken(sword, "twin_shot")
    local extra = 0
    EventBus.subscribe("combat:fired", function(p) extra = extra + (p.extra and 1 or 0) end, { owner = check })
    check(w:start_night(), "start the test night")
    local first = w.combat:summon("goblin", 720, 450)                 -- 둘 다 사거리 한계선(레인 가운데 x 870) 안 (패치 D-2)
    w.combat:summon("goblin", 800, 470)
    EventBus.emit("combat:fired", { item = sword, x = 300, y = 300, tx = first.x, ty = first.y, color = { 1, 1, 1 },
        combat = w.combat, target = first })
    twin.chance = chance
    check(extra == 1, "twin shot: a second projectile at another foe")
    w.inventory:remove(sword)
    extra = 0
    EventBus.emit("combat:fired", { item = sword, x = 300, y = 300, tx = first.x, ty = first.y, color = { 1, 1, 1 },
        combat = w.combat, target = first })
    check(extra == 0, "off the showcase the awakening effect is unsubscribed")
    EventBus.unsubscribe_owner(check)
    w:destroy()
end

function SmokeAwaken.run(log, shots)
    local K = require("tools.SmokeTraceBattle").kit
    check_offers(K, shots)
    check_effects()
    log("awaken ok (+5/+8 offers 3 distinct traits · must choose · no duplicate on re-reach · tooltip block · save round trip · "
        .. "showcase attack/income · hero HP/attack · portal attack · twin shot · unsubscribed off the showcase)")
end

return SmokeAwaken

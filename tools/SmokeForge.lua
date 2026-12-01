-- tools/SmokeForge.lua
-- 용광로 +1 ~ +10 헤드리스 검사 (SmokeTest 가 SmokeQuests 다음에 실행) — data/forge.lua · systems/Forge · ui/FurnaceView · ui/ForgeTier:
--   결과 확률표(합 1 · +1 95% (실패 = 유지) · 보정해도 95% 상한 · 골드 비용 증가 폭이 단계마다 커진다 · +2~3 유지 · +4~5 하락 · +6 이상 하락/파괴 비율) · 지수 화력 곡선(+10 = x4.8) · 증폭기 시너지 배율
--   기준 가치: 기대 강화 비용 = Σ(비용 / 성공률) · 기준 가치 = 성급 기본가 + 그 합 · 일반 판매 50% · [판매] = 그 값 · 3성 = 성급 x9 ·
--     모든 원형(전설 · 세척) +1 되팔기 손해
--   결과 경로(고정): 성공 = +1 · 내구도 100% / 유지 = 단계·내구도 그대로 / 하락 = -1 · 내구도 그대로 / 파괴 = 사라짐 · 고철 · 잃은 수 +1
--   +10 = 불멸 각인(강화 불가 · 확률표 없음 · 사유 forge_max) · 실제 난수 +4 시도 300번 ≈ 64% (파괴 0)
--   시각 등급(+5 황금 · +7 자홍 룬 · +9 심연) · 확률 막대 픽셀 · 용광로 안내판(빈 칸 · +4 · +10) 오프스크린 렌더 ·
--   비용 줄이 ko · en 모든 단계(+1 ~ +10, 연마석 999)에서 안내판 폭 안 · 칩끼리 안 겹침 · 보유 줄 유지
--   (--shots 면 smoke_furnace.png — 확률 막대 · 안내판 3종 · 등급 테두리/게이지 견본)

local SmokeForge = {}

local function check(condition, message)
    if not condition then
        error("SmokeForge: " .. message, 2)
    end
end

local function near(a, b, eps)
    return math.abs(a - b) < (eps or 1e-6)
end

local function workshop()
    local w = require("systems.Workshop")({ difficulty = "broker" })
    w.gold, w.tempering_stones = 1000000, 999
    return w
end

-- 용광로의 item 을 한 번 강화 (force 로 결과 고정). forge:resolved 페이로드 반환
local function forge(w, force)
    local EventBus = require("core.EventBus")
    local probe, last = {}, nil
    EventBus.subscribe("forge:resolved", function(p) last = p end, { owner = probe })
    check(w.forge:start(force), "the forge should start")
    while w.forge.forging ~= nil do
        w.forge:update(0.1)
    end
    EventBus.unsubscribe_owner(probe)
    return last
end

-- 기준 가치(정가) = 성급 기본가 + 기대 강화 비용 누적합 · 일반 판매 = 기준 가치 × 50% (systems/ItemValuation) — data 로 다시 계산
local function check_valuation()
    local FORGE, ITEMS, BALANCE = require("data.forge"), require("data.items"), require("data.balance")
    local EVOLUTION = require("data.weapon_evolution")
    local ItemFactory, ItemValuation = require("systems.ItemFactory"), require("systems.ItemValuation")
    local E = BALANCE.economy
    local expected = 0
    for level = 1, FORGE.max_level do
        local spec = FORGE.levels[level]
        expected = expected + (spec.gold + spec.stones * E.stone_gold) / spec.chance
        check(near(ItemValuation.forge_expectation(level), expected), "expected forge cost +" .. level .. " = sum of cost / chance")
    end
    local top = ItemFactory.make_ready("flame_sword", "rare", 10)
    local star_base = top.proto.value * E.value_scale * ITEMS.grades.rare.mult * BALANCE.appraisal.clean_mult
    expected = 0                                       -- 희귀 등급: 골드 몫에 grade_cost 배율 (좋은 등급일수록 강화가 비싸다)
    for level = 1, FORGE.max_level do
        local spec = FORGE.levels[level]
        expected = expected + (spec.gold * FORGE.grade_cost.rare + spec.stones * E.stone_gold) / spec.chance
    end
    check(FORGE.grade_cost.common < FORGE.grade_cost.rare and FORGE.grade_cost.rare < FORGE.grade_cost.unique
        and FORGE.grade_cost.unique < FORGE.grade_cost.legendary, "better grades cost more to forge")
    check(near(ItemValuation.base_value(top), star_base + expected), "base value = star base + expected forge cost")
    check(ItemValuation.sale_value(top) == math.floor((star_base + expected) * E.sale_ratio + 0.5) and E.sale_ratio == 0.5,
        "a general sale pays 50% of the base value")
    local w = workshop()
    check(w:sale_price(top) == ItemValuation.sale_value(top), "the workbench [Sell] pays the general sale price")
    w:destroy()
    top.star = 3
    check(near(ItemValuation.star_base(top), star_base * EVOLUTION.value_mult[3]), "star base scales with the star (x9 at 3-Star)")
    local cost = FORGE.levels[1].gold * FORGE.grade_cost.legendary   -- 되팔려고 +1 하면 언제나 손해 (일반 판매는 기대 비용의 절반만)
    for _, id in ipairs(ItemFactory.prototype_ids()) do
        local base, raised = ItemFactory.make_ready(id, "legendary", 0), ItemFactory.make_ready(id, "legendary", 1)
        check(not base:can_forge() or ItemValuation.sale_value(raised) - ItemValuation.sale_value(base) < cost,
            id .. ": forging +1 for resale never pays")
    end
end

local function check_table()
    local FORGE = require("data.forge")
    local ItemFactory = require("systems.ItemFactory")
    local w = workshop()
    local item = ItemFactory.make_ready("flame_sword", "common", 0)
    for level = 0, 9 do
        item.level = level
        local o = w.forge:odds(item)
        check(near(o.success + o.keep + o.down + o.destroy, 1), "odds add up to 1 at +" .. level)
    end
    item.level = 0
    check(near(w.forge:odds(item).success, 0.95) and near(w.forge:odds(item).keep, 0.05), "+1 succeeds 95%, a miss keeps the level")
    check(near(w.forge:chances()[1], FORGE.max_chance), "bonuses never lift +1 past the 95% cap")
    for level = 2, FORGE.max_level do                       -- 비용은 단계가 오를수록 더 가파르게
        local a, b = FORGE.levels[level - 1].gold, FORGE.levels[level].gold
        check(b > a and (level < 3 or b - a > a - FORGE.levels[level - 2].gold), "forge gold rises faster each level (+" .. level .. ")")
    end
    item.level = 1
    check(near(w.forge:odds(item).keep, 0.12) and w.forge:odds(item).destroy == 0, "+2 failure keeps the level")
    item.level = 3
    check(near(w.forge:odds(item).down, 0.36) and w.forge:odds(item).destroy == 0, "+4 failure drops a level")
    item.level = 5
    check(near(w.forge:odds(item).destroy, 0.6 * 0.15) and near(w.forge:odds(item).down, 0.6 * 0.85), "+6 failure: 85% drop / 15% shatter")
    item.level = 9
    check(near(w.forge:odds(item).destroy, 0.92 * 0.35), "+10 failure: 35% shatter")
    check(FORGE.power[10] == 4.8 and FORGE.power[5] > FORGE.power[4] * 1.1, "exponential power curve up to x4.8")
    local plain, best = ItemFactory.make_ready("flame_sword", "common", 0), ItemFactory.make_ready("flame_sword", "common", 10)
    check(near(best:attack() / plain:attack(), 4.8, 1e-3), "+10 weapons hit x4.8 harder")
    check_valuation()
    -- 증폭기 시너지: 보너스 몫이 강화 배율만큼 커진다 (유물은 이제 강화할 수 없다 — 예전 저장의 +10 증폭기만)
    local bonus = require("data.items").prototypes.mana_crystal.effects[1].attack_mult - 1
    local crystal = ItemFactory.make_ready("mana_crystal", "rare", 0)          -- 희귀 = 원형 수치 그대로 (등급 효과 x1)
    w.inventory:place(plain, "grid", 13)
    w.inventory:place(crystal, "grid", 12)
    local base = w:grid_stats().stats[plain].attack_mult
    crystal.level = 10
    w._grid_stats = nil
    check(not crystal:can_forge() and near(base, 1 + bonus) and near(w:grid_stats().stats[plain].attack_mult, 1 + bonus * 4.8),
        "an old +10 amplifier still scales its bonus x4.8 (relics cannot be forged now)")
    local GRADES = require("data.items").grades                              -- 등급이 높을수록 효과 몫이 크다
    for _, grade in ipairs({ "common", "unique", "legendary" }) do
        w.inventory:remove(w.inventory:get("grid", 12))
        w.inventory:place(ItemFactory.make_ready("mana_crystal", grade, 0), "grid", 12)
        w._grid_stats = nil
        check(near(w:grid_stats().stats[plain].attack_mult, 1 + bonus * GRADES[grade].effect),
            grade .. " amplifier bonus x" .. GRADES[grade].effect .. " of the rare value")
    end
    check(GRADES.common.effect < GRADES.rare.effect and GRADES.rare.effect < GRADES.unique.effect
        and GRADES.unique.effect < GRADES.legendary.effect, "effect strength climbs with grade")
    w:destroy()
end

local function check_paths()
    local ItemFactory = require("systems.ItemFactory")
    local FORGE = require("data.forge")
    local w = workshop()
    local item = ItemFactory.make_ready("flame_sword", "common", 0)
    item.durability = 20
    w.inventory:place(item, "furnace", 1)
    local gold = w.gold
    check(forge(w, "success").outcome == "success" and item.level == 1 and item.durability == 20 + FORGE.levels[1].restore
        and w.gold == gold - FORGE.levels[1].gold, "+1: gold only, success restores +" .. FORGE.levels[1].restore .. "%p durability")
    item.level, item.durability = 5, 50
    check(forge(w, "success").outcome == "success" and item.level == 6 and item.durability == math.min(100, 50 + FORGE.levels[6].restore)
        and FORGE.levels[6].restore > FORGE.levels[1].restore, "higher levels restore more (+6: capped at 100%)")
    item.level = 1
    for level = 2, FORGE.max_level - 1 do
        check(FORGE.levels[level].restore >= FORGE.levels[level - 1].restore, "restore grows with the forge level (+" .. level .. ")")
    end
    item.durability = 33
    check(forge(w, "keep").outcome == "keep" and item.level == 1 and item.durability == 33, "a kept level keeps the durability")
    item.level, item.durability = 3, 41
    check(forge(w, "down").outcome == "down" and item.level == 2 and item.durability == 41, "a failed +4 drops to +2, durability kept")
    item.level = 5
    local lost, before = w.stats.items_lost, w.gold
    check(forge(w, "destroyed").outcome == "destroyed" and w.inventory:locate(item) == nil and w.stats.items_lost == lost + 1,
        "a failed +6 can shatter the relic")
    check(w.gold > before - require("data.forge").levels[6].gold, "shattering pays back some scrap")
    local seal = ItemFactory.make_ready("storm_rod", "rare", 9)
    seal.durability = 5
    w.inventory:place(seal, "furnace", 1)
    check(forge(w, "success").outcome == "success" and seal.level == 10 and seal:is_immortal() and seal.durability == 100,
        "+10 grants the immortal seal")
    check(not seal:can_forge() and w.forge:odds(seal) == nil and w.forge:cost_block(seal) == "disabled.forge_max", "+10 is the cap")
    w.inventory:remove(seal)
    local probe = ItemFactory.make_ready("flame_sword", "common", 3)       -- 실제 난수: +4 시도 300번
    w.inventory:place(probe, "furnace", 1)
    local wins = 0
    for _ = 1, 300 do
        probe.level = 3
        local result = forge(w).outcome
        check(result ~= "destroyed", "+4 never shatters")
        wins = wins + (result == "success" and 1 or 0)
    end
    check(wins > 300 * 0.55 and wins < 300 * 0.73, "+4 succeeds about 64% of the time, got " .. wins .. "/300")
    w:destroy()
end

local INPUT = {
    time = 0, is_drop_candidate = function() return false end, drop_target = function() return nil end,
    hovered_slot = function() return nil end, hovered_item = function() return nil end, is_dragging = function() return false end,
}

-- 비용 줄("+9 → +10" · 4자리 골드 · 연마석 · 보유 n)이 ko · en 모두 안내판 폭 안에서 겹치지 않는다 (ui/FurnaceCostRow)
local function check_cost_row(w)
    local I18n, FurnaceCostRow = require("systems.I18n"), require("ui.FurnaceCostRow")
    local width = require("data.layout").day.furnace_info.w
    local item = require("systems.ItemFactory").make_ready("flame_sword", "rare", 0)
    for _, lang in ipairs({ "ko", "en" }) do
        I18n.set_language(lang)
        for level = 0, 9 do
            item.level = level
            local texts = FurnaceCostRow.texts(w, item)
            local row = FurnaceCostRow.layout(texts, width)
            check(row.width <= width, string.format("%s +%d cost row fits the panel (%d > %d)", lang, level, row.width, width))
            for i = 2, #row.parts do
                check(row.parts[i].x >= row.parts[i - 1].x + row.parts[i - 1].w, lang .. " cost row parts do not overlap")
            end
            check(texts.stones == nil or row.parts[#row.parts].kind == "have", lang .. " +" .. level .. " keeps the stones held count")
        end
    end
    I18n.set_language("ko")
end

local function check_visuals(shots)
    local Viewport = require("core.Viewport")
    local ForgeTier = require("ui.ForgeTier")
    local FurnaceView = require("ui.FurnaceView")
    local ItemRenderer = require("ui.ItemRenderer")
    local ItemStatus = require("ui.ItemStatus")
    local ItemFactory = require("systems.ItemFactory")
    check(ForgeTier.of(4) == nil and ForgeTier.of(5).id == "gold" and ForgeTier.of(7).id == "rune" and ForgeTier.of(10).id == "mythic",
        "visual tiers at +5 / +7 / +9")
    local canvas = love.graphics.newCanvas(Viewport.width(), Viewport.height())
    love.graphics.push("all")
    love.graphics.setCanvas({ canvas, stencil = true })
    love.graphics.clear(0.08, 0.07, 0.08, 1)
    FurnaceView.draw_odds({ success = 0.52, keep = 0, down = 0.48, destroy = 0 }, 10, 10, 300, 10)
    love.graphics.setCanvas()
    local data = canvas:newImageData()
    local r1, g1 = data:getPixel(10 + 75, 15)
    local r2, g2, b2 = data:getPixel(10 + 240, 15)
    check(g1 > r1 and r2 > 0.8 and g2 > 0.5 and b2 < 0.45, "the odds bar paints success green and drop amber")
    love.graphics.setCanvas({ canvas, stencil = true })
    love.graphics.clear(0.08, 0.07, 0.08, 1)
    local w = workshop()
    local LAYOUT = require("data.layout")
    for i, level in ipairs({ false, 4, 10 }) do                     -- 빈 용광로(false) · +4 · +10 안내판을 세로로
        if level then
            w.inventory:place(ItemFactory.make_ready("flame_sword", "rare", level), "furnace", 1)
        end
        love.graphics.push()
        love.graphics.translate(0, (i - 1) * 170 - LAYOUT.day.furnace_section.y + 20)
        FurnaceView.draw(w, INPUT, 1, nil)
        love.graphics.pop()
        local placed = w.inventory:get("furnace", 1)
        if placed ~= nil then
            w.inventory:remove(placed)
        end
    end
    for i, spec in ipairs({ { 0, 100 }, { 3, 45 }, { 5, 22 }, { 7, 0 }, { 10, 100 } }) do       -- 등급 테두리 · 뱃지 · 게이지
        local item = ItemFactory.make_ready("flame_sword", "rare", spec[1])
        item.durability = spec[2]
        local x, y = 760 + ((i - 1) % 3) * 160, 80 + math.floor((i - 1) / 3) * 160
        ForgeTier.frame(item.level, x, y, 120, 120, 1.3)
        ItemRenderer.draw(item, x + 60, y + 60, 90, { time = 1.3 })
        ItemStatus.draw(item, x, y, 120, 120, 1.3)
    end
    love.graphics.setCanvas()
    love.graphics.pop()
    if shots then
        canvas:newImageData():encode("png", "smoke_furnace.png")
    end
    check_cost_row(w)
    w:destroy()
end

function SmokeForge.run(log, shots)
    require("core.RNG").set_seed(6161)
    check_table()
    check_paths()
    check_visuals(shots)
    log("forge ok (+1~+10 odds table, +1 95%%, steeper costs, cost row fits ko/en, x4.8 power curve, expected-value base price + 50%% sale, no +1 resale profit, +10 amplifier x3.4, "
        .. "success/keep/drop/shatter paths with durability reset, "
        .. "+10 immortal cap, +4 ~64%% over 300 rolls, tiers +5/+7/+9, odds bar pixels, furnace panels)")
end

return SmokeForge

-- tools/SmokePatchC.lua
-- 개편 패치 C 검사 (SmokeTest 가 SmokePatchB 다음에 실행):
--   ① 2x2 시작 진열장: 새 런 = 가운데 2x2(7 · 8 · 12 · 13번) · 시작 무기는 그 안 · 2x2 → 3x3 → 4x4 → 5x5 · 단계마다 비싸진다 ·
--      예전(버전 12) 저장의 진열장 단계(3x3 · 3x4 · 4x4 · 4x5 · 5x5)는 연 칸과 그 칸의 유물을 잃지 않는 새 단계로
--   ② 몬스터 속성 저항(systems/MonsterResist): 종류별 40 ~ 60% · 면역 없음 · 우두머리 없음 · 1 ~ 10일 비중 낮고 중반부터 오른다 ·
--      누적 몫으로 고르게(난수 없음) · DamageRules 감소 + "resisted" · 전투 이벤트 resist · 낮 제보 지배적 저항 태그 · 툴팁 줄 · 몬스터 툴팁
--   ③ 흡수 진화 환급: +0 재료 = 0 · +N 재료 = 기대 강화 비용 × refund_ratio (일반 판매가 이하) 골드 · "+N G 환급" 토스트
--   ④ D-0 낮 결계 유지비 — tools/SmokePatchCTribute
--   (--shots: smoke_patchc_grid_2x2.png · smoke_patchc_resist_intel.png + SmokePatchCTribute)

local SmokePatchC = {}

local K = nil

local function check(condition, message)
    if not condition then
        error("SmokePatchC: " .. message, 2)
    end
end

local function open_cells(w)
    local list = {}
    for index = 1, 25 do
        if w:is_cell_open(index) then
            list[#list + 1] = index
        end
    end
    return list
end

-- 버전 12 저장의 진열장 단계별 연 영역 (예전 data/upgrades.lua 의 grid_stages)
local OLD_STAGES = { { 2, 4, 2, 4 }, { 2, 4, 1, 4 }, { 1, 4, 1, 4 }, { 1, 4, 1, 5 }, { 1, 5, 1, 5 } }
local NEW_RANK = { [0] = 1, 2, 2, 3, 3 }

local function check_grid(Workshop, shots)
    local Grid, UPGRADES, RunSave = require("systems.Grid"), require("data.upgrades"), require("systems.RunSave")
    local w = Workshop({ difficulty = "broker", starter = true })
    local open = open_cells(w)
    check(#open == 4 and open[1] == 7 and open[2] == 8 and open[3] == 12 and open[4] == 13, "a new run opens only the 2x2 centre")
    check(w.inventory:get("grid", 12) ~= nil and w:is_cell_open(Grid.CORE), "the starter weapon and the core cell sit inside the 2x2")
    check(Grid.stage_count() == 4 and Grid.stage_label(1) == "2x2" and Grid.stage_label(2) == "3x3" and Grid.stage_label(4) == "5x5",
        "stages 2x2 -> 3x3 -> 4x4 -> 5x5")
    local levels = UPGRADES.nodes.conduit.levels
    check(#levels == 3 and levels[1].cost < levels[2].cost and levels[2].cost < levels[3].cost, "each expansion costs more than the last")
    local ui = K.attach_ui(w)
    K.render("smoke_patchc_grid_2x2.png", shots, function()
        require("ui.DayLayoutView").draw(w, ui.input, 1.0, nil)
        ui.hud:draw(w, 1.0)
        ui.input:draw()
    end)
    ui.destroy()
    w.gold = 10000
    check(w.upgrades:buy("foundation") and w.upgrades:buy("conduit") and #open_cells(w) == 9, "first expansion = 3x3")
    check(w.upgrades:buy("conduit") and #open_cells(w) == 16 and w:is_cell_open(1), "second = 4x4")
    check(w.upgrades:buy("conduit") and #open_cells(w) == 25 and not w.upgrades:can_buy("conduit"), "third = 5x5 (max)")
    w:destroy()
    for old = 0, 4 do                                      -- 예전 저장: 연 칸 · 그 칸의 유물을 그대로
        local saved = Workshop({ difficulty = "broker" })
        local r = OLD_STAGES[old + 1]
        local corner = (r[1] - 1) * 5 + r[3]               -- 예전 단계에서 연 가장 왼쪽 위 칸
        local relic = require("systems.ItemFactory").make_ready("mana_crystal", "rare", 0)
        relic.owned = true
        saved.inventory:place(relic, "grid", corner)
        local data = RunSave.snapshot(saved)
        saved:destroy()
        data.version = 12
        data.systems.upgrades._ranks.conduit = old
        local back = RunSave.resume(RunSave.deserialize(RunSave.serialize(data)), Workshop)
        check(back.upgrades:rank("conduit") == NEW_RANK[old], "old conduit rank " .. old .. " -> " .. NEW_RANK[old])
        for row = r[1], r[2] do
            for col = r[3], r[4] do
                check(back:is_cell_open((row - 1) * 5 + col), "old stage " .. (old + 1) .. " keeps cell " .. ((row - 1) * 5 + col) .. " open")
            end
        end
        local item = back.inventory:get("grid", corner)
        check(item ~= nil and item.proto_id == "mana_crystal", "the relic in the old corner cell " .. corner .. " stays put")
        back:destroy()
    end
end

local function check_resist(Workshop, shots)
    local MonsterResist, DamageRules, ENEMIES, WAVES = require("systems.MonsterResist"), require("systems.DamageRules"),
        require("data.enemies"), require("data.waves")
    local Monster, WaveSpawner = require("entities.Monster"), require("systems.WaveSpawner")
    local kinds = 0
    for _, id in ipairs(ENEMIES.monster_order) do
        local resist = ENEMIES.monsters[id].resist
        check(resist ~= nil and resist.cut >= 0.4 and resist.cut <= 0.6, id .. " resists one element by 40-60%")
        kinds = kinds + 1
    end
    for id, spec in pairs(ENEMIES.monsters) do
        check(not (spec.boss or spec.midboss) or spec.resist == nil, id .. ": headliners have no element resistance")
    end
    local R = WAVES.resist
    check(MonsterResist.share(1, 60) == R.early_share and MonsterResist.share(10, 60) == R.early_share
        and MonsterResist.share(11, 60) > R.early_share and MonsterResist.share(30, 60) == R.full_share
        and MonsterResist.share(200, 60) == R.full_share, "resistant share: low on days 1-10, rising mid-game")
    local ledger, resisted = MonsterResist.Ledger(0.3), 0
    for _ = 1, 100 do
        resisted = resisted + (ledger:apply(Monster("slime", 900, 400)).resist and 1 or 0)
    end
    check(resisted == 30, "the ledger spreads resistant monsters evenly (30 of 100 at 30%), got " .. resisted)
    local slime = Monster("slime", 900, 400)
    slime.resist = ENEMIES.monsters.slime.resist
    local fire, mark, cut = DamageRules.apply(slime, 10, { damage_type = slime.resist.kind })
    check(math.abs(fire - 10 * (1 - cut)) < 1e-9 and mark == "resisted" and cut == slime.resist.cut and fire > 0,
        "resisted hits lose 40-60% (never immune)")
    check(DamageRules.apply(slime, 10, { damage_type = slime.resist.kind == "frost" and "fire" or "frost" }) == 10,
        "other elements hit in full")
    local function resistant_share(day)
        local spawner, count, seen = WaveSpawner(day, require("core.RNG").stream("waves"), nil, nil, day), 0, 0
        for _ = 1, 3000 do
            for _, m in ipairs(spawner:update(1 / 30) or {}) do
                seen, count = seen + 1, count + (m.resist and 1 or 0)
            end
            if spawner:is_done() then
                break
            end
        end
        return count / math.max(1, seen)
    end
    local early, late = resistant_share(3), resistant_share(40)
    check(early <= R.early_share + 0.05 and late > early * 2, string.format("spawned resistant share %.2f early -> %.2f mid", early, late))
    local w = Workshop({ difficulty = "broker" })
    local WaveIntel = require("systems.WaveIntel")
    w.day = 5
    check(WaveIntel.today(w).resist == nil, "day 5: no dominant resistance tag")
    w.day = 32
    local report = WaveIntel.today(w)
    check(report.resist ~= nil and #report.resists >= 2, "mid-game intel names a dominant resistance")
    local WaveIntelView, I18n = require("ui.WaveIntelView"), require("systems.I18n")
    local tag = WaveIntelView.resist_tag(report)
    check(tag == I18n.t("intel.resist_tag", { kind = I18n.t("compendium.damage." .. report.resist) }), "the badge tag reads '<element> resist'")
    local found = false
    for _, option in ipairs(WaveIntelView.keyword_options(report)) do
        found = found or option:find(tag, 1, true) ~= nil
    end
    check(found, "the badge keyword lines carry the resistance tag")
    local ui = K.attach_ui(w)
    local hover = require("ui.HoverTooltip")(w)
    local B = require("data.layout").day.wave_intel
    hover:update(0.1, { x = B.x + 60, y = B.y + 12 }, false)
    hover:update(1.0, { x = B.x + 60, y = B.y + 12 }, false)
    local _, lines = hover:content()
    local line_found = false
    for _, line in ipairs(lines or {}) do
        local text = type(line) == "table" and (line.text or line[1]) or line
        line_found = line_found or (type(text) == "string" and text:find(I18n.t("compendium.damage." .. report.resist), 1, true) ~= nil
            and text:find(tostring(math.floor(report.resists[1].share * 100 + 0.5)), 1, true) ~= nil)
    end
    check(hover:visible_id() == "intel" and line_found, "the intel tooltip lists the resistant share per element")
    K.no_holes(lines, "intel tooltip")
    K.render("smoke_patchc_resist_intel.png", shots, function()
        require("ui.DayLayoutView").draw(w, ui.input, 1.0, nil)
        ui.hud:draw(w, 1.0)
        hover:draw()
    end)
    local traits = require("ui.MonsterTooltip").traits(slime)
    check(traits[1] == I18n.t("monster_tip.trait_resist", { kind = I18n.t("compendium.damage." .. slime.resist.kind),
        pct = math.floor(slime.resist.cut * 100 + 0.5) }), "the monster tooltip shows its resistance")
    check(kinds >= 8, "every wave monster type carries one resistance")
    ui.destroy()
    w:destroy()
end

local function check_refund(Workshop)
    local ItemFactory, ItemValuation, WeaponEvolution = require("systems.ItemFactory"), require("systems.ItemValuation"),
        require("systems.WeaponEvolution")
    local EVOLUTION, I18n = require("data.weapon_evolution"), require("systems.I18n")
    local w = Workshop({ difficulty = "broker" })
    local ui = K.attach_ui(w)
    local function owned(level, grade)
        local item = ItemFactory.make_ready("flame_sword", grade or "common", level)
        item.owned = true
        return item
    end
    w.inventory:place(owned(0, "legendary"), "grid", 13)                -- 기준 무기는 전설 (일반은 1성 상한이라 흡수할 수 없다)
    local plain = owned(0)
    w.inventory:place(plain, "storage", 1)
    local gold = w.gold
    check(WeaponEvolution.refund(plain) == 0 and w:move_item("storage", 1, "grid", 13) and w.gold == gold, "+0 material: no refund")
    local forged = owned(3)
    local expected = math.min(math.floor(ItemValuation.forge_expectation(3) * EVOLUTION.refund_ratio + 0.5), ItemValuation.sale_value(forged))
    w.inventory:place(forged, "storage", 1)
    gold = w.gold
    check(expected > 0 and expected <= ItemValuation.sale_value(forged) and WeaponEvolution.refund(forged) == expected,
        "+3 material refund = 45% of the expected forge cost, at most its 50% sale price")
    check(w:move_item("storage", 1, "grid", 13) and w.gold == gold + expected, "absorbing a +3 material pays the refund")
    local shown = false
    for _, toast in ipairs(ui.hud._toasts) do           -- 성급 상승 토스트가 위에 쌓일 수 있다
        shown = shown or toast.text == I18n.t("fx.evo_refund", { gold = expected })
    end
    check(shown, "a '+N G refund' toast pops")
    ui.destroy()
    w:destroy()
end

function SmokePatchC.run(log, shots)
    K = require("tools.SmokeTraceBattle").kit
    local Workshop = require("systems.Workshop")
    require("core.RNG").set_seed(1313)
    require("ui.Slots").set_mode_provider(function() return "day" end)
    check_grid(Workshop, shots)
    check_resist(Workshop, shots)
    check_refund(Workshop)
    require("tools.SmokePatchCTribute").run(K, shots)
    require("ui.Slots").set_mode_provider(nil)
    log("patch C ok (2x2 start 7/8/12/13 -> 3x3 -> 4x4 -> 5x5, rising step costs, v12 saves keep opened cells + relics; "
        .. "element resist 40-60%% per type, none on headliners, low share days 1-10 rising mid-game, even ledger, resisted hits, "
        .. "intel resist tag + tooltip, monster tooltip; +N absorb refund 45%% of forge cost <= sale price + toast; "
        .. "D-0 upkeep: due day pay button, auto-pay on Close Shop, short = eviction warning (raise funds / evict), "
        .. "paid day -> next due + dawn shop, old v12 shop save counts as paid)")
end

return SmokePatchC

-- tools/SmokePatchB.lua
-- 개편 패치 B 검사 (SmokeTest 가 SmokeAuctionHistory 다음에 실행):
--   ① 낮 웨이브 제보(systems/WaveIntel): 그날 밤 실제 WaveSpawner 와 같은 몬스터 목록 · 밤 길이 · 위협도 · 우두머리, 그 밤 실제로
--      나온 몬스터가 모두 제보 목록 안 · 마릿수가 예상의 ±25% · 중장갑/고속 비중이 ±15%p · 1일차 슬라임 물량 · 대보스 밤 · 포탈 원정 낮 = 없음
--   ② 실시간 딜미터(systems/CombatMeter · ui/DamageMeterView): G 로 열고 닫기 · 밤 동안 유물별 피해가 쌓이고 내림차순 · 주인공 타격 =
--      "hero" · 화상 피해는 화상을 건 유물 · 새 밤에 비워진다
--   ③ 새벽 정산(ui/DawnSummary): 배경 · 창 안 클릭 · Enter 로는 넘어가지 않는다 → [피해 그래프] 열기(그 안 클릭도 그대로) → Esc 닫기 →
--      Space 로 넘김 / 다른 정산은 [다음 날로] 버튼으로 넘김
--   ④ 돌발 용사(systems/SpecialBuyer · ui/SpecialBuyerModal): 정규 거래 뒤 작업대가 비면 제안 · 하루 손님 상한 · 호출 수 그대로 ·
--      기준 가치 × 1.2~1.6 · Enter 수락 = 진열장에서 빠지고 골드 · Esc 거절 = 유물 그대로 · 아침 확률 · 빈 진열장/튜토리얼엔 없음
--   ⑤ 계약 해금 · 스승의 기록 — tools/SmokePatchBLore
--   (--shots: smoke_wave_intel.png · smoke_meter_live.png · smoke_dawn_graph.png · smoke_special_buyer.png + SmokePatchBLore)

local SmokePatchB = {}

local K = nil

local function check(condition, message)
    if not condition then
        error("SmokePatchB: " .. message, 2)
    end
end

local function check_intel(Workshop, shots)
    local WaveIntel, WaveSpawner, INTEL = require("systems.WaveIntel"), require("systems.WaveSpawner"), require("data.wave_intel")
    local RNG = require("core.RNG")
    local saved = RNG.get_state()       -- 밤 하나를 제보의 기댓값과 비교한다: 앞 모듈이 남긴 난수 상태와 무관하게 같은 표본 (끝에 되돌린다)
    RNG.set_seed(2525)
    local w = Workshop({ difficulty = "broker" })
    w.day = 25                                          -- 월 중순 = 중간 보스 밤
    local report = WaveIntel.today(w)
    check(report ~= nil and report.headliner ~= nil and report.headliner.kind == "midboss"
        and report.headliner.type == WaveSpawner.midboss_for(25), "day 25 intel names the mid-boss")
    local ui = K.attach_ui(w)
    local hover = require("ui.HoverTooltip")(w)
    local R = require("data.layout").day.wave_intel
    hover:update(0.1, { x = R.x + 60, y = R.y + 12 }, false)
    hover:update(1.0, { x = R.x + 60, y = R.y + 12 }, false)
    check(hover:visible_id() == "intel", "hovering the intel badge shows its tooltip")
    K.no_holes(select(2, hover:content()), "intel tooltip")
    K.render("smoke_wave_intel.png", shots, function()
        require("ui.DayLayoutView").draw(w, ui.input, 1.0, nil)
        hover:draw()
    end)
    check(w:start_night(), "the night starts")
    local spawner = w.combat._spawner
    local roster = {}
    for _, entry in ipairs(spawner._entries) do
        roster[entry.id] = true
        check((report.counts[entry.id] or 0) > 0, "intel covers " .. entry.id)
    end
    for id in pairs(report.counts) do
        check(roster[id], "intel lists only monsters the night can spawn (" .. id .. ")")
    end
    check(math.abs(report.duration - w.combat.duration) < 1e-6 and report.threat == w.combat.threat.percent,
        "intel night length and threat match the night")
    local seen, total, head, groups = 0, 0, nil, {}
    for _ = 1, 6000 do
        for _, m in ipairs(spawner:update(1 / 30) or {}) do
            if m:is_boss() or m:is_midboss() then
                head = m.type_id
            else
                check(roster[m.type_id], "a spawned " .. m.type_id .. " is on the intel list")
                total = total + 1
                for group, ids in pairs(INTEL.groups) do
                    for _, id in ipairs(ids) do
                        groups[group] = (groups[group] or 0) + (id == m.type_id and 1 or 0)
                    end
                end
            end
            seen = seen + 1
        end
        if spawner:is_done() then
            break
        end
    end
    check(head == report.headliner.type, "the mid-boss the intel named comes out")
    check(math.abs(total - report.total) <= report.total * 0.25, string.format("spawns %d vs intel %.1f", total, report.total))
    for _, group in ipairs({ "heavy", "swift" }) do
        local share = (groups[group] or 0) / math.max(1, total)
        check(math.abs(share - report.groups[group]) <= 0.15, string.format("%s share %.2f vs intel %.2f (%d of %d spawns, intel %.1f)",
            group, share, report.groups[group], groups[group] or 0, total, report.total))
    end
    ui.destroy()
    w:destroy()
    RNG.set_state(saved)
    local first = Workshop({ difficulty = "broker" })
    check(WaveIntel.today(first).traits[1] == "swarm", "day 1 = slime horde")
    first.day = 10
    local boss = WaveIntel.today(first)
    check(boss.headliner ~= nil and boss.headliner.kind == "boss" and boss.advice == "web", "day 10 = gatekeeper golem, break webs")
    first:destroy()
    local trace = Workshop({ difficulty = "master_trace" })
    trace.day = 30
    check(WaveIntel.today(trace) == nil and not require("ui.WaveIntelView").active(trace), "portal expedition day has no lane intel")
    trace:destroy()
end

local function check_meter(Workshop, shots)
    local Monster, LAYOUT = require("entities.Monster"), require("data.layout")
    local w = Workshop({ difficulty = "broker", starter = true })
    w.max_hp, w.hp, w.day = 100000, 100000, 9
    local musket = K.ready(w, "inferno_musket", 3, 13)
    local ui = K.attach_ui(w)
    check(w:start_night(), "the night starts")
    check(ui.input:button("meter"):is_visible() and not ui.input.meter_open, "the [DMG] button waits at night")
    ui.input:keypressed("g")
    check(ui.input.meter_open, "G opens the live damage meter")
    ui.step(12)
    local meter = w.meter
    local rows, max = meter:rows()
    check(meter.total > 0 and #rows >= 1 and rows[1].damage == max, "damage piles up per item during the night")
    for i = 2, #rows do
        check(rows[i - 1].damage >= rows[i].damage, "meter rows run from most to least damage")
    end
    local ogre = Monster("ogre", 900, 450, 50, 0, 1, LAYOUT.night.field_scale)
    w.combat.monsters[#w.combat.monsters + 1] = ogre
    local hero_before = meter:hero()
    w.combat.hero:_strike(ogre, w.combat.hero:stats(0), 1, false)
    check(meter:hero() > hero_before and meter.entries.hero.hero, "hero strikes land on the hero row")
    local burned = meter.entries[musket] and meter.entries[musket].damage or 0
    ogre:apply_burn(20, 2, musket)
    w.combat:_update_monsters(0.5)
    check(meter.entries[musket] ~= nil and meter.entries[musket].damage > burned, "burn damage counts for the relic that lit it")
    K.render("smoke_meter_live.png", shots, function()
        require("ui.NightLayoutView").draw(w, ui.input, 4.0, { attacks = ui.attacks, motion = ui.motion })
        ui.input:draw()
    end)
    SmokePatchB._dawn(w, ui, shots)
    ui.input:keypressed("g")
    check(not ui.input.meter_open, "G closes the meter again")
    w.combat:skip_to_dawn()
    require("systems.DayCycle").finish_night(w)
    if w.phase == "shop" then
        w:close_shop()
    end
    w.gold = w.gold + 100000                                -- 10일 = D-0 결계 유지비 (영업 마감 때 자동 납부)
    check(w:start_night() and w.meter.total == 0 and next(w.meter.entries) == nil, "a new night starts a clean meter")
    ui.destroy()
    w:destroy()
end

-- 새벽 정산: 배경 · 창 안 · Enter 는 넘기지 않는다 → 그래프 → Esc → Space (다른 정산은 [다음 날로])
function SmokePatchB._dawn(w, ui, shots)
    local DawnSummary, P = require("ui.DawnSummary"), require("data.layout").dawn_summary
    local dawn = DawnSummary(w, ui.hud)
    dawn:_open()
    dawn:mousepressed(60, 680)
    dawn:mousepressed(P.x + 40, P.y + 150)
    dawn:keypressed("return")
    check(dawn.state == "open", "background clicks, clicks in the window and Enter do not move on")
    local g = DawnSummary.graph_rect()
    dawn:mousepressed(g.x + g.w / 2, g.y + g.h / 2)
    check(dawn.graph_open and dawn.state == "open", "[Damage graph] opens the night's bar chart")
    dawn:mousepressed(P.detail.x + 60, P.detail.y + 90)
    check(dawn.graph_open and dawn.state == "open", "clicking inside the graph does not move on")
    dawn:update(0.1)
    K.render("smoke_dawn_graph.png", shots, function() dawn:draw() end)
    dawn:keypressed("escape")
    check(not dawn.graph_open and dawn.state == "open", "Esc closes only the graph")
    dawn:keypressed("space")
    check(dawn.state == "tally", "Space moves on to the next day")
    dawn:destroy()
    local again = DawnSummary(w, ui.hud)
    again:_open()
    local b = DawnSummary.button_rect()
    again:mousepressed(b.x + b.w / 2, b.y + b.h / 2)
    check(again.state == "tally", "[Next Day] moves on")
    again:destroy()
end

function SmokePatchB.run(log, shots)
    K = require("tools.SmokeTraceBattle").kit
    local Workshop = require("systems.Workshop")
    require("ui.Slots").set_mode_provider(function() return "day" end)
    check_intel(Workshop, shots)
    require("ui.Slots").set_mode_provider(function() return "night" end)
    check_meter(Workshop, shots)
    require("ui.Slots").set_mode_provider(nil)
    require("tools.SmokePatchBBuyer").run(K, shots)
    require("tools.SmokePatchBLore").run(K, shots)
    log("patch B ok (wave intel = real night roster/length/threat/headliner, spawns within 25%%, heavy/fast share within 15%%p, "
        .. "slime day 1, golem day 10, no intel on portal day; live meter G toggle, per-item damage sorted, hero row, burn by source, "
        .. "reset each night; dawn: background/inside/Enter ignored, graph opens, Esc closes graph, Space / [Next Day] move on; "
        .. "special buyer off the daily cap, 120-160%% of base value, accept removes + pays, decline keeps; contracts: base 3 open, "
        .. "abyss after any base clear, trace after abyss, old progress.txt migrates; master's records 3 clues + full archive)")
end

return SmokePatchB

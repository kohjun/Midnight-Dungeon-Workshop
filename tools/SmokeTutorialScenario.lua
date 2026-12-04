-- tools/SmokeTutorialScenario.lua
-- 스모크 시나리오 B (SmokeScenario 가 A 다음에 끼워 넣는다): 처음 플레이(계약서 없이 견습 + 튜토리얼)의 18단계 전체 완주.
-- 끝나면 tutorial_done 이 저장되었는지 확인한다. check_skip_saves() 는 [건너뛰기]도 tutorial_done 을 저장하는지 헤드리스로 본다.
--   [다음] HUD · 유지비 · 메뉴 · 세 구역 → UV 스캔(움직이기만 하면 렌즈 꺼짐 → 누른 채 훑어 결함 적발) → 3 매입(할인) → 2 세척
--   → [다음](용광로 안내) → [자동 배치](무기 → 진열장 첫 빈칸) → [다음](배치 규칙 · 흡수) → [다음](오늘 밤 제보 배지)
--   → Space 영업 마감 → 밤 안내 4단계(전투 정지 — 공명 진열장 · 사거리선과 주인공 · 과부하 레버 · 배속과 [피해])
--   → 배속 토글 Tab(2x → 1x) · 몬스터 호버 툴팁 · Space 과부하 → 웨이브 소탕 → 새벽 정산 단계(카드가 정산창을 비켜 선다) → Space = 완료
-- build(S, ctx, env) 는 평평한 스텝 목록을 반환한다. env = { night_timeout }

local SmokeTutorialScenario = {}

-- 밤 레인에 몬스터가 나타날 때까지 기다렸다가 포인터를 올리고, 양피지 툴팁(ui/MonsterTooltip)이 그 몬스터를 가리키는지 확인
-- (--shots 면 툴팁이 뜬 화면을 smoke_<shot>.png 로 저장)
local function hover_monster_step(ctx, shot)
    local StateManager = require("core.StateManager")
    local MonsterTooltip = require("ui.MonsterTooltip")
    local PORTAL_X = require("data.layout").night.portal.x
    local hits = 0
    return { label = "hover a monster for its tooltip", timeout = 15, run = function()
        local state = StateManager.current()
        local combat, pointer = state:get_workshop().combat, state:get_input().pointer
        local target = nil
        for _, monster in ipairs(combat.monsters) do
            if not monster.dead and monster.x < PORTAL_X then      -- 포탈 아치를 빠져나온 몬스터
                target = monster
            end
        end
        if target == nil then
            return false
        end
        love.event.push("mousemoved", target.x, target.y, 0, 0, false)
        hits = MonsterTooltip.hovered(combat, pointer.x, pointer.y) ~= nil and hits + 1 or 0
        if hits == 3 and ctx.shots then
            love.graphics.captureScreenshot("smoke_" .. shot .. ".png")
        end
        return hits >= 4
    end }
end

function SmokeTutorialScenario.build(S, ctx, env)
    local StateManager = require("core.StateManager")
    local Slots = require("ui.Slots")
    local steps = {}
    local function add(...)
        for _, entry in ipairs({ ... }) do
            if entry.run ~= nil then
                steps[#steps + 1] = entry
            else
                for _, nested in ipairs(entry) do
                    steps[#steps + 1] = nested
                end
            end
        end
    end
    local function workshop()
        return StateManager.current():get_workshop()
    end
    local bench_x, bench_y = Slots.center("bench", 1)

    -- B. 튜토리얼 (메모리 진행도라 처음 플레이: 서명 없이 기본 호칭)
    local Progress = require("systems.Progress")
    local LAYOUT = require("data.layout")
    local function view()
        return StateManager.current():get_tutorial_view()
    end
    local function next_button(label)        -- 안내 띠는 스포트라이트를 피해 자리를 옮기므로 누르는 순간의 자리를 쓴다
        return S.click_at("tutorial: [Next] " .. label, function() return view():next_rect() end)
    end
    add(S.expect_tutorial("hud_status"), S.check("first run: apprentice with tutorial, unsigned default name", function()
        local w = workshop()
        return w.difficulty_id == require("data.difficulties").first_run and w.tutorial ~= nil and w.tutorial:is_active()
            and w:address() == require("systems.I18n").t("story.address") and Progress.player_name() == nil
            and not Progress.tutorial_done()
    end), S.wait(10), S.check("the spotlight cuts out exactly the HUD chips (+6 px)", function()
        local rects = view():spot_rects(StateManager.current():get_input())
        for i, id in ipairs({ "badge", "ward", "purse" }) do
            local r, card = rects[i], LAYOUT.hud[id]
            assert(r.x == card.x - 6 and r.y == card.y - 6 and r.w == card.w + 12 and r.h == card.h + 12, "spotlight off on " .. id)
        end
        local card = view():banner_rect()                  -- 안내 카드는 화면 가운데 (HUD 를 가리지 않는다)
        assert(math.abs(card.x + card.w / 2 - 640) < 1 and card.y > 200 and card.y + card.h < 520, "tutorial card off center")
        return #rects == 3 and LAYOUT.hud.uv == nil and LAYOUT.hud.water == nil
    end), S.shot("tutorial_hud"))
    add(S.check("no guest yet: the first guest waits for the UV appraisal step", function()
        return workshop().appraisal:bench_item() == nil
    end))
    for _, id in ipairs({ "hud_tribute", "menu_bar", "areas" }) do   -- 읽고 [다음]: HUD → 메뉴 바(잠긴 버튼이 열리는 날) → 세 구역
        add(next_button(id), S.expect_tutorial(id), S.wait(8), S.shot("tutorial_" .. id))
    end
    add(S.check("still no guest before the appraisal step", function() return workshop().appraisal:bench_item() == nil end))
    add(next_button("scan"), S.expect_tutorial("scan"), S.expect_event("appraisal:customer_arrived"), S.wait(8),
        S.check("the first guest arrives exactly when the UV appraisal step starts", function()
            local item = workshop().appraisal:bench_item()
            return item ~= nil and item.adventurer == "bern"
        end), S.shot("tutorial_scan"))
    add(S.check("the scan spotlight matches the UV button and bench slot", function()
        local input = StateManager.current():get_input()
        local rects = view():spot_rects(input)
        local uv = input:button("uv").rect
        return rects[2].x == uv.x - 6 and rects[2].y == uv.y - 6 and rects[2].w == uv.w + 12
    end))
    -- UV 모드를 켜도 움직이기만 하면 렌즈는 꺼져 있고 배터리도 줄지 않는다
    add(S.press("1"), S.expect_event("ui:tool_changed"), S.move(bench_x - 30, bench_y), S.move(bench_x + 30, bench_y), S.wait(8))
    add(S.check("UV hover without holding keeps the lens off", function()
        local w = workshop()
        local item = w.appraisal:bench_item()
        return not w.appraisal.lens_on and w.supplies.uv == 100 and not item.revealed.grade and w.appraisal:scan_coverage(item) == 0
    end), S.shot("uv_idle"))
    -- 버튼을 누른 채 훑어야 스캔된다
    add(S.sweep_bench(), S.expect_tutorial("buy"), S.wait(2), S.check("holding drains the battery, the finished scan turns the UV scanner off", function()
        local w = workshop()
        return w.supplies.uv < 100 and not w.appraisal.lens_on and StateManager.current():get_input().tool == "none"
    end))
    add(S.press("3"), S.expect_tutorial("clean"), S.check("shortcut 3 buys, tutorial purchase stays on bench", function()
        local item = workshop().appraisal:bench_item()
        return item ~= nil and item.owned
    end))
    add(S.press("2"), S.scrub(30, true, true), S.expect_tutorial("forge_info"), S.wait(5), S.shot("tutorial_forge_info"))
    add(S.check("the brush switches itself off and is disabled once contamination is 0%", function()
        local input = StateManager.current():get_input()
        return input.tool == "none" and not input:button("brush"):is_enabled()
    end))
    add(next_button("(skip the +1 refine)"), S.expect_tutorial("stash"))
    add(S.button("stash"), S.expect_tutorial("place"), S.check("[auto-place] sends the sword to the first showcase cell", function()
        local relic = workshop().inventory:get("grid", 7)
        return relic ~= nil and relic.proto_id == "flame_sword" and workshop().appraisal:bench_item() == nil
    end), S.wait(5), S.shot("tutorial_place"))                                             -- 작업대 → [자동 배치] → 진열장 (2,2)
    add(next_button("placement rules"), S.expect_tutorial("wave_intel"), S.wait(8), S.check("the intel step spotlights the wave intel badge", function()
        local r, badge = view():spot_rects(StateManager.current():get_input())[1], LAYOUT.day.wave_intel
        return r.x == badge.x - 6 and r.y == badge.y - 6 and r.w == badge.w + 12 and r.h == badge.h + 12
    end), S.shot("tutorial_wave_intel"))
    add(next_button("wave intel"), S.expect_tutorial("night"), S.wait(5), S.shot("tutorial_night"))
    add(S.check("the closing step lists this run's guest call costs (no unfilled placeholders)", function()
        local hint = workshop().tutorial:hint_text({ id = "night" })
        local costs = require("data.balance").workshop.summon.paid_costs
        return not hint:find("{", 1, true) and hint:find(table.concat(costs, ", "), 1, true) ~= nil
    end))
    -- 밤 안내 ⑬~⑯: 읽는 동안 전투가 멈추고 [다음]을 누르면 이어진다
    local frozen_at = nil
    add(S.press("space"), S.expect_tutorial("night_grid"), S.wait(20), S.check("night tutorial pauses the battle", function()
        local combat = workshop().combat
        frozen_at = frozen_at or combat.elapsed
        return workshop().tutorial:is_pausing() and combat.elapsed == frozen_at
    end), S.wait(15), S.check("still paused while reading", function()
        return workshop().combat.elapsed == frozen_at
    end), S.shot("tutorial_night_grid"))
    add(next_button("night_range"), S.expect_tutorial("night_range"), S.wait(15), S.check("the range step spotlights the range line and the hero", function()
        local w = workshop()
        local rects = view():spot_rects(StateManager.current():get_input())
        local line_x = require("ui.LaneRangeMarker").x(w)
        local hero_x = require("ui.LaneHero").anchor(w)
        local card = view():banner_rect()
        local function inside(r, x)
            return r.x < x and x < r.x + r.w
        end
        return #rects == 2 and inside(rects[1], line_x) and inside(rects[2], hero_x)
            and card.y + card.h <= rects[1].y and card.y + card.h <= rects[2].y       -- 카드는 레인 하늘(가운데 위)에
    end), S.shot("tutorial_night_range"))
    add(next_button("night_lever"), S.expect_tutorial("night_lever"), S.wait(15), S.shot("tutorial_night_lever"))
    add(S.check("the lever hint states this contract's overclock rate, gold and wear (no unfilled placeholders)", function()
        local function fmt(value)
            return "x" .. tostring(math.floor(value * 10 + 0.5) / 10)
        end
        local function token(text)      -- "x2.5" 가 "x2" 로도 잡히지 않게 뒤 글자까지 본다
            return text:gsub("%.", "%%.") .. "[^%d%.]"
        end
        local function states(w)        -- 연사 · 골드 · 마모 배율이 모두 적혀 있다
            local hint, rules = w.tutorial:hint_text({ id = "night_lever" }) .. " ", w.overclock_rules
            return not hint:find("{", 1, true) and hint:find(token(fmt(rules.rate_mult))) ~= nil
                and hint:find(token(fmt(rules.gold_mult))) ~= nil and hint:find(token(fmt(w:overclock_wear_mult()))) ~= nil
        end
        local broker = require("systems.Workshop")({ difficulty = "broker", tutorial = true })   -- 연사 x1.8 · 골드 x2 · 마모 ≈x1.8
        local ok = states(workshop()) and states(broker) and not broker.tutorial:hint_text({ id = "night_lever" }):find("x1.4", 1, true)
        broker:destroy()
        return ok
    end))
    add(next_button("night_speed"), S.expect_tutorial("night_speed"), S.wait(15), S.shot("tutorial_night_speed"))
    add(next_button("defend"), S.expect_tutorial("defend"), S.wait(30), S.check("[Next] resumes the battle", function()
        return not workshop().tutorial:is_pausing() and workshop().combat.elapsed > frozen_at
    end), S.shot("tutorial_defend"))
    add(S.check("tutorial highlights the speed toggle at night", function()
        return StateManager.current():get_input():button("speed"):is_visible()
    end), S.press("tab"), S.wait(2), S.check("Tab switches the battle to 2x", function()
        return require("systems.Settings").get("night_speed") == 2
    end), S.press("tab"), S.wait(2), S.check("Tab cycles back to 1x", function()
        return require("systems.Settings").get("night_speed") == 1
    end))
    add(hover_monster_step(ctx, "tutorial_tooltip"))
    add(S.press("space"), S.expect_event("combat:overclock_changed"), S.check("Space toggles the overclock lever at night", function()
        return workshop().combat.overclock
    end), S.press("space"), S.expect_event("combat:overclock_changed"))
    -- 웨이브를 다 소탕하면 새벽 정산 단계: 카드는 정산창을 가리지 않고, Space 로 넘기면 튜토리얼이 끝난다
    local DawnSummary = require("ui.DawnSummary")
    add(S.call("manual dawn summary", function() DawnSummary.set_auto_confirm(nil) end), S.speed(8),
        S.expect_tutorial("dawn", env.night_timeout), S.speed(1), S.wait_seconds(0.4),
        S.check("the dawn step card stands beside the summary, not on it", function()
            local card, panel = view():banner_rect(), LAYOUT.dawn_summary
            return StateManager.current():get_dawn().state == "open"
                and (card.x >= panel.x + panel.w or card.x + card.w <= panel.x)
        end), S.shot("tutorial_dawn"))
    add(S.press("space"), S.expect_event("tutorial:completed", env.night_timeout),
        S.call("auto dawn summary", function() DawnSummary.set_auto_confirm(0.4) end))
    add(S.await("the morning after the tutorial night", function()      -- 카운트업 · dawn_candle 이 끝나 2일차 낮이 될 때까지
        local state = StateManager.current()
        local w = state.get_workshop and state:get_workshop()
        return w ~= nil and w.day == 2 and w.phase == "day" and not require("ui.TransitionManager").is_active()
    end, env.night_timeout))
    add(S.dismiss_guild(), S.check("finishing the tutorial saves tutorial_done", function()
        return not ctx.last["tutorial:completed"].skipped and Progress.tutorial_done()
    end))
    return steps
end

-- [건너뛰기]도 즉시 tutorial_done 을 저장한다 (헤드리스). 끝나면 진행도를 처음 플레이 상태로 되돌린다 (시나리오 A 가 그 상태에서 시작)
function SmokeTutorialScenario.check_skip_saves(log)
    local Progress = require("systems.Progress")
    local RNG = require("core.RNG")
    local Workshop = require("systems.Workshop")
    Progress.use_memory_only()
    assert(not Progress.tutorial_done(), "SmokeTutorial: fresh progress must not have tutorial_done")
    RNG.set_seed(99)
    local w = Workshop({ difficulty = "apprentice", tutorial = true })
    w:begin()
    assert(w.tutorial:is_active(), "SmokeTutorial: the tutorial should start with the run")
    w.tutorial:skip()
    assert(Progress.tutorial_done() and not w.tutorial:is_active(), "SmokeTutorial: [Skip] must save tutorial_done at once")
    w:destroy()
    Progress.use_memory_only()
    log("tutorial skip saves tutorial_done ok")
end

return SmokeTutorialScenario

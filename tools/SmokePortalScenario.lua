-- tools/SmokePortalScenario.lua
-- 스모크 시나리오 K (SmokeScenario 가 J 다음에 끼워 넣는다 — 타이틀에서 시작해 타이틀로 끝난다): '스승의 흔적' 포탈 원정을 실제 화면
-- 흐름(RunState → shutter_slam → PortalBattleState push → 결과 → dawn_candle → pop)과 주입한 키 · 마우스 입력으로 끝까지 간다.
--   30일차 낮: 상단 예고 띠 · 호버 툴팁 → Space(포탈 돌입) → 결투 화면(등장 배너) → 오른쪽 방향키를 누르고 있기 = 이동 → Space 구르기 →
--   A 무기 스킬 · D 과부하 각성 → 좌클릭 공격 → 바닥 예고 장판 → (승리 강제) 결과 창 · 보상(수기 · 연마석) → Space → 공방 (길드 상점이면 다음 날로)
--   60일차 낮: 봉인진 4/4 → 포탈 → 스승 아이기스 → 파훼 · 그로기 → (격파 강제) → 결과 창 → 승리 → 진엔딩 연출(새벽의 완전 봉인) →
--   결과 화면 → 타이틀
-- 스크린샷: portal_notice_day30 · portal_enter · portal_skills · portal_telegraph · portal_scout_result · portal_master_aegis ·
--   portal_final_result · portal_true_ending

local SmokePortalScenario = {}

local SOCKETS = { [7] = "flame_sword", [9] = "storm_rod", [17] = "hex_scythe", [19] = "midas_gauntlet" }

local function step(label, run, timeout)
    return { label = label, run = run, timeout = timeout }
end

local function flat(...)
    local steps = {}
    for _, entry in ipairs({ ... }) do
        if entry.run ~= nil then
            steps[#steps + 1] = entry
        else
            for _, nested in ipairs(entry) do
                steps[#steps + 1] = nested
            end
        end
    end
    return steps
end

function SmokePortalScenario.build(S, ctx)
    local StateManager = require("core.StateManager")
    local ItemFactory = require("systems.ItemFactory")
    local NOTICE = require("data.layout").portal.notice
    local function current() return StateManager.current() end
    local function workshop() return current():get_workshop() end
    local function combat() return current():get_combat() end
    local saved = {}
    local function until_true(label, fn, timeout)
        return step(label, function() return fn() == true end, timeout or 15)
    end
    local function hold(key)
        return S.input("hold " .. key, function() love.event.push("keypressed", key, key, false) end)
    end
    local function release(key)
        return S.input("release " .. key, function() love.event.push("keyreleased", key, key) end)
    end
    local function duel_ready()
        return until_true("the duel intro ends", function()
            return StateManager.current_name() == "PortalBattleState" and not combat():in_intro()
        end, 20)
    end
    local function finish_duel(label)
        return S.call(label, function()
            local fight = combat()
            fight.boss.hp = 1
            fight:strike_boss(20, { source = "attack" })
        end), until_true("the result panel opens", function() return current():get_result() ~= nil end)
    end
    return flat(
        S.call("start a 'Master's Trace' run", function()
            StateManager.switch("RunState", { difficulty = "master_trace", seed = 4242, name = "smoke" })
        end), S.expect_state("RunState", 15),
        S.call("day 30 with a forged sword and armor", function()
            local w = workshop()
            w.day, w.gold = 30, 60000
            w.inventory:place(ItemFactory.make_ready("flame_sword", "rare", 3), "hero", 1)
            w.inventory:place(ItemFactory.make_ready("guild_plate", "rare", 1), "hero", 3)
            saved.journals, saved.stones = w.master_trace.journals, w.tempering_stones
        end),
        S.move(NOTICE.x + NOTICE.w / 2, NOTICE.y + 8),
        until_true("the notice band tooltip shows tonight's expedition", function()
            love.event.push("mousemoved", NOTICE.x + NOTICE.w / 2, NOTICE.y + 8, 0, 0, false)
            return current():get_hover():visible_id() == "portal"
        end, 8), S.shot("portal_notice_day30"),
        S.move(640, 400), S.press("space"), S.expect_state("PortalBattleState", 20), S.shot("portal_enter"),
        duel_ready(),
        S.call("remember where the hero stands", function() saved.x = combat().hero.x end),
        hold("right"), S.wait(25), release("right"),
        S.check("holding the right arrow walks the hero right", function() return combat().hero.x > saved.x + 20 end),
        S.press("space"), S.wait(2), S.check("Space rolls", function() return combat().hero.roll_cd > 0 end),
        S.press("a"), until_true("A weapon skill (pressed mid-roll, buffered) fires once the roll ends", function()
            return combat().skills.casts.q == 1
        end, 5),
        S.press("d"), until_true("D awakens overdrive", function() return combat().hero:is_overdrive() end, 5),
        S.click(640, 470, "left click attacks"), S.wait(2), S.shot("portal_skills"),
        S.call("fill the resonance gauge", function() combat().resonance.gauge = 100 end),
        S.press("f"), until_true("F fires the showcase resonance volley", function() return combat().resonance.fired == 1 end, 5),
        S.wait(12), S.shot("portal_volley"),
        until_true("the boss lays a telegraph on the floor", function()
            for _, h in ipairs(combat().hazards) do
                if h.kind ~= "bullet" then return true end
            end
            return false
        end, 20), S.shot("portal_telegraph"),
        finish_duel("the scout duel ends in victory"), S.wait(20), S.shot("portal_scout_result"),
        S.check("the scout rewards arrived", function()
            local rewards = current():get_result().rewards
            return rewards.journal == saved.journals + 1 and rewards.stones > 0
        end),
        S.wait_seconds(0.8), S.press("space"), S.expect_state("RunState", 25),
        S.check("back in the workshop after dawn", function()
            local w = workshop()
            return w.portal == nil and w.master_trace.expeditions[30] == "won" and (w.phase == "shop" or w.day == 31)
        end),
        S.dismiss_guild(),
        S.call("day 60 with the seal array lit 4/4", function()
            local w = workshop()
            if w.phase == "shop" then w:close_shop() end
            local shop = current():get_modal()             -- 결계 유지비를 낸 뒤 열린 길드 상점 창도 닫는다
            if shop ~= nil then shop.closed = true end
            w.day, w.gold = 60, 99999
            for cell, id in pairs(SOCKETS) do
                local old = w.inventory:get("grid", cell)
                if old ~= nil then w.inventory:remove(old) end
                w.inventory:place(ItemFactory.make_ready(id, "rare", 5), "grid", cell)
            end
        end),
        S.check("all four seals are lit", function() return workshop().master_trace:lit_count() == 4 end), S.wait(5),
        S.press("space"), S.expect_state("PortalBattleState", 20), duel_ready(),
        S.call("drive the master below half HP", function()
            local boss = combat().boss
            boss:take_damage(boss.max_hp * 0.52, {})
        end), S.wait(15),
        S.check("the Rift Aegis rises", function() return combat().boss.aegis ~= nil end), S.shot("portal_master_aegis"),
        S.call("break the aegis", function() combat().boss:add_gauge(1) end),
        S.check("the master is groggy", function() return combat().boss.groggy > 0 end),
        finish_duel("the final duel ends in victory"), S.wait(20), S.shot("portal_final_result"),
        S.wait_seconds(0.8), S.press("space"), S.expect_state("EndingState", 30),
        S.check("4/4 seals at entry = the true ending", function() return ctx.last["run:ended"].ending == "true_dawn" end),
        S.wait_seconds(3.2), S.check("the ending scene is the true dawn", function() return current():get_ending() == "true_dawn" end),
        S.shot("portal_true_ending"), S.press("space"), S.wait_seconds(0.5), S.press("space"), S.expect_state("GameOverState", 20),
        S.wait_seconds(1.0), S.shot("victory_endless_button"),
        S.press("e"), S.expect_state("RunState", 20),           -- 결과 화면 E = 심연 무한 모드 이어하기 (같은 공방, 61일차 아침)
        S.check("the endless abyss continues the same workshop on day 61", function()
            local w = workshop()
            return w.endless ~= nil and w.day == 61 and w.phase == "day" and w.master_trace:lit_count() == 4
                and w.inventory:get("hero", 1) ~= nil
        end), S.wait(20), S.shot("endless_day61"),
        S.call("back to the title (saves the endless run)", function() current()._actions.to_title() end),
        S.expect_state("TitleState", 20),
        S.check("[Continue] shows the endless day", function()
            local save = require("systems.RunSave").load()
            return save ~= nil and save.systems.endless ~= nil and current():_resume_date() == "61일 (무한)"
        end),
        S.call("clear the endless save", function() require("systems.RunSave").clear() end)
    )
end

return SmokePortalScenario

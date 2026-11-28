-- tools/SmokePortalFlow.lua
-- tools/SmokePortalCombat.lua 의 뒷부분 (300줄 제한으로 나눔) — 원정 정산 흐름 · 저장 · 화면:
--   흐름 : 30일차 승리 → 수기 1편 · 연마석 · 골드 → 새벽 정산(결계 유지비) → 길드 상점 또는 31일차 낮 / 60일차 승리 —
--          돌입 순간 봉인진 4/4 → 진엔딩(true_dawn) · 3/4 → 숨은 결말(new_gatekeeper) (돌입 뒤에 점화가 바뀌어도 스냅숏 그대로) /
--          주인공 HP 0 → 패배 (런 종료) / 이미 6편이면 수기 보상 없음
--   저장 : 영업 마감 직전 스냅숏(phase:night_starting)으로 이어하면 원정 낮 · 원정 없이 돌아온다 (소프트락 없음)
--   의뢰 : 보스 토벌 의뢰는 원정 밤(레인 보스 없음)을 기한으로 잡지 않는다
--   화면 : 30일차 낮 예고 띠(보라 균열 픽셀) · 호버 툴팁 · [포탈 돌입] 버튼 문구 / 결투 화면(배경 · 주인공 · 보스 · 예고 장판 ·
--          하단 스킬 바 · HP 바 픽셀) · 아이기스 · 결과 창 (--shots: smoke_portal_notice · arena · aegis · result · skill)

local SmokePortalFlow = {}

local DT = 1 / 60

local function render(name, shots, draw)
    return require("tools.SmokeTraceBattle").kit.render(name, shots, draw)
end

local function any_pixel(data, x, y, radius, test)
    return require("tools.SmokeTraceBattle").kit.any_pixel(data, x, y, radius, test)
end

local function finish_duel(w, won)
    local combat = w.portal
    combat.intro = 0
    if won then
        combat.boss.hp = 1
        combat:strike_boss(50, { source = "attack" })
    else
        combat.hero:_lose(combat.hero.hp + 1)
    end
    combat:update(DT, {})
    return require("systems.PortalExpedition").finish(w)
end

local function check_flow(check, campaign)
    local Endings, TRACE, MasterTrace = require("systems.Endings"), require("data.master_trace"), require("systems.MasterTrace")
    local w = campaign(30)
    local journals, stones, gold = w.master_trace.journals, w.tempering_stones, w.gold
    check(w:start_night() and w.phase == "portal" and w.tribute:is_paid(30), "day 30 pays the D-0 upkeep and enters the portal")
    local rewards = finish_duel(w, true)
    check(rewards.journal == journals + 1 and w.master_trace.journals == journals + 1, "the scout win grants the next journal")
    check(w.tempering_stones == stones + rewards.stones and rewards.stones > 0, "and tempering stones")
    check(w.master_trace.expeditions[30] == "won" and w.portal == nil and w.result == nil, "the expedition is recorded")
    check(w.phase == "shop" or (w.phase == "day" and w.day == 31), "the dawn after the paid upkeep day moves on")
    check(gold + rewards.gold - w.gold >= 0, "the bonus gold arrived on top of the paid fee")
    if w.phase == "shop" then
        w:close_shop()
    end
    check(w.day == 31 and w.phase == "day" and w.combat.active == false, "day 31 morning after the scout expedition")
    w:destroy()

    local full = campaign(30)
    full.master_trace.journals = MasterTrace.JOURNALS
    full:start_night()
    check(finish_duel(full, true).journal == nil, "no journal reward once all six are found")
    full:destroy()

    for _, lit in ipairs({ 4, 3 }) do
        local final = campaign(60, lit)
        check(final.master_trace:lit_count() == lit, "seal array lit " .. lit)
        check(final:start_night() and final.portal.expedition.final and final.master_trace.final_lit == lit, "day 60 snapshots the seals")
        if lit == 4 then
            final.inventory:remove(final.inventory:get("grid", 7))          -- 돌입 뒤에 점화가 꺼져도 스냅숏으로 판정
        end
        finish_duel(final, true)
        check(final.result == "victory", "winning the final duel wins the contract (lit " .. lit .. ")")
        local ending = Endings.decide(final)
        check(ending == (lit == 4 and TRACE.endings.sealed or TRACE.endings.failed), "ending for lit " .. lit .. ": " .. tostring(ending))
        final:destroy()
    end

    local doomed = campaign(30)
    doomed:start_night()
    local days = doomed.stats.days_survived
    finish_duel(doomed, false)
    check(doomed.result == "defeat" and doomed.stats.days_survived == days and doomed.master_trace.expeditions[30] == "lost",
        "the hero falling in the portal ends the run")
    doomed:destroy()
end

local function check_save(check, campaign)
    local RunSave, EventBus, Workshop = require("systems.RunSave"), require("core.EventBus"), require("systems.Workshop")
    local w = campaign(30)
    local snapshot = nil
    local token = EventBus.subscribe("phase:night_starting", function() snapshot = RunSave.snapshot(w) end, { priority = -300 })
    w:start_night()
    EventBus.unsubscribe(token)
    check(snapshot ~= nil and w.phase == "portal", "the pre-portal snapshot is taken at closing time")
    w:destroy()
    local back = RunSave.resume(RunSave.deserialize(RunSave.serialize(snapshot)), Workshop)
    check(back.day == 30 and back.phase == "day" and back.portal == nil and back:can_start_night(),
        "resuming mid-expedition returns to the expedition day, ready to enter again")
    check(back:start_night() and back.phase == "portal", "and the portal opens again")
    back:destroy()

    local QuestRules = require("systems.QuestRules")
    local trace = campaign(28)
    check(QuestRules.boss_day(trace, 28, 2) == nil and QuestRules.boss_day(trace, 24, 2) == 25, "boss hunts skip portal nights")
    trace:destroy()
end

local function check_screens(check, campaign, shots, missing_assets)
    local DayLayoutView, Hud, HoverTooltip, LAYOUT = require("ui.DayLayoutView"), require("ui.Hud"), require("ui.HoverTooltip"),
        require("data.layout")
    local Slots, I18n = require("ui.Slots"), require("systems.I18n")
    local w = campaign(30)
    local input, hud = require("ui.WorkshopInput")(w), Hud()
    Slots.set_mode_provider(function() return "day" end)
    local notice = LAYOUT.portal.notice
    local day = render("smoke_portal_notice.png", shots, function()
        DayLayoutView.draw(w, input, 1.0)
        hud:draw(w, 1.0)
    end)
    check(any_pixel(day, notice.x + notice.w * 0.9, notice.y + 9, 3, function(r, g, b) return b > r and b > g + 0.1 end),
        "the portal notice band is drawn on day 30")
    check(input:button("start_night").label() == I18n.t("portal.button"), "the close button says [Enter the portal]")
    local hover = HoverTooltip(w)
    for _ = 1, 3 do
        hover:update(0.3, { x = notice.x + notice.w / 2, y = notice.y + 8 }, false)
    end
    local title, lines = hover:content()
    check(hover:visible_id() == "portal" and title ~= nil and #lines >= 4, "hovering the band explains tonight's expedition")
    require("tools.SmokeTraceBattle").kit.no_holes(lines, "portal notice")
    input:destroy()
    Slots.set_mode_provider(nil)
    check(w:start_night(), "the portal should open")
    local State = require("states.PortalBattleState")
    local state = State()
    state:enter({ workshop = w })
    for _ = 1, 30 do
        state:update(DT)
    end
    render("smoke_portal_intro.png", shots, function() state:draw() end)
    local combat = state:get_combat()
    combat.intro = 0
    check(state:get_arena():kind() == (missing_assets and "code" or "illustration"), "arena backdrop: " .. state:get_arena():kind())
    state:keypressed("right")                                          -- 방향키 이동 · D = 과부하 각성
    for _ = 1, 40 do
        state:update(DT)
    end
    state:keyreleased("right")
    state:keypressed("d")
    state:mousepressed(640, 400, 1)
    for _ = 1, 4 do
        state:update(DT)
    end
    state:mousereleased(640, 400, 1)
    for _ = 1, 200 do
        state:update(DT)
        if #combat.hazards > 0 and combat.hazards[1].kind ~= "bullet" then break end
    end
    local frame = render("smoke_portal_arena.png", shots, function() state:draw() end)
    check(combat.hero:is_overdrive() and #combat.hazards > 0, "R overdrive is on and a telegraph is on the floor")
    local panel = LAYOUT.portal.hero_panel
    check(any_pixel(frame, panel.x + 20, panel.y + 37, 3, function(r, g, b) return r > 0.6 and g < 0.4 end), "hero HP bar")
    local sx, sy, sw = require("ui.PortalHudView").slot_rect(4)
    check(any_pixel(frame, sx + sw / 2, sy + 2, 3, function(r, g, b) return r + g + b > 0.6 end), "skill bar slot")
    state:exit()
    w:destroy()

    local final = campaign(60, 4)
    final:start_night()
    local boss_state = State()
    boss_state:enter({ workshop = final })
    local fight = boss_state:get_combat()
    fight.intro = 0
    fight.boss:take_damage(fight.boss.max_hp * 0.52, {})
    for _ = 1, 20 do
        boss_state:update(DT)
    end
    check(fight.boss.aegis ~= nil, "the master raises the Rift Aegis below half HP")
    render("smoke_portal_aegis.png", shots, function() boss_state:draw() end)
    fight.boss.hp = 1
    fight:strike_boss(10, { source = "attack" })
    for _ = 1, 90 do
        boss_state:update(DT)
    end
    local result = boss_state:get_result()
    check(result ~= nil and result.outcome == "won" and result.final and result.lit == 4 and final.result == "victory",
        "the result panel reports the final win with 4/4 seals")
    render("smoke_portal_result.png", shots, function() boss_state:draw() end)
    boss_state:exit()
    final:destroy()
end

function SmokePortalFlow.run(check, campaign, shots, missing_assets)
    check_flow(check, campaign)
    check_save(check, campaign)
    check_screens(check, campaign, shots, missing_assets)
end

return SmokePortalFlow

-- tools/SmokeDemo.lua
-- 무료 체험판 검사 (systems/Edition · data/edition.lua — SmokeTest 가 SmokePolishPanel 다음에 실행):
--   ① 본편: 판 구분이 아무것도 막지 않는다 (모든 계약 allows · 해금 규칙 그대로)
--   ② 체험판(--demo · 빌드 -Demo): 견습만 · 브로커/베테랑도 "본편" 잠금(베테랑을 깼어도 악몽은 잠김) · 무한 모드 · 스팀 꺼짐 ·
--      계약서에서 잠긴 카드를 누르면 "본편에서 열리는 계약" · 카드 꼬리표 "본편" · 타이틀 버전 옆 "체험판"
--   ③ 체험판 계약 승리 결과: [심연 무한 모드 이어하기] 없음 · 체험판 완료 줄 + 본편 키워드 · 상점 주소가 있으면 [본편 상점] 버튼
--   ④ 플레이테스트 기록(systems/PlaytestLog): 꺼져 있으면 설치 안 함 · 켜면 session_start · run_start · day · run_end 줄이
--      머리줄과 함께 세이브 폴더 CSV 에 쌓인다 (임시 파일 — 끝나면 지운다)
--   (--shots: smoke_demo_contracts.png · smoke_demo_result.png)

local SmokeDemo = {}

local function check(condition, message)
    if not condition then
        error("SmokeDemo: " .. message, 2)
    end
end

local VICTORY_RP = { total = 30, days = 30, tributes = 2, kills = 0, clear = 0, mult = 1 }

-- fn 동안 Draw.print_text 로 찍힌 글자 목록
local function drawn_text(fn)
    local Draw = require("ui.Draw")
    local seen, original = {}, Draw.print_text
    Draw.print_text = function(text, ...)
        seen[#seen + 1] = tostring(text)
        return original(text, ...)
    end
    local ok, err = pcall(fn)
    Draw.print_text = original
    assert(ok, err)
    return table.concat(seen, "\n")
end

local function check_full_game()
    local Edition, Progress, DIFFICULTIES = require("systems.Edition"), require("systems.Progress"), require("data.difficulties")
    check(not Edition.is_demo() and Edition.endless() and Edition.steam() and Edition.store_url() == nil, "the full game is the default")
    for _, id in ipairs(DIFFICULTIES.order) do
        check(Edition.allows(id), "the full game allows " .. id)
    end
    check(Progress.is_unlocked("broker") and not Progress.is_unlocked("abyss"), "full game unlock rules are unchanged")
end

local function check_demo(shots)
    local Edition, Progress, I18n, K = require("systems.Edition"), require("systems.Progress"), require("systems.I18n"),
        require("tools.SmokeTraceBattle").kit
    Edition.set_demo(true)
    check(Edition.is_demo() and not Edition.endless() and not Edition.steam(), "demo turns off endless mode and Steam")
    check(Progress.is_unlocked("apprentice") and not Progress.is_unlocked("broker") and not Progress.is_unlocked("veteran"),
        "the demo plays the apprentice contract only")
    Progress.import("tutorial_done=1\ncleared=apprentice,veteran\n")
    check(not Progress.is_unlocked("abyss") and Progress.is_veiled("master_trace"), "clearing contracts unlocks nothing new in the demo")
    local screen = require("states.DifficultyState")()
    screen:enter()
    screen:update(4)
    screen:_press_card(2)
    check(screen:get_notice() == I18n.t("edition.full_notice"), "a locked card says it opens in the full game")
    local text = drawn_text(function() K.render("smoke_demo_contracts.png", shots, function() screen:draw() end) end)
    check(text:find(I18n.t("edition.full_only"), 1, true) ~= nil, "locked cards carry the full-game tag")
    screen:exit()
    local title = require("states.TitleState")()
    title:enter()
    title:update(3)
    text = drawn_text(function() K.render(nil, false, function() title:draw() end) end)
    title:exit()
    check(text:find(I18n.t("edition.badge"), 1, true) ~= nil, "the title marks the demo next to the version")
end

local function check_result(shots)
    local EDITION, I18n, K = require("data.edition"), require("systems.I18n"), require("tools.SmokeTraceBattle").kit
    local GameOverState = require("states.GameOverState")
    local result = { reason = "victory", difficulty = "apprentice", day = 30, endless_snapshot = {}, rp = VICTORY_RP }
    local plain = GameOverState()
    plain:enter(result)
    plain:update(2)
    check(plain._endless_button == nil, "the demo victory has no endless button")
    local text = drawn_text(function() K.render(nil, false, function() plain:draw() end) end)
    check(text:find(I18n.t("edition.complete"), 1, true) ~= nil and text:find(I18n.t("edition.features.portal"), 1, true) ~= nil,
        "the demo victory lists what the full game adds")
    local saved = EDITION.store_url
    EDITION.store_url = "https://store.steampowered.com/"
    local store = GameOverState()
    store:enter(result)
    store:update(2)
    EDITION.store_url = saved
    check(store._endless_button ~= nil and store._endless_button:label_text() == I18n.t("edition.store"),
        "a store address shows the store button where the endless button was")
    K.render("smoke_demo_result.png", shots, function() store:draw() end)
    local defeat = GameOverState()
    defeat:enter({ reason = "defeat", difficulty = "apprentice", day = 12, rp = VICTORY_RP })
    defeat:update(2)
    text = drawn_text(function() K.render(nil, false, function() defeat:draw() end) end)
    check(text:find(I18n.t("edition.complete"), 1, true) == nil, "a lost demo run does not say the demo is complete")
end

local function check_playtest_log()
    local PlaytestLog, EventBus = require("systems.PlaytestLog"), require("core.EventBus")
    local file = "smoke_playtest_log.csv"
    check(not PlaytestLog.enabled() and not PlaytestLog.install(), "the playtest log is off by default")
    PlaytestLog.set_file(file)
    PlaytestLog.set_enabled(true)
    local ok, err = pcall(function()
        check(PlaytestLog.install(), "the playtest log installs when enabled")
        EventBus.emit("run:started", { seed = 1, difficulty = "apprentice" })
        EventBus.emit("phase:day_started", { day = 2, income = 0 })
        EventBus.emit("run:ended", { reason = "defeat", day = 2, seed = 1, difficulty = "apprentice" })
        local text = love.filesystem.read(file) or ""
        local lines = {}
        for line in text:gmatch("[^\n]+") do
            lines[#lines + 1] = line
        end
        check(#lines == 5 and lines[1]:find("^session,event,seconds") ~= nil, "a header plus one line per event")
        check(lines[3]:find(",run_start,", 1, true) and lines[3]:find(",apprentice,", 1, true) and lines[5]:find(",defeat$"),
            "lines carry the event, contract, day and detail")
    end)
    PlaytestLog.reset()
    PlaytestLog.set_enabled(false)
    PlaytestLog.set_file("playtest_log.csv")
    love.filesystem.remove(file)
    if not ok then
        error(err, 0)
    end
end

function SmokeDemo.run(log, shots)
    local Progress, Edition = require("systems.Progress"), require("systems.Edition")
    Progress.use_memory_only()
    check_full_game()
    local ok, err = pcall(function()
        check_demo(shots)
        check_result(shots)
    end)
    Edition.set_demo(false)
    Progress.use_memory_only()
    if not ok then
        error(err, 0)
    end
    check_playtest_log()
    log("demo ok (full game unchanged; demo = apprentice only, other contracts tagged full game, no endless or Steam, title badge, "
        .. "victory lists full-game features and swaps the endless button for the store page; playtest log off by default, "
        .. "local CSV lines when on)")
end

return SmokeDemo

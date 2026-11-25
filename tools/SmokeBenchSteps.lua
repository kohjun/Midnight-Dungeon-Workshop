-- tools/SmokeBenchSteps.lua
-- 스모크 스텝 확장 (SmokeSteps.new 가 install 한다): 작업대 몸짓 — UV 렌즈 훑기(sweep_bench) · 세척 브러시 문지르기(scrub) ·
-- 새 아침에 스스로 뜬 창 닫기(dismiss_guild — 해금 안내 · 각성 3택1 · 길드 창).

local SmokeBenchSteps = {}

local SWEEP_STEPS = 9      -- UV 훑기 격자 한 변의 점 수

function SmokeBenchSteps.install(S, step, push_move, press_at)
    local StateManager = require("core.StateManager")
    local TransitionManager = require("ui.TransitionManager")
    local Slots = require("ui.Slots")
    local LAYOUT = require("data.layout")

    function S.sweep_bench(keep_holding)
        local x, y, w, h = Slots.rect("bench", 1)
        local steps = { S.input("begin UV sweep (hold left button)", function()
            S.clear_events()
            push_move(x + 10, y + 10)
            love.event.push("mousepressed", x + 10, y + 10, 1, false, 1)
        end) }
        -- 두 번 훑는다 (두 번째는 거꾸로): 테스트 창 위에서 실제 마우스가 움직이면 같은 이벤트 큐로 들어와
        -- 몇 프레임 포인터를 빼앗을 수 있다 — 한 번 놓친 지점은 두 번째 훑기에서 다시 지나간다
        local points = {}
        for row = 0, SWEEP_STEPS - 1 do
            for col = 0, SWEEP_STEPS - 1 do
                points[#points + 1] = {
                    math.floor(x + 10 + col * (w - 20) / (SWEEP_STEPS - 1)),
                    math.floor(y + 10 + row * (h - 20) / (SWEEP_STEPS - 1)),
                }
            end
        end
        for pass = 1, 2 do
            for i = 1, #points do
                local point = points[pass == 1 and i or (#points + 1 - i)]
                steps[#steps + 1] = S.move(point[1], point[2])
            end
        end
        local last = points[1]
        if not keep_holding then
            steps[#steps + 1] = S.release(last[1], last[2])
        end
        return steps
    end

    -- 브러시로 작업대 문지르기: 누르기 → 지그재그 moves 번 → (release 가 true 면) 놓기
    function S.scrub(moves, press, release)
        local cx, cy = Slots.center("bench", 1)
        local steps = {}
        if press then
            steps[#steps + 1] = S.input("brush down", function()
                S.clear_events()
                push_move(cx, cy)
                love.event.push("mousepressed", cx, cy, 1, false, 1)
            end)
        end
        for i = 1, moves do
            local dx = (i % 2 == 0) and -60 or 60
            steps[#steps + 1] = S.move(cx + dx, cy - 50 + (i % 5) * 25)
        end
        if release then
            steps[#steps + 1] = S.call("brush up", function()
                love.event.push("mousereleased", cx, cy, 1, false, 1)
            end)
        end
        return steps
    end


    -- 새 아침: 길드 창이 스스로 열렸으면(ui/MorningGuild) ESC 로 닫는다 — 갱신일 창(잠김)은 첫 카드를 수락한 뒤. 안 열리면 지나간다
    function S.dismiss_guild()        -- 해금 안내 · 각성 창이 먼저 뜨면 닫고, 길드 창이 뜨면 닫는다
        local waited = 0
        return step("close the auto-opened guild window (if any)", function()
            if TransitionManager.is_active() then
                return false
            end
            local state = StateManager.current()
            local menu = state.get_menu and state:get_menu()
            if menu ~= nil and menu.kind == "unlock" then        -- 점진적 해금 안내 (엘리나 · 과부하 레버): [알겠습니다]
                local r = menu:confirm_rect()
                press_at(r.x + r.w / 2, r.y + r.h / 2)
                waited = 0
                return false
            elseif menu ~= nil and (menu.kind == "awaken" or menu.kind == "evolution") then   -- 각성 3택1 · 3성 분기: 첫 카드
                love.event.push("keypressed", "1", "1", false)
                love.event.push("keyreleased", "1", "1")
                waited = 0
                return false
            elseif menu ~= nil and menu.kind == "buyer" then      -- 돌발 용사 매입 제안: 거절 (Esc)
                love.event.push("keypressed", "escape", "escape", false)
                love.event.push("keyreleased", "escape", "escape")
                waited = 0
                return false
            end
            if menu ~= nil and menu.kind == "guild" then
                if menu.locked ~= nil and menu:locked() then
                    local r = menu:tab_view():accept_rect(1)
                    press_at(r.x + r.w / 2, r.y + r.h / 2)
                    return false
                end
                love.event.push("keypressed", "escape", "escape", false)
                love.event.push("keyreleased", "escape", "escape")
                return true
            end
            waited = waited + 1
            return waited > 20
        end, 6)
    end
end

return SmokeBenchSteps

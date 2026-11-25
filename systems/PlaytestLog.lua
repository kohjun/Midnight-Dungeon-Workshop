-- systems/PlaytestLog.lua
-- 플레이테스트 기록 (켜져 있을 때만 — data/edition.lua 의 playtest_log · 개발 실행 --playtest · 빌드 -Playtest).
-- 세이브 폴더의 playtest_log.csv 에 한 줄씩 덧붙인다 — 네트워크로 보내지 않는다(테스터가 파일을 직접 보낸다), 이름 · 경로 같은
-- 개인 정보는 쓰지 않는다. 체험판 플레이타임 중앙값 · 며칠까지 가는지 · 어디서 끝나는지를 사람이 모아 본다.
--   열: session(이번 실행 번호) · event(session_start · run_start · day · run_end · session_end) · seconds(실행 뒤 실제 초) ·
--       contract · day · detail(run_end = 끝난 이유, day = 그 런의 실제 분)
--   PlaytestLog.install() — 타이틀이 처음 뜰 때 한 번 (꺼져 있으면 아무것도 안 한다) · PlaytestLog.set_file(name) — 스모크 테스트

local EventBus = require("core.EventBus")
local StateManager = require("core.StateManager")
local EDITION = require("data.edition")

local PlaytestLog = {}

local HEADER = "session,event,seconds,contract,day,detail\n"
local _file = "playtest_log.csv"
local _installed, _session, _start, _run_start, _contract = false, nil, 0, nil, "-"

function PlaytestLog.enabled()
    return EDITION.playtest_log == true
end

function PlaytestLog.set_enabled(on)
    EDITION.playtest_log = on and true or false
end

function PlaytestLog.set_file(name)
    _file = name
end

local function write(event, day, detail)
    local line = string.format("%s,%s,%.0f,%s,%s,%s\n", _session, event, love.timer.getTime() - _start, _contract,
        tostring(day or "-"), tostring(detail or "-"))
    if love.filesystem.getInfo(_file) == nil then
        love.filesystem.write(_file, HEADER .. line)
    else
        love.filesystem.append(_file, line)
    end
end
PlaytestLog.write = write

function PlaytestLog.install()
    if _installed or not PlaytestLog.enabled() then
        return false
    end
    _installed, _start = true, love.timer.getTime()
    _session = tostring(os.time())                  -- 실행마다 다른 번호 (시각 — 사람을 가리키지 않는다)
    write("session_start")
    local owner = PlaytestLog
    EventBus.subscribe("run:started", function(p)
        _contract, _run_start = p.difficulty or "-", love.timer.getTime()
        write("run_start", 1)
    end, { owner = owner, priority = -200 })
    EventBus.subscribe("phase:day_started", function(p)
        write("day", p.day, string.format("%.1f", (love.timer.getTime() - (_run_start or _start)) / 60))
    end, { owner = owner, priority = -200 })
    EventBus.subscribe("run:ended", function(p)
        write("run_end", p.day, p.reason)
        _run_start = nil
    end, { owner = owner, priority = -200 })
    StateManager.add_service({ update = function() end, quit = function()
        if _installed then
            write("session_end")
        end
    end })
    return true
end

-- 스모크 테스트용: 설치 상태를 되돌린다 (구독 해제)
function PlaytestLog.reset()
    EventBus.unsubscribe_owner(PlaytestLog)
    _installed, _run_start, _contract = false, nil, "-"
end

return PlaytestLog

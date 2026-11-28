-- main.lua
-- LÖVE 진입점. 모든 콜백을 core/StateManager 에 위임만 한다. 게임 로직 금지.

require("lib.strict").enable()
-- 사람이 --tune 으로 고른 값(data/tune_overrides.lua)을 어떤 모듈보다 먼저 data 표에 덮어쓴다 (비어 있으면 아무것도 하지 않는다)
require("systems.TuneOverrides").apply()
-- `--smoke-test` 플래그가 있을 때만 동작. 배포 빌드(tools/build_windows.ps1)에는 tools/ 가 없으므로 있을 때만 부른다
if love.filesystem.getInfo("tools/SmokeTest.lua") ~= nil then require("tools.SmokeTest").install_if_requested(arg) end

local StateManager = require("core.StateManager")

local INITIAL_STATE = "TitleState"   -- 인트로는 난이도 계약 뒤에 나온다 (DifficultyState → IntroState)

-- StateManager.dispatch 로 그대로 전달하는 LÖVE 콜백
local FORWARDED_CALLBACKS = {
    "keypressed", "keyreleased", "textinput", "textedited",
    "mousepressed", "mousereleased", "mousemoved", "wheelmoved",
    "gamepadpressed", "gamepadreleased",
    "resize", "focus", "mousefocus",
}

function love.load()
    require("ui.PostFx").install()     -- 화면 후처리(lib/moonshine)를 StateManager 의 그리기 · resize 에 건다 (실패하면 원본 그대로)
    StateManager.init(INITIAL_STATE)
end

function love.update(dt)
    StateManager.update(dt)
end

function love.draw()
    StateManager.draw()
end

-- true 를 반환하면 종료가 취소된다
function love.quit()
    return StateManager.quit()
end

for _, name in ipairs(FORWARDED_CALLBACKS) do
    love[name] = function(...)
        return StateManager.dispatch(name, ...)
    end
end

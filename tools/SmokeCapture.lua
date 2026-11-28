-- tools/SmokeCapture.lua
-- 트레일러 촬영 장면(tools/DevCapture — love . --capture day|night|forge) 검사 (SmokeTest 가 SmokeSfxDrafts 다음에 실행):
--   인자(--capture forge · 장면 없으면 day · 모르는 장면도 day) · 장면마다 5x5 진열장이 열리고 무기로 찬다 ·
--   day = 작업대에 등급 위조 유물(방어구 아님) · forge = 용광로의 +9 전설 화염 검이 강화 한 번에 +10 불멸 · night = 실효 25일 무렵

local SmokeCapture = {}

local function check(condition, message)
    if not condition then
        error("SmokeCapture: " .. message, 2)
    end
end

function SmokeCapture.run(log)
    local DevCapture, Workshop = require("tools.DevCapture"), require("systems.Workshop")
    check(DevCapture.parse({ "--capture", "forge" }) == "forge" and DevCapture.parse({ "--capture" }) == "day"
        and DevCapture.parse({ "--capture", "nope" }) == "day" and DevCapture.parse({}) == nil, "--capture arguments")
    for _, scene in ipairs({ "day", "night", "forge" }) do
        local w = Workshop({ difficulty = "broker", starter = true })
        DevCapture.prepare(w, scene)
        check(w.upgrades:next_level("conduit") == nil and w.inventory:count("grid") >= 20, scene .. ": a full 5x5 showcase")
        if scene == "day" then
            local item = w.appraisal:bench_item()
            check(item ~= nil and item.claimed_grade ~= item.grade and not item:is_armor(), "day: a forged relic waits on the bench")
        elseif scene == "forge" then
            check(w.forge:start(), "forge: the +10 attempt starts")
            while w.forge.forging ~= nil do
                w:update(0.1)
            end
            local item = w.inventory:get("furnace", 1)
            check(item ~= nil and item.level == 10 and item:is_immortal(), "forge: the jackpot always lands")
        else
            check(w.day == 25, "night: the late-wave day")
        end
        w:destroy()
    end
    log("capture scenes ok (day forged relic, night full showcase, forge +10 jackpot)")
end

return SmokeCapture

-- ui/NightButtons.lua
-- 밤 화면 전용 버튼 정의 (ui/WorkshopButtons 목록 끝에 붙는다 — { id, label (fn), opts }, 좌표는 data/layout.lua 의 buttons[id]):
--   배속 칸 [x1 | x2 | x3] (숨은 버튼 — 그림은 ui/SpeedToggle, 값은 Settings 의 night_speed) · Tab 순환 · 과부하 레버(숨은 버튼 —
--   그림은 ui/OverclockLever) · [피해] 실시간 딜미터 토글 (G — input.meter_open, 판은 ui/DamageMeterView).

local I18n = require("systems.I18n")
local Settings = require("systems.Settings")
local CONTROLS = require("data.controls")

local NightButtons = {}

local HINTS = CONTROLS.hints

local function speed_segment(w, i)
    return { "speed_" .. i, function() return I18n.t("buttons.speed_" .. i) end, {
        hidden = true, visible = function() return w.phase == "night" end,
        active = function() return Settings.get("night_speed") == i end,
        on_click = function() Settings.set("night_speed", i) end,
    } }
end

function NightButtons.build(input, w)
    local function night()
        return w.phase == "night"
    end
    return {
        speed_segment(w, 1), speed_segment(w, 2), speed_segment(w, 3),
        { "speed", "", {                    -- Tab: x1 → x2 → x3 → x1 (숨은 버튼 — 칸 버튼이 먼저 클릭을 받는다)
            hidden = true, key_hint = HINTS.speed, visible = night,
            on_click = function() Settings.set("night_speed", Settings.get("night_speed") % 3 + 1) end,
        } },
        { "overclock", "", {
            hidden = true, key_hint = HINTS.overclock, visible = night,
            enabled = function() return w.phase == "night" and w.result == nil end,
            on_click = function() w:set_overclock(not w.combat.overclock) end,
            disabled_message = function() return I18n.t("disabled.overclock_night_only") end,
        } },
        { "meter", function() return I18n.t("meter.button") end, {     -- [막대 그래프 · 피해] — 밤 실시간 딜미터
            icon = "chart", text = "button_small", key_hint = HINTS.meter, visible = night,
            active = function() return input.meter_open end,
            on_click = function() input.meter_open = night() and not input.meter_open end,
        } },
    }
end

return NightButtons

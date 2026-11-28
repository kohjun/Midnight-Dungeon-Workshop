-- ui/IntroSkipHint.lua
-- 인트로 오른쪽 위 건너뛰기 안내 (states/IntroState 가 그리고 클릭을 판정한다 — 규칙 없음, 위치 data/layout.lua 의 intro_skip —
-- 위 검은 띠 가운데 높이). 건너뛰기 입력은 Esc (IntroState) — 클릭 · Space 는 다음 비트로 계속.
--   배경 상자 · 테두리 없이 흰 글씨 한 줄("ESC로 건너뛰기")만 사인파 알파(alpha_min ~ alpha_max)로 은은하게 깜빡이고,
--   아주 얇은 1px 어두운 그림자로 배경 그림의 밝기와 무관하게 또렷이 읽힌다. 글자에 포인터를 올리면 가장 밝게 멈추고 hover 커서,
--   글자 영역(여백 pad 포함)을 클릭해도 건너뛴다.

local I18n = require("systems.I18n")
local Draw = require("ui.Draw")
local CursorManager = require("ui.CursorManager")
local LAYOUT = require("data.layout")

local IntroSkipHint = {}

local SPEC = LAYOUT.intro_skip
local WHITE, SHADOW = { 1, 1, 1 }, { 0, 0, 0 }

local function font()
    return Draw.font(SPEC.font)
end

-- 클릭 판정 상자 { x, y, w, h } (글자 + 여백 pad, 오른쪽 끝 = SPEC.right, 세로 가운데 = SPEC.cy)
function IntroSkipHint.hit_rect()
    local text = I18n.t("intro.skip")
    local w, h = font():getWidth(text), font():getHeight()
    return { x = SPEC.right - w - SPEC.pad, y = SPEC.cy - h / 2 - SPEC.pad, w = w + SPEC.pad * 2, h = h + SPEC.pad * 2 }
end

function IntroSkipHint.contains(x, y)
    local r = IntroSkipHint.hit_rect()
    return x >= r.x and x <= r.x + r.w and y >= r.y and y <= r.y + r.h
end

-- 지금 알파 (포인터가 올라가 있으면 가장 밝게)
function IntroSkipHint.alpha(time, hovered)
    if hovered then
        return SPEC.alpha_max
    end
    local wave = 0.5 + 0.5 * math.sin(time * SPEC.blink_speed)
    return SPEC.alpha_min + (SPEC.alpha_max - SPEC.alpha_min) * wave
end

function IntroSkipHint.update(pointer)
    if IntroSkipHint.contains(pointer.x, pointer.y) then
        CursorManager.request("hover", 1)
    end
end

function IntroSkipHint.draw(time, pointer)
    local text = I18n.t("intro.skip")
    local r = IntroSkipHint.hit_rect()
    local x, y, w = r.x + SPEC.pad, r.y + SPEC.pad, r.w - SPEC.pad * 2
    local alpha = IntroSkipHint.alpha(time, pointer ~= nil and IntroSkipHint.contains(pointer.x, pointer.y))
    Draw.text(text, x + 1, y + 1, w + 2, "left", SPEC.font, SHADOW, alpha * 0.85)      -- 1px 그림자
    Draw.text(text, x, y, w + 2, "left", SPEC.font, WHITE, alpha)
end

return IntroSkipHint

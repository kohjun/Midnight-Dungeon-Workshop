-- ui/SpeedToggle.lua
-- 밤 전투 배속 세그먼트 버튼 [x1 | x2 | x3] (ui/NightLayoutView 가 레인 오른쪽 위에 그린다 — 누르기는 ui/WorkshopButtons 의
-- 숨은 버튼 speed_1 · speed_2 · speed_3, Tab 순환은 숨은 버튼 speed). 규칙 계산 없음 — 값은 Settings 의 night_speed.
--   어두운 철판 틀 + 황동 테두리 · 칸 사이 황동 구분선. 지금 배속 칸 = 황금 테두리 + 따뜻한 호박색 안쪽 하이라이트 + 금빛 글자,
--   나머지 칸 = 양피지빛 흐린 글자 (호버하면 살짝 밝아진다). 틀 바로 왼쪽에 Tab 단축키 칩.

local Settings = require("systems.Settings")
local I18n = require("systems.I18n")
local Draw = require("ui.Draw")
local ButtonDecor = require("ui.ButtonDecor")
local LAYOUT = require("data.layout")
local CONTROLS = require("data.controls")
local UI = require("data.ui")

local SpeedToggle = {}

local LG = love.graphics
local C = UI.color
local IRON, RIM, BRASS, GOLD = { 0.11, 0.10, 0.12 }, { 0.20, 0.18, 0.20 }, { 0.62, 0.48, 0.26 }, { 1.0, 0.82, 0.38 }
local PARCHMENT = { 0.78, 0.72, 0.60 }
local CORNER = 6

-- i 번째 칸 상자 (data/layout.lua 의 buttons.speed_<i>)
function SpeedToggle.segment_rect(i)
    return LAYOUT.buttons["speed_" .. i]
end

local function hover(input, i)
    local button = input and input:button("speed_" .. i)
    return button and button._anim and button._anim.hover or 0
end

function SpeedToggle.draw(input, time)
    local group = LAYOUT.buttons.speed
    local current = Settings.get("night_speed")
    Draw.set_color({ 0, 0, 0 }, 0.45)
    LG.rectangle("fill", group.x + 1, group.y + 3, group.w, group.h, CORNER, CORNER)
    Draw.set_color(IRON)
    LG.rectangle("fill", group.x, group.y, group.w, group.h, CORNER, CORNER)
    Draw.set_color(RIM)
    LG.rectangle("fill", group.x + 2, group.y + 2, group.w - 4, group.h * 0.42, CORNER - 2, CORNER - 2)
    for i = 1, 3 do
        local r = SpeedToggle.segment_rect(i)
        local active = i == current
        if active then                                           -- 따뜻한 안쪽 하이라이트 + 황금 테두리
            Draw.set_color({ 0.46, 0.26, 0.08 })
            LG.rectangle("fill", r.x + 2, r.y + 2, r.w - 4, r.h - 4, 4, 4)
            Draw.glow(r.x + r.w / 2, r.y + r.h / 2, r.w * 0.55, GOLD, 0.35 + 0.08 * math.sin(time * 3))
            Draw.set_color(GOLD)
            LG.setLineWidth(2)
            LG.rectangle("line", r.x + 1.5, r.y + 1.5, r.w - 3, r.h - 3, 4, 4)
        elseif hover(input, i) > 0.01 then
            Draw.set_color({ 1, 1, 1 }, 0.08 * hover(input, i))
            LG.rectangle("fill", r.x + 2, r.y + 2, r.w - 4, r.h - 4, 4, 4)
        end
        if i > 1 then                                            -- 칸 사이 황동 구분선
            Draw.set_color(BRASS, 0.7)
            LG.setLineWidth(1)
            LG.line(r.x, r.y + 5, r.x, r.y + r.h - 5)
        end
        local label = I18n.t("buttons.speed_" .. i)
        local font = Draw.font("button")
        Draw.label_text(label, r.x, r.y + (r.h - font:getHeight()) / 2, r.w, "center", "button",
            active and GOLD or Draw.lerp_color(PARCHMENT, C.text, hover(input, i)))
    end
    Draw.set_color(BRASS)
    LG.setLineWidth(1.5)
    LG.rectangle("line", group.x + 0.5, group.y + 0.5, group.w - 1, group.h - 1, CORNER, CORNER)
    local hint = CONTROLS.hints.speed                              -- Tab 단축키 칩: 틀 바로 왼쪽
    local width = ButtonDecor.hint_width(hint)
    LG.push()
    LG.translate(group.x - width / 2 - 6, group.y + group.h / 2)
    ButtonDecor.key_hint(hint, { w = width + ButtonDecor.HINT_INSET * 2, h = group.h }, true, true)
    LG.pop()
end

return SpeedToggle

-- ui/DawnBar.lua
-- 밤 레인 위쪽 새벽 진행 막대 (ui/LaneView 가 그린다 — 규칙 계산 없음, 시간 · 눈금은 systems/Combat 의 duration · wave_marks).
--   어두운 철제 · 석조 틀 안에 밤(남색 · 보라)에서 새벽 여명(호박 · 금빛)으로 물드는 게이지. 왼쪽 끝 초승달 · 오른쪽 끝 떠오르는 해
--   (코드 벡터). 2~4단 웨이브가 시작되는 시각마다 눈금 — 지나간 눈금은 금빛, 다음 눈금은 맥동한다.
--   아래 줄: 왼쪽 "새벽까지 N초" · 가운데 "위협도 N%"(날마다 강해지는 마물 — combat.threat) · 오른쪽 "다음 큰 웨이브 N초"
--   (없으면 "마지막 공세"). 새벽이 지났는데 몬스터가 남았으면 소탕 시간 —
--   게이지가 붉게 맥동하고 남은 몬스터 수를 보여 준다.

local I18n = require("systems.I18n")
local Draw = require("ui.Draw")
local UiSkin = require("ui.UiSkin")
local LAYOUT = require("data.layout")
local UI = require("data.ui")

local DawnBar = {}

local LG = love.graphics
local C = UI.color
local SIZE = UI.font_size
local NIGHT = LAYOUT.night
local STOPS = { { 0.18, 0.16, 0.44 }, { 0.42, 0.24, 0.62 }, { 0.92, 0.52, 0.30 }, { 1.0, 0.82, 0.42 } }
local IRON, RIM, BRASS = { 0.10, 0.09, 0.11 }, { 0.32, 0.30, 0.33 }, { 0.78, 0.62, 0.34 }
local SEGMENTS = 40
local ICON = 11

-- 막대 상자 (게이지 x, y, w, h) — 방벽(공방 건물) 오른쪽부터 배속 토글 앞까지
function DawnBar.rect()
    local lane = NIGHT.lane
    local x = NIGHT.wall.x + NIGHT.wall.w + 14 + ICON * 2 + 6
    local right = LAYOUT.buttons.speed.x - 52 - ICON * 2 - 6     -- 배속 토글 왼쪽의 Tab 칩 자리를 비운다
    return x, lane.y + 10, right - x, 9
end

local function gradient(k)
    local scaled = math.max(0, math.min(1, k)) * (#STOPS - 1)
    local i = math.min(#STOPS - 2, math.floor(scaled))
    return Draw.lerp_color(STOPS[i + 1], STOPS[i + 2], scaled - i)
end

local function moon(x, y)
    Draw.glow(x, y, ICON * 1.8, { 0.62, 0.58, 1.0 }, 0.35)
    Draw.set_color({ 0.88, 0.86, 1.0 })
    LG.circle("fill", x, y, ICON * 0.8, 20)
    Draw.set_color(IRON)
    LG.circle("fill", x + ICON * 0.38, y - ICON * 0.2, ICON * 0.68, 20)
end

local function sun(x, y, k, time)
    local glow = 0.25 + 0.55 * k
    Draw.glow(x, y, ICON * 2.2, { 1.0, 0.75, 0.32 }, glow)
    Draw.set_color({ 1.0, 0.78, 0.36 }, 0.5 + 0.5 * k)
    LG.setLineWidth(2)
    for i = 0, 7 do
        local a = i / 8 * math.pi * 2 + time * 0.4
        LG.line(x + math.cos(a) * ICON * 0.75, y + math.sin(a) * ICON * 0.75, x + math.cos(a) * ICON * 1.15, y + math.sin(a) * ICON * 1.15)
    end
    LG.circle("fill", x, y, ICON * 0.55, 18)
end

-- 지금 시각 다음에 오는 웨이브 눈금 (없으면 nil)
function DawnBar.next_mark(combat)
    for _, mark in ipairs(combat.wave_marks or {}) do
        if mark > combat.elapsed then
            return mark
        end
    end
    return nil
end

function DawnBar.draw(combat, time)
    local x, y, w, h = DawnBar.rect()
    local duration = math.max(1, combat.duration)
    local progress = math.min(1, combat.elapsed / duration)
    local overtime = combat:in_overtime()
    local framed = UiSkin.gauge_track(x, y, w, h)                       -- 원화 게이지 틀 (채움 뒤에 덮는다)
    if not framed and not UiSkin.draw("bar_frame", x - 4, y - 4, w + 8, h + 8) then     -- 철제 틀 (assets/ui 스킨이 없을 때)
        Draw.panel(x - 4, y - 4, w + 8, h + 8, IRON, RIM, 4)
        Draw.set_color({ 0.05, 0.04, 0.07 })
        LG.rectangle("fill", x, y, w, h)
    end
    local filled = overtime and SEGMENTS or math.floor(SEGMENTS * progress + 0.5)
    for i = 0, filled - 1 do
        local color = gradient(i / (SEGMENTS - 1))
        if overtime then
            color = Draw.lerp_color(C.danger, { 1, 0.85, 0.7 }, 0.3 + 0.3 * math.sin(time * 6))
        end
        Draw.set_color(color)
        LG.rectangle("fill", x + w * i / SEGMENTS, y, w / SEGMENTS + 0.5, h)
    end
    if framed then
        UiSkin.gauge_frame(x, y, w, h)
    end
    local upcoming = DawnBar.next_mark(combat)
    for _, mark in ipairs(combat.wave_marks or {}) do                -- 웨이브 눈금: 지나감 = 금빛, 다음 = 맥동
        local mx = x + w * math.min(1, mark / duration)
        local passed = mark <= combat.elapsed
        local pulse = mark == upcoming and (0.6 + 0.4 * math.sin(time * 7)) or 1
        Draw.set_color(passed and BRASS or C.text, passed and 0.95 or pulse)
        LG.rectangle("fill", mx - 1.5, y - 5, 3, h + 10)
        LG.polygon("fill", mx - 5, y - 8, mx + 5, y - 8, mx, y - 2)
    end
    if not framed then
        Draw.set_color(BRASS, 0.8)
        LG.setLineWidth(1)
        LG.rectangle("line", x - 0.5, y - 0.5, w + 1, h + 1)
    end
    moon(x - ICON - 6, y + h / 2)
    sun(x + w + ICON + 6, y + h / 2, progress, time)
    local label_y = y + h + 4
    local label = overtime and I18n.t("lane.overtime", { count = combat:alive_count() })
        or I18n.t("lane.dawn_in", { seconds = math.ceil(combat:time_left()) })
    Draw.label_text(label, x, label_y, w * 0.55, "left", SIZE.tiny, overtime and C.danger or C.text)
    if combat.threat ~= nil then                                         -- 가운데: 오늘 밤 마물 위협도 (날마다 오른다)
        Draw.label_text(I18n.t("lane.threat", { percent = combat.threat.percent }), x + w * 0.3, label_y, w * 0.4, "center", SIZE.tiny,
            { 1.0, 0.55, 0.42 })
    end
    if not overtime then
        local wave = upcoming and I18n.t("lane.next_wave", { seconds = math.ceil(upcoming - combat.elapsed) }) or I18n.t("lane.last_assault")
        Draw.label_text(wave, x + w * 0.45, label_y, w * 0.55, "right", SIZE.tiny, upcoming and C.text_dim or C.danger)
    end
end

return DawnBar

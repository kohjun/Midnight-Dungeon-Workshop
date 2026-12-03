-- ui/HudStatus.lua
-- 상단 HUD 왼쪽 상태 칩 (좌표 data/layout.lua 의 hud, ui/Hud 가 부른다) — 글자 라벨 없이 칠한 원화 아이콘 + 숫자.
-- 아이콘은 메뉴 버튼(길드 · 의뢰 · 도감 · 공방 개조)과 같은 결의 원화(icon_calendar · icon_ward · icon_tribute · icon_gold ·
-- icon_stone — data/art.lua 의 ui_props, 달력 · 결계 유지비는 tools/generate_hud_icons.py)이고, 파일이 없으면 코드 심볼(ui/HudSymbols).
-- 정식 이름 · 뜻 · 안내는 칩에 포인터를 올리면 뜨는 호버 툴팁(ui/HoverTooltip, 로케일 hover.*)이 맡는다. 규칙 계산 없음.
--   badge   : 상단 정중앙 시계 — [달력] 27 / 60 · [해/달] 낮 · 밤을 한 줄에 크게 (낮 호박색 / 밤 보라 / 소탕 중 붉은 칩). 일수만
--             쓴다 — 계절 · 포탈 간섭 · 손님 호출 비용 · 새벽 타이머는 HUD 에 없다 (새벽 정산창 · 토스트 · 손님 호출 버튼 · 새벽 막대)
--   ward    : [방패] 100% + 오른쪽 석조 게이지 한 줄 (피격 시 붉은 테두리)
--   tribute : [밀랍 인장] D-8 + 오른쪽 금액 한 줄 (보유 골드가 모자라면 붉게 맥동, D-0 낮 미납이면 금빛 맥동 — 옆 [유지비 납부]
--             는 ui/TributeButtons) · 낸 날은 다음 징수일을 가리키고, 계약 안에 남은 징수가 없으면 초록 체크
--   purse   : [금화] 골드 · [숫돌] 연마석 (획득 시 튀어 오름, 새벽 정산 카운트업 반짝임)
-- UV 배터리 · 정화수는 HUD 가 아니라 작업대 도구 선반의 타일 게이지(ui/WorkbenchView)에 보인다.

local I18n = require("systems.I18n")
local Draw = require("ui.Draw")
local Lettering = require("ui.Lettering")
local CalendarText = require("ui.CalendarText")
local HudSymbols = require("ui.HudSymbols")
local SpriteBank = require("ui.SpriteBank")
local UiSheen = require("ui.UiSheen")
local LAYOUT = require("data.layout")
local UI = require("data.ui")

local HudStatus = {}

-- 결계 유지비 D-1 / D-Day 경고 문구: text, 부족(골드가 모자람) 여부 — 경고할 날이 아니면 nil (ui/Hud 띠 · ui/PortalNotice 툴팁)
function HudStatus.tribute_warning(workshop)
    local warning = workshop.tribute:warning(workshop.day)
    if warning == nil then
        return nil
    end
    local short = warning.shortfall > 0
    local when = warning.days_left == 0 and I18n.t("hud.warning_tonight")
        or I18n.t("hud.warning_days", { days = warning.days_left, date = CalendarText.date(warning.due) })
    local status = short and I18n.t("hud.warning_short", { shortfall = warning.shortfall }) or I18n.t("hud.warning_ready")
    return I18n.t("hud.warning", { when = when, amount = warning.amount, gold = workshop.gold, status = status }), short
end

local C = UI.color
local Z = LAYOUT.hud
local LG = love.graphics
local INK = { 0.03, 0.02, 0.02 }
local BRASS = { 0.78, 0.60, 0.30 }
local CARD_FILL = { 0.085, 0.07, 0.065 }
local STONE = { 0.17, 0.15, 0.15 }
local TONES = {
    day = { fill = { 0.27, 0.17, 0.07 }, edge = { 0.98, 0.72, 0.30 }, text = { 1.0, 0.84, 0.50 } },
    night = { fill = { 0.18, 0.08, 0.24 }, edge = { 0.74, 0.44, 0.96 }, text = { 0.88, 0.74, 1.0 } },
    overtime = { fill = { 0.28, 0.06, 0.09 }, edge = C.danger, text = { 1.0, 0.66, 0.60 } },
}
-- 숫자 글꼴: 칸에 맞는 가장 큰 크기
HudStatus.FIT_NUM = { "value_small", { role = "ui", size = 15 }, { role = "ui", size = 14 }, { role = "ui", size = 13 } }
local FIT_NUM = HudStatus.FIT_NUM
local FIT_SUB = { "label", { role = "ui", size = 12 }, { role = "ui", size = 11 } }
local SYMBOL = 26              -- 칩 왼쪽 심볼 크기
local ART_SCALE = 1.32         -- 원화 아이콘은 코드 심볼보다 조금 크게 (여백 · 먹선 몫)
-- 코드 심볼 → 원화 아이콘
local ART = { calendar = "icon_calendar", ward = "icon_ward", seal = "icon_tribute", coin = "icon_gold", whetstone = "icon_stone" }

-- 원화가 있으면 원화, 없으면 코드 심볼
local UiArt = require("ui.UiArt")

local function symbol(name, cx, cy, size, time)
    local image = ART[name] and SpriteBank.image(ART[name])
    if image ~= nil then
        SpriteBank.draw_fit(image, cx, cy, size * ART_SCALE)
    else
        HudSymbols.draw(name, cx, cy, size, time)
    end
end
HudStatus.symbol = symbol       -- 용광로 비용 칩(ui/FurnaceView)도 상단 HUD 와 같은 금화 · 연마석 그림을 쓴다

-- 칩 바탕: 먹 외곽선 + 어두운 바탕 + 황동 안쪽 선 (border = 경고 색 테두리)
local function card(r, fill, border, border_alpha, art)
    if UiArt.nine(art or "hud_chip", r.x - 2, r.y - 2, r.w + 4, r.h + 4) then     -- 원화 틀 (경고 · 낮/밤 색 선만 그 위에)
        if border ~= nil then
            Draw.set_color(border, border_alpha or 0.55)
            LG.setLineWidth(2)
            LG.rectangle("line", r.x + 1.5, r.y + 1.5, r.w - 3, r.h - 3, 5, 5)
        end
        return
    end
    LG.setColor(0, 0, 0, 0.4)
    LG.rectangle("fill", r.x + 1, r.y + 3, r.w, r.h, 7, 7)
    Draw.set_color(INK)
    LG.rectangle("fill", r.x - 2, r.y - 2, r.w + 4, r.h + 4, 8, 8)
    Draw.set_color(fill or CARD_FILL)
    LG.rectangle("fill", r.x, r.y, r.w, r.h, 6, 6)
    Draw.set_color({ 1, 1, 1 }, 0.06)
    LG.rectangle("fill", r.x + 2, r.y + 2, r.w - 4, r.h * 0.42, 5, 5)
    Draw.set_color(border or BRASS, border_alpha or 0.55)
    LG.setLineWidth(border and 2 or 1)
    LG.rectangle("line", r.x + 1.5, r.y + 1.5, r.w - 3, r.h - 3, 5, 5)
end

local function fitted(text, x, y, w, align, sizes, color, alpha)
    Draw.label_text(text, x, y, w, align, Draw.fit_size(text, w, sizes), color, alpha)
end

-- 상단 정중앙 시계: [달력] 일수 / 총 일수 · [해/달] 낮 · 밤 — 한 줄, 칸에 맞는 가장 큰 글자
local CLOCK_SIZES = { 28, 26, 24, 22, 20 }
local CLOCK_ICON = 34
local LETTER = { day = "gold", night = "silver", overtime = "blood" }
function HudStatus.badge(workshop)
    local r = Z.badge
    local night = workshop.phase == "night"
    local tone_id = night and (workshop.combat:in_overtime() and "overtime" or "night") or "day"
    local tone = TONES[tone_id]
    card(r, tone.fill, tone.edge, 0.95, "hud_clock")
    local day_text = workshop.endless ~= nil and I18n.t("endless.hud_day", { day = workshop.day })      -- 심연 무한 모드: "61일 (무한)"
        or string.format("%d / %d", workshop.day, workshop.max_days)
    local phase_text = I18n.t(night and "hud.night_word" or "hud.day_word")
    local spec, day_w, phase_w, total
    for _, size in ipairs(CLOCK_SIZES) do
        spec = { role = "ui", size = size }
        local font = Draw.font(spec)
        day_w, phase_w = font:getWidth(day_text), font:getWidth(phase_text)
        total = CLOCK_ICON + 8 + day_w + 22 + CLOCK_ICON - 4 + 6 + phase_w
        if total <= r.w - 20 then
            break
        end
    end
    local font = Draw.font(spec)
    local x, cy = r.x + (r.w - total) / 2, r.y + r.h / 2
    symbol("calendar", x + CLOCK_ICON / 2, cy, CLOCK_ICON)
    x = x + CLOCK_ICON + 8
    Lettering.draw(day_text, x, cy - font:getHeight() / 2, day_w + 4, "left", spec, LETTER[tone_id])
    x = x + day_w + 11
    Draw.set_color(tone.edge, 0.45)                         -- 일수 | 낮·밤 사이 칸막이
    LG.setLineWidth(1)
    LG.line(x + 0.5, r.y + 10, x + 0.5, r.y + r.h - 10)
    x = x + 11
    HudSymbols.draw(night and "moon" or "sun", x + (CLOCK_ICON - 4) / 2, cy, CLOCK_ICON - 4)
    x = x + CLOCK_ICON - 4 + 6
    Draw.label_text(phase_text, x, cy - font:getHeight() / 2, phase_w + 4, "left", spec, tone.text)
end

-- hit: 피격 직후 0~1 (붉은 테두리 + 섬광)
function HudStatus.ward(workshop, hit)
    local r = Z.ward
    card(r, nil, hit > 0 and C.danger or nil, hit > 0 and hit or nil)
    if hit > 0.02 then
        UiSheen.draw(r.x, r.y, r.w, r.h, { corner = 6, band = 0.25 * hit, rim = 0.45 * hit, tint = C.danger })
    end
    symbol("ward", r.x + 17, r.y + r.h / 2, SYMBOL + 2)
    local ratio = math.max(0, math.min(1, workshop.hp / workshop.max_hp))
    local text = string.format("%d%%", math.ceil(ratio * 100))
    local spec = Draw.fit_size("100%", 50, FIT_NUM)
    local font = Draw.font(spec)
    Draw.label_text(text, r.x + 34, r.y + (r.h - font:getHeight()) / 2, 52, "left", spec, ratio > 0.25 and C.text or C.danger)
    local x = r.x + 34 + font:getWidth("100%") + 8                 -- 석조 게이지: 퍼센트 오른쪽 한 줄
    local w, bh = r.x + r.w - 10 - x, 9
    local by = r.y + (r.h - bh) / 2
    Draw.set_color(INK)
    LG.rectangle("fill", x - 2, by - 2, w + 4, bh + 4, 3, 3)
    Draw.set_color(STONE)
    LG.rectangle("fill", x, by, w, bh, 2, 2)
    if ratio > 0 then
        Draw.set_color(ratio > 0.5 and C.good or (ratio > 0.25 and C.accent or C.danger))
        LG.rectangle("fill", x, by, w * ratio, bh, 2, 2)
        Draw.set_color({ 1, 1, 1 }, 0.28)
        LG.rectangle("fill", x + 1, by + 1, w * ratio - 2, 2, 1, 1)
    end
    Draw.set_color(INK, 0.75)
    LG.setLineWidth(1)
    for i = 1, 4 do
        local nx = math.floor(x + w * i / 5) + 0.5
        LG.line(nx, by + 1, nx, by + bh - 1)
    end
end

function HudStatus.tribute(workshop, time)
    local r = Z.tribute
    local due, amount = workshop.tribute:next_due(workshop.day)
    local short = due ~= nil and workshop.gold < amount
    local today = due == workshop.day and workshop:is_day()         -- D-0 낮: 아직 안 낸 오늘 유지비 (금빛 · 모자라면 붉게 맥동)
    card(r, nil, short and C.danger or (today and C.gold or nil), (short or today) and (0.55 + 0.45 * math.sin(time * 5)) or nil)
    symbol("seal", r.x + 17, r.y + r.h / 2, SYMBOL)
    local x, w = r.x + 34, r.w - 40
    if due == nil then
        HudSymbols.draw("check", x + w / 2, r.y + r.h / 2, 22)
        return
    end
    local days = due - workshop.day
    local label = days == 0 and "D-Day" or ("D-" .. days)
    local spec = Draw.fit_size("D-Day", 56, FIT_NUM)
    local font = Draw.font(spec)
    local cy = r.y + (r.h - font:getHeight()) / 2
    Draw.label_text(label, x, cy, font:getWidth(label) + 4, "left", spec, days <= 1 and C.danger or C.accent)
    local ax = x + font:getWidth(label) + 8                         -- 금액: D-n 오른쪽 한 줄
    local text = tostring(amount)
    local amount_spec = Draw.fit_size(text, r.x + r.w - 8 - ax, FIT_NUM)
    Draw.label_text(text, ax, r.y + (r.h - Draw.font(amount_spec):getHeight()) / 2, r.x + r.w - 6 - ax, "left", amount_spec,
        short and C.danger or C.gold)
end

-- 심볼 + 장식 숫자 한 쌍을 cx 가운데에 (scale = 획득 튀어 오름)
local function pair(name, text, style, cx, cy, scale, time)
    local font = Draw.font("value_small")
    local width = SYMBOL + 4 + font:getWidth(text)
    LG.push()
    LG.translate(cx, cy)
    LG.scale(scale)
    symbol(name, -width / 2 + SYMBOL / 2, 0, SYMBOL, time)
    Lettering.draw(text, -width / 2 + SYMBOL + 4, -font:getHeight() / 2, width, "left", "value_small", style)
    LG.pop()
end

-- gold, stones: 보일 값 (새벽 정산 카운트업 중에는 Hud 가 올라가는 값을 준다), glow: 카운트업 반짝임 0~1
function HudStatus.purse(workshop, anim, gold, stones, glow)
    local r = Z.purse
    local pulse = math.max(glow, math.min(1, math.max(anim.gold - 1, anim.stones - 1) * 2.5))
    card(r, nil, pulse > 0.05 and C.gold or nil, pulse > 0.05 and pulse or nil)
    if pulse > 0.03 then
        UiSheen.draw(r.x, r.y, r.w, r.h, {
            corner = 6, band = 0.34 * pulse, rim = 0.38 * pulse, tint = anim.stones > anim.gold and C.stone or C.gold,
        })
    end
    pair("coin", tostring(gold), "gold", Z.gold.cx, Z.gold.cy, anim.gold + 0.12 * glow)
    pair("whetstone", tostring(stones), "ember", Z.stones.cx, Z.stones.cy, anim.stones + 0.12 * glow)
    Draw.set_color(BRASS, 0.3)
    LG.line(Z.stones.x + 0.5, r.y + 8, Z.stones.x + 0.5, r.y + r.h - 8)
end

return HudStatus

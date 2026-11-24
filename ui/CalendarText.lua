-- ui/CalendarText.lua
-- 달력·계절 문구 (data/locales/<언어>/ui.lua 의 calendar.*) — HUD 배지 · 새벽 정산 · 툴팁 · 의뢰 기한 · 길드 일정이 같이 쓴다.
--   화면에는 개월 표기 없이 일수만: date(day) → "27일" / "Day 27" · span(day, max) → "27일 / 60일" / "Day 27 / 60" ·
--   full(workshop, day) = span(day 또는 오늘, 계약 일수). 1개월(10일) · 계절(30일)은 systems/Calendar 의 규칙 내부 단위다.
--   season_name(id) · season_effect(rules, day) → "과열 위험 +2%p/초" | nil · season_line(rules, day) → "여름: …" | nil
-- 그릴 때마다 현재 언어로 조회한다. 규칙 계산은 systems/Calendar.

local I18n = require("systems.I18n")
local Calendar = require("systems.Calendar")
local DURABILITY = require("data.durability")

local CalendarText = {}

-- 0.032 → "3.2", 0.06 → "6" (퍼센트 숫자)
function CalendarText.percent(ratio)
    local value = ratio * 100
    local rounded = math.floor(value + 0.5)
    if math.abs(value - rounded) < 0.05 then
        return tostring(rounded)
    end
    return string.format("%.1f", value)
end

-- 1.15 → "1.15", 1.2 → "1.2", 0.7 → "0.7"
local function number(value)
    local text = string.format("%.2f", value):gsub("0+$", ""):gsub("%.$", "")
    return text
end

function CalendarText.date(day)
    return I18n.t("calendar.date", { day = day })
end

function CalendarText.span(day, max)
    return I18n.t("calendar.full", { now = day, max = max })
end

-- 심연 무한 모드 공방이면 "61일 (무한)" / "Day 61 (Endless)"
function CalendarText.full(workshop, day)
    if workshop.endless ~= nil then
        return I18n.t("endless.hud_day", { day = day or workshop.day })
    end
    return CalendarText.span(day or workshop.day, workshop.max_days)
end

function CalendarText.season_name(season)
    return I18n.t("calendar.season." .. season)
end

function CalendarText.season_effect(rules, day)
    local mods = Calendar.modifiers(rules, day)
    if mods.season == nil then
        return nil
    end
    return I18n.t("calendar.effect." .. mods.season, {
        overheat = CalendarText.percent(mods.overheat_add), honest = number(mods.honest_mult),
        wear = number(mods.overheat_add * DURABILITY.overclock.per_risk),
        hp = number(mods.monster_hp_mult), defense = CalendarText.percent(mods.monster_defense), tribute = number(mods.tribute_mult),
    })
end

function CalendarText.season_line(rules, day)
    local season = Calendar.season(rules, day)
    if season == nil then
        return nil
    end
    return I18n.t("calendar.season_line", { season = CalendarText.season_name(season), effect = CalendarText.season_effect(rules, day) })
end

return CalendarText

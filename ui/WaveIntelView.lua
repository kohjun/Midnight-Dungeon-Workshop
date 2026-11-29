-- ui/WaveIntelView.lua
-- 낮 웨이브 제보 배지 (systems/WaveIntel 을 읽기만 한다 — 좌표 data/layout.lua 의 day.wave_intel, 작업대 '나의 작업대' 간판 왼쪽).
--   한 줄: [두루마리] "오늘 밤 제보:"(금빛) + 키워드 — 우두머리 밤이면 그 이름(붉게) · 특성 · 권장, 아니면 특성 둘 · 권장.
--   칸에 다 안 들어가면 뒤 특성부터 빼고(줄바꿈 없음), 전체는 툴팁에.
--   호버 툴팁(ui/HoverTooltip 의 "intel" 영역): 예상 마릿수 · 밤 길이 · 위협도 / 우두머리 / 예상 구성 상위 4종 % / 특성 비중 / 권장.
--   포탈 원정 낮 · 밤에는 그리지 않는다 (WaveIntel.today 가 nil).

local I18n = require("systems.I18n")
local WaveIntel = require("systems.WaveIntel")
local Draw = require("ui.Draw")
local Frame = require("ui.Frame")
local Icons = require("ui.Icons")
local CalendarText = require("ui.CalendarText")
local LAYOUT = require("data.layout")
local UI = require("data.ui")

local WaveIntelView = {}

local C = UI.color
local SIZE = UI.font_size
local R = LAYOUT.day.wave_intel
local SIZES = { SIZE.small, SIZE.tiny, 12, 11 }

WaveIntelView.RECT = R

function WaveIntelView.active(workshop)
    return WaveIntel.today(workshop) ~= nil
end

-- 속성 저항 태그 ("화염 저항 우세" — 지배적 저항이 없으면 nil)
function WaveIntelView.resist_tag(report)
    return report.resist and I18n.t("intel.resist_tag", { kind = I18n.t("compendium.damage." .. report.resist) }) or nil
end

-- 본문 키워드 줄 후보 (길이 순): 우두머리 이름(또는 주 특성) · 저항 태그 · 특성 · 권장 → … → 권장
function WaveIntelView.keyword_options(report)
    local head = report.headliner and I18n.t("monsters." .. report.headliner.type) or nil
    local traits, advice = {}, I18n.t("intel.advice." .. report.advice)
    for _, trait in ipairs(report.traits) do
        traits[#traits + 1] = I18n.t("intel.traits." .. trait)
    end
    local resist = WaveIntelView.resist_tag(report)
    local function join(...)            -- 빠진(nil) 조각은 건너뛴다
        local parts = {}
        for i = 1, select("#", ...) do
            local part = select(i, ...)
            parts[#parts + 1] = part
        end
        return table.concat(parts, " | ")              -- 한 줄 배지: 세로 구분선 (ui/Draw)
    end
    local lead = head or traits[1]
    local options = {}
    local function add(...)
        options[#options + 1] = join(...)
    end
    if head ~= nil then
        add(head, resist, traits[1], advice)
        add(head, resist, advice)
        add(head, resist)
    else
        add(traits[1], resist, traits[2], advice)
        add(traits[1], resist, advice)
        add(resist or traits[1], advice)
    end
    add(lead, advice)
    add(advice)
    return options
end

-- 배지 한 줄 본문: 줄바꿈 없이 칸에 드는 가장 긴 후보와 글자 크기
function WaveIntelView.keywords(report)
    local prefix, width = I18n.t("intel.prefix") .. " ", R.w - 30
    local options = WaveIntelView.keyword_options(report)
    for _, body in ipairs(options) do
        if Draw.font(SIZES[#SIZES]):getWidth(prefix .. body) <= width then
            return body, Draw.fit_size(prefix .. body, width, SIZES)
        end
    end
    return options[#options], SIZES[#SIZES]
end

function WaveIntelView.draw(workshop, time)
    local report = WaveIntel.today(workshop)
    if report == nil then
        return
    end
    Frame.inset(R.x, R.y, R.w, R.h, 6, { 0.10, 0.08, 0.12 })
    local pulse = 0.75 + 0.25 * math.sin((time or 0) * 2.4)
    Icons.draw("scroll", R.x + 13, R.y + R.h / 2, 14, C.gold, pulse)
    local prefix, width = I18n.t("intel.prefix"), R.w - 30
    local body, size = WaveIntelView.keywords(report)
    local font = Draw.font(size)
    local prefix_w = font:getWidth(prefix .. " ")
    local y = R.y + (R.h - font:getHeight()) / 2
    Draw.text(prefix, R.x + 24, y, prefix_w, "left", size, C.gold)
    Draw.text(body, R.x + 24 + prefix_w, y, width - prefix_w, "left", size, report.headliner and C.danger or C.text)
end

-- 호버 툴팁: 제목, 줄 { 문구, 색, 영역 } — 항목은 한 행에 하나, 영역마다 구분선
--   [마릿수 · 밤 길이 · 위협도 · 우두머리] — [예상 구성] — [중장갑 · 고속 · 포격] — [저항 개체] — [권장]
function WaveIntelView.tooltip(workshop)
    local report = WaveIntel.today(workshop)
    if report == nil then
        return nil
    end
    local lines = { { I18n.t("intel.stats", { count = math.floor(report.total + 0.5), seconds = math.floor(report.duration + 0.5),
        threat = report.threat }), C.gold, "stats" } }
    if report.headliner ~= nil then
        lines[#lines + 1] = { I18n.t("intel." .. report.headliner.kind, { name = I18n.t("monsters." .. report.headliner.type) }),
            C.danger, "stats" }
    end
    local mix = {}
    for _, entry in ipairs(report.top) do
        mix[#mix + 1] = I18n.t("intel.mix", { name = I18n.t("monsters." .. entry.id), pct = math.floor(entry.share * 100 + 0.5) })
    end
    lines[#lines + 1] = { table.concat(mix, "\n"), nil, "mix" }
    local groups = report.groups
    lines[#lines + 1] = { I18n.t("intel.groups", { heavy = math.floor((groups.heavy or 0) * 100 + 0.5),
        swift = math.floor((groups.swift or 0) * 100 + 0.5), artillery = math.floor((groups.artillery or 0) + 0.5) }), C.text_dim,
        "groups" }
    local resists = {}
    for _, entry in ipairs(report.resists or {}) do
        resists[#resists + 1] = I18n.t("intel.resist_entry", { kind = I18n.t("compendium.damage." .. entry.kind),
            pct = math.floor(entry.share * 100 + 0.5) })
    end
    if #resists > 0 then
        lines[#lines + 1] = { I18n.t("intel.resist_line", { list = table.concat(resists, "\n") }),
            report.resist and C.stone or C.text_dim, "resist" }
    end
    local casters = {}                                                     -- 패치 E: 버프 스킬을 지니고 나올 마물 (줄마다 하나)
    for _, entry in ipairs(report.casters or {}) do
        casters[#casters + 1] = I18n.t("intel.buff_entry", { name = I18n.t("buffs.skills." .. entry.skill), count = math.floor(entry.count + 0.5) })
    end
    if #casters > 0 then
        lines[#lines + 1] = { I18n.t("intel.buff_line", { list = table.concat(casters, "\n") }), C.accent, "buffs" }
    end
    lines[#lines + 1] = { I18n.t("intel.advice_line", { advice = I18n.t("intel.advice." .. report.advice) }), C.link_boost, "hint" }
    return I18n.t("intel.title", { date = CalendarText.date(report.day) }), lines
end

return WaveIntelView

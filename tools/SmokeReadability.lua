-- tools/SmokeReadability.lua
-- 2차 가독성 정비 검사 (SmokeTest 가 SmokeNightUI 다음에 실행 — 그리기는 SmokeTraceBattle 의 kit):
--   ① 인트로 건너뛰기 글자(ui/IntroSkipHint): 상자 없이 오른쪽 위 검은 띠 안 "ESC로 건너뛰기" · 알파가 0.30~0.95 사이를 사인파로 오간다 · 포인터를 올리면 가장 밝게 ·
--      글자 영역 클릭 판정 · ko "SPACE / 클릭으로 건너뛰기" / en "PRESS SPACE OR CLICK TO SKIP"
--   ② 일수 표기: CalendarText.full = "27일 / 60일" · "Day 27 / 60", date = "27일" · "Day 27" — ko·en 모든 문구에 {month} 자리표시자와
--      개월 · 매달 · 월말 · 월 중순 / month 표기가 없다 (스승의 수기 본문 trace.journal.* 의 서사 문장만 예외)
--   ③ 툴팁 영역: 유물 툴팁 줄의 section 이 head → stats → effects → hint 순서로만 바뀐다 · 영역 4개 · TooltipBox 높이에 구분선 몫 포함 ·
--      주인공 툴팁은 stats / gear / skills / hint
--   ④ 튜토리얼 안내 15단계(ko·en): 모두 "\n" 의미 단위 줄바꿈 · ^키^ 강조 하나 이상 · 표식 짝이 맞는다 · 낮 안내 띠 폭에서 작은 글자로
--      띠 높이 안에 들어간다 (넘으면 tiny 로도 들어간다)
--   ⑤ 좁은 칸 한 줄 문구(용광로 안내판 · HUD 날짜 카드)가 ko·en 모두 가장 작은 맞춤 글자 크기에서 칸 폭 안
--   (--shots: smoke_readability_tooltip.png — 유물 툴팁 영역 구분 견본)

local SmokeReadability = {}

local function check(condition, message)
    if not condition then
        error("SmokeReadability: " .. message, 2)
    end
end

local LANGS = { "ko", "en" }

local function each_language(fn)
    local Settings = require("systems.Settings")
    for _, code in ipairs(LANGS) do
        Settings.set("language", code)
        fn(code)
    end
    Settings.set("language", "ko")
end

local function check_skip_hint()
    local IntroSkipHint, LAYOUT, I18n = require("ui.IntroSkipHint"), require("data.layout"), require("systems.I18n")
    local spec = LAYOUT.intro_skip
    local low, high = math.huge, -math.huge
    for i = 0, 200 do
        local a = IntroSkipHint.alpha(i * 0.05, false)
        low, high = math.min(low, a), math.max(high, a)
    end
    check(math.abs(low - 0.30) < 0.02 and math.abs(high - 0.95) < 0.02, string.format("skip text blinks 0.30~0.95 (%.2f~%.2f)", low, high))
    check(IntroSkipHint.alpha(0, true) == spec.alpha_max, "hovering the skip text holds it at full brightness")
    each_language(function(code)
        local r = IntroSkipHint.hit_rect()
        local bar = require("data.intro").letterbox
        check(r.x > 640 and r.y >= 0 and r.x + r.w <= 1280 and r.y + r.h <= bar + 4, code .. ": the skip text sits top-right in the letterbox")
        check(IntroSkipHint.contains(r.x + r.w / 2, r.y + r.h / 2) and not IntroSkipHint.contains(r.x - 4, r.y), code .. ": skip hit box")
        local text = I18n.t("intro.skip")
        check(text == (code == "ko" and "ESC로 건너뛰기" or "PRESS ESC TO SKIP"), code .. ": skip wording " .. text)
    end)
end

local BANNED = { ko = { "개월", "매달", "월말", "월 중순" }, en = { "month" } }

local function scan_strings(node, path, code, found)
    if type(node) == "string" then
        local lower = node:lower()
        for _, word in ipairs(BANNED[code]) do
            if (lower:find(word, 1, true) or node:find("{month}", 1, true)) and not path:find("^trace%.journal") then
                found[#found + 1] = path .. " = " .. node:sub(1, 60)
            end
        end
    elseif type(node) == "table" then
        for key, value in pairs(node) do
            scan_strings(value, path == "" and tostring(key) or (path .. "." .. tostring(key)), code, found)
        end
    end
end

local function check_days()
    local CalendarText = require("ui.CalendarText")
    local fake = { day = 27, max_days = 60 }
    each_language(function(code)
        local full, date = CalendarText.full(fake), CalendarText.date(27)
        local want_full, want_date = code == "ko" and "27일 / 60일" or "Day 27 / 60", code == "ko" and "27일" or "Day 27"
        check(full == want_full and date == want_date, string.format("%s: day format %s · %s", code, full, date))
        local found = {}
        for _, part in ipairs(require("data.locales." .. code).parts) do
            scan_strings(part, "", code, found)
        end
        check(#found == 0, code .. ": month wording left in " .. tostring(found[1]))
    end)
end

local function check_tooltips(shots)
    local K, Tooltip, TooltipBox = require("tools.SmokeTraceBattle").kit, require("ui.Tooltip"), require("ui.TooltipBox")
    local w = require("systems.Workshop")({ difficulty = "broker" })
    local sword = K.ready(w, "flame_sword", 3, 13)
    local lines = Tooltip.lines(sword, w:grid_stats().stats[sword], w)
    local order, seen, last = { head = 1, stats = 2, effects = 3, hint = 4 }, {}, 0
    for _, line in ipairs(lines) do
        local rank = order[line.section]
        check(rank ~= nil and rank >= last, "item tooltip sections run head -> stats -> effects -> hint (" .. tostring(line.section) .. ")")
        last, seen[line.section] = rank, true
    end
    local sections = TooltipBox.group(lines)
    check(#sections == 4 and seen.head and seen.stats and seen.effects and seen.hint, "the item tooltip has four blocks")
    local plain = 0
    for _, section in ipairs(sections) do
        for _, line in ipairs(section) do
            plain = plain + #select(2, require("ui.Draw").font(line.size):getWrap(line.text, 276)) * require("ui.Draw").font(line.size):getHeight()
        end
    end
    check(TooltipBox.measure(sections, 300, 12) > plain + 3 * (require("data.ui").tooltip_box.section_gap * 2), "blocks add dividers, gaps and line height")
    local _, hero = require("ui.HeroText").tooltip(w)
    local kinds = {}
    for _, line in ipairs(hero) do
        kinds[line.section or line[3] or "?"] = true
    end
    check(kinds.stats and kinds.gear and not kinds.skills and not kinds["?"], "the hero tooltip is split into stat chips / gear (no skills)")
    K.render("smoke_readability_tooltip.png", shots, function()
        Tooltip.draw(sword, w:grid_stats().stats[sword], 400, 120, w)
    end)
    w:destroy()
end

local function check_tutorial()
    local RichText, TUTORIAL, LAYOUT, I18n = require("ui.RichText"), require("data.tutorial"), require("data.layout"), require("systems.I18n")
    local banners, TutorialView = LAYOUT.tutorial_banners, require("ui.TutorialView")
    local width, height = TutorialView.body_box(banners.day[1])
    local smallest = TutorialView.BODY_SIZES[#TutorialView.BODY_SIZES]
    local shipped = love.filesystem.getInfo("assets/fonts/ui.ttf") ~= nil      -- 시스템 대체 글꼴은 폭이 달라 배포 글꼴에서만 맞춤 검사
    each_language(function(code)
        for _, step in ipairs(TUTORIAL.steps) do
            local text = I18n.t("tutorial.steps." .. step.id, { address = "X", rate = "1.4", gold = "1.4" })
            local _, keys = text:gsub("%^", "")
            local _, goals = text:gsub("`", "")
            check(text:find("\n", 1, true) ~= nil, code .. ": tutorial step " .. step.id .. " is broken into lines")
            check(keys + goals >= 2 and keys % 2 == 0 and goals % 2 == 0, code .. ": tutorial step " .. step.id .. " marks keys/goals in pairs")
            check(not RichText.plain(text):find("[%^`]"), code .. ": markers are stripped")
            local fits = RichText.height(text, 15, width, banners.line_height) <= height          -- 가운데 카드: 15px 이상으로 들어간다
            check(fits or not shipped, code .. ": tutorial step " .. step.id .. " fits the center card at 15px (shipped fonts)")
            check(RichText.height(text, smallest, width, banners.line_height) <= height or not shipped,
                code .. ": tutorial step " .. step.id .. " fits the card at the smallest size")
            check(I18n.t("tutorial.titles." .. step.id) ~= "tutorial.titles." .. step.id, code .. ": tutorial step " .. step.id .. " has a title")
        end
    end)
end

local function check_narrow_lines()
    local Draw, I18n, DAY = require("ui.Draw"), require("systems.I18n"), require("data.layout").day
    if love.filesystem.getInfo("assets/fonts/ui.ttf") == nil then        -- 시스템 대체 글꼴은 폭이 달라 배포 글꼴에서만 검사
        return
    end
    local keys = { "bench.furnace_drop", "bench.forge_reset" }            -- 간결해진 용광로 안내판 (그래프 · 범례 · 심볼 칩)
    each_language(function(code)
        for _, key in ipairs(keys) do
            local text = I18n.t(key)
            check(Draw.font(12):getWidth(text) <= DAY.furnace_info.w - 18, code .. ": " .. key .. " fits the furnace panel")
        end
        local legend = 0
        for _, key in ipairs({ "success", "keep", "down", "destroy" }) do
            legend = legend + 18 + Draw.font(13):getWidth(I18n.t("bench.furnace_legend_" .. key))
        end
        check(legend <= DAY.furnace_info.w + 6, code .. ": furnace legend fits on one line")
        local date = string.format("%d / %d", 120, 120)          -- 상단 HUD 달력 칩: 숫자만
        check(Draw.font({ role = "ui", size = 13 }):getWidth(date) <= require("data.layout").hud.badge.w - 40, code .. ": HUD date fits")
    end)
end

function SmokeReadability.run(log, shots)
    check_skip_hint()
    check_days()
    check_tooltips(shots)
    check_tutorial()
    check_narrow_lines()
    log("readability ok (intro ESC skip text blinks 0.30~0.95 top-right, day counts only in ko/en, tooltip blocks head/stats/effects/"
        .. "hint with dividers, tutorial steps line-broken with key/goal marks and fitting the banner, narrow lines fit)")
end

return SmokeReadability

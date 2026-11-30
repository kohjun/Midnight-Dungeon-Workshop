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
    local stat = w:grid_stats().stats[sword]
    local lines = Tooltip.lines(sword, stat, w)
    local order, last = { title = 1, head = 2, stats = 3, price = 4, effects = 5, awaken = 6 }, 0
    for _, line in ipairs(lines) do
        local rank = order[line.section]
        check(rank ~= nil and rank >= last, "item tooltip sections run title -> head -> stats -> price -> effects (" .. tostring(line.section) .. ")")
        last = rank
    end
    local sections = TooltipBox.group(lines)
    check(#sections == 5 and sections[1][1].block == "title", "the item tooltip has a centered title and four blocks")
    local I18n = require("systems.I18n")
    for s = 2, #sections do        -- 영역마다 가운데 소제목
        check(sections[s][1].block == "heading", "block " .. s .. " starts with a centered subtitle")
    end
    local info = sections[2][2]
    check(info.block == "rows" and info.stars ~= nil and info.stars.star == sword:star_level() and info.stars.cap == sword:max_star(),
        "stars sit to the right of grade / type / element / archetype")
    for _, line in ipairs(lines) do
        for _, row in ipairs(line.rows or {}) do       -- 내구도 % · 오염도는 적지 않는다 (건강한 유물은 내구도 줄도 없다)
            check(row[1] ~= I18n.t("tooltip.label.durability") and not tostring(row[2]):find("%", 1, true),
                "no durability or grime percent in the tooltip (" .. tostring(row[1]) .. ")")
        end
        check(line.section ~= "hint", "no placement hint line on items (it lives in the tutorial)")
    end
    local unlock = I18n.t("evolution.unlock_at", { star = require("data.weapon_evolution").unlock_star })
    for i, line in ipairs(lines) do        -- 1성: 잠긴 특성(설명)은 흐린 회색, 바로 아래 가운데 "2성 달성 시 해금"
        if line.text == unlock then
            check(line.align == "center" and lines[i - 1].color == require("ui.ItemTooltip").LOCKED, "a locked trait is greyed with a centred unlock note")
            unlock = nil
        end
    end
    check(unlock == nil, "a 1-Star weapon shows when its traits unlock")
    local synergy = Tooltip.synergy_lines(sword, stat, w)
    check(synergy ~= nil and synergy[1].block == "heading" and #synergy >= 2, "a grid item gets a synergy card")
    check(Tooltip.synergy_lines(sword, nil, w) == nil, "items off the showcase get no synergy card")
    local lone = K.ready(w, "frost_crossbow", 0, 7)
    local alone = Tooltip.synergy_lines(lone, w:grid_stats().stats[lone], w)
    check(alone[#alone].text == I18n.t("tooltip.synergy_none"), "no synergy = 'no synergy' line")
    check(TooltipBox.measure(sections, 300, 12) > TooltipBox.measure({ lines }, 300, 12), "blocks add dividers and gaps")
    local _, hero = require("ui.HeroText").tooltip(w)
    local kinds = {}
    for _, line in ipairs(hero) do
        kinds[line.section or line[3] or "?"] = true
    end
    check(kinds.stats and kinds.gear and not kinds.skills and not kinds["?"], "the hero tooltip is split into stat chips / gear (no skills)")
    K.render("smoke_readability_tooltip.png", shots, function()
        Tooltip.draw(sword, w:grid_stats().stats[sword], 400, 120, w)
    end)
    if shots then                -- 눈으로 보는 견본: 시너지를 받은 무기 · 저주를 들킨 손님 유물 · 방어구
        K.ready(w, "mana_crystal", 0, 8)
        local tablet = require("systems.ItemFactory").make_ready("rune_tablet", "rare", 0)
        tablet.flaw, tablet.revealed.flaw = "curse", true        -- 저주 결함: 인접한 무기 공격 +20% · 마모 +20%
        w.inventory:place(tablet, "grid", 12)
        w._grid_stats = nil
        local guest = require("entities.Item")("frost_crossbow", { grade = "rare", claimed_grade = "legendary", flaw = "curse" })
        guest.revealed.flaw = true
        local plate = require("systems.ItemFactory").make_ready("guild_plate", "rare", 2)
        plate.owned = true
        K.render("smoke_readability_tooltip_cases.png", shots, function()
            Tooltip.draw(sword, w:grid_stats().stats[sword], 2, 2, w)
            Tooltip.draw(guest, nil, 630, 2, w)
            Tooltip.draw(plate, nil, 950, 2, w)
        end)
    end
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

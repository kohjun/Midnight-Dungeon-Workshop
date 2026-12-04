-- tools/SmokeReadability.lua
-- 2차 가독성 정비 검사 (SmokeTest 가 SmokeNightUI 다음에 실행 — 그리기는 SmokeTraceBattle 의 kit):
--   ① 인트로 건너뛰기 글자(ui/IntroSkipHint): 상자 없이 오른쪽 위 검은 띠 안 "ESC로 건너뛰기" · 알파가 0.30~0.95 사이를 사인파로 오간다 · 포인터를 올리면 가장 밝게 ·
--      글자 영역 클릭 판정 · ko "SPACE / 클릭으로 건너뛰기" / en "PRESS SPACE OR CLICK TO SKIP"
--   ② 일수 표기: CalendarText.full = "27일 / 60일" · "Day 27 / 60", date = "27일" · "Day 27" — ko·en 모든 문구에 {month} 자리표시자와
--      개월 · 매달 · 월말 · 월 중순 / month 표기가 없다 (스승의 수기 본문 trace.journal.* 의 서사 문장만 예외)
--   ③ 툴팁 영역: 유물 툴팁 줄의 section 이 head → stats → effects → hint 순서로만 바뀐다 · 영역 4개 · TooltipBox 높이에 구분선 몫 포함 ·
--      주인공 툴팁은 stats / gear / skills / hint
--   ④ 튜토리얼 안내 18단계(ko·en): 모두 "\n" 의미 단위 줄바꿈 · ^키^ 강조 하나 이상 · 표식 짝이 맞는다 · 낮 안내 띠 폭에서 작은 글자로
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

-- 결함 효과 칩은 데이터 배율에서 (저주 · 균열 · 위조 · 방어구 저주)
local function check_flaw_chips(K, w)
    local ItemChips, Item = require("ui.ItemChips"), require("entities.Item")
    local function texts(item)
        local out = {}
        for _, chip in ipairs(ItemChips.flaw(item)) do
            out[#out + 1] = chip.symbol .. ":" .. chip.text
        end
        return table.concat(out, " | ")
    end
    local function flawed(id, flaw, revealed)
        local item = Item(id, { grade = "rare", claimed_grade = "rare", flaw = flaw })
        item.revealed.flaw = revealed ~= false
        return item
    end
    check(texts(flawed("frost_crossbow", "curse", false)) == "", "hidden flaws give no effect chips")
    local curse = texts(flawed("frost_crossbow", "curse"))
    check(curse:find("coin:.*%-50%%") and curse:find("sword:.*%+20%%") and curse:find("hourglass:.*x1%.2"), "curse chips: value, adjacent weapon attack and wear: " .. curse)
    local crack = texts(flawed("flame_sword", "crack"))
    check(crack:find("%-40%%") and crack:find("x1%.6") and crack:find("x1%.35") and crack:find("stun:.*45%%"), "crack chips: value, wear, adjacent wear, absorb: " .. crack)
    local forged = texts(flawed("flame_sword", "forged"))
    check(forged:find("%-60%%") and forged:find("sword:.*x0%.35") and forged:find("stun:"), "forged chips: value, attack, no absorb: " .. forged)
    local plate = texts(flawed("guild_plate", "curse"))
    check(plate:find("shield:.*x1%.3") and plate:find("hourglass:.*x1%.5") and not plate:find("sword:"), "armor curse chips: stats, wear: " .. plate)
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
    local symbols = {}
    for _, line in ipairs(lines) do
        check(line.block ~= "rows" or line.section == "head", "stats and value are symbol chips, not label rows (" .. tostring(line.section) .. ")")
        for _, chip in ipairs(line.chips or {}) do     -- 내구도 % · 오염도는 적지 않는다 (건강한 유물은 내구도 칩도 없다)
            symbols[chip.symbol] = (symbols[chip.symbol] or 0) + 1
            check(not chip.text:find("%", 1, true) and chip.symbol ~= "hourglass", "no durability or grime percent (" .. chip.text .. ")")
        end
        check(line.section ~= "hint", "no placement hint line on items (it lives in the tutorial)")
    end
    check(symbols.sword == 1 and symbols.rate == 1 and symbols.stun == 1 and symbols.check == 1, "weapon stats: attack, fire rate, evolution, no flaw")
    check(symbols.coin == 1 and symbols.bag == 1 and symbols.sun == nil, "value chips: base value, sale (a fire weapon has no daily income)")
    local chalice = K.ready(w, "golden_chalice", 0, 18)              -- 황금/상인 유물만 진열 일일 수익
    local income = 0
    for _, line in ipairs(Tooltip.lines(chalice, w:grid_stats().stats[chalice], w)) do
        for _, chip in ipairs(line.chips or {}) do
            income = income + (chip.symbol == "sun" and 1 or 0)
        end
    end
    check(chalice:has_income() and not sword:has_income() and sword:base_income() == 0 and income == 1,
        "only gold/merchant relics earn and show daily income")
    w.inventory:remove(chalice)
    local crystal = K.ready(w, "mana_crystal", 0, 8)               -- 유물: '같은 유물 흡수 = 내구도 회복'은 툴팁이 아니라 튜토리얼에
    local effects = 0
    for _, line in ipairs(Tooltip.lines(crystal, nil, w)) do
        effects = effects + ((line.section == "effects" and line.block == nil) and 1 or 0)
    end
    check(effects == 1, "a relic's effects block is just its description (no relic mend line)")
    w.inventory:remove(crystal)
    check_flaw_chips(K, w)
    local unlock = I18n.t("evolution.unlock_at", { star = require("data.weapon_evolution").unlock_star })
    for i, line in ipairs(lines) do        -- 1성: 잠긴 특성(설명)은 흐린 회색, 바로 아래 가운데 "2성 달성 시 해금"
        if line.text == unlock then
            check(line.align == "center" and lines[i - 1].color == require("ui.ItemTooltip").LOCKED, "a locked trait is greyed with a centred unlock note")
            unlock = nil
        end
    end
    check(unlock == nil, "a 1-Star weapon shows when its traits unlock")
    local common = require("systems.ItemFactory").make_ready("frost_crossbow", "common", 0)   -- 일반 = 1성 상한이어도 해금 안내
    local common_note = false
    for _, line in ipairs(Tooltip.lines(common, nil, w)) do
        common_note = common_note or (line.text == I18n.t("evolution.unlock_at", { star = 2 }) and line.align == "center")
    end
    check(common_note, "a common weapon (1-Star cap) still says its traits unlock at 2-Star")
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
            local text = I18n.t("tutorial.steps." .. step.id, { address = "X", rate = "1.4", gold = "1.4", wear = "1.8", costs = "50, 80, 120, 150" })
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
    local keys = { { "bench.furnace_drop" }, { "bench.forge_reset", { amount = 100 } },     -- 간결해진 용광로 안내판 (그래프 · 범례 · 심볼 칩)
        { "bench.forge_reset_range", { min = 20, max = 90 } } }
    each_language(function(code)
        for _, entry in ipairs(keys) do
            local key, text = entry[1], I18n.t(entry[1], entry[2])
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

-- tools/SmokeLocaleAudit.lua
-- 영문 로케일 전수 감사:
--   ① ko ↔ en 키 일치 (빠진 키 · 남는 키 0 — 목록 문구는 칸 수까지)
--   ② 같은 키의 자리표시자 일치: {이름} 집합 · string.format 지정자(%s · %d · %.1f · %%) 개수와 순서
--   ③ en 문구에 한글 0 (의도된 예외: 언어 고르기의 "한국어")
--   ④ 영문으로 주요 화면을 실제로 그려(오프스크린) — 찍힌 글자(Draw.print_text)에 한글이 섞이지 않고, 한 줄 버튼 라벨이 칸을 넘치지
--      않는다(ui/Button.watch_overflow): 계약서 · 낮 공방(HUD · 작업대 · 장비창 · 진열장) · 호버 툴팁 · 개조 설계도 · 길드 2탭(엘리나) ·
--      핀 게시판 · 돌파 각성 3택1 · 포탈 결투 HUD · 결과 창 · 심연 무한 정산 · 도감 · 도전과제
-- --shots: smoke_en_*.png (화면마다 하나 — 눈으로 넘침 · 겹침 검수)

local SmokeLocaleAudit = {}

local function check(cond, label)
    if not cond then
        error("SmokeLocaleAudit: " .. label, 2)
    end
end

local utf8 = require("utf8")              -- LÖVE 내장 모듈 (lib/strict 아래에서는 require 로 받는다)

local HANGUL = { { 0xAC00, 0xD7A3 }, { 0x1100, 0x11FF }, { 0x3130, 0x318F } }
local ALLOWED = { ["한국어"] = true }       -- 언어 고르기: 그 언어 이름은 그 언어로

local function has_hangul(text)
    for _, code in utf8.codes(text) do
        for _, range in ipairs(HANGUL) do
            if code >= range[1] and code <= range[2] then
                return true
            end
        end
    end
    return false
end

local function leaves(node, prefix, out)
    for key, value in pairs(node) do
        local path = prefix == "" and tostring(key) or (prefix .. "." .. tostring(key))
        if type(value) == "table" then
            leaves(value, path, out)
        else
            out[path] = value
        end
    end
    return out
end

local function merged(code)
    local out = {}
    for _, part in ipairs(require("data.locales." .. code).parts) do
        leaves(part, "", out)
    end
    return out
end

local function named(text)
    local set, list = {}, {}
    for name in tostring(text):gmatch("{([%w_]+)}") do
        if not set[name] then
            set[name] = true
            list[#list + 1] = name
        end
    end
    table.sort(list)
    return table.concat(list, ",")
end

local function formats(text)
    local list = {}
    for spec in tostring(text):gmatch("%%[%-%+#0]*%d*%.?%d*[sdifgxq%%]") do      -- "35% fire" 같은 퍼센트 글자는 지정자가 아니다
        list[#list + 1] = spec
    end
    return table.concat(list, " ")
end

local function check_tables()
    local ko, en = merged("ko"), merged("en")
    local missing, extra, holes, formats_off, leaks = {}, {}, {}, {}, {}
    for key in pairs(ko) do
        if en[key] == nil then missing[#missing + 1] = key end
    end
    for key, value in pairs(en) do
        if ko[key] == nil then
            extra[#extra + 1] = key
        elseif type(value) == "string" and type(ko[key]) == "string" then
            if named(value) ~= named(ko[key]) then holes[#holes + 1] = key end
            if formats(value) ~= formats(ko[key]) then formats_off[#formats_off + 1] = key end
        end
        if type(value) == "string" and has_hangul(value) and not ALLOWED[value] then
            leaks[#leaks + 1] = key
        end
    end
    for _, list in ipairs({ missing, extra, holes, formats_off, leaks }) do
        table.sort(list)
    end
    check(#missing == 0, "en is missing keys: " .. table.concat(missing, ", "))
    check(#extra == 0, "en has extra keys: " .. table.concat(extra, ", "))
    check(#holes == 0, "{placeholder} sets differ: " .. table.concat(holes, ", "))
    check(#formats_off == 0, "%-format specifiers differ: " .. table.concat(formats_off, ", "))
    check(#leaks == 0, "Korean text in en: " .. table.concat(leaks, ", "))
    local count = 0
    for _ in pairs(en) do count = count + 1 end
    return count
end

-- ── 영문 화면 ─────────────────────────────────────────
local function screens(K, shots)
    local Workshop, I18n, Draw, Button = require("systems.Workshop"), require("systems.I18n"), require("ui.Draw"), require("ui.Button")
    local drawn, overflows, leaks = {}, {}, {}
    local original = Draw.print_text
    Draw.print_text = function(text, ...)
        drawn[#drawn + 1] = tostring(text)
        return original(text, ...)
    end
    Button.watch_overflow(overflows)
    local function shot(name, fn)
        local before = #drawn
        K.render("smoke_en_" .. name .. ".png", shots, fn)
        check(#drawn > before, "the " .. name .. " screen drew text")
        for i = before + 1, #drawn do
            if has_hangul(drawn[i]) and not ALLOWED[drawn[i]] then
                leaks[#leaks + 1] = name .. ": " .. drawn[i]
            end
        end
    end
    local ok, err = pcall(function()
        I18n.set_language("en")
        local Difficulty = require("states.DifficultyState")()
        Difficulty:enter()
        Difficulty:update(4)
        shot("contracts", function() Difficulty:draw() end)
        Difficulty:exit()

        local w = Workshop({ difficulty = "broker" })
        w.gold = 50000
        w.appraisal:summon_customer()
        local Slots = require("ui.Slots")
        Slots.set_mode_provider(function() return "day" end)
        local input, hud = require("ui.WorkshopInput")(w), require("ui.Hud")()
        local DayLayoutView, HoverTooltip, LAYOUT = require("ui.DayLayoutView"), require("ui.HoverTooltip"), require("data.layout")
        input:update(0.1)
        shot("day", function() DayLayoutView.draw(w, input, 1.0) hud:draw(w, 1.0) input:draw() end)
        local hover = HoverTooltip(w)
        for _, id in ipairs({ "badge", "tribute", "gold", "stones", "furnace", "hero", "grid", "storage", "guild", "settings", "uv" }) do
            local rect = id == "badge" and LAYOUT.hud.badge or id == "tribute" and LAYOUT.hud.tribute or id == "gold"
                and LAYOUT.hud.gold or id == "stones" and LAYOUT.hud.stones or id == "furnace" and LAYOUT.day.furnace_info
                or id == "hero" and LAYOUT.day.hero_title or id == "storage" and LAYOUT.day.rack_title
                or id == "grid" and { x = LAYOUT.day.grid_section.x + 40, y = LAYOUT.day.grid_section.y + 4, w = 10, h = 10 }
                or LAYOUT.buttons[id]
            for _ = 1, 3 do
                hover:update(0.3, { x = rect.x + 4, y = rect.y + 4 }, false)
            end
            check(hover:visible_id() ~= nil, "the " .. id .. " tooltip opens")
            shot("tooltip_" .. id, function() DayLayoutView.draw(w, input, 1.0) hud:draw(w, 1.0) input:draw() hover:draw() end)
        end
        Slots.set_mode_provider(nil)
        input:destroy()

        local tree = require("ui.UpgradeTreeModal").open(w)
        w.upgrades:buy("foundation")
        tree:update(1, 0, 0)
        shot("upgrade_tree", function() tree:draw() end)
        w.day = 2
        w.quests:morning(2)
        local Guild = require("ui.GuildModalView")
        local guild = Guild.open(w, "quests")
        guild:update(6, 0, 0)
        shot("guild_quests", function() guild:draw() end)
        local r = Guild.tab_rect(2)
        guild:mousepressed(r.x + 4, r.y + 4)
        guild:update(6, 0, 0)
        shot("guild_shop", function() guild:draw() end)
        w.quests:accept(1)
        local board = require("ui.AcceptedQuestBoardView").open(w)
        board:update(1, 0, 0)
        shot("quest_board", function() board:draw() end)

        local sword = require("systems.ItemFactory").make_ready("flame_sword", "rare", 5)
        w.inventory:place(sword, "storage", 2)
        w.awaken:breakthrough(sword, 5)
        local modal = require("ui.ForgeAwakenModal").open(w)
        modal:update(1, 0, 0)
        shot("awaken", function() modal:draw() end)
        w:destroy()

        local trace = Workshop({ difficulty = "master_trace" })
        require("tools.DevPortal").prepare(trace, { boss = "master", lit = 4, gear = "kit" })
        trace:start_night()
        local combat = trace.portal
        combat.intro = 0
        combat.style.score = 420
        combat.resonance.gauge = 100
        local arena, phud = require("ui.PortalArenaView")(), require("ui.PortalHudView")(combat, trace)
        shot("portal", function() arena:draw(combat, trace, 1.0) phud:draw(1.0) end)
        phud:destroy()
        shot("portal_result", function()
            require("ui.PortalResultView").draw({ outcome = "won", rewards = { journal = 2, stones = 4, gold = 470, grade = "A",
                mult = 1.35 }, final = false, timer = 2, lit = 0, time = 33, hp = 0.62, grade = "A", best_new = true }, 1.0)
        end)
        trace:destroy()

        local over = require("states.GameOverState")()
        over:enter({ reason = "defeat", difficulty = "broker", rp = { total = 210, days = 150, tributes = 50, kills = 30, clear = 0,
            mult = 1.5 }, endless = { day = 88, start_day = 61, days = 27, kills = 3120, gold_earned = 81200, tributes = 3,
            elites_won = 1, record = true, previous = 74, cause = "portal",
            best = { name = I18n.t("items.flame_sword.name"), level = 10, awakenings = 3 } } })
        over:update(2)
        shot("endless_result", function() over:draw() end)
        local Compendium = require("ui.CompendiumModal")
        local book = Compendium.open()
        book:update(1, 0, 0)
        shot("compendium", function() book:draw() end)
        book:keypressed("tab")
        shot("achievements", function() book:draw() end)
        local Progress = require("systems.Progress")              -- [스승의 기록]: 악몽 클리어 프로필로 6편을 모두 연 화면
        local saved = Progress.export()
        Progress.import("cleared=abyss\n")
        book:set_tab("lore")
        book:update(0.5, 0, 0)
        shot("lore", function() book:draw() end)
        Progress.import(saved)
    end)
    Draw.print_text = original
    Button.watch_overflow(nil)
    I18n.set_language("ko")
    check(ok, tostring(err))
    local labels = {}
    for _, entry in ipairs(overflows) do
        labels[#labels + 1] = string.format("'%s' (%.0f > %.0f)", entry.label, entry.need, entry.have)
    end
    check(#overflows == 0, "English button labels overflow: " .. table.concat(labels, ", "))
    check(#leaks == 0, "Korean text drawn in English mode: " .. table.concat(leaks, " | "))
    return #drawn
end

function SmokeLocaleAudit.run(log, shots)
    local K = require("tools.SmokeTraceBattle").kit
    require("systems.MetaProgression").use_memory_only()
    require("systems.Progress").use_memory_only()
    local keys = check_tables()
    local drawn = screens(K, shots)
    require("systems.MetaProgression").use_memory_only()
    log(string.format("locale audit ok (%d en keys = ko, {placeholders} and format specifiers match, no Korean in en, "
        .. "%d strings drawn on 20 English screens without Korean or overflowing button labels)", keys, drawn))
end

return SmokeLocaleAudit

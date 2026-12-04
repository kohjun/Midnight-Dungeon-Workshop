-- tools/SmokePatchBLore.lua
-- 개편 패치 B ⑤ 계약 해금 · 스승의 기록 검사 (tools/SmokePatchB 가 부른다 — systems/Progress · MasterLore · RunResult 계산 ·
-- ui/ContractCards · CompendiumModal [스승의 기록] 탭 · GameOverState · EndingState):
--   빈 프로필 = 기본 3계약 열림 · 악몽 잠김 · 5단계 봉인 · 기록 0 → 브로커 클리어 = 악몽 해금 + 단서 1편(새 기록) → 견습 클리어 = 단서 1편 →
--   악몽 클리어 = 5단계 해금 + 나머지 전부 / 예전 progress.txt(lore_seen 없음 · 베테랑만 · 브로커만)도 클리어 기록대로 열린다 · 읽음 왕복 /
--   잠긴 카드 문구 "1~3단계 중 하나" / 도감 탭 배지 → 탭을 열면 새 기록부터 고르고 읽음 → 배지 감소 / 기록마다 ko · en 3~5줄 · 상세 칸 안 /
--   결과 화면 줄 · 엔딩 배지 렌더. (--shots: smoke_contracts_patchb.png · smoke_compendium_lore.png · smoke_result_lore.png ·
--   smoke_ending_lore.png)

local SmokePatchBLore = {}

local function check(condition, message)
    if not condition then
        error("SmokePatchBLore: " .. message, 2)
    end
end

local function same(list, expected)
    if #list ~= #expected then
        return false
    end
    for i, id in ipairs(expected) do
        if list[i] ~= id then
            return false
        end
    end
    return true
end

local function check_unlocks(K, shots)
    local Progress, MasterLore, I18n = require("systems.Progress"), require("systems.MasterLore"), require("systems.I18n")
    Progress.use_memory_only()
    for _, id in ipairs({ "apprentice", "broker", "veteran" }) do
        check(Progress.is_unlocked(id), id .. " is open on a new profile")
    end
    check(not Progress.is_unlocked("abyss") and Progress.is_veiled("master_trace") and MasterLore.counts() == 0,
        "abyss locked, tier 5 veiled, no records on a new profile")
    check(require("ui.ContractCards").requirement_text("abyss") == I18n.t("title.any_base"), "the abyss card asks for any tier 1-3 clear")
    local state = require("states.DifficultyState")()
    state:enter()
    for _ = 1, 12 do
        state:update(0.1)
    end
    K.render("smoke_contracts_patchb.png", shots, function() state:draw() end)
    state:exit()
    local before = MasterLore.snapshot()
    local opened = Progress.mark_cleared("broker")
    check(same(opened, { "abyss" }) and same(MasterLore.newly_unlocked(before), { "torchless_survey" })
        and MasterLore.is_new("torchless_survey") and Progress.is_veiled("master_trace"), "a broker clear opens abyss + one clue")
    before = MasterLore.snapshot()
    Progress.mark_cleared("apprentice")
    check(same(MasterLore.newly_unlocked(before), { "cold_tea" }), "an apprentice clear opens its own clue")
    before = MasterLore.snapshot()
    opened = Progress.mark_cleared("abyss")
    check(same(opened, { "master_trace" }) and same(MasterLore.newly_unlocked(before), { "warm_sockets", "witness", "fee_ledger",
        "beyond_gate" }) and select(1, MasterLore.counts()) == 6, "a nightmare clear opens tier 5 and the whole archive")
    Progress.import("tutorial_done=1\ncleared=veteran\nplayer_name=\nmedals=\nportal_style=\n")          -- 예전 형식 (lore_seen 없음)
    check(Progress.is_unlocked("abyss") and MasterLore.is_new("warm_sockets") and select(1, MasterLore.counts()) == 1,
        "an old veteran profile keeps abyss and gets its clue")
    MasterLore.mark_seen("warm_sockets")
    local text = Progress.export()
    check(text:find("lore_seen=warm_sockets", 1, true) ~= nil, "read records are saved")
    Progress.import(text)
    check(not MasterLore.is_new("warm_sockets"), "read records survive a reload")
    Progress.import("tutorial_done=1\ncleared=broker\n")
    check(Progress.is_unlocked("abyss") and not Progress.is_unlocked("master_trace"), "an old broker-only profile now has abyss")
    Progress.use_memory_only()
end

local function check_texts()
    local I18n, Draw, LORE = require("systems.I18n"), require("ui.Draw"), require("data.master_lore")
    local area = require("ui.CompendiumModal").achievements_area()
    local width = area.w - 340 - 24 - 60
    for _, code in ipairs({ "ko", "en" }) do
        I18n.set_language(code)
        for _, id in ipairs(LORE.order) do
            local lines = I18n.list("lore.entries." .. id .. ".lines")
            check(#lines >= 3 and #lines <= 5 and I18n.t("lore.entries." .. id .. ".title") ~= "", code .. " " .. id .. " has 3-5 lines")
            local font, height = Draw.font({ role = "story", size = 17 }), 0
            for _, line in ipairs(lines) do
                local _, rows = font:getWrap(line, width)
                height = height + #rows * font:getHeight() * 1.45 + 10
            end
            check(height <= area.h - 124, code .. " " .. id .. " fits the record page")
        end
    end
    I18n.set_language("ko")
end

local function check_screens(K, shots)
    local Progress, MasterLore = require("systems.Progress"), require("systems.MasterLore")
    local CompendiumModal, CompendiumTabs, CompendiumLore = require("ui.CompendiumModal"), require("ui.CompendiumTabs"),
        require("ui.CompendiumLore")
    Progress.import("tutorial_done=1\ncleared=abyss\n")
    local book = CompendiumModal.open()
    check(CompendiumTabs.badge("lore") == 6, "six new records badge the tab")
    local tab = CompendiumModal.tab_rect(3)
    book:mousepressed(tab.x + tab.w / 2, tab.y + tab.h / 2)
    check(book.tab == "lore" and book._lore.selected == "cold_tea" and CompendiumTabs.badge("lore") == 5,
        "opening the tab reads the first new record")
    local card = CompendiumLore.card_rect(CompendiumModal.achievements_area(), 6)
    book:mousepressed(card.x + card.w / 2, card.y + card.h / 2)
    check(book._lore.selected == "beyond_gate" and not MasterLore.is_new("beyond_gate"), "clicking a record opens and reads it")
    book:update(0.5, 0, 0)
    K.render("smoke_compendium_lore.png", shots, function() book:draw() end)
    Progress.import("tutorial_done=1\ncleared=apprentice\n")
    local locked = CompendiumModal.open()
    locked:set_tab("lore")
    check(locked._lore.selected == "cold_tea", "a one-clue profile opens its clue")
    local second = CompendiumLore.card_rect(CompendiumModal.achievements_area(), 2)
    locked:mousepressed(second.x + 10, second.y + 10)
    K.render(nil, false, function() locked:draw() end)          -- 잠긴 기록: 자물쇠 + 해금 조건
    local result = { reason = "victory", ending = "relocation", difficulty = "abyss", name = "-", day = 120, days_survived = 120,
        tributes_paid = 12, gold = 9000, gold_earned = 90000, kills = 2400, items_lost = 3, seed = 7, unlocked = { "master_trace" },
        lore_new = { "witness", "fee_ledger", "beyond_gate" }, rp = { total = 900, days = 600, tributes = 200, kills = 100, clear = 0, mult = 3 } }
    local over = require("states.GameOverState")()
    over:enter(result)
    over:update(2)
    K.render("smoke_result_lore.png", shots, function() over:draw() end)
    over:exit()
    local ending = require("states.EndingState")()
    ending:enter(result)
    for _ = 1, 40 do
        ending:update(0.1)
    end
    K.render("smoke_ending_lore.png", shots, function() ending:draw() end)
    ending:exit()
    Progress.use_memory_only()
end

function SmokePatchBLore.run(K, shots)
    check_unlocks(K, shots)
    check_texts()
    check_screens(K, shots)
end

return SmokePatchBLore

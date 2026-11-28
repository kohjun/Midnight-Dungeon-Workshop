-- tools/SmokePatchDBoard.lua
-- 패치 D-1 화면 검사 2 (tools/SmokePatchDScreens 가 부른다):
--   ① 경매장: 세션 전에는 탭 정중앙 안내판 + 그 안 가운데 큰 [경매 시작] · 등장 매물 4줄(data 의 범위 숫자, 가운뎃점 없음) ·
--      열 수 있을 때만 버튼 둘레 금빛 번짐 → 오늘 끝(used) = 같은 안내판 · 버튼 어둡게 · 번짐 없음 → 세션 중 = 시간 띠 · 매물 줄
--   ② 정산 분석판(ui/NightSummaryView): 유물 9개 + 주인공 → 판에 들어가는 줄 수만큼 + "그 외" 합산 · 점유율 합 100 · 판이 정산 버튼을
--      가리지 않는다 · 한국어 / 영문 · 줄이 적은 밤 · 빈 밤
--   (--shots: smoke_d1_auction_idle.png · smoke_d1_auction_used.png · smoke_d1_auction_live.png · smoke_d1_dawn_graph.png ·
--    smoke_d1_dawn_graph_en.png · smoke_d1_dawn_graph_small.png)

local SmokePatchDBoard = {}

local function check(condition, message)
    if not condition then
        error("SmokePatchDBoard: " .. message, 2)
    end
end

local K = require("tools.SmokeTraceBattle").kit

local function check_auction(shots)
    local Workshop, LAYOUT, AUCTION = require("systems.Workshop"), require("data.layout"), require("data.auction")
    local GuildAuctionTab, Hero = require("ui.GuildAuctionTab"), require("ui.GuildAuctionHero")
    local A = LAYOUT.guild.auction
    local s = GuildAuctionTab.start_rect()
    check(math.abs(s.x + s.w / 2 - (A.top.x + A.top.w / 2)) <= 2, "[Open auction] sits on the tab's centre line")
    check(s.x >= A.hero.x and s.x + s.w <= A.hero.x + A.hero.w and s.y >= A.hero.y and s.y + s.h <= A.hero.y + A.hero.h,
        "[Open auction] sits inside the centre panel")
    local lots = Hero.lots()
    check(#lots == 4, "four lot teasers")
    for _, lot in ipairs(lots) do
        check(not lot.text:find("·", 1, true) and not lot.text:find("{", 1, true), "lot teaser is filled and has no '·': " .. lot.text)
    end
    check(lots[2].text:find(tostring(AUCTION.level_range[2]), 1, true) ~= nil, "the forge teaser reads the data range")
    local w = Workshop({ difficulty = "broker" })
    local view = require("ui.GuildModalView").open(w, "auction")
    view:update(0.4, 0, 0)
    local ok, err = pcall(function()
        local idle = K.render("smoke_d1_auction_idle.png", shots, function() view:draw() end)
        w.auction.used_today = AUCTION.per_day
        view:update(0.1, 0, 0)
        local used = K.render("smoke_d1_auction_used.png", shots, function() view:draw() end)
        check(w.auction:block() == "auction.used", "after today's session the auction is used up")
        local ring = { s.x - 8, s.y + 8, 5, s.h - 16 }          -- 버튼 왼쪽 맥동 테두리 자리
        check(K.brightness(idle, ring[1], ring[2], ring[3], ring[4]) > K.brightness(used, ring[1], ring[2], ring[3], ring[4]) + 0.04,
            "the open-able button glows, the used-up one does not")
        w.auction.used_today = 0
        check(w.auction:start(), "the session opens")
        w.auction:update(AUCTION.first_post + 6)
        view:update(0.1, 0, 0)
        K.render("smoke_d1_auction_live.png", shots, function() view:draw() end)
        check(#w.auction.listings >= 1, "lots are listed while the session runs")
    end)
    w:destroy()
    if not ok then
        error(err, 0)
    end
end

local WEAPONS = { "flame_sword", "lightning_orb", "storm_rod", "frost_crossbow", "inferno_musket", "hex_scythe", "cursed_dagger",
    "midas_gauntlet", "coin_golem" }

local function fill_meter(meter, count)
    local ItemFactory = require("systems.ItemFactory")
    for i = 1, count do
        local item = ItemFactory.make_ready(WEAPONS[i], i % 3 == 0 and "legendary" or "rare", (i * 2) % 7)
        item.star = i == 1 and 3 or 1
        for k = 1, 3 + (count - i) do
            meter:add(item, 40 + (count - i) * 9, k % 3 == 0)
        end
    end
    meter:add("hero", 220, true)
    meter:add("hero", 60, false)
end

local function graph(w, ui, name, shots)
    local DawnSummary = require("ui.DawnSummary")
    local dawn = DawnSummary(w, ui.hud)
    dawn:_open()
    local g = DawnSummary.graph_rect()
    dawn:mousepressed(g.x + g.w / 2, g.y + g.h / 2)
    check(dawn.graph_open, "[Damage graph] opens the analysis panel")
    dawn:update(0.1)
    K.render(name, shots, function() dawn:draw() end)
    dawn:keypressed("escape")
    check(not dawn.graph_open and dawn.state == "open", "Esc still closes only the graph (" .. tostring(name) .. ": "
        .. tostring(dawn.graph_open) .. " " .. tostring(dawn.state) .. ")")
    dawn:destroy()
end

local function check_graph(shots)
    local Workshop, NightSummaryView = require("systems.Workshop"), require("ui.NightSummaryView")
    local DawnSummary, P, Settings = require("ui.DawnSummary"), require("data.layout").dawn_summary, require("systems.Settings")
    check(P.detail.y + P.detail.h <= DawnSummary.graph_rect().y and P.detail.y >= require("data.layout").top_bar.h,
        "the analysis panel stays clear of the HUD and the summary buttons")
    local w = Workshop({ difficulty = "broker" })
    local ui = K.attach_ui(w)
    local ok, err = pcall(function()
        w.gold = w.gold + 100000
        check(w:start_night(), "the night starts (the dawn summary lives in the night phase)")
        fill_meter(w.meter, #WEAPONS)
        local capacity = NightSummaryView.capacity(P.detail)
        local list, max, others = w.meter:split(capacity)
        check(#list == capacity - 1 and others ~= nil and others.count == #WEAPONS + 1 - (capacity - 1),
            "too many rows: the top rows plus one 'others' row")
        local shares, damage = 0, 0
        for _, entry in ipairs(list) do
            shares, damage = shares + entry.damage / w.meter.total, damage + entry.damage
            check(entry.damage <= max, "rows run from the most damage down")
        end
        check(math.abs(shares + others.damage / w.meter.total - 1) < 1e-9 and math.abs(damage + others.damage - w.meter.total) < 1e-6,
            "rows and 'others' add up to the night's total")
        graph(w, ui, "smoke_d1_dawn_graph.png", shots)
        Settings.set("language", "en")
        graph(w, ui, "smoke_d1_dawn_graph_en.png", shots)
        Settings.set("language", "ko")
        w.meter:reset()
        fill_meter(w.meter, 2)
        local few, _, none = w.meter:split(capacity)
        check(#few == 3 and none == nil, "a quiet night lists every row without an 'others' row")
        graph(w, ui, "smoke_d1_dawn_graph_small.png", shots)
        w.meter:reset()
        graph(w, ui, nil, false)
    end)
    Settings.set("language", "ko")
    ui.destroy()
    w:destroy()
    if not ok then
        error(err, 0)
    end
end

function SmokePatchDBoard.run(log, shots)
    check_auction(shots)
    check_graph(shots)
end

return SmokePatchDBoard

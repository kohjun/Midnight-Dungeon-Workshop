-- tools/SmokeGuildOverhaul.lua
-- 3차 길드 통합 검사 (SmokeTest 가 SmokeQuests 다음에 실행 — 그리기는 SmokeTraceBattle 의 kit):
--   ① 아침 자동 오픈(ui/MorningGuild): 갱신일(2 · 4 · 7 · 10 …)에 고를 의뢰가 있으면 반드시 고르는 창("guild_pick") · 받을 보상만
--      있으면 닫을 수 있는 창("guild") · 하루 한 번 · 튜토리얼 · 포탈 원정일 · 다른 창이 열려 있으면 열지 않음
--   ② 3택1 화면: 카드 3장 [수락] 클릭 → 그 카드 "오늘 맡은 의뢰" · 나머지 마감 · 다시 눌러도 그대로 · 달성한 의뢰 [보상 수령] 클릭
--   ③ 엘리나(클릭에만 반응): 3포즈 원화(있으면) · 카드를 가리키기만 하면 그대로 · 카드 클릭 = present + pick_quest · 수락 = thanks →
--      thanks_hold 뒤 idle · 상점 칸 호버 = 그대로 · 칸 클릭 = 황금 선택 + pick_<품목> · [구매] = thanks_buy · 골드 부족 = sorry_gold ·
--      원화가 없으면 실루엣으로도 그려짐 · 길드 창 탭은 [길드 의뢰] [길드 상점] 2개
--   ④ 개조 설계도 창(ui/UpgradeTreeModal — 길드 밖): 처음엔 기초 정비만 공개 — 미공개 노드의 이름 · 효과 · 가격 문구가 화면에 전혀
--      없다 → 기초 정비를 클릭해 개조하면 다음 가지 노드의 이름 · 가격이 공개되고 살 수 있다 · 예전 id(grid · wall) 호출 호환
--   ⑤ 핀 게시판(ui/AcceptedQuestBoardView): 맡은 의뢰가 없으면 안내 쪽지 · 맡은 의뢰만 꽂힘(후보 X) · 달성하면 [보상 수령] 클릭 =
--      골드 · [길드 의뢰 보기] = 닫히며 길드 창으로 (redirect)
--   ⑥ 갱신일 아침 창(must_pick): 셋 중 하나를 수락할 때까지 ESC · [닫기]로 닫히지 않음 (엘리나 재촉) → 수락하면 닫힘
--   (예전 저장 이전은 tools/SmokeUpgradeTree)
--   (--shots: smoke_elina_contact.png · smoke_guild_quests.png · smoke_guild_shop.png · smoke_guild_tree_locked.png ·
--    smoke_guild_tree_open.png · smoke_quest_board_empty.png · smoke_quest_board.png)

local SmokeGuildOverhaul = {}

local function check(condition, message)
    if not condition then
        error("SmokeGuildOverhaul: " .. message, 2)
    end
end

local function kit()
    return require("tools.SmokeTraceBattle").kit
end

local function click(view, r)
    view:mousepressed(r.x + r.w / 2, r.y + r.h / 2)
end

-- draw() 가 찍은 글자 모으기 (Draw.text 를 잠시 감싼다)
local function texts(draw)
    local Draw, seen = require("ui.Draw"), {}
    local original = Draw.text
    Draw.text = function(text, ...)
        seen[#seen + 1] = tostring(text)
        return original(text, ...)
    end
    local ok, err = pcall(kit().render, nil, false, draw)
    Draw.text = original
    assert(ok, err)
    return table.concat(seen, "\n")
end

local function check_auto_open()
    local Workshop, MorningGuild = require("systems.Workshop"), require("ui.MorningGuild")
    local opened = nil
    local overlays = { any_open = function() return opened ~= nil end, open = function(_, kind) opened = kind end }
    local w = Workshop({ difficulty = "broker" })
    local morning = MorningGuild(w)
    w.day = 4
    w.quests:roll(4)
    check(morning:update(overlays) and opened == "guild_pick", "a refresh morning opens the guild window that needs a pick")
    opened = nil
    check(not morning:update(overlays) and opened == nil, "only once per morning")
    w.day = 5
    w.quests:accept(1)
    w.quests.board[1].state = "done"
    check(morning:update(overlays) and opened == "quests", "a reward waiting to be collected opens the pin board")
    w:destroy()
    local resumed = Workshop({ difficulty = "broker" })            -- 갱신일 낮에 고르지 않은 채 이어 하면 바로 고르는 창
    resumed.day = 7
    resumed.quests:roll(7)
    opened = nil
    check(MorningGuild(resumed):update(overlays) and opened == "guild_pick", "resuming an unpicked refresh day forces the pick at once")
    resumed:destroy()
    local tutorial = Workshop({ difficulty = "apprentice", tutorial = true })
    tutorial:begin()
    local quiet = MorningGuild(tutorial)
    tutorial.day = 2
    tutorial.quests:roll(2)
    opened = nil
    check(not quiet:update(overlays) and opened == nil, "no auto-open during the tutorial")
    tutorial:destroy()
    require("systems.Progress").use_memory_only()
    require("systems.Progress").mark_cleared("abyss")
    local trace = Workshop({ difficulty = "master_trace" })
    local portal = MorningGuild(trace)
    trace.day = 30
    trace.quests:roll(30)
    check(not portal:update(overlays) and opened == nil, "no auto-open on a portal expedition day")
    trace:destroy()
    require("systems.Progress").use_memory_only()        -- 진행도를 처음 상태로 (뒤 검사 · 시나리오가 그 상태에서 시작)
    local spare, GuildModalView = Workshop({ difficulty = "broker" }), require("ui.GuildModalView")
    local view = GuildModalView.open(spare, "quests")
    view:keypressed("escape")
    check(view.closed, "one ESC closes the window")
    spare.day = 2
    spare.quests:roll(2)
    view = GuildModalView.open(spare, "quests", { must_pick = true })      -- 갱신일 아침 창: 고를 때까지 닫히지 않는다
    view:update(0.1, 0, 0)
    view:keypressed("escape")
    click(view, GuildModalView.close_rect())
    check(not view.closed and view:locked() and view.clerk.line_kind == "pick_required", "refresh morning: ESC and [Close] stay locked")
    click(view, view:tab_view():accept_rect(3))
    view:update(0.1, 0, 0)
    view:keypressed("escape")
    check(spare.quests.offers[3].state == "taken" and not view:locked() and view.closed, "after picking one, the window closes")
    spare:destroy()
end

local function check_quest_tab(shots)
    local Workshop, GuildModalView, I18n = require("systems.Workshop"), require("ui.GuildModalView"), require("systems.I18n")
    local w = Workshop({ difficulty = "broker" })
    w.day = 6
    w.quests:roll(6)
    local view = GuildModalView.open(w, "quests")
    view:update(0.5, 0, 0)
    local tab = view:tab_view()
    local r = tab:card_rect(2)
    local greeting = view.clerk.line_kind
    view:update(0.1, r.x + r.w / 2, r.y + 40)
    check(view.clerk.line_kind == greeting and view.clerk.pose ~= "present", "hovering a card does not move Elina")
    view:mousepressed(r.x + r.w / 2, r.y + 40)
    check(view.clerk.pose == "present" and view.clerk.line_kind == "pick_quest", "clicking a card: Elina presents it")
    click(view, tab:accept_rect(2))
    check(w.quests.offers[2].state == "taken" and w.quests.offers[1].state == "closed" and w.quests.offers[3].state == "closed",
        "[Accept] takes card 2 and closes the others")
    check(view.clerk.pose == "thanks" and view.clerk.line_kind == "thanks_accept", "Elina thanks you for accepting")
    click(view, tab:accept_rect(1))
    check(w.quests.offers[1].state == "closed" and #w.quests.board == 1, "a closed card cannot be taken")
    view:update(require("data.guild_clerk").thanks_hold + 0.1, 0, 0)
    check(view.clerk.pose == "idle", "after thanks_hold Elina returns to idle")
    kit().render("smoke_guild_quests.png", shots, function() view:draw() end)
    local shown = texts(function() view:draw() end)            -- 의뢰 탭: 진행 줄 · 골드/일수/유지비 줄 대신 DAY 갱신 패널
    check(shown:find(I18n.t("guild_ui.refresh.day", { day = 7 }), 1, true) and not shown:find(I18n.t("guild_ui.in_progress"), 1, true)
        and not shown:find(I18n.t("guild_ui.header", { gold = w.gold, stones = w.tempering_stones,
        date = require("ui.CalendarText").full(w) }), 1, true), "the request tab shows the DAY refresh panel (next DAY 7), no strips/header")
    w:destroy()
end

local function check_shop_and_clerk(shots, missing_assets)
    local Workshop, GuildModalView, GuildShopTab = require("systems.Workshop"), require("ui.GuildModalView"), require("ui.GuildShopTab")
    local SpriteBank, ART = require("ui.SpriteBank"), require("data.art")
    for _, name in ipairs(ART.clerk.order) do
        check((SpriteBank.image(name) ~= nil) == (not missing_assets), name .. " art follows the asset state")
    end
    if shots and not missing_assets then                 -- 3포즈 컨택트 시트 (어두운 카운터 배경)
        kit().render("smoke_elina_contact.png", true, function()
            for i, name in ipairs(ART.clerk.order) do
                local image = SpriteBank.image(name)
                local s = 600 / image:getHeight()
                love.graphics.setColor(1, 1, 1, 1)
                love.graphics.draw(image, 60 + (i - 1) * 410, 680, 0, s, s, 0, image:getHeight())
            end
        end)
    end
    local w = Workshop({ difficulty = "broker" })
    w.supplies.uv = 40
    local view = GuildModalView.open(w, "quests")
    check(#GuildModalView.TABS == 3 and GuildModalView.TABS[3] == "auction" and GuildModalView.open(w, "upgrades").tab == "quests", "the guild window has three tabs: requests, shop, auction")
    click(view, GuildModalView.tab_rect(2))
    check(view.tab == "shop" and view.clerk.line_kind == "tab_shop", "switching tabs: Elina introduces the shop")
    local slot = GuildShopTab.slot_rect(2)
    view:update(0.1, slot.x + 20, slot.y + 20)
    check(view.clerk.line_kind == "tab_shop" and view:tab_view().selected == nil, "hovering a shelf item changes nothing")
    click(view, GuildShopTab.buy_rect())
    check(w.supplies.uv == 40, "[Buy] does nothing before an item is picked")
    click(view, slot)
    check(view:tab_view().selected == "uv_pack" and view.clerk.line_kind == "pick_uv_pack" and view.clerk.pose == "present",
        "clicking a shelf item selects it and Elina introduces it")
    click(view, GuildShopTab.buy_rect())
    check(w.supplies.uv > 40 and view.clerk.line_kind == "thanks_buy" and view.clerk.pose == "thanks", "buying: Elina thanks you")
    view:update(0.6, 0, 0)
    kit().render("smoke_guild_shop.png", shots, function() view:draw() end)
    w.gold, w.supplies.water = 5, 30
    click(view, GuildShopTab.slot_rect(1))
    click(view, GuildShopTab.buy_rect())
    check(view.clerk.line_kind == "sorry_gold", "too little gold: Elina consoles you")
    local data = kit().render(nil, false, function() view:draw() end)
    local counter = require("data.layout").guild.counter
    check(kit().brightness(data, counter.x + 60, counter.y + 200, counter.w - 120, 200) > 0.15, "Elina (art or silhouette) is drawn")
    w:destroy()
end

local function check_tree(shots)
    local Workshop, UpgradeTreeModal, UpgradeTreeView, I18n = require("systems.Workshop"), require("ui.UpgradeTreeModal"),
        require("ui.UpgradeTreeView"), require("systems.I18n")
    local UPGRADES = require("data.upgrades")
    local w = Workshop({ difficulty = "broker" })
    w.gold = 3000
    local view = UpgradeTreeModal.open(w)
    local tab = view.tree
    check(view.kind == "upgrades", "the blueprint window is its own window (not a guild tab)")
    for _, id in ipairs(UPGRADES.order) do
        check(w.upgrades:is_revealed(id) == (id == "foundation"), id .. ": only the groundwork is revealed at first")
    end
    local shown = texts(function() view:draw() end)
    for _, id in ipairs({ "lens_tune", "conduit", "wall", "synergy", "vanguard" }) do
        check(not shown:find(I18n.t("upgrades." .. id .. ".name"), 1, true), id .. " name stays hidden behind ???")
    end
    tab:select("synergy")
    shown = texts(function() view:draw() end)
    check(shown:find(I18n.t("guild_ui.hidden_body"), 1, true) and not shown:find(I18n.t("upgrades.synergy.levels.1"), 1, true)
        and not shown:find(I18n.t("guild_ui.upgrade", { cost = UPGRADES.nodes.synergy.levels[1].cost }), 1, true),
        "a hidden node shows no effect or price")
    kit().render("smoke_guild_tree_locked.png", shots, function() view:draw() end)
    local cx, cy = UpgradeTreeView.node_center("foundation")
    view:mousepressed(cx, cy)
    check(tab.selected == "foundation", "clicking a node selects it")
    click(view, UpgradeTreeView.upgrade_rect())
    check(w.upgrades:is_owned("foundation"), "[Upgrade] buys the groundwork")
    for _, id in ipairs({ "lens_tune", "conduit", "wall" }) do
        check(w.upgrades:is_revealed(id) and w.upgrades:can_buy(id), id .. " is revealed and buyable after its parent")
    end
    check(not w.upgrades:is_revealed("synergy"), "grandchildren stay hidden")
    check(w.upgrades:buy("grid") and w:is_cell_open(9) and w.upgrades:buy("lens_tune"), "legacy id 'grid' still buys the conduit node")
    shown = texts(function() view:draw() end)
    check(shown:find(I18n.t("upgrades.conduit.name"), 1, true) ~= nil or shown:find(I18n.t("upgrades.foundation.name"), 1, true) ~= nil,
        "revealed nodes show their names")
    tab:select("synergy")
    view:update(0.4, 0, 0)
    kit().render("smoke_guild_tree_open.png", shots, function() view:draw() end)
    if shots then                                                -- 다 개조한 설계도 (갈래 배치를 눈으로 본다)
        w.gold = 1e9
        for _, id in ipairs(UPGRADES.order) do
            while w.upgrades:can_buy(id) do w.upgrades:buy(id) end
        end
        view:update(3, 0, 0)
        kit().render("smoke_guild_tree_full.png", shots, function() view:draw() end)
    end
    w:destroy()
end

-- 수락한 의뢰 핀 게시판: 빈 게시판 안내 · 맡은 의뢰만 · [보상 수령] · [길드 의뢰 보기]
local function check_board(shots)
    local Workshop, Board, I18n = require("systems.Workshop"), require("ui.AcceptedQuestBoardView"), require("systems.I18n")
    local w = Workshop({ difficulty = "broker" })
    local q = w.quests
    local board = Board.open(w)
    board:update(0.5, 0, 0)
    check(board.kind == "quests" and #board.entries == 0 and texts(function() board:draw() end):find(I18n.t("board.empty"), 1, true),
        "no accepted request: the board shows the empty note (offers are not pinned)")
    kit().render("smoke_quest_board_empty.png", shots, function() board:draw() end)
    for _, day in ipairs({ 2, 4, 7 }) do                         -- 주기마다 하나씩(2 · 4 · 7일): 지난 의뢰가 진행 중이어도 계속 받는다
        w.day = day
        check(q:morning(day) > 0 and q:accept(1), "take a request on refresh day " .. day)
    end
    q.board[3].state = "done"
    board:update(0.5, 0, 0)
    local guild = require("ui.GuildModalView").open(w, "quests")
    check(guild:update(0.1, 0, 0) == nil and #board.entries == 3 and board:button_rect(3) ~= nil,
        "three held requests are pinned (the finished one has [Collect])")
    kit().render("smoke_quest_board.png", shots, function() board:draw() end)
    q.board[1].deadline, q.board[2].deadline = 99, w.day         -- 하나만 기한을 넘긴다
    q:settle_night()
    check(board:update(0.1, 0, 0) == nil and guild:update(0.1, 0, 0) == nil and q.board[2].state == "failed" and #board.entries == 2,
        "an overdue (failed) request drops off the board at once")
    local gold = w.gold
    click(board, board:button_rect(2))
    check(q.board[3].state == "claimed" and w.gold > gold, "[Collect] on the pinned card pays the reward")
    click(board, Board.guild_rect())
    check(board.closed and board.redirect == "guild", "[Guild Requests] closes the board and asks for the guild window")
    w:destroy()
end

-- 영구 스탯이 넓혀 둔 진열장 노드 · 결계 유지비 날 밤에 달성한 보상 · 잘못된 index
local function check_rule_edges()
    local Workshop, WorkshopUpgrades, DayCycle = require("systems.Workshop"), require("systems.WorkshopUpgrades"), require("systems.DayCycle")
    local w = Workshop({ difficulty = "broker" })
    local up = WorkshopUpgrades(w, 2)
    check(up:grid_stage() == 2 and up:is_revealed("conduit") and up:can_buy("foundation"),
        "a grid pre-expanded by the permanent stat shows its node (not ???) and the root stays buyable")
    up:destroy()
    w.day = 10
    local quest = w.quests:post("expose_fraud", 10)
    check(quest ~= nil and w.quests:accept(1), "post and take a request on an upkeep day")
    w.quests.board[1].progress = w.quests.board[1].target
    w.quests:_complete(w.quests.board[1])
    check(not w.quests:claim(99) and w.quests.board[1].state == "done", "a stale index never claims another request")
    w.gold = w.tribute:amount_for(10) - w.quests.board[1].reward.gold
    check(w:start_night() and w.tribute:is_paid(10), "[Close Shop] on the upkeep day pays the upkeep")
    DayCycle.finish_night(w)
    check(w.result == nil and w.quests.board[1].state == "claimed",
        "a reward waiting for [Collect] is settled before the D-0 upkeep payment (no eviction)")
    w:destroy()
end

function SmokeGuildOverhaul.run(log, shots, missing_assets)
    check_auto_open()
    check_quest_tab(shots)
    check_shop_and_clerk(shots, missing_assets)
    check_tree(shots)
    check_rule_edges()
    check_board(shots)
    log("guild overhaul ok (morning auto-open rules + ESC, 3-pick cards close the rest, collect on the strip, three tabs, Elina "
        .. "click-only (card/shelf pick, accept, buy, sorry), blueprint window: ??? nodes reveal after their parent, legacy ids, "
        .. "pin board (empty note, held only, collect, guild redirect), refresh-morning pick lock, "
        .. "meta-expanded grid node, rewards settled before the D-0 upkeep payment)")
end

return SmokeGuildOverhaul

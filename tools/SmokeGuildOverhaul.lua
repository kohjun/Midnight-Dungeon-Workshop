-- tools/SmokeGuildOverhaul.lua
-- 3차 길드 통합 검사 (SmokeTest 가 SmokeQuests 다음에 실행 — 그리기는 SmokeTraceBattle 의 kit):
--   ① 아침 자동 오픈(ui/MorningGuild): 고를 의뢰 · 받을 보상이 있으면 길드 창 [길드 의뢰] 탭 · 하루 한 번 · 튜토리얼 · 포탈 원정일 ·
--      다른 창이 열려 있으면 열지 않음 · ESC 한 번으로 닫힘
--   ② 3택1 화면: 카드 3장 [수락] 클릭 → 그 카드 "오늘 맡은 의뢰" · 나머지 마감 · 다시 눌러도 그대로 · 달성한 의뢰 [보상 수령] 클릭
--   ③ 엘리나: 3포즈 원화(있으면) · 카드 호버 = present + hover_quest · 수락 = thanks + thanks_accept → thanks_hold 뒤 idle ·
--      상점 구매 = thanks_buy · 골드 부족 클릭 = sorry_gold · 개조 = thanks_upgrade · 원화가 없으면 실루엣으로도 그려짐
--   ④ 개조 트리: 처음엔 기초 정비만 공개 — 미공개 노드의 이름 · 효과 · 가격 문구가 화면에 전혀 없다 → 기초 정비를 클릭해 개조하면
--      다음 가지 노드의 이름 · 가격이 공개되고 살 수 있다 · 예전 id(grid · wall) 호출 호환
--   ⑤ 예전 저장(버전 5): 목록형 개조 _levels → 트리 단계(선행 노드 채움) · 의뢰 게시판 → 진행 중만
--   (--shots: smoke_elina_contact.png · smoke_guild_quests.png · smoke_guild_shop.png · smoke_guild_tree_locked.png ·
--    smoke_guild_tree_open.png)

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
    check(morning:update(overlays) and opened == "guild", "a new morning with offers opens the guild window")
    opened = nil
    check(not morning:update(overlays) and opened == nil, "only once per morning")
    w.day = 5
    w.quests:roll(5)
    w.quests:accept(1)
    w.quests.board[1].state = "done"
    check(morning:update(overlays) and opened == "guild", "a reward waiting to be collected also opens it")
    w:destroy()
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
    local spare = Workshop({ difficulty = "broker" })
    local view = require("ui.GuildModalView").open(spare, "quests")
    view:keypressed("escape")
    check(view.closed, "one ESC closes the window")
    spare:destroy()
end

local function check_quest_tab(shots)
    local Workshop, GuildModalView = require("systems.Workshop"), require("ui.GuildModalView")
    local w = Workshop({ difficulty = "broker" })
    w.day = 6
    w.quests:roll(6)
    local view = GuildModalView.open(w, "quests")
    view:update(0.5, 0, 0)
    local tab = view:tab_view()
    local r = tab:card_rect(2)
    view:update(0.1, r.x + r.w / 2, r.y + 40)
    check(view.clerk.pose == "present" and view.clerk.line_kind == "hover_quest", "hovering a card: Elina presents it")
    click(view, tab:accept_rect(2))
    check(w.quests.offers[2].state == "taken" and w.quests.offers[1].state == "closed" and w.quests.offers[3].state == "closed",
        "[Accept] takes card 2 and closes the others")
    check(view.clerk.pose == "thanks" and view.clerk.line_kind == "thanks_accept", "Elina thanks you for accepting")
    click(view, tab:accept_rect(1))
    check(w.quests.offers[1].state == "closed" and #w.quests.board == 1, "a closed card cannot be taken")
    view:update(require("data.guild_clerk").thanks_hold + 0.1, 0, 0)
    check(view.clerk.pose == "idle", "after thanks_hold Elina returns to idle")
    kit().render("smoke_guild_quests.png", shots, function() view:draw() end)
    w.quests.board[1].state = "done"
    view:update(0.1, 0, 0)
    local gold = w.gold
    click(view, tab:strip_button_rect(1))
    check(w.quests.board[1].state == "claimed" and w.gold > gold and view.clerk.line_kind == "thanks_reward",
        "[Collect] on the progress strip pays the reward")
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
    click(view, GuildModalView.tab_rect(2))
    check(view.tab == "shop" and view.clerk.line_kind == "tab_shop", "switching tabs: Elina introduces the shop")
    click(view, GuildShopTab.buy_rect(2))
    check(w.supplies.uv > 40 and view.clerk.line_kind == "thanks_buy" and view.clerk.pose == "thanks", "buying: Elina thanks you")
    view:update(0.6, 0, 0)
    kit().render("smoke_guild_shop.png", shots, function() view:draw() end)
    w.gold, w.supplies.water = 5, 30
    click(view, GuildShopTab.buy_rect(1))
    check(view.clerk.line_kind == "sorry_gold", "too little gold: Elina consoles you")
    local data = kit().render(nil, false, function() view:draw() end)
    local counter = require("data.layout").guild.counter
    check(kit().brightness(data, counter.x + 60, counter.y + 200, counter.w - 120, 200) > 0.15, "Elina (art or silhouette) is drawn")
    w:destroy()
end

local function check_tree(shots)
    local Workshop, GuildModalView, GuildUpgradeTab, I18n = require("systems.Workshop"), require("ui.GuildModalView"),
        require("ui.GuildUpgradeTab"), require("systems.I18n")
    local UPGRADES = require("data.upgrades")
    local w = Workshop({ difficulty = "broker" })
    w.gold = 3000
    local view = GuildModalView.open(w, "upgrades")
    local tab = view:tab_view()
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
        and not shown:find(I18n.t("guild_ui.upgrade", { cost = 380 }), 1, true), "a hidden node shows no effect or price")
    kit().render("smoke_guild_tree_locked.png", shots, function() view:draw() end)
    local cx, cy = GuildUpgradeTab.node_center("foundation")
    view:mousepressed(cx, cy)
    check(tab.selected == "foundation", "clicking a node selects it")
    click(view, GuildUpgradeTab.upgrade_rect())
    check(w.upgrades:is_owned("foundation") and view.clerk.line_kind == "thanks_upgrade", "[Upgrade] buys the groundwork; Elina thanks")
    for _, id in ipairs({ "lens_tune", "conduit", "wall" }) do
        check(w.upgrades:is_revealed(id) and w.upgrades:can_buy(id), id .. " is revealed and buyable after its parent")
    end
    check(not w.upgrades:is_revealed("synergy"), "grandchildren stay hidden")
    check(w.upgrades:buy("grid") and w:is_cell_open(11) and w.upgrades:buy("lens_tune"), "legacy id 'grid' still buys the conduit node")
    shown = texts(function() view:draw() end)
    check(shown:find(I18n.t("upgrades.conduit.name"), 1, true) ~= nil or shown:find(I18n.t("upgrades.foundation.name"), 1, true) ~= nil,
        "revealed nodes show their names")
    tab:select("synergy")
    view:update(0.4, 0, 0)
    kit().render("smoke_guild_tree_open.png", shots, function() view:draw() end)
    w:destroy()
end

local function check_migration()
    local RunSave, Workshop = require("systems.RunSave"), require("systems.Workshop")
    local w = Workshop({ difficulty = "broker" })
    local data = RunSave.snapshot(w)
    w:destroy()
    local base_hp = data.fields.max_hp
    data.version = 5
    data.systems.upgrades = { _levels = { grid = 2, lens = 3, brush = 1, furnace = 1, wall = 0 } }
    data.systems.quests = { board = {
        { id = "expose_fraud", kind = "expose", category = "appraisal", risk = "low", state = "pending", progress = 0, target = 3,
            posted = 1, deadline = 3, reward = { gold = 70, stones = 1, discount = 0, repair = 0 }, penalty = 35 },
        { id = "overclock_trial", kind = "overclock", category = "combat", risk = "mid", state = "accepted", progress = 0, target = 14,
            posted = 1, deadline = 2, reward = { gold = 60, stones = 2, discount = 0, repair = 0 }, penalty = 30 },
    } }
    local loaded = RunSave.deserialize(RunSave.serialize(data))
    check(loaded ~= nil and loaded.version == RunSave.VERSION, "a version 5 save still loads")
    local back = RunSave.resume(loaded, Workshop)
    local up = back.upgrades
    check(up:rank("conduit") == 2 and up:rank("lens_tune") == 1 and up:rank("precision") == 1 and up:rank("furnace") == 1
        and up:rank("wall") == 1 and up:rank("foundation") == 1 and back.upgrades:grid_stage() == 3,
        "old upgrade levels map onto the tree (parents filled in)")
    check(back.max_hp == base_hp + 30, "filled-in parents add their wall HP (groundwork +10 · wall rank 1 +20)")
    check(#back.quests.board == 1 and back.quests.board[1].state == "accepted" and #back.quests.offers == 0,
        "old quest board keeps only accepted requests")
    back:destroy()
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
    check(w:start_night(), "the upkeep night starts")
    DayCycle.finish_night(w)
    check(w.result == nil and w.quests.board[1].state == "claimed",
        "a reward waiting for [Collect] is settled before the dawn upkeep (no eviction)")
    w:destroy()
end

function SmokeGuildOverhaul.run(log, shots, missing_assets)
    check_auto_open()
    check_quest_tab(shots)
    check_shop_and_clerk(shots, missing_assets)
    check_tree(shots)
    check_migration()
    check_rule_edges()
    log("guild overhaul ok (morning auto-open rules + ESC, 3-pick cards close the rest, collect on the strip, Elina poses & lines "
        .. "for hover/accept/buy/upgrade/sorry, hidden ??? nodes reveal after their parent, legacy ids, v5 save migration + parent HP, "
        .. "meta-expanded grid node, rewards settled before the dawn upkeep)")
end

return SmokeGuildOverhaul

-- tools/SmokeGuildScenario.lua
-- 입력 시나리오 E · F (tools/SmokeScenario 가 C 다음에 붙인다) — 길드 동선을 실제 입력으로:
--   E. [공방 개조] → 길드를 거치지 않는 설계도 창(ui/UpgradeTreeModal) → 기초 정비 노드 클릭 · [개조] → 진열장 확장(conduit) 노드 ·
--      [개조] → 3x3 → ESC 로 닫힘(시스템 메뉴 X)
--   F. 새 의뢰 후보를 띄우고 [의뢰] 배지 → [의뢰] = 수락한 의뢰 핀 게시판(ui/AcceptedQuestBoardView) → [길드 의뢰 보기] →
--      길드 창 의뢰 탭 → 첫 카드 [수락] → [닫기] → [길드] → 상점 탭 → 연마석 칸 클릭(엘리나 소개) · [구매] → ESC

local SmokeGuildScenario = {}

function SmokeGuildScenario.build(S, workshop)
    local StateManager = require("core.StateManager")
    local GuildModalView = require("ui.GuildModalView")
    local GuildShopTab = require("ui.GuildShopTab")
    local UpgradeTreeView = require("ui.UpgradeTreeView")
    local AcceptedQuestBoardView = require("ui.AcceptedQuestBoardView")
    local steps = {}
    local function add(...)
        for _, entry in ipairs({ ... }) do
            steps[#steps + 1] = entry
        end
    end

    -- E. 공방 개조: [공방 개조] = 설계도 창 → 기초 정비 노드 → 진열장 확장(conduit) 노드
    local function menu()
        return StateManager.current():get_menu()
    end
    local function menu_kind()
        return menu() and menu().kind
    end
    local function node_rect(id)
        local x, y = UpgradeTreeView.node_center(id)
        return { x = x - 4, y = y - 4, w = 8, h = 8 }
    end
    add(S.call("grant test gold", function() workshop().gold = 4000 end))
    add(S.button("upgrades"), S.wait(10), S.check("[Upgrades] opens the blueprint window directly (not the guild)", function()
        return menu_kind() == "upgrades" and menu().tree ~= nil
    end), S.shot("workshop_upgrade"))
    add(S.click_rect(node_rect("foundation"), "select the groundwork node"), S.click_rect(UpgradeTreeView.upgrade_rect(), "buy groundwork"),
        S.expect_event("upgrades:purchased"))
    add(S.click_rect(node_rect("conduit"), "select the conduit node"), S.click_rect(UpgradeTreeView.upgrade_rect(), "buy grid expansion"),
        S.expect_event("upgrades:purchased"))
    add(S.check("grid expanded to 3x3", function() return workshop().upgrades:grid_stage() == 2 end), S.shot("upgrade_tree"))
    add(S.press("escape"), S.wait(3), S.check("ESC closes the blueprint window (no system menu)", function()
        return StateManager.current():get_modal() == nil and menu() == nil
    end), S.wait(5), S.shot("grid_expanded"))

    -- F. [의뢰] = 수락한 의뢰 핀 게시판 → [길드 의뢰 보기] = 길드 창 의뢰 탭: 새 후보 하나 수락 / [길드] → 상점 탭
    local function quest_tab()
        return menu():tab_view()
    end
    add(S.call("post fresh guild offers", function()
        local w = workshop()
        w.quests.picked_cycle = nil
        w.quests:roll(w.day)
    end), S.wait(10), S.check("the [Quests] badge counts the pick", function()
        return StateManager.current():get_input():button("quests")._opts.badge() >= 1
    end), S.shot("quest_badge"))
    add(S.button("quests"), S.wait(15), S.check("[Quests] opens the pin board of accepted requests", function()
        return menu_kind() == "quests" and menu().entries ~= nil
    end), S.shot("quest_pin_board"))
    add(S.click_rect(AcceptedQuestBoardView.guild_rect(), "board: [Guild Requests]"), S.wait(6),
        S.check("[Guild Requests] on the board opens the guild window on the request tab", function()
            return menu_kind() == "guild" and menu().tab == "quests"
        end), S.shot("quest_board"))
    add(S.click_fn("accept the first guild request", function() return quest_tab():accept_rect(1) end), S.expect_event("quest:accepted"),
        S.wait(10), S.shot("quest_accepted"))
    add(S.click_rect(GuildModalView.close_rect(), "close the guild window"), S.wait(5))
    add(S.button("guild"), S.wait(15), S.check("[Guild] opens as a pausing window with three tabs (requests · shop · auction)", function()
        return menu_kind() == "guild" and #GuildModalView.TABS == 3 and GuildModalView.TABS[3] == "auction"
    end), S.click_rect(GuildModalView.tab_rect(2), "guild: shop tab"), S.wait(3))
    add(S.click_rect(GuildShopTab.slot_rect(4), "shelf: pick the tempering stone"), S.wait(3),
        S.check("picking a shelf item: Elina introduces it", function()
            return quest_tab().selected == "tempering_stone" and menu().clerk.line_kind == "pick_tempering_stone"
        end), S.shot("guild_window"))
    add(S.click_rect(GuildShopTab.buy_rect(), "buy the tempering stone"), S.expect_event("economy:stones_changed"),
        S.check("the guild sells tempering stones", function() return workshop().tempering_stones >= 1 end))
    add(S.press("escape"), S.wait(5), S.check("ESC closes the guild window", function() return menu_kind() == nil end))

    return steps
end

return SmokeGuildScenario

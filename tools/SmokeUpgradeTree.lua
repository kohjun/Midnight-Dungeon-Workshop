-- tools/SmokeUpgradeTree.lua
-- 공방 개조 설계도 트리 헤드리스 검사 (SmokeTest 가 SmokeSummons 다음에 실행): 34노드 · 95단계 · 여섯 갈래 배치(겹침 없음) ·
-- 끝 노드는 선행 노드 둘 다 · 손님 유입(하루 손님 +) · 전용 보관함 확장(칸 +) ⇒ 보관함 수익 · 과부하 출력(과부하 연사 배율 +) ·
-- 효과 수치는 data 에서 읽는다 · 보급 창고(아침 보충 +%p · systems/Supplies) · 길드 장부(새 의뢰 보상 골드 배율 · systems/QuestRules) ·
-- 진열 조명(일일 수익 배율 · systems/DayCycle) · 야간 경계(주인공 감지 범위 · systems/LaneHeroAI) · 끝 노드가 더 센 값으로 덮어쓴다.
-- 제련: 명장의 모루 → 숙련 제련(용광로 골드 비용 배율 · systems/Forge) + 보호 부적(파괴 확률 배율) ⇒ 전설의 장인 /
-- 방벽과 공방주: 갑주(주인공 방어 · HP) → 가벼운 걸음(이동속도) · 망치 단련(공격) + 야간 경계 ⇒ 전위 결전.
-- 예전 저장: 버전 5(목록형 _levels → 트리 · 선행 채움 · 의뢰 게시판 → 진행 중만) · 버전 7(13노드 단계 → 같은 효과 단계)
-- (설계도 창 화면 · 비공개 노드 문구는 tools/SmokeGuildOverhaul)

local SmokeUpgradeTree = {}

local BALANCE = require("data.balance")

local function check(condition, message)
    if not condition then
        error("SmokeUpgradeTree: " .. message, 2)
    end
end

-- 넓힌 임시 거치대: 한 줄 최대 max_cols 칸, 넘치는 칸은 아랫줄 (칸끼리 안 겹치고 거치대 상자 안)
local function check_rack_rows(count)
    local Slots, LAYOUT = require("ui.Slots"), require("data.layout")
    local section, row = LAYOUT.day.storage_section, LAYOUT.day.storage_slots
    Slots.set_mode_provider(function() return "day" end, function() return count end)
    local cols = Slots.storage_columns()
    check(cols == math.min(count, row.max_cols) and count > row.max_cols, "the widened rack holds " .. row.max_cols .. " per row")
    local rects = {}
    for index = 1, count do
        local x, y, w, h = Slots.rect("storage", index)
        rects[index] = { x = x, y = y, w = w, h = h }
        check(x >= section.x and x + w <= section.x + section.w and y >= section.y and y + h + 16 <= section.y + section.h,
            "rack cell " .. index .. " sits inside the rack box with room for the hint line")
        check(Slots.at(x + w / 2, y + h / 2) == "storage", "rack cell " .. index .. " is hit-testable")
    end
    local wrap = rects[cols + 1]
    check(wrap.x == rects[1].x and wrap.y >= rects[1].y + rects[1].h, "the next cell wraps to a new row under the first")
    check(rects[cols].y == rects[1].y, "the first row stays on one line")
    Slots.set_mode_provider(nil)
end

-- 설계도 트리: 32노드 · 91단계, 끝 노드는 선행 둘 다, 새 효과 (아침 보충 · 의뢰 보수 · 진열 수익 · 주인공 감지 범위 · 손님 · 거치대 · 과부하)
local function check_tree_effects()
    local Workshop = require("systems.Workshop")
    local UPGRADES = require("data.upgrades")
    local QuestRules = require("systems.QuestRules")
    local LaneHeroAI = require("systems.LaneHeroAI")
    local ranks = 0
    for _, id in ipairs(UPGRADES.order) do
        ranks = ranks + #UPGRADES.nodes[id].levels
    end
    local N = UPGRADES.nodes
    local function last(id, key) return N[id].levels[#N[id].levels][key] end
    check(#UPGRADES.order == 34 and ranks == 95, "the blueprint has 34 nodes / 95 ranks, got " .. #UPGRADES.order .. " / " .. ranks)
    local w = Workshop({ difficulty = "broker" })
    w.gold = 100000
    local function max_out(id)
        while w.upgrades:next_level(id) ~= nil do
            check(w.upgrades:buy(id), "buy " .. id)
        end
    end
    for _, id in ipairs({ "foundation", "lens_tune", "precision", "haggle", "supply_cache", "salvage", "guild_ledger" }) do
        max_out(id)
    end
    check(not w.upgrades:is_revealed("rare_finds"), "rare finds sit behind foot traffic")
    w.supplies:spend("uv", 100)
    w.supplies:morning_refill()
    check(math.abs(w.supplies.uv - (BALANCE.supplies.morning_refill + last("supply_cache", "refill_bonus"))) < 0.01,
        "supply cache rank 3 refills its bonus each morning")
    local spec = require("data.quests").quests.expose_fraud
    local quest = QuestRules.build("expose_fraud", w, 2, require("core.RNG").stream("quests"))
    local ledger = last("guild_ledger", "quest_reward_mult")
    local plain = math.max(spec.reward.gold, (w.tribute:base_for(w.tribute:next_due(2)) or 0) * spec.reward.share)
    check(quest.reward.gold == math.floor(plain * ledger + 0.5), "the guild ledger raises new request gold x" .. ledger)
    local cap, rack = w.appraisal:daily_cap(), w.inventory:size("storage")
    max_out("customer_flow")
    check(w.appraisal:daily_cap() == cap + last("customer_flow", "summon_cap") and w.upgrades:is_revealed("rare_finds"),
        "foot traffic raises the daily guest cap and reveals rare finds")
    for _, id in ipairs({ "conduit", "synergy", "display_income", "wall", "hero_drill" }) do
        max_out(id)
    end
    check(w.upgrades:stat("income_mult", 1) == last("display_income", "income_mult") and w.upgrades:stat("synergy_mult", 1) == last("synergy", "synergy_mult"),
        "display lamps raise income, synergy boost raises synergy")
    check(not w.upgrades:is_revealed("storage_income"), "an end node needs both parents (display lamps + storage extension)")
    max_out("rack_expand")
    check(w.inventory:size("storage") == rack + last("rack_expand", "storage_bonus"), "the storage extension adds slots")
    check(w.upgrades:is_revealed("storage_income"), "both parents reveal the end node")
    max_out("storage_income")
    check(w.upgrades:stat("storage_income", 0) == last("storage_income", "storage_income"), "storage income pays its full share")
    check_rack_rows(w.inventory:size("storage"))
    local rate = w.overclock_rules.rate_mult
    local ai = w.combat.hero.ai
    ai:reset()
    local monster = { x = ai.x + LaneHeroAI.engage_range() + 30, radius = 10 }
    check(not ai:in_range(monster), "a monster just past the base engage range is ignored")
    max_out("night_watch")
    check(ai:in_range(monster), "night watch widens the hero's engage range")
    check(not w.upgrades:is_revealed("vanguard") and not w.upgrades:is_revealed("resonance_core"), "end nodes wait for both parents")
    for _, id in ipairs({ "furnace", "master_forge", "cooling", "durability" }) do
        max_out(id)
    end
    local stones = w.shop:remaining("tempering_stone")
    max_out("stone_supply")
    check(w.shop:remaining("tempering_stone") == stones + last("stone_supply", "stone_limit"), "stone supply raises the daily guild stone limit")
    max_out("overclock_tune")
    check(math.abs(w.overclock_rules.rate_mult - (rate + last("overclock_tune", "overclock_rate_bonus"))) < 1e-9,
        "overclock output raises the lever fire-rate multiplier")
    check(not w.upgrades:is_revealed("vanguard"), "the vanguard stand waits for hammer drills")
    max_out("hero_might")
    check(w.upgrades:is_revealed("vanguard") and w.upgrades:is_revealed("resonance_core"), "every end node opens")
    max_out("resonance_core")
    check(w.upgrades:stat("synergy_mult", 1) == last("resonance_core", "synergy_mult") and w.upgrades:stat("wear_mult", 1) == last("resonance_core", "wear_mult")
        and w.upgrades:stat("forge_bonus", 0) == last("master_forge", "forge_bonus"),
        "end nodes override with their stronger values")
    w:destroy()
end

-- 제련 · 공방주 연장 가지: 용광로 비용 x0.85 · 파괴 확률 x0.4(줄어든 몫은 하락) · 주인공 방어 +10 · HP +30 · 이속 +15% · 공격 +6 ·
-- 전설의 장인(보호 부적 + 망치 단련 — 공격 x1.14 · 성공률 +17%p)
local function check_hero_forge_branches()
    local Workshop = require("systems.Workshop")
    local HeroStats = require("systems.HeroStats")
    local FORGE, N = require("data.forge"), require("data.upgrades").nodes
    local function last(id, key) return N[id].levels[#N[id].levels][key] end
    local item = require("systems.ItemFactory").make_ready("flame_sword", "common", 6)
    local w = Workshop({ difficulty = "broker" })
    w.gold = 100000
    local function max_out(id)
        while w.upgrades:next_level(id) ~= nil do
            check(w.upgrades:buy(id), "buy " .. id)
        end
    end
    local gold_before = w.forge:cost(item)
    local destroy_before = w.forge:odds(item).destroy
    local base = HeroStats.compute(w)
    for _, id in ipairs({ "foundation", "furnace", "master_forge" }) do
        max_out(id)
    end
    check(w.upgrades:is_revealed("forge_thrift") and w.upgrades:is_revealed("forge_ward") and not w.upgrades:is_revealed("legend_smith"),
        "the master's anvil opens skilled smelting and the ward charm, the artisan needs both")
    max_out("forge_thrift")
    check(w.forge:cost(item) == math.floor(FORGE.levels[7].gold * last("forge_thrift", "forge_cost_mult") + 0.5) and w.forge:cost(item) < gold_before,
        "skilled smelting cuts the furnace gold cost")
    check(not w.upgrades:is_revealed("legend_smith"), "skilled smelting alone does not reveal the artisan")
    max_out("forge_ward")
    local odds = w.forge:odds(item)
    check(w.forge:destroy_cut() == last("forge_ward", "destroy_cut") and odds.destroy < destroy_before * 0.7, "the ward charm cuts the break chance")
    check(math.abs(odds.success + odds.keep + odds.down + odds.destroy - 1) < 1e-6, "odds still add up to 1 (the cut moves into drops)")
    for _, id in ipairs({ "hero_drill", "night_watch", "hero_armor", "hero_stride" }) do
        max_out(id)
    end
    local after = HeroStats.compute(w)
    check(after.defense >= base.defense + last("hero_armor", "hero_defense") - 1e-6 or after.defense == require("data.hero").caps.defense,
        "owner's mail adds defense")
    check(after.max_hp == base.max_hp + last("hero_drill", "hero_hp") + last("hero_armor", "hero_hp"), "drills and mail raise the hero's HP")
    check(math.abs(after.move_speed / base.move_speed - (1 + last("hero_stride", "hero_speed"))) < 1e-6, "light step adds move speed")
    check(w.upgrades:is_revealed("legend_smith"), "both forging parents reveal the legendary artisan")
    max_out("hero_might")
    max_out("vanguard")
    local mid = HeroStats.compute(w).attack
    max_out("legend_smith")
    check(math.abs(HeroStats.compute(w).attack / mid - last("legend_smith", "hero_attack_mult") / last("vanguard", "hero_attack_mult")) < 1e-6
        and w.upgrades:stat("forge_bonus", 0) == last("legend_smith", "forge_bonus"), "the legendary artisan overrides hero attack and forge success")
    w:destroy()
end

-- 설계도 배치: 선행이 먼저 오는 order · 갈래마다 영역(왼쪽/오른쪽 · 행) 안 · 노드끼리 · 연결선과 다른 노드가 안 겹친다 ·
-- 갈래 이름이 이름 칸 두 줄 안 (ko · en) · 트리가 오른쪽 상세 칸을 넘지 않는다
local function check_layout()
    local UPGRADES, View, Zones = require("data.upgrades"), require("ui.UpgradeTreeView"), require("ui.UpgradeTreeZones")
    local L, Draw, I18n, Settings = require("data.layout").upgrade_tree, require("ui.Draw"), require("systems.I18n"), require("systems.Settings")
    local N, r, seen = UPGRADES.nodes, L.tree.radius, {}
    local zone_of = {}
    for _, zone in ipairs(UPGRADES.zones) do
        zone_of[zone.branch] = zone
    end
    for index, id in ipairs(UPGRADES.order) do
        for _, parent in ipairs(N[id].parents) do
            check(seen[parent], id .. " comes after its parent " .. parent)
        end
        seen[id] = index
        local cx, cy = View.node_center(id)
        local zone, col = zone_of[N[id].branch], N[id].pos[1]
        check(cx + r < L.detail.x, id .. " stays left of the detail panel")
        if zone == nil then
            check(col == UPGRADES.root_col, id .. " (root) sits in the middle column")
        else
            local box, label = Zones.rect(zone), Zones.label_rect(zone)
            check((zone.side == "left") == (col < UPGRADES.root_col) and col ~= UPGRADES.root_col, id .. " sits on its branch's side")
            check(cy - r >= box.y and cy + r + L.tree.tick + 4 <= box.y + box.h and cx - r >= box.x and cx + r <= box.x + box.w,
                id .. " sits inside its branch zone")
            check(cx + r < label.x or cx - r > label.x + label.w, id .. " leaves room for the branch name")
        end
    end
    local count = 0
    for _ in pairs(N) do count = count + 1 end
    check(count == #UPGRADES.order, "every node is listed in order once")
    for _, a in ipairs(UPGRADES.order) do
        local ax, ay = View.node_center(a)
        for _, b in ipairs(UPGRADES.order) do
            local bx, by = View.node_center(b)
            check(a == b or (ax - bx) ^ 2 + (ay - by) ^ 2 > (2 * r + 8) ^ 2, a .. " and " .. b .. " do not overlap")
        end
        for _, parent in ipairs(N[a].parents) do
            local px, py = View.node_center(parent)
            local dx, dy = ax - px, ay - py
            for _, other in ipairs(UPGRADES.order) do
                if other ~= a and other ~= parent then
                    local ox, oy = View.node_center(other)
                    local t = math.max(0, math.min(1, ((ox - px) * dx + (oy - py) * dy) / (dx * dx + dy * dy)))
                    local qx, qy = px + dx * t - ox, py + dy * t - oy
                    check(qx * qx + qy * qy > (r + 3) ^ 2, "the " .. parent .. " -> " .. a .. " line clears " .. other)
                end
            end
        end
    end
    for _, code in ipairs({ "ko", "en" }) do
        Settings.set("language", code)
        for _, zone in ipairs(UPGRADES.zones) do
            local font, w, text = Draw.font("label"), Zones.label_rect(zone).w, I18n.t("guild_ui.branch." .. zone.branch)
            local _, rows = font:getWrap(text, w)
            local joined = {}
            for i, row in ipairs(rows) do
                check(font:getWidth(row) <= w, zone.branch .. " name row fits (" .. code .. ")")
                joined[i] = row:gsub("%s+$", "")
            end
            check(#rows <= 2 and table.concat(joined, " ") == text, zone.branch .. " name wraps on word breaks in two lines (" .. code .. ")")
        end
    end
    Settings.set("language", "ko")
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
    check(up:rank("conduit") == 2 and up:rank("lens_tune") == 3 and up:rank("precision") == 3 and up:rank("furnace") == 2
        and up:rank("wall") == 0 and up:rank("foundation") == 1 and back.upgrades:grid_stage() == 3,
        "old upgrade levels map onto the tree (same effects, parents filled in)")
    local N = require("data.upgrades").nodes
    check(back.max_hp == base_hp + N.foundation.levels[1].max_hp_bonus, "filled-in parents add their wall HP (groundwork)")
    check(#back.quests.board == 1 and back.quests.board[1].state == "accepted" and #back.quests.offers == 0,
        "old quest board keeps only accepted requests")
    back:destroy()
end

-- 버전 7 저장(13노드 · 20단계 트리): 노드 단계를 같은 효과의 단계로 — 방벽 3단계(75) → 5단계 · 용광로 2 → 3 · 흥정 1 → 3
local function check_v7_ranks()
    local RunSave, Workshop = require("systems.RunSave"), require("systems.Workshop")
    local w = Workshop({ difficulty = "broker" })
    local data = RunSave.snapshot(w)
    w:destroy()
    data.version = 7
    data.fields.max_hp = data.fields.max_hp + 85                  -- 예전 기초 정비 10 + 방벽 3단계 75 가 이미 들어간 값
    data.systems.upgrades = { _ranks = { foundation = 1, wall = 3, furnace = 2, lens_tune = 1, haggle = 1, conduit = 1 } }
    local back = RunSave.resume(RunSave.deserialize(RunSave.serialize(data)), Workshop)
    local up, N = back.upgrades, require("data.upgrades").nodes
    check(up:rank("wall") == 5 and up:rank("furnace") == 3 and up:rank("haggle") == 3 and up:rank("lens_tune") == 3
        and up:stat("max_hp_bonus", 0) == N.foundation.levels[1].max_hp_bonus + N.wall.levels[5].max_hp_bonus
        and up:stat("forge_bonus", 0) == N.furnace.levels[3].forge_bonus and back.max_hp == data.fields.max_hp,
        "a version 7 tree keeps the same effects on the bigger tree (no extra HP)")
    back:destroy()
end

function SmokeUpgradeTree.run(log)
    require("core.RNG").set_seed(7272)
    check_layout()
    check_tree_effects()
    check_hero_forge_branches()
    check_migration()
    check_v7_ranks()
    log("upgrade tree ok (34 nodes / 95 ranks in 6 related branches both sides of the groundwork, no overlaps, stone supply +, "
        .. "end nodes need both parents, morning refill, request gold, daily guests +, storage slots + and storage income, "
        .. "overclock rate +, income, engage, end nodes override, forge cost, break guard, hero def/hp/speed/attack, "
        .. "v5 list + v7 tree saves keep their effects)")
end

return SmokeUpgradeTree

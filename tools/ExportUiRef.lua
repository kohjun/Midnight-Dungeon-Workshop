-- tools/ExportUiRef.lua
-- Figma 리디자인용 "Before" 화면 6장 (1280x720 PNG)을 프로젝트의 _research/figma_before/ 에 저장한다 (개발 도구 — 게임 규칙을 바꾸지 않는다).
--   lovec . --smoke-test --only ExportUiRef
-- 실제 화면 상태(states/RunState · DifficultyState)를 만들어 그대로 그린다 — 세이브는 스모크 테스트처럼 메모리 전용.
--   01_day_workshop · 02_guild_shop · 03_auction · 04_upgrade_tree · 05_night_battle · 06_contract_select
-- 화면 후처리(ui/PostFx — 비네트 · 색보정 · 글로우)는 StateManager 바깥 단계라 여기에는 실리지 않는다 (UI 원본 색 그대로).

local ExportUiRef = {}

local LG = love.graphics
local DT = 1 / 60
local OUT = "_research/" .. (os.getenv("UI_REF_DIR") or "figma_after")     -- Before 를 다시 뽑을 때만 UI_REF_DIR=figma_before

local function save(name, draw)
    local canvas = LG.newCanvas(1280, 720)
    LG.push("all")
    LG.setCanvas({ canvas, stencil = true })
    LG.clear(0, 0, 0, 1)
    LG.setColor(1, 1, 1, 1)
    draw()
    LG.setCanvas()
    LG.pop()
    local data = canvas:newImageData()
    local bytes = data:encode("png"):getString()
    data:release()
    canvas:release()
    local path = love.filesystem.getSource() .. "/" .. OUT .. "/" .. name
    local file = assert(io.open(path, "wb"), "ExportUiRef: cannot write " .. path)
    file:write(bytes)
    file:close()
    return path
end

local function item(w, id, area, index, spec, level)
    local made = require("entities.Item")(id, spec or { grade = "rare" })
    made.owned, made.cleaned, made.contamination = true, true, 0
    made.revealed.grade, made.revealed.flaw, made.revealed.complete = true, true, true
    made.level = level or 0
    w.inventory:place(made, area, index)
    return made
end

local function step(state, seconds)
    for _ = 1, math.max(1, math.floor(seconds / DT + 0.5)) do
        state:update(DT)
    end
end

local function click(view, r)
    view:mousepressed(r.x + r.w / 2, r.y + r.h / 2)
end

-- 중반 공방: 3x3 진열장 · 무기와 증폭기 · 보관함 · 주인공 장비 · 손님
local function new_run()
    local state = require("states.RunState")()
    state:enter({ difficulty = "broker", seed = 4242 })
    local w = state:get_workshop()
    w:add_gold(2400, "test")
    w:add_stones(4, "test")
    w.upgrades:buy("foundation")
    w.upgrades:buy("conduit")
    item(w, "lightning_orb", "grid", 7, { grade = "unique" }, 3)
    item(w, "mana_crystal", "grid", 8, { grade = "rare" })
    item(w, "frost_crossbow", "grid", 13, { grade = "rare" }, 5)
    item(w, "golden_chalice", "grid", 14, { grade = "legendary" })
    item(w, "cursed_dagger", "grid", 18, { grade = "rare" }, 1)
    item(w, "tuning_fork", "storage", 1, { grade = "common" })
    item(w, "inferno_musket", "hero", 1, { grade = "rare" }, 2)
    item(w, "guild_plate", "hero", 3, { grade = "rare" })
    w.supplies.uv, w.supplies.water = 62, 48
    return state, w
end

local function close(state)
    state:exit()
    require("ui.Slots").set_mode_provider(nil)
end

local function day_workshop()
    local state, w = new_run()
    if w.appraisal:bench_item() == nil then
        w.appraisal:summon_customer()
    end
    state:mousemoved(1276, 716)
    step(state, 1)
    save("01_day_workshop.png", function() state:draw() end)     -- 손님 초상의 등장 연출은 처음 그린 시각부터 — 한 번 그려 둔다
    step(state, 4)
    state._overlays.modal, state._overlays.menu = nil, nil
    local path = save("01_day_workshop.png", function() state:draw() end)
    close(state)
    return path
end

local function guild_shop()
    local Tab = require("ui.GuildShopTab")
    local state, w = new_run()
    w.supplies.uv = 20
    step(state, 3.5)
    state._overlays.modal, state._overlays.menu = nil, nil
    state._overlays:open("guild")
    local view = state:get_menu()
    view:set_tab("shop")
    click(view, Tab.slot_rect(2))
    click(view, Tab.buy_rect())              -- 한 번 사 두면 다음 가격의 오름 배지가 보인다
    click(view, Tab.buy_rect())
    state:mousemoved(40, 700)
    step(state, 3.5)
    local path = save("02_guild_shop.png", function() state:draw() end)
    close(state)
    return path
end

local function auction()
    local Tab = require("ui.GuildAuctionTab")
    local state, w = new_run()
    step(state, 3.5)
    state._overlays.modal, state._overlays.menu = nil, nil
    assert(w.auction:start(), "ExportUiRef: the auction did not open")
    step(state, 3.2)                          -- 시작 알림이 지나간 뒤 매물을 채운다
    local lot = require("systems.ItemFactory").make_ready("storm_rod", "rare", 4)
    lot.star = 2
    w.auction.listings = {
        { kind = "sell", item = lot, price = 1234, ratio = 0.95, life = 14, max_life = 16 },
        { kind = "sell", catalyst = "mid", price = 400, ratio = 1.1, life = 9, max_life = 12 },
        { kind = "buy", proto_id = "frost_crossbow", min_star = 1, min_level = 0, ratio = 1.05, life = 12, max_life = 14 },
        { kind = "buy", proto_id = "flame_sword", min_star = 1, min_level = 0, ratio = 1.0, life = 6, max_life = 12 },
    }
    state._overlays:open("guild")
    state:get_menu():set_tab("auction")
    local row = Tab.row_rect(1)
    state:mousemoved(row.x + 120, row.y + row.h / 2)
    step(state, 0.6)
    local path = save("03_auction.png", function() state:draw() end)
    close(state)
    return path
end

local function upgrade_tree()
    local state, w = new_run()
    w:add_gold(6000, "test")
    for _, id in ipairs({ "lens_tune", "wall", "aim", "cooling", "forge_tune", "haggle", "drill", "supply_cache", "conduit" }) do
        pcall(w.upgrades.buy, w.upgrades, id)
    end
    step(state, 3.5)
    state._overlays.modal, state._overlays.menu = nil, nil
    state._overlays:open("upgrades")
    local view = state:get_menu()
    view.tree:select("conduit")
    state:mousemoved(40, 700)
    step(state, 0.6)
    local path = save("04_upgrade_tree.png", function() state:draw() end)
    close(state)
    return path
end

local function night_battle()
    local MonsterBuffs, LAYOUT = require("systems.MonsterBuffs"), require("data.layout")
    local state, w = new_run()
    w.day = 20
    w.max_hp, w.hp = 100, 74
    step(state, 0.2)
    state._overlays.modal, state._overlays.menu = nil, nil
    assert(w:start_night(), "ExportUiRef: the night did not start")
    step(state, 3.2)                          -- 도선이 다 켜지고 알림이 지나간다
    local combat = w.combat
    combat.monsters = {}
    local y = LAYOUT.night.field.y + LAYOUT.night.field.h * 0.55
    local function put(id, x, yy)
        local m = require("entities.Monster")(id, x, yy, 1, 0, 1, LAYOUT.night.field_scale)
        m.speed, m.hp = 0, m.max_hp * 0.7
        combat.monsters[#combat.monsters + 1] = m
        return m
    end
    local caster = put("slime", 1010, y - 40)
    local goblins = { put("goblin", 900, y - 70), put("goblin", 935, y + 34), put("goblin", 1085, y + 40) }
    local ogre = put("ogre", 800, y)
    put("mid_artillery", 1100, y - 60)
    for _, g in ipairs(goblins) do MonsterBuffs.apply(g, "shield_1hit") end
    for _, id in ipairs({ "shield_1hit", "atk_x2", "def_x2", "self_fortify" }) do MonsterBuffs.apply(ogre, id) end
    MonsterBuffs.give_skill(caster, "ally_shield_3", nil, 0)
    caster.skill.state, caster.skill.timer, caster.skill.last_targets, caster.skill.since = "telegraph", 0.25, goblins, 0.2
    state:mousemoved(40, 700)
    state._motion:update(DT, combat)
    local path = save("05_night_battle.png", function() state:draw() end)
    close(state)
    return path
end

local function contract_select()
    local state = require("states.DifficultyState")()
    state:enter()
    for _ = 1, 30 do
        state:update(0.1)
    end
    local path = save("06_contract_select.png", function() state:draw() end)
    state:exit()
    return path
end

function ExportUiRef.run(log)
    local dir = (love.filesystem.getSource() .. "/" .. OUT):gsub("/", "\\")
    os.execute('if not exist "' .. dir .. '" mkdir "' .. dir .. '"')
    for _, export in ipairs({ day_workshop, guild_shop, auction, upgrade_tree, night_battle, contract_select }) do
        log("ui ref: %s", export())
    end
end

return ExportUiRef

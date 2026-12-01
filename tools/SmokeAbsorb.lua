-- tools/SmokeAbsorb.lua
-- 무기 흡수 조작 검사 (tools/SmokeEvolution 이 끝에 부른다 — ui/AbsorbSelect · StorageMenu · StorageMenuActions · WorkshopInput):
--   ① 우클릭 메뉴: 진열장 · 주인공 장비창 · 거치대 무기 = [흡수] 줄이 있는 메뉴 / 진열장 유물 · 작업대 = 예전 빠른 교체 · 재료가 없으면 [흡수] 어둡게
--   ② 재료 고르기: 진열장 · 장비창 · 거치대 · 작업대의 같은 무기 · 같은 계열이 후보(다른 계열 · 유물 제외) · 여러 개 클릭 · 다시 누르면 빠짐 ·
--      위조 거절 · 5성이 되는 만큼만 · Esc / 우클릭 / [취소] = 아무것도 안 바뀜 · 고르는 동안 단축키 · 공방 버튼 잠김
--   ③ [선택 완료] → 빨려 듦(ui:absorb_pull 한 번) → 닿는 순간 하나씩 흡수 · 그동안 입력 잠김 · 아침 자동 창 대기 · 밤 / 다른 창 = 마저 흡수
--   ④ 끌어 놓기: 작업대 → 바로 빨려 듦 / 진열장 · 장비창 무기를 끌었거나 보관함 무기를 진열장 · 장비창 무기에 놓음 → 그 재료가
--      골라진 채 열림 + [자리 교체](흡수 없이 맞바꿈 — 보관함 ↔ 진열장도) ·
--      메뉴의 [무기 교체] 는 같은 무기여도 흡수하지 않는다
--   이어서 tools/SmokeHoverInfo (경매 · 돌발 용사 호버 · 도구 자동 꺼짐)
--   (--shots: smoke_absorb_menu.png · smoke_absorb_select.png · smoke_absorb_swap.png · smoke_absorb_pull.png · smoke_absorb_land.png)

local SmokeAbsorb = {}

local DT = 1 / 60

local function check(condition, message)
    if not condition then
        error("SmokeAbsorb: " .. message, 2)
    end
end

local function weapon(w, id, area, index, spec)
    local item = require("entities.Item")(id, spec or { grade = "legendary" })      -- 전설 = 5성까지 (등급 상한)
    item.owned, item.cleaned, item.contamination = true, true, 0
    item.revealed.grade, item.revealed.flaw, item.revealed.complete = true, true, true
    w.inventory:place(item, area, index)
    return item
end

-- 낮 공방 + 실제 연출 계층. click(area, index, 버튼) · press(사각형) · drag(…) · step(초)
local function scene(K)
    local Slots = require("ui.Slots")
    local w = require("systems.Workshop")({ difficulty = "broker" })
    w:add_gold(5000, "test")
    w.upgrades:buy("foundation")
    w.upgrades:buy("conduit")
    local ui = K.attach_ui(w)
    local s = { w = w, ui = ui, input = ui.input, absorb = ui.input.absorb, menu = ui.input.context }
    function s.click(area, index, button)
        local x, y = Slots.center(area, index)
        s.input:mousemoved(x, y)
        s.input:mousepressed(x, y, button or 1)
        s.input:mousereleased(x, y, button or 1)
    end
    function s.press(rect)
        local x, y = rect.x + rect.w / 2, rect.y + rect.h / 2
        s.input:mousemoved(x, y)
        s.input:mousepressed(x, y, 1)
        s.input:mousereleased(x, y, 1)
    end
    function s.drag(from_area, from_index, to_area, to_index)
        local x, y = Slots.center(from_area, from_index)
        s.input:mousemoved(x, y)
        s.input:mousepressed(x, y, 1)
        x, y = Slots.center(to_area, to_index)
        s.input:mousemoved(x, y)
        s.input:mousereleased(x, y, 1)
    end
    function s.step(seconds)
        for _ = 1, math.max(1, math.floor(seconds / DT + 0.5)) do
            s.input:update(DT)
            ui.fx:update(DT)
            ui.hud:update(DT)
        end
    end
    function s.draw()
        require("ui.RoomBackdrop").draw("day")
        require("ui.DayLayoutView").draw(w, s.input, 1.0)
        ui.hud:draw(w, 1.0)
        s.input:draw()
        ui.fx:draw()
    end
    function s.destroy()
        ui.destroy()
        w:destroy()
    end
    return s
end

local function check_menu(K, shots)
    local s = scene(K)
    local w, menu, absorb = s.w, s.menu, s.absorb
    local base, worn = weapon(w, "flame_sword", "grid", 7), weapon(w, "flame_sword", "hero", 1)
    local lantern, orb = weapon(w, "grave_lantern", "grid", 8), weapon(w, "lightning_orb", "storage", 1)
    s.click("grid", 7, 2)
    check(menu:is_open() and menu:action_rect("absorb") ~= nil and menu:action_rect("sell") == nil,
        "right-click on a showcase weapon opens a menu with [Absorb]")
    s.step(0.3)
    K.render("smoke_absorb_menu.png", shots, s.draw)
    s.click("hero", 1, 2)
    check(menu:is_open() and menu:action_rect("absorb") ~= nil and w.inventory:locate(worn) == "hero",
        "right-click on the hero's weapon opens the same menu")
    s.press(menu:action_rect("absorb"))
    check(absorb:is_open() and absorb.target == worn and not menu:is_open() and #absorb:entries() == 1
        and absorb:entries()[1].item == base, "[Absorb] opens the picker for that weapon with the showcase copy as a material")
    s.input:keypressed("escape")
    check(absorb:is_open() and s.input:cancel_overlay() and not absorb:is_open(), "Esc goes through cancel_overlay and closes the picker")
    s.click("storage", 1, 2)
    check(menu:is_open(), "a racked weapon opens the menu")
    s.press(menu:action_rect("absorb"))
    check(not absorb:is_open(), "without materials [Absorb] does nothing")
    menu:close()
    s.click("grid", 8, 2)
    check(not menu:is_open() and w.inventory:locate(lantern) == "storage", "a showcase relic still quick-moves on right-click")
    w.inventory:move("storage", 1, "bench", 1)
    s.click("bench", 1, 2)
    check(not menu:is_open() and w.inventory:locate(orb) == "grid", "the bench still quick-places on right-click")
    -- 메뉴의 [무기 교체]: 같은 무기여도 흡수하지 않고 맞바꾼다
    s.click("grid", 7, 2)
    s.press(menu:action_rect("equip"))
    check(w.inventory:get("hero", 1) == base and w.inventory:get("grid", 7) == worn and (base.evo_gauge or 0) == 0
        and (worn.evo_gauge or 0) == 0 and not absorb:is_busy(), "the menu's weapon swap never absorbs a copy")
    s.destroy()
end

local function check_select(K, shots)
    local EventBus, Panel = require("core.EventBus"), require("ui.AbsorbPanel")
    local s = scene(K)
    local w, absorb = s.w, s.absorb
    local base = weapon(w, "flame_sword", "grid", 13)
    base.level = 3
    local shown, worn = weapon(w, "flame_sword", "grid", 7), weapon(w, "flame_sword", "hero", 1)
    local kin, fake = weapon(w, "inferno_musket", "storage", 1), weapon(w, "flame_sword", "storage", 2, { grade = "common", flaw = "forged" })
    local racked, benched = weapon(w, "flame_sword", "storage", 3), weapon(w, "flame_sword", "bench", 1)
    local other, relic = weapon(w, "lightning_orb", "grid", 8), weapon(w, "mana_crystal", "grid", 9)
    racked.level = 3
    s.click("grid", 13, 2)
    s.press(s.menu:action_rect("absorb"))
    local seen = {}
    for _, entry in ipairs(absorb:entries()) do seen[entry.item] = entry end
    check(#absorb:entries() == 6 and seen[shown] and seen[worn] and seen[kin] and seen[fake].reason ~= nil and seen[racked] and seen[benched]
        and not seen[other] and not seen[relic] and not seen[base], "showcase, gear, rack and bench kin are candidates, others are not")
    s.input:keypressed("return")
    check(absorb:is_open() and not absorb:is_pulling(), "Enter with nothing picked does nothing")
    s.click("grid", 7)
    s.click("hero", 1)
    s.click("storage", 3)
    s.click("storage", 1)
    check(#absorb.picked == 4 and absorb:is_picked(shown) == 1 and absorb:is_picked(worn) == 2 and absorb:is_picked(kin) == 4,
        "several materials can be clicked, in order")
    s.click("hero", 1)
    check(#absorb.picked == 3 and absorb:is_picked(worn) == nil and absorb:is_picked(racked) == 2, "clicking a picked material takes it out")
    s.click("storage", 2)
    s.click("grid", 8)
    s.click("grid", 13)
    check(#absorb.picked == 3, "forged, unrelated and target cells cannot be picked")
    local points, refund = absorb:totals()
    check(points == 225 and refund == require("systems.WeaponEvolution").refund(racked) and refund > 0, "points and refund add up")
    s.input:keypressed("space")
    s.input:keypressed("4")
    check(w.phase == "day" and not w.forge:is_locked(base) and s.input.drag == nil, "workshop shortcuts are locked while picking")
    s.step(0.2)
    local shot = K.render("smoke_absorb_select.png", shots, s.draw)
    local rect = Panel.button_rect(1)
    check(K.any_pixel(shot, rect.x + rect.w / 2, rect.y + rect.h / 2, 30, function(r, g, b) return r + g + b > 1.2 end),
        "[Done] is drawn bright")
    local cx, cy = require("ui.Slots").rect("grid", 7)
    check(K.any_pixel(shot, cx, cy + 30, 5, function(r, g, b) return r > 0.8 and g > 0.55 and b < 0.55 end), "a picked cell has a gold frame")
    s.click("grid", 7, 2)
    check(not absorb:is_open() and w.inventory:get("grid", 7) == shown and (base.evo_gauge or 0) == 0, "right-click cancels, nothing changed")
    check(absorb:open(base), "open again")
    s.press(Panel.button_rect(2))
    check(not absorb:is_open() and #w.evolution:candidates(base) == 6, "[Cancel] keeps every material")
    -- [선택 완료] → 빨려 듦 → 닿는 순간 하나씩 흡수
    local probe, pulls, landed = {}, 0, {}
    EventBus.subscribe("ui:absorb_pull", function(p) pulls = pulls + p.count end, { owner = probe })
    EventBus.subscribe("evolution:absorbed", function(p) landed[#landed + 1] = p.material end, { owner = probe })
    check(absorb:open(base), "open for real")
    s.click("grid", 7)
    s.click("hero", 1)
    s.click("storage", 3)
    local gold = w.gold
    s.press(Panel.button_rect(1))
    check(absorb:is_pulling() and not absorb:is_open() and pulls == 3 and #landed == 0 and w.inventory:get("grid", 7) == shown
        and s.input:is_dragging(shown), "[Done] starts the pull: nothing is absorbed yet, the cells show no item")
    s.step(0.3)
    K.render("smoke_absorb_pull.png", shots, s.draw)
    s.click("storage", 1)
    s.input:keypressed("space")
    check(#landed == 0 and s.input.drag == nil and w.phase == "day" and s.input:cancel_overlay(), "input is locked during the pull")
    local opened = {}
    local overlays = { any_open = function() return false end, is_busy = function() return absorb:is_busy() end,
        open = function(_, kind) opened[#opened + 1] = kind end }
    local morning = require("ui.MorningGuild")(w)
    base.evo_offer = true
    check(not morning:update(overlays) and #opened == 0, "automatic windows wait for the pull")
    base.evo_offer = nil
    local guard = 0
    while #landed == 0 and guard < 120 do
        s.step(DT)
        guard = guard + 1
    end
    check(#landed == 1 and landed[1] == shown and w.inventory:locate(shown) == nil and w.inventory:locate(worn) == "hero",
        "materials land one by one, in the picked order")
    s.step(0.05)
    K.render("smoke_absorb_land.png", shots, s.draw)
    s.step(2)
    check(#landed == 3 and landed[2] == worn and landed[3] == racked and not absorb:is_busy(), "all three land and the input unlocks")
    check(base:star_level() == 2 and base.evo_gauge == 100 and base.level == 3 and w.gold == gold + refund
        and w.inventory:get("hero", 1) == nil and w.inventory:get("grid", 7) == nil, "gauge, star and refund follow the normal rule")
    EventBus.unsubscribe_owner(probe)
    -- 5성이 되는 만큼만 고를 수 있다
    base.star, base.evo_gauge, base.evo_branch, base.evo_offer = 4, require("data.weapon_evolution").need[4] - 50, "focus", nil
    check(absorb:open(base) and absorb:toggle(benched) and not absorb:toggle(kin) and #absorb.picked == 1,
        "once the picks reach 5-Star no more can be added")
    absorb:cancel()
    base.star, base.evo_gauge = 5, 0
    check(not absorb:open(base), "a 5-Star weapon cannot be a target")
    s.destroy()
end

local function check_drag(K, shots)
    local Panel = require("ui.AbsorbPanel")
    local s = scene(K)
    local w, absorb = s.w, s.absorb
    local base, shown = weapon(w, "flame_sword", "grid", 13), weapon(w, "flame_sword", "grid", 7)
    local worn, racked = weapon(w, "inferno_musket", "hero", 1), weapon(w, "flame_sword", "storage", 1)
    s.drag("grid", 7, "grid", 13)
    check(absorb:is_open() and absorb.target == base and absorb:is_picked(shown) == 1 and w.inventory:get("grid", 7) == shown,
        "a showcase weapon dropped on a copy opens the picker with it preselected")
    s.step(0.2)
    K.render("smoke_absorb_swap.png", shots, s.draw)
    s.press(Panel.button_rect(3))
    check(not absorb:is_busy() and w.inventory:get("grid", 13) == shown and w.inventory:get("grid", 7) == base
        and (base.evo_gauge or 0) == 0 and (shown.evo_gauge or 0) == 0, "[Swap places] swaps without absorbing")
    s.drag("hero", 1, "grid", 7)
    check(absorb:is_open() and absorb.target == base and absorb:is_picked(worn) == 1, "the hero's weapon can be a material too")
    s.input:keypressed("return")
    s.step(2)
    check(w.inventory:locate(worn) == nil and base.evo_gauge == 25 and not absorb:is_busy(), "Enter absorbs the hero's kin weapon")
    s.drag("storage", 1, "grid", 7)                            -- 보관함 → 진열장의 같은 무기: 흡수할지 바꿀지 묻는다
    check(absorb:is_open() and absorb.target == base and absorb:is_picked(racked) == 1 and w.inventory:locate(racked) == "storage",
        "a stored weapon dropped on a showcase copy asks: absorb or swap")
    s.input:keypressed("return")
    check(absorb:is_pulling() and w.inventory:locate(racked) == "storage", "Enter pulls the stored weapon in")
    absorb:release()
    check(not absorb:is_busy() and w.inventory:locate(racked) == nil and base.evo_gauge == 125, "another window finishes the pull at once")
    local second = weapon(w, "flame_sword", "storage", 1)
    s.drag("storage", 1, "grid", 7)
    s.press(Panel.button_rect(3))
    check(not absorb:is_busy() and w.inventory:get("grid", 7) == second and w.inventory:get("storage", 1) == base
        and base.evo_gauge == 125 and (second.evo_gauge or 0) == 0, "[Swap places] swaps the stored weapon with the showcase copy")
    check(w:move_item("storage", 1, "grid", 7, true) and w.inventory:get("grid", 7) == base, "swap back for the next checks")
    w.inventory:remove(second)
    local spare = weapon(w, "inferno_musket", "storage", 1)
    spare.level = 5
    absorb:pull(base, { spare }, nil, nil, true)
    s.step(2)
    check(not absorb:is_busy() and w.inventory:locate(spare) == "storage" and base.evo_gauge == 125, "the --tune preview absorbs nothing")
    local Settings = require("systems.Settings")
    Settings.set("language", "en")                             -- 영문: 가장 긴 이름 · 성급 상승 · 환급이 함께 있어도 판 안
    weapon(w, "flame_sword", "storage", 2, { grade = "legendary", star = 2 })
    check(absorb:open(base, spare) and absorb:toggle(w.inventory:get("storage", 2)), "open in English")
    K.render("smoke_absorb_select_en.png", shots, s.draw)
    absorb:cancel()
    s.click("grid", 7, 2)
    s.step(0.3)
    K.render("smoke_absorb_menu_en.png", shots, s.draw)
    s.menu:close()
    Settings.set("language", "ko")
    local orb = weapon(w, "lightning_orb", "grid", 8)
    s.drag("grid", 8, "grid", 7)
    check(not absorb:is_busy() and w.inventory:get("grid", 7) == orb and w.inventory:get("grid", 8) == base, "unrelated weapons just swap")
    local onto_hero = weapon(w, "flame_sword", "hero", 1)
    weapon(w, "flame_sword", "bench", 1)
    s.drag("bench", 1, "hero", 1)
    check(absorb:is_pulling() and absorb:is_pulled(w.inventory:get("bench", 1)), "the bench weapon is pulled into the hero's weapon")
    check(w:start_night() and not absorb:is_busy() and onto_hero.evo_gauge == 100 and w.inventory:get("bench", 1) == nil,
        "closing for the night finishes the pull first")
    s.destroy()
end

function SmokeAbsorb.run(log, shots)
    local K, Slots = require("tools.SmokeTraceBattle").kit, require("ui.Slots")
    Slots.set_mode_provider(function() return "day" end)
    local ok, err = xpcall(function()
        check_menu(K, shots)
        check_select(K, shots)
        check_drag(K, shots)
        require("tools.SmokeHoverInfo").run(K, shots, weapon, scene)
        require("tools.SmokeRankUp").run(K, shots, weapon, scene)      -- 무기 성급 상승 연출 (ui/StarRankUp)
        require("tools.SmokeRelicMend").run(K, shots, scene)           -- 같은 유물 끌어 놓기: 채우기 / 자리 교체 팝업
    end, debug.traceback)
    Slots.set_mode_provider(nil)
    if not ok then
        error(err, 0)
    end
    log("absorb ok (right-click menu on showcase/gear/rack weapons, relics + bench keep quick move, menu swap never absorbs; multi-pick in "
        .. "order, forged/unrelated refused, 5-Star cap, cancel keeps all, shortcuts locked; Done → pull → lands one by one, auto windows "
        .. "wait, release/night finish it; showcase/gear drag = preselect + swap, rack/bench drag = pull; auction + buyer hover; UV/brush auto-off)")
end

return SmokeAbsorb

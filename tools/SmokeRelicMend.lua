-- tools/SmokeRelicMend.lua
-- 같은 유물 끌어 놓기 = 고르기 팝업 검사 (ui/RelicMendAsk · ui/StorageMenu 의 ask — tools/SmokeAbsorb 가 낮 공방 장면으로 부른다):
--   보관함 → 진열장의 같은 유물: 바로 채우지 않고 [내구도 채우기 +N%] · [자리 교체]를 묻는다 · [자리 교체] = 맞바꿈(내구도 그대로) ·
--   [내구도 채우기] = 끌어 온 유물을 없애고 채운다 · 가득이면 어두워 아무 일 없음 · 밖을 누르면 그대로 · 진열장끼리도 묻는다 ·
--   작업대에서 놓으면 예전처럼 바로 채운다

local SmokeRelicMend = {}

local function check(condition, message)
    if not condition then
        error("SmokeRelicMend: " .. message, 2)
    end
end

local function relic(w, area, index, durability)
    local item = require("entities.Item")("mana_crystal", { grade = "rare" })
    item.owned, item.cleaned, item.contamination = true, true, 0
    item.revealed.grade, item.revealed.flaw, item.revealed.complete = true, true, true
    item.durability = durability
    w.inventory:place(item, area, index)
    return item
end

function SmokeRelicMend.run(K, shots, scene)
    local s = scene(K)
    local w, menu = s.w, s.menu
    local base, spare = relic(w, "grid", 7, 40), relic(w, "storage", 1, 70)
    s.drag("storage", 1, "grid", 7)
    check(menu:is_open() and menu:action_rect("mend") ~= nil and menu:action_rect("swap") ~= nil and base.durability == 40
        and w.inventory:get("storage", 1) == spare, "a stored relic dropped on the same showcase relic asks: restore or swap")
    s.step(0.2)
    K.render("smoke_relic_mend_ask.png", shots, s.draw)
    s.press(menu:action_rect("swap"))
    check(not menu:is_open() and w.inventory:get("grid", 7) == spare and w.inventory:get("storage", 1) == base
        and base.durability == 40 and spare.durability == 70, "[Swap places] swaps and keeps both durabilities")
    s.drag("storage", 1, "grid", 7)
    s.press(menu:action_rect("mend"))
    check(not menu:is_open() and w.inventory:locate(base) == nil and spare.durability == 100,
        "[Restore] uses up the dropped relic and fills the showcase one (100% cap)")
    local third = relic(w, "storage", 1, 50)
    s.drag("storage", 1, "grid", 7)
    s.press(menu:action_rect("mend"))
    check(menu:is_open() and w.inventory:get("storage", 1) == third and spare.durability == 100, "a full relic dims [Restore]")
    s.input:mousepressed(30, 700, 1)
    s.input:mousereleased(30, 700, 1)
    check(not menu:is_open() and w.inventory:get("storage", 1) == third and w.inventory:get("grid", 7) == spare,
        "clicking outside keeps both relics where they were")
    spare.durability = 30
    check(w:move_item("storage", 1, "grid", 8, true), "move the third relic onto the showcase")
    s.drag("grid", 8, "grid", 7)
    check(menu:is_open() and menu:action_rect("mend") ~= nil and w.inventory:get("grid", 8) == third,
        "a showcase relic dropped on the same relic asks too")
    menu:close()
    local fresh = relic(w, "bench", 1, 25)
    s.drag("bench", 1, "grid", 7)
    check(not menu:is_open() and w.inventory:locate(fresh) == nil and spare.durability == 55, "a bench relic still restores at once")
    s.destroy()
end

return SmokeRelicMend

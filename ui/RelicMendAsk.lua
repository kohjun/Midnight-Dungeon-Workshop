-- ui/RelicMendAsk.lua
-- 같은 유물 위에 내 유물을 끌어 놓았을 때 — 내구도를 채울지 자리를 바꿀지 고르는 팝업 (ui/WorkshopInput 이 놓는 순간 부른다,
-- 그림은 ui/StorageMenu 의 ask, 규칙 systems/WeaponEvolution 의 mend_amount · mend).
--   묻는 곳: 전용 보관함 · 진열장에서 끌었을 때 (작업대에서 놓으면 예전처럼 바로 채운다 — 무기 흡수와 같은 규칙, ui/AbsorbSelect)
--   [내구도 채우기 +N%] = 재료 유물을 없애고 그만큼 채운다 (가득 · 불멸이면 어둡게) · [자리 교체] = 흡수 없이 맞바꿈 · 밖을 누르면 그대로

local I18n = require("systems.I18n")
local WeaponEvolution = require("systems.WeaponEvolution")

local RelicMendAsk = {}

local ASK_FROM = { storage = true, grid = true }

-- 팝업을 띄웠으면 true (아니면 호출 측이 평소처럼 옮긴다)
function RelicMendAsk.drop(workshop, menu, drag, area, index)
    local w, item = workshop, drag.item
    local target = w.inventory:get(area, index)
    local amount = WeaponEvolution.mend_amount(item, target)
    if not ASK_FROM[drag.area] or amount == nil or not item.owned or not target.owned or not w:is_day()
        or w.forge:is_locked(item) or w.forge:is_locked(target) then
        return false
    end
    local full = amount <= 0 or target:is_immortal()
    local mend = full and I18n.t("hero.rack_menu.mend_full")
        or I18n.t("hero.rack_menu.mend", { amount = math.floor(amount + 0.5) })
    return menu:ask(area, index, {
        { id = "mend", label = mend, enabled = not full, style = "accent", run = function() w.evolution:mend(item, target) end },
        { id = "swap", label = I18n.t("hero.rack_menu.swap"), enabled = true,
            run = function() w:move_item(drag.area, drag.index, area, index, true) end },
    })
end

return RelicMendAsk

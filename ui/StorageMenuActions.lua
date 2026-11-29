-- ui/StorageMenuActions.lua
-- 우클릭 컨텍스트 메뉴(ui/StorageMenu)의 줄 목록: 어느 칸(area)의 어떤 유물이 메뉴를 여는가 · 그 선택지.
--   handles(area, item) : 임시 거치대 = 모든 내 유물 / 진열장 · 주인공 장비창 = 무기만 (그 밖의 우클릭은 예전 빠른 교체 그대로)
--   build(w, area, index, item, on_absorb) : { id, label, enabled, style, run } | { divider = true }
--     무기는 맨 위 [흡수 | 재료 N] (on_absorb(item) → ui/AbsorbSelect 재료 고르기 — 흡수할 재료가 없거나 5성이면 어둡게)
--     이동은 모두 move_item(…, true) — 메뉴의 [무기 교체] · [작업대로]가 같은 계열 무기를 흡수해 버리지 않는다

local I18n = require("systems.I18n")
local HeroEquip = require("systems.HeroEquip")
local Slots = require("ui.Slots")

local StorageMenuActions = {}

local HERO, RACK = HeroEquip.AREA, HeroEquip.RACK

function StorageMenuActions.handles(area, item)
    if item == nil then
        return false
    end
    return area == RACK or ((area == "grid" or area == HERO) and item.category == "weapon")
end

-- 실제로 흡수할 수 있는 재료 수 (위조 제외)
function StorageMenuActions.material_count(w, item)
    local count = 0
    if w.evolution:can_target(item) then
        for _, entry in ipairs(w.evolution:candidates(item)) do
            count = count + (entry.points > 0 and 1 or 0)
        end
    end
    return count
end

function StorageMenuActions.build(w, area, index, item, on_absorb)
    local actions = {}
    local function add(id, key, enabled, run, style, vars)
        actions[#actions + 1] = { id = id, label = I18n.t("hero.rack_menu." .. key, vars), enabled = enabled,
            style = style or "normal", run = run }
    end
    local function move(to_area, to_index)
        return function()
            if to_index ~= nil then
                w:move_item(area, index, to_area, to_index, true)
            end
        end
    end
    local weapon = item.category == "weapon"
    if weapon and on_absorb ~= nil then
        local count = StorageMenuActions.material_count(w, item)
        add("absorb", "absorb", count > 0, function() on_absorb(item) end, "accent", { count = count })
        actions[#actions + 1] = { divider = true }
    end
    if area ~= HERO and item.equip_slot ~= nil then
        local slot = HeroEquip.slot_index(item.equip_slot)
        local worn = w.inventory:get(HERO, slot) ~= nil
        local key = weapon and (worn and "weapon_swap" or "equip_weapon") or (worn and "equip_swap" or "equip")
        add("equip", key, w:gear_open(), move(HERO, slot))
    end
    if area ~= "grid" and item.category ~= "armor" then
        add("grid", "to_grid", w:free_grid_cell() ~= nil, move("grid", w:free_grid_cell()))
    end
    if area ~= RACK then
        add("rack", "to_rack", w.inventory:find_empty(RACK) ~= nil, move(RACK, w.inventory:find_empty(RACK)))
    end
    add("furnace", "to_furnace", w.forge.forging == nil, move("furnace", 1))
    add("bench", "to_bench", not w.appraisal:has_customer(), move("bench", 1))
    if area == RACK then
        actions[#actions + 1] = { divider = true }
        add("sell", "sell", w:allows("sell"), function()
            local cx, cy = Slots.center(area, index)
            w.appraisal:sell_slot(area, index, cx, cy)
        end, "accent", { price = w:sale_price(item) })
    end
    return actions
end

return StorageMenuActions

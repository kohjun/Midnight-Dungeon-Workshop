-- ui/HeroEquipView.lua
-- 낮 화면 오른쪽 위 (예전 보관함 자리, LAYOUT.day.storage_section): 주인공 4부위 장비창 + 임시 거치대 3칸.
--   왼쪽  : 주인공 장비 — 무기 · 투구 · 갑옷 · 신발 칸 (Inventory "hero" 1~4, systems/HeroEquip). 빈 칸에는 그 부위의
--           음각 실루엣(ui/SlotSilhouettes), 칸 아래에 부위 라벨, 그 아래 핵심 스탯 요약 줄 (HP / 공격력 / 방어력 / 이동속도 — systems/HeroStats)
--   오른쪽: 임시 거치대 3칸 (Inventory "storage") — 방어구 교체 · 강화 대기 · 진열장 만석 때 잠시 두는 곳
-- 칸 그리기(타일 · 유물 · 내구도 게이지 · 놓을 칸 강조)는 ui/GridView.draw_slot 을 그대로 쓴다. 좌표는 ui/Slots.
-- 주인공 전용 툴팁(스탯 · 4부위 · 스킬)은 ui/HoverTooltip 의 "hero" 영역 (제목 줄 · 스탯 요약 줄).
-- 점진적 해금(systems/RunUnlock)으로 장비창이 아직 잠겨 있으면(1 · 2일차) 장비 4칸 · 스탯 줄 위를 어두운 덮개 + 자물쇠 +
-- "3일차 아침에 열립니다"로 덮는다 (임시 거치대는 그대로 쓴다).

local I18n = require("systems.I18n")
local HeroStats = require("systems.HeroStats")
local HeroEquip = require("systems.HeroEquip")
local Draw = require("ui.Draw")
local Frame = require("ui.Frame")
local Slots = require("ui.Slots")
local Icons = require("ui.Icons")
local GridView = require("ui.GridView")
local HeroText = require("ui.HeroText")
local StatSymbols = require("ui.StatSymbols")
local ItemShapes = require("ui.ItemShapes")
local ItemShapesArmor = require("ui.ItemShapesArmor")
local SlotSilhouettes = require("ui.SlotSilhouettes")
local LAYOUT = require("data.layout")
local UI = require("data.ui")

local HeroEquipView = {}

local LG = love.graphics
local C = UI.color
local SIZE = UI.font_size
local DAY = LAYOUT.day
local SECTION_FILL = { 0.08, 0.07, 0.09, 0.92 }
local GHOST = { 0.62, 0.56, 0.46 }
local SILHOUETTE = {
    weapon = ItemShapes.SHAPES.sword, helmet = ItemShapesArmor.helmet, chest = ItemShapesArmor.chest, boots = ItemShapesArmor.boots,
}
local PALETTE = { primary = GHOST, accent = GHOST }

-- 빈 칸: 그 부위의 음각 실루엣 (ui/SlotSilhouettes — 캔버스를 못 만드는 환경이면 예전 유물 도형을 흐리게)
local function draw_ghost(slot, x, y, w, h)
    if SlotSilhouettes.draw(slot, x, y, w, h) then
        return
    end
    LG.push()
    LG.translate(x + w / 2, y + h / 2)
    LG.scale(w * 0.66)
    Draw.set_color(GHOST, 0.38)
    SILHOUETTE[slot](PALETTE, true)
    LG.pop()
end

-- 스탯 요약 줄이 놓이는 사각형 (HoverTooltip 의 주인공 툴팁 영역)
function HeroEquipView.stats_rect()
    return DAY.hero_stats
end

function HeroEquipView.draw(workshop, input, time)
    local section = DAY.storage_section
    Frame.inset(section.x, section.y, section.w, section.h, 10, SECTION_FILL)
    local hero, rack = DAY.hero_slots, DAY.storage_slots
    local hero_w = #HeroEquip.SLOTS * (hero.size + hero.gap) - hero.gap
    local count = Slots.storage_count()                  -- 칸 수가 늘면 칸이 작아지고, 한 줄 4칸을 넘으면 아랫줄 (공방 개조)
    local last_x, _, last_w = Slots.rect("storage", math.min(count, Slots.storage_columns()))
    local rack_w = last_x + last_w - rack.x
    Draw.text(I18n.t("hero.panel_title"), hero.x, section.y + 5, hero_w, "left", "item_name", C.text)
    local rack_title = I18n.t("hero.rack_title", { count = workshop.inventory:count("storage"), max = Slots.storage_count() })
    Draw.text(rack_title, rack.x, section.y + 8, rack_w, "left", Draw.fit_size(rack_title, rack_w, { SIZE.small, SIZE.tiny }), C.text_dim)

    Draw.set_color(C.panel_border, 0.55)                 -- 장비창 | 거치대 구분선
    LG.setLineWidth(1)
    local divider = (hero.x + hero_w + rack.x) / 2
    LG.line(divider, section.y + 26, divider, section.y + section.h - 12)

    for index, slot in ipairs(HeroEquip.SLOTS) do
        GridView.draw_slot("hero", index, workshop, input, time, nil, "tile")
        local x, y, w, h = Slots.rect("hero", index)
        local item = workshop.inventory:get("hero", index)
        if item == nil or input:is_dragging(item) then
            draw_ghost(slot, x, y, w, h)
        end
        GridView.draw_slot("hero", index, workshop, input, time, nil, "item")
        Draw.text(I18n.t("hero.slots." .. slot), x - 4, y + h + 2, w + 8, "center", SIZE.tiny,
            item ~= nil and item:grade_info().color or C.text_dim)
    end
    for index = 1, Slots.storage_count() do
        GridView.draw_slot("storage", index, workshop, input, time)
    end
    local _, rack_y, _, rack_h = Slots.rect("storage", count)          -- 안내 줄은 마지막 줄 아래
    Draw.text(I18n.t("hero.rack_hint"), rack.x, rack_y + rack_h + 2, rack_w, "center", SIZE.tiny, C.text_dim)

    local box = DAY.hero_stats                               -- 스탯 요약: [하트 HP] [검 공격] [방패 방어] [장화 이속] 심볼 칩
    local chips = HeroText.stat_chips(HeroStats.compute(workshop))
    local size, icon = { role = "ui", size = 15 }, 18
    local w = StatSymbols.width(chips, size, icon, 12)
    StatSymbols.row(chips, box.x + (box.w - w) / 2, box.y + 2, size, icon, C.accent, 1, 12)
    if not workshop:gear_open() then
        HeroEquipView.draw_locked(workshop, hero, hero_w, section, time)
    end
end

-- 잠긴 장비창 덮개 (3일차 아침에 열린다)
function HeroEquipView.draw_locked(workshop, hero, hero_w, section, time)
    local x, y, w = hero.x - 8, section.y + 26, hero_w + 16
    local h = DAY.hero_stats.y + DAY.hero_stats.h - y
    Draw.set_color({ 0.03, 0.02, 0.03 }, 0.78)
    LG.rectangle("fill", x, y, w, h, 8, 8)
    Draw.set_color(C.panel_border, 0.5 + 0.15 * math.sin(time * 2))
    LG.setLineWidth(1)
    LG.rectangle("line", x, y, w, h, 8, 8)
    Icons.draw("lock", x + w / 2, y + h * 0.36, 30, C.gold, 0.9)
    local text = I18n.t("unlock.panel_locked", { day = workshop.unlock.opens_on("gear") })
    Draw.text(text, x + 6, y + h * 0.36 + 24, w - 12, "center", Draw.fit_size(text, w - 12, { SIZE.small, SIZE.tiny }), C.text_dim)
end

return HeroEquipView

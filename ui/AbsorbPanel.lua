-- ui/AbsorbPanel.lua
-- 흡수 재료 고르기 화면 그림 (ui/AbsorbSelect 의 상태를 읽기만 한다 — 좌표 data/layout.lua 의 absorb_select, 문구 evolution.absorb.*).
--   암막(스텐실로 기준 · 후보 칸만 뚫는다) → 칸 표식: 기준 = 금빛 이중 테 + "대상" / 후보 = 청록 맥동 테 + "+충전량" /
--   고른 재료 = 금빛 채움 + 순번 배지 / 위조 = 붉은 테 + "흡수 불가"
--   판(Frame.panel → UiSkin): 기준 그림 · 성급 점 | +N 이름 · "2성 → 3성" · 게이지 막대(고른 만큼 미리 채움) · "재료 N | +충전량 | 환급" |
--   [선택 완료] [취소] [자리 교체](끌어 놓아 열었을 때만)

local I18n = require("systems.I18n")
local WeaponEvolution = require("systems.WeaponEvolution")
local Draw = require("ui.Draw")
local Frame = require("ui.Frame")
local Lettering = require("ui.Lettering")
local ItemRenderer = require("ui.ItemRenderer")
local EvolutionText = require("ui.EvolutionText")
local Slots = require("ui.Slots")
local EVOLUTION = require("data.weapon_evolution")
local LAYOUT = require("data.layout")
local UI = require("data.ui")

local AbsorbPanel = {}

local LG = love.graphics
local L = LAYOUT.absorb_select
local C = UI.color
local SIZE = UI.font_size
local GOLD, TEAL, INK = { 1.0, 0.82, 0.38 }, { 0.42, 0.90, 0.82 }, { 0.03, 0.02, 0.02 }
local DIM, RADIUS = 0.66, 8

-- [선택 완료] (1) · [취소] (2) · [자리 교체] (3)
function AbsorbPanel.button_rect(i)
    local total = L.button_h * 3 + L.button_gap * 2
    return { x = L.x + L.w - L.button_w - 16, y = L.y + (L.h - total) / 2 + (i - 1) * (L.button_h + L.button_gap),
        w = L.button_w, h = L.button_h }
end

local function slot_rect(area, index)
    local x, y, w, h = Slots.rect(area, index)
    return { x = x - 2, y = y - 2, w = w + 4, h = h + 4 }
end

local function outline(r, color, alpha, width, grow)
    grow = grow or 0
    Draw.set_color(color, alpha)
    LG.setLineWidth(width)
    LG.rectangle("line", r.x - grow, r.y - grow, r.w + grow * 2, r.h + grow * 2, RADIUS, RADIUS)
end

-- 칸 아래쪽 가운데의 작은 글자 칩
local function chip(r, text, color)
    local font = Draw.font("label")
    local w, h = math.max(34, font:getWidth(text) + 12), font:getHeight() + 2
    local x, y = r.x + (r.w - w) / 2, r.y + r.h - h / 2 - 2
    Draw.set_color(INK, 0.92)
    LG.rectangle("fill", x, y, w, h, 5, 5)
    Draw.set_color(color, 0.9)
    LG.setLineWidth(1)
    LG.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1, 5, 5)
    Draw.text(text, x, y + 1, w, "center", "label", color)
end

local function draw_slots(select, workshop, time)
    local area, index = workshop.inventory:locate(select.target)
    local holes = { slot_rect(area, index) }
    for _, entry in ipairs(select:entries()) do
        holes[#holes + 1] = slot_rect(entry.area, entry.index)
    end
    LG.stencil(function()
        for _, r in ipairs(holes) do
            LG.rectangle("fill", r.x, r.y, r.w, r.h, RADIUS, RADIUS)
        end
    end, "replace", 1)
    LG.setStencilTest("equal", 0)
    LG.setColor(0, 0, 0, DIM)
    LG.rectangle("fill", 0, 0, LAYOUT.screen.w, LAYOUT.screen.h)
    LG.setStencilTest()
    local pulse = 0.5 + 0.5 * math.sin(time * 5)
    for i, entry in ipairs(select:entries()) do
        local r, order = holes[i + 1], select:is_picked(entry.item)
        outline(r, INK, 0.9, 4)
        if order ~= nil then
            Draw.set_color(GOLD, 0.2 + 0.08 * pulse)
            LG.rectangle("fill", r.x, r.y, r.w, r.h, RADIUS, RADIUS)
            outline(r, GOLD, 1, 3)
            Draw.set_color(GOLD)
            LG.circle("fill", r.x + r.w - 9, r.y + 9, 10, 20)
            Draw.text(tostring(order), r.x + r.w - 19, r.y + 1, 20, "center", "label", INK)
            chip(r, I18n.t("evolution.absorb.points", { points = entry.points }), GOLD)
        elseif entry.reason ~= nil then
            outline(r, C.danger, 0.85, 2)
            chip(r, I18n.t("evolution.absorb.blocked"), C.danger)
        else
            outline(r, TEAL, 0.14 + 0.2 * pulse, 7, 3)
            outline(r, TEAL, 0.6 + 0.4 * pulse, 2.5)
            chip(r, I18n.t("evolution.absorb.points", { points = entry.points }), TEAL)
        end
    end
    local r = holes[1]
    outline(r, GOLD, 0.16 + 0.2 * pulse, 9, 4)
    outline(r, INK, 0.9, 5)
    outline(r, GOLD, 1, 3)
    outline(r, GOLD, 0.7, 1.5, 4)
    chip(r, I18n.t("evolution.absorb.target"), GOLD)
end

local function draw_gauge(x, y, w, item, points)
    local star, gauge, need = WeaponEvolution.preview(item, points)
    local from = item:star_level()
    local ultimate = need == nil
    local color = ultimate and EVOLUTION.colors.ultimate or EVOLUTION.colors.star
    local label = star > from and I18n.t("evolution.absorb.star_up", { star = from, to = star })
        or I18n.t("evolution.absorb.star", { star = from })
    Draw.text(label, x, y, w, "left", "button", star > from and C.good or color)
    Draw.text(ultimate and I18n.t("evolution.max") or I18n.t("evolution.absorb.gauge", { gauge = math.floor(gauge), need = need }),
        x, y + 2, w, "right", SIZE.small, C.text)
    local ratio = ultimate and 1 or gauge / need
    Draw.bar(x, y + 26, w, 12, ratio, points > 0 and C.good or color)      -- 고른 만큼 미리 채운 몫
    if star == from and points > 0 and (item.evo_gauge or 0) > 0 then       -- 그 위에 지금 게이지
        Draw.set_color(color)
        LG.rectangle("fill", x + 2, y + 29, math.max(0, (w - 4) * (item.evo_gauge or 0) / need), 6, 3, 3)
    end
end

function AbsorbPanel.draw(select, workshop, time)
    draw_slots(select, workshop, time)
    local item = select.target
    Frame.panel(L.x, L.y, L.w, L.h, { style = "dark", texture = "stone", texture_alpha = 0.14 })
    local bx, by = L.x + 16, L.y + (L.h - L.icon) / 2
    Frame.inset(bx, by, L.icon, L.icon, 8)
    ItemRenderer.draw(item, bx + L.icon / 2, by + L.icon / 2 - 4, 70, { time = time })
    EvolutionText.draw_pips(item, bx + L.icon / 2, by + L.icon - 12, L.icon)
    local x = bx + L.icon + 18
    local w = AbsorbPanel.button_rect(1).x - 18 - x
    local title = I18n.t("evolution.absorb.title") .. " | " .. (item.level > 0 and ("+" .. item.level .. " ") or "") .. I18n.item_name(item)
    Lettering.draw(title, x, by - 2, w, "left", Draw.fit_size(title, w, { "item_name", SIZE.body, SIZE.small }), "gold")
    local points, refund = select:totals()
    draw_gauge(x, by + 28, w, item, points)
    local parts = { I18n.t("evolution.absorb.pick", { count = #select.picked }), I18n.t("evolution.absorb.points", { points = points }) }
    if refund > 0 then
        parts[#parts + 1] = I18n.t("evolution.absorb.refund", { gold = refund })
    end
    Draw.text(table.concat(parts, " | "), x, by + 76, w, "left", SIZE.small, #select.picked > 0 and C.gold or C.text_dim)
    for _, button in ipairs(select.buttons) do
        button:draw()
    end
end

return AbsorbPanel

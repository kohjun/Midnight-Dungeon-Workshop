-- ui/StorageMenu.lua
-- 임시 거치대(storage) 유물 우클릭 컨텍스트 메뉴 (ui/WorkshopInput 이 소유).
-- 거치대 칸의 유물을 우클릭하면 아이템 분류(무기 · 방어구 · 유물)에 맞는 이동(장착 · 진열장 · 용광로 · 작업대)과
-- 즉시 판매(+N G) 선택지를 띄운다. UiSkin(tooltip_frame · btn_* · divider)을 우선 사용하고 에셋 누락 시 코드 폴백한다.

local Class = require("lib.classic")
local EventBus = require("core.EventBus")
local Input = require("core.Input")
local Viewport = require("core.Viewport")
local I18n = require("systems.I18n")
local HeroEquip = require("systems.HeroEquip")
local Draw = require("ui.Draw")
local Slots = require("ui.Slots")
local UiSkin = require("ui.UiSkin")
local UiSheen = require("ui.UiSheen")
local ITEMS = require("data.items")
local UI = require("data.ui")

local StorageMenu = Class:extend()

local LG = love.graphics
local C = UI.color
local PAD, WIDTH, HEAD_H, ROW_H, GAP, DIV_H = 10, 196, 26, 30, 5, 10
local BG = { 0.08, 0.07, 0.10, 0.96 }
local RIM = { 0.72, 0.58, 0.32 }

local function inside(r, x, y)
    return r ~= nil and x >= r.x and x <= r.x + r.w and y >= r.y and y <= r.y + r.h
end

function StorageMenu:new(workshop)
    self._workshop = workshop
    self._index = nil
    self._item = nil
    self._x, self._y = 0, 0
    self._px, self._py = -1, -1
    self._rows = {}
    self._rect = nil
    self._open_t = 0
end

function StorageMenu:is_open()
    if self._index == nil then
        return false
    end
    local w = self._workshop
    local current = w.inventory:get("storage", self._index)
    if not w:is_day() or current == nil or current ~= self._item or not current.owned or w.forge:is_locked(current) then
        self:close()
        return false
    end
    return true
end

function StorageMenu:close()
    local was = self._index ~= nil
    self._index, self._item, self._rows, self._rect = nil, nil, {}, nil
    return was
end

function StorageMenu:_build_actions(item, index)
    local w = self._workshop
    local actions = {}
    local function add(id, label, enabled, style, run)
        actions[#actions + 1] = { id = id, label = label, enabled = enabled, style = style or "normal", run = run }
    end
    if item.category == "armor" then
        local slot = HeroEquip.slot_index(item.equip_slot)
        local worn = w.inventory:get(HeroEquip.AREA, slot) ~= nil
        add("equip", I18n.t(worn and "hero.rack_menu.equip_swap" or "hero.rack_menu.equip"), w:gear_open(), "normal", function()
            w:move_item("storage", index, HeroEquip.AREA, slot)
        end)
    elseif item.category == "weapon" then
        local worn = w.inventory:get(HeroEquip.AREA, HeroEquip.slot_index("weapon")) ~= nil
        add("equip", I18n.t(worn and "hero.rack_menu.weapon_swap" or "hero.rack_menu.equip_weapon"), w:gear_open(), "normal", function()
            w:move_item("storage", index, HeroEquip.AREA, HeroEquip.slot_index("weapon"))
        end)
    end
    if item.category == "weapon" or item.category == "relic" then
        add("grid", I18n.t("hero.rack_menu.to_grid"), w:free_grid_cell() ~= nil, "normal", function()
            local cell = w:free_grid_cell()
            if cell ~= nil then
                w:move_item("storage", index, "grid", cell)
            end
        end)
    end
    add("furnace", I18n.t("hero.rack_menu.to_furnace"), w.forge.forging == nil, "normal", function()
        w:move_item("storage", index, "furnace", 1)
    end)
    add("bench", I18n.t("hero.rack_menu.to_bench"), not w.appraisal:has_customer(), "normal", function()
        w:move_item("storage", index, "bench", 1)
    end)
    actions[#actions + 1] = { divider = true }
    add("sell", I18n.t("hero.rack_menu.sell", { price = w:sale_price(item) }), w:allows("sell"), "accent", function()
        local cx, cy = Slots.center("storage", index)
        w.appraisal:sell_slot("storage", index, cx, cy)
    end)
    return actions
end

function StorageMenu:_layout()
    if self._item == nil then
        return
    end
    local actions = self:_build_actions(self._item, self._index)
    local h = PAD * 2 + HEAD_H + DIV_H
    for _, entry in ipairs(actions) do
        h = h + (entry.divider and DIV_H or (ROW_H + GAP))
    end
    h = h - GAP
    local sw, sh = Viewport.width(), Viewport.height()
    local bx = math.max(8, math.min(sw - WIDTH - 8, math.floor(self._x)))
    local by = math.max(8, math.min(sh - h - 8, math.floor(self._y)))
    self._rect = { x = bx, y = by, w = WIDTH, h = h }
    self._rows = {}
    local y = by + PAD + HEAD_H + DIV_H
    for _, entry in ipairs(actions) do
        if entry.divider then
            self._rows[#self._rows + 1] = { divider = true, y = y + DIV_H / 2 - 2 }
            y = y + DIV_H
        else
            entry.rect = { x = bx + PAD, y = y, w = WIDTH - PAD * 2, h = ROW_H }
            self._rows[#self._rows + 1] = entry
            y = y + ROW_H + GAP
        end
    end
end

function StorageMenu:open(index)
    local w = self._workshop
    local item = w.inventory:get("storage", index)
    if not w:is_day() or item == nil or not item.owned or w.forge:is_locked(item) then
        self:close()
        return false
    end
    local sx, sy, size = Slots.rect("storage", index)
    self._index, self._item = index, item
    self._x, self._y = sx + size / 2 - WIDTH / 2, sy + size + 6
    self._open_t = 0
    self:_layout()
    return true
end

function StorageMenu:update(dt, px, py)
    self._px, self._py = px, py
    if self:is_open() then
        self._open_t = math.min(1, self._open_t + (dt or 0) / 0.14)
        self:_layout()
    end
end

function StorageMenu:contains(x, y)
    return self:is_open() and inside(self._rect, x, y)
end

function StorageMenu:hovered_action(x, y)
    if not self:is_open() then
        return nil
    end
    for _, row in ipairs(self._rows) do
        if not row.divider and inside(row.rect, x, y) then
            return row
        end
    end
    return nil
end

-- 스모크 테스트용 버튼 좌표 조회 ("equip" | "grid" | "furnace" | "bench" | "sell")
function StorageMenu:action_rect(id)
    if not self:is_open() then
        return nil
    end
    for _, row in ipairs(self._rows) do
        if row.id == id then
            return row.rect
        end
    end
    return nil
end

function StorageMenu:mousepressed(x, y, button)
    if not self:is_open() then
        return false
    end
    if Input.is_mouse_action(button, "cancel") then
        local area, index = Slots.at(x, y)
        if area == "storage" and self._workshop.inventory:get("storage", index) ~= nil then
            self:open(index)
        else
            self:close()
        end
        return true
    end
    if not Input.is_mouse_action(button, "primary") then
        return true
    end
    local row = self:hovered_action(x, y)
    if row ~= nil then
        EventBus.emit("ui:button_pressed", { enabled = row.enabled })
        if row.enabled then
            local run = row.run
            self:close()
            run()
        end
        return true
    end
    if not inside(self._rect, x, y) then
        self:close()
    end
    return true
end

local function draw_divider(x, y, w)
    if not UiSkin.divider(x, y, w, RIM, 0.75) then
        Draw.set_color(RIM, 0.45)
        LG.setLineWidth(1)
        LG.line(x, y, x + w, y)
    end
end

local function draw_row(row, hot)
    local r = row.rect
    local state = not row.enabled and "disabled" or (hot and "hover" or "normal")
    local tint = not row.enabled and C.button_disabled
        or (row.style == "accent" and (hot and C.button_accent_hover or C.button_accent)
            or (hot and C.button_hover or C.button))
    if not UiSkin.button(state, r.x, r.y, r.w, r.h, 1, tint) then
        Draw.panel(r.x, r.y, r.w, r.h, tint, row.enabled and (hot and C.gold or RIM) or C.button_disabled, 5)
    end
    if row.enabled and hot then
        UiSheen.draw(r.x, r.y, r.w, r.h, { corner = 5, band = 0.22, rim = 0.30, tint = row.style == "accent" and C.gold or RIM })
    end
    local size = Draw.fit_size(row.label, r.w - 14, { UI.font_size.small, UI.font_size.tiny })
    local fh = Draw.font(size):getHeight()
    local text_color = not row.enabled and C.text_disabled or (row.style == "accent" and C.gold or C.text)
    Draw.label_text(row.label, r.x + 6, r.y + (r.h - fh) / 2, r.w - 12, "center", size, text_color)
end

function StorageMenu:draw()
    if not self:is_open() then
        return
    end
    local r = self._rect
    local p = self._open_t
    local pop = 0.90 + 0.10 * (1 - (1 - p) ^ 3 + 0.12 * math.sin(p * math.pi))
    local slide = (1 - p) * -6
    LG.push()
    LG.translate(r.x + r.w / 2, r.y + r.h / 2 + slide)
    LG.scale(pop)
    LG.translate(-(r.x + r.w / 2), -(r.y + r.h / 2))
    Draw.set_color({ 0, 0, 0 }, 0.5 * p)
    LG.rectangle("fill", r.x + 4, r.y + 5, r.w, r.h, 8, 8)
    if not UiSkin.draw("tooltip_frame", r.x, r.y, r.w, r.h) then
        Draw.panel(r.x, r.y, r.w, r.h, BG, RIM, 8)
    end
    local item = self._item
    local title = I18n.item_name(item) .. (item.level > 0 and (" +" .. item.level) or "")
    local title_color = ITEMS.grades[item.grade] and ITEMS.grades[item.grade].color or C.text
    local t_size = Draw.fit_size(title, r.w - PAD * 2, { UI.font_size.small, UI.font_size.tiny })
    Draw.label_text(title, r.x + PAD, r.y + PAD + 2, r.w - PAD * 2, "center", t_size, title_color)
    draw_divider(r.x + PAD, r.y + PAD + HEAD_H + 3, r.w - PAD * 2)
    for _, row in ipairs(self._rows) do
        if row.divider then
            draw_divider(r.x + PAD, row.y, r.w - PAD * 2)
        else
            draw_row(row, inside(row.rect, self._px, self._py))
        end
    end
    LG.pop()
end

return StorageMenu

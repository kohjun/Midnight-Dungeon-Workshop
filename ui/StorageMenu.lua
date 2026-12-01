-- ui/StorageMenu.lua
-- 유물 우클릭 컨텍스트 메뉴 (ui/WorkshopInput 이 소유 — 줄 목록 ui/StorageMenuActions).
-- 임시 거치대의 유물 · 진열장과 주인공 장비창의 무기를 우클릭하면 분류에 맞는 이동(장착 · 진열장 · 거치대 · 용광로 · 작업대)과
-- 무기의 [흡수](ui/AbsorbSelect 재료 고르기), 보관함의 즉시 판매(+N G)를 띄운다.
-- ask(area, index, rows) = 같은 모양의 고르기 팝업 — 그 칸의 유물 위에 주어진 줄만 (같은 유물을 끌어 놓았을 때 [내구도 채우기] · [자리 교체]).
-- UiSkin(tooltip_frame · btn_* · divider)을 우선 사용하고 에셋 누락 시 코드 폴백한다.

local Class = require("lib.classic")
local EventBus = require("core.EventBus")
local Input = require("core.Input")
local Viewport = require("core.Viewport")
local I18n = require("systems.I18n")
local StorageMenuActions = require("ui.StorageMenuActions")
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

-- on_absorb(item): [흡수] 를 누르면 부른다
function StorageMenu:new(workshop, on_absorb)
    self._workshop, self._on_absorb = workshop, on_absorb
    self._area, self._index = nil, nil
    self._item = nil
    self._x, self._y = 0, 0
    self._px, self._py = -1, -1
    self._rows = {}
    self._rect = nil
    self._open_t = 0
    self._custom = nil      -- ask 의 줄 목록 (없으면 StorageMenuActions)
end

function StorageMenu:is_open()
    if self._index == nil then
        return false
    end
    local w = self._workshop
    local current = w.inventory:get(self._area, self._index)
    if not w:is_day() or current == nil or current ~= self._item or not current.owned or w.forge:is_locked(current) then
        self:close()
        return false
    end
    return true
end

function StorageMenu:close()
    local was = self._index ~= nil
    self._area, self._index, self._item, self._rows, self._rect, self._custom = nil, nil, nil, {}, nil, nil
    return was
end

function StorageMenu:_layout()
    if self._item == nil then
        return
    end
    local actions = self._custom or StorageMenuActions.build(self._workshop, self._area, self._index, self._item, self._on_absorb)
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

-- 그 칸의 유물이 메뉴를 여는 것이 아니면 false (호출 측이 빠른 교체를 한다)
function StorageMenu:open(area, index)
    local w = self._workshop
    local item = w.inventory:get(area, index)
    if not w:is_day() or not StorageMenuActions.handles(area, item) or not item.owned or w.forge:is_locked(item) then
        self:close()
        return false
    end
    self:_place(area, index, item, nil)
    return true
end

function StorageMenu:_place(area, index, item, rows)
    local sx, sy, size = Slots.rect(area, index)
    self._area, self._index, self._item, self._custom = area, index, item, rows
    self._x, self._y = sx + size / 2 - WIDTH / 2, sy + size + 6
    self._open_t = 0
    self:_layout()
end

-- 고르기 팝업: 그 칸의 내 유물 위에 rows({ id, label, enabled, style, run }) 만 — 고르면 run, 밖을 누르면 아무것도 하지 않고 닫힌다
function StorageMenu:ask(area, index, rows)
    local w = self._workshop
    local item = w.inventory:get(area, index)
    if not w:is_day() or item == nil or not item.owned or w.forge:is_locked(item) then
        return false
    end
    self:_place(area, index, item, rows)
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

-- 스모크 테스트용 버튼 좌표 조회 ("absorb" | "equip" | "grid" | "rack" | "furnace" | "bench" | "sell" · ask 의 id — "mend" | "swap")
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
        if area == nil or not self:open(area, index) then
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

-- ui/CompendiumLore.lua
-- 유물 도감의 [스승의 기록] 탭 — 스승 실종 서사 아카이브 (systems/MasterLore · data/master_lore.lua, 문구 data/locales/<언어>/lore.lua).
--   왼쪽: 기록 6장 목록(종류 색 띠 · 제목 — 잠긴 기록은 "???" + 자물쇠 + 해금 조건 "{계약} 클리어", 읽지 않은 기록은 붉은 점)
--   오른쪽: 고른 기록 — 종류 칩 · 제목(금박) · 본문 3~5줄 (서사 아카이브라 문장). 고른 기록은 읽음으로 남는다(새 기록 배지가 꺼진다).
--   탭을 열면 읽지 않은 첫 기록(없으면 첫 열린 기록)을 고른다.

local Class = require("lib.classic")
local I18n = require("systems.I18n")
local MasterLore = require("systems.MasterLore")
local Draw = require("ui.Draw")
local Frame = require("ui.Frame")
local Icons = require("ui.Icons")
local Lettering = require("ui.Lettering")
local CursorManager = require("ui.CursorManager")
local LORE = require("data.master_lore")
local UI = require("data.ui")

local CompendiumLore = Class:extend()

local C = UI.color
local SIZE = UI.font_size
local LG = love.graphics
local LIST_W, CARD_H, CARD_GAP = 340, 62, 8
local BODY = { role = "story", size = 17 }

-- area: 탭 내용 영역 (ui/CompendiumModal.achievements_area)
function CompendiumLore:new(area)
    self._area = area
    self._time = 0
    self._hover = nil
    self.selected = nil
end

function CompendiumLore.card_rect(area, i)
    return { x = area.x, y = area.y + 30 + (i - 1) * (CARD_H + CARD_GAP), w = LIST_W, h = CARD_H }
end

-- 탭을 열 때: 읽지 않은 첫 기록 → 첫 열린 기록 → 첫 기록
function CompendiumLore:open()
    local first_open = nil
    for _, id in ipairs(LORE.order) do
        if MasterLore.is_new(id) then
            return self:select(id)
        end
        first_open = first_open or (MasterLore.is_unlocked(id) and id or nil)
    end
    self:select(first_open or LORE.order[1])
end

function CompendiumLore:select(id)
    self.selected = id
    MasterLore.mark_seen(id)
end

function CompendiumLore:_at(x, y)
    for i, id in ipairs(LORE.order) do
        local r = CompendiumLore.card_rect(self._area, i)
        if x >= r.x and x <= r.x + r.w and y >= r.y and y <= r.y + r.h then
            return id
        end
    end
    return nil
end

function CompendiumLore:update(dt, x, y)
    self._time = self._time + dt
    self._hover = self:_at(x, y)
    if self._hover ~= nil then
        CursorManager.request("hover", 1)
    end
end

function CompendiumLore:mousepressed(x, y)
    local id = self:_at(x, y)
    if id ~= nil then
        self:select(id)
    end
end

local function kind_color(id)
    return LORE.kind_colors[LORE.entries[id].kind] or C.text
end

local function requirement(id)
    return I18n.t("lore.requires", { name = I18n.t("difficulty." .. LORE.entries[id].clear .. ".name") })
end

function CompendiumLore:_draw_card(i, id)
    local r = CompendiumLore.card_rect(self._area, i)
    local open, focused = MasterLore.is_unlocked(id), id == self.selected or id == self._hover
    Frame.inset(r.x, r.y, r.w, r.h, 8, focused and { 0.22, 0.17, 0.12 } or { 0.10, 0.09, 0.12 })
    local color = kind_color(id)
    Draw.set_color(color, open and 0.95 or 0.3)
    LG.rectangle("fill", r.x + 4, r.y + 6, 5, r.h - 12, 2, 2)
    local kind = I18n.t("lore.kinds." .. LORE.entries[id].kind)
    Draw.text(kind, r.x + 18, r.y + 7, r.w - 30, "left", SIZE.tiny, open and color or C.text_disabled)
    if open then
        local title = I18n.t("lore.entries." .. id .. ".title")
        Draw.text(title, r.x + 18, r.y + 28, r.w - 30, "left", Draw.fit_size(title, r.w - 30, { "button", SIZE.small, SIZE.tiny }), C.text)
    else
        Icons.draw("lock", r.x + 26, r.y + 40, 16, C.text_disabled, 1)
        Draw.text(requirement(id), r.x + 40, r.y + 31, r.w - 52, "left", SIZE.small, C.text_disabled)
    end
    if MasterLore.is_new(id) then
        Draw.set_color(C.danger, 0.8 + 0.2 * math.sin(self._time * 5))
        LG.circle("fill", r.x + r.w - 14, r.y + 14, 5, 12)
    end
end

function CompendiumLore:draw()
    local area = self._area
    local count, total = MasterLore.counts()
    Draw.text(I18n.t("lore.tab") .. "  " .. I18n.t("lore.count", { count = count, total = total }), area.x, area.y, LIST_W, "left",
        "button", C.gold)
    for i, id in ipairs(LORE.order) do
        self:_draw_card(i, id)
    end
    local id = self.selected
    local px, pw = area.x + LIST_W + 24, area.w - LIST_W - 24
    Frame.inset(px, area.y + 30, pw, area.h - 30, 12, { 0.12, 0.10, 0.09 })
    if id == nil then
        return
    end
    local color = kind_color(id)
    if not MasterLore.is_unlocked(id) then
        Icons.draw("lock", px + pw / 2, area.y + 150, 54, C.text_disabled, 1)
        Draw.text(requirement(id), px, area.y + 196, pw, "center", "button", C.text_disabled)
        return
    end
    Draw.text(I18n.t("lore.kinds." .. LORE.entries[id].kind), px + 30, area.y + 50, pw - 60, "left", "label", color)
    Lettering.draw(I18n.t("lore.entries." .. id .. ".title"), px + 30, area.y + 72, pw - 60, "left", "card_title", "gold")
    local font, y = Draw.font(BODY), area.y + 124
    for _, line in ipairs(I18n.list("lore.entries." .. id .. ".lines")) do
        local _, rows = font:getWrap(line, pw - 60)
        for _, row in ipairs(rows) do
            Draw.text(row, px + 30, y, pw - 60, "left", BODY, C.text)
            y = y + font:getHeight() * 1.45
        end
        y = y + 10
    end
end

return CompendiumLore

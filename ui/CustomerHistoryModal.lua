-- ui/CustomerHistoryModal.lua
-- 손님 [이력] 장부 (작업대 손님 유물의 모험가 — systems/CustomerHistory, 수치 data/customer_history.lua, 좌표 LAYOUT.history).
--   머리: "{이명 이름} · 거래 이력" / 칩 줄: 전과 n/10 · 결함 확률 n% · UV 할인 10~30% / 표: 최근 10회(새것부터) — 일차 · 품목 · 판정 태그
--   ESC · [닫기] · 창 밖 클릭으로 닫는다. 열려 있는 동안 게임은 멈춘다 (ui/RunOverlays 의 시스템 메뉴 층). 서술 문장 없음.

local Class = require("lib.classic")
local Tween = require("lib.tween")
local Input = require("core.Input")
local Viewport = require("core.Viewport")
local I18n = require("systems.I18n")
local Button = require("ui.Button")
local Draw = require("ui.Draw")
local Frame = require("ui.Frame")
local Lettering = require("ui.Lettering")
local CustomerCard = require("ui.CustomerCard")
local HISTORY = require("data.customer_history")
local ADVENTURERS = require("data.adventurers")
local LAYOUT = require("data.layout")
local UI = require("data.ui")

local CustomerHistoryModal = Class:extend()

local LG = love.graphics
local C = UI.color
local L = LAYOUT.history
local SIZE = UI.font_size

function CustomerHistoryModal.open(workshop)
    local item = workshop.appraisal:bench_item()
    return CustomerHistoryModal(workshop, item and item.adventurer)
end

function CustomerHistoryModal:new(workshop, adventurer)
    self._workshop, self.adventurer = workshop, adventurer
    self.closed, self.kind = adventurer == nil, "history"
    self._anim = { alpha = 0, scale = 0.96 }
    self._tweens = Tween.Group()
    self._tweens:to(self._anim, 0.2, { alpha = 1, scale = 1 }):ease("out_back")
    self._close = Button(CustomerHistoryModal.close_rect(), function() return I18n.t("guild_ui.close") end, {
        key_hint = "Esc", on_click = function() self.closed = true end,
    })
end

function CustomerHistoryModal.close_rect()
    return { x = L.x + L.w - 140, y = L.y + L.h - 52, w = 120, h = 38 }
end

-- 표의 i 번째 줄 (새것부터)
function CustomerHistoryModal.row_rect(i)
    return { x = L.x + 24, y = L.y + L.table_y + (i - 1) * L.row_h, w = L.w - 48, h = L.row_h - 4 }
end

function CustomerHistoryModal:update(dt, pointer_x, pointer_y)
    self._tweens:update(dt)
    self._close:update(dt, pointer_x, pointer_y)
end

function CustomerHistoryModal:mousepressed(x, y)
    if self._close:contains(x, y) then
        self._close:press()
    elseif x < L.x or x > L.x + L.w or y < L.y or y > L.y + L.h then
        self.closed = true
    end
    return true
end

function CustomerHistoryModal:keypressed(key)
    if Input.is_action(key, "back") then
        self.closed = true
    end
end

function CustomerHistoryModal:can_cancel()
    return true
end

local function chip(text, x, y, color)
    local font = Draw.font(SIZE.small)
    local w = font:getWidth(text) + 22
    Draw.set_color({ 0.04, 0.03, 0.04 }, 0.9)
    LG.rectangle("fill", x, y, w, 28, 14, 14)
    Draw.set_color(color, 0.9)
    LG.setLineWidth(1.5)
    LG.rectangle("line", x + 0.5, y + 0.5, w - 1, 27, 14, 14)
    Draw.text(text, x, y + (28 - font:getHeight()) / 2, w, "center", SIZE.small, color)
    return x + w + 10
end

local function draw_row(entry, r, i)
    Draw.set_color(i % 2 == 0 and { 0.16, 0.13, 0.13 } or { 0.11, 0.09, 0.10 }, 0.85)
    LG.rectangle("fill", r.x, r.y, r.w, r.h, 6, 6)
    local day = entry.day > 0 and I18n.t("history.day", { day = entry.day }) or I18n.t("history.before")
    Draw.text(day, r.x + 12, r.y + 7, 80, "left", SIZE.small, C.text_dim)
    local name = I18n.t("items." .. entry.proto .. ".name")
    Draw.text(name, r.x + 100, r.y + 7, r.w - 260, "left", Draw.fit_size(name, r.w - 260, { SIZE.small, SIZE.tiny }), C.text)
    local color = HISTORY.verdict_colors[entry.verdict] or C.text_dim
    local tag = I18n.t("history.verdicts." .. entry.verdict)
    local w = 120
    Draw.set_color(color, HISTORY.fraud_verdicts[entry.verdict] and 0.32 or 0.16)
    LG.rectangle("fill", r.x + r.w - w - 10, r.y + 4, w, r.h - 8, 8, 8)
    Draw.set_color(color)
    LG.setLineWidth(1.5)
    LG.rectangle("line", r.x + r.w - w - 10 + 0.5, r.y + 4.5, w - 1, r.h - 9, 8, 8)
    Draw.text(tag, r.x + r.w - w - 10, r.y + 7, w, "center", SIZE.small, color)
end

function CustomerHistoryModal:draw()
    local a = self._anim.alpha
    LG.setColor(0, 0, 0, 0.6 * a)
    LG.rectangle("fill", 0, 0, Viewport.width(), Viewport.height())
    if self.adventurer == nil then
        return
    end
    LG.push()
    LG.translate(L.x + L.w / 2, L.y + L.h / 2)
    LG.scale(self._anim.scale)
    LG.translate(-(L.x + L.w / 2), -(L.y + L.h / 2))
    Frame.panel(L.x, L.y, L.w, L.h, { style = "dark", texture = "stone", texture_alpha = 0.12, alpha = a })
    local adventurer = ADVENTURERS.list[self.adventurer]
    local title = I18n.t("history.title", { name = CustomerCard.display_name(self.adventurer) })
    Lettering.draw(title, L.x, L.y + 18, L.w, "center", "title", "gold", a)
    Draw.set_color(adventurer.badge, 0.9)
    LG.rectangle("fill", L.x + 24, L.y + 64, L.w - 48, 3)
    local history = self._workshop.history
    local priors = history:priors(self.adventurer)
    local odds = history:fraud_chance(self.adventurer, self._workshop:customer_rules())
    local x = L.x + 24
    x = chip(I18n.t("history.priors", { count = priors, size = HISTORY.size }), x, L.y + 78, priors > 0 and C.danger or C.good)
    x = chip(I18n.t("history.odds", { pct = math.floor(odds * 100 + 0.5) }), x, L.y + 78, odds > 0 and C.accent or C.good)
    chip(I18n.t("history.discount", { min = math.floor(HISTORY.uv_discount.min * 100 + 0.5),
        max = math.floor(HISTORY.uv_discount.max * 100 + 0.5) }), x, L.y + 78, C.link_boost)
    local list = history:list(self.adventurer)
    for i = 1, #list do
        draw_row(list[#list - i + 1], CustomerHistoryModal.row_rect(i), i)
    end
    self._close:draw()
    LG.pop()
end

return CustomerHistoryModal

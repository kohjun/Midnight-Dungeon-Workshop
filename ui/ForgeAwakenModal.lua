-- ui/ForgeAwakenModal.lua
-- 강화 +5 · +8 · +10 돌파 각성 3택1 (systems/ForgeAwaken 의 pending · choose — 수치 data/awakening.lua, 문구 awaken.*).
--   어두운 화면 위 석판 창: 머리에 돌파한 유물 그림 · "+5 돌파 — 각성" 제목, 그 아래 다크 판타지 카드 3장 —
--   카드마다 등급 색(각성 금빛 · 승화 보라 · 신화 진홍) 테두리 · 맥동하는 문장(분류 아이콘) · 등급 이름 · 특성 이름(금박) · 설명 ·
--   아래 [1]/[2]/[3] 칩. 카드 클릭 또는 1 · 2 · 3 키로 고른다 — 반드시 하나를 골라야 닫힌다(ESC 로 닫히지 않는다).
--   열려 있는 동안 게임은 멈춘다 (ui/RunOverlays 의 시스템 메뉴 층). ForgeAwakenModal.wants(workshop) = 고를 제안이 있는가.

local Class = require("lib.classic")
local Tween = require("lib.tween")
local Viewport = require("core.Viewport")
local I18n = require("systems.I18n")
local Draw = require("ui.Draw")
local Frame = require("ui.Frame")
local Icons = require("ui.Icons")
local Lettering = require("ui.Lettering")
local ItemRenderer = require("ui.ItemRenderer")
local AwakenText = require("ui.AwakenText")
local CursorManager = require("ui.CursorManager")
local UiSheen = require("ui.UiSheen")
local LAYOUT = require("data.layout")
local UI = require("data.ui")

local ForgeAwakenModal = Class:extend()

local LG = love.graphics
local C = UI.color
local L = LAYOUT.awaken
local EMBLEM = { weapon = "hammer", armor = "shield", relic = "gem" }
local DESC_FONT = { role = "body", size = 15 }

function ForgeAwakenModal.wants(workshop)
    return workshop.result == nil and (workshop.phase == "day" or workshop.phase == "shop") and workshop.awaken:pending() ~= nil
end

function ForgeAwakenModal.open(workshop)
    return ForgeAwakenModal(workshop, workshop.awaken:pending())
end

function ForgeAwakenModal:new(workshop, item)
    self._workshop, self.item = workshop, item
    self.closed, self.kind = false, "awaken"
    self.choices = item and item.awaken_offer and item.awaken_offer.choices or {}
    self.level = item and item.awaken_offer and item.awaken_offer.level or 0
    self._time, self._hover = 0, nil
    self._anim = { alpha = 0, rise = 30 }
    self._tweens = Tween.Group()
    self._tweens:to(self._anim, 0.35, { alpha = 1, rise = 0 }):ease("out_back")
    if #self.choices == 0 then
        self.closed = true
    end
end

-- i 번째 카드 사각형
function ForgeAwakenModal.card_rect(i, count)
    count = count or 3
    local card = L.card
    local total = count * card.w + (count - 1) * card.gap
    return { x = L.x + (L.w - total) / 2 + (i - 1) * (card.w + card.gap), y = L.y + card.y, w = card.w, h = card.h }
end

function ForgeAwakenModal:pick(i)
    local id = self.choices[i]
    if id ~= nil and not self.closed and self._workshop.awaken:choose(self.item, id) then
        self.closed = true
    end
end

function ForgeAwakenModal:update(dt, pointer_x, pointer_y)
    self._time = self._time + dt
    self._tweens:update(dt)
    self._hover = nil
    for i = 1, #self.choices do
        local r = ForgeAwakenModal.card_rect(i, #self.choices)
        if pointer_x >= r.x and pointer_x <= r.x + r.w and pointer_y >= r.y and pointer_y <= r.y + r.h then
            self._hover = i
            CursorManager.request("hover", 1)
        end
    end
end

function ForgeAwakenModal:mousepressed(x, y)
    for i = 1, #self.choices do
        local r = ForgeAwakenModal.card_rect(i, #self.choices)
        if x >= r.x and x <= r.x + r.w and y >= r.y and y <= r.y + r.h then
            self:pick(i)
            return true
        end
    end
    return true
end

function ForgeAwakenModal:keypressed(key)
    local index = tonumber(key)
    if index ~= nil then
        self:pick(index)
    end
end

function ForgeAwakenModal:can_cancel()
    return false
end

local function draw_card(self, i, id)
    local r = ForgeAwakenModal.card_rect(i, #self.choices)
    local tier = AwakenText.tier(id)
    local color = AwakenText.tier_color(tier)
    local hover = self._hover == i
    local lift = hover and -7 or 0
    local pulse = 0.5 + 0.5 * math.sin(self._time * 3 + i)
    local cx, cy = r.x + r.w / 2, r.y + r.h / 2
    LG.push()
    LG.translate(cx, cy + lift + self._anim.rise * (1 + i * 0.3))
    LG.scale(hover and 1.03 or 1.0)
    LG.translate(-cx, -cy)
    LG.setColor(0, 0, 0, 0.5)
    LG.rectangle("fill", r.x + 5, r.y + 8, r.w, r.h, 12, 12)
    Draw.set_color({ 0.06, 0.04, 0.05 })
    LG.rectangle("fill", r.x - 3, r.y - 3, r.w + 6, r.h + 6, 14, 14)
    Draw.set_color({ 0.13, 0.09, 0.10 })
    LG.rectangle("fill", r.x, r.y, r.w, r.h, 12, 12)
    Draw.set_color({ 0.20, 0.13, 0.14 }, 0.8)
    LG.rectangle("fill", r.x + 6, r.y + 6, r.w - 12, r.h * 0.42, 9, 9)
    UiSheen.draw(r.x, r.y, r.w, r.h, {
        corner = 12, tint = color, band = hover and 0.34 or 0.16, rim = hover and 0.42 or 0.24, time = self._time + i * 0.8,
    })
    LG.setBlendMode("add")
    Draw.glow(r.x + r.w / 2, r.y + 88, 90 + 10 * pulse, color, (hover and 0.44 or 0.24) + 0.1 * pulse)
    LG.setBlendMode("alpha")
    Draw.set_color(color, hover and 1 or 0.8)
    LG.setLineWidth(hover and 3 or 2)
    LG.rectangle("line", r.x, r.y, r.w, r.h, 12, 12)
    LG.rectangle("line", r.x + 6, r.y + 6, r.w - 12, r.h - 12, 9, 9)
    Draw.text(AwakenText.tier_name(tier), r.x, r.y + 18, r.w, "center", "label", color)
    Draw.set_color(color, 0.25 + 0.15 * pulse)
    LG.circle("fill", r.x + r.w / 2, r.y + 88, 38, 40)
    Draw.set_color(color, 0.95)
    LG.setLineWidth(2)
    LG.circle("line", r.x + r.w / 2, r.y + 88, 38, 40)
    Icons.draw(EMBLEM[self.item.category] or "star", r.x + r.w / 2, r.y + 88, 40, color, 1)
    Lettering.draw(AwakenText.name(id), r.x + 10, r.y + 144, r.w - 20, "center", "item_name", "gold")
    local font, desc = Draw.font(DESC_FONT), AwakenText.desc(id)
    local _, rows = font:getWrap(desc, r.w - 36)
    for k, row in ipairs(rows) do
        Draw.text(row, r.x + 18, r.y + 186 + (k - 1) * font:getHeight() * 1.25, r.w - 32, "center", DESC_FONT, C.text)
    end
    Draw.set_color(color, 0.9)
    LG.rectangle("line", r.x + r.w / 2 - 22, r.y + r.h - 46, 44, 28, 6, 6)
    Draw.label_text(tostring(i), r.x + r.w / 2 - 22, r.y + r.h - 42, 44, "center", "button", color)
    LG.pop()
end

function ForgeAwakenModal:draw()
    local a = self._anim.alpha
    LG.setColor(0, 0, 0, 0.78 * a)
    LG.rectangle("fill", 0, 0, Viewport.width(), Viewport.height())
    Frame.panel(L.x, L.y, L.w, L.h, { style = "dark", texture = "stone", texture_alpha = 0.16, alpha = a })
    if self.item ~= nil then
        ItemRenderer.draw(self.item, L.x + L.w / 2, L.y + L.item_y, 60, { time = self._time })
    end
    local title = I18n.t("awaken.title", { level = self.level, name = self.item and I18n.item_name(self.item) or "" })
    Lettering.draw(title, L.x, L.y + L.title_y, L.w, "center", "title", "gold", a)
    Draw.text(I18n.t("awaken.subtitle"), L.x, L.y + L.sub_y, L.w, "center", "button", C.text_dim, a)
    for i, id in ipairs(self.choices) do
        draw_card(self, i, id)
    end
    Draw.text(I18n.t("awaken.hint"), L.x, L.y + L.hint_y, L.w, "center", "label", C.text_dim, a)
end

return ForgeAwakenModal

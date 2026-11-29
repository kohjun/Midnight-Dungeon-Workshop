-- ui/SpecialBuyerModal.lua
-- 돌발 용사 매입 제안 창 (systems/SpecialBuyer 의 pending · accept · decline — 좌표 data/layout.lua 의 special_buyer, 문구 buyer.*).
--   어두운 판(Frame.panel → ui/UiSkin panel_frame): 머리 "돌발 용사" · 용사 이름표(두건 표식 + 이름 색) / 지목한 진열장 유물 그림 ·
--   +강화 이름 · 성급 · 각성 수 · 기준 가치 · 처분가 / 큰 금빛 제안가 + 배율 칩 "x1.42" / [판매 수락 N G] [거절].
--   유물 그림 · 이름 쪽에 마우스를 올리면 창 오른쪽 옆에 그 유물 툴팁 (ui/Tooltip — 진열장에 놓인 값 그대로, item_rect()).
--   Enter = 수락 · Esc = 거절 (게임 정지). SpecialBuyerModal.wants(workshop) = 답할 제안이 있는가 (ui/MorningGuild 가 연다).

local Class = require("lib.classic")
local Tween = require("lib.tween")
local Viewport = require("core.Viewport")
local Input = require("core.Input")
local I18n = require("systems.I18n")
local ItemValuation = require("systems.ItemValuation")
local Draw = require("ui.Draw")
local Frame = require("ui.Frame")
local Icons = require("ui.Icons")
local Button = require("ui.Button")
local Lettering = require("ui.Lettering")
local ItemRenderer = require("ui.ItemRenderer")
local EvolutionText = require("ui.EvolutionText")
local Tooltip = require("ui.Tooltip")
local ITEMS = require("data.items")
local BUYERS = require("data.special_buyers")
local LAYOUT = require("data.layout")
local UI = require("data.ui")

local SpecialBuyerModal = Class:extend()

local LG = love.graphics
local C = UI.color
local SIZE = UI.font_size
local L = LAYOUT.special_buyer

local function hero_spec(id)
    for _, hero in ipairs(BUYERS.heroes) do
        if hero.id == id then
            return hero
        end
    end
    return BUYERS.heroes[1]
end

function SpecialBuyerModal.wants(workshop)
    return workshop.result == nil and workshop:is_day() and workshop.buyer:pending() ~= nil
end

function SpecialBuyerModal.open(workshop)
    return SpecialBuyerModal(workshop)
end

-- [판매 수락] (1) · [거절] (2)
function SpecialBuyerModal.button_rect(i)
    local gap = 24
    local x = L.x + (L.w - L.button_w * 2 - gap) / 2 + (i - 1) * (L.button_w + gap)
    return { x = x, y = L.y + L.h - L.button_h - 44, w = L.button_w, h = L.button_h }
end

-- 유물 그림 + 이름 · 값 줄: 호버 툴팁 자리
function SpecialBuyerModal.item_rect()
    return { x = L.x + 40, y = L.y + 126, w = L.w - 80, h = 150 }
end

function SpecialBuyerModal:is_item_hovered()
    local r = SpecialBuyerModal.item_rect()
    return self.offer ~= nil and self._px >= r.x and self._px <= r.x + r.w and self._py >= r.y and self._py <= r.y + r.h
end

function SpecialBuyerModal:new(workshop)
    self._workshop, self.kind = workshop, "buyer"
    self.offer = workshop.buyer:pending()
    self.closed = self.offer == nil
    self._time, self._px, self._py = 0, -1, -1
    self._anim = { alpha = 0, rise = 24 }
    self._tweens = Tween.Group()
    self._tweens:to(self._anim, 0.3, { alpha = 1, rise = 0 }):ease("out_back")
    local offer = self.offer or { price = 0 }
    self._buttons = {
        Button(SpecialBuyerModal.button_rect(1), function() return I18n.t("buyer.accept", { price = offer.price }) end, {
            style = "accent", emphasis = true, icon = "sell", key_hint = "Enter", on_click = function() self:accept() end }),
        Button(SpecialBuyerModal.button_rect(2), function() return I18n.t("buyer.decline") end, {
            icon = "dismiss", key_hint = "Esc", on_click = function() self:decline() end }),
    }
end

function SpecialBuyerModal:accept()
    self._workshop.buyer:accept()
    self.closed = true
end

function SpecialBuyerModal:decline()
    self._workshop.buyer:decline()
    self.closed = true
end

function SpecialBuyerModal:update(dt, pointer_x, pointer_y)
    self._time, self._px, self._py = self._time + dt, pointer_x, pointer_y
    self._tweens:update(dt)
    for _, button in ipairs(self._buttons) do
        button:update(dt, pointer_x, pointer_y)
    end
    if not self.closed and self._workshop.buyer:pending() == nil then      -- 유물이 사라졌거나 밤이 되면
        self.closed = true
    end
end

function SpecialBuyerModal:mousepressed(x, y)
    for _, button in ipairs(self._buttons) do
        if button:contains(x, y) then
            button:press()
        end
    end
    return true
end

function SpecialBuyerModal:keypressed(key)
    if key == "return" or key == "kpenter" then
        self._buttons[1]:press()
    elseif Input.is_action(key, "back") then
        self._buttons[2]:press()
    end
end

function SpecialBuyerModal:can_cancel()
    return true
end

function SpecialBuyerModal:draw()
    local a, offer = self._anim.alpha, self.offer
    LG.setColor(0, 0, 0, 0.7 * a)
    LG.rectangle("fill", 0, 0, Viewport.width(), Viewport.height())
    if offer == nil then
        return
    end
    LG.push()
    LG.translate(0, self._anim.rise)
    Frame.panel(L.x, L.y, L.w, L.h, { style = "dark", texture = "stone", texture_alpha = 0.16, alpha = a })
    Lettering.draw(I18n.t("buyer.title"), L.x, L.y + 18, L.w, "center", "title", "gold", a)
    local hero = hero_spec(offer.hero)
    local hx, hy = L.x + L.w / 2, L.y + 92                   -- 용사 이름표: 두건 표식 + 이름 (용사 색)
    local name = I18n.t("buyer.heroes." .. offer.hero)
    local nw = Draw.font("button"):getWidth(name)
    Draw.set_color(hero.color, 0.25 * a)
    LG.circle("fill", hx - nw / 2 - 18, hy, 15, 24)
    Icons.draw("hooded", hx - nw / 2 - 18, hy, 22, hero.color, a)
    Draw.label_text(name, hx - nw / 2 + 2, hy - 11, nw + 4, "left", "button", hero.color, a)
    local item, box = offer.item, { x = L.x + 40, y = L.y + 126, w = 150, h = 150 }
    Frame.inset(box.x, box.y, box.w, box.h, 10, { 0.10, 0.09, 0.12 })
    if self:is_item_hovered() then
        Draw.set_color(C.gold, 0.8 * a)
        LG.setLineWidth(2)
        LG.rectangle("line", box.x, box.y, box.w, box.h, 10, 10)
    end
    ItemRenderer.draw(item, box.x + box.w / 2, box.y + box.h / 2 - 6, 104, { time = self._time })
    EvolutionText.draw_pips(item, box.x + box.w / 2, box.y + box.h - 14, box.w)
    local tx, tw = box.x + box.w + 24, L.w - box.w - 104
    local title = (item.level > 0 and ("+" .. item.level .. " ") or "") .. I18n.item_name(item)
    Lettering.draw(title, tx, box.y + 4, tw, "left", Draw.fit_size(title, tw, { "item_name", SIZE.body }), "gold", a)
    local chips = {}
    if item:is_weapon() then
        chips[#chips + 1] = EvolutionText.star_label(item)
    end
    chips[#chips + 1] = I18n.t("buyer.awaken", { count = #(item.awakenings or {}) })
    Draw.text(table.concat(chips, " | "), tx, box.y + 36, tw, "left", "button", C.text, a)       -- 성급 | 각성 (한 줄 칩)
    Draw.text(I18n.t("buyer.value", { value = math.floor(offer.value + 0.5) }), tx, box.y + 60, tw, "left", SIZE.small,
        C.text_dim, a)                                                                           -- 기준 가치 · 처분가는 한 행씩
    Draw.text(I18n.t("buyer.sale", { sale = ItemValuation.sale_value(item) }), tx, box.y + 80, tw, "left", SIZE.small,
        C.text_dim, a)
    local price = I18n.t("buyer.offer", { price = offer.price })
    Lettering.draw(price, tx, box.y + 106, tw, "left", "value", "gold", a)
    local pw = Draw.font("value"):getWidth(price)
    local ratio = I18n.t("buyer.ratio", { ratio = string.format("%.2f", offer.ratio) })
    local pulse = 0.7 + 0.3 * math.sin(self._time * 4)
    Frame.inset(tx + pw + 12, box.y + 110, 70, 30, 8, { 0.08, 0.22, 0.12 })
    Draw.label_text(ratio, tx + pw + 12, box.y + 115, 70, "center", "button", C.good, pulse * a)
    for _, button in ipairs(self._buttons) do
        button:draw()
    end
    Draw.text(I18n.t("buyer.hint"), L.x, L.y + L.h - 34, L.w, "center", "label", C.text_dim, a)
    LG.pop()
    if self:is_item_hovered() then
        Tooltip.draw_beside(Tooltip.lines(item, self._workshop:grid_stats().stats[item], self._workshop), L.tip.x, L.tip.y,
            ITEMS.grades[item.grade].color)
    end
end

return SpecialBuyerModal

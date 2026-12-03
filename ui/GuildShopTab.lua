-- ui/GuildShopTab.lua
-- 길드 창 [길드 상점] 탭 (ui/GuildModalView 가 소유 — 구매 규칙은 systems/GuildShop, 품목 data/shop.lua 의 day_offers,
-- 좌표 LAYOUT.guild.shelf · shop_counter).
--   위: 어두운 황동 · 목재 진열 선반 한 줄 — 칸마다 움푹한 진열 칸 · 전용 벡터 아이콘(ui/ShopIcons: 배터리 코일 · 성수병 ·
--       방벽 보강재 · 연마 숫돌 — 그려 넣은 PNG assets/ui/shop/<id>.png 가 있으면 그 그림) · 황동 이름판 · 실에 매단 양피지
--       가격 태그 · 보유량 배지. 고른 칸은 황금 테두리 + 살짝 들림.
--   아래: 고른 품목 안내판 — 큰 아이콘 · 이름 · 효과 · 지금 보유량 · [구매 N G] (고르기 전에는 안내 문구, 버튼은 어둡게).
--   엘리나는 클릭에만 반응한다: 칸을 누르면 그 품목 소개(pick_<id>), 사면 감사, 막히면(골드 부족 · 가득 · 하루 한도) 사유 + 달래는 대사.
--   좌표(스모크 테스트): GuildShopTab.slot_rect(i) (i = day_offers 순서) · buy_rect() · view.selected

local Class = require("lib.classic")
local I18n = require("systems.I18n")
local Button = require("ui.Button")
local Draw = require("ui.Draw")
local Frame = require("ui.Frame")
local ShopIcons = require("ui.ShopIcons")
local TooltipBox = require("ui.TooltipBox")
local UiSheen = require("ui.UiSheen")
local ShockwaveShader = require("ui.ShockwaveShader")
local SHOP = require("data.shop")
local LAYOUT = require("data.layout")
local UI = require("data.ui")

local GuildShopTab = Class:extend()

local LG = love.graphics
local L = LAYOUT.guild
local SH, CT, BODY = L.shelf, L.shop_counter, L.body
local C = UI.color
local SIZE = UI.font_size
-- 품목 강조 색 (선반 빛번짐 · 배지 · 안내판 이름) — 연마석은 주황 · 호박빛 보석 원화(assets/ui/shop/tempering_stone.png)에 맞춘 따뜻한 호박색
local COLORS = { water_barrel = C.link_boost, uv_pack = C.uv, repair_kit = C.good, tempering_stone = { 0.96, 0.56, 0.20 } }
local INK, GOLD = { 0.04, 0.03, 0.03 }, { 1.0, 0.82, 0.38 }
local WOOD, WOOD_DARK, BRASS = { 0.30, 0.19, 0.10 }, { 0.14, 0.08, 0.05 }, { 0.80, 0.62, 0.30 }
local PAPER, PAPER_INK = { 0.90, 0.82, 0.62 }, { 0.22, 0.14, 0.08 }
local BUTTON_W = 190

function GuildShopTab.slot_rect(i)
    local n = #SHOP.day_offers
    local w = (SH.w - SH.slot_gap * (n - 1)) / n
    return { x = SH.x + (i - 1) * (w + SH.slot_gap), y = SH.y, w = w, h = SH.h - SH.plank_h }
end

function GuildShopTab.buy_rect()
    return { x = CT.x + CT.w - BUTTON_W - 16, y = CT.y + CT.h - L.button_h - 16, w = BUTTON_W, h = L.button_h }
end

function GuildShopTab:new(workshop, clerk)
    self._workshop, self._clerk = workshop, clerk
    self.selected, self._time, self._picked_at = nil, 0, 0
    self._hover, self._buy_id, self._buy_at = {}, nil, -10
    local shop = workshop.shop
    self._buy = Button(GuildShopTab.buy_rect(), function()
        local id = self.selected
        return id and I18n.t("guild_ui.buy", { price = shop:price(id) }) or I18n.t("guild_ui.buy_pick")
    end, {
        style = "primary", icon = "coin",
        enabled = function() return self.selected ~= nil and (shop:availability(self.selected)) end,
        disabled_message = function()
            local id = self.selected
            if id == nil then
                return I18n.t("guild_ui.pick_first")
            end
            if workshop.gold < shop:price(id) then
                clerk:say("sorry_gold")
            end
            return select(2, shop:availability(id))
        end,
        on_click = function()
            if shop:buy(self.selected) then
                self._buy_id, self._buy_at = self.selected, self._time
                clerk:say("thanks_buy")
            end
        end,
    })
end

-- 칸을 고른다: 황금 테두리 + 엘리나의 품목 소개
function GuildShopTab:select(i)
    local id = SHOP.day_offers[i]
    if id == nil then
        return
    end
    self.selected, self._picked_at = id, self._time
    self._clerk:say("pick_" .. id)
end

local function inside(r, x, y)
    return x >= r.x and x <= r.x + r.w and y >= r.y and y <= r.y + r.h
end

function GuildShopTab:update(dt, px, py)
    self._time = self._time + dt
    self._pointer = { x = px, y = py }
    local speed = math.min(1, dt * 13)
    for i = 1, #SHOP.day_offers do
        local hot = inside(GuildShopTab.slot_rect(i), px, py)
        self._hover[i] = (self._hover[i] or 0) + ((hot and 1 or 0) - (self._hover[i] or 0)) * speed
    end
    self._buy:update(dt, px, py)
end

function GuildShopTab:mousepressed(x, y)
    if self._buy:contains(x, y) then
        self._buy:press()
        return true
    end
    for i = 1, #SHOP.day_offers do
        if inside(GuildShopTab.slot_rect(i), x, y) then
            self:select(i)
            return true
        end
    end
    return false
end

-- 지금 보유량 (배지 숫자 · 안내판 한 줄)
local function owned(workshop, id)
    local offer = SHOP.offers[id]
    if offer.kind == "supply" then
        local value = math.floor(workshop.supplies:get(offer.supply) + 0.5)
        return value .. "%", I18n.t("guild_ui.owned_supply", { value = value })
    elseif offer.kind == "repair" then
        return math.floor(workshop.hp / workshop.max_hp * 100 + 0.5) .. "%",
            I18n.t("guild_ui.owned_repair", { hp = math.ceil(workshop.hp), max = workshop.max_hp })
    end
    return tostring(workshop.tempering_stones), I18n.t("guild_ui.owned_stone", { have = workshop.tempering_stones,
        left = workshop.shop:remaining(id) or 0, limit = offer.daily_limit or 0 })
end

-- 선반 판자 + 황동 받침쇠
local function plank()
    local y = SH.y + SH.h - SH.plank_h
    Draw.set_color(INK)
    LG.rectangle("fill", SH.x - 8, y - 2, SH.w + 16, SH.plank_h + 6, 4, 4)
    Draw.set_color(WOOD)
    LG.rectangle("fill", SH.x - 6, y, SH.w + 12, SH.plank_h, 3, 3)
    Draw.set_color({ 1, 1, 1 }, 0.08)
    LG.rectangle("fill", SH.x - 6, y, SH.w + 12, 5, 3, 3)
    Draw.set_color(WOOD_DARK, 0.6)
    LG.setLineWidth(1)
    for i = 1, 5 do
        local gy = y + 6 + i * 2.5
        LG.line(SH.x + i * 37, gy, SH.x + i * 37 + 90, gy + 1)
    end
    for _, x in ipairs({ SH.x + 30, SH.x + SH.w - 30 }) do
        Draw.set_color(INK)
        LG.polygon("fill", x - 10, y + SH.plank_h, x + 10, y + SH.plank_h, x, y + SH.plank_h + 16)
        Draw.set_color(BRASS)
        LG.polygon("fill", x - 7, y + SH.plank_h, x + 7, y + SH.plank_h, x, y + SH.plank_h + 11)
    end
end

-- 진열 칸 아래 황동 이름판 (긴 이름은 두 줄)
local function name_plate(text, r)
    local x, y, w, h = r.x + 10, r.y + r.h - 50, r.w - 20, 40
    Draw.set_color(INK)
    LG.rectangle("fill", x - 2, y - 2, w + 4, h + 4, 6, 6)
    Draw.set_color({ 0.20, 0.16, 0.13 })
    LG.rectangle("fill", x, y, w, h, 5, 5)
    Draw.set_color(BRASS, 0.7)
    LG.setLineWidth(1)
    LG.rectangle("line", x + 2.5, y + 2.5, w - 5, h - 5, 4, 4)
    local size = Draw.fit_size(text, w - 12, { "button_small", SIZE.small })
    local rows, step = { text }, Draw.font(size):getHeight()
    if Draw.font(size):getWidth(text) > w - 12 then
        size = SIZE.tiny
        rows, step = TooltipBox.rows(text, size, w - 12)
    end
    local top = y + (h - math.min(2, #rows) * step) / 2
    for i = 1, math.min(2, #rows) do
        Draw.label_text(rows[i], x + 4, top + (i - 1) * step, w - 8, "center", size, GOLD)
    end
end

-- 실에 매단 양피지 가격 태그
local function price_tag(x, y, price)
    local text = price .. " G"
    local w = Draw.font("button_small"):getWidth(text) + 22
    Draw.set_color({ 0.74, 0.62, 0.42 })
    LG.setLineWidth(1)
    LG.line(x + 8, y - 12, x + 14, y + 2)
    Draw.set_color(INK)
    LG.polygon("fill", x - 2, y + 12, x + 10, y - 1, x + w + 2, y - 1, x + w + 2, y + 25, x + 10, y + 25)
    Draw.set_color(PAPER)
    LG.polygon("fill", x + 1, y + 12, x + 11, y + 1, x + w, y + 1, x + w, y + 23, x + 11, y + 23)
    Draw.set_color(INK)
    LG.circle("fill", x + 11, y + 12, 2.5, 8)
    Draw.text(text, x + 16, y + 3, w - 18, "left", "button_small", PAPER_INK)
end

function GuildShopTab:_slot(i, id)
    local r, w = GuildShopTab.slot_rect(i), self._workshop
    local color = COLORS[id] or C.accent
    local chosen = self.selected == id
    local hover = self._hover[i] or 0
    local buy_age = (self._buy_id == id) and (self._time - self._buy_at) or nil
    local buy_pop = (buy_age ~= nil and buy_age < 0.35) and (1 + 0.16 * math.exp(-buy_age * 10) * math.cos(buy_age * 22)) or 1
    local lift = (chosen and (-4 - 2 * math.max(0, 1 - (self._time - self._picked_at) * 4)) or (-3 * hover))
    Frame.inset(r.x, r.y, r.w, r.h, 10, { 0.07, 0.05, 0.05, 0.96 })
    if chosen or hover > 0.02 then
        UiSheen.draw(r.x, r.y, r.w, r.h, {
            corner = 10, band = chosen and 0.24 or 0.14 * hover, rim = chosen and 0.34 or 0.22 * hover,
            tint = chosen and GOLD or color, time = self._time + i * 0.6,
        })
    end
    Draw.set_color(BRASS, 0.35)
    LG.setLineWidth(1)
    LG.rectangle("line", r.x + 4, r.y + 4, r.w - 8, r.h - 8, 8, 8)
    Draw.glow(r.x + r.w / 2, r.y + 74 + lift, 54, color, chosen and 0.36 or (0.16 + 0.12 * hover))
    LG.setColor(0, 0, 0, 0.45)                                  -- 물건 아래 그림자
    LG.ellipse("fill", r.x + r.w / 2, r.y + 118, 38, 6, 24)
    ShopIcons.draw(id, r.x + r.w / 2, r.y + 76 + lift, 78 * buy_pop, self._time)
    if buy_age ~= nil and buy_age < 0.55 then
        local p = buy_age / 0.55
        ShockwaveShader.draw(r.x + r.w / 2, r.y + 76, 18 + 68 * (1 - (1 - p) ^ 2), GOLD, 1 - p, p, 4.5, { seed = i * 2.1 })
    end
    name_plate(I18n.t("shop." .. id .. ".name"), r)
    price_tag(r.x + 10, r.y + 14, w.shop:price(id))
    local badge = owned(w, id)                                  -- 보유량 배지
    local bw = Draw.font("label"):getWidth(badge) + 16
    Draw.set_color(INK)
    LG.rectangle("fill", r.x + r.w - bw - 10, r.y + 12, bw + 4, 24, 11, 11)
    Draw.set_color({ 0.16, 0.13, 0.12 })
    LG.rectangle("fill", r.x + r.w - bw - 8, r.y + 14, bw, 20, 10, 10)
    Draw.label_text(badge, r.x + r.w - bw - 8, r.y + 16, bw, "center", "label", color)
    if chosen then
        Draw.set_color(GOLD, 0.75 + 0.25 * math.sin(self._time * 5))
        LG.setLineWidth(3)
        LG.rectangle("line", r.x - 2, r.y - 2, r.w + 4, r.h + 4, 11, 11)
    elseif hover > 0.1 then
        Draw.set_color(BRASS, 0.8 * hover)
        LG.setLineWidth(2)
        LG.rectangle("line", r.x - 1, r.y - 1, r.w + 2, r.h + 2, 11, 11)
    end
end

function GuildShopTab:_counter()
    Frame.inset(CT.x, CT.y, CT.w, CT.h, 10, { 0.08, 0.07, 0.09, 0.95 })
    local id = self.selected
    if id == nil then
        Draw.text(I18n.t("guild_ui.pick_hint"), CT.x + 24, CT.y + CT.h / 2 - 40, CT.w - 48, "center", SIZE.body, C.text_dim)
        return
    end
    local color = COLORS[id] or C.accent
    local cx, cy = CT.x + 92, CT.y + 92                         -- 큰 아이콘 메달
    Draw.set_color(INK)
    LG.circle("fill", cx, cy, 66, 40)
    Draw.set_color({ 0.13, 0.11, 0.12 })
    LG.circle("fill", cx, cy, 61, 40)
    Draw.set_color(BRASS, 0.8)
    LG.setLineWidth(2)
    LG.circle("line", cx, cy, 58, 40)
    ShopIcons.draw(id, cx, cy, 92, self._time)
    local x, w = CT.x + 180, CT.w - 196
    local name = I18n.t("shop." .. id .. ".name")
    Draw.text(name, x, CT.y + 18, w, "left", Draw.fit_size(name, w, { "item_name", SIZE.body }), color)
    local y = CT.y + 54
    local text = I18n.t("shop." .. id .. ".text", { amount = SHOP.offers[id].amount })
    for _, entry in ipairs({ { text, C.text }, { I18n.t("guild_ui.shop_use." .. id), C.text_dim } }) do
        local rows, step = TooltipBox.rows(entry[1], SIZE.small, w)
        for n, row in ipairs(rows) do
            Draw.text(row, x, y + (n - 1) * step, w + 4, "left", SIZE.small, entry[2])
        end
        y = y + #rows * step + 10
    end
    local _, line = owned(self._workshop, id)
    local count = self._workshop.shop:bought(id)                -- 살수록 값이 오른다 (아침에도 내려가지 않는다)
    if count > 0 then
        Draw.text(I18n.t("guild_ui.price_rise", { count = count, pct = math.floor(SHOP.escalation.step * count * 100 + 0.5) }),
            x, CT.y + CT.h - 76, w - BUTTON_W - 16, "left", SIZE.small, C.accent)
    end
    Draw.text(line, x, CT.y + CT.h - 50, w - BUTTON_W - 16, "left", Draw.fit_size(line, w - BUTTON_W - 16, { SIZE.small, SIZE.tiny,
        12 }), C.text_dim)
end

function GuildShopTab:draw()
    Draw.text(I18n.t("guild_ui.shop_title"), BODY.x, BODY.y + 4, BODY.w, "left", "label", C.accent)
    plank()
    for i, id in ipairs(SHOP.day_offers) do
        self:_slot(i, id)
    end
    self:_counter()
    self._buy:draw()
end

return GuildShopTab

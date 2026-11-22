-- ui/GuildShopTab.lua
-- 길드 창 [길드 상점] 탭 (ui/GuildModalView 가 소유 — 구매 규칙은 systems/GuildShop, 품목 data/shop.lua 의 day_offers).
--   2열 카드: 왼쪽 큰 아이콘 · 품목 이름(색) · 줄바꿈된 효과 요약 · 지금 보유량(UV · 정화수 % / 방벽 / 연마석 + 오늘 남은 구매) ·
--   오른쪽 아래 [구매 N G] 버튼. 사기 전에 막히면(골드 부족 · 가득 참 · 하루 한도) 사유 토스트 + 엘리나의 달래는 대사,
--   사면 엘리나가 감사 포즈와 대사. 카드 호버 = 엘리나의 안내 대사.
--   좌표(스모크 테스트): card_rect(i) · buy_rect(i) (i = day_offers 순서)

local Class = require("lib.classic")
local I18n = require("systems.I18n")
local Button = require("ui.Button")
local Draw = require("ui.Draw")
local Frame = require("ui.Frame")
local Icons = require("ui.Icons")
local TooltipBox = require("ui.TooltipBox")
local SHOP = require("data.shop")
local LAYOUT = require("data.layout")
local UI = require("data.ui")

local GuildShopTab = Class:extend()

local L = LAYOUT.guild
local BODY = L.body
local C = UI.color
local SIZE = UI.font_size
local ICONS = { water_barrel = "brush", uv_pack = "uv", repair_kit = "shield", tempering_stone = "stone" }
local COLORS = { water_barrel = C.link_boost, uv_pack = C.uv, repair_kit = C.good, tempering_stone = C.stone }
local TOP = 30                           -- 머리글 줄
local BUTTON_W = 132

function GuildShopTab.card_rect(i)
    local cols = L.shop_cols
    local w = (BODY.w - L.shop_gap * (cols - 1)) / cols
    local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
    return { x = BODY.x + col * (w + L.shop_gap), y = BODY.y + TOP + row * (L.shop_card_h + L.shop_gap), w = w, h = L.shop_card_h }
end

function GuildShopTab.buy_rect(i)
    local r = GuildShopTab.card_rect(i)
    return { x = r.x + r.w - BUTTON_W - 12, y = r.y + r.h - L.button_h - 12, w = BUTTON_W, h = L.button_h }
end

function GuildShopTab:new(workshop, clerk)
    self._workshop, self._clerk = workshop, clerk
    local shop = workshop.shop
    self._buttons = {}
    for i, id in ipairs(SHOP.day_offers) do
        self._buttons[i] = Button(GuildShopTab.buy_rect(i), function() return I18n.t("guild_ui.buy", { price = shop:price(id) }) end, {
            style = "accent", icon = "coin",
            enabled = function() return (shop:availability(id)) end,
            disabled_message = function()
                if workshop.gold < shop:price(id) then
                    clerk:say("sorry_gold")
                end
                return select(2, shop:availability(id))
            end,
            on_click = function()
                if shop:buy(id) then
                    clerk:say("thanks_buy")
                end
            end,
        })
    end
end

function GuildShopTab:update(dt, px, py)
    local key = nil
    for i, button in ipairs(self._buttons) do
        button:update(dt, px, py)
        local r = GuildShopTab.card_rect(i)
        if px >= r.x and px <= r.x + r.w and py >= r.y and py <= r.y + r.h then
            key = "shop:" .. SHOP.day_offers[i]
        end
    end
    self._clerk:hover(key, "hover_shop")
end

function GuildShopTab:mousepressed(x, y)
    for _, button in ipairs(self._buttons) do
        if button:contains(x, y) then
            button:press()
            return true
        end
    end
    return false
end

-- 지금 보유량 한 줄
local function owned_line(workshop, id)
    local offer = SHOP.offers[id]
    if offer.kind == "supply" then
        return I18n.t("guild_ui.owned_supply", { value = math.floor(workshop.supplies:get(offer.supply) + 0.5) })
    elseif offer.kind == "repair" then
        return I18n.t("guild_ui.owned_repair", { hp = math.ceil(workshop.hp), max = workshop.max_hp })
    end
    return I18n.t("guild_ui.owned_stone", { have = workshop.tempering_stones, left = workshop.shop:remaining(id) or 0,
        limit = offer.daily_limit or 0 })
end

local function draw_card(workshop, i, id)
    local r = GuildShopTab.card_rect(i)
    local color = COLORS[id] or C.accent
    Frame.inset(r.x, r.y, r.w, r.h, 10, { 0.09, 0.08, 0.10, 0.95 })
    Draw.glow(r.x + 44, r.y + 50, 40, color, 0.18)
    Icons.draw(ICONS[id] or "coin", r.x + 44, r.y + 50, 40, color)
    local x, w = r.x + 84, r.w - 96
    local name = I18n.t("shop." .. id .. ".name")
    Draw.text(name, x, r.y + 12, w, "left", Draw.fit_size(name, w, { "item_name", SIZE.body, SIZE.small }), color)
    local rows, step = TooltipBox.rows(I18n.t("shop." .. id .. ".text"), SIZE.small, w)
    for n, row in ipairs(rows) do
        Draw.text(row, x, r.y + 42 + (n - 1) * step, w + 4, "left", SIZE.small, C.text)
    end
    local owned = owned_line(workshop, id)
    Draw.text(owned, r.x + 14, r.y + r.h - 40, r.w - BUTTON_W - 34, "left", Draw.fit_size(owned, r.w - BUTTON_W - 34,
        { SIZE.tiny, 12, 11 }), C.text_dim)
end

function GuildShopTab:draw()
    Draw.text(I18n.t("guild_ui.shop_title"), BODY.x, BODY.y + 4, BODY.w, "left", "label", C.accent)
    for i, id in ipairs(SHOP.day_offers) do
        draw_card(self._workshop, i, id)
    end
    for _, button in ipairs(self._buttons) do
        button:draw()
    end
end

return GuildShopTab

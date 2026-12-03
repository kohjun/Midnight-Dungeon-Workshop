-- ui/GuildAuctionTab.lua
-- 길드 창 [경매장] 탭 (ui/GuildModalView 가 소유 — 규칙 systems/GuildAuction, 수치 data/auction.lua, 좌표 LAYOUT.guild.auction).
--   세션 전 · 오늘 끝: 탭 정중앙 안내판(ui/GuildAuctionHero — 제목 · 남은 개최 배지 · 등장 매물 4줄 · 제한 시간) 안의 큰 금빛
--     [경매 시작] (열 수 있으면 금빛 번짐 · 맥동 테두리, 오늘 끝이면 어둡게 + "오늘 경매 끝 / 아침 초기화")
--   세션 중: 위 띠 = 남은 시간 막대 "32초" · 오늘 n / 1 · 보유 골드 (창을 닫아도 흐른다 — [길드] 버튼 배지)
--   매물 줄(최대 5): 종류 태그(팝니다 금빛 · 삽니다 청록) · 그림 · 이름 "+N 이름 | 3성" · 값 "N G | 시세 x1.05" · 남은 수명 막대 ·
--   [구매 N G] / [판매 N G] (골드 부족 · 맞는 내 유물 없음이면 어둡게). 서술 문장 없음, 한 줄 안의 구분은 "|" 세로선.
--   매물 줄에 마우스를 올리면 그 유물 정보 툴팁 (ui/AuctionTooltip — 길드 창이 맨 위에 draw_overlay 로 그린다)
--   좌표(스모크 테스트): GuildAuctionTab.start_rect() · row_rect(i) · button_rect(i)

local Class = require("lib.classic")
local I18n = require("systems.I18n")
local Button = require("ui.Button")
local Draw = require("ui.Draw")
local Frame = require("ui.Frame")
local Icons = require("ui.Icons")
local ItemRenderer = require("ui.ItemRenderer")
local EvolutionText = require("ui.EvolutionText")
local GuildAuctionHero = require("ui.GuildAuctionHero")
local AuctionTooltip = require("ui.AuctionTooltip")
local AUCTION = require("data.auction")
local LAYOUT = require("data.layout")
local UI = require("data.ui")

local GuildAuctionTab = Class:extend()

local LG = love.graphics
local A = LAYOUT.guild.auction
local C = UI.color
local SIZE = UI.font_size
local SELL_COLOR, BUY_COLOR = { 1.0, 0.80, 0.36 }, { 0.42, 0.86, 0.82 }

function GuildAuctionTab.start_rect()
    return A.start
end

function GuildAuctionTab.row_rect(i)
    local r = A.row
    return { x = r.x, y = r.y + (i - 1) * (r.h + r.gap), w = r.w, h = r.h }
end

function GuildAuctionTab.button_rect(i)
    local r = GuildAuctionTab.row_rect(i)
    return { x = r.x + r.w - A.button_w - 12, y = r.y + (r.h - 42) / 2, w = A.button_w, h = 42 }
end

function GuildAuctionTab:new(workshop, clerk)
    self._workshop, self._clerk = workshop, clerk
    self._px, self._py = -1, -1
    local auction = workshop.auction
    self._start = Button(GuildAuctionTab.start_rect(), function() return I18n.t("auction.start") end, {
        style = "primary", icon = "hourglass", text = { role = "ui", size = 20 }, hover_scale = 0.05,
        visible = function() return not auction.active end,
        enabled = function() return auction:block() == nil end,
        disabled_message = function() return I18n.t(auction:block() or "auction.used") end,
        on_click = function()
            if auction:start() then
                clerk:say("tab_auction")
            end
        end,
    })
    self._rows = {}
    for i = 1, AUCTION.max_listings do
        self._rows[i] = Button(GuildAuctionTab.button_rect(i), function() return self:_button_label(i) end, {
            style = "accent", text = "button_small",
            visible = function() return auction.listings[i] ~= nil end,
            enabled = function() return self:_row_ok(i) end,
            disabled_message = function()
                local listing = auction.listings[i]
                return listing and I18n.t(listing.kind == "buy" and "auction.no_match" or "disabled.no_gold",
                    { price = listing.price or 0 }) or nil
            end,
            on_click = function()
                local listing = auction.listings[i]
                if listing ~= nil and (listing.kind == "sell" and auction:buy(i) or listing.kind == "buy" and auction:sell(i)) then
                    clerk:say("thanks_buy")
                end
            end,
        })
    end
end

function GuildAuctionTab:_button_label(i)
    local auction = self._workshop.auction
    local listing = auction.listings[i]
    if listing == nil then
        return ""
    elseif listing.kind == "sell" then
        return I18n.t("auction.buy", { price = listing.price })
    end
    return I18n.t("auction.sell", { price = auction:offer_price(i) or 0 })
end

function GuildAuctionTab:_row_ok(i)
    local auction = self._workshop.auction
    local listing = auction.listings[i]
    if listing == nil then
        return false
    elseif listing.kind == "sell" then
        return self._workshop.gold >= listing.price
    end
    return auction:candidate(i) ~= nil
end

function GuildAuctionTab:update(dt, pointer_x, pointer_y)
    self._px, self._py = pointer_x, pointer_y
    self._start:update(dt, pointer_x, pointer_y)
    for _, button in ipairs(self._rows) do
        button:update(dt, pointer_x, pointer_y)
    end
end

function GuildAuctionTab:mousepressed(x, y)
    if self._start:contains(x, y) then
        self._start:press()
        return true
    end
    for _, button in ipairs(self._rows) do
        if button:contains(x, y) then
            button:press()
            return true
        end
    end
    return false
end

local function bar(x, y, w, h, ratio, color)
    Draw.set_color({ 0.05, 0.04, 0.05 }, 0.9)
    LG.rectangle("fill", x, y, w, h, h / 2, h / 2)
    Draw.set_color(color)
    LG.rectangle("fill", x, y, w * math.max(0, math.min(1, ratio)), h, h / 2, h / 2)
end

-- 세션 중 위 띠: 남은 시간 막대 · 오늘 n / 1 · 보유 골드
function GuildAuctionTab:_top()
    local auction, t = self._workshop.auction, A.top
    Frame.inset(t.x, t.y, t.w, t.h, 8)
    local used = I18n.t("auction.today", { count = auction.used_today, max = AUCTION.per_day })
    Draw.text(used, t.x + t.w - 220, t.y + 10, 206, "right", SIZE.small, C.text_dim)
    Draw.text(I18n.t("auction.gold", { gold = self._workshop.gold }), t.x + t.w - 220, t.y + 34, 206, "right", SIZE.small, C.gold)
    local seconds = math.max(0, math.ceil(auction.time_left))
    Draw.text(I18n.t("auction.time", { seconds = seconds }), t.x + 16, t.y + 8, 240, "left", "button", C.accent)
    bar(t.x + 16, t.y + 42, t.w - 260, 12, auction.time_left / AUCTION.duration, seconds <= 10 and C.danger or C.gold)
end

-- 세션 전 · 오늘 끝: 정중앙 안내판 + 큰 [경매 시작]
function GuildAuctionTab:_idle()
    GuildAuctionHero.draw(self._workshop.auction)
    if self._start:is_enabled() then
        GuildAuctionHero.draw_button_glow(self._start.rect, self._start._anim.hover, love.timer.getTime())
    end
    self._start:draw()
end

local function draw_listing(self, i, listing)
    local r = GuildAuctionTab.row_rect(i)
    local sell = listing.kind == "sell"
    local color = sell and SELL_COLOR or BUY_COLOR
    Frame.inset(r.x, r.y, r.w, r.h, 8)
    if self:hovered_row() == i then
        Draw.set_color(color, 0.08)
        LG.rectangle("fill", r.x, r.y, r.w, r.h, 8, 8)
    end
    Draw.set_color(color, 0.85)
    LG.rectangle("fill", r.x + 4, r.y + 4, 6, r.h - 8, 3, 3)
    Draw.text(I18n.t(sell and "auction.kind_sell" or "auction.kind_buy"), r.x + 16, r.y + 8, 80, "left", "label", color)
    local cx, cy = r.x + 130, r.y + r.h / 2
    local name, detail
    if listing.catalyst ~= nil then
        Icons.draw("star", cx, cy, 40, color, 1)
        name = I18n.t("evolution.catalysts." .. listing.catalyst)
        detail = I18n.t("auction.price", { price = listing.price })
    elseif listing.ward then
        Icons.draw("shield", cx, cy, 40, color, 1)
        name = I18n.t("auction.ward")
        detail = I18n.t("auction.price", { price = listing.price })
    elseif sell then
        ItemRenderer.draw(listing.item, cx, cy, 54, { badges = true })
        name = I18n.t(listing.item.level > 0 and "auction.item_name" or "auction.item_name_plain", { name = I18n.item_name(listing.item),
            level = listing.item.level, star = EvolutionText.star_label(listing.item) })
        detail = I18n.t("auction.price", { price = listing.price })
    else
        name = I18n.t("auction.want", { name = I18n.t("items." .. listing.proto_id .. ".name"), star = listing.min_star })
        local offer = self._workshop.auction:offer_price(i)
        detail = offer and I18n.t("auction.offer", { price = offer }) or I18n.t("auction.offer_none")
    end
    local text_x, text_w = r.x + 172, r.w - A.button_w - 196
    Draw.text(name, text_x, r.y + 10, text_w, "left", Draw.fit_size(name, text_w, { "item_name", SIZE.body, SIZE.small }), C.text)
    Draw.text(detail .. " | " .. I18n.t("auction.ratio", { ratio = string.format("%.2f", listing.ratio or 1) }),
        text_x, r.y + 38, text_w, "left", SIZE.small, C.gold)
    bar(text_x, r.y + r.h - 12, text_w, 5, listing.life / listing.max_life, color)
    self._rows[i]:draw()
end

-- 포인터가 가리키는 매물 줄 번호 (없으면 nil)
function GuildAuctionTab:hovered_row()
    local auction = self._workshop.auction
    for i = 1, auction.active and #auction.listings or 0 do
        local r = GuildAuctionTab.row_rect(i)
        if self._px >= r.x and self._px <= r.x + r.w and self._py >= r.y and self._py <= r.y + r.h then
            return i
        end
    end
    return nil
end

-- 창의 다른 그림 위에: 가리킨 매물의 정보
function GuildAuctionTab:draw_overlay()
    local i = self:hovered_row()
    if i ~= nil then
        AuctionTooltip.draw(self._workshop, i)
    end
end

function GuildAuctionTab:draw()
    local auction = self._workshop.auction
    if not auction.active then
        self:_idle()
        return
    end
    self:_top()
    for i, listing in ipairs(auction.listings) do
        draw_listing(self, i, listing)
    end
    if auction.active and #auction.listings == 0 then
        Draw.text(I18n.t("auction.waiting"), A.row.x, A.row.y + 40, A.row.w, "center", SIZE.body, C.text_dim)
    end
end

return GuildAuctionTab

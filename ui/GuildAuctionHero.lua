-- ui/GuildAuctionHero.lua
-- 길드 창 [경매장] 탭 — 세션이 열리기 전(그리고 오늘 횟수를 다 쓴 뒤) 탭 정중앙의 큰 안내판 (ui/GuildAuctionTab 이 그린다).
-- 규칙 없음 — 숫자는 data/auction.lua 에서 바로 읽는다, 좌표 LAYOUT.guild.auction.hero.
--   [공용 판(UiSkin panel_frame)] 금박 제목 "길드 경매장" + 남은 개최 배지 — 구분선 — "등장 매물" + 매물 줄 4개
--   (아이콘 · 2성~3성 희귀 무기 / +3~+6 고강화 완제품 / 정가 85%~115% 고가 매입 / 진화 촉매) — 구분선 — 모래시계 제한 시간 —
--   큰 금빛 [경매 시작](GuildAuctionTab 의 버튼 — 열 수 있으면 금빛 번짐 · 맥동 테두리) — 아래 상태 줄(오늘 끝 · 아침 초기화 / 낮에만)

local I18n = require("systems.I18n")
local Draw = require("ui.Draw")
local Frame = require("ui.Frame")
local Icons = require("ui.Icons")
local Lettering = require("ui.Lettering")
local UiSkin = require("ui.UiSkin")
local AUCTION = require("data.auction")
local LAYOUT = require("data.layout")
local UI = require("data.ui")

local GuildAuctionHero = {}

local LG = love.graphics
local H = LAYOUT.guild.auction.hero
local C = UI.color
local SIZE = UI.font_size
local ROW_H, ROW_GAP = 34, 5

-- 매물 예고 줄 { icon, text, color } (data/auction.lua 의 범위)
function GuildAuctionHero.lots()
    local stars = {}
    for _, entry in ipairs(AUCTION.star_weights) do
        stars[#stars + 1] = entry.star
    end
    local low, high = math.min(unpack(stars)), math.max(unpack(stars))
    return {
        { icon = "star", color = C.gold, text = I18n.t("auction.lot_star", { min = low, max = high }) },
        { icon = "hammer", color = { 1.0, 0.62, 0.30 }, text = I18n.t("auction.lot_forge",
            { min = AUCTION.level_range[1], max = AUCTION.level_range[2] }) },
        { icon = "coin", color = { 0.42, 0.86, 0.82 }, text = I18n.t("auction.lot_buy",
            { min = math.floor(AUCTION.price_range[1] * 100 + 0.5), max = math.floor(AUCTION.price_range[2] * 100 + 0.5) }) },
        { icon = "gem", color = { 0.78, 0.60, 1.0 }, text = I18n.t("auction.lot_catalyst") },
        { icon = "shield", color = { 0.55, 0.80, 0.95 }, text = I18n.t("auction.lot_ward",
            { min = AUCTION.ward_price[1], max = AUCTION.ward_price[2] }) },
    }
end

local function divider(y)
    local x, w = H.x + 40, H.w - 80
    if not UiSkin.divider(x, y, w, C.gold, 0.6) then
        Draw.set_color(C.panel_border, 0.6)
        LG.setLineWidth(1)
        LG.line(x, y + 0.5, x + w, y + 0.5)
    end
end

local function badge(text, cx, y, color)
    local font = Draw.font("button")
    local w, h = font:getWidth(text) + 28, font:getHeight() + 10
    Frame.inset(cx - w / 2, y, w, h, h / 2)
    Draw.set_color(color, 0.85)
    LG.setLineWidth(1.5)
    LG.rectangle("line", cx - w / 2 + 0.5, y + 0.5, w - 1, h - 1, h / 2, h / 2)
    Draw.text(text, cx - w / 2, y + 5, w, "center", "button", color)
end

-- 시작 버튼 뒤 금빛 번짐 · 맥동 테두리 (열 수 있을 때만, 가리키면 더 밝게)
function GuildAuctionHero.draw_button_glow(rect, hover, time)
    local pulse = 0.5 + 0.5 * math.sin(time * 3.2)
    Draw.glow(rect.x + rect.w / 2, rect.y + rect.h / 2, rect.w * 0.62, C.gold, 0.16 + 0.10 * pulse + 0.18 * hover)
    Draw.set_color(C.gold, 0.45 + 0.35 * pulse + 0.2 * hover)
    LG.setLineWidth(2 + hover)
    LG.rectangle("line", rect.x - 5, rect.y - 5, rect.w + 10, rect.h + 10, 12, 12)
end

-- auction = systems/GuildAuction (세션이 열려 있지 않을 때만 부른다)
function GuildAuctionHero.draw(auction)
    Frame.panel(H.x, H.y, H.w, H.h, { style = "dark" })
    local cx = H.x + H.w / 2
    Lettering.draw(I18n.t("auction.title"), H.x, H.y + 20, H.w, "center", "title", "gold")
    local left = math.max(0, AUCTION.per_day - auction.used_today)
    badge(I18n.t("auction.left", { left = left, max = AUCTION.per_day }), cx, H.y + 62, left > 0 and C.gold or C.text_disabled)
    divider(H.y + 104)
    Draw.text(I18n.t("auction.lots_title"), H.x, H.y + 114, H.w, "center", "label", C.text_dim)
    local rx, rw = H.x + 56, H.w - 112
    for i, lot in ipairs(GuildAuctionHero.lots()) do
        local ry = H.y + 136 + (i - 1) * (ROW_H + ROW_GAP)
        Frame.inset(rx, ry, rw, ROW_H, 8)
        Draw.set_color(lot.color, 0.18)
        LG.circle("fill", rx + 26, ry + ROW_H / 2, 13, 24)
        Icons.draw(lot.icon, rx + 26, ry + ROW_H / 2, 18, lot.color, 1)
        local size = Draw.fit_size(lot.text, rw - 64, { "button", SIZE.tiny })
        Draw.text(lot.text, rx + 52, ry + (ROW_H - Draw.font(size):getHeight()) / 2, rw - 64, "left", size, C.text)
    end
    divider(H.y + 338)
    local limit = I18n.t("auction.limit", { seconds = AUCTION.duration })
    local font = Draw.font("button")
    local tw = font:getWidth(limit) + 24
    Icons.draw("hourglass", cx - tw / 2 + 8, H.y + 358, 16, C.accent, 1)
    Draw.text(limit, cx - tw / 2 + 22, H.y + 358 - font:getHeight() / 2, tw, "left", "button", C.accent)
    local reason = auction:block()
    if reason ~= nil and reason ~= "auction.running" then
        local lines = reason == "auction.used" and (I18n.t("auction.used") .. "\n" .. I18n.t("auction.reset")) or I18n.t(reason)
        Draw.text(lines, H.x + 20, H.y + H.h - 46, H.w - 40, "center", SIZE.small, C.text_dim)
    end
end

return GuildAuctionHero

-- ui/AuctionTooltip.lua
-- 길드 경매 매물 호버 툴팁 (ui/GuildAuctionTab 의 draw_overlay — 상자 · 영역 구분선은 ui/Tooltip). 규칙 계산 없음.
-- 커서를 따라가지 않고 왼쪽 카운터 위 정해진 자리(data/layout.lua 의 guild.auction.tip)에 — 매물 줄 · [구매] [판매] 를 가리지 않는다.
--   팝니다 유물 = 유물 툴팁 그대로(공격 · 성급 · 효과 …) + 경매가 · 시세 / 팝니다 촉매 = 이름 · 게이지 +N · 경매가 · 시세 /
--   삽니다 = 넘기게 될 내 유물이 있으면 그 유물 툴팁 + 제시가 · 시세, 없으면 찾는 원형(분류 · 계열 · 최소 성급 · 설명)

local I18n = require("systems.I18n")
local Tooltip = require("ui.Tooltip")
local AUCTION_COLORS = { sell = { 1.0, 0.80, 0.36 }, buy = { 0.42, 0.86, 0.82 } }
local ITEMS = require("data.items")
local EVOLUTION = require("data.weapon_evolution")
local TIP = require("data.layout").guild.auction.tip
local UI = require("data.ui")

local AuctionTooltip = {}

local C = UI.color
local SIZE = UI.font_size

local function line(text, color, size, section)
    return { text = text, color = color or C.text, size = size or SIZE.small, section = section }
end

local function ratio_text(listing)
    return string.format("%.2f", listing.ratio or 1)
end

-- 경매가 · 제시가 줄을 가치 영역(price)의 맨 끝에 끼운다
local function insert_price(lines, entry)
    local at = #lines + 1
    for i, existing in ipairs(lines) do
        if existing.section == "price" then
            at = i + 1
        end
    end
    entry.section = "price"
    table.insert(lines, at, entry)
    return lines
end

-- 매물 index 의 툴팁 줄, 강조색
function AuctionTooltip.lines(workshop, index)
    local auction = workshop.auction
    local listing = auction.listings[index]
    if listing == nil then
        return nil
    end
    local accent = AUCTION_COLORS[listing.kind]
    if listing.kind == "sell" then
        local price = line(I18n.t("auction.tip.price", { price = listing.price, ratio = ratio_text(listing) }), C.gold, SIZE.body, "stats")
        if listing.item ~= nil then
            return insert_price(Tooltip.lines(listing.item, nil, workshop), price), ITEMS.grades[listing.item.grade].color
        end
        if listing.ward then
            return { line(I18n.t("auction.ward"), accent, "tooltip_name", "head"),
                line(I18n.t("auction.tip.ward", { count = workshop.forge.wards or 0 }), C.good, nil, "stats"), price }, accent
        end
        local points = EVOLUTION.catalysts[listing.catalyst]
        return { line(I18n.t("evolution.catalysts." .. listing.catalyst), accent, "tooltip_name", "head"),
            line(I18n.t("auction.tip.gauge", { points = points }), C.good, nil, "stats"), price }, accent
    end
    local mine = auction:candidate(index)
    if mine ~= nil then
        local area = workshop.inventory:locate(mine)
        local stat = area == "grid" and workshop:grid_stats().stats[mine] or nil
        return insert_price(Tooltip.lines(mine, stat, workshop), line(I18n.t("auction.tip.offer",
            { price = auction:offer_price(index), ratio = ratio_text(listing) }), accent, SIZE.body, "stats")), accent
    end
    local proto = ITEMS.prototypes[listing.proto_id]
    local lines = { line(I18n.t("items." .. listing.proto_id .. ".name"), C.text, "tooltip_name", "head") }
    local archetype = ITEMS.archetypes[proto.archetype]
    if archetype ~= nil then
        lines[#lines + 1] = line(I18n.t("tooltip.archetype", { name = I18n.t("archetypes." .. proto.archetype) }), archetype.color, nil, "head")
    end
    lines[#lines + 1] = line(I18n.t("auction.tip.want", { star = listing.min_star }), accent, nil, "stats")
    lines[#lines + 1] = line(I18n.t("auction.no_match"), C.danger, nil, "stats")
    lines[#lines + 1] = line(I18n.t("items." .. listing.proto_id .. ".description"), C.text_dim, nil, "effects")
    return lines, accent
end

function AuctionTooltip.draw(workshop, index)
    local lines, accent = AuctionTooltip.lines(workshop, index)
    if lines ~= nil then
        Tooltip.draw_beside(lines, TIP.x, TIP.y, accent)
    end
end

return AuctionTooltip

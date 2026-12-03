-- systems/GuildAuction.lua
-- 길드 경매장 (workshop.auction — 수치 data/auction.lua). 그리기 금지.
--   start(): 낮에 하루 per_day 번 — duration 초 세션이 열린다 ("auction:started"). update(dt) 는 실제 시간으로 RunState 가 (창을 닫아도)
--     부른다 — 남은 시간 · 매물 수명이 줄고 post_interval 마다 매물이 게시된다("auction:posted"), 0 이 되면 close("time"). 밤이 시작되면
--     close("night") (Workshop:start_night), 아침이면 new_day().
--   매물: { kind = "sell", item | catalyst | ward(용광로 파괴 방지권), price, life } — buy(i): 골드를 내고 받는다(유물은 자동 배치 — 자리가 없으면 거절, 촉매는 workshop.evolution) /
--         { kind = "buy", proto_id, min_star, min_level, ratio, life } — sell(i): 조건에 맞는 내 유물(작업대 → 임시 거치대 → 진열장 순 첫 유물,
--         candidate(i))을 넘기고 그 유물의 기준 가치 × ratio 를 받는다 (주인공이 장착한 장비는 넘기지 않는다)
--   난수는 "market" 스트림. 저장: used_today 만 (열린 세션은 이어지지 않는다 — 이어 하면 마감된 상태).

local Class = require("lib.classic")
local EventBus = require("core.EventBus")
local RNG = require("core.RNG")
local I18n = require("systems.I18n")
local ItemFactory = require("systems.ItemFactory")
local ItemValuation = require("systems.ItemValuation")
local AUCTION = require("data.auction")
local ITEMS = require("data.items")

local GuildAuction = Class:extend()

local SELL_AREAS = { "bench", "storage", "grid" }

function GuildAuction:new(workshop)
    self._workshop = workshop
    self.used_today = 0
    self.active, self.time_left, self.listings, self._next_post = false, 0, {}, 0
    self.deals = 0                      -- 이번 런의 거래 수 (밸런스 보고)
end

local function message(key, vars, kind)
    EventBus.emit("ui:message", { text = I18n.t(key, vars), kind = kind or "warn" })
end

-- 지금 시작할 수 없는 사유 키 (시작할 수 있으면 nil)
function GuildAuction:block()
    if not self._workshop:is_day() then
        return "disabled.day_only"
    elseif self.active then
        return "auction.running"
    elseif self.used_today >= AUCTION.per_day then
        return "auction.used"
    end
    return nil
end

function GuildAuction:start()
    local reason = self:block()
    if reason ~= nil then
        message(reason)
        return false
    end
    self.used_today = self.used_today + 1
    self.active, self.time_left, self.listings, self._next_post = true, AUCTION.duration, {}, AUCTION.first_post
    EventBus.emit("auction:started", { duration = AUCTION.duration })
    return true
end

function GuildAuction:close(reason)
    if not self.active then
        return
    end
    self.active, self.time_left, self.listings = false, 0, {}
    EventBus.emit("auction:closed", { reason = reason or "time" })
end

function GuildAuction:new_day()
    self:close("night")
    self.used_today = 0
end

local function ratio(rng)
    return rng:float(AUCTION.price_range[1], AUCTION.price_range[2])
end

local function proto_pool(workshop, weapons_only)
    local ids = {}
    for _, id in ipairs(ItemFactory.prototype_ids()) do
        local proto = ITEMS.prototypes[id]
        if (not weapons_only or proto.category == "weapon") and proto.innate_flaw == nil
            and ItemFactory.available(id, workshop.unlocked_relics) then
            ids[#ids + 1] = id
        end
    end
    return ids
end

-- 팝니다: 진화 촉매 · 2 · 3성 무기 · 고강화 유물/무기
function GuildAuction:_sell_listing(rng)
    local r = ratio(rng)
    if rng:chance(AUCTION.catalyst_chance) then
        local kind = rng:chance(0.3) and "high" or "mid"
        return { kind = "sell", catalyst = kind, price = math.floor(AUCTION.catalyst_price[kind] * r + 0.5), ratio = r }
    end
    if rng:chance(AUCTION.ward_chance) then                    -- 용광로 파괴 방지권 (값은 범위 안 — 시세 = 범위 가운데 대비)
        local price = rng:int(AUCTION.ward_price[1], AUCTION.ward_price[2])
        return { kind = "sell", ward = true, price = price, ratio = price * 2 / (AUCTION.ward_price[1] + AUCTION.ward_price[2]) }
    end
    local high = rng:chance(AUCTION.high_level_chance)
    local ids = proto_pool(self._workshop, not high)
    local id = ids[rng:int(1, #ids)]
    local grade = rng:weighted_pick(AUCTION.grade_weights).grade
    local level = high and rng:int(AUCTION.level_range[1], AUCTION.level_range[2]) or 0
    local star = nil
    if not high and ITEMS.prototypes[id] ~= nil and ITEMS.prototypes[id].category == "weapon" then
        star = rng:weighted_pick(AUCTION.star_weights).star
        grade = ItemFactory.grade_for_star(grade, star)        -- 2성은 희귀 · 3성은 유니크 이상 (등급 상한)
    end
    local item = ItemFactory.make_ready(id, grade, level)
    item.star = star or item.star
    return { kind = "sell", item = item, price = ItemValuation.market_price(item, r), ratio = r }
end

-- 삽니다: own_chance 로 지금 가진 유물의 원형 (그 성급 이하 · +0 이상), 아니면 무작위 원형
function GuildAuction:_buy_listing(rng)
    local owned = {}
    for _, area in ipairs(SELL_AREAS) do
        for index = 1, self._workshop.inventory:size(area) do
            local item = self._workshop.inventory:get(area, index)
            if item ~= nil and item.owned then
                owned[#owned + 1] = item
            end
        end
    end
    local listing = { kind = "buy", ratio = ratio(rng), min_star = 1, min_level = 0 }
    if #owned > 0 and rng:chance(AUCTION.own_chance) then
        local item = owned[rng:int(1, #owned)]
        listing.proto_id, listing.min_star = item.proto_id, item:star_level()
    else
        local ids = proto_pool(self._workshop, false)
        listing.proto_id = ids[rng:int(1, #ids)]
    end
    return listing
end

function GuildAuction:_post()
    if #self.listings >= AUCTION.max_listings then
        return
    end
    local rng = RNG.stream("market")
    local sell = rng:chance(AUCTION.kind_weights.sell / (AUCTION.kind_weights.sell + AUCTION.kind_weights.buy))
    local listing = sell and self:_sell_listing(rng) or self:_buy_listing(rng)
    listing.life = rng:float(AUCTION.listing_life[1], AUCTION.listing_life[2])
    listing.max_life = listing.life
    self.listings[#self.listings + 1] = listing
    EventBus.emit("auction:posted", { listing = listing })
end

function GuildAuction:update(dt)
    if not self.active then
        return
    end
    self.time_left = self.time_left - dt
    for i = #self.listings, 1, -1 do
        local listing = self.listings[i]
        listing.life = listing.life - dt
        if listing.life <= 0 then
            table.remove(self.listings, i)
        end
    end
    self._next_post = self._next_post - dt
    while self._next_post <= 0 and self.time_left > 0 do
        self:_post()
        self._next_post = self._next_post + RNG.stream("market"):float(AUCTION.post_interval[1], AUCTION.post_interval[2])
    end
    if self.time_left <= 0 then
        self:close("time")
    end
end

-- 삽니다 매물에 넘길 내 유물 (없으면 nil)
function GuildAuction:candidate(index)
    local listing = self.listings[index]
    if listing == nil or listing.kind ~= "buy" then
        return nil
    end
    for _, area in ipairs(SELL_AREAS) do
        for slot = 1, self._workshop.inventory:size(area) do
            local item = self._workshop.inventory:get(area, slot)
            if item ~= nil and item.owned and item.proto_id == listing.proto_id and item:star_level() >= listing.min_star
                and item.level >= listing.min_level and not self._workshop.forge:is_locked(item) then
                return item
            end
        end
    end
    return nil
end

-- 삽니다 매물이 쳐 줄 값 (넘길 유물이 없으면 nil)
function GuildAuction:offer_price(index)
    local item = self:candidate(index)
    return item and ItemValuation.market_price(item, self.listings[index].ratio) or nil
end

function GuildAuction:buy(index)
    local listing, workshop = self.listings[index], self._workshop
    if not self.active or listing == nil or listing.kind ~= "sell" then
        return false
    elseif workshop.gold < listing.price then
        message("msg.not_enough_gold", { price = listing.price })
        return false
    elseif listing.item ~= nil and workshop:route_item(listing.item) == nil then
        message("msg.no_room", { reason = I18n.t("reason.display_full") })
        return false
    end
    workshop:spend_gold(listing.price, "auction")
    if listing.catalyst ~= nil then
        workshop.evolution:add_catalyst(listing.catalyst, 1)
    elseif listing.ward then
        workshop.forge:add_wards(1)
    else
        workshop:store_item(listing.item)
    end
    table.remove(self.listings, index)
    self.deals = self.deals + 1
    EventBus.emit("auction:bought", { listing = listing, price = listing.price })
    return true
end

function GuildAuction:sell(index)
    local item = self.active and self:candidate(index) or nil
    if item == nil then
        message("auction.no_match")
        return false
    end
    local price = self:offer_price(index)
    local listing = table.remove(self.listings, index)
    self._workshop.inventory:remove(item)
    self._workshop:add_gold(price, "auction")
    self.deals = self.deals + 1
    EventBus.emit("auction:sold", { listing = listing, item = item, price = price })
    return true
end

return GuildAuction

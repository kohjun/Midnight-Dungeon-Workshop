-- tools/SmokeWard.lua
-- 용광로 파괴 방지권 (systems/Forge 의 wards · 길드 경매장 매물): 경매 매물의 값 범위 · 구매 = 보유 +1 · 파괴가 하락으로 바뀌며 한 장 소모 ·
--   방지권이 없으면 예전처럼 파괴 · 저장 왕복 · 안내 문구.

local SmokeWard = {}

local function check(ok, message)
    if not ok then
        error("SmokeWard: " .. message, 2)
    end
end

local function forge_once(w, force)
    check(w.forge:start(force), "the forge should start")
    while w.forge.forging ~= nil do
        w.forge:update(0.1)
    end
end

local function run_checks(w)
    local AUCTION = require("data.auction")
    local RNG = require("core.RNG")
    local I18n = require("systems.I18n")
    local RunSave = require("systems.RunSave")
    local rng, wards = RNG.stream("market"), 0
    for _ = 1, 600 do
        local listing = w.auction:_sell_listing(rng)
        if listing.ward then
            wards = wards + 1
            check(listing.price >= AUCTION.ward_price[1] and listing.price <= AUCTION.ward_price[2],
                "a ward lot costs within the data range, got " .. listing.price)
        end
    end
    check(wards > 600 * AUCTION.ward_chance * 0.5 and wards < 600 * AUCTION.ward_chance * 1.6, "ward lots appear at about the data chance, got " .. wards)

    w.auction.active = true
    w.auction.listings = { { kind = "sell", ward = true, price = 400, ratio = 1, life = 10 } }
    local gold = w.gold
    check(w.auction:buy(1), "a ward lot can be bought")
    check(w.forge.wards == 1 and w.gold == gold - 400, "buying adds one ward and takes the price")
    w.auction.active, w.auction.listings = false, {}

    local item = require("systems.ItemFactory").make_ready("flame_sword", "common", 6)
    w.inventory:place(item, "furnace", 1)
    forge_once(w, "destroyed")
    check(w.inventory:locate(item) == "furnace" and item.level == 5, "a ward turns a break into a -1 drop")
    check(w.forge.wards == 0, "the ward is spent")
    local saved = RunSave.capture(w)
    check(saved.systems.forge.wards == 0, "the ward count is saved")
    forge_once(w, "destroyed")
    check(w.inventory:locate(item) == nil, "without a ward the break destroys the item as before")
    for _, key in ipairs({ "auction.ward", "auction.lot_ward", "auction.tip.ward", "bench.forge_ward", "fx.ward_gained", "fx.ward_used" }) do
        check(I18n.t(key, { count = 1, min = 1, max = 2 }) ~= key, "locale key " .. key)
    end
end

function SmokeWard.run(log)
    local w = require("systems.Workshop")({ difficulty = "broker" })
    w.gold, w.tempering_stones = 1000000, 999
    local ok, err = pcall(run_checks, w)
    w:destroy()
    if not ok then
        error(err, 0)
    end
    log("forge ward ok (auction lot price in range, buy = +1, break becomes a drop and spends it, no ward = break, saved)")
end

return SmokeWard

-- tools/BalanceAuction.lua
-- 밸런스 AI(tools/BalanceAI)의 길드 경매장 판단 (실제 systems/GuildAuction API — 40초 세션을 STEP 초씩 진행하며 판단한다).
--   하루 한 번, 다가오는 결계 유지비 + RESERVE 를 남길 수 있을 때 [경매 시작]:
--     팝니다: 진화 촉매 · 진열장 · 장비 무기와 같은 원형(흡수 재료)이거나 2성 이상 무기 · 고강화 무기를 여유 골드 안에서 산다
--     삽니다: 맞는 내 유물이 작업대 · 임시 거치대에 있으면(진열장 · 장비창은 건드리지 않는다) 판다 — 일반 처분(50%)보다 비싸다
-- 기록: record.auction_bought · record.auction_sold

local BalanceAuction = {}

local STEP = 0.5
local RESERVE = 600
local MATERIAL_SHARE = 0.4      -- 흡수 재료(같은 원형) · 고강화 무기는 여유 골드의 이 몫 안에서만

local function spare(w, due)
    return w.gold - due - RESERVE
end

-- 진열장 · 장비창에 같은 원형 무기가 있는가 (흡수 재료가 된다)
local function owned_proto(w, proto_id)
    for _, area in ipairs({ "grid", "hero" }) do
        for index = 1, w.inventory:size(area) do
            local item = w.inventory:get(area, index)
            if item ~= nil and item.proto_id == proto_id then
                return true
            end
        end
    end
    return false
end

-- 살 만한 매물인가: 촉매 · 진열장 최약 무기보다 센 2성 이상 무기 · (값이 여유의 일부면) 흡수 재료 · 고강화 무기
local function wanted(w, listing, budget)
    if listing.catalyst ~= nil then
        return true
    elseif listing.ward then
        return false                 -- AI 는 파괴 위험 없는 단계까지만 강화한다
    end
    local item = listing.item
    if not item:is_weapon() then
        return false
    end
    local weakest = require("tools.BalanceGrid").weakest(w, function(other) return other:is_weapon() end)
    local stronger = weakest == nil or item:attack() * item:fire_rate() > weakest:attack() * weakest:fire_rate() * 1.2
    if item:star_level() >= 2 and stronger then
        return true
    end
    return (owned_proto(w, item.proto_id) or item.level >= 4) and listing.price <= budget * MATERIAL_SHARE
end

-- 삽니다 매물에 넘길 내 유물이 작업대 · 거치대에 있는가
local function sellable(w, index)
    local item = w.auction:candidate(index)
    if item == nil then
        return false
    end
    local area = w.inventory:locate(item)
    return area == "bench" or area == "storage"
end

function BalanceAuction.play(w, record, due, after_buy)
    local auction = w.auction
    if auction:block() ~= nil or spare(w, due) < 0 then
        return
    end
    auction:start()
    while auction.active do
        auction:update(STEP)
        for i = #auction.listings, 1, -1 do
            local listing = auction.listings[i]
            if listing.kind == "sell" and listing.price <= spare(w, due) and wanted(w, listing, spare(w, due)) then
                local item = listing.item
                if auction:buy(i) then
                    record.auction_bought = (record.auction_bought or 0) + 1
                    if item ~= nil then
                        after_buy(item)
                    end
                end
            elseif listing.kind == "buy" and sellable(w, i) and auction:sell(i) then
                record.auction_sold = (record.auction_sold or 0) + 1
            end
        end
    end
end

return BalanceAuction

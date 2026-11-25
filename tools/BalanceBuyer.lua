-- tools/BalanceBuyer.lua
-- 밸런스 시뮬 AI: 돌발 용사의 진열장 고가 매입 제안에 답한다 (systems/SpecialBuyer — 기준 가치 × 1.2 ~ 1.6).
--   거절: '스승의 흔적' 봉인 후보 · 봉인 공명 슬롯의 유물 / 진화 2성 이상 무기(키운 무기) / 작동 중인 무기가 그것 하나뿐 /
--         가장 강한 무기인데 둘째 무기 화력이 REPLACE_SHARE 미만(대체할 무기가 없다)
--   수락: 급전 — URGENT_DAYS 안의 결계 유지비가 모자라고 이 값으로 메워진다 (위 거절 조건이 아니면) /
--         대체 무기가 있는 무기 — 작동 중인 무기가 MIN_WEAPONS 이상 / 무기가 아닌 유물(증폭기 등) — 비율 RELIC_RATIO 이상
-- record: buyer_offers · buyer_sold · buyer_gold (tools/BalancePatch 보고 줄)

local BalanceGrid = require("tools.BalanceGrid")
local BalanceTrace = require("tools.BalanceTrace")
local BalanceGuild = require("tools.BalanceGuild")
local MasterTrace = require("systems.MasterTrace")

local BalanceBuyer = {}

local URGENT_DAYS = 3
local REPLACE_SHARE = 0.7
local MIN_WEAPONS = 3
local RELIC_RATIO = 1.45

-- 작동 중인 진열장 무기 { item, power } — 화력 내림차순
local function weapons(w)
    local list = {}
    for index = 1, w.inventory:size("grid") do
        local item = w.inventory:get("grid", index)
        if item ~= nil and item:is_weapon() and BalanceGrid.power(item) > 0 then
            list[#list + 1] = { item = item, power = BalanceGrid.power(item) }
        end
    end
    table.sort(list, function(a, b) return a.power > b.power end)
    return list
end

function BalanceBuyer.decide(w, offer)
    local item = offer.item
    local _, index = w.inventory:locate(item)
    if BalanceTrace.keeps(w, item) or (w.master_trace ~= nil and index ~= nil and MasterTrace.slot_at(index) ~= nil) then
        return false
    end
    local due = BalanceGuild.due_soon(w, URGENT_DAYS)
    local urgent = due > 0 and w.gold < due and w.gold + offer.price >= due
    if not item:is_weapon() then
        return urgent or offer.ratio >= RELIC_RATIO
    end
    if item:star_level() >= 2 then
        return false
    end
    local list = weapons(w)
    if #list <= 1 then
        return false
    end
    if list[1].item == item and list[2].power < list[1].power * REPLACE_SHARE then
        return false
    end
    return urgent or #list >= MIN_WEAPONS
end

function BalanceBuyer.answer(w, record)
    local offer = w.buyer:pending()
    if offer == nil then
        return
    end
    record.buyer_offers = (record.buyer_offers or 0) + 1
    if BalanceBuyer.decide(w, offer) and w.buyer:accept() then
        record.buyer_sold = (record.buyer_sold or 0) + 1
        record.buyer_gold = (record.buyer_gold or 0) + offer.price
    else
        w.buyer:decline()
    end
end

return BalanceBuyer

-- tools/BalanceBuy.lua
-- 밸런스 AI(tools/BalanceAI)의 매입 판단: 손님 유물 한 점의 "값어치"(골드) — 일반 처분가(기준 가치 × 50%)만으로는 거의 언제나 손해라
-- 진열 수익 · 무기 화력 · 흡수 진화 재료 가치도 본다. 드러나지 않은 정보는 모른다(주장 등급 · 드러난 결함만).
--   worth(w, item, resale): max(처분가 × RESALE_MARGIN 몫, 진열 수익 × DISPLAY_DAYS(진열할 자리가 있거나 가장 약한 진열품보다 나을 때),
--                               같은 원형 · 같은 계열 무기의 진화 재료 가치(MATERIAL_DAYS 일 수익 몫))

local BalanceGrid = require("tools.BalanceGrid")
local ITEMS = require("data.items")
local BALANCE = require("data.balance")

local BalanceBuy = {}

local DISPLAY_DAYS = 6          -- 진열하면 이 일수만큼의 수익을 값어치로 본다
local MATERIAL_SAME = 1.6       -- 같은 원형 진열 무기의 재료 = 그 무기 일일 수익 × DISPLAY_DAYS × 이 배율
local MATERIAL_KIN = 0.35       -- 같은 계열 다른 무기 재료
local RESALE_SHARE = 0.85       -- 되팔기는 처분가의 이 몫까지만 값어치로 친다

-- 지금 아는 정보로 본 진열 값어치 (주장 등급 · 드러난 결함 — 원형 가치 기반. 실제 일일 수익은 황금/상인 유물만 내지만
-- AI 는 이 값을 진열 · 재료 가치의 대리값으로 쓴다)
local function income_guess(item)
    local grade = item.revealed.grade and item.grade or item.claimed_grade
    local flaw = item.revealed.flaw and item:flaw_info() or nil
    return item.proto.value * BALANCE.economy.value_scale * ITEMS.grades[grade].mult * (flaw and flaw.value_mult or 1)
        * BALANCE.economy.daily_income_ratio
end

local function display_room(w, item)
    if BalanceGrid.open_empty_cell(w) ~= nil then
        return true
    end
    local weakest = BalanceGrid.weakest(w)
    return weakest ~= nil and BalanceGrid.power(weakest) < BalanceGrid.power(item)
end

-- 같은 원형(1) · 같은 계열(2) 무기가 진열장 · 장비창에 있는가
local function kinship(w, item)
    local best = nil
    for _, area in ipairs({ "grid", "hero" }) do
        for index = 1, w.inventory:size(area) do
            local other = w.inventory:get(area, index)
            if other ~= nil and other:is_weapon() and other ~= item then
                if other.proto_id == item.proto_id then
                    return 1, other
                elseif other.proto.archetype == item.proto.archetype then
                    best = best or other
                end
            end
        end
    end
    return best and 2 or nil, best
end

function BalanceBuy.worth(w, item, resale)
    local worth = resale * RESALE_SHARE
    if item:is_armor() then
        return worth
    end
    local income = income_guess(item)
    if display_room(w, item) then
        worth = math.max(worth, income * DISPLAY_DAYS)
    end
    if item:is_weapon() and not (item.revealed.flaw and item:is_forged()) then
        local kin, other = kinship(w, item)
        if kin ~= nil then
            local base = income_guess(other) * DISPLAY_DAYS
            worth = math.max(worth, base * (kin == 1 and MATERIAL_SAME or MATERIAL_KIN))
        end
    end
    return worth
end

return BalanceBuy

-- entities/ItemPricing.lua
-- Item 믹스인: 손님 제시가 (ItemPricing.install(Item) — entities/Item.lua 300줄 제한 때문에 분리). 수치 data/balance.lua 의 customer.
--   list_price()          : 손님이 처음 부른 값 — 주장 등급 기준
--   is_forgery_revealed() : 스캔으로 드러난 진짜 등급이 주장보다 낮다 (위조 적발)
--   is_defect_revealed()  : UV 로 확인한 저주 · 균열 (밝히고 판 고유 저주는 아니다)
--   asking_price()        : 지금 제시가 — 위조가 드러나면 진짜 등급 + 위조 할인, 저주 · 균열을 확인하면 uv_discount(10 ~ 30%) 할인

local ITEMS = require("data.items")
local BALANCE = require("data.balance")
local EVOLUTION = require("data.weapon_evolution")

local ItemPricing = {}

local METHODS = {}

-- 제시가의 바탕: 원형 가치 × 등급 × 성급 기본가 배율 × 제시 비율 × 흥정 배율
local function ask_basis(item, grade)
    local star = EVOLUTION.value_mult[item:star_level()] or 1
    return item.proto.value * BALANCE.economy.value_scale * ITEMS.grades[grade].mult * star * BALANCE.customer.ask_ratio * item.ask_mult
end

function METHODS:list_price()
    return math.max(1, math.floor(ask_basis(self, self.claimed_grade) + 0.5))
end

function METHODS:is_forgery_revealed()
    return self.revealed.grade and ITEMS.grades[self.grade].rank < ITEMS.grades[self.claimed_grade].rank
end

function METHODS:is_defect_revealed()
    return (self.flaw == "crack" or self.flaw == "curse") and self.revealed.flaw and not self.declared
end

function METHODS:asking_price()
    local basis = self.claimed_grade
    if self.revealed.grade and ITEMS.grades[self.grade].rank < ITEMS.grades[basis].rank then
        basis = self.grade
    end
    local price = ask_basis(self, basis)
    if self:is_forgery_revealed() then
        price = price * BALANCE.customer.forgery_discount
    end
    if self:is_defect_revealed() then
        price = price * (1 - (self.uv_discount or 0))
    end
    return math.max(1, math.floor(price + 0.5))
end

function ItemPricing.install(class)
    for name, fn in pairs(METHODS) do
        class[name] = fn
    end
end

return ItemPricing

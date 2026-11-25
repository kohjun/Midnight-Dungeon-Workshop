-- systems/CustomerHistory.lua
-- 손님(고유 모험가 6인)의 최근 거래 이력과 전과 (workshop.history — 수치 data/customer_history.lua). 그리기 금지.
--   records[모험가] = { { day, proto, verdict }, ... } — 오래된 것부터, 최근 size 개만 (런 시작 때 seed 만큼 전과가 섞인 이전 거래로 채운다)
--   verdict: "clean"(정상) · "crack" · "curse" · "forged"(전과) · "declared"(고유 저주 원형을 밝히고 판 것) · "unknown"(감정 없이 돌려보냄)
--   기록 시점: 매입(그 자리에서 정체가 다 드러난다 — 진짜 판정) · 돌려보냄(그때까지 UV 로 드러난 것만 — 아무것도 모르면 unknown)
--   fraud_chance(id, rules) = 전과 수 → 이번 유물이 결함 · 위조일 확률 (전과 0 = 0 — 언제나 정직한 유물)
-- 저장: records 는 평범한 값 (systems/RunSave 하위 시스템 "history" — 예전 저장에는 없어서 새로 채운다).

local Class = require("lib.classic")
local EventBus = require("core.EventBus")
local RNG = require("core.RNG")
local ItemFactory = require("systems.ItemFactory")
local HISTORY = require("data.customer_history")
local ADVENTURERS = require("data.adventurers")
local BALANCE = require("data.balance")

local CustomerHistory = Class:extend()

local DEFECT_IDS = { "crack", "curse", "forged" }

function CustomerHistory:new(workshop)
    self._workshop = workshop
    self.records = {}
    self:seed(RNG.stream("history"))
    EventBus.subscribe("appraisal:item_bought", function(p)
        self:record(p.item, CustomerHistory.verdict(p.item, true))
    end, { owner = self, priority = -40 })
    EventBus.subscribe("appraisal:customer_left", function(p)
        if p.item ~= nil and not p.item.owned then
            self:record(p.item, CustomerHistory.verdict(p.item, false))
        end
    end, { owner = self, priority = -40 })
end

function CustomerHistory:destroy()
    EventBus.unsubscribe_owner(self)
end

-- 런 시작 전의 거래 size 개 (전과 seed 범위) — 날짜 0 = "이전"
function CustomerHistory:seed(rng)
    local ids = ItemFactory.base_ids()
    for _, id in ipairs(ADVENTURERS.order) do
        local range = HISTORY.seed[id] or { 0, 0 }
        local frauds = rng:int(range[1], range[2])
        local list = {}
        for i = 1, HISTORY.size do
            list[i] = { day = 0, proto = ids[rng:int(1, #ids)], verdict = "clean" }
        end
        local slots = {}
        for i = 1, HISTORY.size do
            slots[i] = i
        end
        rng:shuffle(slots)
        for k = 1, math.min(frauds, HISTORY.size) do
            list[slots[k]].verdict = DEFECT_IDS[rng:int(1, #DEFECT_IDS)]
        end
        self.records[id] = list
    end
end

-- 거래의 판정: bought = 매입(정체가 다 드러났다) / 돌려보냄이면 드러난 것만
function CustomerHistory.verdict(item, bought)
    if item.declared then
        return "declared"
    end
    local known = bought or item.revealed.complete
    if item.flaw ~= nil and (known or item.revealed.flaw or (item.flaw == "forged" and item:is_forgery_revealed())) then
        return item.flaw
    end
    if known or (item.revealed.grade and item.flaw == nil and item.revealed.complete) then
        return "clean"
    end
    return "unknown"
end

function CustomerHistory:record(item, verdict)
    local id = item.adventurer
    if id == nil or item.special_visit then
        return
    end
    local list = self.records[id] or {}
    list[#list + 1] = { day = self._workshop.day, proto = item.proto_id, verdict = verdict }
    while #list > HISTORY.size do
        table.remove(list, 1)
    end
    self.records[id] = list
    EventBus.emit("history:recorded", { adventurer = id, verdict = verdict, fraud = HISTORY.fraud_verdicts[verdict] == true })
end

-- 최근 거래 (오래된 것부터)
function CustomerHistory:list(id)
    return self.records[id] or {}
end

-- 최근 거래 중 전과 수
function CustomerHistory:priors(id)
    local count = 0
    for _, entry in ipairs(self:list(id)) do
        if HISTORY.fraud_verdicts[entry.verdict] then
            count = count + 1
        end
    end
    return count
end

-- 이번 유물이 결함 · 위조일 확률 (rules = Workshop:customer_rules() — 난이도 · 계절 정직도)
function CustomerHistory:fraud_chance(id, rules)
    local priors = self:priors(id)
    if priors <= 0 then
        return 0
    end
    local table_ = HISTORY.fraud_chance
    local base = table_[math.min(priors, #table_)]
    local honest = rules and rules.honest_chance or BALANCE.customer.honest_chance
    local mult = (1 - honest) / (1 - BALANCE.customer.honest_chance)
    mult = math.max(HISTORY.fraud_mult.min, math.min(HISTORY.fraud_mult.max, mult))
    return math.min(HISTORY.max_chance, base * mult)
end

return CustomerHistory

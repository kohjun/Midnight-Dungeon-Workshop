-- systems/Tribute.lua
-- 결계 유지비(상납금): 매달 말일(data/balance.lua 의 tribute.every 일마다 = D-0) 그날 낮 동안 낸다 — D-1 낮 → 밤 → D-0 아침 →
-- 그 낮에 [유지비 납부](pay) 또는 [영업 마감] 때 자동 납부(Workshop:settle_tribute — 받을 의뢰 보상부터 정산). 낸 날은 _paid 에 남고
-- next_due 는 다음 징수일을 가리킨다. 모자란 채 밤을 맞을 수 없다: 화면은 퇴거 경고 창(ui/EvictionModal) → [퇴거 확정] = evict
-- (economy:tribute_missed → DayCycle.evict 가 파산 처리).
-- 금액 = tribute.amounts[달] × 난이도 tribute_mult × 그 날 계절의 tribute_mult(겨울, systems/Calendar) − 할인 + 가산.
-- 할인: 길드 의뢰 보상(discount_ratio_next → discount_next) / 가산: 의뢰 위약금 중 골드로 못 낸 몫(surcharge_next).
-- 심연 무한 모드(workshop.endless)는 계약 뒤에도 같은 곡선을 따르되 난이도 배율 전 기본액이 data/endless.lua 의 tribute.cap 에서 멈춘다.

local Class = require("lib.classic")
local EventBus = require("core.EventBus")
local Calendar = require("systems.Calendar")
local BALANCE = require("data.balance")

local Tribute = Class:extend()

local T = BALANCE.tribute

function Tribute:new(workshop)
    self._workshop = workshop
    self._mult = workshop.rules.tribute_mult or 1
    self._discounts = {}   -- day -> 차감액 (음수면 가산)
    self._paid = {}        -- day -> true (그날 낮에 낸 징수일)
end

-- 예전 저장(버전 12 이하 — 새벽 징수): 징수일 새벽에 낸 뒤의 길드 보급 상점 단계면 그날은 이미 낸 것
function Tribute:after_restore(version)
    self._paid = self._paid or {}
    local workshop = self._workshop
    if (version or 13) < 13 and workshop.phase == "shop" and self:is_due_day(workshop.day) then
        self._paid[workshop.day] = true
    end
end

function Tribute:is_paid(day)
    return self._paid[day] == true
end

-- 그날 낮에 낼 결계 유지비 (징수일이 아니거나 이미 냈으면 nil)
function Tribute:due_today(day)
    if self._paid[day] then
        return nil
    end
    return self:amount_for(day)
end

local function base_amount(index)
    if index <= #T.amounts then
        return T.amounts[index]
    end
    return T.amounts[#T.amounts] + (index - #T.amounts) * T.after_step
end

function Tribute:is_due_day(day)
    return day >= T.every and day % T.every == 0 and day <= self._workshop.max_days
end

-- 계약 기간 안의 징수일 목록 (limit 일차까지 — 생략하면 목표 일수)
function Tribute:schedule(limit)
    local days = {}
    for day = T.every, limit or self._workshop.max_days, T.every do
        days[#days + 1] = day
    end
    return days
end

-- 할인·가산 전 금액 (징수일이 아니면 nil)
function Tribute:base_for(day)
    if not self:is_due_day(day) then
        return nil
    end
    local season = Calendar.modifiers(self._workshop.rules, day).tribute_mult
    local base, endless = base_amount(math.floor(day / T.every)), self._workshop.endless
    if endless ~= nil then
        base = endless:tribute_base(day, base)
    end
    return math.floor(base * self._mult * season + 0.5)
end

-- 그 징수일에 낼 금액 (징수일이 아니거나 목표 일수 밖이면 nil — 이미 냈어도 그날 금액)
function Tribute:amount_for(day)
    local base = self:base_for(day)
    if base == nil then
        return nil
    end
    return math.max(0, base - (self._discounts[day] or 0))
end

-- 오늘 포함 다음 징수일과 금액 (오늘 이미 냈으면 그다음 징수일, 남은 징수가 없으면 nil)
function Tribute:next_due(day)
    local due = math.max(T.every, math.ceil(day / T.every) * T.every)
    if self._paid[due] then
        due = due + T.every
    end
    if due > self._workshop.max_days then
        return nil
    end
    return due, self:amount_for(due)
end

-- 경고 배너 표시 여부: 상납일 D-1 ~ D-Day 낮
function Tribute:warning(day)
    local due, amount = self:next_due(day)
    if due == nil or due - day > T.warn_days_before then
        return nil
    end
    return { due = due, amount = amount, days_left = due - day, shortfall = math.max(0, amount - self._workshop.gold) }
end

-- 다음 상납 목표액 차감 (골드 액수). 차감한 징수일 반환
function Tribute:discount_next(day, amount)
    local due = self:next_due(day)
    if due ~= nil then
        self._discounts[due] = (self._discounts[due] or 0) + amount
    end
    return due
end

-- 다음 상납 목표액을 비율만큼 차감 (길드 의뢰 보상). 징수일과 차감액 반환 (남은 징수가 없으면 nil, 0)
-- cap: 같은 징수에 이 함수로 줄 수 있는 할인 비율의 합 상한 (길드 의뢰 보상 — data/quests.lua 의 discount_cap). 없으면 제한 없음
function Tribute:discount_ratio_next(day, ratio, cap)
    local due = self:next_due(day)
    if due == nil then
        return nil, 0
    end
    if cap ~= nil then
        self._ratio_used = self._ratio_used or {}
        local used = self._ratio_used[due] or 0
        ratio = math.max(0, math.min(ratio, cap - used))
        self._ratio_used[due] = used + ratio
    end
    local amount = math.floor(self:base_for(due) * ratio + 0.5)
    self:discount_next(day, amount)
    return due, amount
end

-- 다음 상납 목표액 가산 (의뢰 위약금 미납분). 징수일 반환 (남은 징수가 없으면 nil — 가산하지 않는다)
function Tribute:surcharge_next(day, amount)
    local due = self:next_due(day)
    if due ~= nil and amount > 0 then
        self._discounts[due] = (self._discounts[due] or 0) - amount
    end
    return due
end

-- 납부. 낼 것이 없으면(징수일이 아니거나 이미 냄) nil, 완납 true, 모자라면 false (골드는 건드리지 않는다)
function Tribute:pay(day)
    local amount = self:due_today(day)
    if amount == nil then
        return nil
    end
    local workshop = self._workshop
    if workshop.gold < amount then
        return false
    end
    workshop:spend_gold(amount, "tribute")
    workshop.stats.tributes_paid = workshop.stats.tributes_paid + 1
    self._paid[day] = true
    EventBus.emit("economy:tribute_paid", { day = day, amount = amount })
    return true
end

-- 미납 확정 (퇴거 경고 창의 [퇴거 확정] · 밸런스 시뮬): economy:tribute_missed — 파산 처리는 DayCycle.evict
function Tribute:evict(day)
    local amount, gold = self:due_today(day) or 0, self._workshop.gold
    EventBus.emit("economy:tribute_missed", { day = day, amount = amount, gold = gold, shortfall = math.max(0, amount - gold) })
end

-- 납부를 한 번에: 징수일이 아니면 nil, 완납 true, 모자라면 퇴거 알림까지 보내고 false (스모크 · 예전 호출 호환)
function Tribute:collect(day)
    local paid = self:pay(day)
    if paid == false then
        self:evict(day)
    end
    return paid
end

return Tribute

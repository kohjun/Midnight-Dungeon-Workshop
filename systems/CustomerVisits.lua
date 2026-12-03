-- systems/CustomerVisits.lua
-- Appraisal 믹스인: 하루 손님 방문 (수치 data/balance.lua 의 workshop.summon). CustomerVisits.install(Appraisal).
--   하루 정규 손님 daily_cap(5) 명 — workshop.summons_today = 오늘 온 정규 손님 수 (아침마다 0)
--   첫 free_visits(1) 명은 무료: 아침에 작업대가 비어 있으면 저절로 찾아온다(morning_visit — 튜토리얼이 손님을 잠근 동안은 오지 않는다),
--   작업대에 내 유물이 있어 못 왔으면 [손님 호출]이 0 G. 그다음은 유료 호출 — n 번째 유료 = paid_costs[n] (목록보다 많으면 마지막 값),
--   할인(영구 스탯 · 개조 흥정) 뒤 min_cost 아래로는 안 내려간다. 상한을 다 쓰면 호출 불가("5/5 마감").
--   돌발 이벤트 손님은 present_special — 상한 · 비용과 무관(item.special_visit, 이력에도 남지 않는다).
--   손님 유물의 숨은 결함 · 위조 확률은 그 모험가의 최근 거래 전과가 정한다 (systems/CustomerHistory.fraud_chance).

local EventBus = require("core.EventBus")
local RNG = require("core.RNG")
local I18n = require("systems.I18n")
local ItemFactory = require("systems.ItemFactory")
local BALANCE = require("data.balance")

local CustomerVisits = {}

local METHODS = {}

local function message(key, vars, kind)
    EventBus.emit("ui:message", { text = I18n.t(key, vars), kind = kind or "warn" })
end

-- 하루 정규 손님 상한 = daily_cap + 공방 개조 '손님 유입' (summon_cap)
function METHODS:daily_cap()
    local upgrades = self._workshop.upgrades
    return BALANCE.workshop.summon.daily_cap + (upgrades ~= nil and upgrades:stat("summon_cap", 0) or 0)
end

-- 오늘 남은 정규 손님 수
function METHODS:visits_left()
    return math.max(0, self:daily_cap() - self._workshop.summons_today)
end

-- [손님 호출] 비용. count = 오늘 이미 온 정규 손님 수 (생략 = 지금). 무료 몫이 남았으면 0
function METHODS:summon_cost(count)
    local settings = BALANCE.workshop.summon
    local workshop = self._workshop
    count = count or workshop.summons_today
    if count < settings.free_visits then
        return 0
    end
    local list = settings.paid_costs
    local base = list[math.min(#list, count - settings.free_visits + 1)]
    local discount = workshop:meta_value("summon_discount") + workshop.upgrades:stat("summon_discount", 0)
    return math.max(settings.min_cost, base - discount)
end

function METHODS:_new_item()
    local workshop = self._workshop
    local rng = RNG.stream("customers")
    local rules = workshop:customer_rules()                                          -- 난이도 + 계절(가을 사기 증가)
    local adventurer = ItemFactory.pick_adventurer(rng, rules)                         -- 고유 모험가 6인 중 한 명
    local fraud = workshop.history and workshop.history:fraud_chance(adventurer, rules) or 0
    return ItemFactory.customer_item(rng, workshop.day, rules, workshop.unlocked_relics, adventurer, fraud,
        workshop.endless ~= nil)
end

function METHODS:summon_customer()
    local workshop = self._workshop
    if self:visits_left() <= 0 then
        message("msg.summon_cap", { cap = self:daily_cap() })
        return false
    end
    local cost = self:summon_cost()
    if workshop.gold < cost then
        message("msg.summon_short", { cost = cost })
        return false
    end
    if not self:_make_room() then
        return false
    end
    if cost > 0 then
        workshop:spend_gold(cost, "summon")
    end
    workshop.summons_today = workshop.summons_today + 1
    EventBus.emit("appraisal:summoned", { cost = cost, count = workshop.summons_today })
    local item = self:_new_item()
    self:present_customer(item)
    if item:is_armor() then                        -- 방어구 손님도 같은 호출 규칙
        message("msg.armor_visit", nil, "info")
    end
    return true
end

-- 아침 무료 손님: 낮 · 빈 작업대 · 무료 몫이 남았을 때만 저절로 (성공 여부). 튜토리얼이 끝나기 전에는 오지 않는다
-- (튜토리얼은 1일차 시작 알림 뒤에 켜지고, 첫 손님을 감정 단계에 직접 보낸다)
function METHODS:morning_visit()
    local workshop = self._workshop
    local tutorial = workshop.tutorial
    if not workshop:is_day() or self:bench_item() ~= nil or not workshop:allows("new_customer")
        or (tutorial ~= nil and not tutorial.finished) then
        return false
    end
    if self:summon_cost() > 0 or self:visits_left() <= 0 then
        return false
    end
    return self:summon_customer()
end

-- 돌발 이벤트 손님: 하루 손님 상한 · 비용과 무관 (작업대를 비울 수 있을 때만)
function METHODS:present_special(item)
    if not self:_make_room() then
        return false
    end
    item.special_visit = true
    self:present_customer(item)
    return true
end

function CustomerVisits.install(class)
    for name, fn in pairs(METHODS) do
        class[name] = fn
    end
end

return CustomerVisits

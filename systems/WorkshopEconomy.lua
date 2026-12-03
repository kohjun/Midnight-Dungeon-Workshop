-- systems/WorkshopEconomy.lua
-- Workshop 믹스인: 골드 · 연마석 · 방벽 내구도 · 판매가 (WorkshopEconomy.install(Workshop) 으로 메서드를 붙인다).
--   add_gold / spend_gold       → "economy:gold_changed"
--   add_stones / spend_stones   → "economy:stones_changed"  (연마석: 용광로 +2 이상 오버클럭 강화 재화)
--   damage_hp / heal / raise_max_hp → "workshop:damaged" / "workshop:healed"
--     밤의 저주 대가(reason "curse")는 한 밤에 BALANCE.curse.night_cap 까지만 (Workshop:start_night 가 curse_paid 를 0 으로)
--   sale_price                  → "economy:sale_price" 구독자(상인의 저울·장물아비 의뢰)가 수정
--   settle_tribute / tribute_shortfall : D-0 낮 결계 유지비 납부 (systems/Tribute — Workshop:start_night 가 밤 전에 부른다)

local EventBus = require("core.EventBus")
local ItemValuation = require("systems.ItemValuation")
local BALANCE = require("data.balance")
local Calendar = require("systems.Calendar")

local WorkshopEconomy = {}

local METHODS = {}

function METHODS:add_gold(amount, reason)
    if amount == 0 then
        return
    end
    self.gold = self.gold + amount
    if amount > 0 then
        self.stats.gold_earned = self.stats.gold_earned + amount
    end
    EventBus.emit("economy:gold_changed", { amount = amount, reason = reason, gold = self.gold })
end

-- 10일(1개월)마다 오르는 골드 수입 배율 (data/balance.lua 의 economy.monthly_gold — 11~20일 x1.2 · 21~30일 x1.4 …)
function METHODS:gold_growth(day)
    return 1 + BALANCE.economy.monthly_gold * (Calendar.month(day or self.day) - 1)
end

function METHODS:spend_gold(amount, reason)
    if self.gold < amount then
        return false
    end
    self.gold = self.gold - amount
    EventBus.emit("economy:gold_changed", { amount = -amount, reason = reason, gold = self.gold })
    return true
end

function METHODS:add_stones(amount, reason)
    if amount <= 0 then
        return
    end
    self.tempering_stones = self.tempering_stones + amount
    EventBus.emit("economy:stones_changed", { amount = amount, reason = reason, stones = self.tempering_stones })
end

function METHODS:spend_stones(amount, reason)
    if self.tempering_stones < amount then
        return false
    end
    self.tempering_stones = self.tempering_stones - amount
    EventBus.emit("economy:stones_changed", { amount = -amount, reason = reason, stones = self.tempering_stones })
    return true
end

-- item: 피해 원인 유물 (저주 등), 없으면 nil. 실제로 깎인 양을 돌려준다 (저주 대가 상한에 막히면 0)
function METHODS:damage_hp(amount, reason, item)
    if self.result ~= nil or amount <= 0 then
        return 0
    end
    local toll = reason == "curse" and self.phase == "night"
    if toll then
        amount = math.min(amount, BALANCE.curse.night_cap - (self.curse_paid or 0))
        if amount <= 0 then
            return 0
        end
        self.curse_paid = (self.curse_paid or 0) + amount
    end
    self.hp = math.max(0, self.hp - amount)
    if self.phase == "night" and not toll then
        self.night_damage = (self.night_damage or 0) + amount      -- 새벽 무피해 보너스 판정 (Workshop:dawn_bonus, 저주 대가 제외)
    end
    EventBus.emit("workshop:damaged", { amount = amount, hp = self.hp, reason = reason, item = item })
    if self.hp <= 0 then
        self.result = "defeat"
    end
    return amount
end

function METHODS:heal(amount, reason)
    local healed = math.min(amount, self.max_hp - self.hp)
    if healed > 0 and self.result == nil then
        self.hp = self.hp + healed
        EventBus.emit("workshop:healed", { amount = healed, hp = self.hp, reason = reason })
    end
    return healed
end

-- 최대 내구도 증가 (늘어난 만큼 즉시 회복)
function METHODS:raise_max_hp(amount)
    self.max_hp = self.max_hp + amount
    self.hp = self.hp + amount
end

-- 실제 판매가: 일반 판매가(기준 가치 × 50% — systems/ItemValuation) × 거래 수완, 이후 "economy:sale_price" 구독자(상인의 저울)가 수정
function METHODS:sale_price(item)
    local price = ItemValuation.sale_value(item) * (1 + self:meta_value("sale_bonus"))
    local payload = EventBus.emit("economy:sale_price", { item = item, price = price, workshop = self })
    return math.max(1, math.floor(payload.price + 0.5))
end

-- 새벽 방벽 무피해 보너스 금액 (그 밤 방벽 피해가 있으면 0)
function METHODS:dawn_bonus()
    if (self.night_damage or 0) > 0 then
        return 0
    end
    return math.floor((BALANCE.dawn.flawless_base + BALANCE.dawn.flawless_per_day * self.day) * self:gold_growth() + 0.5)
end

-- 한 밤에 한 번만 지급 (새벽 정산창 확인 · 화면이 없으면 DayCycle.finish_night). 지급한 금액 반환
function METHODS:claim_dawn_bonus()
    if self._dawn_claimed or self.phase ~= "night" then
        return 0
    end
    self._dawn_claimed = true
    local amount = self:dawn_bonus()
    if amount > 0 then
        self:add_gold(amount, "dawn_bonus")
    end
    return amount
end

-- D-0 낮 결계 유지비 ([유지비 납부] · [영업 마감] 자동 납부): 받을 의뢰 보상부터 정산하고 낸다.
-- 낼 것이 없거나 냈으면 true, 모자라면 false (밤을 시작할 수 없다 — 화면은 퇴거 경고 창 ui/EvictionModal)
function METHODS:settle_tribute()
    if self.tribute:due_today(self.day) == nil then
        return true
    end
    while self.quests:claim() do end
    return self.tribute:pay(self.day) == true
end

-- 오늘 결계 유지비가 밀려 있고 지금 골드(받을 의뢰 보상 제외)로 모자라는 액수 (없으면 0)
function METHODS:tribute_shortfall()
    local due = self.tribute:due_today(self.day)
    return due ~= nil and math.max(0, due - self.gold) or 0
end

-- 어려움 이상 계약(rules.wear_destroys — 베테랑 · 악몽 · 스승의 흔적): 내구도 0% 가 된 유물 · 장비는 부서져 사라진다
-- ("item:shattered" · 잃은 유물 수 +1). 쉬움 · 보통은 마모된 채 남는다 (작동만 멈춘다 — 강화 · 같은 유물 흡수로 되살린다)
function METHODS:break_worn_item(item)
    if not self.rules.wear_destroys or item == nil or item:is_immortal() or item.durability > 0 then
        return
    end
    local area, index = self.inventory:locate(item)
    if area == nil then
        return
    end
    self.inventory:remove(item)
    self.stats.items_lost = self.stats.items_lost + 1
    EventBus.emit("item:shattered", { item = item, area = area, index = index })
end

function WorkshopEconomy.install(class)
    for name, fn in pairs(METHODS) do
        class[name] = fn
    end
end

return WorkshopEconomy

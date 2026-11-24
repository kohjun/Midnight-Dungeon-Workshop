-- systems/Supplies.lua
-- 작업대 소모 자원: UV 배터리("uv")와 정화수("water"), 각 0~100%.
-- 변경 시 "supplies:changed", low_warning(25%) 아래로 떨어지는 순간 "supplies:low", 0%가 되는 순간 "supplies:depleted".
-- 소모량 자체는 Appraisal(렌즈 초당 소모 · 오염 1%p 당 정화수)이 정한다 (data/balance.lua × 난이도 supply_mult).
-- 보충은 [길드] 상점 구매가 기본이고, 아침 보충 · 처치/보스 드랍(systems/Drops)은 공방 개조(보급 창고 · 전리품 수습)로만 열린다.

local Class = require("lib.classic")
local EventBus = require("core.EventBus")
local BALANCE = require("data.balance")

local Supplies = Class:extend()

local KINDS = { uv = true, water = true }

function Supplies:new(workshop)
    self._workshop = workshop
    local settings = BALANCE.supplies
    self.max = settings.max
    self.uv = settings.start
    self.water = settings.start
end

local function check(kind)
    assert(KINDS[kind], "Supplies: unknown kind '" .. tostring(kind) .. "'")
end

function Supplies:get(kind)
    check(kind)
    return self[kind]
end

function Supplies:is_full(kind)
    return self:get(kind) >= self.max
end

-- 보충 (최대치까지). 실제 보충량 반환
function Supplies:add(kind, amount, reason)
    check(kind)
    local before = self[kind]
    self[kind] = math.min(self.max, before + amount)
    local added = self[kind] - before
    if added > 0 then
        EventBus.emit("supplies:changed", { kind = kind, amount = added, value = self[kind], reason = reason })
    end
    return added
end

-- 소모 (있는 만큼만). 실제 소모량 반환
function Supplies:spend(kind, amount)
    check(kind)
    local before = self[kind]
    if before <= 0 or amount <= 0 then
        return 0
    end
    local unlock = self._workshop.unlock          -- 길드 상점이 닫힌 1일차: 하한 아래로는 줄지 않는다 (systems/RunUnlock)
    local floor = math.min(before, unlock ~= nil and unlock:supply_floor() or 0)
    self[kind] = math.max(floor, before - amount)
    if self[kind] >= before then
        return 0
    end
    local low = BALANCE.supplies.low_warning
    if self[kind] <= 0 then
        EventBus.emit("supplies:depleted", { kind = kind })
    elseif before >= low and self[kind] < low then
        EventBus.emit("supplies:low", { kind = kind, value = self[kind] })
    end
    return before - self[kind]
end

-- 아침 보충량 % (기본 0 — 공방 개조 보급 창고)
function Supplies:morning_amount()
    return BALANCE.supplies.morning_refill + self._workshop.upgrades:stat("refill_bonus", 0)
end

function Supplies:morning_refill()
    local amount = self:morning_amount()
    if amount > 0 then
        self:add("uv", amount, "morning")
        self:add("water", amount, "morning")
    end
end

return Supplies

-- systems/Appraisal.lua
-- 좌측 작업대 규칙: 손님 응대(하루 손님 5명 — 아침 무료 1 + 유료 호출, systems/CustomerVisits 믹스인), UV 홀드 스캔(배터리 소모),
-- 세척(정화수 소모), 즉시 감정 주문서, 매입·판매. 감정 없이 산 유물은 매입 순간 정체(정상 · 균열 · 저주 · 위조)가 드러난다
-- ("appraisal:identity_revealed"). 용광로는 systems/Forge.lua. 그리기 금지 — 결과는 이벤트로 발행한다.

local Class = require("lib.classic")
local EventBus = require("core.EventBus")
local I18n = require("systems.I18n")
local Scanner = require("systems.Scanner")
local CustomerVisits = require("systems.CustomerVisits")
local BALANCE = require("data.balance")
local LAYOUT = require("data.layout")

local Appraisal = Class:extend()
CustomerVisits.install(Appraisal)

local function message(key, vars, kind)
    EventBus.emit("ui:message", { text = I18n.t(key, vars), kind = kind or "warn" })
end

-- 작업대 유물의 화면 중심과 그리기 크기
local function bench_geometry()
    local slot = LAYOUT.day.bench_slot
    return slot.x + slot.w / 2, slot.y + slot.h / 2, slot.item_size
end

Appraisal.bench_geometry = bench_geometry       -- 작업대 유물 중심 · 크기 (ui/FlawHint · 밸런스 AI 의 표식 자리 스캔)

local function inside_bench(x, y)
    local slot = LAYOUT.day.bench_slot
    return x >= slot.x and x <= slot.x + slot.w and y >= slot.y and y <= slot.y + slot.h
end

function Appraisal:new(workshop)
    self._workshop = workshop
    self._inventory = workshop.inventory
    self.lens_on = false    -- UV 렌즈가 지금 켜져 있는지 (버튼 홀드 중) — 뷰·오디오가 읽는다
end

function Appraisal:bench_item()
    return self._inventory:get("bench", 1)
end

function Appraisal:has_customer()
    local item = self:bench_item()
    return item ~= nil and not item.owned
end

function Appraisal:scan_coverage(item)
    return Scanner.coverage(item)
end

-- 손님 유물을 작업대에 올린다 (호출 · 튜토리얼 첫 손님)
function Appraisal:present_customer(item)
    local workshop = self._workshop
    self._inventory:place(item, "bench", 1)
    EventBus.emit("appraisal:customer_arrived", { item = item })
    -- UV 렌즈 3단계 개량: 결함 1개 자동 탐지
    if item.flaw ~= nil and workshop.upgrades:stat("auto_flaw", false) then
        local cx, cy, size = bench_geometry()
        Scanner.reveal_flaw(item, cx, cy, size)
    end
end

-- 작업대를 비울 수 있으면 true (매입 안 한 손님은 돌려보낸다)
function Appraisal:_make_room()
    local workshop = self._workshop
    if not workshop:allows("new_customer") then
        message("msg.finish_customer_first")
        return false
    end
    local current = self:bench_item()
    if current ~= nil and current.owned then
        message("msg.clear_bench_first")
        return false
    end
    if current ~= nil then
        self._inventory:remove(current)
        EventBus.emit("appraisal:customer_left", { item = current })
    end
    return true
end

-- 매입하지 않은 손님을 돌려보낸다
function Appraisal:dismiss()
    local item = self:bench_item()
    if item == nil or item.owned then
        return false
    end
    if not self._workshop:allows("new_customer") then
        message("msg.finish_customer_first")
        return false
    end
    self._inventory:remove(item)
    EventBus.emit("appraisal:customer_left", { item = item, dismissed = true })
    return true
end

function Appraisal:lens_radius()           -- 공방 개조: 판별 강화 반경 + 감정 가속 배율
    local up = self._workshop.upgrades
    return (BALANCE.appraisal.scan_radius + up:stat("radius_bonus", 0)) * up:stat("scan_mult", 1)
end

function Appraisal:lens_drain_per_second()
    local workshop = self._workshop
    local mult = workshop.upgrades:stat("drain_mult", 1) * (1 - workshop:meta_value("uv_saving")) * workshop:supply_mult()
    return BALANCE.supplies.uv_drain_per_second * math.max(0, mult)
end

-- 오염도 1%p 제거당 정화수 소모(%) — 난이도 소모 배율 · 고압 브러시 개조 반영
function Appraisal:water_per_point()
    local workshop = self._workshop
    return BALANCE.supplies.water_per_contamination * workshop.upgrades:stat("water_mult", 1) * workshop:supply_mult()
end

-- UV 모드에서 매 프레임 호출. held = 왼쪽 버튼을 누르고 있는지 (움직이기만 하면 렌즈는 꺼져 있다).
-- 버튼을 누른 채 작업대 유물 영역 위에 있는 동안에만 렌즈가 켜지고(self.lens_on) 배터리를 소모한다.
-- 반환: "ok"(렌즈 켜짐) | "empty"(누르고 있지만 배터리 방전) | "idle"(렌즈 꺼짐)
function Appraisal:scan(x, y, dt, held)
    self.lens_on = false
    local item = self:bench_item()
    if not held or item == nil or not inside_bench(x, y) then
        return "idle"
    end
    local supplies = self._workshop.supplies
    if supplies.uv <= 0 then
        return "empty"
    end
    self.lens_on = true
    local cx, cy, size = bench_geometry()
    Scanner.scan(item, x, y, cx, cy, size, self:lens_radius())
    supplies:spend("uv", self:lens_drain_per_second() * dt)
    return "ok"
end

-- 즉시 감정 주문서: 배터리 없이 작업대 유물을 완전 감정
function Appraisal:use_scroll()
    local workshop = self._workshop
    local item = self:bench_item()
    if workshop.scrolls <= 0 then
        message("msg.no_scrolls")
        return false
    end
    if item == nil or item.revealed.complete then
        message("msg.nothing_to_appraise")
        return false
    end
    workshop.scrolls = workshop.scrolls - 1
    local cx, cy, size = bench_geometry()
    Scanner.reveal_all(item, cx, cy, size)
    EventBus.emit("appraisal:scroll_used", { item = item, x = cx, y = cy })
    return true
end

function Appraisal:clean_mult()
    return self._workshop.upgrades:stat("clean_mult", BALANCE.appraisal.clean_mult)
end

-- 세척: 문지른 거리만큼 오염도 감소, 제거량에 비례해 정화수 소모.
-- 반환: "ok" | "no_item" | "not_owned" | "clean" | "no_water"
function Appraisal:scrub(x, y, distance)
    local item = self:bench_item()
    if item == nil or not inside_bench(x, y) then
        return "no_item"
    end
    if not item.owned then
        return "not_owned"
    end
    if item.cleaned then
        return "clean"
    end
    local supplies = self._workshop.supplies
    local cost_per_point = self:water_per_point()
    if supplies.water <= 0 then
        return "no_water"
    end
    local speed = self._workshop.upgrades:stat("scrub_mult", 1)          -- 공방 개조: 감정 가속 (세척 속도)
    local removed = math.min(item.contamination, distance * BALANCE.appraisal.scrub_per_pixel * speed)
    if cost_per_point > 0 then
        removed = math.min(removed, supplies.water / cost_per_point)
    end
    supplies:spend("water", removed * cost_per_point)
    item.contamination = math.max(0, item.contamination - removed)
    EventBus.emit("appraisal:scrubbed", { item = item, x = x, y = y, distance = distance })
    if item.contamination <= 0.0001 then
        item.contamination = 0
        item.cleaned = true
        item.clean_mult = self:clean_mult()
        local cx, cy = bench_geometry()
        EventBus.emit("appraisal:cleaned", { item = item, x = cx, y = cy })
    end
    return "ok"
end

function Appraisal:buy()
    local item = self:bench_item()
    if item == nil or item.owned then
        message("msg.nothing_to_buy")
        return false
    end
    -- 산 유물은 작업대에 그대로 남는다 (세척 · 강화한 뒤 [자동 배치] · 끌기 · 우클릭으로 진열장 · 주인공 · 거치대로)
    local workshop = self._workshop
    local price = item:asking_price()
    if not workshop:spend_gold(price, "purchase") then
        message("msg.not_enough_gold", { price = price })
        return false
    end
    local blind = not item.revealed.complete          -- [바로 매입]: 감정을 끝내지 않고 샀다
    item.owned = true
    local cx, cy = bench_geometry()
    EventBus.emit("appraisal:item_bought", {
        item = item, price = price, discounted = item:asking_price() < item:list_price(), x = cx, y = cy, blind = blind,
    })
    if blind then
        self:_reveal_identity(item, cx, cy)
    end
    return true
end

-- 감정 없이 산 유물: 정체를 모두 드러낸다 (적발 이벤트 · 의뢰 적발 수는 세지 않는다 — UV 로 찾은 것만 적발)
-- defects = 숨은 문제 수: 드러나지 않은 결함(균열 · 저주 · 위조 표식) 1 + 드러나지 않은 등급 부풀림(진짜 등급 < 주장 등급) 1
--   (위조품 = 가짜 인장 + 한 단계 낮은 진짜 등급 = 2 — 둘 이상이면 무거운 다중 결함음, data/audio.lua 의 blind_reveal)
function Appraisal:_reveal_identity(item, cx, cy)
    local flaw_hidden = item.flaw ~= nil and not item.revealed.flaw and not item.declared
    local grade_hidden = not item.revealed.grade and item:grade_info().rank < item:claimed_grade_info().rank
    local defects = (flaw_hidden and 1 or 0) + (grade_hidden and 1 or 0)
    local hidden = flaw_hidden or (item:is_forged() and not item:is_forgery_revealed())
    item.revealed.grade, item.revealed.flaw, item.revealed.complete = true, true, true
    for i = 1, 16 do
        item.scan_points[i] = true
    end
    EventBus.emit("appraisal:identity_revealed", {
        item = item, verdict = item.flaw or "clean", hidden = hidden, defects = defects, x = cx, y = cy,
    })
end

-- 지정한 칸(bench · storage 등)의 내 유물을 즉시 판매한다 (x, y 생략 시 작업대 중심)
function Appraisal:sell_slot(area, index, x, y)
    local item = self._inventory:get(area, index)
    if item == nil or not item.owned then
        message("msg.nothing_to_sell")
        return false
    end
    if not self._workshop:is_day() then
        message("msg.no_move_at_night")
        return false
    end
    if self._workshop.forge:is_locked(item) then
        message("msg.furnace_busy")
        return false
    end
    if not self._workshop:allows("sell") then
        message("msg.tutorial_clean_first")
        return false
    end
    local value = self._workshop:sale_price(item)
    self._inventory:remove(item)
    self._workshop:add_gold(value, "sale")
    local cx, cy = x, y
    if cx == nil or cy == nil then
        cx, cy = bench_geometry()
    end
    EventBus.emit("appraisal:item_sold", { item = item, value = value, x = cx, y = cy })
    return true
end

function Appraisal:sell()
    return self:sell_slot("bench", 1)
end

return Appraisal

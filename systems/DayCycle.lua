-- systems/DayCycle.lua
-- 낮/밤/상점 전환 흐름: 밤 종료 → 일일 수익(진열장의 황금/상인 유물 + 공방 개조 '보관함 수익'이면 전용 보관함 — 수익이 큰 몇 점까지 전액, 나머지는 일부) → 길드 의뢰 판정(보상 정산 · 기한 초과 위약금) →
-- (그날 낮에 결계 유지비를 낸 밤이면) 길드 보급 상점 → 다음 날 아침(호출비 · 상점 하루 수량 초기화, 자원 보충,
-- 결계 유지비는 새벽이 아니라 징수일(D-0) 낮에 낸다 — Workshop:settle_tribute · 모자라면 evict(퇴거 확정) = 파산.
-- 길드 의뢰 갱신(2 · 5 · 8 …일) · 사계절 계약이면 새 계절 알림 calendar:season_changed,
-- '스승의 흔적' 캠페인이면 새 달 아침에 포탈 간섭 단계 상승 알림 calendar:interference_rose).

local EventBus = require("core.EventBus")
local Calendar = require("systems.Calendar")
local ECONOMY = require("data.balance").economy

local DayCycle = {}

-- 전용 보관함 유물 하나의 일일 수익: 공방 개조 '보관함 수익'(storage_income 몫)이 있을 때만, 시너지 배율 없이
function DayCycle.storage_income(workshop, item)
    local share = workshop.upgrades:stat("storage_income", 0)
    if share <= 0 or item == nil or not item.owned then
        return 0
    end
    return math.floor(item:base_income() * share + 0.5)
end

-- 일일 수익: 진열장(시너지 배율 포함)의 황금/상인 유물 + (공방 개조 '보관함 수익'이 있으면) 전용 보관함의 몫 — 수익이 큰
-- income_full 점까지 전액, 나머지는 income_tail_share 만 (같은 수익이면 진열장 → 보관함 순서)
local function collect_income(workshop)
    local grid_stats = workshop:grid_stats()
    local total, entries = 0, {}
    for index, item in ipairs(grid_stats.order) do
        entries[#entries + 1] = { item = item, amount = grid_stats.stats[item].income, order = index }
    end
    local inventory = workshop.inventory
    for index = 1, inventory:size("storage") do
        local item = inventory:get("storage", index)
        local amount = DayCycle.storage_income(workshop, item)
        if amount > 0 then
            entries[#entries + 1] = { item = item, amount = amount, order = #grid_stats.order + index }
        end
    end
    table.sort(entries, function(a, b)
        if a.amount ~= b.amount then return a.amount > b.amount end
        return a.order < b.order
    end)
    for rank, entry in ipairs(entries) do
        if rank > ECONOMY.income_full then
            entry.amount = math.floor(entry.amount * ECONOMY.income_tail_share + 0.5)
        end
        total = total + entry.amount
    end
    local payout = EventBus.emit("economy:daily_income", { total = total, entries = entries })
    local income = math.floor(payout.total * workshop.upgrades:stat("income_mult", 1) * workshop:gold_growth() + 0.5)  -- 진열 조명 · 10일마다
    if income > 0 then
        workshop:add_gold(income, "income")
    end
    return income
end

-- 1일차 아침 (의뢰는 2일차부터 — morning 이 갱신일만 게시한다) + 아침 무료 손님
function DayCycle.announce_first_day(workshop)
    workshop.quests:morning(workshop.day)
    EventBus.emit("phase:day_started", { day = workshop.day, income = 0 })
    workshop.appraisal:morning_visit()
end

function DayCycle.finish_night(workshop)
    workshop:claim_dawn_bonus()                -- 새벽 정산창에서 이미 받았으면 그대로
    workshop.combat:end_night()
    workshop.stats.days_survived = workshop.stats.days_survived + 1
    EventBus.emit("phase:night_ended", { day = workshop.day, workshop = workshop })
    workshop._pending_income = collect_income(workshop)
    workshop.quests:settle_night()
    if workshop.result ~= nil then
        return
    end
    if workshop.day >= workshop.max_days then
        workshop.result = "victory"
        return
    end
    if workshop.tribute:is_paid(workshop.day) then          -- 그날 낮에 결계 유지비를 낸 밤: 길드 보급 상점 → 다음 날
        workshop.phase = "shop"
        workshop.shop:open(workshop.day)
        EventBus.emit("phase:shop_opened", { day = workshop.day })
        return
    end
    DayCycle.start_next_day(workshop)
end

-- 결계 유지비 미납 확정 (퇴거 경고 창 [퇴거 확정] · 밸런스 시뮬): economy:tribute_missed → 즉시 퇴거(파산)
function DayCycle.evict(workshop)
    if workshop.result ~= nil or workshop.tribute:due_today(workshop.day) == nil then
        return false
    end
    workshop.tribute:evict(workshop.day)
    workshop.result = "bankrupt"
    return true
end

function DayCycle.start_next_day(workshop)
    workshop.day = workshop.day + 1
    workshop.phase = "day"
    workshop.summons_today = 0                 -- 하루 손님 5명 · 호출 비용은 아침마다 처음부터
    workshop.supplies:morning_refill()
    workshop.shop:new_day()
    workshop.auction:new_day()
    workshop.quests:morning(workshop.day)      -- 3일 주기 갱신일이면 새 후보 (끝난 의뢰 정리는 매일)
    local income = workshop._pending_income or 0
    workshop._pending_income = nil
    EventBus.emit("phase:day_started", { day = workshop.day, income = income })
    local season = Calendar.season_started(workshop.rules, workshop.day)
    if season ~= nil then
        EventBus.emit("calendar:season_changed", { season = season, day = workshop.day, workshop = workshop })
    end
    local level = Calendar.interference_started(workshop.rules, workshop.day)
    if level ~= nil then
        EventBus.emit("calendar:interference_rose", { level = level, day = workshop.day, workshop = workshop })
    end
    workshop.appraisal:morning_visit()         -- 아침 무료 손님 (작업대가 비어 있으면)
end

return DayCycle

-- systems/QuestRules.lua
-- 길드 의뢰 규칙 (data/quests.lua) — systems/GuildQuests 가 쓰는 순수 함수: 의뢰 만들기(목표·기한·보상·위약금),
-- 게시 가능 여부(보스 토벌은 가까운 보스 밤이 있을 때만), 납품 조건 판정·납품할 유물 고르기. 상태 없음, 그리기 금지.

local Calendar = require("systems.Calendar")
local WaveSpawner = require("systems.WaveSpawner")
local QUESTS = require("data.quests")
local ITEMS = require("data.items")

local QuestRules = {}

local DELIVERY_AREAS = { "storage", "bench" }      -- 납품은 보관함·작업대에서만 (진열장 무기를 실수로 넘기지 않게)

local function tier_value(list, tier)
    return list[math.max(1, math.min(#list, tier))]
end

function QuestRules.is_delivery(quest)
    return quest ~= nil and (quest.kind == "deliver_forged" or quest.kind == "deliver_clean")
end

-- 정화 납품 속성 판정: 아키타입 · 피해 속성 · 원형 id 중 하나라도 맞으면 그 속성
function QuestRules.element_matches(element, item)
    local spec = QUESTS.elements[element]
    if spec == nil then
        return false
    end
    local proto = item.proto
    if (spec.archetype ~= nil and proto.archetype == spec.archetype) or (spec.damage_type ~= nil and proto.damage_type == spec.damage_type) then
        return true
    end
    for _, id in ipairs(spec.ids or {}) do
        if item.proto_id == id then
            return true
        end
    end
    return false
end

function QuestRules.matches(quest, item)
    if item == nil or not item.owned then
        return false
    end
    if quest.kind == "deliver_forged" then
        return item.level >= quest.level and ITEMS.grades[item.grade].rank >= ITEMS.grades[quest.grade].rank
    elseif quest.kind == "deliver_clean" then
        return item.cleaned == true and QuestRules.element_matches(quest.element, item)
    end
    return false
end

-- 납품할 수 있는 유물 목록: 임시 거치대 · 작업대의 조건에 맞는 보유 유물 (판매가 낮은 순 — [납품] 때 플레이어가 고른다)
function QuestRules.candidates(workshop, quest)
    local list = {}
    for _, area in ipairs(DELIVERY_AREAS) do
        for index = 1, workshop.inventory:size(area) do
            local item = workshop.inventory:get(area, index)
            if QuestRules.matches(quest, item) and not workshop.forge:is_locked(item) then
                list[#list + 1] = { item = item, price = workshop:sale_price(item) }
            end
        end
    end
    table.sort(list, function(a, b) return a.price < b.price or (a.price == b.price and a.item.uid < b.item.uid) end)
    return list
end

-- 넘길 유물: item 이 후보 목록에 있으면 그 유물, item 을 생략하면 가장 싼 후보 (아니면 nil)
function QuestRules.pick_delivery(workshop, quest, item)
    for _, entry in ipairs(QuestRules.candidates(workshop, quest)) do
        if item == nil or entry.item == item then
            return entry.item
        end
    end
    return nil
end

-- 가장 싼 후보 (없으면 nil)
function QuestRules.candidate(workshop, quest)
    local first = QuestRules.candidates(workshop, quest)[1]
    return first and first.item
end

-- 기한 초과 위약금 = max(지금 보유 골드 × penalty_share, 그 의뢰 보상 골드 × penalty_reward_share) — 실패하는 순간에 정한다.
-- 보상이 결계 유지비에 비례해 커지므로 위약금도 함께 커진다 (quest 를 생략하면 골드 몫만)
function QuestRules.penalty_for(workshop, quest)
    local by_gold = math.max(0, workshop.gold) * QUESTS.penalty_share
    local by_reward = quest ~= nil and quest.reward ~= nil and (quest.reward.gold or 0) * QUESTS.penalty_reward_share or 0
    return math.floor(math.max(by_gold, by_reward) + 0.5)
end

-- 보상 골드: max(기본 골드 × 달별 증가, 다음 결계 유지비(할인 전) × reward.share) × 길드 장부 — 유지비가 오를수록 보상도 오른다
function QuestRules.reward_gold(spec, workshop, day)
    local growth = 1 + QUESTS.reward_growth * (Calendar.month(day) - 1)
    local due = workshop.tribute ~= nil and workshop.tribute:next_due(day) or nil
    local upkeep = due ~= nil and workshop.tribute:base_for(due) or 0
    local ledger = workshop.upgrades ~= nil and workshop.upgrades:stat("quest_reward_mult", 1) or 1     -- 공방 개조: 길드 장부
    return math.floor(math.max((spec.reward.gold or 0) * growth, upkeep * (spec.reward.share or 0)) * ledger + 0.5)
end

-- 기한 초과 위약금: 즉시 낼 수 있는 만큼 내고 모자란 몫은 다음 결계 유지비에 가산 (남은 징수가 없으면 가산하지 않는다).
-- 오늘 낮이나 다음 날 낮(새벽에 정산하므로)에 낼 결계 유지비는 남겨 둔다 (위약금 때문에 퇴거되지 않게). 반환 paid, surcharge
function QuestRules.charge_penalty(workshop, quest)
    local fine = QuestRules.penalty_for(workshop, quest)
    quest.penalty = fine
    local tribute = workshop.tribute
    local reserve = tribute:due_today(workshop.day) or tribute:due_today(workshop.day + 1) or 0
    local paid = math.max(0, math.min(workshop.gold - reserve, fine))
    if paid > 0 then
        workshop:spend_gold(paid, "quest_penalty")
    end
    local rest = fine - paid
    if rest > 0 and workshop.tribute:surcharge_next(workshop.day + 1, rest) == nil then
        rest = 0
    end
    return paid, rest
end

-- day 부터 within 일 안의 보스 밤 (월 중순 중간 보스 · 월말 대보스, 계약 기간 안 — '스승의 흔적' 포탈 원정 밤은 레인 보스가
-- 없으므로 뺀다). 없으면 nil
function QuestRules.boss_day(workshop, day, within)
    for d = day, math.min(workshop.max_days, day + within) do
        if WaveSpawner.headliner(d) ~= nil and require("systems.PortalExpedition").for_day(workshop, d) == nil then
            return d
        end
    end
    return nil
end

function QuestRules.can_post(id, workshop, day)
    local spec = QUESTS.quests[id]
    if spec.kind == "boss" then
        return QuestRules.boss_day(workshop, day, spec.within) ~= nil
    end
    return day <= workshop.max_days
end

local function pick_element(spec, rng)
    local entries = {}
    for i, element in ipairs(spec.elements) do
        entries[i] = { id = element, weight = spec.element_weights[i] or 1 }
    end
    return rng:weighted_pick(entries).id
end

-- [납품]을 누를 수 없는 사유 (로케일 키) — 누를 수 있으면 nil
function QuestRules.delivery_block(workshop, quest)
    if quest == nil or quest.state ~= "accepted" or not QuestRules.is_delivery(quest) then
        return "quest_ui.deliver_none"
    elseif not workshop:is_day() then
        return "quest_ui.day_only"
    elseif QuestRules.candidate(workshop, quest) == nil then
        return "quest_ui.deliver_missing"
    end
    return nil
end

-- 예전 저장(systems/GuildQuests 의 after_restore): 버전 5 이하(게시판 하나에 대기 · 진행 · 완료) = 진행 중인 의뢰만 ·
-- 버전 7 이하 = 주기를 다시 센다(갱신일 2 · 5 · 8 …), 실패한 의뢰는 내리고 위약금이 없던 의뢰엔 채운다 ·
-- 버전 8 = 갱신일 2 · 4 · 7 …일의 주기 번호로 (이번 주기에 이미 골랐으면 그대로 골라 둔 상태)
function QuestRules.migrate(quests, version, today)
    quests.offers = quests.offers or {}
    local kept = {}
    for _, quest in ipairs(quests.board or {}) do
        if quest.state == "accepted" or (version >= 6 and quest.state == "done") then
            kept[#kept + 1] = quest
        end
    end
    quests.board = kept
    if version < 6 then
        quests.offers = {}
    end
    if version < 8 then          -- 갱신일이 2 · 5 · 8 …일로 바뀌었다 (8): 고른 주기는 다시 센다 (위약금은 실패하는 순간 보유 골드로 정한다)
        quests.picked_cycle, quests.picked_day = nil, nil
        quests.posted_day = quests.posted_day or (#quests.offers > 0 and today or nil)
    end
    if version < 9 and quests.picked_cycle ~= nil then      -- 갱신일이 2 · 4 · 7 …일로 바뀌었다 (9): 이번 주기에 고른 기록만 새 번호로
        local old = math.floor((today - QUESTS.first_day) / QUESTS.refresh_every)
        quests.picked_cycle = quests.picked_cycle == old and QuestRules.cycle(today) or nil
    end
end

-- 주기: 첫 의뢰는 first_day(2일차) 아침 — 그 주기는 cycle_start(4일차) 전날까지, 그 뒤로는 cycle_start 부터 refresh_every 일마다
-- (2 · 4 · 7 · 10 · 13 …일). 주기 번호 (1일차 -1 · 2~3일차 0 · 4~6일차 1 …) · 갱신일인가 · 다음 갱신일 · 이번 주기가 시작된 날
function QuestRules.cycle(day)
    if day < QUESTS.cycle_start then
        return day >= QUESTS.first_day and 0 or -1
    end
    return 1 + math.floor((day - QUESTS.cycle_start) / QUESTS.refresh_every)
end

function QuestRules.is_refresh_day(day)
    return day == QUESTS.first_day or (day >= QUESTS.cycle_start and (day - QUESTS.cycle_start) % QUESTS.refresh_every == 0)
end

function QuestRules.next_refresh(day)
    if day < QUESTS.first_day then          -- 1일차: 첫 의뢰는 first_day 아침
        return QUESTS.first_day
    elseif day < QUESTS.cycle_start then    -- 첫 주기(2 · 3일차) 다음은 cycle_start 아침
        return QUESTS.cycle_start
    end
    return QUESTS.cycle_start + QuestRules.cycle(day) * QUESTS.refresh_every
end

function QuestRules.last_refresh(day)
    if day < QUESTS.first_day then
        return nil
    elseif day < QUESTS.cycle_start then
        return QUESTS.first_day
    end
    return QUESTS.cycle_start + (QuestRules.cycle(day) - 1) * QUESTS.refresh_every
end

-- 후보를 day 에 수락하면 생기는 기한 (보스 토벌은 게시 때 정한 보스 밤 — 이미 지났으면 nil = 더는 받을 수 없다)
function QuestRules.accept_deadline(quest, workshop, day)
    if quest.kind == "boss" then
        return quest.deadline ~= nil and quest.deadline >= day and quest.deadline or nil
    end
    return math.min(workshop.max_days, day + (quest.days or 1) - 1)
end

-- 새 의뢰 후보 (게시일 day, 상태 offer). options.element 로 정화 납품 속성을 정할 수 있다 (스모크 테스트)
function QuestRules.build(id, workshop, day, rng, options)
    local spec = QUESTS.quests[id]
    local tier = workshop.rules.quest_tier or 1
    local gold = QuestRules.reward_gold(spec, workshop, day)
    local quest = {
        id = id, kind = spec.kind, category = spec.category, risk = spec.risk, state = "offer", progress = 0, target = 1,
        posted = day, deadline = math.min(workshop.max_days, day + (spec.days or 1) - 1), days = spec.days,
        reward = { gold = gold, stones = spec.reward.stones or 0, discount = spec.reward.discount or 0, repair = spec.reward.repair or 0,
            catalyst = spec.reward.catalyst ~= nil and tier >= spec.reward.catalyst.from_tier and spec.reward.catalyst.kind or nil },
    }
    if spec.targets ~= nil then
        quest.target = tier_value(spec.targets, tier)
    end
    if spec.kind == "deliver_forged" then
        quest.level, quest.grade = tier_value(spec.levels, tier), tier_value(spec.grades, tier)
    elseif spec.kind == "deliver_clean" then
        quest.element = (options and options.element) or pick_element(spec, rng)
    elseif spec.kind == "boss" then
        quest.deadline = QuestRules.boss_day(workshop, day, spec.within)
        quest.boss, quest.boss_kind = WaveSpawner.headliner(quest.deadline)
    end
    return quest
end

return QuestRules

-- systems/GuildQuests.lua
-- 던전 관리 길드 의뢰 — 3일 주기 3택1 (data/quests.lua · 규칙 systems/QuestRules · 화면 ui/GuildQuestTab · ui/AcceptedQuestBoardView).
--   offers : first_day(2일차) 아침, 그 뒤 cycle_start(4일차)부터 refresh_every 일마다(2 · 4 · 7 · 10 …일) 아침에 서로 다른 후보 offer_count 개("quests" 난수, 진행 중인 id
--            제외 · 보스 토벌은 가까운 보스 밤이 있을 때만) → "quest:offers_posted". 그 주기 안에 하나만 수락 — 나머지는 그 주기
--            마감("closed"). 후보는 다음 갱신까지 남는다 (보스 토벌 후보는 그 보스 밤이 지나면 내려간다).
--            맡은 의뢰(accepted · done)가 max_active 개면 더 고를 수 없다 (한 주기에 하나씩이라 보통 막히지 않는다).
--   board  : accepted → 달성 done("quest:ready") → [보상 수령] claim("quest:completed" — 골드 · 연마석 · 유지비 할인 · 수리) → claimed.
--            기한(수락한 날 + days − 1, 보스 토벌은 그 보스 밤 — 그 일차의 밤이 끝나는 새벽)을 넘기면 failed — 위약금 즉시,
--            모자란 몫은 다음 결계 유지비에 가산("quest:failed"). 끝난 의뢰(claimed · failed)는 칸에서 바로 빠지고 다음 아침 정리된다.
--            납품은 deliver(임시 거치대 · 작업대의 맞는 유물), 적발 · 보스는 이벤트 구독(생성자 한 번), 과부하 시험은 새벽 판정.

local Class = require("lib.classic")
local EventBus = require("core.EventBus")
local RNG = require("core.RNG")
local QuestRules = require("systems.QuestRules")
local QUESTS = require("data.quests")

local GuildQuests = Class:extend()

local HELD = { accepted = true, done = true }        -- 맡은 의뢰 칸을 차지하는 상태

function GuildQuests:new(workshop)
    self._workshop = workshop
    self.board = {}     -- { id, kind, category, risk, state, progress, target, posted, deadline, days, reward [, level, grade, element] }
    self.offers = {}    -- 이번 주기의 후보 (state "offer" | "taken" | "closed")
    self.picked_cycle, self.posted_day = nil, nil
    local options = { owner = self, priority = -60 }
    EventBus.subscribe("appraisal:forgery_revealed", function(p)
        if p.item ~= nil and not p.item.owned then
            self:_advance("expose")
        end
    end, options)
    EventBus.subscribe("appraisal:flaw_revealed", function(p)
        if p.item ~= nil and not p.item.owned and p.item.flaw == "curse" then
            self:_advance("expose")
        end
    end, options)
    EventBus.subscribe("combat:monster_killed", function(p)
        if p.monster:is_boss() or p.monster:is_midboss() then       -- 대보스 · 중간 보스
            self:_advance("boss")
        end
    end, options)
end

function GuildQuests:destroy()
    EventBus.unsubscribe_owner(self)
end

-- 예전 저장 고치기 (systems/QuestRules.migrate)
function GuildQuests:after_restore(version)
    QuestRules.migrate(self, version or 0, self._workshop.day)
end

function GuildQuests:_advance(kind)
    for _, quest in ipairs(self.board) do
        if quest.state == "accepted" and quest.kind == kind then
            quest.progress = quest.progress + 1
            if quest.progress >= quest.target then
                self:_complete(quest)
            end
        end
    end
end

-- 주기 번호 · 갱신일인가 · 다음 갱신일 (systems/QuestRules)
function GuildQuests.cycle(_, day) return QuestRules.cycle(day) end
function GuildQuests.is_refresh_day(_, day) return QuestRules.is_refresh_day(day) end
function GuildQuests.next_refresh(_, day) return QuestRules.next_refresh(day) end
function GuildQuests.last_refresh(_, day) return QuestRules.last_refresh(day) end

function GuildQuests:has(id)
    for _, quest in ipairs(self.board) do
        if quest.id == id and HELD[quest.state] then
            return true
        end
    end
    return false
end

local function count(list, test)
    local n = 0
    for _, quest in ipairs(list) do
        n = n + (test(quest) and 1 or 0)
    end
    return n
end

function GuildQuests:active_count()
    return count(self.board, function(quest) return HELD[quest.state] end)
end

function GuildQuests:claimable_count()
    return count(self.board, function(quest) return quest.state == "done" end)
end

-- 지금 후보를 고를 수 없는 사유 (로케일 키 quest_ui.*) — 고를 수 있으면 nil
function GuildQuests:pick_block()
    local workshop = self._workshop
    if not workshop:is_day() then
        return "night"
    elseif self.picked_cycle ~= nil and self.picked_cycle == self:cycle(workshop.day) then
        return "closed"
    elseif self:active_count() >= QUESTS.max_active then
        return "full"
    end
    return nil
end

-- 지금 고를 수 있는 후보 수
function GuildQuests:selectable_count()
    if self:pick_block() ~= nil then
        return 0
    end
    return count(self.offers, function(offer) return offer.state == "offer" end)
end

function GuildQuests:wants_attention()
    return self:selectable_count() > 0 or self:claimable_count() > 0
end

-- 밤이 끝난 아침에 길드 창이 스스로 열릴 만한가: 새 후보가 갱신된 날(고를 수 있을 때) 또는 받을 보상이 있을 때
function GuildQuests:morning_attention(day)
    return (self:is_refresh_day(day) and self:selectable_count() > 0) or self:claimable_count() > 0
end

-- [의뢰] 배지: 고를 후보가 있으면 1 + 받을 보상 수
function GuildQuests:pending_total()
    return (self:selectable_count() > 0 and 1 or 0) + self:claimable_count()
end

-- 끝난 의뢰(보상 수령 · 만료)를 내리고, 기한이 지난 보스 토벌 후보를 내린다
function GuildQuests:_prune(day)
    local kept = {}
    for _, quest in ipairs(self.board) do
        if HELD[quest.state] then
            kept[#kept + 1] = quest
        end
    end
    self.board = kept
    for _, offer in ipairs(self.offers) do
        if offer.state == "offer" and QuestRules.accept_deadline(offer, self._workshop, day) == nil then
            offer.state = "closed"
        end
    end
end

-- 아침 (DayCycle): 정리 → 갱신일이면 새 후보 offer_count 개. 반환 = 새로 올라온 후보 수
function GuildQuests:morning(day)
    self:_prune(day)
    if not self:is_refresh_day(day) then
        return 0
    end
    return self:roll(day)
end

-- 새 후보 묶음을 올린다 (지난 주기의 후보는 내려간다)
function GuildQuests:roll(day)
    self:_prune(day)
    self.offers = {}
    if day < QUESTS.first_day or day > self._workshop.max_days then
        return 0
    end
    local rng = RNG.stream("quests")
    local entries = {}
    for _, id in ipairs(QUESTS.order) do
        if not self:has(id) and QuestRules.can_post(id, self._workshop, day) then
            entries[#entries + 1] = { id = id, weight = QUESTS.quests[id].weight }
        end
    end
    while #self.offers < QUESTS.offer_count and #entries > 0 do
        local pick = rng:weighted_pick(entries)
        for i, entry in ipairs(entries) do
            if entry == pick then
                table.remove(entries, i)
                break
            end
        end
        self:post(pick.id, day)
    end
    self.posted_day = day
    EventBus.emit("quest:offers_posted", { day = day, count = #self.offers })
    return #self.offers
end

-- 후보 하나 추가 (options.element: 정화 납품 속성). 기한을 잡을 수 없으면(보스 밤 없음) nil
function GuildQuests:post(id, day, options)
    assert(QUESTS.quests[id] ~= nil, "GuildQuests: unknown quest '" .. tostring(id) .. "'")
    local quest = QuestRules.build(id, self._workshop, day or self._workshop.day, RNG.stream("quests"), options)
    if quest.deadline == nil then
        return nil
    end
    self.offers[#self.offers + 1] = quest
    return quest
end

function GuildQuests:first(state)          -- 그 상태의 첫 의뢰와 번호 (board)
    for index, quest in ipairs(self.board) do
        if quest.state == state then
            return quest, index
        end
    end
    return nil
end

-- 후보 index 를 수락 (낮 · 이 주기 처음 · 맡은 의뢰 max_active 개 미만). 기한은 수락한 날부터. 나머지 후보는 이 주기 마감
function GuildQuests:accept(index)
    local quest, day = self.offers[index or 1], self._workshop.day
    if quest == nil or quest.state ~= "offer" or self:pick_block() ~= nil then
        return false
    end
    local deadline = QuestRules.accept_deadline(quest, self._workshop, day)
    if deadline == nil then
        return false
    end
    for _, offer in ipairs(self.offers) do
        offer.state = offer == quest and "taken" or "closed"
    end
    quest.deadline = deadline                    -- 맡은 카드도 실제 기한을 보여 준다
    local held = {}
    for key, value in pairs(quest) do
        held[key] = value
    end
    held.state, held.posted, held.deadline = "accepted", day, deadline
    self.board[#self.board + 1] = held
    self.picked_cycle = self:cycle(day)
    EventBus.emit("quest:accepted", { id = held.id, source = "guild", quest = held })
    return true
end

-- [납품]을 누를 수 없는 사유 (로케일 키) — 누를 수 있으면 nil
function GuildQuests:delivery_block(quest)
    return QuestRules.delivery_block(self._workshop, quest)
end

-- 납품: 조건에 맞는 유물(임시 거치대 · 작업대 — item 을 주면 그 유물, 생략하면 가장 싼 것)을 넘기면 달성 (보상은 [보상 수령])
function GuildQuests:deliver(index, item)
    local quest = self.board[index]
    item = self:delivery_block(quest) == nil and QuestRules.pick_delivery(self._workshop, quest, item) or nil
    if item == nil then
        return false
    end
    self._workshop.inventory:remove(item)
    quest.progress = quest.target
    EventBus.emit("quest:delivered", { id = quest.id, item = item, quest = quest })
    self:_complete(quest)
    return true
end

function GuildQuests:_complete(quest)
    if quest.state == "accepted" then
        quest.state = "done"
        EventBus.emit("quest:ready", { id = quest.id, source = "guild", quest = quest })
    end
end

-- [보상 수령]: 달성한 의뢰(board index, 생략 = 첫 보상 대기)의 보상 지급
function GuildQuests:claim(index)
    local quest = index == nil and self:first("done") or self.board[index]     -- 잘못된 index 는 다른 의뢰로 넘어가지 않는다
    if quest == nil or quest.state ~= "done" then
        return false
    end
    quest.state = "claimed"
    local workshop, reward = self._workshop, quest.reward
    workshop:add_gold(reward.gold, "quest")
    workshop:add_stones(reward.stones, "quest")
    local discount = 0
    if reward.discount > 0 then
        discount = select(2, workshop.tribute:discount_ratio_next(workshop.day, reward.discount, QUESTS.discount_cap))
    end
    local repaired = reward.repair > 0 and workshop:heal(reward.repair, "quest") or 0
    EventBus.emit("quest:completed", {
        id = quest.id, source = "guild", gold = reward.gold, stones = reward.stones, discount = discount, repair = repaired, quest = quest,
    })
    return true
end

-- 밤 시작: 이번 주기의 후보는 다음 갱신까지 그대로 남는다 (아무것도 내리지 않는다)
function GuildQuests.night_started() end

-- 밤이 끝난 직후 (상납 징수 전): 과부하 시험 판정 → 기한이 오늘까지인 미완료 의뢰는 실패 (위약금)
function GuildQuests:settle_night()
    local workshop = self._workshop
    local held = workshop.combat.overclock_time or 0
    for _, quest in ipairs(self.board) do
        if quest.state == "accepted" and quest.kind == "overclock" then
            quest.progress = math.max(quest.progress, math.floor(held))
            if held >= quest.target and workshop.result == nil then
                self:_complete(quest)
            end
        end
        if quest.state == "accepted" and workshop.day >= quest.deadline then
            quest.state = "failed"
            quest.paid, quest.surcharge = QuestRules.charge_penalty(workshop, quest)
            EventBus.emit("quest:failed", { id = quest.id, source = "guild", fine = quest.penalty, paid = quest.paid,
                surcharge = quest.surcharge, quest = quest })
        end
    end
end

return GuildQuests

-- systems/GuildQuests.lua
-- 던전 관리 길드 의뢰 — 매일 3택1 (data/quests.lua · 규칙 systems/QuestRules · 화면 ui/GuildQuestTab). 그리기 금지.
--   offers : first_day 부터 매일 아침 서로 다른 후보 daily_offers 개("quests" 난수, 진행 중인 id 제외 · 보스 토벌은 가까운 보스 밤이
--            있을 때만) → "quest:offers_posted". 낮에 하나만 수락 — 나머지는 그날 마감("closed"), 밤이 오면 조용히 내려간다.
--            맡은 의뢰(accepted · done)가 max_active 개면 더 고를 수 없다.
--   board  : accepted → 달성 done("quest:ready") → [보상 수령] claim("quest:completed" — 골드 · 연마석 · 유지비 할인 · 수리) → claimed.
--            기한(deadline 일차 밤이 끝나는 새벽)을 넘기면 failed — 위약금 즉시, 모자란 몫은 다음 결계 유지비에 가산("quest:failed").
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
    self.board = {}     -- { id, kind, category, risk, state, progress, target, posted, deadline, reward, penalty [, level, grade, element] }
    self.offers = {}    -- 오늘의 후보 (state "offer" | "closed")
    self.picked_day = nil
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

-- 예전 저장(버전 5 이하 — 게시판 하나에 대기 · 진행 · 완료가 섞여 있었다): 진행 중인 의뢰만 이어 간다 (예전 완료는 이미 보상을 받았다)
function GuildQuests:after_restore(version)
    self.offers = self.offers or {}
    if (version or 0) >= 6 then
        return
    end
    local kept = {}
    for _, quest in ipairs(self.board or {}) do
        if quest.state == "accepted" then
            kept[#kept + 1] = quest
        end
    end
    self.board, self.offers = kept, {}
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

function GuildQuests:has(id)
    for _, quest in ipairs(self.board) do
        if quest.id == id and HELD[quest.state] then
            return true
        end
    end
    return false
end

function GuildQuests:active_count()
    local count = 0
    for _, quest in ipairs(self.board) do
        count = count + (HELD[quest.state] and 1 or 0)
    end
    return count
end

function GuildQuests:claimable_count()
    local count = 0
    for _, quest in ipairs(self.board) do
        count = count + (quest.state == "done" and 1 or 0)
    end
    return count
end

-- 오늘 후보를 고를 수 없는 사유 (로케일 키 quest_ui.*) — 고를 수 있으면 nil
function GuildQuests:pick_block()
    if not self._workshop:is_day() then
        return "night"
    elseif self.picked_day == self._workshop.day then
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
    local count = 0
    for _, offer in ipairs(self.offers) do
        count = count + (offer.state == "offer" and 1 or 0)
    end
    return count
end

-- 길드 창이 아침에 스스로 열릴 만한가 (고를 후보 · 받을 보상)
function GuildQuests:wants_attention()
    return self:selectable_count() > 0 or self:claimable_count() > 0
end

-- [의뢰] 배지: 고를 후보가 있으면 1 + 받을 보상 수 + 암시장 제안
function GuildQuests:pending_total()
    return (self:selectable_count() > 0 and 1 or 0) + self:claimable_count() + (self._workshop.black_market:is_pending() and 1 or 0)
end

-- 아침 (DayCycle): 끝난 의뢰를 내리고 오늘의 후보 daily_offers 개를 뽑는다
function GuildQuests:roll(day)
    local kept = {}
    for _, quest in ipairs(self.board) do
        if HELD[quest.state] then
            kept[#kept + 1] = quest
        end
    end
    self.board, self.offers = kept, {}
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
    while #self.offers < QUESTS.daily_offers and #entries > 0 do
        local pick = rng:weighted_pick(entries)
        for i, entry in ipairs(entries) do
            if entry == pick then
                table.remove(entries, i)
                break
            end
        end
        self:post(pick.id, day)
    end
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

-- 그 상태의 첫 의뢰와 번호 (board)
function GuildQuests:first(state)
    for index, quest in ipairs(self.board) do
        if quest.state == state then
            return quest, index
        end
    end
    return nil
end

-- 후보 index 를 수락 (낮에 하루 하나 · 맡은 의뢰 max_active 개 미만). 나머지 후보는 마감
function GuildQuests:accept(index)
    local quest = self.offers[index or 1]
    if quest == nil or quest.state ~= "offer" or self:pick_block() ~= nil then
        return false
    end
    for _, offer in ipairs(self.offers) do
        offer.state = offer == quest and "taken" or "closed"
    end
    local held = {}
    for key, value in pairs(quest) do
        held[key] = value
    end
    held.state = "accepted"
    self.board[#self.board + 1] = held
    self.picked_day = self._workshop.day
    EventBus.emit("quest:accepted", { id = held.id, source = "guild", quest = held })
    return true
end

-- [납품]을 누를 수 없는 사유 (로케일 키) — 누를 수 있으면 nil
function GuildQuests:delivery_block(quest)
    if quest == nil or quest.state ~= "accepted" or not QuestRules.is_delivery(quest) then
        return "quest_ui.deliver_none"
    elseif not self._workshop:is_day() then
        return "quest_ui.day_only"
    elseif QuestRules.candidate(self._workshop, quest) == nil then
        return "quest_ui.deliver_missing"
    end
    return nil
end

-- 납품: 조건에 맞는 유물(임시 거치대 · 작업대, 가장 싼 것)을 넘기면 달성 (보상은 [보상 수령])
function GuildQuests:deliver(index)
    local quest = self.board[index]
    if self:delivery_block(quest) ~= nil then
        return false
    end
    local item = QuestRules.candidate(self._workshop, quest)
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

-- 기한 초과: 위약금 즉시 차감, 모자란 몫은 다음 결계 유지비에 가산 (오늘 새벽 징수가 아니라 그다음 징수)
function GuildQuests:_fail(quest)
    quest.state = "failed"
    local workshop = self._workshop
    local paid = math.min(workshop.gold, quest.penalty)
    if paid > 0 then
        workshop:spend_gold(paid, "quest_penalty")
    end
    local rest = quest.penalty - paid
    if rest > 0 and workshop.tribute:surcharge_next(workshop.day + 1, rest) == nil then
        rest = 0
    end
    quest.paid, quest.surcharge = paid, rest
    EventBus.emit("quest:failed", { id = quest.id, source = "guild", fine = quest.penalty, paid = paid, surcharge = rest, quest = quest })
end

-- 밤 시작: 고르지 않은 오늘의 후보는 조용히 내려간다
function GuildQuests:night_started()
    self.offers = {}
end

-- 밤이 끝난 직후 (상납 징수 전): 과부하 시험 판정 → 기한이 오늘까지인 미완료 의뢰는 실패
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
            self:_fail(quest)
        end
    end
end

return GuildQuests

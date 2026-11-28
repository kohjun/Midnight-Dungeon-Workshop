-- systems/CombatMeter.lua
-- 밤 전투 딜미터 (workshop.meter — 화면 ui/DamageMeterView). 그리기 금지.
--   밤 레인 전투가 시작될 때(phase:night_started · 포탈 원정 밤 phase:portal_started) 비우고, Combat:damage_monster 가 피해를 줄
--   때마다 add(출처, 실제 피해, 처치) 를 부른다 — 출처 = 진열장 · 장착 유물(아이템 객체, 성급 · 강화는 그 유물이 들고 있다) ·
--   "hero"(주인공의 근접 타격 · 반격) · nil(출처 없는 피해 — 합계에만). 화상은 그 화상을 건 유물(Monster.burn_source).
--   피해는 남은 체력까지만 센다(넘친 몫 제외). rows() = 피해 내림차순 (같으면 먼저 기록된 순).

local Class = require("lib.classic")
local EventBus = require("core.EventBus")

local CombatMeter = Class:extend()

function CombatMeter:new(workshop)
    self._workshop = workshop
    self:reset()
    for _, event in ipairs({ "phase:night_started", "phase:portal_started" }) do
        EventBus.subscribe(event, function() self:reset() end, { owner = self, priority = 100 })
    end
end

function CombatMeter:destroy()
    EventBus.unsubscribe_owner(self)
end

function CombatMeter:reset()
    self.entries, self.total, self.kills, self._order = {}, 0, 0, 0
    self.day = self._workshop.day
end

-- source: 유물 | "hero" | nil, amount: 실제로 깎은 체력, killed: 이 피해로 쓰러졌는지
function CombatMeter:add(source, amount, killed)
    if amount <= 0 and not killed then
        return
    end
    self.total = self.total + math.max(0, amount)
    self.kills = self.kills + (killed and 1 or 0)
    if source == nil then
        return
    end
    local entry = self.entries[source]
    if entry == nil then
        self._order = self._order + 1
        entry = { source = source, hero = source == "hero", item = source ~= "hero" and source or nil, damage = 0, kills = 0,
            order = self._order }
        self.entries[source] = entry
    end
    entry.damage = entry.damage + math.max(0, amount)
    entry.kills = entry.kills + (killed and 1 or 0)
end

-- 피해 내림차순 줄 목록 (limit 개까지) · 가장 큰 피해
function CombatMeter:rows(limit)
    local list = {}
    for _, entry in pairs(self.entries) do
        list[#list + 1] = entry
    end
    table.sort(list, function(a, b)
        if a.damage ~= b.damage then
            return a.damage > b.damage
        end
        return a.order < b.order
    end)
    while limit ~= nil and #list > limit do
        table.remove(list)
    end
    return list, list[1] and list[1].damage or 0
end

-- 정산 분석판(ui/NightSummaryView)용: 보이는 줄이 limit 줄까지일 때 — 넘치면 위 limit - 1 줄 + 나머지 합산
-- 반환: 줄 목록, 가장 큰 피해, 합산 { count, damage, kills } | nil
function CombatMeter:split(limit)
    local list, max = self:rows()
    if limit == nil or #list <= limit then
        return list, max, nil
    end
    local others = { count = 0, damage = 0, kills = 0 }
    while #list > limit - 1 do
        local entry = table.remove(list)
        others.count, others.damage, others.kills = others.count + 1, others.damage + entry.damage, others.kills + entry.kills
    end
    return list, max, others
end

-- 전체 피해에서 이 피해가 차지하는 몫 (0 ~ 100, 반올림)
function CombatMeter:share(damage)
    return self.total > 0 and math.floor(damage / self.total * 100 + 0.5) or 0
end

-- 그 밤 피해를 가장 많이 준 유물 (주인공 제외)과 피해량 (없으면 nil)
function CombatMeter:best_item()
    for _, entry in ipairs((self:rows())) do
        if entry.item ~= nil then
            return entry.item, entry.damage
        end
    end
    return nil, 0
end

-- 주인공 몫 (피해 · 처치)
function CombatMeter:hero()
    local entry = self.entries.hero
    return entry and entry.damage or 0, entry and entry.kills or 0
end

return CombatMeter

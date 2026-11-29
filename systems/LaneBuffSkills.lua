-- systems/LaneBuffSkills.lua
-- 밤 레인 마물의 버프 스킬 (Combat 이 소유 — combat.buffs, 규칙 systems/MonsterBuffs, 배정 data/monster_buffs.lua 의 lane). 그리기 없음.
--   spawned(monster) : 우두머리(중간 보스 · 월말 대보스)는 해금 일차부터 언제나, 일반 마물은 종류별 스킬을 그날의 비중 확률로 지니고 나온다
--                      (해금 일차 from → full_day 에 to — 1~7일 잡몹은 스킬이 없다) · "buffs" 난수 (다른 난수 순서를 바꾸지 않는다)
--   hexes            : 등급 있는 마물의 진열장 저주 투척 (systems/GridHexes — 끈끈이 연사 · 저주 낙인 공격, Combat 이 칸 배율로 읽는다)
--   update(dt)       : 버프 시간 · 스킬 상태 머신 — 포탈에서 나오자마자 첫 시전, 그 뒤 쿨타임마다 · 아군 = 반경 안의 다른 살아 있는
--                      마물 · 주인공 근접 타격의 경직이 예고를 끊는다

local Class = require("lib.classic")
local RNG = require("core.RNG")
local MonsterBuffs = require("systems.MonsterBuffs")
local GridHexes = require("systems.GridHexes")
local BUFFS = require("data.monster_buffs")

local LaneBuffSkills = Class:extend()

function LaneBuffSkills:new(workshop, combat)
    self._workshop, self._combat = workshop, combat
    self:reset()
end

function LaneBuffSkills:reset()
    self._rng = RNG.stream("buffs")
    self._ctx = { rng = self._rng, allies = function(entity, radius) return self:allies(entity, radius) end }
    if self.hexes == nil then                                -- 등급 있는 마물의 진열장 저주 투척 (systems/GridHexes)
        self.hexes = GridHexes(self._workshop, self._combat, self._rng)
    end
    self.hexes:reset(self._rng)
end

-- 그 일차에 해금된 스킬을 일반 마물이 지니고 나올 확률
function LaneBuffSkills.share(day, unlock)
    local S = BUFFS.lane.share
    if day < unlock then
        return 0
    end
    local p = S.full_day > unlock and math.min(1, (day - unlock) / (S.full_day - unlock)) or 1
    return S.from + (S.to - S.from) * p
end

-- 이 종류가 그날 지닐 수 있는 스킬 목록 (해금된 것만, data 순서) · 지니고 나올 확률 (가장 먼저 해금된 스킬 기준)
function LaneBuffSkills.options(type_id, day)
    local list, first = {}, nil
    for _, id in ipairs(BUFFS.lane.carriers[type_id] or {}) do
        local unlock = BUFFS.skills[id].unlock
        if day >= unlock then
            list[#list + 1] = id
            first = math.min(first or unlock, unlock)
        end
    end
    return list, first and LaneBuffSkills.share(day, first) or 0
end

-- 이 마물이 그날 지닐 스킬 id (없으면 nil) — 확률 판정 · 고르기는 "buffs" 난수
function LaneBuffSkills:roll(monster, day)
    local lane = BUFFS.lane
    if monster:is_boss() or monster:is_midboss() then
        local id = lane.headliners[monster.type_id]
        return id ~= nil and day >= BUFFS.skills[id].unlock and id or nil
    end
    local options, share = LaneBuffSkills.options(monster.type_id, day)
    if #options == 0 or not self._rng:chance(share) then
        return nil
    end
    return #options == 1 and options[1] or self._rng:pick(options)
end

-- 낮 웨이브 제보: 그 밤 예상 구성(counts — WaveSpawner:plan)에서 스킬을 지니고 나올 마물 수 { { skill, count } } (많은 순)
function LaneBuffSkills.expected(counts, day, headliner)
    local by_skill, list = {}, {}
    if not BUFFS.enabled then
        return list
    end
    local types = {}
    for type_id in pairs(BUFFS.lane.carriers) do
        types[#types + 1] = type_id
    end
    table.sort(types)                                        -- 같은 스킬을 여러 종류가 지니면 더하는 순서를 고정
    for _, type_id in ipairs(types) do
        local options, share = LaneBuffSkills.options(type_id, day)
        for _, skill in ipairs(options) do
            by_skill[skill] = (by_skill[skill] or 0) + (counts[type_id] or 0) * share / #options
        end
    end
    local head = headliner and BUFFS.lane.headliners[headliner]
    if head ~= nil and day >= BUFFS.skills[head].unlock then
        by_skill[head] = (by_skill[head] or 0) + 1
    end
    for skill, count in pairs(by_skill) do
        if count >= 0.5 then
            list[#list + 1] = { skill = skill, count = count }
        end
    end
    table.sort(list, function(a, b) return a.count > b.count or (a.count == b.count and a.skill < b.skill) end)
    return list
end

function LaneBuffSkills:spawned(monster)
    if not BUFFS.enabled then
        return
    end
    local id = self:roll(monster, self._workshop.day)
    if id ~= nil then
        MonsterBuffs.give_skill(monster, id, self._rng)
    end
    self.hexes:spawned(monster, self._workshop.day)
end

-- 반경 안의 다른 살아 있는 마물 (레인 몬스터 목록 순서 — 난수로 섞는 것은 MonsterBuffs.targets)
function LaneBuffSkills:allies(entity, radius)
    local list = {}
    for _, other in ipairs(self._combat.monsters) do
        if other ~= entity and not other.dead then
            local dx, dy = other.x - entity.x, other.y - entity.y
            if dx * dx + dy * dy <= radius * radius then
                list[#list + 1] = other
            end
        end
    end
    return list
end

function LaneBuffSkills:update(dt)
    local ctx, combat = self._ctx, self._combat
    for _, monster in ipairs(combat.monsters) do
        if not monster.dead then
            MonsterBuffs.update(monster, dt)
            if monster.skill ~= nil then
                ctx.interrupted = monster.stagger_time > 0
                MonsterBuffs.tick_skill(monster, dt, ctx)
            end
            self.hexes:tick(monster, dt)
        end
    end
    self.hexes:update(dt)
end

return LaneBuffSkills

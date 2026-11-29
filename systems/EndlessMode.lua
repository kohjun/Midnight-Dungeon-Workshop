-- systems/EndlessMode.lua
-- 심연 무한 모드 (수치 data/endless.lua — workshop.endless, 무한 모드 런에만 생긴다). 그리기 금지.
--   begin(workshop)        : 승리한 공방(결과 화면이 넘긴 RunSave 스냅숏을 되살린 것)을 무한 모드로 — 계약 마지막 날 다음 날 아침.
--                            진열장 · 장비 · 각성 · 개조 · 골드 · 보급 · 의뢰는 스냅숏 그대로다. → "endless:started" { day, contract_days }
--   new(workshop)          : 하위 시스템 생성 — workshop.max_days = day_cap (계약 끝의 승리 판정 · 결계 유지비 · 의뢰 기한이 그대로 이어진다)
--   index(day)             : 무한 모드에 들어와 지난 일수 n (계약 마지막 날 = 0)
--   night_scaling(day)     : 그 밤의 무한 강화 { hp, damage, mid_mix } (WorkshopCalendar.night_modifiers → WaveSpawner)
--   tribute_base(day, base): 계약 밖 결계 유지비 기본액 상한 (systems/Tribute)
--   elite_offer(day)       : 그날이 포탈 정예 결전 날이면 원정 표 { day, boss, kind = "elite", elite, hp_mult, damage_mult, reward, title_key }
--   expedition_for(day)    : 도전을 고른 날만 그 원정 (systems/PortalExpedition.for_day) · toggle_elite(day): 낮에 도전 / 취소
--   result(workshop)       : 정산 화면 · 최고 기록용 요약 { day, start_day, days, kills, gold_earned, tributes, elites_won, best }
--   finish(workshop, result): 런이 끝날 때(방벽 붕괴 · 퇴거 · 포탈 패배 · 중단) 결과 표에 무한 모드 요약(result.endless — previous ·
--                            record = 최고 기록 갱신)을 붙이고, 장인 명성은 무한 모드 몫(일수 · 유지비 · 처치)만 세도록 통계를 바꾼다.
--                            최고 도달 일수는 progress.txt (systems/Progress.record_endless) → "endless:ended" { day, record }
-- 저장: 평범한 값(contract_days · start_day · base · accepted · elites)이라 RunSave 하위 시스템 "endless" 로 그대로 이어진다.

local Class = require("lib.classic")
local EventBus = require("core.EventBus")
local I18n = require("systems.I18n")
local DayCycle = require("systems.DayCycle")
local Progress = require("systems.Progress")
local ENDLESS = require("data.endless")

local EndlessMode = Class:extend()

local OWNED_AREAS = { "hero", "grid", "storage", "bench", "furnace" }
local GRADE_ORDER = {}                                     -- 등급 순위 (data/items.lua 의 rank — 일반 · 희귀 · 유니크 · 전설)
for id, grade in pairs(require("data.items").grades) do
    GRADE_ORDER[id] = grade.rank
end

function EndlessMode:new(workshop)
    self._workshop = workshop
    self.contract_days = workshop.rules.days
    self.start_day = workshop.rules.days + 1
    self.base = {}                  -- 들어오던 순간의 통계 (무한 모드 몫만 따로 센다)
    self.accepted = {}              -- [일차] = true : 그날 밤 포탈 정예 결전에 도전
    self.elites = { fought = 0, won = 0 }
    workshop.max_days = ENDLESS.day_cap
    EventBus.subscribe("phase:portal_ended", function(p)
        if p.elite then
            self.elites.fought = self.elites.fought + 1
            self.elites.won = self.elites.won + (p.outcome == "won" and 1 or 0)
            self.portal_lost = p.outcome ~= "won" or nil       -- 정산 화면의 끝난 사유 (포탈 패배)
        end
    end, { owner = self })
end

function EndlessMode:destroy()
    EventBus.unsubscribe_owner(self)
end

-- 승리한 공방을 무한 모드로 (다음 날 아침)
function EndlessMode.begin(workshop)
    if workshop.endless == nil then
        workshop.endless = EndlessMode(workshop)
    end
    local mode, stats = workshop.endless, workshop.stats
    workshop.result = nil
    mode.start_day = workshop.day + 1
    mode.base = { kills = stats.kills, gold_earned = stats.gold_earned, days_survived = stats.days_survived,
        tributes_paid = stats.tributes_paid }
    DayCycle.start_next_day(workshop)
    EventBus.emit("endless:started", { day = workshop.day, contract_days = mode.contract_days })
end

function EndlessMode:index(day)
    return math.max(0, (day or self._workshop.day) - self.contract_days)
end

function EndlessMode:night_scaling(day)
    local n, T = self:index(day), ENDLESS.threat
    return {
        hp = math.min(T.hp_cap, (1 + T.hp_growth) ^ n),
        damage = math.min(T.damage_cap, 1 + T.damage_growth * n),
        mid_mix = math.min(T.mid_cap, 1 + T.mid_growth * n),
    }
end

function EndlessMode:tribute_base(day, base)
    if day <= self.contract_days then
        return base
    end
    return math.min(ENDLESS.tribute.cap, base)
end

-- k번째 정예 결전 (계약 뒤 첫 every 배수 일차가 1번째) — 그날이 아니면 nil
function EndlessMode:elite_index(day)
    local every = ENDLESS.portal.every
    if day <= self.contract_days or day % every ~= 0 then
        return nil
    end
    local first = (math.floor(self.contract_days / every) + 1) * every
    return math.floor((day - first) / every) + 1
end

function EndlessMode:elite_offer(day)
    local k = self:elite_index(day or self._workshop.day)
    if k == nil then
        return nil
    end
    local P = ENDLESS.portal
    return {
        day = day or self._workshop.day, boss = P.bosses[(k - 1) % #P.bosses + 1], kind = "elite", elite = k,
        title_key = "endless.portal.title",
        hp_mult = math.min(P.hp_cap, P.hp_base + P.hp_per * (k - 1)),
        damage_mult = math.min(P.damage_cap, P.damage_base + P.damage_per * (k - 1)),
        reward = { stones = P.stones, gold = P.gold + P.gold_per * (k - 1) },
    }
end

function EndlessMode:is_accepted(day)
    return self.accepted[day or self._workshop.day] == true
end

function EndlessMode:expedition_for(day)
    return self:is_accepted(day) and self:elite_offer(day) or nil
end

-- 낮에 정예 결전 도전 / 취소 (정예 결전 날 낮이 아니면 false)
function EndlessMode:toggle_elite(day)
    local workshop = self._workshop
    day = day or workshop.day
    if workshop.phase ~= "day" or workshop.result ~= nil or self:elite_index(day) == nil then
        return false
    end
    self.accepted[day] = (not self:is_accepted(day)) or nil
    EventBus.emit("endless:elite_toggled", { day = day, accepted = self:is_accepted(day) })
    return true
end

-- 보유 장비 중 가장 높이 강화된 것 (같으면 등급 → 공격력) — 정산 화면 요약
function EndlessMode.best_item(workshop)
    local best = nil
    for _, area in ipairs(OWNED_AREAS) do
        for index = 1, workshop.inventory:size(area) do
            local item = workshop.inventory:get(area, index)
            if item ~= nil and item.owned and (best == nil or (item.level or 0) > (best.level or 0)
                or ((item.level or 0) == (best.level or 0) and (GRADE_ORDER[item.grade] or 0) > (GRADE_ORDER[best.grade] or 0))) then
                best = item
            end
        end
    end
    if best == nil then
        return nil
    end
    return { name = I18n.item_name(best), grade = best.grade, level = best.level or 0, awakenings = #(best.awakenings or {}),
        proto_id = best.proto_id }
end

function EndlessMode:result(workshop)
    local stats, base = workshop.stats, self.base
    return {
        day = workshop.day, start_day = self.start_day, contract_days = self.contract_days,
        days = math.max(0, stats.days_survived - (base.days_survived or stats.days_survived)),
        kills = math.max(0, stats.kills - (base.kills or stats.kills)),
        gold_earned = math.max(0, stats.gold_earned - (base.gold_earned or stats.gold_earned)),
        tributes = math.max(0, stats.tributes_paid - (base.tributes_paid or stats.tributes_paid)),
        elites_won = self.elites.won, best = EndlessMode.best_item(workshop), cause = self.portal_lost and "portal" or nil,
    }
end

function EndlessMode.finish(workshop, result)
    local summary = workshop.endless:result(workshop)
    summary.previous = (Progress.best_endless_day())
    summary.record = Progress.record_endless(workshop.day, workshop.difficulty_id)
    result.endless = summary
    result.days_survived, result.tributes_paid, result.kills = summary.days, summary.tributes, summary.kills     -- 장인 명성: 무한 몫만
    result.gold_earned = summary.gold_earned
    EventBus.emit("endless:ended", { day = workshop.day, record = summary.record, reason = result.reason })
    return summary
end

return EndlessMode

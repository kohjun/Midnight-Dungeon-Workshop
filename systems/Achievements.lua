-- systems/Achievements.lua
-- 도전과제 판정 (data/achievements.lua — 24종, 스팀 도전과제와 1:1): 게임 이벤트를 구독해 조건을 만족하면 MetaProgression 에
-- 영구 기록하고("meta:achievement_unlocked" → ui/FeedbackEconomy 리본 알림 · systems/SteamBridge 가 스팀에 전달), 특수 유물이
-- 걸린 업적이면 지금 런의 해금 목록(workshop.unlocked_relics)에도 바로 더한다 → 오늘부터 손님·상점에 나온다.
-- 엔딩 판정용 런 기록도 남긴다: 최종일 밤에 보스를 쓰러뜨릴 때 진열장의 저주 유물 수와 비율
--   (workshop.stats.final_boss_cursed · final_boss_share = 저주 유물 / 진열 유물).
-- Achievements.sync_profile(): 프로필(progress.txt · save_meta.lua)에 이미 남은 기록(클리어 · 본 엔딩 · 포탈 최고 등급 ·
--   무한 모드 최고 일수)으로 아직 없는 도전과제를 채운다 — 도전과제가 생기기 전의 프로필도 달성한 만큼 열린다 (SteamBridge.init).
-- Achievements.gold_line(id, workshop) · condition_vars(id): 문턱 · 조건 문구 자리표시자 (도감 ui/CompendiumAchievements).
-- Achievements.progress(): 달성 수, 전체 수.

local Class = require("lib.classic")
local EventBus = require("core.EventBus")
local MetaProgression = require("systems.MetaProgression")
local I18n = require("systems.I18n")
local Progress = require("systems.Progress")
local Endings = require("systems.Endings")
local ACHIEVEMENTS = require("data.achievements")
local UPGRADES = require("data.upgrades")
local DIFFICULTIES = require("data.difficulties")

local Achievements = Class:extend()

local OBSERVER = -150       -- 수정자(≥ 0)가 끝난 결과만 읽는다

-- 업적 하나를 기록한다 (처음이면 true). 특수 유물이 걸려 있으면 그 런의 해금 목록에도 더한다
local function grant(id, workshop)
    local spec = ACHIEVEMENTS.list[id]
    if workshop ~= nil and spec.relic ~= nil then
        workshop.unlocked_relics[spec.relic] = true
    end
    return MetaProgression.unlock_achievement(id)
end

function Achievements:new(workshop)
    self._workshop = workshop
    local function on(event, fn)
        EventBus.subscribe(event, fn, { owner = self, priority = OBSERVER })
    end
    on("combat:relic_combo", function(p)
        if p.workshop == workshop and MetaProgression.record_combo(p.id) then
            local name = I18n.t("combo." .. p.id .. ".name")
            EventBus.emit("ui:message", { text = I18n.t("combo.discovered", { name = name }), kind = "good" })
        end
    end)
    on("forge:succeeded", function(p)
        self:_check("forge_level", function(spec) return (p.level or 0) >= spec.level end)
    end)
    on("forge:awakened", function(p)
        self:_check("awakened", function(spec) return (p.level or 0) >= spec.level end)
    end)
    on("upgrades:purchased", function()
        self:_check("upgrades_maxed", function() return Achievements.upgrades_maxed(workshop.upgrades) end)
    end)
    on("economy:gold_changed", function(p)
        local gold = p.gold or 0
        self:_check("gold_held", function(spec) return gold >= spec.gold end)
        self:_check("gold_ratio", function(spec) return gold >= spec.ratio * Endings.monopoly_gold(self._workshop) end)
    end)
    on("combat:monster_killed", function(p)
        if p.monster ~= nil and p.monster:is_boss() then
            self:_boss_killed(p.monster)
        end
    end)
    on("phase:portal_ended", function(p)
        self:_check("portal_style", function(spec) return p.outcome == "won" and p.boss == spec.boss and p.grade == spec.rank end)
    end)
    on("portal:parry_hit", function()
        self:_check("portal_parry")
    end)
    on("portal:ended", function(p)
        self:_check("portal_resonance", function() return p.outcome == "won" and p.finisher == "resonance" end)
    end)
    on("phase:day_started", function(p)
        self:_check("endless_day", function(spec) return workshop.endless ~= nil and (p.day or 0) >= spec.day end)
    end)
    on("run:ended", function(p)
        Achievements.judge_run(p, workshop)
    end)
end

function Achievements:destroy()
    EventBus.unsubscribe_owner(self)
end

-- 계약 승리 · 엔딩 (런 결과 표 — systems/RunResult. 심연 무한 모드의 끝은 계약 승리가 아니다).
-- 공방 화면이 곧 닫히므로 새로 딴 id 는 결과 표의 achievements_new 에 담아 결과 화면(GameOverState)이 보여 준다
function Achievements.judge_run(result, workshop)
    result.achievements_new = result.achievements_new or {}
    for _, id in ipairs(ACHIEVEMENTS.order) do
        local spec = ACHIEVEMENTS.list[id]
        local won = result.reason == "victory" and result.endless == nil
        if (spec.trigger == "contract_clear" and won and (spec.difficulty == nil or spec.difficulty == result.difficulty))
            or (spec.trigger == "ending" and won and result.ending == spec.ending) then
            if grant(id, workshop) then
                result.achievements_new[#result.achievements_new + 1] = id
            end
        end
    end
end

-- 공방 개조 트리의 모든 노드가 마지막 단계인가
function Achievements.upgrades_maxed(upgrades)
    for _, id in ipairs(UPGRADES.order) do
        if upgrades:rank(id) < upgrades:max_rank(id) then
            return false
        end
    end
    return true
end

-- 진열장에 놓인 저주 유물 수, 진열 유물 수
function Achievements.cursed_on_grid(workshop)
    local inventory, count, total = workshop.inventory, 0, 0
    for index = 1, inventory:size("grid") do
        local item = inventory:get("grid", index)
        if item ~= nil then
            total = total + 1
            count = count + (item.flaw == "curse" and 1 or 0)
        end
    end
    return count, total
end

-- 골드 업적의 이번 계약 문턱 (골드 업적이 아니면 nil)
function Achievements.gold_line(id, workshop)
    local spec = ACHIEVEMENTS.list[id]
    if spec == nil then
        return nil
    elseif spec.trigger == "gold_held" then
        return spec.gold
    elseif spec.trigger == "gold_ratio" then
        return math.ceil(spec.ratio * Endings.monopoly_gold(workshop))
    end
    return nil
end

-- 조건 문구의 자리표시자 값: data 표의 수치 그대로 + percent(= ratio × 100)
function Achievements.condition_vars(id)
    local spec = ACHIEVEMENTS.list[id]
    assert(spec ~= nil, "Achievements: unknown achievement '" .. tostring(id) .. "'")
    return {
        level = spec.level, cursed = spec.cursed, gold = spec.gold, day = spec.day, rank = spec.rank,
        percent = spec.ratio ~= nil and math.floor(spec.ratio * 100 + 0.5) or nil,
    }
end

-- 달성 수, 전체 수
function Achievements.progress()
    local done = 0
    for _, id in ipairs(ACHIEVEMENTS.order) do
        done = done + (MetaProgression.has_achievement(id) and 1 or 0)
    end
    return done, #ACHIEVEMENTS.order
end

-- 프로필에 남은 기록으로 빠진 도전과제를 채운다. 새로 채운 id 목록
function Achievements.sync_profile()
    local filled = {}
    local best_day = Progress.best_endless_day()
    for _, id in ipairs(ACHIEVEMENTS.order) do
        local spec = ACHIEVEMENTS.list[id]
        local earned = false
        if spec.trigger == "contract_clear" then
            if spec.difficulty ~= nil then
                earned = Progress.is_cleared(spec.difficulty)
            else
                for _, mode in ipairs(DIFFICULTIES.order) do
                    earned = earned or Progress.is_cleared(mode)
                end
            end
        elseif spec.trigger == "ending" then
            earned = MetaProgression.has_ending(spec.ending)
        elseif spec.trigger == "portal_style" then
            earned = Progress.best_style(spec.boss) == spec.rank
        elseif spec.trigger == "endless_day" then
            earned = best_day >= spec.day
        end
        if earned and grant(id, nil) then
            filled[#filled + 1] = id
        end
    end
    return filled
end

function Achievements:_boss_killed(monster)
    local workshop = self._workshop
    local cursed, total = Achievements.cursed_on_grid(workshop)
    if workshop.day >= workshop.max_days then
        local stats = workshop.stats
        stats.final_boss_cursed = math.max(stats.final_boss_cursed or 0, cursed)
        stats.final_boss_share = math.max(stats.final_boss_share or 0, total > 0 and cursed / total or 0)
    end
    self:_check("boss_killed", function(spec) return spec.boss == monster.type_id end)
    self:_check("boss_untouched", function() return (workshop.night_damage or 0) <= 0 end)      -- 그 밤 방벽 무피해
    self:_check("boss_killed_cursed", function(spec) return cursed >= spec.cursed end)
end

-- trigger 종류가 같은 업적 중 아직 못 딴 것을 condition(spec) 으로 판정한다
function Achievements:_check(trigger, condition)
    for _, id in ipairs(ACHIEVEMENTS.order) do
        local spec = ACHIEVEMENTS.list[id]
        if spec.trigger == trigger and not MetaProgression.has_achievement(id) and (condition == nil or condition(spec)) then
            grant(id, self._workshop)
        end
    end
end

return Achievements

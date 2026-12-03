-- systems/WeaponSkills.lua
-- 4성 이상 진열 무기의 액티브 스킬 (Combat 이 소유 — combat.skills, 수치 data/weapon_evolution.lua 의 skills · ultimate). 그리기 금지.
--   밤마다 reset, 매 틱 update(dt): 진열장의 작동 중인 4 · 5성 무기마다 쿨타임이 차면 그 계열 스킬을 자동 시전한다
--   (5성 = 위력 x ultimate.power · 쿨타임 x ultimate.cooldown). 피해 = 그 무기의 진열장 공격력 × power.
--     meteor : 마물이 가장 많이 모인 자리(가장 가까운 이웃이 많은 마물)에 반경 radius 폭발 + 화상
--     storm  : 레인의 마물 count 마리(앞쪽부터)에 낙뢰
--     reap   : 방벽에 가장 가까운 마물 자리에 반경 radius 베기 + 방벽 heal
--     midas  : 가장 가까운 마물 자리에 반경 radius 폭발 + 맞힌 마물마다 골드 gold
--   시전하면 "combat:weapon_skill" { item, kind, x, y, radius, star } (연출 · 효과음).

local Class = require("lib.classic")
local EventBus = require("core.EventBus")
local Grid = require("systems.Grid")
local Projectiles = require("systems.Projectiles")
local EVOLUTION = require("data.weapon_evolution")
local LAYOUT = require("data.layout")

local WeaponSkills = Class:extend()

local FIELD_SCALE = LAYOUT.night.field_scale
local WALL_X = LAYOUT.night.wall.x + LAYOUT.night.wall.w
local BOLT = { 0.85, 0.92, 1.0 }

function WeaponSkills:new(workshop, combat)
    self._workshop, self._combat = workshop, combat
    self._timers = setmetatable({}, { __mode = "k" })
    self.casts = 0                  -- 이번 밤 시전 수 (밸런스 보고)
end

function WeaponSkills:reset()
    self._timers = setmetatable({}, { __mode = "k" })
    self.casts = 0
end

-- 그 무기의 스킬 표 (4성 미만 · 계열 스킬이 없으면 nil) · 위력 · 쿨타임
function WeaponSkills.spec(item)
    local star = item:star_level()
    local skill = star >= 4 and EVOLUTION.skills[item.proto.archetype] or nil
    if skill == nil then
        return nil
    end
    local ultimate = star >= EVOLUTION.max_star
    return skill, skill.power * (ultimate and EVOLUTION.ultimate.power or 1), skill.cooldown * (ultimate and EVOLUTION.ultimate.cooldown or 1)
end

local function alive(combat)
    local list = {}
    for _, monster in ipairs(combat.monsters) do
        if not monster.dead then
            list[#list + 1] = monster
        end
    end
    return list
end

-- 이웃이 가장 많은 마물 (반경 radius) — meteor
local function densest(list, radius)
    local best, best_count = nil, -1
    for _, a in ipairs(list) do
        local count = 0
        for _, b in ipairs(list) do
            local dx, dy = a.x - b.x, a.y - b.y
            if dx * dx + dy * dy <= radius * radius then
                count = count + 1
            end
        end
        if count > best_count then
            best, best_count = a, count
        end
    end
    return best
end

local function frontmost(list)
    local best = nil
    for _, monster in ipairs(list) do
        if best == nil or monster.x < best.x then
            best = monster
        end
    end
    return best
end

function WeaponSkills:_cast(item, skill, power, damage)
    local combat, list = self._combat, alive(self._combat)
    if #list == 0 then
        return false
    end
    local radius = (skill.radius or 0) * FIELD_SCALE
    local target = skill.kind == "meteor" and densest(list, radius) or frontmost(list)
    local amount = damage * power
    if skill.kind == "storm" then
        table.sort(list, function(a, b) return a.x < b.x end)
        for k = 1, math.min(skill.count, #list) do
            local monster = list[k]
            Projectiles.add_beam(combat, monster.x, LAYOUT.night.lane.y, monster.x, monster.y, BOLT, 6, item)
            combat:damage_monster(monster, amount, item, false, "lightning")
        end
    else
        local before = {}
        for _, monster in ipairs(list) do
            before[monster] = true
        end
        combat:damage_area(target.x, target.y, skill.radius, amount, item)
        for monster in pairs(before) do
            local dx, dy = monster.x - target.x, monster.y - target.y
            if dx * dx + dy * dy <= (radius + monster.radius) ^ 2 then
                if skill.burn ~= nil and not monster.dead then
                    monster:apply_burn(skill.burn * item:power_mult(), 2.5, item)
                end
                if skill.gold ~= nil then
                    self._workshop:add_gold(math.floor(skill.gold * self._workshop:gold_growth() + 0.5), "skill")
                end
            end
        end
        if skill.heal ~= nil then
            self._workshop:heal(skill.heal, "skill")
        end
    end
    self.casts = self.casts + 1
    EventBus.emit("combat:weapon_skill", { item = item, kind = skill.kind, x = target.x, y = target.y,
        radius = radius, star = item:star_level(), wall_x = WALL_X })
    return true
end

function WeaponSkills:update(dt)
    local workshop = self._workshop
    local stats = workshop:grid_stats().stats
    for index = 1, Grid.SIZE do
        local item = workshop.inventory:get("grid", index)
        local stat = item and stats[item]
        local skill, power, cooldown
        if stat ~= nil then
            skill, power, cooldown = WeaponSkills.spec(item)
        end
        if skill ~= nil and not self._combat:is_locked(index) then
            local timer = (self._timers[item] or cooldown * 0.5) - dt
            if timer <= 0 then
                timer = self:_cast(item, skill, power, stat.attack) and cooldown or 0.5
            end
            self._timers[item] = timer
        end
    end
end

return WeaponSkills

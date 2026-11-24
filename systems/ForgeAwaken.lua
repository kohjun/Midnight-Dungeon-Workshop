-- systems/ForgeAwaken.lua
-- 강화 돌파 각성 (workshop.awaken — 수치 data/awakening.lua). 그리기 금지.
--   유물이 강화 성공으로 AWAKENING.levels(+5 · +8 · +10)에 "처음" 닿으면(item.awaken_marks[단계] — 하락했다 다시 닿아도 또 주지 않는다)
--   그 분류(weapon · armor · relic)에서 아직 없는 특성 offer_count 개를 "forge" 난수로 뽑아 item.awaken_offer = { level, choices } 로
--   걸어 두고 "forge:awaken_offered" { item, level, choices } — 화면은 ui/ForgeAwakenModal 이 반드시 하나를 고르게 한다
--   (헤드리스 시뮬은 tools/BalanceForge 가 고른다). choose(item, id) → item.awakenings 에 더하고 "forge:awakened" { item, trait, level }
--   (ItemEffects 가 그 유물의 효과를 다시 구독한다). 제안 · 특성은 유물의 평범한 값이라 RunSave 로 그대로 이어진다.
--   hero_mods(gear) = 주인공이 장착한 장비(무기 · 방어구)의 각성 hero 보정 합 (systems/HeroStats · PortalHero).

local Class = require("lib.classic")
local EventBus = require("core.EventBus")
local RNG = require("core.RNG")
local AWAKENING = require("data.awakening")

local ForgeAwaken = Class:extend()

local AREAS = { "furnace", "bench", "grid", "storage", "hero" }
local IS_LEVEL = {}
for _, level in ipairs(AWAKENING.levels) do
    IS_LEVEL[level] = true
end
local MULTS = { hp_mult = 1, defense_mult = 1, attack_mult = 1, roll_cooldown_mult = 1, strike_mult = 1, skill_cooldown_mult = 1,
    skill_power = 1 }
local SUMS = { crit = 0, move_speed = 0, roll_invuln = 0, guard = 0, counter = 0, block_bonus = 0, thorns = 0 }

function ForgeAwaken:new(workshop)
    self._workshop = workshop
    EventBus.subscribe("forge:succeeded", function(p)
        self:breakthrough(p.item, p.level)
    end, { owner = self, priority = 20 })
end

function ForgeAwaken:destroy()
    EventBus.unsubscribe_owner(self)
end

-- 그 유물이 가진 특성 id 목록
function ForgeAwaken.traits_of(item)
    return item.awakenings or {}
end

local function has(item, id)
    for _, owned in ipairs(item.awakenings or {}) do
        if owned == id then
            return true
        end
    end
    return false
end

-- 후보 특성 count 개 (가중치 없이 0 인 등급은 빠진다 — 순서는 data order)
function ForgeAwaken.roll(item, level, rng)
    local weights = AWAKENING.tier_weights[level]
    local pool = {}
    for _, id in ipairs(AWAKENING.order) do
        local trait = AWAKENING.traits[id]
        local weight = weights[trait.tier] or 0
        if trait.category == item.category and weight > 0 and not has(item, id) then
            pool[#pool + 1] = { id = id, weight = weight }
        end
    end
    local choices = {}
    for _ = 1, AWAKENING.offer_count do
        if #pool == 0 then
            break
        end
        local pick = rng:weighted_pick(pool)
        choices[#choices + 1] = pick.id
        for i, entry in ipairs(pool) do
            if entry == pick then
                table.remove(pool, i)
                break
            end
        end
    end
    return choices
end

-- 강화 성공 직후: 처음 닿은 돌파 단계면 3택1 제안을 건다
function ForgeAwaken:breakthrough(item, level)
    if not IS_LEVEL[level] then
        return nil
    end
    item.awaken_marks = item.awaken_marks or {}
    if item.awaken_marks[level] then
        return nil
    end
    item.awaken_marks[level] = true
    local choices = ForgeAwaken.roll(item, level, RNG.stream("forge"))
    if #choices == 0 then
        return nil
    end
    item.awaken_offer = { level = level, choices = choices }
    EventBus.emit("forge:awaken_offered", { item = item, level = level, choices = choices })
    return item.awaken_offer
end

-- 아직 고르지 않은 제안이 걸린 내 유물 (용광로 → 작업대 → 진열장 → 거치대 → 장비창 순, 없으면 nil)
function ForgeAwaken:pending()
    local inventory = self._workshop.inventory
    for _, area in ipairs(AREAS) do
        for index = 1, inventory:size(area) do
            local item = inventory:get(area, index)
            if item ~= nil and item.owned and item.awaken_offer ~= nil then
                return item
            end
        end
    end
    return nil
end

-- 제안 중 하나를 고른다. 성공 여부
function ForgeAwaken:choose(item, id)
    local offer = item and item.awaken_offer
    if offer == nil then
        return false
    end
    local valid = false
    for _, choice in ipairs(offer.choices) do
        valid = valid or choice == id
    end
    if not valid then
        return false
    end
    item.awakenings = item.awakenings or {}
    item.awakenings[#item.awakenings + 1] = id
    item.awaken_offer = nil
    EventBus.emit("forge:awakened", { item = item, trait = id, level = offer.level })
    return true
end

-- 장착 장비(작동 중인 것)의 각성 hero 보정 합: 곱(MULTS) · 더함(SUMS)
function ForgeAwaken.hero_mods(gear)
    local mods = {}
    for key, value in pairs(MULTS) do
        mods[key] = value
    end
    for key, value in pairs(SUMS) do
        mods[key] = value
    end
    for _, item in pairs(gear) do
        if not item:is_worn_out() then
            for _, id in ipairs(item.awakenings or {}) do
                for key, value in pairs(AWAKENING.traits[id].hero or {}) do
                    mods[key] = MULTS[key] ~= nil and mods[key] * value or mods[key] + value
                end
            end
        end
    end
    return mods
end

return ForgeAwaken

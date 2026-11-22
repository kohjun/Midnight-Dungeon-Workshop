-- systems/WorkshopUpgrades.lua
-- 런 내부 공방 개조 — 가지뻗기 분기 트리 (정의 data/upgrades.lua, 화면 ui/GuildUpgradeTab). 그리기 금지.
--   rank(id) / max_rank(id) / next_level(id) : 노드 단계 (예전 목록형 id — grid · lens · brush · furnace · wall — 도 legacy 로 받는다)
--   is_revealed(id) : 선행 노드(parents)가 모두 1단계 이상 — 아니면 화면에서 이름 · 효과 · 가격을 숨긴다(???)
--   stat(key, default) : 모든 노드의 지금 단계 효과를 data 의 effects 방식(sum · min · max · any)으로 합친 값 (캐시, 구매 때 갱신)
--   value(id, key, default) : 예전 호출 호환 — stat(key, default) 와 같다
--   can_buy(id) → ok, 사유 / buy(id) → "upgrades:purchased" { id, level, name, cost } (방벽 최대 내구도는 오른 만큼 바로 올린다)
--   grid_stage() : 진열장 개방 단계 = conduit 단계 + 1
--   after_restore() : 예전 저장(목록형 _levels)을 새 트리 단계로 옮긴다 (systems/RunSave 가 부른다)
-- 진열장 시너지 · 과부하 마모 · 방벽 피격 같은 전투 수정자는 systems/UpgradeEffects 가 EventBus 로 건다.

local Class = require("lib.classic")
local EventBus = require("core.EventBus")
local I18n = require("systems.I18n")
local UpgradeEffects = require("systems.UpgradeEffects")
local UPGRADES = require("data.upgrades")

local WorkshopUpgrades = Class:extend()

local NODES, MODES = UPGRADES.nodes, UPGRADES.effects

local function resolve(id)
    local key = UPGRADES.legacy[id] or id
    assert(NODES[key] ~= nil, "WorkshopUpgrades: unknown upgrade '" .. tostring(id) .. "'")
    return key
end

-- start_grid_stage: 영구 스탯으로 정해지는 시작 그리드 단계 (1 = 3x3)
function WorkshopUpgrades:new(workshop, start_grid_stage)
    self._workshop = workshop
    self._ranks = {}
    for _, id in ipairs(UPGRADES.order) do
        self._ranks[id] = 0
    end
    self._ranks.conduit = math.max(0, (start_grid_stage or 1) - 1)
    self._cache = {}
    UpgradeEffects.subscribe(self, workshop)
end

function WorkshopUpgrades:destroy()
    EventBus.unsubscribe_owner(self)
end

function WorkshopUpgrades:rank(id)
    return self._ranks[resolve(id)] or 0
end

WorkshopUpgrades.level = WorkshopUpgrades.rank

function WorkshopUpgrades:max_rank(id)
    return #NODES[resolve(id)].levels
end

WorkshopUpgrades.max_level = WorkshopUpgrades.max_rank

-- 다음 단계 정의 (최대면 nil)
function WorkshopUpgrades:next_level(id)
    local key = resolve(id)
    return NODES[key].levels[self:rank(key) + 1]
end

function WorkshopUpgrades:is_owned(id)
    return self:rank(id) > 0
end

-- 선행 노드를 모두 가졌거나 이미 가진 노드(영구 스탯이 미리 넓혀 둔 진열장)면 공개
function WorkshopUpgrades:is_revealed(id)
    if self:rank(id) > 0 then
        return true
    end
    for _, parent in ipairs(NODES[resolve(id)].parents) do
        if self:rank(parent) == 0 then
            return false
        end
    end
    return true
end

function WorkshopUpgrades:grid_stage()
    return self._ranks.conduit + 1
end

local function combine(mode, acc, value)
    if mode == "sum" then
        return acc + value
    elseif mode == "min" then
        return math.min(acc, value)
    elseif mode == "max" then
        return math.max(acc, value)
    end
    return acc or value
end

function WorkshopUpgrades:stat(key, default)
    local mode = MODES[key]
    assert(mode ~= nil, "WorkshopUpgrades: unknown effect '" .. tostring(key) .. "'")
    local cached = self._cache[key]
    if cached == nil then
        cached = { found = false }
        for _, id in ipairs(UPGRADES.order) do
            local rank = self._ranks[id] or 0
            local value = rank > 0 and NODES[id].levels[rank][key] or nil
            if value ~= nil then
                cached.value = cached.found and combine(mode, cached.value, value) or value
                cached.found = true
            end
        end
        self._cache[key] = cached
    end
    if not cached.found then
        return default
    end
    if default == nil or mode == "any" then
        return cached.value or default
    end
    return combine(mode, default, cached.value)
end

function WorkshopUpgrades:value(_, key, default)
    return self:stat(key, default)
end

-- 구매 가능 여부와 불가 사유
function WorkshopUpgrades:can_buy(id)
    local nxt = self:next_level(id)
    if nxt == nil then
        return false, I18n.t("reason.max_level")
    end
    if not self:is_revealed(id) then
        return false, I18n.t("reason.node_locked")
    end
    if not self._workshop:is_day() then
        return false, I18n.t("reason.day_only")
    end
    if self._workshop.gold < nxt.cost then
        return false, I18n.t("reason.no_gold")
    end
    return true, nil
end

function WorkshopUpgrades:buy(id)
    local ok, reason = self:can_buy(id)
    if not ok then
        EventBus.emit("ui:message", { text = I18n.t("msg.cannot_upgrade", { reason = reason }), kind = "warn" })
        return false
    end
    local key, workshop = resolve(id), self._workshop
    local nxt = self:next_level(key)
    local hp_before = self:stat("max_hp_bonus", 0)
    workshop:spend_gold(nxt.cost, "upgrade")
    self._ranks[key] = self._ranks[key] + 1
    self._cache = {}
    local hp_gain = self:stat("max_hp_bonus", 0) - hp_before
    if hp_gain > 0 then
        workshop:raise_max_hp(hp_gain)
    end
    EventBus.emit("upgrades:purchased", {
        id = key, level = self._ranks[key], name = I18n.t("upgrades." .. key .. ".name"), cost = nxt.cost,
    })
    return true
end

-- 예전 저장: 목록형 _levels { grid, lens, brush, furnace, wall } → 트리 단계. 효과가 겹치는 노드는 하나로 묶였고,
-- 가진 노드의 선행 노드는 1단계로 채워 트리가 끊기지 않게 한다 (방벽 최대 내구도는 저장된 값에 채운 선행 노드의 몫만 더한다)
function WorkshopUpgrades:after_restore()
    local old = self._levels
    self._ranks = self._ranks or {}
    if old ~= nil then
        self._ranks.conduit = old.grid or 0
        self._ranks.lens_tune = ((old.lens or 0) >= 1 or (old.brush or 0) >= 1) and 1 or 0
        self._ranks.precision = ((old.lens or 0) >= 2 or (old.brush or 0) >= 2) and 1 or 0
        self._ranks.furnace, self._ranks.wall = old.furnace or 0, old.wall or 0
        self._levels = nil
    end
    for _, id in ipairs(UPGRADES.order) do
        self._ranks[id] = math.min(#NODES[id].levels, self._ranks[id] or 0)
    end
    self._cache = {}
    local hp_before = self:stat("max_hp_bonus", 0)
    local changed = true
    while changed do                                        -- 가진 노드의 선행 노드를 1단계로
        changed = false
        for _, id in ipairs(UPGRADES.order) do
            for _, parent in ipairs(self._ranks[id] > 0 and id ~= "conduit" and NODES[id].parents or {}) do
                if self._ranks[parent] == 0 then
                    self._ranks[parent], changed = 1, true
                end
            end
        end
    end
    self._cache = {}
    local hp_gain = self:stat("max_hp_bonus", 0) - hp_before
    if hp_gain > 0 then
        self._workshop:raise_max_hp(hp_gain)
    end
end

return WorkshopUpgrades

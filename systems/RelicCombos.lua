-- 진열장 상하좌우 자동 연계. 표시와 실제 판정이 같은 조건을 쓴다.
-- 그리드가 바뀌거나 거미줄이 풀린 직후에도 맞도록 칸 상태는 발동 순간에 검사한다.
local EventBus = require("core.EventBus")
local RNG = require("core.RNG")
local Grid = require("systems.Grid")
local RULES = require("data.relic_combos")
local SCALE = require("data.layout").night.field_scale
local RelicCombos = {}

local neighbors = {}
for i = 1, Grid.SIZE do
    neighbors[i] = Grid.neighbors(i)
    table.sort(neighbors[i])
end

local function active(w, index)
    local item = w.inventory:get("grid", index)
    if item and not item:is_worn_out() and w:is_cell_open(index) and not w.combat:is_locked(index) then
        return item
    end
end

local function either(a, b, first, second)
    return (a == first and b == second) or (b == first and a == second)
end

-- 서리 석궁의 계열은 번개, 사령술사의 마도서는 저주다. 타격 연계에는 실제 피해 속성을 쓴다.
local function matches(id, a, b)
    local x, y = a.proto, b.proto
    if id == "plasma" then return either(x.damage_type, y.damage_type, "fire", "lightning") end
    if id == "shatter" then return either(x.damage_type, y.damage_type, "physical", "frost") end
    if id == "twin" then
        return a.proto_id == b.proto_id and a:star_level() == RULES.twin.star and b:star_level() == RULES.twin.star
    end
    return (a:is_weapon() or b:is_weapon()) and either(x.archetype, y.archetype, id == "hellfire" and "fire" or "gold", "curse")
end

local function pair(id, i, j)
    return { id = id, a = math.min(i, j), b = math.max(i, j) }
end

function RelicCombos.pairs(w)
    local list = {}
    for i = 1, Grid.SIZE do
        local a = active(w, i)
        if a then
            for _, j in ipairs(neighbors[i]) do
                local b = j > i and active(w, j)
                if b then
                    for _, id in ipairs(RULES.order) do
                        if matches(id, a, b) then list[#list + 1] = pair(id, i, j) end
                    end
                end
            end
        end
    end
    return list
end

-- 같은 조합을 여러 칸에 붙여도 한 번만 발동. 동률이면 앞 칸부터 선택한다.
local function find(w, item, id)
    local area, i = w.inventory:locate(item)
    if area ~= "grid" or active(w, i) ~= item then return end
    for _, j in ipairs(neighbors[i]) do
        local other = active(w, j)
        if other and matches(id, item, other) then return pair(id, i, j), j, other end
    end
end

local function emit(w, p, origin, targets)
    p.workshop, p.x, p.y, p.targets = w, origin.x, origin.y, targets
    EventBus.emit("combat:relic_combo", p)
end

-- 몬스터 생성 순서로 대상을 미리 고른다. 처치 도중 추가된 소환물은 제외한다.
local function nearby(combat, origin, spec)
    local list = {}
    for _, m in ipairs(combat.monsters) do
        local dx, dy = m.x - origin.x, m.y - origin.y
        if m ~= origin and not m.dead and dx * dx + dy * dy <= (spec.radius * SCALE + m.radius) ^ 2 then
            list[#list + 1] = m
            if #list == spec.nearby then break end
        end
    end
    return list
end

-- 면역·방어막을 통과한 직접 타격만. 추가 피해에 combat:hit 을 재발행하지 않는다.
function RelicCombos.direct(combat, item, monster)
    if not combat.active then return end
    local kind = item and item.proto.damage_type
    if kind == "fire" and monster:is_shocked() then return find(combat._workshop, item, "plasma") end
    if kind == "physical" and monster:is_slowed() then return find(combat._workshop, item, "shatter") end
end

function RelicCombos.impact(combat, p, item, monster, amount)
    local targets = { monster }
    if p.id == "plasma" then
        for _, m in ipairs(nearby(combat, monster, RULES.plasma)) do
            if not m.dead then
                targets[#targets + 1] = m
                -- 출처는 딜미터에만 기록. 2차 폭발이 처치 연계를 다시 부르지 않는다.
                combat:damage_monster(m, amount * RULES.plasma.bonus, nil, false, "fire", false, nil, item)
            end
        end
    end
    emit(combat._workshop, p, monster, targets)
end

local function on_kill(combat, killer, monster, gold)
    if not killer or not killer:is_weapon() then return gold end
    local w = combat._workshop
    local fire = find(w, killer, "hellfire")
    if fire then
        local spec = RULES.hellfire
        local targets = nearby(combat, monster, spec)
        if #targets > 0 then
            local stat = w:grid_stats().stats[killer]
            local dps = stat.attack * combat.buffs.hexes:attack(stat.index) * spec.dps
            for _, m in ipairs(targets) do m:apply_burn(dps, spec.duration, killer) end
            emit(w, fire, monster, targets)
        end
    end
    local harvest = find(w, killer, "harvest")
    if harvest and gold > 0 then
        harvest.bonus = math.max(RULES.harvest.minimum, math.floor(gold * RULES.harvest.bonus + 0.5))
        gold = gold + harvest.bonus
        emit(w, harvest, monster, { monster })
    end
    return gold
end

-- 기존 유물 골드 보정 뒤, 떠오르는 금액과 새벽 정산이 기록하기 전에 확정한다.
-- Workshop:destroy 가 이 공방의 구독을 함께 해제한다.
function RelicCombos.bind(combat)
    EventBus.subscribe("combat:monster_killed", function(p)
        if p.combat == combat and combat.active then
            p.gold = on_kill(combat, p.item, p.monster, p.gold)
        end
    end, { owner = combat._workshop, priority = -30 })
end

-- 5성 동시 사격은 자동 발사 지점에서만 시도한다. 추가탄은 다시 뽑지 않으며 마모·재장전은 원래 발사만.
function RelicCombos.twin(combat, item, target)
    if not combat.active or item:star_level() ~= RULES.twin.star then return end
    local w = combat._workshop
    local p, j, other = find(w, item, "twin")
    if not p then return end
    local x, y = Grid.cell_center(j)
    if target.dead then target = combat:nearest_monster(x, y) end
    if not target or not RNG.stream("relic_twin"):chance(RULES.twin.chance) then return end
    local stat = w:grid_stats().stats[other]
    p.source = j
    combat:_fire(other, x, y, target, stat.attack * combat.buffs.hexes:attack(j) * RULES.twin.power, true)
    emit(w, p, target, { target })
end

return RelicCombos

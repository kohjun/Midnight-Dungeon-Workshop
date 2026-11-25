-- tools/BalanceEvolve.lua
-- 밸런스 AI(tools/BalanceAI)의 무기 흡수 진화 · 진화 촉매 판단 (실제 게임 API — Workshop:move_item 의 흡수 · WeaponEvolution).
--   try_absorb(w, item, kin): 작업대의 내 무기를 진열장 · 장비창의 같은 원형 무기(가장 높은 성급 먼저)에 흡수한다.
--     kin = true 면 같은 원형이 없을 때 같은 계열(archetype) 무기에도 (팔 무기를 25% 재료로 — 위조는 흡수 불가라 건너뛴다)
--   pick_branch(item): 3성 분기 — 화염 · 번개 = 확산(다수 처리), 저주 · 황금 = 집중
--   use_catalysts(w): 진화 촉매는 가장 강한(성급 · 화력) 진열 · 장비 무기에 바로 쓴다
-- 기록: record.absorbs · record.max_star · record.catalysts_used

local BalanceEvolve = {}

local AREAS = { "grid", "hero" }
local BRANCH = { fire = "spread", lightning = "spread", curse = "focus", gold = "focus" }

local function strength(item)
    return item:star_level() * 1e6 + item:attack() * item:fire_rate()
end

-- 흡수 대상 (같은 원형 — 없으면 kin 이면 같은 계열) : area, index, item
local function target_for(w, material, kin)
    local best, best_area, best_index, best_key = nil, nil, nil, -math.huge
    local Evolution = require("systems.WeaponEvolution")
    for _, area in ipairs(AREAS) do
        for index = 1, w.inventory:size(area) do
            local other = w.inventory:get(area, index)
            local points = other and Evolution.material_points(material, other)
            if points ~= nil and points > 0 and Evolution.need(other) ~= nil then
                local same = other.proto_id == material.proto_id
                if same or kin then
                    local key = (same and 1e9 or 0) + strength(other)
                    if key > best_key then
                        best, best_area, best_index, best_key = other, area, index, key
                    end
                end
            end
        end
    end
    return best_area, best_index, best
end

-- kin = false (같은 원형) 는 진열장에 빈 칸이 없거나 이번 흡수로 성급이 오를 때만 — 빈 칸이 있으면 진열하는 쪽이 화력이 크다
function BalanceEvolve.try_absorb(w, item, record, kin)
    if not item:is_weapon() or item:is_forged() then
        return false
    end
    local area, index, target = target_for(w, item, kin)
    if target == nil then
        return false
    end
    local Evolution = require("systems.WeaponEvolution")
    local rises = (target.evo_gauge or 0) + Evolution.material_points(item, target) >= Evolution.need(target)
    if not kin and not rises and require("tools.BalanceGrid").open_empty_cell(w) ~= nil then
        return false
    end
    local from_area, from_index = w.inventory:locate(item)
    if from_area ~= "bench" and from_area ~= "storage" then
        return false
    end
    if not w:move_item(from_area, from_index, area, index) then
        return false
    end
    record.absorbs = (record.absorbs or 0) + 1
    record.max_star = math.max(record.max_star or 1, target:star_level())
    return true
end

function BalanceEvolve.pick_branch(item)
    return BRANCH[item.proto.archetype] or "focus"
end

function BalanceEvolve.use_catalysts(w, record)
    local evolution = w.evolution
    while evolution:catalyst_total() > 0 do
        local best, best_key = nil, -math.huge
        for _, area in ipairs(AREAS) do
            for index = 1, w.inventory:size(area) do
                local item = w.inventory:get(area, index)
                if item ~= nil and item:is_weapon() and not item:is_forged()
                    and require("systems.WeaponEvolution").need(item) ~= nil and strength(item) > best_key then
                    best, best_key = item, strength(item)
                end
            end
        end
        if best == nil or not evolution:use_catalyst(best) then
            return
        end
        record.catalysts_used = (record.catalysts_used or 0) + 1
        record.max_star = math.max(record.max_star or 1, best:star_level())
    end
end

return BalanceEvolve

-- systems/GridHexes.lua
-- 등급 있는 마물의 진열장 저주 투척 (systems/LaneBuffSkills 가 소유 — combat.buffs.hexes, 수치 data/monster_buffs.lua 의 hexes). 그리기 없음.
--   spawned(monster, day) : 정예 · 중간급 · 중간 보스 · 월말 대보스(hexes.casters)는 해금 일차부터 그 종류의 투척(goo 끈끈이 · curse 저주 낙인)을
--                           지니고 나온다 — monster.hex = { kind, timer } (첫 투척 first 초, "buffs" 난수)
--   tick(monster, dt)     : 쿨타임이 끝나면 진열장의 작동 중인 무기 칸 하나("buffs" 난수)에 던진다 → cells[index] = { kind, time, max, age, from_x, from_y }
--                           (날아가는 flight 초 동안은 효과 없음, 같은 칸에 다시 맞으면 새 종류 · 시간만 새로) · "monster:hex_thrown"
--   update(dt)            : 칸 효과 시간 (풀리면 "monster:hex_faded")
--   rate(index) · attack(index) : 그 칸 무기의 연사 · 공격 배율 (Combat:_update_weapons) · active(index) = 날아가는 중 / 효과 중 칸 상태

local Class = require("lib.classic")
local EventBus = require("core.EventBus")
local Grid = require("systems.Grid")
local BUFFS = require("data.monster_buffs")

local GridHexes = Class:extend()

local HEX = BUFFS.hexes

function GridHexes:new(workshop, combat, rng)
    self._workshop, self._combat, self._rng = workshop, combat, rng
    self.cells = {}
    self.thrown = 0                     -- 이번 밤 던진 수 (밸런스 보고)
end

function GridHexes:reset(rng)
    self._rng, self.cells, self.thrown = rng or self._rng, {}, 0
end

local function cooldown(monster)
    return (monster:is_boss() or monster:is_midboss()) and HEX.boss_cooldown or HEX.cooldown
end

function GridHexes:spawned(monster, day)
    local kind = HEX.casters[monster.type_id]
    if kind ~= nil and day >= HEX.unlock then
        monster.hex = { kind = kind, timer = self._rng:float(HEX.first[1], HEX.first[2]) }
    end
end

-- 던질 수 있는 칸: 진열장의 작동 중인 무기 (연사 > 0 · 거미줄 봉인이 아님), 칸 번호 순
function GridHexes:targets()
    local stats, list = self._workshop:grid_stats().stats, {}
    for index = 1, Grid.SIZE do
        local item = self._workshop.inventory:get("grid", index)
        local stat = item and stats[item]
        if stat ~= nil and item:is_weapon() and stat.fire_rate > 0 and not self._combat:is_locked(index) then
            list[#list + 1] = index
        end
    end
    return list
end

function GridHexes:tick(monster, dt)
    local hex = monster.hex
    if hex == nil or monster.dead then
        return
    end
    hex.timer = hex.timer - dt
    if hex.timer > 0 then
        return
    end
    hex.timer = cooldown(monster)
    self:throw(monster, hex.kind)
end

-- monster 가 kind 투척 하나를 무기 칸 하나("buffs" 난수)에 던진다 (분기 군주도 쓴다 — systems/LordPatterns). 던진 칸 번호 또는 nil
function GridHexes:throw(monster, kind)
    local targets = self:targets()
    if #targets == 0 then
        return nil
    end
    local index = targets[self._rng:int(1, #targets)]
    local spec = HEX.kinds[kind]
    local tx, ty = Grid.cell_center(index)
    self.cells[index] = { kind = kind, time = spec.duration, max = spec.duration, age = 0, from_x = monster.x, from_y = monster.y }
    self.thrown = self.thrown + 1
    EventBus.emit("monster:hex_thrown", { monster = monster, kind = kind, index = index, x = monster.x, y = monster.y, tx = tx, ty = ty })
    return index
end

function GridHexes:update(dt)
    for index = 1, Grid.SIZE do
        local cell = self.cells[index]
        if cell ~= nil then
            cell.age = cell.age + dt
            if cell.age >= HEX.flight then
                cell.time = cell.time - dt
                if cell.time <= 0 then
                    self.cells[index] = nil
                    EventBus.emit("monster:hex_faded", { index = index, kind = cell.kind })
                end
            end
        end
    end
end

-- 효과 중인 칸 (날아가는 중이면 nil)
function GridHexes:active(index)
    local cell = self.cells[index]
    return cell ~= nil and cell.age >= HEX.flight and cell or nil
end

function GridHexes:rate(index)
    local cell = self:active(index)
    return cell and HEX.kinds[cell.kind].rate or 1
end

function GridHexes:attack(index)
    local cell = self:active(index)
    return cell and HEX.kinds[cell.kind].attack or 1
end

return GridHexes

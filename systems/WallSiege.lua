-- systems/WallSiege.lua
-- 방벽에 닿은 마물 (Combat 믹스인 — 수치 data/combat.lua 의 siege):
--   일반 · 정예 · 중간급 마물은 방벽 충돌선에 닿는 순간 방벽을 한 번 치고(방벽 피해 전부) 그 자리에 붙어 버틴다(monster.sieging ·
--   anchored). 그 뒤 종류별 박자에 맞춰 평균 siege.interval 초마다 방벽 피해 × damage_share 로 다시 친다 — 넉백으로 release px 넘게 밀려날
--   때까지 (밀려나면 다시 걸어온다). 진열장 무기와 주인공(systems/LaneHeroAI — 방벽을 치는 마물에게 먼저 되돌아간다)이 처리한다.
--   월말 대보스 · 중간 보스는 예전처럼 부딪히는 순간 크게 치고 사라진다.
--   방벽을 칠 때마다 "combat:wall_hit"(수정 가능한 damage) → 주인공이 방벽 곁이면 방어력만큼 막고 반격(HeroCombat:guard) → 방벽 HP.

local EventBus = require("core.EventBus")
local MonsterBuffs = require("systems.MonsterBuffs")
local COMBAT = require("data.combat")
local ATTACKS = require("data.monster_attacks")
local LAYOUT = require("data.layout")

local WallSiege = {}

local SIEGE = COMBAT.siege
local WALL_X = LAYOUT.night.wall.x + LAYOUT.night.wall.w

local function next_beat(monster, remainder)
    local attack = ATTACKS[monster.type_id]
    local interval = SIEGE.interval
    if attack then
        local beats = attack.intervals
        monster.siege_beat = (monster.siege_beat or 0) % #beats + 1
        interval = interval * beats[monster.siege_beat]
    end
    monster.siege_timer = interval + remainder
end

function WallSiege.install(Combat)
    -- 방벽을 한 번 친다 (mult = 방벽 피해 배율, 생략하면 1 — 공격 버프 atk_x2 면 그 배율도)
    function Combat:_hit_wall(monster, mult)
        local damage = monster.damage * (mult or 1) * MonsterBuffs.dealt_mult(monster)
        local hit = EventBus.emit("combat:wall_hit", { monster = monster, damage = damage, x = WALL_X, y = monster.y,
            combat = self })
        local damage = self.hero:guard(monster, hit.damage)        -- 주인공이 방벽 곁이면 방어력만큼 막고 반격한다
        self._workshop:damage_hp(math.max(1, math.floor(damage + 0.5)), "monster")
    end

    -- 매 틱 살아 있는 마물마다: 방벽에 닿았는가 · 붙어 있는 마물의 다음 타격
    function Combat:_wall_contact(monster, dt)
        if monster.sieging then
            if monster.x - monster.radius > WALL_X + SIEGE.release then         -- 넉백으로 밀려났다: 다시 걸어온다
                monster.sieging, monster.anchored = false, false
                return
            end
            monster.siege_timer = monster.siege_timer - dt
            if monster.siege_timer <= 0 then
                next_beat(monster, monster.siege_timer)
                self:_hit_wall(monster, SIEGE.damage_share)
            end
            return
        end
        if monster.x - monster.radius > WALL_X then
            return
        end
        if monster:is_boss() or monster:is_midboss() then                    -- 우두머리: 부딪히며 크게 치고 사라진다
            monster.dead = true
            self:_hit_wall(monster)
            return
        end
        monster.x = WALL_X + monster.radius
        monster.sieging, monster.anchored, monster.siege_beat = true, true, nil
        next_beat(monster, 0)
        self:_hit_wall(monster)
    end
end

return WallSiege

-- ui/EntityMotion.lua
-- 밤 전투 몬스터의 절차적 모션 (수치 data/animations.lua). 규칙과 무관한 연출이라 몬스터 좌표(시스템)는 바꾸지 않고,
-- 그릴 때 쓰는 포즈(dx, dy, rot, sx, sy, flash, glow, deform)만 계산한다.
--   보행     : ui/MotionGait — 실제로 움직인 거리로 걷는다(멈추면 다리도 멈춘다). light = 통통 튀는 보폭 + 전방 기울기 /
--             heavy = 한 걸음마다 내려앉는 스쿼시 + 발밑 먼지 / charge = 깊이 숙인 돌진 + 늘어남 / float = 부유 (float_cape 메시)
--   방벽 공격: 닿기 직전 windup 초 동안 제자리에서 몸을 뒤로 젖히며 붉은 기운을 모으고 → lunge 초 만에 방벽으로 돌진.
--             부딪힌 순간(combat:wall_hit) 사라지는 우두머리는 잔상(ghost)이 타격 스쿼시 → 뒤로 물러나며 사라지는 모습을 맡고,
--             방벽에 붙어 버티는 마물(systems/WallSiege)은 다음 타격 시각(siege_timer)에 맞춰 다시 젖히고 돌진한다
--   피격     : combat:damage_dealt → hit.flash 초 흰 점멸 + 공격한 칸에서 먼 쪽으로 밀렸다가 스프링으로 복원 (밀리는 동안 뒤로 젖혀진다)
--   처치     : combat:monster_killed → 사망 잔상(ghost kind "death") — 맞은 반대쪽으로 꺾이며 주저앉고 흐려진다 + 몸 색 잉크 조각
-- 발밑 먼지는 넘겨받은 ui/Effects 로 뿌린다.
-- 격자 스프라이트 시트(assets/anim — ui/SheetBodies)가 있으면 걷기 · 방벽 공격 · 피격 · 죽음 클립이 몸짓을 맡고(state.sheet,
-- 잔상 ghost.sheet), 그동안 코드 보행(튀어 오름 · 기울기 · 짓눌림)은 겹치지 않는다 — 위치(돌진 · 넉백)만 따른다.
-- 공방 문 앞의 주인공(ui/LaneHero — 동조 투사 · 근접 내려찍기 · 방어 포즈)도 여기서 만들고(hero) 같은 걸음으로 갱신한다.

local Class = require("lib.classic")
local EventBus = require("core.EventBus")
local Grid = require("systems.Grid")
local LaneHero = require("ui.LaneHero")
local MotionGait = require("ui.MotionGait")
local SheetBodies = require("ui.SheetBodies")
local ANIM = require("data.animations")
local LAYOUT = require("data.layout")

local EntityMotion = Class:extend()

local GAITS, WALL, HIT, DEATH = ANIM.gaits, ANIM.wall, ANIM.hit, ANIM.death
local WALL_X = LAYOUT.night.wall.x + LAYOUT.night.wall.w
local DUST = { { 0.42, 0.37, 0.33 }, { 0.3, 0.27, 0.25 } }

local function ease(t)
    t = math.max(0, math.min(1, t))
    return t * t * (3 - 2 * t)
end

function EntityMotion:new(fx, workshop)
    self._fx = fx
    self._workshop = workshop
    self._states = setmetatable({}, { __mode = "k" })
    self._ghosts = {}
    self._pose = {}
    self.wall_hit, self.wall_hit_y = 0, nil        -- 방벽 피격 직후 1 → 0 (ui/LaneScenery: 공방 건물 흔들림·붉은 번쩍임·결계 파동)
    self.hero = LaneHero(fx, workshop)              -- 공방 문 앞의 주인공 (ui/LaneView 가 그린다)
    local function on(event, handler)
        EventBus.subscribe(event, handler, { owner = self, priority = -100 })
    end
    on("combat:damage_dealt", function(p) self:_hit(p) end)
    on("combat:wall_hit", function(p) self:_wall_hit(p) end)
    on("combat:monster_killed", function(p) self:_killed(p) end)
    on("combat:bolt_hit", function(p)              -- 포격술사 균열탄: 몬스터 잔상 없이 공방 건물만 흔들린다
        self.wall_hit, self.wall_hit_y = 1, p.y
    end)
    EventBus.subscribe("phase:night_started", function()
        self._ghosts = {}
    end, { owner = self })
end

function EntityMotion:destroy()
    self.hero:destroy()
    EventBus.unsubscribe_owner(self)
end

function EntityMotion.gait_of(monster)
    return ANIM.monster_gaits[monster.art_id or monster.type_id] or "light"
end

function EntityMotion:state(monster)
    local state = self._states[monster]
    if state == nil then
        state = { push_x = 0, push_y = 0, vel_x = 0, vel_y = 0, flash = 0, phase = "walk", timer = 0, stride = 0, speed_ratio = 0 }
        self._states[monster] = state
    end
    return state
end

-- 피격: 흰 점멸 + 공격한 무기 칸에서 먼 쪽으로 넉백 (출처를 모르면 오른쪽)
function EntityMotion:_hit(p)
    local state = self:state(p.monster)
    state.flash = HIT.flash
    SheetBodies.hurt(state, p.monster, p.amount)                  -- 큰 피격이면 시트의 피격 클립 (시트가 있을 때만)
    local dx, dy = 1, 0
    local area, index = nil, nil
    if p.item ~= nil then
        area, index = self._workshop.inventory:locate(p.item)
    end
    if area == "grid" then
        local cx, cy = Grid.cell_center(index)
        local length = math.max(1, math.sqrt((p.x - cx) ^ 2 + (p.y - cy) ^ 2))
        dx, dy = (p.x - cx) / length, (p.y - cy) / length
    end
    state.vel_x, state.vel_y = state.vel_x + dx * HIT.impulse, state.vel_y + dy * HIT.impulse * 0.5
end

-- 방벽 타격: 사라지는 우두머리는 잔상이 돌진 끝 자세에서 스쿼시 → 물러나며 사라진다.
-- 방벽에 붙어 버티는 마물(systems/WallSiege)은 그대로 남아 다음 타격까지 다시 젖히고 돌진한다
function EntityMotion:_wall_hit(p)
    self.wall_hit, self.wall_hit_y = 1, p.y
    local monster = p.monster
    local state = self:state(monster)
    if not monster.dead then
        state.phase, state.timer = "walk", 0
        return
    end
    self._ghosts[#self._ghosts + 1] = {
        monster = monster, x = monster.x + (state.last_dx or 0), y = monster.y, t = 0, flip = state.flip,
    }
end

-- 처치: 사망 잔상 (방벽에 부딪혀 사라진 우두머리처럼 이미 잔상이 있으면 그대로) + 몸 색 잉크 조각
function EntityMotion:_killed(p)
    local monster = p.monster
    for _, ghost in ipairs(self._ghosts) do
        if ghost.monster == monster then
            return
        end
    end
    local state = self:state(monster)
    local clip = SheetBodies.die(monster)                         -- 죽음 클립이 있으면 그 길이만큼 (없으면 코드 잔상)
    self._ghosts[#self._ghosts + 1] = { kind = "death", monster = monster, x = monster.x + (state.last_dx or 0) + state.push_x,
        y = monster.y, t = 0, dir = state.vel_x < -20 and -1 or 1, sheet = clip, life = clip and clip:duration() }
    local color = monster.spec.color or { 0.5, 0.45, 0.4 }
    self._fx:burst(monster.x, monster.y, { count = DEATH.shards, colors = { color, { color[1] * 0.45, color[2] * 0.4, color[3] * 0.4 } },
        speed_min = 60, speed_max = 230, angle = -math.pi / 2, spread = math.pi * 0.9, gravity = 420, life_max = 0.6, size_max = 4 })
end

function EntityMotion:update(dt, combat)
    self.wall_hit = math.max(0, self.wall_hit - dt * 3)
    self.hero:update(dt)
    for _, monster in ipairs(combat.monsters) do
        local state = self:state(monster)
        state.flash = math.max(0, state.flash - dt)
        local ax = -HIT.stiffness * state.push_x - HIT.damping * state.vel_x     -- 넉백 스프링
        local ay = -HIT.stiffness * state.push_y - HIT.damping * state.vel_y
        state.vel_x, state.vel_y = state.vel_x + ax * dt, state.vel_y + ay * dt
        state.push_x, state.push_y = state.push_x + state.vel_x * dt, state.push_y + state.vel_y * dt
        local gait = EntityMotion.gait_of(monster)
        local footfall = MotionGait.advance(state, monster, gait, dt)
        local dust = GAITS[gait] and GAITS[gait].dust
        if footfall and dust ~= nil then                                -- 실제로 발을 디딘 순간 발밑 먼지
            self._fx:burst(monster.x, monster.y + monster.radius, { count = dust, colors = DUST,
                speed_min = 20, speed_max = 80, angle = -math.pi / 2, spread = 1.2, gravity = 140, life_max = 0.5 })
        end
        local speed = monster.speed * (monster.slow_factor or 1)
        local eta = monster.sieging and (monster.siege_timer or 0) or (monster.x - monster.radius - WALL_X) / math.max(1, speed)
        if state.phase == "walk" and eta <= WALL.windup + WALL.lunge then
            state.phase, state.timer, state.anchor_x = "windup", 0, monster.x
        elseif state.phase ~= "walk" then
            state.timer = state.timer + dt
            if state.phase == "windup" and state.timer >= WALL.windup then
                state.phase, state.timer = "lunge", 0
            end
        end
        if not monster.dead then
            SheetBodies.update_monster(state, monster, dt)          -- 시트 클립 (없으면 state.sheet = nil → 코드 모션)
        end
    end
    for i = #self._ghosts, 1, -1 do
        local ghost = self._ghosts[i]
        ghost.t = ghost.t + dt
        if ghost.sheet ~= nil then
            ghost.sheet:update(dt)
        end
        if ghost.t >= (ghost.kind == "death" and (ghost.life or DEATH.time) or WALL.impact + WALL.recover) then
            table.remove(self._ghosts, i)
        end
    end
end

-- 그릴 때 쓸 포즈 (같은 표를 다시 쓴다 — 바로 그려서 쓸 것)
function EntityMotion:pose(monster, time)
    local state = self:state(monster)
    local pose = self._pose
    local r = monster.radius
    local sheet = state.sheet                                  -- 시트로 그리면 몸짓은 클립이 맡고 위치(돌진 · 넉백)만 따른다
    local dy, rot, sx, sy = 0, 0, 1, 1
    if sheet == nil then
        dy, rot, sx, sy = MotionGait.pose(state, monster, EntityMotion.gait_of(monster), time)
        rot = rot + math.max(-0.35, math.min(0.35, state.vel_x * HIT.tilt))     -- 넉백으로 밀리는 동안 뒤로 젖혀진다
    end
    local body = sheet == nil and 1 or 0
    local dx = 0
    pose.glow_alpha = 0
    if state.phase == "windup" then                            -- 제자리에 멈춰 뒤로 젖히며 붉은 기운을 모은다
        local p = ease(state.timer / WALL.windup)
        dx = (state.anchor_x - monster.x) + WALL.lean_back * r * p
        rot = rot + WALL.lean_angle * p * body
        pose.glow_alpha = p
    elseif state.phase == "lunge" then                         -- 방벽으로 빠르게 돌진
        local p = math.min(1, state.timer / WALL.lunge)
        local from = (state.anchor_x - monster.x) + WALL.lean_back * r
        dx = from + (-WALL.overshoot * r - from) * p * p
        rot = rot + (WALL.lean_angle * (1 - p) - 0.15 * p) * body
        sx, sy = sx * (1 + 0.15 * p * body), sy * (1 - 0.08 * p * body)
        pose.glow_alpha = 1 - p * 0.5
    end
    pose.sheet = sheet
    state.last_dx = dx
    pose.dx, pose.dy = dx + state.push_x, dy + state.push_y
    pose.rot, pose.sx, pose.sy = rot, sx, sy
    pose.flash = state.flash > 0
    pose.glow_color = WALL.glow
    pose.deform = ANIM.monsters[monster.art_id or monster.type_id]
    pose.time = time + monster.anim * 0.37
    pose.alpha = 1
    return pose
end

function EntityMotion:ghosts()
    return self._ghosts
end

-- 잔상 포즈: 타격 스쿼시 → 뒤로 물러나며 옅어진다 (ghost.x 기준 상대 dx)
function EntityMotion:ghost_pose(ghost, time)
    local pose = self._pose
    local r = ghost.monster.radius
    pose.dy, pose.flash, pose.glow_color = 0, false, WALL.glow
    pose.deform = ANIM.monsters[ghost.monster.art_id or ghost.monster.type_id]
    pose.time = time
    pose.sheet = ghost.sheet or (ghost.kind ~= "death" and self:state(ghost.monster).sheet or nil)
    if ghost.sheet ~= nil then                                 -- 죽음 클립: 클립이 쓰러짐을 맡고, 마지막 30% 동안 흐려진다
        local p = ghost.t / ghost.life
        pose.dx, pose.rot, pose.sx, pose.sy = 0, 0, 1, 1
        pose.flash, pose.glow_alpha, pose.alpha = ghost.t < 0.05, 0, math.min(1, (1 - p) / 0.3)
        return pose
    end
    if ghost.kind == "death" then                              -- 처치: 꺾이며 주저앉고 흐려진다 (첫 순간 흰 점멸)
        local p = math.min(1, ghost.t / DEATH.time)
        local bend = 1 - (1 - p) * (1 - p)
        pose.dx, pose.dy, pose.rot = ghost.dir * r * 0.25 * bend, DEATH.sink * r * p * p, ghost.dir * DEATH.tilt * bend
        pose.sx, pose.sy = 1 + DEATH.squash * 0.5 * p, 1 - DEATH.squash * p
        pose.flash, pose.glow_alpha, pose.alpha = ghost.t < 0.05, 0, (1 - p) ^ 1.4
        return pose
    end
    if ghost.t < WALL.impact then
        local p = ghost.t / WALL.impact
        pose.dx, pose.rot, pose.sx, pose.sy = 0, -0.1, 1 - 0.22 * math.sin(p * math.pi), 1 + 0.16 * math.sin(p * math.pi)
        pose.glow_alpha, pose.alpha = 0.8, 1
    else
        local p = ease((ghost.t - WALL.impact) / WALL.recover)
        pose.dx, pose.rot, pose.sx, pose.sy = (WALL.overshoot + WALL.lean_back) * r * p, 0.1 * p, 1, 1
        pose.glow_alpha, pose.alpha = 0.5 * (1 - p), 1 - p
    end
    return pose
end

return EntityMotion

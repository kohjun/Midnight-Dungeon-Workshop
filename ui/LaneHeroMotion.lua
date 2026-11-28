-- ui/LaneHeroMotion.lua
-- 밤 레인 주인공의 몸놀림 (ui/LaneHero 가 소유 — 규칙 없음, 수치 data/animations.lua 의 hero.motion).
--   위치   : 보이는 x 는 실제 x(systems/LaneHeroAI)를 스프링으로 따라간다 — 출발 · 멈춤이 툭 끊기지 않는다(거리는 늘 1 걸음 안)
--   걸음   : 움직인 거리로 진행(stride) — 멈추면 다리도 멈추고 숨만 쉰다. 속도에 비례한 전방 기울기 · 발 디딤 짓눌림
--   돌아섬 : facing 이 바뀌면 turn 초 동안 옆으로 오므라들었다 펴진다 (뒤집기가 한 프레임에 툭 바뀌지 않게)
--   공격   : windup(다음 타격 직전 — HeroCombat:next_strike_in 이 windup 초 아래로 내려오면 몸을 뒤로 젖히며 망치를 당긴다) →
--            strike(combat:hero_strike — 앞으로 급가속해 내려찍는다) → recover(탄성 복귀, 한 번 지나쳤다 돌아온다)
--   pose() → { x, hop, tilt, sx, sy, dx, phase, sprite } (sprite = "idle" | "attack" 원화 포즈)

local Class = require("lib.classic")
local ANIM = require("data.animations")
local ART = require("data.art")

local LaneHeroMotion = Class:extend()

local M = ANIM.hero.motion
local HEIGHT = ART.hero.height
local TAU = math.pi * 2

function LaneHeroMotion:new()
    self._pose = {}
    self:reset()
end

function LaneHeroMotion:reset(x)
    self.x, self.vx, self.last_x = x, 0, x
    self.stride, self.speed, self.facing, self.turn = 0, 0, 1, 0
    self.phase, self.timer, self.windup = nil, 0, 0
end

-- 내려찍는 순간 (combat:hero_strike, 반격 제외)
function LaneHeroMotion:strike()
    self.phase, self.timer, self.windup = "strike", 0, 0
end

local function ease_out(t)
    return 1 - (1 - t) * (1 - t)
end

-- ai = systems/LaneHeroAI, hero = systems/HeroCombat (next_strike_in) — 없으면 제자리
function LaneHeroMotion:update(dt, ai, hero)
    if ai == nil then
        return
    end
    if self.x == nil then
        self:reset(ai.x)
    end
    local k = 1 - math.exp(-M.follow * dt)                         -- 보이는 위치: 실제 위치를 부드럽게 따라간다
    self.x = self.x + (ai.x - self.x) * k
    local moved = math.abs(ai.x - (self.last_x or ai.x))
    self.last_x = ai.x
    local speed = dt > 0 and moved / dt or 0
    self.speed = self.speed + (speed - self.speed) * math.min(1, dt * 10)
    self.stride = self.stride + moved / (M.stride * HEIGHT)
    if ai.facing ~= self.facing then
        self.facing, self.turn = ai.facing, M.turn
    end
    self.turn = math.max(0, self.turn - dt)
    if self.phase == "strike" or self.phase == "recover" then
        self.timer = self.timer + dt
        if self.phase == "strike" and self.timer >= M.strike then
            self.phase, self.timer = "recover", 0
        elseif self.phase == "recover" and self.timer >= M.recover then
            self.phase = nil
        end
    else
        local left = hero ~= nil and hero.next_strike_in ~= nil and hero:next_strike_in() or nil
        self.windup = (left ~= nil and left <= M.windup) and (1 - left / M.windup) or math.max(0, self.windup - dt * 6)
        self.phase = self.windup > 0.01 and "windup" or nil
    end
end

-- 달리기 · 걷기 속도 몫 (0 ~ 1)
function LaneHeroMotion:run_ratio(full_speed)
    return math.min(1, self.speed / math.max(1, full_speed))
end

-- 그릴 때의 몸 (같은 표를 다시 쓴다). full_speed = 달릴 때 px/초 (기울기 · 튀어 오름 기준)
function LaneHeroMotion:pose(full_speed, hop_height)
    local pose = self._pose
    local go = self:run_ratio(full_speed)
    local step = (1 - math.cos(self.stride * TAU)) * 0.5            -- 한 걸음마다 매끄럽게 튀어 오름 (발 디딤 0)
    pose.x, pose.phase, pose.sprite = self.x, self.phase, "idle"
    pose.hop = -step * hop_height * go
    pose.tilt = M.lean * go
    pose.sx, pose.sy, pose.dx = 1, 1 - (1 - step) ^ 6 * 0.04 * go, 0
    if self.turn > 0 then                                           -- 돌아서는 순간 옆으로 오므라든다
        pose.sx = 1 - M.pinch * math.sin(math.pi * self.turn / M.turn)
    end
    if self.phase == "windup" then                                  -- 뒤로 젖히며 망치를 당긴다
        local p = ease_out(self.windup)
        pose.dx, pose.tilt, pose.sy = -M.pull * p, pose.tilt - M.back * p, pose.sy - M.crouch * p
    elseif self.phase == "strike" then                              -- 앞으로 급가속해 내려찍는다
        local p = ease_out(math.min(1, self.timer / M.strike))
        pose.dx = -M.pull + (M.pull + M.lunge) * p
        pose.tilt, pose.sx = M.forward * p, pose.sx * (1 + M.stretch * p)
        pose.sprite = "attack"
    elseif self.phase == "recover" then                             -- 탄성 복귀: 한 번 지나쳤다 돌아온다
        local p = math.min(1, self.timer / M.recover)
        local spring = math.cos(p * math.pi * 1.5) * (1 - p) ^ 2
        pose.dx = M.lunge * spring * (spring > 0 and 1 or M.bounce)
        pose.tilt = M.forward * spring
        pose.sprite = p < 0.5 and "attack" or "idle"
    end
    return pose
end

return LaneHeroMotion

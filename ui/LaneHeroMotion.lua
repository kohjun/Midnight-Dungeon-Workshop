-- ui/LaneHeroMotion.lua
-- 밤 레인 주인공의 몸놀림 (ui/LaneHero 가 소유 — 규칙 없음, 수치 data/animations.lua 의 hero.motion).
--   위치   : 돌길 위에서 실제 x(systems/LaneHeroAI)와 다음 타격 대상의 깊이를 따라간다.
--   걸음   : 움직인 거리로 진행(stride) — 멈추면 다리도 멈추고 숨만 쉰다. 속도에 비례한 전방 기울기 · 발 디딤 짓눌림
--   돌아섬 : facing 이 바뀌면 turn 초 동안 옆으로 오므라들었다 펴진다 (뒤집기가 한 프레임에 툭 바뀌지 않게)
--   공격   : windup(다음 타격 직전 — HeroCombat:next_strike_in 이 windup 초 아래로 내려오면 몸을 뒤로 젖히며 망치를 당긴다) →
--            strike(combat:hero_strike — 이미 접촉한 자세) → recover(탄성 복귀, 한 번 지나쳤다 돌아온다)
--   pose() → { x, hop, tilt, sx, sy, dx, phase, sprite } (sprite = "idle" | "attack" 원화 포즈)

local Class = require("lib.classic")
local ANIM = require("data.animations")
local ART = require("data.art")
local LaneDepth = require("ui.LaneDepth")

local LaneHeroMotion = Class:extend()

local M = ANIM.hero.motion
local HEIGHT = ART.hero.height
local TAU = math.pi * 2

function LaneHeroMotion:new()
    self._pose = {}
    self:reset()
end

function LaneHeroMotion:reset(x)
    self.x, self.ground_y, self.aim_y = x, ART.hero.ground_y, ART.hero.ground_y
    self.target_x, self.target_y = nil, nil
    self.stride, self.speed, self.facing, self.turn = 0, 0, 1, 0
    self.phase, self.timer, self.windup = nil, 0, 0
end

-- 내려찍는 순간 (combat:hero_strike, 반격 제외)
function LaneHeroMotion:strike(x, y, facing)
    self.phase, self.timer, self.windup = "strike", 0, 0
    self.target_x, self.target_y = x, y
    self.facing, self.turn = facing or self.facing, 0
end

local function ease_out(t)
    return 1 - (1 - t) * (1 - t)
end

-- ai = systems/LaneHeroAI, hero = systems/HeroCombat (next_strike_in) — 없으면 제자리
function LaneHeroMotion:update(dt, ai, hero)
    if ai == nil then
        return
    end
    self.x = self.x or ai.x
    local old_x, old_y = self.x, self.ground_y
    local k = 1 - math.exp(-M.follow * dt)                         -- 보이는 위치: 실제 위치를 부드럽게 따라간다
    self.x = self.x + (ai.x - self.x) * k
    local left, target
    if self.phase ~= "strike" and self.phase ~= "recover" then
        if hero ~= nil and hero.next_strike_in ~= nil then
            left, target = hero:next_strike_in(M.windup + M.recover)
        end
        self.target_x = target and target.x
        self.target_y = target and target.y + LaneDepth.offset(target)
    end
    -- 1차원 판정은 그대로 두고, 화면에서만 타점 높이만큼 아래로 발을 맞춘다.
    local goal_y = self.target_y and self.target_y + HEIGHT * 0.4 or (ai.moving and ART.hero.ground_y or self.ground_y)
    self.aim_y = self.aim_y + (goal_y - self.aim_y) * k
    self.ground_y = self.ground_y + (self.aim_y - self.ground_y) * k
    local moved = math.sqrt((self.x - old_x) ^ 2 + (self.ground_y - old_y) ^ 2)
    local speed = dt > 0 and moved / dt or 0
    self.speed = self.speed + (speed - self.speed) * math.min(1, dt * 10)
    self.stride = self.stride + moved / (M.stride * HEIGHT)
    if ai.facing ~= self.facing and self.phase ~= "strike" and self.phase ~= "recover" then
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
        self.windup = left ~= nil and math.max(0, math.min(1, 1 - left / M.windup)) or 0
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
    pose.stride, pose.go, pose.windup = self.stride, go, self.windup
    pose.contact, pose.recover = 0, 0
    pose.hop = -step * hop_height * go
    pose.tilt = M.lean * go
    pose.sx, pose.sy, pose.dx = 1, 1 - (1 - step) ^ 6 * 0.04 * go, 0
    if self.turn > 0 then                                           -- 돌아서는 순간 옆으로 오므라든다
        pose.sx = 1 - M.pinch * math.sin(math.pi * self.turn / M.turn)
    end
    if self.phase == "windup" then                                  -- 뒤로 젖히며 망치를 당긴다
        -- 30fps에서도 휘두르는 중간 자세가 보이게 한다. 접촉 직전에 감속한다.
        local swing = math.min(1, M.strike * 1.35 / M.windup)
        local u = math.max(0, 1 - (1 - self.windup) / swing)
        local p = u * u * (3 - 2 * u)
        local pull = ease_out(self.windup) * (1 - p)
        pose.contact = p
        pose.dx = -M.pull * pull + M.lunge * p
        pose.tilt = pose.tilt * (1 - p) - M.back * pull + M.forward * p
        pose.sx, pose.sy = pose.sx * (1 + M.stretch * p), pose.sy - M.crouch * pull
    elseif self.phase == "strike" then                              -- 피해와 같은 틱부터 접촉 자세를 유지
        pose.contact, pose.dx, pose.tilt = 1, M.lunge, M.forward
        pose.sx = 1 + M.stretch * (1 - self.timer / M.strike)
        pose.sprite = "attack"
    elseif self.phase == "recover" then                             -- 탄성 복귀: 한 번 지나쳤다 돌아온다
        local p = math.min(1, self.timer / M.recover)
        pose.recover = p
        pose.contact = 1 - p * p * (3 - 2 * p)
        local spring = math.cos(p * math.pi * 1.5) * (1 - p) ^ 2
        pose.dx = M.lunge * spring * (spring > 0 and 1 or M.bounce)
        pose.tilt = M.forward * spring
        pose.sprite = p < 0.5 and "attack" or "idle"
    end
    pose.attack = pose.contact
    return pose
end

return LaneHeroMotion

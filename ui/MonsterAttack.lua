-- 접근 중에는 남은 거리, 붙은 뒤에는 실제 공성 타이머에서 예비 동작과 타격 자세를 역산한다.
local ATTACKS = require("data.monster_attacks")
local WALL = require("data.animations").wall
local NIGHT = require("data.layout").night
local WALL_X = NIGHT.wall.x + NIGHT.wall.w
local LG = love.graphics
local MonsterAttack = {}

local function ease(t)
    t = math.max(0, math.min(1, t))
    return t * t * (3 - 2 * t)
end

function MonsterAttack.hit(state, monster)
    state.just_hit = true
    state.phase, state.timer, state.attack_eta = "walk", 0, nil
    state.follow_through = (ATTACKS[monster.type_id] or WALL).recover
end

function MonsterAttack.update(state, monster, dt)
    local spec = ATTACKS[monster.type_id] or WALL
    local speed = monster.speed * (monster.slow_factor or 1)
    if (monster.boost_time or 0) > 0 then speed = speed * monster.boost_mult end
    local eta = monster.siege_timer or 0
    if not monster.sieging then
        local stopped = monster.anchored or (monster.stagger_time or 0) > 0 or speed <= 0
        eta = stopped and math.huge or (monster.x - monster.radius - WALL_X) / speed
    end
    state.follow_through = math.max(0, (state.follow_through or 0) - dt)
    if eta > spec.windup + spec.lunge or state.follow_through > 0 then
        state.phase, state.timer, state.attack_eta = "walk", 0, nil
        return
    end
    if state.phase == "walk" then state.anchor_x = monster.x end
    state.attack_eta = math.max(0, eta)
    if eta > spec.lunge then
        state.phase, state.timer = "windup", spec.windup + spec.lunge - eta
    else
        state.phase, state.timer = "lunge", spec.lunge - state.attack_eta
    end
end

-- 슬라임은 몸 전체가 뛰고, 나머지는 지면을 디딘 채 상체와 팔로 친다.
local function jelly(pose, r, load, flight, impact)
    local air = 4 * flight * (1 - flight)
    local squash = 0.36 * load + 0.39 * impact - 0.19 * air
    pose.dy = pose.dy - r * 1.55 * air
    pose.sx, pose.sy = 1 + squash * 0.88, 1 - squash
    pose.shadow_scale = 1 - air * 0.47
end

function MonsterAttack.pose(pose, state, monster)
    local spec = ATTACKS[monster.type_id]
    local timing = spec or WALL
    local r = monster.radius
    local recover = (state.follow_through or 0) / timing.recover
    local windup = state.phase == "windup"
    local lunge = state.phase == "lunge"
    local load, strike, impact = 0, 0, ease(recover)
    local travel = 0
    pose.glow_color, pose.glow_alpha = timing.color or WALL.glow, 0
    pose.attack_cue, pose.impact = nil, 0
    if windup or lunge then
        local p = windup and ease(state.timer / timing.windup) or 1
        travel = lunge and state.timer / timing.lunge or 0
        strike = monster.type_id == "slime" and travel or travel * travel
        load = p * (1 - strike)
        pose.glow_alpha = p * (1 - strike * 0.5)
        -- 접근 중에도 조금씩 전진한다. 기울기만큼 물러났다가 타격 순간 판정선에 닿는다.
        local anchor = math.max(0, state.anchor_x - monster.x)
        pose.dx = pose.dx + anchor * (spec and 0.38 or 1) * (1 - strike)
        if spec then pose.attack_cue = p * (1 - travel) end
    elseif recover > 0 and spec then
        pose.impact = recover
    end
    local hit = strike + (spec and impact or 0)
    pose.dx = pose.dx + r * ((timing.pull or WALL.lean_back) * load - (timing.reach or WALL.overshoot) * hit)
    pose.swing = (strike + impact - load) * (timing.arm or 1)
    if pose.sheet then return end
    pose.rot = pose.rot + (timing.back or WALL.lean_angle) * load - (timing.lean or 0.15) * hit
    if monster.type_id == "slime" then
        if windup or lunge or recover > 0 then
            -- 걷는 도중 압축을 시작해도 이전 점프가 갑자기 사라지지 않는다.
            local blend = windup and ease(state.timer / 0.12) or 1
            pose.dy = state.push_y + (pose.dy - state.push_y) * (1 - blend)
            jelly(pose, r, load * (1 - ease(travel * 5)), travel, impact)
        end
    else
        local heave = monster.type_id == "ogre" and 0.11 * load or 0
        pose.sx = pose.sx * (1 + hit * 0.13 - heave * 0.5)
        pose.sy = pose.sy * (1 - hit * 0.10 + heave)
    end
end

-- 고블린은 짧은 두 줄, 오우거는 내려찍을 지점의 수축 고리, 슬라임은 포물선으로 예고한다.
function MonsterAttack.draw(monster, x, y, r, pose)
    if not pose or not (pose.attack_cue or (pose.impact or 0) > 0) then return end
    local id = monster.type_id
    local cue, impact = pose.attack_cue or 0, pose.impact
    local c = pose.glow_color
    local floor = y + r * 0.95
    LG.push("all")
    LG.setLineWidth(2)
    LG.setColor(c[1], c[2], c[3], 0.88 * (cue + impact))
    if id == "ogre" then
        local w = r * (impact > 0 and 2.0 - 1.6 * impact or 1.35 - 0.88 * cue)
        LG.ellipse("line", WALL_X, floor, w, w * 0.33, 32)
        LG.setColor(1, 0.85, 0.48, 0.85 * (cue + impact))
        LG.ellipse("line", WALL_X, floor, w * 0.73, w * 0.24, 28)
    elseif id == "slime" then
        for i = 1, 5 do
            local p = i / 6
            local dx = impact > 0 and (1 - impact) * (p - 0.5) * 3 * r or (x - WALL_X) * (1 - p)
            local dy = impact > 0 and impact * (1 - impact) * 5 * r or r * (1 + 6 * p * (1 - p))
            LG.circle("fill", WALL_X + dx, floor - dy, 1.3 + p * 1.4, 9)
        end
    else
        local end_x = WALL_X + (impact > 0 and -0.22 or 0.12) * r
        local length = r * (impact > 0 and 1.25 or 0.38 + cue * 0.38)
        for i = 0, 1 do
            local top = y + r * (i * 0.36 - 0.1)
            LG.line(end_x + length, top - length * 0.55, end_x, top)
        end
    end
    LG.pop()
end

return MonsterAttack

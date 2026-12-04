-- 밤 레인의 원화 위에 발 · 무릎 · 상체 · 손의 영향도를 한 번 계산한다.
-- 같은 메시를 본체, 피격 실루엣, 등급 윤곽선에 재사용한다.
local RIGS = require("data.monster_rigs")
local MeshDeformer = require("ui.MeshDeformer")

local MonsterRig = {}
local LG = love.graphics
local TAU = math.pi * 2
local cache = setmetatable({}, { __mode = "k" })
local weights = {}

local function smooth(x)
    local t = math.max(0, math.min(1, x))
    return t * t * (3 - 2 * t)
end

local function influence(spec, u, v)
    if spec.jelly then
        return { u = u, v = v }
    end
    local leg = smooth((v - spec.hip) / (0.92 - spec.hip))
    local right = smooth((u - spec.split + 0.20) / 0.40)
    local arm, tool = 0, 0
    if spec.shoulder then
        local s = spec.shoulder
        arm = smooth(1 - ((u - s[1]) / s[3]) ^ 2 - ((v - s[2]) / s[4]) ^ 2)
    end
    if spec.grip then
        local grip, tip = spec.grip, spec.tip
        local x, y = tip[1] - grip[1], tip[2] - grip[2]
        local along = ((u - grip[1]) * x + (v - grip[2]) * y) / (x * x + y * y)
        local distance = math.abs((u - grip[1]) * y - (v - grip[2]) * x) / math.sqrt(x * x + y * y)
        tool = smooth(along * 1.8) * smooth((0.36 - distance) / 0.22)
    end
    return { u = u, v = v, leg = leg * (1 - tool), right = right, arm = arm, tool = tool,
        knee = 4 * leg * (1 - leg) * (1 - tool), torso = 1 - leg }
end

-- 지지하는 반주기는 발이 이동 거리만큼 뒤로 간다. 회수할 때만 무릎과 발끝을 든다.
local function foot(phase)
    if phase < 0.5 then
        return 1 - phase * 4, 0
    end
    local t = (phase - 0.5) * 2
    return 2 * smooth(t) - 1, math.sin(t * math.pi) ^ 2
end

local function walk(entry, spec, pose, flip, size)
    local phase, moving = pose.cycle, pose.moving
    local left, lift_l = foot(phase)
    local right, lift_r = foot((phase + 0.5) % 1)
    local swing = (left - right) * 0.5 * moving
    local stride = -flip * pose.stride_px / (4 * size) * moving
    local lift = spec.toe * moving
    local arm = 0.075 * swing + 0.095 * pose.swing
    local angle = 0
    if spec.grip then
        angle = spec.tip[1] > spec.grip[1] and arm or -arm
    end
    local sine, cosine = math.sin(angle), math.cos(angle) - 1
    local w, h = entry.w, entry.h
    local grip_x = spec.grip and spec.grip[1] or 0
    local grip_y = spec.grip and spec.grip[2] or 0
    local rise = (pose.lift / size) + math.sin(pose.time * 2.8) * 0.012 * h
    local lean = -flip * (pose.swing * 0.075 - pose.recoil * 0.060) * w
    local angle_body = flip * pose.rot
    local body_sine, body_cosine = math.sin(angle_body), math.cos(angle_body) - 1
    for i, p in ipairs(entry.weights) do
        local vert = entry.verts[i]
        local x, y = (p.u - grip_x) * w, (p.v - grip_y) * h
        local foot_x = left + (right - left) * p.right
        local foot_y = lift_l + (lift_r - lift_l) * p.right
        local dx = foot_x * stride * p.leg - flip * foot_y * lift * p.knee * 0.55
        local dy = -foot_y * lift * h * (p.leg + p.knee * 0.5)
        -- 상체만 몸을 앞으로 숙인다. 접지한 양발을 통째로 돌리면 한 발이 땅에 파묻힌다.
        local local_x, local_y = (p.u - 0.5) * w, (p.v - spec.hip) * h
        dx = dx + (body_cosine * local_x - body_sine * local_y) * p.torso
        dy = dy + (body_sine * local_x + body_cosine * local_y) * p.torso
        dx = dx + lean * (1 - p.v) + flip * swing * p.arm * 0.045
        dy = dy + rise * p.torso - arm * p.arm * 0.25
        vert[1] = (p.u - 0.5) * w + dx + (x * cosine - y * sine) * p.tool
        vert[2] = (p.v - 0.5) * h + dy + (y * cosine + x * sine) * p.tool
    end
end

local function jelly(entry, pose)
    local phase = pose.cycle * TAU
    local wave = math.sin(phase) * pose.moving
    for i, p in ipairs(entry.weights) do
        local height = 1 - p.v
        local drag = math.sin(phase - height * 1.6) * pose.moving
        local ripple = math.sin(pose.time * 4 + p.u * 5) * 0.032
        local vert = entry.verts[i]
        vert[1] = (p.u - 0.5) * entry.w + (drag * 0.068 - pose.swing * 0.12) * height
        vert[2] = ((p.v - 0.5) + height * (wave * 0.08 + ripple + pose.recoil * 0.17)) * entry.h
    end
end

function MonsterRig.prepare(image, monster, pose, flip, size)
    local spec = pose.rig
    if not spec or not MeshDeformer.available() then
        return nil
    end
    local entry = cache[monster]
    if not entry or entry.image ~= image then
        entry = MeshDeformer.build_grid(image, 14, 14)
        if not entry then return nil end
        if not weights[spec] then
            local map = {}
            for i, vertex in ipairs(entry.verts) do
                map[i] = influence(spec, vertex[3], vertex[4])
            end
            weights[spec] = map
        end
        entry.weights = weights[spec]
        cache[monster] = entry
    end
    if spec.jelly then
        jelly(entry, pose)
    else
        walk(entry, spec, pose, flip, size)
    end
    entry.mesh:setVertices(entry.verts)
    return entry.mesh, entry.h
end

-- 발을 기준점으로 그리는 동안 걸음의 높이 변화는 상체에만 전달한다.
function MonsterRig.pose(pose, state, monster)
    local spec = RIGS[monster.art_id or monster.type_id]
    pose.rig, pose.shadow_scale = spec, 1
    if not spec then return end
    pose.cycle = state.stride % 1
    pose.moving = math.min(1, state.speed_ratio)
    pose.stride_px = spec.stride * monster.radius
    pose.recoil = math.min(1, math.abs(state.vel_x) / 220)
    pose.lift = pose.dy - state.push_y
    if spec.jelly then
        local takeoff = smooth((pose.cycle - 0.12) / 0.2)
        local landing = smooth((0.90 - pose.cycle) / 0.22)
        local jump = takeoff * landing * math.sin(pose.cycle * math.pi) * pose.moving
        local squash = (1 - takeoff * landing) * pose.moving
        pose.dy = state.push_y - jump * monster.radius * 0.63
        pose.sx = 1 + 0.20 * squash - 0.11 * jump
        pose.sy = 1 - 0.24 * squash + 0.19 * jump
        pose.shadow_scale = 1 - jump * 0.32
    end
end

return MonsterRig

-- 기존 원화를 관절별 텍스처 메시로 그린다. 시트가 없는 일반 밤 전용.
local Rig = require("data.hero_rig")
local Motion = require("data.animations").hero.motion
local LG = love.graphics
local HeroRig = {}
local cache

local function piece(image, polygon)
    local vertices = {}
    for _, triangle in ipairs(love.math.triangulate(polygon)) do
        for i = 1, 6, 2 do
            local x, y = triangle[i], triangle[i + 1]
            vertices[#vertices + 1] = { x, y, x / Rig.width, y / Rig.height }
        end
    end
    local mesh = LG.newMesh(vertices, "triangles", "static")
    mesh:setTexture(image)
    return mesh
end

local function parts(image)
    if cache and cache.image == image then return cache end
    local result = { image = image }
    for _, name in ipairs({ "chest", "coat", "upper", "lower", "tool" }) do
        result[name] = piece(image, Rig[name])
    end
    for i, leg in ipairs(Rig.legs) do
        result[i] = { thigh = piece(image, leg.thigh), boot = piece(image, leg.boot), shoe = piece(image, leg.shoe) }
    end
    cache = result
    return result
end

-- 두 관절 사이만 길이를 보정한다. 횡방향은 그대로 두어 발·무릎 두께가 유지된다.
local function bone(mesh, start, finish, x, y, tx, ty)
    local dx, dy = finish[1] - start[1], finish[2] - start[2]
    local vx, vy = tx - x, ty - y
    LG.push()
    LG.translate(x, y)
    LG.rotate(math.atan2(vy, vx))
    LG.scale(math.sqrt((vx * vx + vy * vy) / (dx * dx + dy * dy)), 1)
    LG.rotate(-math.atan2(dy, dx))
    LG.draw(mesh, -start[1], -start[2])
    LG.pop()
end

local function leg(parts, i, m, scale)
    local spec = Rig.legs[i]
    local hip, knee, foot = spec.hip, spec.knee, spec.foot
    local phase = (m.stride + i - 1) % 2
    local swing = math.max(0, phase - 1)
    local lift = math.sin(math.pi * swing)
    local travel = phase < 1 and 0.5 - phase or swing * swing * (3 - 2 * swing) - 0.5
    local stride = (m.step_length or Motion.stride) * (Rig.baseline - 8)
    local go = m.go * (1 - m.contact)
    local center = Rig.width / 2
    local fx = foot[1] + (center + travel * stride - foot[1]) * go
    local fy = foot[2] - (m.running and 85 or 54) * lift * go - m.hop / scale
    local path = m.feet and m.feet[i]
    if path then
        fx, fy = center + path[1], foot[2] - path[2] - m.hop / scale
    end
    -- 몸의 전진·기울기를 역변환해 디딘 발이 바닥에 남게 한다.
    local dx, dy = fx - center, fy - Rig.baseline
    local c, s = math.cos(m.tilt), math.sin(m.tilt)
    fx = center + (dx * c + dy * s) / math.max(0.7, m.sx) - m.dx / scale
    fy = Rig.baseline + (dy * c - dx * s) / m.sy
    local kx = knee[1] + (fx - foot[1]) * 0.53 + (path and path[3] or go * lift * 46)
    local ky = knee[2] + (fy - foot[2]) * 0.48
    local angle = -m.tilt + (path and path[4] or 0.26 * go * lift)
    local ox, oy = spec.ankle[1] - foot[1], spec.ankle[2] - foot[2]
    local ax = fx + ox * math.cos(angle) - oy * math.sin(angle)
    local ay = fy + ox * math.sin(angle) + oy * math.cos(angle)
    bone(parts.boot, knee, spec.ankle, kx, ky, ax, ay)
    LG.draw(parts.shoe, fx, fy, angle, 1, 1, foot[1], foot[2])
    bone(parts.thigh, hip, knee, hip[1], hip[2], kx, ky)
end

local function rotate(point, pivot, angle)
    local x, y = point[1] - pivot[1], point[2] - pivot[2]
    return x * math.cos(angle) - y * math.sin(angle), x * math.sin(angle) + y * math.cos(angle)
end

-- 손과 망치는 별도 축을 쓴다. 어깨에서 올라간 팔을 따라 손목이 늦게 풀린다.
local function swing(parts, m, scale)
    local shoulder, elbow, hand = Rig.shoulder, Rig.elbow, Rig.hand
    local step = math.sin(m.stride * math.pi) * m.go
    local pull = math.sin(math.min(1, m.windup * 1.35) * math.pi / 2)
    local finish = m.contact
    pull = pull * (1 - finish)
    local upper = step * 0.24 - pull * 0.84 - finish * 1.04
    local lower = step * 0.16 - pull * 2.32 - finish * 0.27
    if m.arm then upper, lower = m.arm[1], m.arm[2] end
    local ex, ey = rotate(elbow, shoulder, upper)
    ex, ey = shoulder[1] + ex, shoulder[2] + ey
    local hx, hy = rotate(hand, elbow, lower)
    hx, hy = ex + hx, ey + hy
    local angle = -pull * 1.98 + step * 0.10
    if m.arm then
        angle = m.arm[3]
    elseif finish > 0 then
        local dx, dy = (m.target_dx or 45) + m.dx, m.target_dy or -45
        local c, s = math.cos(m.tilt), math.sin(m.tilt)
        local tx = Rig.width / 2 + ((dx * c + dy * s) / math.max(0.7, m.sx) - m.dx) / scale
        local ty = Rig.baseline + (dy * c - dx * s) / (m.sy * scale)
        local aim = math.atan2(ty - hy, math.max(1, tx - hx)) + 0.166
        angle = angle + math.min(1.38, math.max(-0.2, aim)) * finish
    end
    LG.draw(parts.upper, shoulder[1], shoulder[2], upper, 1, 1, shoulder[1], shoulder[2])
    LG.draw(parts.lower, ex, ey, lower, 1, 1, elbow[1], elbow[2])
    LG.draw(parts.tool, hx, hy, angle, 1, 1, hand[1], hand[2])
    local ax, ay = rotate(Rig.head, hand, angle)
    return hx + ax, hy + ay
end

function HeroRig.draw(image, x, ground, height, m, time, alpha)
    local scale = height / (2 * Rig.baseline - Rig.height)
    local body = parts(image)
    LG.push()
    LG.translate(x, ground)
    LG.scale(scale, scale)
    LG.translate(-Rig.width / 2, -Rig.baseline)
    LG.setColor(1, 1, 1, alpha)
    leg(body[2], 2, m, scale)
    leg(body[1], 1, m, scale)
    -- 손이 가리던 허리 뒤쪽: 앞치마와 가죽띠를 이어 빈 곳을 막는다.
    LG.setColor(0.085, 0.055, 0.041, alpha)
    LG.polygon("fill", 79, 146, 235, 162, 298, 343, 263, 395, 76, 383)
    LG.setColor(0.75, 0.72, 0.68, alpha)
    LG.draw(body.coat, 164, 257, 0, 0.84, 0.77, 190, 330)
    LG.setColor(1, 1, 1, alpha)
    LG.draw(body.coat, 190, 330, m.coat or 0.07 * m.go * math.sin(m.stride * math.pi - 0.45), 1, 1, 190, 330)
    LG.draw(body.chest, 190, 270 + (m.breath or -3 * math.sin(time * 1.7)), m.twist or 0, 1, 1, 190, 270)
    local ax, ay = swing(body, m, scale)
    LG.pop()
    return x + (ax - Rig.width / 2) * scale, ground + (ay - Rig.baseline) * scale
end

return HeroRig

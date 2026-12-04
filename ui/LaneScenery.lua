-- ui/LaneScenery.lua
-- 밤 전투 레인의 원화 무대 (ui/LaneView 가 부른다, 규칙 계산 없음). 원화가 없으면 false 를 돌려 LaneView 의 코드 배경으로 폴백.
--   background : assets/backgrounds/night_lane.png 를 비율 그대로 data/art.lua 의 night_lane.scale 배로 그리고,
--                원본 돌길 윗선(road_src_y)을 화면 road_y(몬스터 보행 띠 LAYOUT.night.field 바로 위)에 맞춘다. 가로는 anchor_x 기준 자르기
--   workshop   : 왼쪽 끝 building_workshop — 오른쪽 벽면(face_x)이 방벽 충돌선(LAYOUT.night.wall 오른쪽)에 닿게 돌길 위에 세우고 접지 그림자.
--                방벽 피격(ui/EntityMotion 의 wall_hit)이면 짧게 흔들리며 붉게 번쩍인다
--   ward       : 방벽 충돌선 앞의 옅은 푸른 결계 막 — 피격 순간 파동이 퍼진다 (몬스터 위에 그린다)
--   portal     : 오른쪽 끝 building_portal — 아치 안쪽 중심(arch)이 LAYOUT.night.portal.x · 보행 띠 가운데(= 몬스터 스폰 지점)에 온다.
--                보라 마나 소용돌이·불티(AmbientEffects.draw_vortex)도 그 아치 중심에 정렬한다

local Draw = require("ui.Draw")
local SpriteBank = require("ui.SpriteBank")
local RoomBackdrop = require("ui.RoomBackdrop")
local AmbientEffects = require("ui.AmbientEffects")
local ParticleBrushes = require("ui.ParticleBrushes")
local LaneDepth = require("ui.LaneDepth")
local STYLES = require("data.attacks").styles
local ART = require("data.art")
local LAYOUT = require("data.layout")

local LaneScenery = {}

local LG = love.graphics
local NIGHT = LAYOUT.night
local WALL_X = NIGHT.wall.x + NIGHT.wall.w
local PORTAL_GLOW = { 0.72, 0.3, 0.95 }
local WARD = { 0.45, 0.78, 1.0 }
local HEARTH = { 1, 0.48, 0.13 }
local MOON = { 0.37, 0.55, 0.91 }
local SEAM = 10             -- 이어 붙인 돌길 이음매를 덮는 그늘 띠 높이

local C = require("data.ui").color
local STAR_COUNT = 70
local HILLS = { 0.0, 0.42, 0.12, 0.55, 0.26, 0.38, 0.4, 0.6, 0.55, 0.36, 0.7, 0.5, 0.86, 0.34, 1.0, 0.48 }
local _fill = nil           -- 이어 붙일 돌길 조각 { quad, height }

local function shadow(cx, y, w)
    LG.setColor(0, 0, 0, 0.5)
    LG.ellipse("fill", cx, y, w * 0.5, 9, 32)
    LG.setColor(0, 0, 0, 0.25)
    LG.ellipse("fill", cx, y, w * 0.62, 14, 32)
end

-- 바닥 빛과 그림자는 같은 캐시 텍스처를 길게 눕혀 쓴다. 발 바로 아래의 진한 부분은 항상 접지점에 고정한다.
local function pool(x, y, rx, ry, color, alpha)
    Draw.set_color(color, alpha)
    local brush = ParticleBrushes.get("glow")
    if brush then
        local half = ParticleBrushes.size() * 0.5
        LG.draw(brush, x, y, 0, rx / half, ry / half, half, half)
    else
        LG.setColor(color[1], color[2], color[3], alpha * 0.48)
        LG.ellipse("fill", x, y, rx * 0.54, ry * 0.54, 20)
    end
end

local SHADE = { 0.012, 0.009, 0.025 }
function LaneScenery.contact_shadow(x, y, width, weight)
    local side = math.max(-1, math.min(1, (NIGHT.portal.x + WALL_X - 2 * x) / (NIGHT.portal.x - WALL_X)))
    local spread = width * weight
    pool(x + side * width * 0.56, y + width * 0.09, spread * 1.95, spread * 0.46, SHADE, 0.42 * weight)
    pool(x, y, spread * 1.22, spread * 0.26, SHADE, 0.83 * weight)
end

-- 공방과 포탈에서 서로 다른 빛이 돌길에 번진다. 전투 중에는 가장 최근의 광선과 투사체 몇 발만 더한다.
function LaneScenery.draw_lights(combat, time, hit)
    local field, portal = NIGHT.field, NIGHT.portal
    local center = field.y + field.h * 0.5
    local flicker = 0.014 * math.sin(time * 7) + 0.009 * math.sin(time * 15)
    LG.setBlendMode("add")
    pool((WALL_X + portal.x) * 0.5, center, 570, 258, MOON, 0.085)
    pool(WALL_X + 9, ART.buildings.workshop.ground_y, 255, 118, HEARTH, 0.25 + flicker)
    pool(portal.x, center + portal.size * 0.34, 239, 96, PORTAL_GLOW, 0.2 + 0.035 * math.sin(time * 3))
    if hit > 0 then pool(WALL_X, center, 147, 190, WARD, hit * 0.22) end
    for i = #combat.beams, math.max(1, #combat.beams - 2), -1 do
        local beam = combat.beams[i]
        pool(beam.x2, beam.y2 + 20, 96, 58, beam.color or MOON, 0.16 * beam.life / beam.max_life)
    end
    local count = 0
    for i = #combat.projectiles, 1, -1 do
        local shot = combat.projectiles[i]
        if shot.x >= NIGHT.lane.x and shot.y > NIGHT.horizon_y - 35 then
            local proto = shot.item.proto
            local style = proto.attack_style or proto.damage_type
            if style == "fire" or style == "frost" then
                local color = style == "fire" and STYLES.fire.colors[1] or STYLES.frost.color
                pool(shot.x, LaneDepth.shot_y(shot) + 26, 85, 39, color, 0.19)
                count = count + 1
                if count >= 5 then break end
            end
        end
    end
    LG.setBlendMode("alpha")
    LG.setColor(1, 1, 1, 1)
end

local function draw_sky(lane, time)
    local horizon = NIGHT.horizon_y
    for i = 0, 11 do
        Draw.set_color(Draw.lerp_color(C.night_sky, { 0.13, 0.08, 0.2 }, i / 11))
        LG.rectangle("fill", lane.x, lane.y + i * (horizon - lane.y) / 12, lane.w, (horizon - lane.y) / 12 + 1)
    end
    for i = 1, STAR_COUNT do
        Draw.set_color({ 1, 1, 1 }, 0.2 + 0.25 * math.sin(time * 2 + i))
        LG.circle("fill", lane.x + (i * 97) % lane.w, lane.y + (i * 53) % (horizon - lane.y - 30), 1.3, 6)
    end
    local mx, my = lane.x + lane.w * 0.62, lane.y + 70
    Draw.glow(mx, my, 90, { 0.95, 0.93, 0.8 }, 0.35)
    Draw.set_color({ 0.95, 0.93, 0.8 })
    LG.circle("fill", mx, my, 30, 32)
    Draw.set_color({ 0.05, 0.04, 0.09 })                 -- 먼 산 실루엣
    local points = {}
    for i = 1, #HILLS, 2 do
        points[#points + 1] = lane.x + HILLS[i] * lane.w
        points[#points + 1] = horizon - HILLS[i + 1] * 120
    end
    for i = 1, #points - 2, 2 do
        LG.polygon("fill", points[i], horizon, points[i], points[i + 1], points[i + 2], points[i + 3], points[i + 2], horizon)
    end
end

local function draw_ground(lane)
    local horizon, field = NIGHT.horizon_y, NIGHT.field
    local bottom = lane.y + lane.h
    for i = 0, 9 do
        Draw.set_color(Draw.lerp_color({ 0.12, 0.1, 0.12 }, { 0.04, 0.03, 0.05 }, i / 9))
        LG.rectangle("fill", lane.x, horizon + i * (bottom - horizon) / 10, lane.w, (bottom - horizon) / 10 + 1)
    end
    local top, base = field.y - 24, field.y + field.h + 34     -- 몬스터가 걷는 돌길
    Draw.set_color({ 0.2, 0.17, 0.17 }, 0.9)
    LG.rectangle("fill", lane.x, top, lane.w, base - top)
    Draw.set_color({ 0, 0, 0 }, 0.35)
    for x = lane.x, lane.x + lane.w, 46 do
        LG.line(x, top, x - 18, base)
    end
    Draw.set_color({ 0.03, 0.02, 0.03 })
    LG.setLineWidth(3)
    LG.line(lane.x, top, lane.x + lane.w, top)
    LG.line(lane.x, base, lane.x + lane.w, base)
end

function LaneScenery.draw_fallback(lane, time)
    draw_sky(lane, time)
    draw_ground(lane)
end

function LaneScenery.draw_background(lane)
    local spec = ART.night_lane
    local image = RoomBackdrop.load(spec.image)
    if image == nil then
        return false
    end
    local iw, ih = image:getDimensions()
    local s = spec.scale
    local x = lane.x - (iw * s - lane.w) * spec.anchor_x
    local y = spec.road_y - spec.road_src_y * s
    LG.setColor(1, 1, 1, 1)
    LG.draw(image, x, y, 0, s, s)
    local bottom, lane_bottom = y + ih * s, lane.y + lane.h
    if bottom < lane_bottom then        -- 원본이 레인 바닥까지 안 닿으면 원본 돌길 아랫부분을 이어 붙인다 (비율 그대로)
        local src_h = math.min(ih - spec.road_src_y, (lane_bottom - bottom) / s)
        if _fill == nil or _fill.height ~= src_h then
            _fill = { height = src_h, quad = LG.newQuad(0, ih - src_h, iw, src_h, iw, ih) }
        end
        LG.draw(image, _fill.quad, x, bottom, 0, s, s)
        LG.setColor(0, 0, 0, spec.fill_shade)
        LG.rectangle("fill", lane.x, bottom, lane.w, lane_bottom - bottom)
        for i = 0, SEAM - 1 do
            LG.setColor(0, 0, 0, 0.3 * (1 - math.abs(i - SEAM / 2) / (SEAM / 2)))
            LG.rectangle("fill", lane.x, bottom - SEAM / 2 + i, lane.w, 1)
        end
    end
    LG.setColor(0.02, 0.02, 0.06, spec.dim)
    LG.rectangle("fill", lane.x, lane.y, lane.w, lane.h)
    return true
end

-- 그림 크기: 높이 height 로 맞춘 배율 · 너비
local function fit(image, height)
    local iw, ih = image:getDimensions()
    local s = height / ih
    return s, iw * s
end

-- hit: 방벽 피격 직후 1 → 0
function LaneScenery.draw_workshop(time, hit)
    local spec = ART.buildings.workshop
    local image = SpriteBank.image(spec.sprite)
    if image == nil then
        return false
    end
    local s, w = fit(image, spec.height)
    local x = WALL_X - spec.face_x * w + (hit > 0 and math.sin(time * 90) * 4 * hit or 0)
    local y = spec.ground_y - spec.base * spec.height
    shadow(x + w * 0.55, spec.ground_y, w)
    LG.setColor(1, 1 - 0.35 * hit, 1 - 0.4 * hit, 1)
    LG.draw(image, x, y, 0, s, s)
    if hit > 0 then                                             -- 붉은 번쩍임 (가산)
        LG.setBlendMode("add")
        LG.setColor(1, 0.18, 0.1, 0.45 * hit)
        LG.draw(image, x, y, 0, s, s)
        LG.setBlendMode("alpha")
    end
    return true
end

-- 방벽 앞 결계 막 + 피격 파동 (몬스터 위에 그린다). 건물 원화가 있을 때만
function LaneScenery.draw_ward(time, hit, hit_y)
    if SpriteBank.image(ART.buildings.workshop.sprite) == nil then
        return
    end
    local field = NIGHT.field
    local breathe = 0.5 + 0.5 * math.sin(time * 2)
    LG.setBlendMode("add")
    Draw.set_color(WARD, 0.05 + 0.03 * breathe + 0.25 * hit)
    LG.rectangle("fill", WALL_X - 2, field.y - 30, 7, field.h + 60, 3, 3)
    local cy = hit_y or (field.y + field.h / 2)
    for k = 1, 3 do
        local radius = 18 + k * 16 + (1 - hit) * 26
        Draw.set_color(WARD, (0.10 + 0.5 * hit) * (1 - k / 4))
        LG.setLineWidth(2)
        LG.arc("line", "open", WALL_X, cy, radius, -1.1, 1.1, 24)
    end
    LG.setBlendMode("alpha")
end

function LaneScenery.draw_portal(time)
    local spec = ART.buildings.portal
    local image = SpriteBank.image(spec.sprite)
    if image == nil then
        return false
    end
    local portal, field = NIGHT.portal, NIGHT.field
    local cy = field.y + field.h / 2
    local s, w = fit(image, portal.size)
    local x, y = portal.x - spec.arch.x * w, cy - spec.arch.y * portal.size
    shadow(portal.x, y + spec.base * portal.size, w)
    Draw.glow(portal.x, cy, portal.size * 0.5, PORTAL_GLOW, 0.45 + 0.15 * math.sin(time * 3))
    LG.setColor(1, 1, 1, 1)
    LG.draw(image, x, y, 0, s, s)
    AmbientEffects.draw_vortex(portal.x, cy, portal.size * 0.62, time)
    return true
end

return LaneScenery

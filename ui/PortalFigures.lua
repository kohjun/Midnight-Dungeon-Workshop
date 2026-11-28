-- ui/PortalFigures.lua
-- 포탈 결투장의 몸체 그리기 (ui/PortalArenaView 가 발끝 Y 순서대로 부른다 — 규칙 계산 없음).
--   hero : 주인공 원화 3포즈(ui/LaneHeroArt — 오른쪽을 본다)를 바라보는 쪽으로 좌우 반전. 구르기 = 기울인 납작한 몸,
--          피격 = 붉은 기운, 과부하 각성 = 황금 · 적색 오라, 무기 속성 색 오라. 원화가 없으면 같은 함수의 코드 실루엣
--   boss : 보스 원화(data/portal_combat.lua 의 sprite — 몬스터 원화를 다시 쓴다, data/art.lua 의 flip 으로 원래 바라보는 쪽을 안다)
--          를 주인공 쪽으로 돌려 그린다. 도약 중에는 공중으로 떠오르고, 맞으면 흰 번쩍임, 균열 아이기스 = 보랏빛 막(파훼 진행만큼
--          금이 간다), 그로기 = 머리 위를 도는 별. 원화가 없으면 ui/MonsterShapes 도형. 보스급 심연 자홍 윤곽선(ui/OutlineShader)
--   bullet / shot : 보스 균열 탄(보라 구체) · 주인공 원거리 탄(무기 속성 색)
--   shadow : 발밑의 얇은 타원 그림자 (모든 몸체 — 위치와 깊이를 읽게 해 준다)
-- 깊이 배율: 화면 앞쪽(바닥 아래쪽)일수록 조금 크게 (depth_scale).

local SpriteBank = require("ui.SpriteBank")
local LaneHeroArt = require("ui.LaneHeroArt")
local MonsterShapes = require("ui.MonsterShapes")
local OutlineShader = require("ui.OutlineShader")
local Draw = require("ui.Draw")
local ParticleBrushes = require("ui.ParticleBrushes")
local Physics = require("systems.PortalPhysics")
local PORTAL = require("data.portal_combat")
local ART = require("data.art")
local ITEMS = require("data.items")

local PortalFigures = {}

local LG = love.graphics
local GOLD, RED, VIOLET, WHITE = { 1, 0.84, 0.36 }, { 1, 0.32, 0.2 }, { 0.72, 0.46, 1 }, { 1, 1, 1 }
local SPIRIT = { 0.72, 0.92, 1.0 }          -- 공명 필살기 영체 (점화 칸이 아닌 무기)
local DEPTH_SCALE = { 0.9, 1.06 }

function PortalFigures.depth_scale(y)
    local _, y1, _, y2 = Physics.bounds()
    local k = math.max(0, math.min(1, (y - y1) / (y2 - y1)))
    return DEPTH_SCALE[1] + (DEPTH_SCALE[2] - DEPTH_SCALE[1]) * k
end

function PortalFigures.shadow(x, y, w, alpha)
    Draw.set_color({ 0, 0, 0 }, alpha or 0.45)
    LG.ellipse("fill", x, y + 2, w * 0.5, w * 0.12, 28)
end

local function weapon_color(hero, workshop)
    local weapon = workshop:hero_gear().weapon
    return weapon and not weapon:is_worn_out() and ITEMS.elements[weapon.element].color or { 0.85, 0.75, 0.55 }
end

-- flash: 0~1 피격 번쩍임
function PortalFigures.hero(hero, workshop, time, flash)
    local scale = PortalFigures.depth_scale(hero.y)
    local height = PORTAL.hero.height * scale
    local pose = hero:pose()
    local art_pose = (pose == "roll" or pose == "hurt") and "idle" or pose
    local aura = hero:is_overdrive() and (math.sin(time * 9) > 0 and GOLD or RED) or weapon_color(hero, workshop)
    if hero:is_overdrive() then
        Draw.glow(hero.x, hero.y - height * 0.5, height * 0.78, RED, 0.30 + 0.1 * math.sin(time * 7))
        Draw.glow(hero.x, hero.y - height * 0.5, height * 0.52, GOLD, 0.24)
        local spark = ParticleBrushes.get("spark")
        if spark ~= nil then
            local half = ParticleBrushes.size() / 2
            LG.setBlendMode("add")
            for i = 1, 4 do
                local ph = (time * 1.5 + i * 0.25) % 1
                local sx = hero.x + math.sin(time * 4 + i * 1.7) * height * 0.24
                local sy = hero.y - ph * height * 0.95
                Draw.set_color(i % 2 == 0 and GOLD or RED, math.sin(ph * math.pi) * 0.9)
                LG.draw(spark, sx, sy, -math.pi / 2, 11 / half, 4.5 / half, half, half)
            end
            LG.setBlendMode("alpha")
        end
    end
    if hero.shield > 0 then
        Draw.set_color({ 0.7, 0.86, 1 }, 0.35)
        LG.setLineWidth(3)
        LG.ellipse("line", hero.x, hero.y - height * 0.5, height * 0.42, height * 0.6, 32)
    end
    LG.push()
    LG.translate(hero.x, hero.y)
    LG.scale(hero.facing, 1)
    if pose == "roll" then
        LG.rotate(0.55)
        LG.scale(1, 0.78)
    end
    LaneHeroArt.figure(art_pose, 0, 0, height, time, { aura = aura, flash = math.max(flash or 0, hero.swing > 0 and 0.25 or 0),
        breathe = pose == "idle" and 0.012 * math.sin(time * 1.7) or 0 })
    LG.pop()
    if pose == "hurt" or hero.erosion > 0 then
        Draw.glow(hero.x, hero.y - height * 0.5, height * 0.45, hero.erosion > 0 and VIOLET or RED, 0.3)
    end
end

local function boss_image(boss)
    local image = SpriteBank.image(boss.spec.sprite)
    return image, ART.monsters[boss.spec.sprite] or {}
end

-- 도약 중 공중 높이 (px)
local function lift(boss)
    local zone = boss.airborne and boss.run and boss.run.zone or nil
    if zone == nil then
        return 0
    end
    return math.sin(math.min(1, zone.t / zone.warn) * math.pi) * 170
end

function PortalFigures.boss(boss, time, flash)
    local scale = PortalFigures.depth_scale(boss.y)
    local height = boss.height * scale
    local up = lift(boss)
    local jitter = boss.stagger > 0 and math.sin(time * 90) * 3 or 0
    local x, foot = boss.x + jitter, boss.y - up
    local image, art = boss_image(boss)
    local mirror = (boss.facing == 1) ~= (art.flip == true)
    LG.push()
    LG.translate(x, foot)
    LG.scale(mirror and -1 or 1, 1)
    local outline = OutlineShader.style("boss", time)              -- 보스급 심연 자홍 윤곽선 (맥동)
    if image ~= nil then
        local iw, ih = image:getDimensions()
        local s = height / ih * (art.portal_scale or 1)
        OutlineShader.around(function() LG.draw(image, 0, 0, 0, s, s, iw / 2, ih) end, outline.width, outline)
        local tint = boss.spec.tint
        LG.setColor(tint[1], tint[2], tint[3], 1)
        LG.draw(image, 0, 0, 0, s, s, iw / 2, ih)
        if (flash or 0) > 0 then
            LG.setBlendMode("add")
            LG.setColor(1, 1, 1, 0.55 * flash)
            LG.draw(image, 0, 0, 0, s, s, iw / 2, ih)
            LG.setBlendMode("alpha")
        end
    else
        local r = height * 0.36
        local function shape()
            MonsterShapes.draw(boss.spec.shape, 0, -r * 1.15, r, time * 3, Draw.lerp_color(boss.spec.color, WHITE, (flash or 0) * 0.6))
        end
        OutlineShader.around(shape, outline.width, outline)
        shape()
    end
    LG.pop()
    if boss.aegis ~= nil then
        PortalFigures.aegis(x, foot - height * 0.5, height, boss.aegis.gauge, time)
    end
    if boss.groggy > 0 then
        local shard = ParticleBrushes.get("shard")
        local half = ParticleBrushes.size() / 2
        for i = 0, 2 do
            local a = time * 3.4 + i * 2.09
            local sx, sy = x + math.cos(a) * 36, foot - height - 10 + math.sin(a) * 9
            Draw.glow(sx, sy, 14, GOLD, 0.55)
            if shard ~= nil then
                LG.setBlendMode("add")
                Draw.set_color(GOLD, 0.95)
                LG.draw(shard, sx, sy, time * 5 + i, 10 / half, 10 / half, half, half)
                LG.setBlendMode("alpha")
            else
                Draw.set_color(GOLD)
                LG.circle("fill", sx, sy, 5, 5)
            end
        end
    end
end

-- 균열 아이기스: 보랏빛 막 + 파훼 진행만큼 금과 에너지 파동
function PortalFigures.aegis(x, y, height, gauge, time)
    local rx, ry = height * 0.5, height * 0.62
    local pulse = 0.28 + 0.1 * math.sin(time * 4.5)
    Draw.glow(x, y, rx * 1.35, VIOLET, pulse)
    Draw.set_color(VIOLET, 0.17)
    LG.ellipse("fill", x, y, rx, ry, 40)
    LG.setBlendMode("add")
    Draw.set_color(VIOLET, 0.42 + 0.18 * math.sin(time * 6))
    LG.setLineWidth(7)
    LG.ellipse("line", x, y, rx, ry, 40)
    Draw.set_color({ 0.92, 0.80, 1.0 }, 0.9)
    LG.setLineWidth(2.4)
    LG.ellipse("line", x, y, rx, ry, 40)
    for i = 1, math.floor(gauge * 8) do
        local a = i * 2.4
        local cx, cy = x + math.cos(a) * rx * 0.85, y + math.sin(a) * ry * 0.85
        local mx, my = cx - math.cos(a) * 12 + math.sin(a) * 6, cy - math.sin(a) * 12 - math.cos(a) * 6
        local ex, ey = cx - math.cos(a) * 26 - math.sin(a) * 4, cy - math.sin(a) * 26 + math.cos(a) * 4
        Draw.set_color(VIOLET, 0.65)
        LG.setLineWidth(4.5)
        LG.line(cx, cy, mx, my, ex, ey)
        Draw.set_color(WHITE, 0.95)
        LG.setLineWidth(1.6)
        LG.line(cx, cy, mx, my, ex, ey)
    end
    LG.setBlendMode("alpha")
end

-- 보스 탄: 보라 균열탄 (스승 구체 volley = 더 크고 소용돌이) · 되받아친 탄 = 황금빛 + 꼬리 궤적
function PortalFigures.bullet(h, time)
    local y = h.y - 46
    local color = h.reflected and GOLD or VIOLET
    local spark = ParticleBrushes.get("spark")
    local half = ParticleBrushes.size() / 2
    if h.reflected then
        local speed = math.max(1, math.sqrt(h.vx * h.vx + h.vy * h.vy))
        local angle = math.atan2(h.vy, h.vx)
        if spark ~= nil then
            LG.setBlendMode("add")
            Draw.set_color(GOLD, 0.82)
            LG.draw(spark, h.x - h.vx / speed * 32, y - h.vy / speed * 32, angle, 56 / half, (h.r * 1.6) / half, half, half)
            LG.setBlendMode("alpha")
        else
            Draw.set_color(GOLD, 0.45)
            LG.setLineWidth(h.r * 1.2)
            LG.line(h.x - h.vx / speed * 70, y - h.vy / speed * 70, h.x, y)
        end
    end
    Draw.glow(h.x, y, h.r * (h.style == "orb" and 4 or 3), color, h.reflected and 0.85 or 0.55)
    Draw.set_color(h.reflected and { 0.35, 0.22, 0.05 } or { 0.2, 0.05, 0.25 })
    LG.circle("fill", h.x, y, h.r + 2, 16)
    Draw.set_color(color)
    LG.circle("fill", h.x, y, h.r, 16)
    if h.style == "orb" and not h.reflected then          -- 보랏빛 균열 구체: 안쪽 소용돌이 (되받아칠 수 있는 탄)
        Draw.set_color(WHITE, 0.55)
        LG.setLineWidth(2)
        LG.arc("line", "open", h.x, y, h.r * 0.6, time * 9, time * 9 + 3.4, 12)
    end
    Draw.set_color(WHITE, 0.8)
    LG.circle("fill", h.x - 3, y - 3, h.r * 0.35 + math.sin(time * 20) * 0.6, 10)
end

-- 공명 필살기 영체: 진열장 무기의 반투명 실루엣(점화 칸 = 짙은 황금 · 그 밖 = 영체 백청) + 빛, 날아가면 혜성 궤적
function PortalFigures.spirit(spirit, x, y, k, time)
    local color = spirit.lit and GOLD or SPIRIT
    local pulse = 0.5 + 0.5 * math.sin(time * 10 + spirit.slot)
    local spark = ParticleBrushes.get("spark")
    local half = ParticleBrushes.size() / 2
    LG.setBlendMode("add")
    Draw.glow(x, y, spirit.lit and 66 or 48, color, (spirit.lit and 0.78 or 0.52) * (0.7 + 0.3 * pulse))
    if k > 0 then
        if spark ~= nil then
            Draw.set_color(color, 0.68)
            LG.draw(spark, x - 34 * k, y + 6 * k, math.atan2(-10, 60), (62 * k) / half, (spirit.lit and 16 or 11) / half, half, half)
        else
            Draw.set_color(color, 0.35)
            LG.setLineWidth(spirit.lit and 7 or 4)
            LG.line(x - 60 * k, y + 10 * k, x, y)
        end
    end
    LG.setBlendMode("alpha")
    if spirit.item ~= nil then
        require("ui.ItemRenderer").draw_silhouette(spirit.item, x, y, spirit.lit and 64 or 54, color, spirit.lit and 0.9 or 0.65)
    else
        require("ui.Icons").draw("hammer", x, y, 44, color, 0.85)
    end
end

function PortalFigures.shot(shot, color)
    local y = shot.y - 70
    local spark = ParticleBrushes.get("spark")
    local half = ParticleBrushes.size() / 2
    Draw.glow(shot.x, y, 28, color, 0.65)
    if spark ~= nil then
        LG.setBlendMode("add")
        Draw.set_color(color, 0.8)
        LG.draw(spark, shot.x - shot.dir * 20, y, shot.dir > 0 and 0 or math.pi, 38 / half, 12 / half, half, half)
        LG.setBlendMode("alpha")
    else
        Draw.set_color(color, 0.4)
        LG.setLineWidth(6)
        LG.line(shot.x - shot.dir * 40, y, shot.x, y)
    end
    Draw.set_color(color)
    LG.circle("fill", shot.x, y, PORTAL.hero.ranged.radius, 14)
end

return PortalFigures

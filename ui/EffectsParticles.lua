-- ui/EffectsParticles.lua
-- ui/Effects 의 공용 파티클 한 알을 그린다 (패치 F — 먹선 텍스처 ui/InkTextures 로 전부 바꿨다).
-- 예전 뿌연 원형 점(가우시안 글로우) · 가산 혼합 불티 대신:
--   spark          → 속도 방향으로 눕힌 각진 금속 파편 (ink_shard)
--   shard · square → 돌며 날아가는 각진 파편 (ink_shard)
--   smoke          → 각진 목판화풍 연기 덩어리 (rough_smoke, 수명 동안 커지며 옅어진다)
--   ink            → 잉크 비말 (ink_blot)
--   circle(기본)   → 밝은 색 = 작은 파편 · 어두운 색 = 잉크 비말
-- 혼합은 언제나 "alpha", 색은 InkTextures.tone 으로 채도와 밝기를 눌러 먹선 일러스트 위에 붙인다 (blend = "add" 요청도 alpha).

local InkTextures = require("ui.InkTextures")
local INK = require("data.ink_vfx")

local EffectsParticles = {}

local LG = love.graphics

local function is_bright(color)
    return ((color[1] or 1) * 0.299 + (color[2] or 1) * 0.587 + (color[3] or 1) * 0.114) > 0.36
end

function EffectsParticles.draw(p)
    local t = p.life / p.max_life
    local shape = p.shape
    local alpha = math.min(1, t * 2)
    if shape == "smoke" then
        local w = p.size * 3.2 * (1.1 + (1 - t) * 1.2)
        InkTextures.draw("rough_smoke", p.x, p.y, p.rot or 0, w, w * 0.8, p.color, t * math.min(1, (1 - t) * 5) * 0.8,
            INK.outline * 0.45)
        return
    end
    if shape == "spark" then
        local speed = math.sqrt(p.vx * p.vx + p.vy * p.vy)
        local angle = speed > 1 and math.atan2(p.vy, p.vx) or (p.rot or 0)
        local len = math.max(p.size * 2.6, math.min(22, speed * 0.05 + p.size * 2))
        InkTextures.draw("ink_shard", p.x, p.y, angle, len, math.max(3, p.size * 1.2) * (0.6 + 0.4 * t), p.color, alpha)
        return
    end
    local blot = shape == "ink" or ((shape == nil or shape == "circle") and not is_bright(p.color))
    local w = p.size * (blot and 2.2 or 2.6) * (0.6 + 0.4 * t)
    if blot then
        InkTextures.draw("ink_blot", p.x, p.y, p.rot or 0, w, w, p.color, alpha, 0)
    else
        InkTextures.draw("ink_shard", p.x, p.y, p.rot or 0, w, w * 0.55, p.color, alpha)
    end
end

function EffectsParticles.draw_all(particles)
    if #particles == 0 then
        return
    end
    LG.setBlendMode("alpha")
    for _, p in ipairs(particles) do
        EffectsParticles.draw(p)
    end
end

return EffectsParticles

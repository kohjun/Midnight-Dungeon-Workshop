-- ui/ThreatLook.lua
-- 날마다 강해지는 마물의 겉모습 (ui/LaneView 가 쓴다 — 규칙 없음, 위협 값은 systems/WaveSpawner 가 몬스터에 붙인 monster.threat 0~1,
-- 그 밤 위협은 systems/WaveCrowd.threat): 위협이 오를수록 몸집이 커지고(최대 +16%) 붉게 물들며, 발밑에 납작한 붉은 기운이
-- 숨 쉬듯 맥동한다. 월말 대보스 · 중간 보스는 자기 연출이 있어 그대로 둔다.

local Draw = require("ui.Draw")

local ThreatLook = {}

local LG = love.graphics
local GROW, TINT, GLOW = 0.16, { 1.0, 0.6, 0.52 }, { 1.0, 0.2, 0.08 }

-- 그 몬스터의 위협 연출 세기 0~1 (우두머리는 0)
function ThreatLook.level(monster)
    return (monster:is_boss() or monster:is_midboss()) and 0 or (monster.threat or 0)
end

-- 그림 크기 배율
function ThreatLook.scale(monster)
    return 1 + GROW * ThreatLook.level(monster)
end

-- 스프라이트 색 곱을 위협만큼 붉게
function ThreatLook.tint(color, monster)
    return Draw.lerp_color(color, TINT, 0.38 * ThreatLook.level(monster))
end

-- 발밑 붉은 기운 (px, y = 몸 중심, r = 그림 반경)
function ThreatLook.draw_glow(monster, px, y, r, time)
    local threat = ThreatLook.level(monster)
    if threat <= 0.05 then
        return
    end
    LG.push()
    LG.translate(px, y + r * 0.9)
    LG.scale(1, 0.38)
    Draw.glow(0, 0, r * 1.6, GLOW, (0.8 + 0.2 * math.sin(time * 3 + monster.anim)) * threat)
    LG.pop()
end

return ThreatLook

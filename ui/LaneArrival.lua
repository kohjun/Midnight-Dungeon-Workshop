-- 보스 등장 순간의 레인 카메라. 몬스터 목록은 매 틱 새로 만들어지므로 전투별로 카메라를 둔다.
-- 배경과 포탈은 깊이에 따라 다르게 당기고, 배우의 중심 · 공격 좌표 · HUD 는 화면에 고정한다.
local Settings = require("systems.Settings")
local Draw = require("ui.Draw")
local MidBossView = require("ui.MidBossView")
local NIGHT = require("data.layout").night
local LG = love.graphics
local LaneArrival = {}
local entries = setmetatable({}, { __mode = "k" })

function LaneArrival.begin(combat, boss)
    entries[combat] = { boss = boss, major = boss.spec.boss, x = boss.x, y = boss.y }
end

function LaneArrival.reset(combat)
    entries[combat] = nil
end

local function smooth(t)
    t = math.max(0, math.min(1, t))
    return t * t * (3 - 2 * t)
end

-- 렌더 시계로 재므로 3배속이어도 같은 길이의 컷. 들어가기 → 짧은 정지 → 완만한 복귀.
function LaneArrival.sample(combat, time)
    local entry = entries[combat]
    if not entry then return nil end
    entry.start = entry.start or time
    local t = (time - entry.start) / (entry.major and 1.25 or 0.96)
    if t < 0 or t >= 1 then
        entries[combat] = nil
        return nil
    end
    entry.strength = smooth(t / 0.21) * (1 - smooth((t - 0.35) / 0.65))
    entry.push = entry.strength * (entry.major and 0.13 or 0.085) * Settings.get("shake")
    return entry
end

function LaneArrival.zoom(x, y, amount)
    LG.translate(x, y)
    LG.scale(1 + amount)
    LG.translate(-x, -y)
end

function LaneArrival.focus(entry)
    local lane, boss = NIGHT.lane, entry.boss
    local strength = entry.strength
    LG.setColor(0.03, 0.015, 0.07, 0.29 * strength)
    LG.rectangle("fill", lane.x, lane.y, lane.w, lane.h)
    local color = MidBossView.aura_color(boss)
    Draw.glow(entry.x, entry.y, 270, color, 0.5 * strength)
    if not boss.dead then
        Draw.glow(boss.x, boss.y, 158, color, 0.48 * strength)
    end
end

return LaneArrival

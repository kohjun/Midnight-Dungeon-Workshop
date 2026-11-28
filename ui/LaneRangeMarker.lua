-- ui/LaneRangeMarker.lua
-- 밤 레인 바닥의 사거리 한계선 (규칙 systems/CombatRange — 그 밤 combat.range_x, ui/LaneView 가 몬스터보다 먼저 그린다).
--   몬스터가 걷는 돌길 띠(LAYOUT.night.field)를 세로로 가로지르는 은은한 금빛 점선 + 양 끝 작은 마름모 + 옅은 빛 띠.
--   한계선 바깥(포탈 쪽) 가까이 다가온 몬스터가 있으면 잠깐 밝아져 "곧 교전" 을 알린다. 글자 없음.

local CombatRange = require("systems.CombatRange")
local Draw = require("ui.Draw")
local LAYOUT = require("data.layout")
local UI = require("data.ui")

local LaneRangeMarker = {}

local LG = love.graphics
local NIGHT = LAYOUT.night
local C = UI.color
local DASH, GAP = 9, 7
local NEAR = 70                 -- 한계선 바깥 이 거리(px) 안에 몬스터가 있으면 밝아진다

-- 이 밤의 한계선 x
function LaneRangeMarker.x(workshop)
    local combat = workshop.combat
    return combat ~= nil and combat.range_x or CombatRange.limit_x(workshop)
end

-- 0 ~ 1: 한계선 바로 바깥에 다가온 몬스터의 가까움
local function approach(combat, x)
    local best = 0
    for _, monster in ipairs(combat ~= nil and combat.monsters or {}) do
        local gap = monster.x - x
        if not monster.dead and gap >= 0 and gap < NEAR then
            best = math.max(best, 1 - gap / NEAR)
        end
    end
    return best
end

function LaneRangeMarker.draw(workshop, time)
    local x = LaneRangeMarker.x(workshop)
    local top, bottom = NIGHT.field.y - 8, NIGHT.field.y + NIGHT.field.h + 10
    local near = approach(workshop.combat, x)
    local pulse = 0.5 + 0.5 * math.sin(time * 2.2)
    local alpha = 0.22 + 0.08 * pulse + 0.4 * near
    for i = 3, 1, -1 do                                       -- 옅은 빛 띠 (가운데로 갈수록 진하게)
        Draw.set_color(C.gold, alpha * 0.07 * (4 - i))
        LG.rectangle("fill", x - i * 3, top, i * 6, bottom - top)
    end
    Draw.set_color(C.gold, alpha)
    LG.setLineWidth(1.5)
    local y = top
    while y < bottom do                                      -- 점선
        LG.line(x, y, x, math.min(bottom, y + DASH))
        y = y + DASH + GAP
    end
    for _, my in ipairs({ top, bottom }) do                  -- 양 끝 마름모
        LG.polygon("fill", x, my - 5, x + 4, my, x, my + 5, x - 4, my)
    end
end

return LaneRangeMarker

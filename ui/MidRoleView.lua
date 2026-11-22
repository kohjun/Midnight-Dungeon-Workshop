-- ui/MidRoleView.lua
-- 밤 레인 중간급 역할 연출 (ui/LaneView 가 몬스터 위에 그린다 — 상태는 systems/MidRoles, 규칙 계산 없음).
--   포격술사 충전 예고 : 지팡이 끝(몸 앞 위쪽)에 차오르는 보라 균열 구 + 안으로 조여드는 고리 + 방벽까지 이어지는 조준 점선 +
--                        머리 위 충전 막대 (role_state.charge 0 → 1). 다 차면 균열탄이 나간다
--   균열탄             : 보라 코어 + 흰 심 + 뒤로 끌리는 꼬리 (combat.roles.bolts)

local Draw = require("ui.Draw")
local LAYOUT = require("data.layout")

local MidRoleView = {}

local LG = love.graphics
local NIGHT = LAYOUT.night
local WALL_X = NIGHT.wall.x + NIGHT.wall.w
local VIOLET = { 0.72, 0.36, 1.0 }
local PALE = { 0.95, 0.85, 1.0 }

-- 포격술사의 지팡이 끝 (충전 구 · 균열탄이 나가는 자리)
function MidRoleView.muzzle(monster)
    local r = monster.radius * NIGHT.sprite_scale
    return monster.x - r * 0.75, monster.y - r * 0.55
end

local function draw_charge(monster, state, time)
    local k = state.charge or 0
    local x, y = MidRoleView.muzzle(monster)
    local r = monster.radius * NIGHT.sprite_scale
    Draw.glow(x, y, 18 + 46 * k, VIOLET, 0.35 + 0.5 * k)
    Draw.set_color(VIOLET, 0.25 + 0.6 * k)                 -- 방벽까지 이어지는 조준 점선
    LG.setLineWidth(2)
    local step = 18
    for sx = x - 10, WALL_X, -step * 2 do
        LG.line(sx, y, math.max(WALL_X, sx - step), y)
    end
    Draw.set_color(VIOLET, 0.9)                            -- 안으로 조여드는 고리
    LG.setLineWidth(2.5)
    LG.circle("line", x, y, 8 + 30 * (1 - k) + 2 * math.sin(time * 18), 24)
    Draw.set_color(PALE, 0.5 + 0.5 * k)
    LG.circle("fill", x, y, 3 + 7 * k, 16)
    Draw.bar(monster.x - r, monster.y - r * 1.9, r * 2, 4, k, VIOLET)    -- 머리 위 충전 막대
end

local function draw_bolt(bolt, time)
    local tail = 30 + 10 * math.sin(time * 20 + bolt.age * 9)
    for i = 3, 1, -1 do
        Draw.set_color(VIOLET, 0.18 * i)
        LG.circle("fill", bolt.x + tail * i / 3, bolt.y, bolt.radius * (1 - i * 0.18), 16)
    end
    Draw.glow(bolt.x, bolt.y, bolt.radius * 3.2, VIOLET, 0.8)
    Draw.set_color(VIOLET)
    LG.circle("fill", bolt.x, bolt.y, bolt.radius, 18)
    Draw.set_color(PALE)
    LG.circle("fill", bolt.x - bolt.radius * 0.2, bolt.y - bolt.radius * 0.2, bolt.radius * 0.45, 12)
end

function MidRoleView.draw(combat, time)
    for _, monster in ipairs(combat.monsters) do
        local state = monster.role_state
        if not monster.dead and state ~= nil and state.phase == "charge" then
            draw_charge(monster, state, time)
        end
    end
    for _, bolt in ipairs(combat.roles and combat.roles.bolts or {}) do
        draw_bolt(bolt, time)
    end
end

return MidRoleView

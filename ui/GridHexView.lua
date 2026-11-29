-- ui/GridHexView.lua
-- 등급 몬스터의 진열장 저주 투척 그림 (상태는 systems/GridHexes — combat.buffs.hexes 를 읽기만 한다, 수치 data/monster_buffs.lua 의 hexes).
--   draw(workshop, time) : ui/GridView 가 진열장 위(거미줄 다음)에 부른다 — 레인보다 나중에 그려지므로 날아가는 덩어리가 레인 위로 지나간다
--     날아가는 중 = 마물 → 칸 포물선 먹 덩어리 + 꼬리 파편 / 효과 중 = 칸을 덮는 먹빛 + 끈끈이 방울(연두) · 저주 인장(보라) +
--     왼쪽 위 배율 숫자("×0.5") + 아래 남은 시간 막대. 원 · 글로우 · 가산 혼합 없음 (패치 F 먹선 결)

local Draw = require("ui.Draw")
local Slots = require("ui.Slots")
local InkTextures = require("ui.InkTextures")
local Grid = require("systems.Grid")
local BUFFS = require("data.monster_buffs")
local INK_VFX = require("data.ink_vfx")

local GridHexView = {}

local LG = love.graphics
local HEX = BUFFS.hexes
local INK = INK_VFX.palette.ink

local function toned(kind)
    local r, g, b = InkTextures.tone(HEX.kinds[kind].color)
    return { r, g, b }
end

local function draw_flight(cell, index, time)
    local k = math.min(1, cell.age / HEX.flight)
    local tx, ty = Slots.center("grid", index)
    local x = cell.from_x + (tx - cell.from_x) * k
    local lift = math.min(260, math.abs(tx - cell.from_x) * 0.35)
    local y = cell.from_y + (ty - cell.from_y) * k - math.sin(math.pi * k) * lift
    local color = toned(cell.kind)
    for i = 1, 3 do                                              -- 꼬리 파편 (지나온 길)
        local back = math.max(0, k - i * 0.06)
        local bx = cell.from_x + (tx - cell.from_x) * back
        local by = cell.from_y + (ty - cell.from_y) * back - math.sin(math.pi * back) * lift
        InkTextures.draw("ink_shard", bx, by, time * 4 + i, 12 - i * 2, 5, i % 2 == 0 and INK or color, 0.8 - i * 0.2, nil, true)
    end
    InkTextures.draw("ink_blot", x, y, time * 6, 22, 22, color, 1, 0, true)
end

local function draw_active(cell, index, time)
    local x, y, w, h = Slots.rect("grid", index)
    local cx, cy = x + w / 2, y + h / 2
    local color = toned(cell.kind)
    Draw.set_color(INK, 0.38)
    LG.rectangle("fill", x, y, w, h, 6, 6)
    if cell.kind == "goo" then                                    -- 끈끈이: 칸을 덮은 방울 몇 개 + 흘러내림
        for i = 1, 4 do
            local ox = (i - 2.5) * w * 0.2
            local drip = (time * 0.35 + i * 0.27) % 1
            InkTextures.draw("ink_blot", cx + ox, y + h * 0.3 + drip * h * 0.4, i * 1.7, w * 0.3, w * 0.3, color, 0.85 * (1 - drip * 0.5), 0, true)
        end
    else                                                          -- 저주 낙인: 천천히 도는 먹선 인장
        local s = w * 0.78
        InkTextures.draw("ink_sigil", cx, cy, time * 0.6, s, s, color, 0.9, nil, true)
    end
    local spec = HEX.kinds[cell.kind]
    local text = string.format("×%.1f", spec.rate or spec.attack or 1)
    Draw.label_text(text, x + 4, y + 2, w - 8, "left", { role = "ui", size = 15 }, color)
    Draw.set_color(INK, 0.85)                                    -- 남은 시간
    LG.rectangle("fill", x + 4, y + h - 7, w - 8, 4)
    Draw.set_color(color)
    LG.rectangle("fill", x + 4, y + h - 7, (w - 8) * math.max(0, cell.time / cell.max), 4)
end

function GridHexView.draw(workshop, time)
    local hexes = workshop.combat and workshop.combat.buffs and workshop.combat.buffs.hexes
    if hexes == nil then
        return
    end
    LG.push("all")
    LG.setBlendMode("alpha")
    for index = 1, Grid.SIZE do
        local cell = hexes.cells[index]
        if cell ~= nil and Slots.is_visible("grid") then
            if cell.age < HEX.flight then
                draw_flight(cell, index, time)
            else
                draw_active(cell, index, time)
            end
        end
    end
    LG.pop()
end

return GridHexView

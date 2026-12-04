-- ui/SynergyChips.lua
-- 진열장 시너지 가독성 (ui/GridView 가 연결선 위에 그린다 — 규칙 계산 없음, Workshop:grid_stats() 를 읽기만 한다):
--   ① 시너지로 화력이 바뀐 무기 칸 오른쪽 위에(왼쪽 위는 강화 +N 뱃지) 실효 배율 숫자 "×1.4" (공격 배율 × 연사 배율 — 증폭 = 청록 · 1.5 이상 = 금빛 ·
--      저주 인접 감소 = 붉게). 글자만 그리고 판은 그리지 않는다 (마감 원칙 — 숫자로)
--   ② 연결선마다 받는 쪽 70% 지점에 방향 화살촉 (누가 누구를 강화하는지)
--   ③ 포인터가 올라간 칸과 이어진 칸은 흰 테두리로 또렷하게

local Draw = require("ui.Draw")
local Slots = require("ui.Slots")
local ComboLinks = require("ui.ComboLinks")
local UI = require("data.ui")

local SynergyChips = {}

local LG = love.graphics
local C = UI.color
local MIN_DELTA = 0.05          -- 배율이 이만큼 이상 바뀐 칸만 숫자를 단다
local STRONG = 1.5

-- 무기 칸의 실효 화력 배율 (index -> 배율) — 스모크 테스트도 쓴다
function SynergyChips.multipliers(workshop)
    local grid, list = workshop:grid_stats(), {}
    for _, item in ipairs(grid.order) do
        local stat = grid.stats[item]
        if item:is_weapon() and stat ~= nil then
            local mult = (stat.attack_mult or 1) * (stat.rate_mult or 1)
            if math.abs(mult - 1) >= MIN_DELTA then
                list[stat.index] = mult
            end
        end
    end
    return list
end

local function arrow(x1, y1, x2, y2, color)
    local dx, dy = x2 - x1, y2 - y1
    local length = math.sqrt(dx * dx + dy * dy)
    if length < 1 then
        return
    end
    dx, dy = dx / length, dy / length
    local tx, ty = x1 + dx * length * 0.7, y1 + dy * length * 0.7
    Draw.set_color(color, 0.95)
    LG.polygon("fill", tx + dx * 8, ty + dy * 8, tx - dx * 5 - dy * 6, ty - dy * 5 + dx * 6, tx - dx * 5 + dy * 6,
        ty - dy * 5 - dx * 6)
end

local function hovered_index(input)
    if input == nil or input.pointer == nil then
        return nil
    end
    local area, index = Slots.at(input.pointer.x, input.pointer.y)
    return area == "grid" and index or nil
end

function SynergyChips.draw(workshop, input, time)
    local links = workshop:grid_stats().links
    local hover = hovered_index(input)
    for _, link in ipairs(links) do
        local x1, y1 = Slots.center("grid", link.from)
        local x2, y2 = Slots.center("grid", link.to)
        arrow(x1, y1, x2, y2, link.kind == "curse" and C.link_curse or C.link_boost)
        if hover ~= nil and (link.from == hover or link.to == hover) then
            for _, index in ipairs({ link.from, link.to }) do
                local x, y, w, h = Slots.rect("grid", index)
                Draw.set_color(C.text, 0.55 + 0.25 * math.sin(time * 6))
                LG.setLineWidth(2)
                LG.rectangle("line", x + 3.5, y + 3.5, w - 7, h - 7, 6, 6)
            end
        end
    end
    ComboLinks.draw(workshop, input, hover, time)
    for index, mult in pairs(SynergyChips.multipliers(workshop)) do
        local x, y, w = Slots.rect("grid", index)
        local color = mult < 1 and C.link_curse or (mult >= STRONG and C.gold or C.link_boost)
        Draw.shadow_text(string.format("×%.1f", mult), x + w - 66, y + 2, 62, "right", "label", color)
    end
end

return SynergyChips

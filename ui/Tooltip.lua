-- ui/Tooltip.lua
-- 유물 호버 툴팁 그리기 (줄 목록은 ui/ItemTooltip — 가운데 제목 · 영역마다 가운데 소제목 · 이름/값 표 · 성급 별).
--   진열장 위 유물은 본 카드 오른쪽에 시너지 카드(받은 배율 · 이웃 보너스 · 없으면 "시너지 효과 없음")를 나란히 둔다.
--   화면보다 긴 본 카드는 두 카드로 나눠 나란히 (그래도 넘치면 여러 행 줄을 세로 구분선 한 행으로 접는다).
-- '스승의 흔적' 캠페인의 빈 봉인 공명 슬롯 · 빈 중앙 코어는 안내만 담은 작은 상자.

local ItemTooltip = require("ui.ItemTooltip")
local ResonanceView = require("ui.ResonanceView")
local ConduitView = require("ui.ConduitView")
local TooltipBox = require("ui.TooltipBox")
local ITEMS = require("data.items")
local LAYOUT = require("data.layout")
local UI = require("data.ui")

local Tooltip = {}

local C = UI.color
local FIT_MARGIN, COLUMN_GAP = 12, 8        -- 화면보다 긴 툴팁: 위아래 여백 · 카드 사이

-- 유물 툴팁 본 카드 줄 (ui/ItemTooltip.lines — 경매 · 돌발 용사 · 스모크 테스트도 이 이름으로 부른다)
Tooltip.lines = ItemTooltip.lines
Tooltip.synergy_lines = ItemTooltip.synergy_lines

function Tooltip.draw(item, stat, pointer_x, pointer_y, workshop)
    local accent = item.revealed.grade and ITEMS.grades[item.grade].color or C.panel_border
    Tooltip.draw_box(Tooltip.lines(item, stat, workshop), pointer_x, pointer_y, accent,
        Tooltip.synergy_lines(item, stat, workshop))
end

-- 화면 높이를 넘는 카드: 여러 행 줄("\n")을 얇은 세로 구분선(" | ") 한 행으로 접는다
local function fold(sections)
    local out = {}
    for s, section in ipairs(sections) do
        out[s] = {}
        for i, line in ipairs(section) do
            local copy = {}
            for key, value in pairs(line) do
                copy[key] = value
            end
            if type(copy.text) == "string" then
                copy.text = (copy.text:gsub("\n", "  |  "))
            end
            out[s][i] = copy
        end
    end
    return out
end

-- 영역 목록을 높이가 비슷한 두 묶음으로
local function split(sections, width, pad)
    local heights, total = {}, 0
    for s, section in ipairs(sections) do
        heights[s] = TooltipBox.measure({ section }, width, pad)
        total = total + heights[s]
    end
    local best, best_k, run = math.huge, 1, 0
    for k = 1, #sections - 1 do
        run = run + heights[k]
        if math.max(run, total - run) < best then
            best, best_k = math.max(run, total - run), k
        end
    end
    local left, right = {}, {}
    for s, section in ipairs(sections) do
        if s <= best_k then left[#left + 1] = section else right[#right + 1] = section end
    end
    return left, right
end

-- 카드 여러 장을 커서 옆에 나란히 (화면 밖으로 나가지 않게) — 카드마다 영역 목록
local function draw_cards(cards, pointer_x, pointer_y, accent)
    local layout = LAYOUT.tooltip
    local width, pad, off = layout.width, layout.padding, layout.offset
    local h = 0
    for _, card in ipairs(cards) do
        h = math.max(h, TooltipBox.measure(card, width, pad))
    end
    local total = #cards * width + (#cards - 1) * COLUMN_GAP
    local x, y = TooltipBox.place(pointer_x, pointer_y, total, h, off)
    x, y = math.min(x, LAYOUT.screen.w - 9 - total), math.max(6, math.min(y, LAYOUT.screen.h - 7 - h))
    for i, card in ipairs(cards) do                        -- 커서 자리 = 상자 자리 - offset
        TooltipBox.draw(card, x + (i - 1) * (width + COLUMN_GAP) - off, y - off, width, pad, "ink", accent)
    end
    return x, y, total, h
end

-- 줄 목록 { text, color, size, section } 을 커서 옆 상자에 (accent = 위 띠·테두리 색, ui/TooltipBox). section 이 없는 줄 목록
-- (빈 봉인 슬롯 · 중앙 코어 안내 · 포탈 HUD)은 첫 줄을 제목 영역, 나머지를 본문 영역으로 나눈다. side = 오른쪽 카드 줄 목록
function Tooltip.draw_box(lines, pointer_x, pointer_y, accent, side)
    local layout = LAYOUT.tooltip
    if lines[1] ~= nil and lines[1].section == nil then
        for i, line in ipairs(lines) do
            line.section = i == 1 and "head" or (line.section or "body")
        end
    end
    local sections, limit = TooltipBox.group(lines), LAYOUT.screen.h - FIT_MARGIN
    local cards = { sections }
    if #sections > 1 and TooltipBox.measure(sections, layout.width, layout.padding) > limit then
        local left, right = split(sections, layout.width, layout.padding)
        if math.max(TooltipBox.measure(left, layout.width, layout.padding),
                TooltipBox.measure(right, layout.width, layout.padding)) > limit then
            left, right = fold(left), fold(right)
        end
        cards = { left, right }
    end
    if side ~= nil then
        cards[#cards + 1] = TooltipBox.group(side)
    end
    if #cards == 1 then
        return TooltipBox.draw(sections, pointer_x, pointer_y, layout.width, layout.padding, "ink", accent)
    end
    return draw_cards(cards, pointer_x, pointer_y, accent)
end

-- 커서 옆이 아니라 정해진 자리(상자 왼쪽 위 x, y)에 — 창의 버튼 · 값을 가리지 않게 (경매장 · 돌발 용사)
function Tooltip.draw_beside(lines, x, y, accent)
    local layout = LAYOUT.tooltip
    local h = TooltipBox.measure(TooltipBox.group(lines), layout.width, layout.padding)
    y = math.max(6, math.min(y, LAYOUT.screen.h - 7 - h))
    return Tooltip.draw_box(lines, x - layout.offset, y - layout.offset, accent)
end

-- 입력 컨트롤러가 가리키는 유물이 있으면 툴팁 표시 (빈 봉인 공명 슬롯이면 슬롯 안내 상자)
function Tooltip.draw_hovered(workshop, input)
    local item, area, index = input:hovered_item()
    if item == nil then
        if input.absorb ~= nil and input.absorb:is_busy() then      -- 흡수 재료 고르기 · 빨려 드는 중: 빈 칸 안내 없음
            return
        end
        local lines, accent = nil, nil
        if area == "grid" and workshop:is_cell_open(index) then
            lines, accent = ResonanceView.slot_lines(workshop, index)
            if lines == nil then
                lines, accent = ConduitView.core_lines(index)      -- 빈 중앙 코어: 직접 동조 슬롯 안내
            end
        end
        if lines ~= nil then
            Tooltip.draw_box(lines, input.pointer.x, input.pointer.y, accent)
        end
        return
    end
    local stat = nil
    if area == "grid" then
        stat = workshop:grid_stats().stats[item]
    end
    Tooltip.draw(item, stat, input.pointer.x, input.pointer.y, workshop)
end

return Tooltip

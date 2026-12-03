-- ui/TooltipBox.lua
-- 툴팁 공용 상자 (규칙 계산 없음 — 유물 ui/Tooltip · HUD 호버 ui/HoverTooltip · 주인공 툴팁 · 포탈 HUD 가 같이 쓴다).
--   줄 목록 { { text, color, size, section } } 을 section 이 바뀔 때마다 새 영역으로 묶어
--   [이름 / 등급·분류] — [핵심 수치] — [특수 효과·시너지·스킬] — [조작 힌트] 처럼 영역 사이에 얇은 가로 구분선과 위아래
--   문단 여백(data/ui.lua 의 tooltip_box.section_gap)을 둔다. 줄바꿈된 한 행의 높이 = 글꼴 높이 × line_height (넉넉한 행간),
--   같은 영역 안 줄 사이는 line_gap. section 이 없는 줄은 색이 없으면 "body", 있으면 "detail" 영역으로 친다.
--   테마: "ink"(어두운 유물 툴팁 — 위 띠 · 테두리 = accent) · "parchment"(어두운 양피지 · 잉크 · 황동 테두리 — HUD 호버).
--   place(): 커서 오른쪽 아래(없으면 왼쪽 · 위)로, 화면 밖으로 잘리지 않게 클램핑.
--   심볼 칩 줄: { chips = { { symbol, text, color }, … }, section } — 심볼(ui/StatSymbols) + 숫자를 한 줄에 나란히 (넘치면 다음 행).
--   특별한 줄 { block = "title" | "heading" | "rows", … } 은 ui/TooltipBlocks 가 재고 그린다 (소제목으로 시작하는 영역은 구분선 대신
--   소제목의 양옆 선). 일반 줄의 indent(들여쓰기 px) · align("center" 등)도 받는다.

local Draw = require("ui.Draw")
local UiSkin = require("ui.UiSkin")
local StatSymbols = require("ui.StatSymbols")
local TooltipBlocks = require("ui.TooltipBlocks")
local LAYOUT = require("data.layout")
local UI = require("data.ui")
local THEME = require("data.ui_theme")

local TooltipBox = {}

local LG = love.graphics
local AWAKEN_GOLD = { 1.0, 0.82, 0.38 }
local C = UI.color
local BOX = UI.tooltip_box
local THEMES = {
    ink = { fill = { 0.05, 0.04, 0.06 }, alpha = 0.96, text = C.text, divider = { 0.78, 0.62, 0.34 }, hint = C.text_dim },
    parchment = { fill = THEME.surface_ledger, alpha = 1, rim = THEME.ink, brass = THEME.border_brass,
        text = { 0.93, 0.87, 0.76 }, divider = { 0.80, 0.62, 0.30 }, hint = C.text_dim },
}

local function section_of(line)
    return line.section or ((line.color == nil) and "body" or "detail")
end

-- 줄 목록 → 영역 목록 { { line, … }, … } (section 이 바뀌는 곳에서 나눈다)
function TooltipBox.group(lines)
    local sections, last = {}, nil
    for _, line in ipairs(lines) do
        local key = section_of(line)
        if key ~= last or #sections == 0 then
            sections[#sections + 1] = {}
            last = key
        end
        local current = sections[#sections]
        current[#current + 1] = line
    end
    return sections
end

-- 한 줄을 width 로 줄바꿈한 행들과 한 행의 높이
function TooltipBox.rows(text, size, width)
    local font = Draw.font(size)
    local _, rows = font:getWrap(text, width)
    return rows, math.floor(font:getHeight() * BOX.line_height + 0.5)
end

local CHIP_SIZE, CHIP_ICON, CHIP_GAP = { role = "ui", size = 16 }, 22, 14

-- 칩 줄을 width 에 맞춰 행으로 나눈다
local function chip_rows(chips, width)
    local rows, row, used = {}, {}, 0
    for _, chip in ipairs(chips) do
        local w = StatSymbols.width({ chip }, CHIP_SIZE, CHIP_ICON)
        if #row > 0 and used + CHIP_GAP + w > width then
            rows[#rows + 1], row, used = row, {}, 0
        end
        used = used + (#row > 0 and CHIP_GAP or 0) + w
        row[#row + 1] = chip
    end
    if #row > 0 then
        rows[#rows + 1] = row
    end
    return rows, math.max(CHIP_ICON, Draw.font(CHIP_SIZE):getHeight()) + 4
end

local function line_height(line, width)
    if line.block ~= nil then                       -- 제목 · 소제목 · 이름/값 표 (ui/TooltipBlocks)
        return TooltipBlocks.height(line, width)
    end
    width = width - (line.indent or 0)
    if line.chips ~= nil then
        local rows, step = chip_rows(line.chips, width)
        return math.max(1, #rows) * step
    end
    local rows, step = TooltipBox.rows(line.text, line.size or UI.font_size.small, width)
    return math.max(1, #rows) * step
end

-- 영역 목록의 전체 높이 (안쪽 여백 pad 포함)
function TooltipBox.measure(sections, width, pad)
    local inner, h = width - pad * 2, pad * 2
    for s, section in ipairs(sections) do
        if s > 1 then
            h = h + BOX.section_gap * 2 + 1
        end
        for i, line in ipairs(section) do
            h = h + line_height(line, inner) + (i > 1 and BOX.line_gap or 0)
        end
    end
    return h
end

-- 얇은 가로 구분선 (영역 사이)
function TooltipBox.divider(x, y, w, color, alpha)
    if UiSkin.divider(x, y + 0.5, w, color, alpha) then
        return
    end
    Draw.set_color(color, (alpha or 1) * BOX.divider_alpha)
    LG.setLineWidth(1)
    LG.line(x, y + 0.5, x + w, y + 0.5)
end

-- 줄 하나를 행 단위로 (행간 line_height) 찍고 다음 y 를 돌려준다 (rule = 소제목 양옆 선 색)
function TooltipBox.print_line(line, x, y, width, color, rule)
    if line.block ~= nil then
        return TooltipBlocks.draw(line, x, y, width, rule)
    end
    x, width = x + (line.indent or 0), width - (line.indent or 0)
    if line.chips ~= nil then
        local rows, step = chip_rows(line.chips, width)
        for _, row in ipairs(rows) do
            StatSymbols.row(row, x, y + 1, CHIP_SIZE, CHIP_ICON, line.color or color, 1, CHIP_GAP)
            y = y + step
        end
        return y
    end
    local size = line.size or UI.font_size.small
    local rows, step = TooltipBox.rows(line.text, size, width)
    for _, row in ipairs(rows) do
        Draw.text(row, x, y, width, line.align or "left", size, line.color or color)
        y = y + step
    end
    return y
end

-- 커서 옆 자리 (화면 밖으로 나가지 않게)
function TooltipBox.place(pointer_x, pointer_y, width, height, offset)
    local sw, sh = LAYOUT.screen.w, LAYOUT.screen.h
    local x = pointer_x + offset
    if x + width > sw - 8 then
        x = pointer_x - offset - width
    end
    local y = pointer_y + offset
    if y + height > sh - 6 then
        y = pointer_y - offset - height
    end
    return math.max(6, math.min(x, sw - width - 6)), math.max(6, math.min(y, sh - height - 6))
end

local function frame(theme, x, y, w, h, accent)
    if UiSkin.draw("tooltip_frame", x - 2, y - 2, w + 4, h + 4) then         -- assets/ui 스킨 (유물 툴팁은 등급색 테두리만 더)
        if accent ~= nil then
            Draw.set_color(accent)
            LG.setLineWidth(1.5)
            LG.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1, 8, 8)
        end
        return
    end
    Draw.set_color({ 0, 0, 0 }, 0.45)
    LG.rectangle("fill", x + 4, y + 6, w, h, 8, 8)
    if theme.rim ~= nil then
        Draw.set_color(theme.rim)
        LG.rectangle("fill", x - 2, y - 2, w + 4, h + 4, 8, 8)
    end
    Draw.set_color(theme.fill, theme.alpha)
    LG.rectangle("fill", x, y, w, h, 7, 7)
    if accent ~= nil then                      -- 유물 툴팁: 위 띠 · 테두리 = 등급색
        Draw.set_color(accent, 0.35)
        LG.rectangle("fill", x, y, w, 4, 2, 2)
        Draw.set_color(accent)
        LG.setLineWidth(1.5)
        LG.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1, 8, 8)
    end
    if theme.brass ~= nil then
        Draw.set_color(theme.brass, 0.7)
        LG.setLineWidth(1)
        LG.rectangle("line", x + 3.5, y + 3.5, w - 7, h - 7, 5, 5)
    end
end

-- 영역 목록을 상자로. theme = "ink" | "parchment", accent = 유물 등급색(ink) 또는 nil. 그린 상자 x, y, w, h 를 돌려준다
function TooltipBox.draw(sections, pointer_x, pointer_y, width, pad, theme_id, accent)
    local theme = THEMES[theme_id] or THEMES.ink
    local h = TooltipBox.measure(sections, width, pad)
    local x, y = TooltipBox.place(pointer_x, pointer_y, width, h, LAYOUT.tooltip.offset)
    frame(theme, x, y, width, h, accent)
    local inner, ty = width - pad * 2, y + pad
    for s, section in ipairs(sections) do
        if s > 1 then                       -- 소제목(양옆 선)으로 시작하는 영역은 구분선 대신 그 소제목이 영역을 나눈다
            ty = ty + BOX.section_gap
            if section[1].block ~= "heading" then
                TooltipBox.divider(x + pad, ty, inner, accent or theme.divider)
            end
            ty = ty + 1 + BOX.section_gap
        end
        local start = ty
        for i, line in ipairs(section) do
            ty = TooltipBox.print_line(line, x + pad, ty + (i > 1 and BOX.line_gap or 0), inner,
                section_of(line) == "hint" and theme.hint or theme.text, accent or theme.divider)
        end
        if section_of(section[1]) == "awaken" then           -- 강화 각성: 황금 블록 (옅은 금빛 바탕 + 왼쪽 금 띠)
            LG.setBlendMode("add")
            Draw.set_color(AWAKEN_GOLD, 0.09)
            LG.rectangle("fill", x + pad - 6, start - 3, inner + 12, ty - start + 6, 6, 6)
            LG.setBlendMode("alpha")
            Draw.set_color(AWAKEN_GOLD, 0.9)
            LG.rectangle("fill", x + pad - 7, start - 2, 3, ty - start + 4, 1, 1)
        end
    end
    return x, y, width, h
end

return TooltipBox

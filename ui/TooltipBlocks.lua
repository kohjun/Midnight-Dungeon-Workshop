-- ui/TooltipBlocks.lua
-- 툴팁의 특별한 줄 모양 (ui/TooltipBox 가 줄에 block 이 있으면 높이 · 그리기를 여기에 맡긴다 — 규칙 계산 없음):
--   title   : 카드 제목 — 가운데 큰 글자 (유물 이름)                          { block = "title", text, color }
--   heading : 영역 소제목 — 가운데 작은 글자 + 양옆 가는 선                   { block = "heading", text, color? }
--   rows    : 이름 / 값 표 — 왼쪽 흐린 이름 · 오른쪽 정렬 값                  { block = "rows", rows = { { label, value, color }, … } }
--             align = "left" 면 값을 이름 열 바로 뒤에 왼쪽 정렬, stars = { star, cap, color, text } 가 있으면 그에 더해 오른쪽에
--             성급 별(cap 개 중 star 개를 채운다) + "N성" (유물 툴팁의 기본 정보 — 등급 · 분류 · 속성 · 아키타입 오른쪽)

local Draw = require("ui.Draw")
local EvolutionText = require("ui.EvolutionText")
local UI = require("data.ui")

local TooltipBlocks = {}

local LG = love.graphics
local C = UI.color
local BOX = UI.tooltip_box
local TITLE = "tooltip_name"
local HEADING = { role = "ui", size = 13 }
local HEADING_COLOR = { 0.88, 0.76, 0.50 }
local LABEL = { role = "body", size = 14 }
local VALUES = { { role = "ui", size = 14 }, { role = "ui", size = 13 }, { role = "ui", size = 12 } }
local STAR_R, STAR_STEP, STAR_GAP = 6.5, 15, 12
local STAR_TEXT = { role = "ui", size = 13 }

local function step(spec)
    return math.floor(Draw.font(spec):getHeight() * BOX.line_height + 0.5)
end

local function label_width(rows)
    local font, w = Draw.font(LABEL), 0
    for _, row in ipairs(rows) do
        w = math.max(w, font:getWidth(row[1] or ""))
    end
    return w
end

local function stars_size(stars)
    return stars.cap * STAR_STEP, STAR_STEP + Draw.font(STAR_TEXT):getHeight()
end

function TooltipBlocks.height(line, width)
    if line.block == "title" then
        local _, rows = Draw.font(TITLE):getWrap(line.text, width)
        return math.max(1, #rows) * step(TITLE)
    elseif line.block == "heading" then
        return Draw.font(HEADING):getHeight() + 2
    end
    local h = #line.rows * step(LABEL)
    if line.stars ~= nil then
        local _, sh = stars_size(line.stars)
        h = math.max(h, sh + 2)
    end
    return h
end

-- 별 하나 (채움 · 빈 별 테두리)
local function star(x, y, filled, color)
    if filled then
        LG.setColor(0, 0, 0, 0.55)
        EvolutionText.fill_star(x + 0.8, y + 0.8, STAR_R)
        Draw.set_color(color)
        EvolutionText.fill_star(x, y, STAR_R)
        return
    end
    local points = {}
    for k = 0, 9 do
        local a = -math.pi / 2 + k * math.pi / 5
        local r = (k % 2 == 0) and STAR_R or STAR_R * 0.45
        points[#points + 1], points[#points + 2] = x + math.cos(a) * r, y + math.sin(a) * r
    end
    Draw.set_color(C.text_dim, 0.55)
    LG.setLineWidth(1)
    LG.polygon("line", points)
end

local function draw_stars(stars, x, y, width, h)
    local bw, bh = stars_size(stars)
    local left, top = x + width - bw, y + (h - bh) / 2
    for i = 1, stars.cap do
        star(left + (i - 0.5) * STAR_STEP, top + STAR_STEP / 2, i <= stars.star, stars.color)
    end
    Draw.text(stars.text or tostring(stars.star), left - 8, top + STAR_STEP, bw + 8, "right", STAR_TEXT, stars.color)
end

local function draw_rows(line, x, y, width)
    local h, row_step = TooltipBlocks.height(line, width), step(LABEL)
    local column = label_width(line.rows) + 10
    local value_x, value_w, align = x, width, "right"
    if line.stars ~= nil then
        local bw = stars_size(line.stars)
        value_x, value_w, align = x + column, width - column - bw - STAR_GAP, "left"
        draw_stars(line.stars, x, y, width, h)
    elseif line.align == "left" then              -- 기본 정보 표: 성급이 없어도 값을 이름 열 바로 뒤에 (무기와 같은 자리)
        value_x, value_w, align = x + column, width - column, "left"
    end
    local ry = y + (h - #line.rows * row_step) / 2
    for _, row in ipairs(line.rows) do
        Draw.text(row[1], x, ry, column, "left", LABEL, C.text_dim)
        local room = align == "left" and value_w or (width - column)
        local size = Draw.fit_size(row[2], room, VALUES) or VALUES[#VALUES]
        local offset = (Draw.font(LABEL):getHeight() - Draw.font(size):getHeight()) / 2
        Draw.text(row[2], value_x, ry + offset, value_w, align, size, row[3] or C.text)
        ry = ry + row_step
    end
    return y + h
end

-- 줄을 그리고 다음 y 를 돌려준다 (소제목 양옆 선은 소제목 글자와 같은 색 — rule 은 예전 호출 호환용으로 무시)
function TooltipBlocks.draw(line, x, y, width, _)
    if line.block == "title" then
        local _, rows = Draw.font(TITLE):getWrap(line.text, width)
        for _, row in ipairs(rows) do
            Draw.text(row, x, y, width, "center", TITLE, line.color or C.text)
            y = y + step(TITLE)
        end
        return y
    elseif line.block == "heading" then
        local font = Draw.font(HEADING)
        local tw = font:getWidth(line.text)
        local mid, cy = x + width / 2, y + font:getHeight() / 2 + 1
        Draw.set_color(line.color or HEADING_COLOR, 0.5)
        LG.setLineWidth(1)
        LG.line(x + 2, cy + 0.5, mid - tw / 2 - 8, cy + 0.5)
        LG.line(mid + tw / 2 + 8, cy + 0.5, x + width - 2, cy + 0.5)
        Draw.text(line.text, x, y + 1, width, "center", HEADING, line.color or HEADING_COLOR)
        return y + font:getHeight() + 2
    end
    return draw_rows(line, x, y, width)
end

return TooltipBlocks

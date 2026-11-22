-- ui/RichText.lua
-- 강조 표시가 섞인 여러 줄 안내 글 (튜토리얼 안내 띠 · ui/TutorialView). 규칙 없음 — 문구는 로케일, 그리기는 Draw.text.
--   "\n" = 의미 단위의 명시적 줄바꿈 · ^…^ = 조작 키 · 버튼(황금) · `…` = 핵심 행동 목표(밝은 양피지) — 표식은 그릴 때 지운다.
--   한 줄이 width 를 넘으면 낱말(공백) 단위로, 낱말 하나가 넘으면 글자 단위로 감싼다. 한 행의 높이 = 글꼴 높이 × line_height.
--   측정은 레이아웃 글꼴(Draw.font)로 해서 배율이 바뀌어도 줄바꿈이 같다.

local utf8 = require("utf8")
local Draw = require("ui.Draw")

local RichText = {}

local MARKS = { ["^"] = "key", ["`"] = "goal" }

-- 표식을 지운 글
function RichText.plain(text)
    return (text:gsub("[%^`]", ""))
end

-- 한 문단 → 조각 { text, style } (style = nil | "key" | "goal")
local function runs(paragraph)
    local out, style, buffer, on = {}, nil, {}, {}
    local function flush()
        if #buffer > 0 then
            out[#out + 1] = { text = table.concat(buffer), style = style }
            buffer = {}
        end
    end
    for _, code in utf8.codes(paragraph) do
        local char = utf8.char(code)
        local mark = MARKS[char]
        if mark ~= nil then                            -- 키 · 목표 표식은 따로 켜고 끈다 (목표 안의 키도 된다)
            flush()
            on[mark] = not on[mark]
            style = (on.key and "key") or (on.goal and "goal") or nil
        else
            buffer[#buffer + 1] = char
        end
    end
    flush()
    return out
end

-- 낱말 단위 토큰 (뒤 공백 포함)
local function tokens(text)
    local out = {}
    for word in text:gmatch("[^ ]+ *") do
        out[#out + 1] = word
    end
    if text:sub(1, 1) == " " then
        table.insert(out, 1, " ")
    end
    return out
end

-- 행 목록: 행 = { { text, style, x } … }
function RichText.layout(text, spec, width)
    local font = Draw.font(spec)
    local rows = {}
    for paragraph in (text .. "\n"):gmatch("(.-)\n") do
        local row, x = {}, 0
        local function push(piece, style)
            local w = font:getWidth(piece)
            if x > 0 and x + font:getWidth((piece:gsub(" +$", ""))) > width then
                rows[#rows + 1], row, x = row, {}, 0
                piece = piece:gsub("^ +", "")
                w = font:getWidth(piece)
            end
            row[#row + 1] = { text = piece, style = style, x = x }
            x = x + w
        end
        for _, run in ipairs(runs(paragraph)) do
            for _, word in ipairs(tokens(run.text)) do
                if font:getWidth(word) > width then          -- 너무 긴 낱말은 글자 단위로
                    for _, code in utf8.codes(word) do
                        push(utf8.char(code), run.style)
                    end
                else
                    push(word, run.style)
                end
            end
        end
        rows[#rows + 1] = row
    end
    return rows
end

function RichText.row_height(spec, line_height)
    return math.floor(Draw.font(spec):getHeight() * (line_height or 1) + 0.5)
end

function RichText.height(text, spec, width, line_height)
    return #RichText.layout(text, spec, width) * RichText.row_height(spec, line_height)
end

-- colors = { text, key, goal }. 그린 높이를 돌려준다
function RichText.draw(text, x, y, width, spec, colors, line_height, alpha)
    local rows, step = RichText.layout(text, spec, width), RichText.row_height(spec, line_height)
    local font = Draw.font(spec)
    for i, row in ipairs(rows) do
        for _, piece in ipairs(row) do
            local color = (piece.style and colors[piece.style]) or colors.text
            Draw.text(piece.text, x + piece.x, y + (i - 1) * step, font:getWidth(piece.text) + 4, "left", spec, color, alpha)
            if piece.style == "goal" then                -- 행동 목표: 은은한 밑줄
                local w = font:getWidth((piece.text:gsub(" +$", "")))
                local base = y + (i - 1) * step + font:getBaseline() + 2
                Draw.set_color(color, 0.45 * (alpha or 1))
                love.graphics.setLineWidth(1)
                love.graphics.line(x + piece.x, base, x + piece.x + w, base)
            end
        end
    end
    return #rows * step
end

return RichText

-- 새벽 일지 삽화. 원화를 자르지 않고 제목·자막·입력을 그림 바깥의 고정 영역에 둔다.
local Art = require("ui.StoryArt")
local Draw = require("ui.Draw")
local RoomBackdrop = require("ui.RoomBackdrop")
local Text = require("lib.text")
local I18n = require("systems.I18n")
local LG = love.graphics
local View = {}

local X, Y, W, H = 160, 46, 960, 540
local CAP_Y, CAP_H, CAP_W, BUTTON_Y = 591, 62, 1040, 659
local GOLD, MUTED = { 0.98, 0.79, 0.47 }, { 0.72, 0.56, 0.33 }
local PAPER, SPEECH = { 1, 0.95, 0.84 }, { 1, 0.85, 0.59 }
local TITLE = { "card_title", "story_large", "plate" }

function View.controls()
    return X, X + W, BUTTON_Y
end

function View.contains(x, y)
    return x >= X and x <= X + W and y >= Y and y <= CAP_Y + CAP_H
end

-- 긴 문장 끝에 한두 글자만 남는 것을 막기 위해 두 줄일 때는 행폭도 함께 맞춘다.
local function caption(line, rate)
    local quote = line:sub(1, 3) == "“" or line:sub(1, 3) == "‘" or line:sub(1, 1) == '"'
    for size = 25, 15, -1 do
        local spec = { role = "story", size = size }
        local font = Draw.font(spec)
        local width, natural = CAP_W, font:getWidth(line)
        if natural > CAP_W then
            local balanced = math.min(CAP_W, math.ceil(natural * 0.56))
            local _, split = font:getWrap(line, balanced)
            if #split == 2 then width = balanced end
        end
        local _, lines = font:getWrap(line, width)
        local h = font:getHeight() * (1 + (#lines - 1) * font:getLineHeight())
        if h <= CAP_H or size == 15 then
            return { line = line, font = spec, color = quote and SPEECH or PAPER,
                x = X + (W - width) / 2, y = CAP_Y + (CAP_H - h) / 2, width = width,
                hold = math.min(7, math.max(2.15, 0.9 + Text.length(line) / rate)) }
        end
    end
end

function View.captions(lines)
    local rows, rate = {}, I18n.language() == "ko" and 10 or 17
    for i, line in ipairs(lines) do rows[i] = caption(line, rate) end
    return rows
end

local function frame()
    Draw.set_color(MUTED, 0.72)
    LG.setLineWidth(1)
    LG.rectangle("line", X - 1.5, Y - 1.5, W + 3, H + 3)
    Draw.set_color(GOLD)
    LG.setLineWidth(2)
    for u = 0, 1 do
        for v = 0, 1 do
            local a, b = X - 4 + u * (W + 8), Y - 4 + v * (H + 8)
            LG.line(a + (1 - 2 * u) * 24, b, a, b, a, b + (1 - 2 * v) * 16)
        end
    end
end

local function header(heading, title)
    local size = Draw.fit_size(title, W - 350, TITLE)
    Draw.text(heading, X, 22 - Draw.font("value_small"):getHeight() / 2, 330, "left", "value_small", GOLD)
    Draw.text(title, X + 350, 22 - Draw.font(size):getHeight() / 2, W - 350, "right", size, PAPER)
    local a = X + Draw.font("value_small"):getWidth(heading) + 20
    local b = X + W - Draw.font(size):getWidth(title) - 20
    Draw.set_color(MUTED, 0.55)
    LG.setLineWidth(1)
    LG.line(a, 22.5, b, 22.5)
end

local function progress(shown, count)
    local y = BUTTON_Y + 22
    for i = 1, count do
        local x = X + W / 2 + 23 * (i - (count + 1) / 2)
        local r = i == shown and 5 or 3
        Draw.set_color(i <= shown and GOLD or MUTED, i <= shown and 1 or 0.72)
        LG.polygon(i <= shown and "fill" or "line", x - r, y, x, y - r, x + r, y, x, y + r)
    end
end

function View.draw(image, heading, title, rows, shown, elapsed, choosing)
    RoomBackdrop.draw("day")
    LG.setColor(0.038, 0.027, 0.033, 0.87)
    LG.rectangle("fill", 0, 0, 1280, 720)
    Art.draw(image, X, Y, W, H)
    frame()
    header(heading, title)
    local row = rows[shown]
    Draw.label_text(row.line, row.x, row.y, row.width, "center", row.font, row.color, math.min(1, 0.60 + elapsed * 3))
    if not choosing then progress(shown, #rows) end
end

return View

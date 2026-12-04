-- 기록 보관소의 본문. 문단을 감싼 다음 높이를 재고, 작은 글씨로도 길면 쪽을 나눈다.
local I18n = require("systems.I18n")
local Draw = require("ui.Draw")
local Parchment = require("ui.Parchment")
local Icons = require("ui.Icons")
local SealSigil = require("ui.SealSigil")

local Page = {}
local LG = love.graphics
local INK, RED = Parchment.INK, Parchment.RED_INK
local TITLE = { "card_title", { role = "display", size = 20 }, "button" }
local LEFT, BODY_Y = 34, 93

local function layout(rect, entry, size)
    local spec = { role = "story", size = size }
    local font = Draw.font(spec)
    local h, max = math.ceil(font:getHeight() * 1.28), rect.h - BODY_Y - 36
    local list, y = { {} }, 0
    for i, paragraph in ipairs(entry.lines) do
        local annotation = entry.body_count and i > entry.body_count
        local _, rows = font:getWrap(paragraph, rect.w - LEFT * 2)
        for _, text in ipairs(rows) do
            if y + font:getHeight() > max then
                list[#list + 1], y = {}, 0
            end
            local page = list[#list]
            page[#page + 1] = { text = text, y = y, annotation = annotation }
            y = y + h
        end
        y = y + 7
    end
    return { pages = list, spec = spec, current = 1 }
end

function Page.prepare(rect, entry)
    local book
    for size = 18, 15, -1 do
        book = layout(rect, entry, size)
        if #book.pages == 1 then break end
    end
    return book
end

function Page.turn(book, direction)
    if book then book.current = math.max(1, math.min(#book.pages, book.current + direction)) end
end

function Page.mousepressed(rect, book, x, y)
    if not book or #book.pages < 2 or y < rect.y + rect.h - 34 or y > rect.y + rect.h then return end
    local dx = x - (rect.x + rect.w / 2)
    if math.abs(dx) < 134 then Page.turn(book, dx < 0 and -1 or 1) end
end

local function locked(r, entry)
    local cx, cy = r.x + r.w / 2, r.y + r.h * 0.45
    Icons.draw("lock", cx, cy - 55, 45, INK, 0.7)
    Draw.text(entry.label, r.x + 30, cy - 4, r.w - 60, "center", "card_title", INK)
    Draw.text(entry.hint, r.x + 30, cy + 46, r.w - 60, "center", 17, INK)
end

function Page.draw(r, entry, book, time)
    Parchment.draw_paper(r, 1)
    Draw.set_color(Parchment.EDGE, 0.8)
    LG.setLineWidth(1)
    LG.rectangle("line", r.x + 9, r.y + 9, r.w - 18, r.h - 18)
    if not entry.open then return locked(r, entry) end
    local x, w = r.x + LEFT, r.w - LEFT * 2
    Draw.text(entry.label, x, r.y + 18, w, "left", 14, RED)
    Draw.text(entry.title, x, r.y + 39, w - 55, "left", Draw.fit_size(entry.title, w - 55, TITLE), INK)
    if entry.journal then
        SealSigil.draw(x + w - 20, r.y + 44, 17, 0.9, time, { glow = false, ink = false, color = RED })
    end
    Draw.set_color(Parchment.EDGE, 0.75)
    LG.setLineWidth(1)
    LG.line(x, r.y + 76, x + w, r.y + 76)
    for _, row in ipairs(book.pages[book.current]) do
        Draw.text(row.text, x, r.y + BODY_Y + row.y, w, "left", book.spec, row.annotation and RED or INK)
    end
    if #book.pages > 1 then
        local label = I18n.t("archive.pages", { current = book.current, total = #book.pages })
        Draw.text(label, x, r.y + r.h - 31, w, "center", "button", RED)
    elseif entry.journal then
        Draw.text(I18n.t("trace.journal.signature"), x, r.y + r.h - 36, w, "right", "button", RED)
    end
end

return Page

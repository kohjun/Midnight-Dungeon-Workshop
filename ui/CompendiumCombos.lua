-- 도감의 시너지 탭. 현재 배치는 표시만 하고, 기록은 실제 발동 이벤트로만 열린다.
local I18n = require("systems.I18n")
local Meta = require("systems.MetaProgression")
local Combos = require("systems.RelicCombos")
local Recipes = require("data.relic_combos")
local Draw = require("ui.Draw")
local Frame = require("ui.Frame")
local Icons = require("ui.Icons")
local ItemRenderer = require("ui.ItemRenderer")
local C = require("data.ui").color
local LG = love.graphics

local CompendiumCombos = {}
local LOCKED, FOUND = { 0.105, 0.098, 0.112 }, { 0.155, 0.125, 0.085 }
local GAP, HEADER = 7, 43
local BODY = { 17, 16, 15, 14 }

function CompendiumCombos.entries(workshop, rows)
    local active, icons, entries = {}, {}, {}
    if workshop then
        for _, pair in ipairs(Combos.pairs(workshop)) do active[pair.id] = true end
    end
    for _, row in ipairs(rows) do
        for _, cell in ipairs(row.entries) do icons[cell.id] = cell.item end
    end
    for i, id in ipairs(Recipes.order) do
        local found = Meta.has_combo(id)
        local key, examples = "combo." .. id, Recipes[id].examples
        entries[i] = {
            id = id, found = found, active = active[id],
            name = I18n.t(found and key .. ".name" or "compendium.combo_unknown"),
            condition = I18n.t(found and key .. ".condition" or "compendium.combo_clue"),
            text = I18n.t(key .. (found and ".effect" or ".hint")),
            a = found and icons[examples[1]], b = found and icons[examples[2]],
        }
    end
    return entries
end

local function draw_pair(entry, x, cy, time)
    for i = 0, 1 do
        local cx = x + 44 + i * 76
        Frame.inset(cx - 27, cy - 27, 54, 54, 7, LOCKED)
        if entry.found then
            ItemRenderer.draw(i == 0 and entry.a or entry.b, cx, cy, 47, { time = time, badges = false })
        else
            Icons.draw("lock", cx, cy, 21, C.text_dim, 0.65)
        end
    end
    Draw.label_text("+", x + 70, cy - 11, 24, "center", "button", entry.found and C.gold or C.text_dim)
end

function CompendiumCombos.draw(entries, area, time)
    local found, total = Meta.combo_counts()
    local x, y, w = area.x, area.y, area.w
    local height = math.floor((area.h - HEADER + GAP) / total) - GAP
    Draw.text(I18n.t("compendium.combo_count", { found = found, total = total }), x + 4, y, 255, "left", "button", C.gold)
    local help = I18n.t("compendium.combo_help")
    Draw.text(help, x + 260, y + 3, w - 264, "right", Draw.fit_size(help, w - 264, BODY), C.text)
    for i, entry in ipairs(entries) do
        local top = y + HEADER + (i - 1) * (height + GAP)
        local cy = top + height * 0.5
        Frame.inset(x, top, w, height, 10, entry.found and FOUND or LOCKED)
        draw_pair(entry, x, cy, time)
        local color = entry.found and C.gold or C.text_dim
        Draw.set_color(color, 0.35)
        LG.setLineWidth(1)
        LG.line(x + 360, top + 15, x + 360, top + height - 15)
        local tag = string.format("%02d", i)
        if entry.active then tag = tag .. "    " .. I18n.t("compendium.combo_ready") end
        Draw.text(tag, x + 166, cy - 24, 186, "left", "label", entry.active and C.good or C.text_dim)
        Draw.label_text(entry.name, x + 166, cy - 3, 186, "left", Draw.fit_size(entry.name, 186, { "button", 16, "label" }), color)
        local line_x, line_w = x + 382, w - 401
        Draw.text(entry.condition, line_x, cy - 25, line_w, "left", "label", entry.found and C.accent or C.text_dim)
        Draw.text(entry.text, line_x, cy - 1, line_w, "left", Draw.fit_size(entry.text, line_w, BODY), C.text)
    end
end

return CompendiumCombos

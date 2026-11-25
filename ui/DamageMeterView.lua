-- ui/DamageMeterView.lua
-- 딜미터 막대그래프 판 (systems/CombatMeter 를 읽기만 한다 — 그날 밤 진열장 · 장착 유물별, 주인공의 누적 피해).
--   draw(meter, rect, opts): opts = { rows = 보이는 줄 수, title, alpha, time, detail = 정산 그래프(넓은 칸 — 점유율 · 처치 수) }
--   줄 = [유물 그림(또는 주인공 망치)] 이름(+강화 · 성급) · 비율 막대(가장 큰 피해 = 가득) · 피해 수치 — 피해 내림차순.
--   판은 Frame.panel(→ ui/UiSkin panel_frame)로, 밤 레인 위에서는 반투명 (fill_alpha) — 전투를 가리지 않는다.

local I18n = require("systems.I18n")
local Draw = require("ui.Draw")
local Frame = require("ui.Frame")
local Icons = require("ui.Icons")
local ItemRenderer = require("ui.ItemRenderer")
local EvolutionText = require("ui.EvolutionText")
local UiSkin = require("ui.UiSkin")
local ITEMS = require("data.items")
local UI = require("data.ui")

local DamageMeterView = {}

local C = UI.color
local SIZE = UI.font_size
local PAD, HEAD, ROW = 12, 30, 22
local HERO_COLOR = { 0.95, 0.78, 0.38 }

local function row_name(entry)
    if entry.hero then
        return I18n.t("meter.hero")
    end
    local item = entry.item
    local name = (item.level > 0 and ("+" .. item.level .. " ") or "") .. I18n.item_name(item)
    if item:is_weapon() and item:star_level() >= 2 then
        name = name .. " · " .. EvolutionText.star_label(item)
    end
    return name
end

local function row_color(entry)
    if entry.hero then
        return HERO_COLOR
    end
    local archetype = ITEMS.archetypes[entry.item.proto.archetype]
    return archetype and archetype.color or C.accent
end

local function number(value)
    return tostring(math.floor(value + 0.5))
end

-- 줄 하나 (x, y = 줄 왼쪽 위, w = 줄 폭)
local function draw_row(entry, x, y, w, max, total, opts)
    local alpha = opts.alpha or 1
    local cx, cy = x + 10, y + ROW / 2
    if entry.hero then
        Icons.draw("hammer", cx, cy, 15, HERO_COLOR, alpha)
    else
        ItemRenderer.draw(entry.item, cx, cy, 19, { time = opts.time or 0, badges = false })
    end
    local name_w = opts.detail and 196 or math.floor(w * 0.36)
    local value_w = opts.detail and 150 or 58
    local name = row_name(entry)
    Draw.text(name, x + 24, y + 3, name_w, "left", Draw.fit_size(name, name_w, { SIZE.tiny, 12, 11 }), C.text, alpha)
    local bar_x = x + 28 + name_w
    local bar_w = w - (bar_x - x) - value_w - 6
    Draw.bar(bar_x, y + 7, bar_w, ROW - 13, max > 0 and entry.damage / max or 0, row_color(entry), { 0, 0, 0, 0.5 * alpha })
    local value = number(entry.damage)
    if opts.detail then        -- 정산 그래프: 피해 · 점유율 · 처치
        value = string.format("%s · %d%% · %d", value, total > 0 and math.floor(entry.damage / total * 100 + 0.5) or 0, entry.kills)
    end
    Draw.text(value, x + w - value_w, y + 3, value_w, "right", SIZE.tiny, C.gold, alpha)
end

function DamageMeterView.draw(meter, rect, opts)
    opts = opts or {}
    local alpha = opts.alpha or 1
    Frame.panel(rect.x, rect.y, rect.w, rect.h, { style = "dark", fill_alpha = opts.detail and 0.96 or 0.62, alpha = alpha })
    local title = opts.title or I18n.t("meter.title")
    Draw.text(title, rect.x + PAD, rect.y + 8, rect.w - PAD * 2, "left", "button", C.gold, alpha)
    local rows, max = meter:rows(opts.rows)
    local x, w = rect.x + PAD, rect.w - PAD * 2
    for i, entry in ipairs(rows) do
        draw_row(entry, x, rect.y + HEAD + (i - 1) * ROW, w, max, meter.total, opts)
    end
    if #rows == 0 then
        Draw.text(I18n.t("meter.empty"), x, rect.y + HEAD + 4, w, "center", "button", C.text_dim, alpha)
    end
    local foot = rect.y + rect.h - 24
    if not UiSkin.divider(x, foot - 3, w, C.accent, 0.4 * alpha) then
        Draw.set_color(C.accent, 0.4 * alpha)
        love.graphics.setLineWidth(1)
        love.graphics.line(x, foot - 3, x + w, foot - 3)
    end
    Draw.text(I18n.t("meter.total", { damage = number(meter.total), kills = meter.kills }), x, foot, w, "right", SIZE.tiny,
        C.text_dim, alpha)
end

return DamageMeterView

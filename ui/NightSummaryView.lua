-- ui/NightSummaryView.lua
-- 새벽 정산의 [피해 그래프] — 그 밤의 빌드가 어떻게 돌아갔는지 보는 분석판 (ui/DawnSummary 가 정산 위에 펼친다).
-- systems/CombatMeter 를 읽기만 한다 (split · share — 계산은 시스템, 여기는 그리기).
--   위 요약 카드 3장(구분선으로 나눈 칸): 총 피해 · 처치 · MVP(가장 많이 준 유물 또는 주인공 — 그림 · 이름 · 피해 · 점유율, 금빛 테)
--   열 머리: # · 이름 · 피해 막대 · 피해 · 점유율 · 처치
--   줄마다: 순위 배지(1 금 · 2 은 · 3 동) · 그림(주인공 = 망치) + 속성 색 띠 · 이름(+강화 · 성급 점, 주인공은 전용 색) ·
--   1위 기준 비례 막대(바탕 트랙 + 채움 + 끝 하이라이트) · 피해 · 점유율 % · 처치 — 교차 줄 바탕 + 얇은 구분선.
--   줄이 넘치면 위 줄들 + "그 외 N" 합산 줄 하나 (깨지지 않게). 판은 Frame.panel(→ UiSkin panel_frame), 구분선은 UiSkin divider.
--   draw(meter, rect, opts): opts = { title, alpha, time }

local I18n = require("systems.I18n")
local Draw = require("ui.Draw")
local Frame = require("ui.Frame")
local Icons = require("ui.Icons")
local ItemRenderer = require("ui.ItemRenderer")
local EvolutionText = require("ui.EvolutionText")
local UiSkin = require("ui.UiSkin")
local ITEMS = require("data.items")
local UI = require("data.ui")

local NightSummaryView = {}

local LG = love.graphics
local C = UI.color
local SIZE = UI.font_size
local PAD, HEAD, CARD_H, COL_H, ROW = 16, 34, 62, 22, 30
local HERO_COLOR = { 0.95, 0.78, 0.38 }
local RANK = { { 1.0, 0.82, 0.30 }, { 0.80, 0.82, 0.88 }, { 0.82, 0.55, 0.32 } }
-- 열 (줄 폭 기준 비율 · 정렬): 순위 · 이름 · 막대 · 피해 · 점유율 · 처치
local COLS = { rank = 30, name = 210, damage = 82, share = 60, kills = 52 }
NightSummaryView.ROW = ROW

local function number(value)
    return tostring(math.floor(value + 0.5))
end

local function divider(x, y, w, alpha)
    if not UiSkin.divider(x, y, w, C.accent, 0.45 * alpha) then
        Draw.set_color(C.accent, 0.4 * alpha)
        LG.setLineWidth(1)
        LG.line(x, y + 0.5, x + w, y + 0.5)
    end
end

local function entry_color(entry)
    if entry.hero then
        return HERO_COLOR
    end
    local archetype = ITEMS.archetypes[entry.item.proto.archetype]
    return archetype and archetype.color or C.accent
end

local function entry_name(entry)
    if entry.hero then
        return I18n.t("meter.hero")
    end
    local item = entry.item
    return (item.level > 0 and ("+" .. item.level .. " ") or "") .. I18n.item_name(item)
end

local function draw_icon(entry, cx, cy, size, time, alpha)
    if entry.hero then
        Icons.draw("hammer", cx, cy, size * 0.8, HERO_COLOR, alpha)
    else
        ItemRenderer.draw(entry.item, cx, cy, size, { time = time or 0, badges = false })
    end
end

-- 열 왼쪽 x 들 (x = 줄 왼쪽, w = 줄 폭)
local function columns(x, w)
    local c = { rank = x + 4 }
    c.icon = c.rank + COLS.rank
    c.name = c.icon + 28
    c.kills = x + w - COLS.kills
    c.share = c.kills - COLS.share
    c.damage = c.share - COLS.damage
    c.bar = c.name + COLS.name
    c.bar_w = c.damage - 12 - c.bar
    return c
end

local function card(x, y, w, label, alpha, gold)
    Frame.inset(x, y, w, CARD_H, 8)
    if gold then
        Draw.set_color(C.gold, 0.85 * alpha)
        LG.setLineWidth(1.5)
        LG.rectangle("line", x + 0.5, y + 0.5, w - 1, CARD_H - 1, 8, 8)
    end
    Draw.text(label, x + 12, y + 8, w - 24, "left", "label", gold and C.gold or C.text_dim, alpha)
end

local function draw_summary(meter, x, y, w, opts)
    local alpha, gap = opts.alpha or 1, 10
    local small = (w - gap * 2) * 0.27
    local big = w - small * 2 - gap * 2
    card(x, y, small, I18n.t("meter.sum_damage"), alpha)
    Draw.text(number(meter.total), x + 12, y + 26, small - 24, "left", "value", C.gold, alpha)
    card(x + small + gap, y, small, I18n.t("meter.sum_kills"), alpha)
    Draw.text(tostring(meter.kills), x + small + gap + 12, y + 26, small - 24, "left", "value", C.text, alpha)
    local mx = x + small * 2 + gap * 2
    card(mx, y, big, I18n.t("meter.mvp"), alpha, true)
    local rows = meter:rows(1)
    local top = rows[1]
    if top == nil then
        Draw.text(I18n.t("meter.empty"), mx + 12, y + 28, big - 24, "left", "button", C.text_dim, alpha)
        return
    end
    draw_icon(top, mx + 30, y + 40, 30, opts.time, alpha)
    local name = entry_name(top)
    local name_w = big - 170
    Draw.text(name, mx + 52, y + 29, name_w, "left", Draw.fit_size(name, name_w, { "item_name", "button", SIZE.tiny }),
        top.hero and HERO_COLOR or C.text, alpha)
    Draw.text(number(top.damage), mx + big - 112, y + 14, 100, "right", "value_small", C.gold, alpha)
    Draw.text(I18n.t("meter.share", { pct = meter:share(top.damage) }), mx + big - 112, y + 36, 100, "right", "label", C.text_dim, alpha)
end

local function draw_header(c, y, alpha)
    local color = C.text_dim
    Draw.text(I18n.t("meter.col_rank"), c.rank, y, COLS.rank - 4, "center", "label", color, alpha)
    Draw.text(I18n.t("meter.col_name"), c.name, y, COLS.name, "left", "label", color, alpha)
    Draw.text(I18n.t("meter.col_damage"), c.damage, y, COLS.damage, "right", "label", color, alpha)
    Draw.text(I18n.t("meter.col_share"), c.share, y, COLS.share, "right", "label", color, alpha)
    Draw.text(I18n.t("meter.col_kills"), c.kills, y, COLS.kills, "right", "label", color, alpha)
end

local function draw_bar(x, y, w, ratio, color, alpha)
    local h = 10
    Draw.set_color({ 0, 0, 0 }, 0.55 * alpha)                               -- 트랙
    LG.rectangle("fill", x, y, w, h, h / 2, h / 2)
    Draw.set_color(C.panel_border, 0.5 * alpha)
    LG.setLineWidth(1)
    LG.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1, h / 2, h / 2)
    local fill = math.max(h, w * math.max(0, math.min(1, ratio)))
    Draw.set_color(color, 0.9 * alpha)                                      -- 채움
    LG.rectangle("fill", x, y, fill, h, h / 2, h / 2)
    Draw.set_color({ 1, 1, 1 }, 0.22 * alpha)                               -- 위 광택
    LG.rectangle("fill", x + 2, y + 1.5, fill - 4, 2.5, 1, 1)
    Draw.set_color({ 1, 0.96, 0.85 }, 0.85 * alpha)                         -- 끝 하이라이트
    LG.circle("fill", x + fill - h / 2, y + h / 2, h / 2 - 1.5, 12)
end

local function rank_badge(rank, cx, cy, alpha)
    local color = RANK[rank]
    if color ~= nil then
        Draw.set_color(color, alpha)
        LG.circle("fill", cx, cy, 10, 20)
        Draw.text(tostring(rank), cx - 10, cy - 8, 20, "center", "button_small", { 0.12, 0.08, 0.04 }, alpha)
    else
        Draw.text(tostring(rank), cx - 12, cy - 8, 24, "center", "button_small", C.text_dim, alpha)
    end
end

local function draw_row(meter, entry, rank, c, x, y, w, max, opts)
    local alpha, cy = opts.alpha or 1, y + ROW / 2
    if rank % 2 == 0 then
        Draw.set_color({ 1, 1, 1 }, 0.04 * alpha)                           -- 교차 줄 바탕
        LG.rectangle("fill", x, y, w, ROW, 4, 4)
    end
    Draw.set_color(C.panel_border, 0.35 * alpha)                            -- 얇은 구분선
    LG.setLineWidth(1)
    LG.line(x + 4, y + ROW - 0.5, x + w - 4, y + ROW - 0.5)
    if entry.others == nil then
        rank_badge(rank, c.rank + (COLS.rank - 4) / 2, cy, alpha)
    else
        Draw.text("…", c.rank, cy - 9, COLS.rank - 4, "center", "button", C.text_dim, alpha)
    end
    local color = entry.color or entry_color(entry)
    Draw.set_color(color, alpha)                                            -- 속성 색 띠
    LG.rectangle("fill", c.icon - 6, y + 6, 3, ROW - 12, 1.5, 1.5)
    if entry.others == nil then
        draw_icon(entry, c.icon + 10, cy, 22, opts.time, alpha)
    end
    local name = entry.others and I18n.t("meter.others", { count = entry.others }) or entry_name(entry)
    local name_color = entry.hero and HERO_COLOR or (entry.others and C.text_dim or C.text)
    local star = not entry.hero and entry.item ~= nil and entry.item:is_weapon() and entry.item:star_level() >= 2
    local name_w = COLS.name - (star and 34 or 4)
    local size = Draw.fit_size(name, name_w, { "button", SIZE.tiny, 12 })
    Draw.text(name, c.name, cy - Draw.font(size):getHeight() / 2, name_w, "left", size, name_color, alpha)
    if star then
        EvolutionText.draw_pips(entry.item, c.name + COLS.name - 18, cy, 44)
    end
    draw_bar(c.bar, cy - 5, c.bar_w, max > 0 and entry.damage / max or 0, color, alpha)
    local font = Draw.font("button")
    local ty = cy - font:getHeight() / 2
    Draw.text(number(entry.damage), c.damage, ty, COLS.damage, "right", "button", C.gold, alpha)
    Draw.text(I18n.t("meter.share", { pct = meter:share(entry.damage) }), c.share, ty, COLS.share, "right", "button", C.text, alpha)
    Draw.text(tostring(entry.kills), c.kills, ty, COLS.kills, "right", "button", C.text_dim, alpha)
end

-- 이 판에 들어가는 줄 수 (rect 높이)
function NightSummaryView.capacity(rect)
    return math.max(1, math.floor((rect.h - HEAD - CARD_H - 18 - COL_H - PAD) / ROW))
end

function NightSummaryView.draw(meter, rect, opts)
    opts = opts or {}
    local alpha = opts.alpha or 1
    Frame.panel(rect.x, rect.y, rect.w, rect.h, { style = "dark", fill_alpha = 0.97, alpha = alpha })
    local x, w = rect.x + PAD, rect.w - PAD * 2
    Draw.text(opts.title or I18n.t("meter.title"), x, rect.y + 10, w, "left", "item_name", C.gold, alpha)
    local y = rect.y + HEAD
    draw_summary(meter, x, y, w, opts)
    y = y + CARD_H + 10
    divider(x, y, w, alpha)
    local c = columns(x, w)
    draw_header(c, y + 6, alpha)
    y = y + 8 + COL_H
    local list, max, others = meter:split(NightSummaryView.capacity(rect))
    for rank, entry in ipairs(list) do
        draw_row(meter, entry, rank, c, x, y + (rank - 1) * ROW, w, max, opts)
    end
    if others ~= nil then
        local row = { others = others.count, damage = others.damage, kills = others.kills, color = C.text_dim }
        draw_row(meter, row, #list + 1, c, x, y + #list * ROW, w, max, opts)
    end
    if #list == 0 then
        Draw.text(I18n.t("meter.empty"), x, y + 8, w, "center", "button", C.text_dim, alpha)
    end
end

return NightSummaryView

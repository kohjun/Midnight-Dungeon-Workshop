-- ui/FurnaceCostRow.lua
-- 용광로 안내판(ui/FurnaceView)의 비용 줄: 큰 "+4 → +5"(다음 등급 색) · [금화] 골드 칩 · [숫돌] 연마석 칩 · 보유 n.
-- 칩 아이콘은 상단 HUD 와 같은 원화(icon_gold · icon_stone — ui/HudStatus.symbol, 없으면 코드 심볼), 칩 상자는 숫자 글자에 맞춰 잰다.
-- 한 줄이 안내판 폭 안에 들어가는 가장 큰 글자 단계를 고르고(layout), 가장 작은 단계에서도 모자라면 '보유 n' 을 뺀다.
-- 규칙 계산 없음 — 비용은 systems/Forge 에 묻는다.

local I18n = require("systems.I18n")
local Draw = require("ui.Draw")
local ForgeTier = require("ui.ForgeTier")
local HudStatus = require("ui.HudStatus")
local UI = require("data.ui")

local FurnaceCostRow = {}

local C = UI.color
local LG = love.graphics
local INK = { 0.03, 0.02, 0.02 }
local ROW_SIZES = { { 24, 17 }, { 22, 16 }, { 20, 15 }, { 18, 14 } }      -- { 단계 글자, 칩 숫자 }
local CHIP_ICON, CHIP_H = 18, 26      -- 칩 아이콘 · 칩 높이
local GAP = { step = 10, chip = 6, have = 5 }
FurnaceCostRow.CHIP_H = CHIP_H

local function chip_width(font, text)
    return 5 + CHIP_ICON + 4 + font:getWidth(text) + 8
end

-- texts = { step, gold, stones?, have? } → { step_spec, chip_spec, width, parts = { { kind, x, w } … } } (x 는 안내판 왼쪽 기준)
function FurnaceCostRow.layout(texts, width)
    local have_font = Draw.font("label")
    local plan
    for _, sizes in ipairs(ROW_SIZES) do
        local step_spec, chip_spec = { role = "ui", size = sizes[1] }, { role = "ui", size = sizes[2] }
        local chip_font = Draw.font(chip_spec)
        local parts, x = {}, 0
        local function add(kind, w, gap)
            x = x + (#parts > 0 and gap or 0)
            parts[#parts + 1] = { kind = kind, x = x, w = w }
            x = x + w
        end
        add("step", Draw.font(step_spec):getWidth(texts.step), 0)
        add("gold", chip_width(chip_font, texts.gold), GAP.step)
        if texts.stones ~= nil then
            add("stones", chip_width(chip_font, texts.stones), GAP.chip)
        end
        local fits = x <= width
        if texts.have ~= nil and x + GAP.have + have_font:getWidth(texts.have) <= width then
            add("have", have_font:getWidth(texts.have), GAP.have)
        end
        plan = { step_spec = step_spec, chip_spec = chip_spec, parts = parts, width = x }
        if fits and (texts.have == nil or parts[#parts].kind == "have") then
            return plan
        end
    end
    return plan                     -- 가장 작은 글자 (보유 줄은 자리가 없으면 뺀다)
end

-- 다음 강화의 비용 줄 글자 (연마석이 안 드는 단계는 연마석 칩 · 보유 줄 없음)
function FurnaceCostRow.texts(workshop, item)
    local gold, stones = workshop.forge:cost(item)
    local texts = { step = I18n.t("bench.forge_step", { from = item.level, to = item.level + 1 }), gold = tostring(gold) }
    if stones > 0 then
        texts.stones, texts.have = tostring(stones), I18n.t("bench.forge_have", { have = workshop.tempering_stones })
    end
    return texts, gold, stones
end

-- [심볼] 숫자 칩: 먹 바탕 + 색 테두리 · 아이콘 · 숫자 (cy = 줄 가운데)
local function chip(symbol, text, x, w, cy, color, spec)
    local font = Draw.font(spec)
    Draw.set_color(INK, 0.85)
    LG.rectangle("fill", x, cy - CHIP_H / 2, w, CHIP_H, 5, 5)
    Draw.set_color(color, 0.7)
    LG.setLineWidth(1)
    LG.rectangle("line", x + 0.5, cy - CHIP_H / 2 + 0.5, w - 1, CHIP_H - 1, 5, 5)
    HudStatus.symbol(symbol, x + 5 + CHIP_ICON / 2, cy, CHIP_ICON)
    Draw.label_text(text, x + 5 + CHIP_ICON + 4, cy - font:getHeight() / 2, font:getWidth(text) + 4, "left", spec, color)
end

-- 안내판 왼쪽 x · 줄 가운데 cy · 폭 width 에 비용 줄을 그린다
function FurnaceCostRow.draw(workshop, item, x0, cy, width)
    local texts, gold, stones = FurnaceCostRow.texts(workshop, item)
    local row = FurnaceCostRow.layout(texts, width)
    local tier = ForgeTier.of(item.level + 1)
    for _, part in ipairs(row.parts) do
        local x = x0 + part.x
        if part.kind == "step" then
            Draw.label_text(texts.step, x, cy - Draw.font(row.step_spec):getHeight() / 2, part.w + 4, "left", row.step_spec,
                tier and tier.color or C.text)
        elseif part.kind == "gold" then
            chip("coin", texts.gold, x, part.w, cy, workshop.gold < gold and C.danger or C.gold, row.chip_spec)
        elseif part.kind == "stones" then
            chip("whetstone", texts.stones, x, part.w, cy, workshop.tempering_stones < stones and C.danger or C.stone, row.chip_spec)
        else
            Draw.label_text(texts.have, x, cy - Draw.font("label"):getHeight() / 2, part.w + 4, "left", "label", C.text_dim)
        end
    end
    return row
end

return FurnaceCostRow

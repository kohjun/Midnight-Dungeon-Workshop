-- ui/Tooltip.lua
-- 유물 호버 툴팁: [이름·등급·분류] — [공격력·연사·방어구 스탯·내구도·오염·결함·가격/일일 수익] — [설명·시너지 보너스·스킬]
-- — [배치 안내] 네 영역을 ui/TooltipBox 가 얇은 구분선 · 문단 여백 · 넉넉한 행간으로 나눠 그린다.
-- '스승의 흔적' 캠페인의 봉인 공명 슬롯(ui/ResonanceView): 슬롯 위 유물이면 슬롯 이름·점화 상태·조건 줄을 덧붙이고,
-- 빈 슬롯이면 슬롯 안내만 담은 작은 상자를 띄운다.

local I18n = require("systems.I18n")
local Draw = require("ui.Draw")
local ItemStatus = require("ui.ItemStatus")
local ResonanceView = require("ui.ResonanceView")
local ConduitView = require("ui.ConduitView")
local HeroText = require("ui.HeroText")
local AwakenText = require("ui.AwakenText")
local TooltipBox = require("ui.TooltipBox")
local EvolutionText = require("ui.EvolutionText")
local ItemValuation = require("systems.ItemValuation")
local BALANCE = require("data.balance")
local ITEMS = require("data.items")
local LAYOUT = require("data.layout")
local UI = require("data.ui")

local Tooltip = {}

local C = UI.color
local SEAL_COLOR = { 0.70, 0.84, 1.0 }      -- 스승의 은빛 인장 줄 (은청색)
local SIZE = UI.font_size
local FIT_MARGIN, COLUMN_GAP = 12, 8        -- 화면보다 긴 툴팁: 위아래 여백 · 두 상자 사이

local function percent_bonus(mult)
    local percent = math.floor((mult - 1) * 100 + 0.5)
    if percent == 0 then
        return ""
    end
    return string.format(" (%+d%%)", percent)
end

local function add(lines, text, color, size, section)
    lines[#lines + 1] = { text = text, color = color or C.text, size = size or SIZE.small, section = section }
end

local function grade_line(item)
    if item.revealed.grade then
        return I18n.t("tooltip.grade", { grade = I18n.grade(item.grade) }), item:grade_info().color
    end
    return I18n.t("tooltip.grade_unknown", { grade = I18n.grade(item.claimed_grade) }), C.text_dim
end

local function flaw_line(item)
    local flaw = item:flaw_info()
    if flaw ~= nil and item.revealed.flaw and item:is_armor() then      -- 방어구의 결함은 효과가 다르다
        return I18n.t("hero.flaws." .. item.flaw), C.danger
    elseif flaw ~= nil and item.revealed.flaw then
        local prefix = "flaws." .. item.flaw
        return I18n.t("tooltip.flaw", { name = I18n.t(prefix .. ".name"), summary = I18n.t(prefix .. ".summary") }), C.danger
    elseif item.revealed.complete then
        return I18n.t("tooltip.flaw_none"), C.good
    end
    return I18n.t("tooltip.flaw_unknown"), C.text_dim
end

local function combat_lines(lines, item, stat)
    if not item:is_weapon() then
        return
    end
    local attack = stat and stat.attack or item:attack()
    local rate = stat and stat.fire_rate or item:fire_rate()
    add(lines, I18n.t("tooltip.attack", {
        value = string.format("%.1f", attack), bonus = stat and percent_bonus(stat.attack_mult) or "",
    }), nil, nil, "stats")
    add(lines, I18n.t("tooltip.fire_rate", {
        value = string.format("%.2f", rate), bonus = stat and percent_bonus(stat.rate_mult) or "",
    }), nil, nil, "stats")
end

-- 손님 유물 = 제시가 / 내 유물 = 기준 가치 · 처분가(일반 판매 50%) + 일일 수익
local function price_line(lines, item, stat, workshop)
    if not item.owned then
        add(lines, I18n.t("tooltip.asking_price", { price = item:asking_price() }), C.gold, SIZE.body, "stats")
        return
    end
    add(lines, I18n.t("tooltip.value_sale", { value = math.floor(ItemValuation.base_value(item) + 0.5),
        price = workshop:sale_price(item) }), C.gold, nil, "stats")
    if not item:is_armor() then
        local key = stat and "tooltip.income" or "tooltip.income_shelf"
        add(lines, I18n.t(key, { income = stat and stat.income or item:base_income() }), C.gold, nil, "stats")
    end
end

-- stat: 그리드 위 유물이면 Grid.compute_stats 결과 항목, 아니면 nil. workshop: 판매가 계산용
-- 줄 { text, color, size, section } — section: "head"(이름 · 등급 · 분류) · "stats"(공격 · 연사 · 방어구 스탯 · 내구도 · 오염 ·
-- 결함 · 가격) · "effects"(설명 · 시너지 · E 스킬 · 봉인 슬롯 · 중앙 코어) · "hint"(3분류 배치 안내) — ui/TooltipBox 가 영역마다 구분선
function Tooltip.lines(item, stat, workshop)
    local lines = {}
    local name_color = item.revealed.grade and item:grade_info().color or C.text
    local name = I18n.item_name(item)
    if item.level > 0 then
        name = I18n.t("tooltip.name_level", { name = name, level = item.level })
    end
    add(lines, name, name_color, "tooltip_name", "head")
    local grade, grade_color = grade_line(item)
    add(lines, grade, grade_color, nil, "head")
    if item:is_armor() then
        add(lines, HeroText.category_line(item), C.text_dim, nil, "head")
    else
        add(lines, I18n.t("tooltip.category", {
            category = I18n.t("categories." .. item:role()), element = I18n.t("elements." .. item.element),
        }), C.text_dim, nil, "head")
    end
    local archetype = ITEMS.archetypes[item.proto.archetype]
    if archetype ~= nil then
        add(lines, I18n.t("tooltip.archetype", { name = I18n.t("archetypes." .. item.proto.archetype) }), archetype.color, nil, "head")
    end
    combat_lines(lines, item, stat)
    for _, line in ipairs(item:is_armor() and HeroText.armor_lines(item) or {}) do    -- 방어구: 체력 · 방어 · 이속 심볼 칩
        if line.chips ~= nil then
            lines[#lines + 1] = line
        else
            add(lines, line.text, line.color, nil, "stats")
        end
    end
    if item.owned then          -- 내구도 72% + 상태 (마모 위험 · 완전 마모 · 불멸)
        local state = item:durability_state()
        add(lines, I18n.t("tooltip.durability_" .. state, { pct = math.floor(item.durability + 0.5) }),
            ItemStatus.gauge_color(item), nil, "stats")
    end
    if item.cleaned then
        local mult = item.clean_mult or BALANCE.appraisal.clean_mult
        add(lines, I18n.t("tooltip.cleaned", { mult = string.format("%.2g", mult) }), C.good, nil, "stats")
    else
        add(lines, I18n.t("tooltip.contamination", { percent = math.ceil(item.contamination) }), C.accent, nil, "stats")
    end
    local flaw, flaw_color = flaw_line(item)
    add(lines, flaw, flaw_color, nil, "stats")
    for _, line in ipairs(EvolutionText.stat_lines(item, workshop)) do      -- 무기 성급 · 게이지 · 결함의 진화 · 이웃 마모 규칙
        lines[#lines + 1] = line
    end
    if item.silver_seal ~= nil and item.revealed.seal then        -- '스승의 흔적' 은빛 인장 (UV 로 찾은 것만)
        add(lines, I18n.t("trace.seal.tag") .. "\n" .. I18n.t(item.silver_seal.claimed and "trace.seal.claimed"
            or "trace.seal.tag_value"), SEAL_COLOR, nil, "stats")
    end
    price_line(lines, item, stat, workshop)
    add(lines, I18n.item_description(item), C.text_dim, nil, "effects")
    for _, line in ipairs(EvolutionText.effect_lines(item)) do               -- 1성 잠김 · 3성 분기 · 4성 스킬
        lines[#lines + 1] = line
    end
    if stat ~= nil then
        for _, bonus in ipairs(stat.bonuses) do
            add(lines, I18n.t("tooltip.bonus", { text = bonus }), C.link_boost, nil, "effects")
        end
    end
    local area, index = nil, nil
    if workshop ~= nil then
        area, index = workshop.inventory:locate(item)
    end
    for _, line in ipairs(area == "grid" and ResonanceView.slot_lines(workshop, index, item) or {}) do
        add(lines, line.text, line.color, line.size, "effects")     -- 봉인 공명 슬롯 위 유물: 슬롯 · 점화 상태 · 조건
    end
    for _, line in ipairs(area == "grid" and ConduitView.core_lines(index) or {}) do
        add(lines, line.text, line.color, line.size, "effects")     -- 정중앙 직접 동조 슬롯 (중앙 코어)
    end
    for _, line in ipairs(AwakenText.tooltip_lines(item)) do        -- 강화 돌파 각성 (황금 영역)
        lines[#lines + 1] = line
    end
    add(lines, HeroText.place_line(item), C.text_dim, nil, "hint")       -- 3분류 배치 안내
    return lines
end

function Tooltip.draw(item, stat, pointer_x, pointer_y, workshop)
    local accent = item.revealed.grade and ITEMS.grades[item.grade].color or C.panel_border
    Tooltip.draw_box(Tooltip.lines(item, stat, workshop), pointer_x, pointer_y, accent)
end

-- 화면 높이를 넘는 툴팁 (진열장 · 결함 · 시너지 · 봉인 슬롯 · 각성이 한꺼번에 붙은 유물) 대비:
-- 영역 목록을 높이가 비슷한 두 묶음으로 나눠 나란히 두 상자로 그리고, 그래도 넘치면 한 항목씩 나눈 줄("\n")을
-- 얇은 세로 구분선(" | ") 한 행으로 접는다 — 상자가 화면 밖으로 나가지 않게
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

local function draw_columns(sections, pointer_x, pointer_y, accent, limit)
    local layout = LAYOUT.tooltip
    local width, pad, off = layout.width, layout.padding, layout.offset
    local left, right = split(sections, width, pad)
    local hl, hr = TooltipBox.measure(left, width, pad), TooltipBox.measure(right, width, pad)
    if math.max(hl, hr) > limit then
        left, right = fold(left), fold(right)
        hl, hr = TooltipBox.measure(left, width, pad), TooltipBox.measure(right, width, pad)
    end
    local total, h = width * 2 + COLUMN_GAP, math.max(hl, hr)
    local x, y = TooltipBox.place(pointer_x, pointer_y, total, h, off)
    x, y = math.min(x, LAYOUT.screen.w - 9 - total), math.max(6, math.min(y, LAYOUT.screen.h - 7 - h))
    TooltipBox.draw(left, x - off, y - off, width, pad, "ink", accent)            -- 커서 자리 = 상자 자리 - offset
    TooltipBox.draw(right, x + width + COLUMN_GAP - off, y - off, width, pad, "ink", accent)
    return x, y, total, h
end

-- 줄 목록 { text, color, size, section } 을 커서 옆 상자에 (accent = 위 띠·테두리 색, ui/TooltipBox). section 이 없는 줄 목록
-- (빈 봉인 슬롯 · 중앙 코어 안내 · 포탈 HUD)은 첫 줄을 제목 영역, 나머지를 본문 영역으로 나눈다
function Tooltip.draw_box(lines, pointer_x, pointer_y, accent)
    local layout = LAYOUT.tooltip
    if lines[1] ~= nil and lines[1].section == nil then
        for i, line in ipairs(lines) do
            line.section = i == 1 and "head" or (line.section or "body")
        end
    end
    local sections, limit = TooltipBox.group(lines), LAYOUT.screen.h - FIT_MARGIN
    if #sections > 1 and TooltipBox.measure(sections, layout.width, layout.padding) > limit then
        return draw_columns(sections, pointer_x, pointer_y, accent, limit)
    end
    return TooltipBox.draw(sections, pointer_x, pointer_y, layout.width, layout.padding, "ink", accent)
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

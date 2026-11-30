-- ui/ItemTooltip.lua
-- 유물 툴팁의 줄 목록 (그리기는 ui/Tooltip · ui/TooltipBox · ui/TooltipBlocks — 규칙 계산 없음).
--   본 카드 : [이름 — 가운데 제목] — [기본 정보: 등급 · 분류 · 속성 · 아키타입 표 + 오른쪽 성급 별] — [능력치: 공격력 · 연사 ·
--             진화 게이지 · 내구도 상태(마모 위험 · 완전 마모 · 불멸만) · 결함과 그 효과] — [가치: 기준 가치 · 처분가 · 일일 수익 /
--             손님 유물은 제시 가격] — [효과: 설명 · 진화 특성 · 은빛 인장 · 봉인 슬롯 · 중앙 코어] — [각성: 황금 영역]
--             영역마다 가운데 소제목 (tooltip.sections.*). 내구도 % · 오염도는 적지 않는다 (오염도는 작업대 감정 꼬리표에서 본다)
--   시너지 카드 (진열장 위 유물만 — ui/Tooltip 이 본 카드 오른쪽에): 공격 · 연사 · 수익 · 마모 배율 + 이웃이 준 보너스 줄,
--             없으면 "시너지 효과 없음"

local I18n = require("systems.I18n")
local Wear = require("systems.Wear")
local HeroText = require("ui.HeroText")
local AwakenText = require("ui.AwakenText")
local EvolutionText = require("ui.EvolutionText")
local ResonanceView = require("ui.ResonanceView")
local ConduitView = require("ui.ConduitView")
local ItemValuation = require("systems.ItemValuation")
local ITEMS = require("data.items")
local EVOLUTION = require("data.weapon_evolution")
local UI = require("data.ui")

local ItemTooltip = {}

local C = UI.color
local SIZE = UI.font_size
local SEAL_COLOR = { 0.70, 0.84, 1.0 }       -- 스승의 은빛 인장 줄 (은청색)
local FLAW_INDENT = 10
ItemTooltip.LOCKED = { 0.47, 0.47, 0.51 }   -- 잠긴 특성(1성 무기의 설명) — 흐릿한 회색

local function label(key)
    return I18n.t("tooltip.label." .. key)
end

local function add(lines, text, color, section, extra)
    local line = { text = text, color = color or C.text, size = SIZE.small, section = section }
    for key, value in pairs(extra or {}) do
        line[key] = value
    end
    lines[#lines + 1] = line
end

local function heading(lines, key, section)
    lines[#lines + 1] = { block = "heading", text = I18n.t("tooltip.sections." .. key), section = section }
end

local function gold(value)
    return I18n.t("tooltip.gold_value", { value = math.floor(value + 0.5) })
end

-- 기본 정보 표: 등급 · 분류 (· 부위) · 속성 · 아키타입 + 무기의 성급 별
local function info_block(item)
    local rows = {}
    if item.revealed.grade then
        rows[#rows + 1] = { label("grade"), I18n.grade(item.grade), item:grade_info().color }
    else
        rows[#rows + 1] = { label("grade"), I18n.t("tooltip.grade_claim", { grade = I18n.grade(item.claimed_grade) }), C.text_dim }
    end
    rows[#rows + 1] = { label("category"), I18n.t("categories." .. item:role()) }
    if item:is_armor() then
        rows[#rows + 1] = { label("slot"), I18n.t("hero.slots." .. item.equip_slot) }
    else
        rows[#rows + 1] = { label("element"), I18n.t("elements." .. item.element) }
    end
    local archetype = ITEMS.archetypes[item.proto.archetype]
    if archetype ~= nil then
        rows[#rows + 1] = { label("archetype"), I18n.t("archetypes." .. item.proto.archetype), archetype.color }
    end
    local block = { block = "rows", rows = rows, align = "left", section = "head" }
    if item:is_weapon() then           -- 등급을 감정하기 전에는 손님이 주장한 등급의 상한 (진짜 등급이 새지 않게)
        local star = item:star_level()
        local cap = item.revealed.grade and item:max_star() or (ITEMS.grades[item.claimed_grade].max_star or star)
        block.stars = { star = star, cap = math.max(star, cap), text = EvolutionText.star_label(item),
            color = star >= EVOLUTION.max_star and EVOLUTION.colors.ultimate or EVOLUTION.colors.star }
    end
    return block
end

local function gauge_value(item)
    local star = item:star_level()
    if star >= EVOLUTION.max_star then
        return I18n.t("evolution.max")
    elseif star >= item:max_star() then
        return I18n.t("evolution.capped")
    end
    return I18n.t("tooltip.gauge_value", { gauge = math.floor(item.evo_gauge or 0), need = EVOLUTION.need[star] })
end

local function flaw_row(item)
    if item.flaw ~= nil and item.revealed.flaw then
        return { label("flaw"), I18n.t("flaws." .. item.flaw .. ".name"), C.danger }
    elseif item.revealed.complete then
        return { label("flaw"), I18n.t("tooltip.flaw_none_value"), C.good }
    end
    return { label("flaw"), I18n.t("tooltip.flaw_unknown_value"), C.text_dim }
end

local DURABILITY_COLORS = { low = C.danger, broken = C.danger, immortal = C.gold }

-- 능력치: 공격력 · 연사 · 진화 · 내구도 상태 · 결함 (+ 결함 효과 줄)
local function stat_lines(lines, item, stat)
    for _, line in ipairs(item:is_armor() and HeroText.armor_lines(item) or {}) do    -- 방어구: 체력 · 방어 · 이속 심볼 칩
        line.section = "stats"
        lines[#lines + 1] = line
    end
    local rows = {}
    if item:is_weapon() then
        local attack = stat and stat.attack or item:attack()
        local rate = stat and stat.fire_rate or item:fire_rate()
        rows[#rows + 1] = { label("attack"), string.format("%.1f", attack) }
        rows[#rows + 1] = { label("fire_rate"), I18n.t("tooltip.fire_rate_value", { value = string.format("%.2f", rate) }) }
        rows[#rows + 1] = { label("gauge"), gauge_value(item), EVOLUTION.colors.star }
    end
    local state = item.owned and item:durability_state() or nil
    if DURABILITY_COLORS[state] ~= nil then
        rows[#rows + 1] = { label("durability"), I18n.t("tooltip.durability_state." .. state), DURABILITY_COLORS[state] }
    end
    rows[#rows + 1] = flaw_row(item)
    lines[#lines + 1] = { block = "rows", rows = rows, section = "stats" }
    if item.flaw ~= nil and item.revealed.flaw then
        local summary = item:is_armor() and I18n.t("hero.flaws." .. item.flaw) or I18n.t("flaws." .. item.flaw .. ".summary")
        add(lines, summary, C.danger, "stats", { indent = FLAW_INDENT })
    end
end

-- 가치: 내 유물 = 기준 가치 · 처분가 · 일일 수익 / 손님 유물 = 제시 가격
local function price_lines(lines, item, stat, workshop)
    local rows = {}
    if not item.owned then
        rows[#rows + 1] = { label("asking"), gold(item:asking_price()), C.gold }
    else
        rows[#rows + 1] = { label("value"), gold(ItemValuation.base_value(item)), C.gold }
        rows[#rows + 1] = { label("sale"), gold(workshop:sale_price(item)), C.gold }
        if not item:is_armor() then
            rows[#rows + 1] = { label(stat and "income" or "income_shelf"), gold(stat and stat.income or item:base_income()), C.gold }
        end
    end
    lines[#lines + 1] = { block = "rows", rows = rows, section = "price" }
end

-- 1성 무기: 특성(설명)이 잠겨 흐린 회색 + 아래 가운데 "N성 달성 시 해금" (등급 상한이 그보다 낮으면 상한도)
local function effect_lines(lines, item, workshop)
    local locked = item:is_weapon() and item:star_level() < EVOLUTION.unlock_star
    add(lines, I18n.item_description(item), locked and ItemTooltip.LOCKED or C.text_dim, "effects")
    if locked then
        add(lines, I18n.t("evolution.unlock_at", { star = EVOLUTION.unlock_star }), C.text_dim, "effects", { align = "center" })
        local cap = item.revealed.grade and item:max_star() or nil
        if cap ~= nil and cap < EVOLUTION.unlock_star then
            add(lines, I18n.t("evolution.cap_note", { cap = cap }), C.danger, "effects", { align = "center" })
        end
    end
    for _, line in ipairs(EvolutionText.effect_lines(item)) do               -- 1성 잠김 · 3성 분기 · 4성 스킬 · 유물 수선
        lines[#lines + 1] = line
    end
    if item.silver_seal ~= nil and item.revealed.seal then                   -- '스승의 흔적' 은빛 인장 (UV 로 찾은 것만)
        add(lines, I18n.t("trace.seal.tag") .. "\n" .. I18n.t(item.silver_seal.claimed and "trace.seal.claimed"
            or "trace.seal.tag_value"), SEAL_COLOR, "effects")
    end
    local area, index = nil, nil
    if workshop ~= nil then
        area, index = workshop.inventory:locate(item)
    end
    for _, line in ipairs(area == "grid" and ResonanceView.slot_lines(workshop, index, item) or {}) do
        add(lines, line.text, line.color, "effects", { size = line.size })   -- 봉인 공명 슬롯 위 유물: 슬롯 · 점화 상태 · 조건
    end
    for _, line in ipairs(area == "grid" and ConduitView.core_lines(index) or {}) do
        add(lines, line.text, line.color, "effects", { size = line.size })   -- 정중앙 공명 회로 중앙 코어
    end
end

-- stat: 진열장 위 유물이면 Grid.compute_stats 결과 항목, 아니면 nil. workshop: 판매가 · 자리 계산용
-- 줄 { text, color, size, section } 또는 { block, … } (ui/TooltipBlocks) — section 이 바뀌는 곳마다 ui/TooltipBox 가 구분선
function ItemTooltip.lines(item, stat, workshop)
    local lines = {}
    local name = I18n.item_name(item)
    if item.level > 0 then
        name = I18n.t("tooltip.name_level", { name = name, level = item.level })
    end
    lines[1] = { block = "title", text = name, color = item.revealed.grade and item:grade_info().color or C.text, section = "title" }
    heading(lines, "head", "head")
    lines[#lines + 1] = info_block(item)
    heading(lines, "stats", "stats")
    stat_lines(lines, item, stat)
    heading(lines, "price", "price")
    price_lines(lines, item, stat, workshop)
    heading(lines, "effects", "effects")
    effect_lines(lines, item, workshop)
    for _, line in ipairs(AwakenText.tooltip_lines(item)) do        -- 강화 돌파 각성 (황금 영역 — 첫 줄이 소제목)
        lines[#lines + 1] = line
    end
    return lines
end

local function mult_row(key, mult, good_up)
    local up = mult > 1
    local color = (up == good_up) and C.link_boost or C.danger
    return { label(key), I18n.t("tooltip.mult_value", { value = string.format("%.2f", mult) }), color }
end

-- 시너지 카드 줄 (진열장 위 유물 — stat 이 nil 이면 nil)
function ItemTooltip.synergy_lines(item, stat, workshop)
    if stat == nil then
        return nil
    end
    local lines = { { block = "heading", text = I18n.t("tooltip.sections.synergy"), section = "synergy" } }
    local rows = {}
    local EPS = 0.005
    for _, key in ipairs({ "attack_mult", "rate_mult", "income_mult" }) do
        local mult = stat[key] or 1
        if item:is_weapon() or key == "income_mult" then
            if math.abs(mult - 1) > EPS then
                rows[#rows + 1] = mult_row(key, mult, true)
            end
        end
    end
    local area, index = workshop.inventory:locate(item)
    local wear = area == "grid" and Wear.neighbor_mult(workshop.inventory, index) or 1
    if wear > 1 + EPS then
        rows[#rows + 1] = mult_row("wear_mult", wear, false)
    end
    if #rows > 0 then
        lines[#lines + 1] = { block = "rows", rows = rows, section = "synergy" }
    end
    for _, bonus in ipairs(stat.bonuses or {}) do
        add(lines, I18n.t("tooltip.bonus", { text = bonus }), C.link_boost, "synergy")
    end
    if #lines == 1 then
        add(lines, I18n.t("tooltip.synergy_none"), C.text_dim, "synergy", { align = "center" })
    end
    return lines
end

return ItemTooltip

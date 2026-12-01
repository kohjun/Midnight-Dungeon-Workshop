-- ui/ItemTooltip.lua
-- 유물 툴팁의 줄 목록 (그리기는 ui/Tooltip · ui/TooltipBox · ui/TooltipBlocks — 규칙 계산 없음).
--   본 카드 : [이름 — 가운데 제목] — [기본 정보: 등급 · 분류 · 속성 · 아키타입 표 + 오른쪽 성급 별] — [능력치: 심볼 칩 —
--             방어구 체력 · 방어 · 이속 / 무기 공격력 · 연사 · 진화 게이지 / 내구도 상태(마모 위험 · 완전 마모 · 불멸만) · 결함 /
--             결함 효과] — [가치: 심볼 칩 — 기준 가치 · 처분가 · 일일 수익 / 손님 유물은 제시 가격] — [효과: 설명 · 진화 특성 ·
--             은빛 인장 · 봉인 슬롯] — [각성: 황금 영역]. 칩은 ui/ItemChips.
--             영역마다 가운데 소제목 (tooltip.sections.*). 내구도 % · 오염도는 적지 않는다 (오염도는 작업대 감정 꼬리표에서 본다)
--   시너지 카드 (진열장 위 유물만 — ui/Tooltip 이 본 카드 오른쪽에): 공격 · 연사 · 수익 · 마모 배율 칩 + 이웃이 준 보너스 줄,
--             없으면 "시너지 효과 없음"

local I18n = require("systems.I18n")
local Wear = require("systems.Wear")
local HeroText = require("ui.HeroText")
local AwakenText = require("ui.AwakenText")
local EvolutionText = require("ui.EvolutionText")
local ResonanceView = require("ui.ResonanceView")
local ItemChips = require("ui.ItemChips")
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

local function chips(lines, list, section, indent)
    if list ~= nil and #list > 0 then
        lines[#lines + 1] = { chips = list, section = section, indent = indent }
    end
end

-- 능력치 (심볼 칩): 방어구 체력 · 방어 · 이속 / 무기 공격력 · 연사 · 진화 게이지 → 내구도 상태 · 결함 → 결함 효과 (들여 씀)
local function stat_lines(lines, item, stat)
    for _, line in ipairs(item:is_armor() and HeroText.armor_lines(item) or {}) do
        if line.chips ~= nil then                -- 완전 마모 글줄은 아래 상태 칩이 대신한다
            chips(lines, line.chips, "stats")
        end
    end
    chips(lines, ItemChips.weapon(item, stat), "stats")
    chips(lines, ItemChips.state(item), "stats")
    chips(lines, ItemChips.flaw(item), "stats", FLAW_INDENT)
end

-- 가치 (심볼 칩): 내 유물 = 기준 가치 · 처분가 · 일일 수익 / 손님 유물 = 제시 가격
local function price_lines(lines, item, stat, workshop)
    chips(lines, ItemChips.price(item, stat, workshop), "price")
end

-- 1성 무기: 특성(설명)이 잠겨 흐린 회색 + 아래 가운데 "N성 달성 시 해금" (일반 등급처럼 상한이 그보다 낮으면 회색만)
local function effect_lines(lines, item, workshop)
    local locked = item:is_weapon() and item:star_level() < EVOLUTION.unlock_star
    chips(lines, ItemChips.grade_effect(item), "effects")                   -- 등급 효과 xN (설명의 수치는 희귀 기준)
    add(lines, I18n.item_description(item), locked and ItemTooltip.LOCKED or C.text_dim, "effects")
    -- 등급 상한이 2성에 못 미치는 일반 무기는 해금 안내 없이 흐린 회색만 (감정 전에는 손님이 주장한 등급의 상한)
    local cap = item.revealed.grade and item:max_star() or (ITEMS.grades[item.claimed_grade].max_star or 1)
    if locked and cap >= EVOLUTION.unlock_star then
        add(lines, I18n.t("evolution.unlock_at", { star = EVOLUTION.unlock_star }), C.text_dim, "effects", { align = "center" })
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

-- 시너지 카드 줄 (진열장 위 유물 — stat 이 nil 이면 nil): 배율 심볼 칩 + 이웃이 준 보너스 줄
function ItemTooltip.synergy_lines(item, stat, workshop)
    if stat == nil then
        return nil
    end
    local lines = { { block = "heading", text = I18n.t("tooltip.sections.synergy"), section = "synergy" } }
    local area, index = workshop.inventory:locate(item)
    local wear = area == "grid" and Wear.neighbor_mult(workshop.inventory, index) or 1
    chips(lines, ItemChips.synergy(item, stat, wear), "synergy")
    for _, bonus in ipairs(stat.bonuses or {}) do
        add(lines, I18n.t("tooltip.bonus", { text = bonus }), C.link_boost, "synergy")
    end
    if #lines == 1 then
        add(lines, I18n.t("tooltip.synergy_none"), C.text_dim, "synergy", { align = "center" })
    end
    return lines
end

return ItemTooltip

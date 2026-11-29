-- ui/EvolutionText.lua
-- 무기 진화 문구 · 표식 (systems/WeaponEvolution — 수치 data/weapon_evolution.lua, 문구 data/locales/<언어>/market.lua). 규칙 계산 없음.
--   star_label(item) "3성" · gauge_label(item) "120 / 600" · tooltip_lines(item, workshop): 유물 툴팁 줄 (성급 · 게이지 · 잠김 ·
--   분기 · 스킬 · 위조 흡수 불가 · 균열 인접 마모) · branch_name / branch_desc(archetype, id): 분기 카드 문구 (수치는 data 에서) ·
--   skill_line(item) · draw_pips(item, x, y, size): 칸 아래쪽 성급 칩 — 별 + 숫자 (무기는 1성부터, 5성은 궁극 색)

local I18n = require("systems.I18n")
local Wear = require("systems.Wear")
local WeaponSkills = require("systems.WeaponSkills")
local Draw = require("ui.Draw")
local EVOLUTION = require("data.weapon_evolution")
local UI = require("data.ui")

local EvolutionText = {}

local C = UI.color
local LG = love.graphics
local COLORS = EVOLUTION.colors

function EvolutionText.star_label(item)
    return I18n.t("evolution.star", { star = item:star_level() })
end

function EvolutionText.gauge_label(item)
    local star = item:star_level()
    if star >= EVOLUTION.max_star then
        return I18n.t("evolution.max")
    elseif star >= item:max_star() then
        return I18n.t("evolution.capped")                -- 등급 상한 (일반 1 · 희귀 2 · 유니크 3성)
    end
    local need = EVOLUTION.need[star]
    return I18n.t("evolution.gauge", { gauge = math.floor(item.evo_gauge or 0), need = need })
end

-- 분기 효과의 수치 (첫 효과 기준 — 문구 자리표시자)
local function effect_vars(effects)
    local vars = {}
    for _, effect in ipairs(effects or {}) do
        vars.pct = vars.pct or (effect.ratio and math.floor(effect.ratio * 100 + 0.5))
        vars.chance = vars.chance or (effect.chance and math.floor(effect.chance * 100 + 0.5))
        vars.count = vars.count or effect.count
        vars.dps = vars.dps or effect.dps
        vars.radius = vars.radius or effect.radius
        vars.mult = vars.mult or effect.mult
    end
    return vars
end

function EvolutionText.branch_name(archetype, id)
    return I18n.t("evolution.branches." .. archetype .. "." .. id .. ".name")
end

function EvolutionText.branch_desc(archetype, id)
    local branches = EVOLUTION.branches[archetype]
    return I18n.t("evolution.branches." .. archetype .. "." .. id .. ".desc", effect_vars(branches and branches[id]))
end

-- 4성 스킬 줄 "유성" / "10초 | x3.0" (두 행, 4성 미만이면 nil)
function EvolutionText.skill_line(item)
    local skill, power, cooldown = WeaponSkills.spec(item)
    if skill == nil then
        return nil
    end
    return I18n.t("evolution.skill_line", { name = I18n.t("evolution.skills." .. skill.kind),
        cooldown = string.format("%.1f", cooldown), power = string.format("%.1f", power) })
end

local function push(lines, text, color, section)
    lines[#lines + 1] = { text = text, color = color, size = UI.font_size.small, section = section }
end

-- 유물 툴팁의 수치 영역 줄 (성급 · 게이지 · 위조 흡수 불가 · 균열 규칙 · 진열장 이웃 균열 마모)
function EvolutionText.stat_lines(item, workshop)
    local lines = {}
    local flaw = item:flaw_info()
    if item:is_weapon() then
        local color = item:star_level() >= EVOLUTION.max_star and COLORS.ultimate or COLORS.star
        push(lines, EvolutionText.star_label(item) .. "\n" .. EvolutionText.gauge_label(item), color, "stats")
    end
    if flaw ~= nil and item.revealed.flaw and flaw.no_absorb and item:is_weapon() then
        push(lines, I18n.t("evolution.no_absorb"), C.danger, "stats")
    end
    if flaw ~= nil and item.revealed.flaw and flaw.neighbor_wear ~= nil then
        push(lines, I18n.t("evolution.crack_rule", { mult = string.format("%.2f", flaw.neighbor_wear),
            pct = math.floor((flaw.absorb_ratio or 1) * 100 + 0.5) }), C.danger, "stats")
    end
    local area, index = nil, nil
    if workshop ~= nil then
        area, index = workshop.inventory:locate(item)
    end
    local field = area == "grid" and Wear.neighbor_mult(workshop.inventory, index) or 1
    if field > 1 then
        push(lines, I18n.t("evolution.neighbor_wear", { mult = string.format("%.2f", field) }), C.danger, "stats")
    end
    return lines
end

-- 유물 툴팁의 효과 영역 줄 (1성 잠김 · 3성 분기 · 분기 대기 · 4성 스킬)
function EvolutionText.effect_lines(item)
    local lines = {}
    if item.category == "relic" then                         -- 유물은 강화 대신 같은 유물 흡수로 내구도를 되살린다
        push(lines, I18n.t("evolution.relic_mend"), C.link_boost, "effects")
        return lines
    elseif not item:is_weapon() then
        return lines
    end
    local star = item:star_level()
    local color = star >= EVOLUTION.max_star and COLORS.ultimate or COLORS.star
    if star < EVOLUTION.unlock_star then
        push(lines, I18n.t("evolution.locked"), C.text_dim, "effects")
    end
    local arch = item.proto.archetype
    for _, id in ipairs(EVOLUTION.branch_order) do
        if star >= 3 and (star >= EVOLUTION.max_star or item.evo_branch == id) then
            push(lines, EvolutionText.branch_name(arch, id) .. "\n" .. EvolutionText.branch_desc(arch, id), color, "effects")
        end
    end
    if item.evo_offer then
        push(lines, I18n.t("evolution.offer_pending"), C.accent, "effects")
    end
    local skill = EvolutionText.skill_line(item)
    if skill ~= nil then
        push(lines, skill, color, "effects")
    end
    return lines
end

-- 다섯 꼭지 별 (오목 다각형이라 가운데 오각형 + 꼭지 삼각형 5개로 칠한다)
local function fill_star(x, y, r)
    local outer, inner = {}, {}
    for k = 0, 4 do
        local a = -math.pi / 2 + k * math.pi * 2 / 5
        outer[k] = { x + math.cos(a) * r, y + math.sin(a) * r }
        inner[k] = { x + math.cos(a + math.pi / 5) * r * 0.45, y + math.sin(a + math.pi / 5) * r * 0.45 }
    end
    local pentagon = {}
    for k = 0, 4 do
        local left = inner[(k + 4) % 5]
        LG.polygon("fill", outer[k][1], outer[k][2], inner[k][1], inner[k][2], left[1], left[2])
        pentagon[#pentagon + 1], pentagon[#pentagon + 2] = inner[k][1], inner[k][2]
    end
    LG.polygon("fill", pentagon)
end

-- 칸 아래쪽 가운데 성급 칩 (무기는 1성부터 — 먹색 칩 + 별 + 숫자, 1성 = 흐린 별 · 2~4성 금빛 · 5성 궁극 색) — size = 칸 크기
function EvolutionText.draw_pips(item, cx, y, size)
    if not item:is_weapon() then
        return
    end
    local star = item:star_level()
    local h = math.max(13, math.floor(size * 0.2 + 0.5))
    local w = math.floor(h * 1.75 + 0.5)
    local x, top = cx - w / 2, y - h / 2
    local color = star >= EVOLUTION.max_star and COLORS.ultimate or (star >= 2 and COLORS.star or C.text_dim)
    LG.setColor(0.07, 0.055, 0.045, 0.86)
    LG.rectangle("fill", x, top, w, h, h * 0.3)
    Draw.set_color(color, 0.85)
    LG.setLineWidth(1)
    LG.rectangle("line", x + 0.5, top + 0.5, w - 1, h - 1, h * 0.3)
    local r = h * 0.36
    LG.setColor(0, 0, 0, 0.6)
    fill_star(x + h * 0.52 + 0.7, y + 0.7, r)
    Draw.set_color(color)
    fill_star(x + h * 0.52, y, r)
    local spec = { role = "ui", size = math.max(11, h - 3) }
    Draw.text(tostring(star), x + h * 0.88, y - Draw.font(spec):getHeight() / 2, w - h * 0.98, "center", spec, color)
end

return EvolutionText

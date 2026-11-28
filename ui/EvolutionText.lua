-- ui/EvolutionText.lua
-- 무기 진화 문구 · 표식 (systems/WeaponEvolution — 수치 data/weapon_evolution.lua, 문구 data/locales/<언어>/market.lua). 규칙 계산 없음.
--   star_label(item) "3성" · gauge_label(item) "120 / 600" · tooltip_lines(item, workshop): 유물 툴팁 줄 (성급 · 게이지 · 잠김 ·
--   분기 · 스킬 · 위조 흡수 불가 · 균열 인접 마모) · branch_name / branch_desc(archetype, id): 분기 카드 문구 (수치는 data 에서) ·
--   skill_line(item) · draw_pips(item, x, y, size): 칸 아래쪽 성급 별 (2성부터, 5성은 궁극 색)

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
    local need = EVOLUTION.need[item:star_level()]
    if need == nil then
        return I18n.t("evolution.max")
    end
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
    if not item:is_weapon() then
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

-- 성급 표식: 볼록한 마름모 (polygon fill 은 볼록 다각형만)
local function star_shape(x, y, r)
    return { x, y - r, x + r * 0.72, y, x, y + r, x - r * 0.72, y }
end

-- 칸 아래쪽 가운데 성급 표식 (2성부터) — size = 칸 크기
function EvolutionText.draw_pips(item, cx, y, size)
    local star = item:is_weapon() and item:star_level() or 1
    if star < 2 then
        return
    end
    local r = math.max(3.5, size * 0.055)
    local color = star >= EVOLUTION.max_star and COLORS.ultimate or COLORS.star
    local step = r * 2.1
    local x0 = cx - (star - 1) * step / 2
    for k = 1, star do
        local points = star_shape(x0 + (k - 1) * step, y, r)
        LG.setColor(0, 0, 0, 0.75)
        LG.polygon("fill", star_shape(x0 + (k - 1) * step + 0.8, y + 0.8, r * 1.15))
        Draw.set_color(color)
        LG.polygon("fill", points)
    end
end

return EvolutionText

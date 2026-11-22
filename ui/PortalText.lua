-- ui/PortalText.lua
-- 포탈 결투 문구 만들기 (로케일 portal.* · hero.* — 규칙 계산은 systems/Portal*, 스킬 요약은 ui/HeroText.skill).
--   hero_tooltip(combat)   : 주인공 상세 — HP · 포탈 공격력 · 피해 감소 / 치명타 · 이동속도 · 구르기 / 저항 · 쿨타임 /
--                            장착 4부위(이름 +N · 내구도 %) / Q · E · R 스킬 (ui/Tooltip.draw_box 줄 형식 { text, color, size })
--   slot_tooltip(combat, id) : 하단 조작 · 스킬 바 칸 설명 (attack · block · roll · q · e · r)
--   date(combat)           : 상단 원정 날짜 배지 "M개월 D일 · 원정 이름"

local I18n = require("systems.I18n")
local CalendarText = require("ui.CalendarText")
local HeroText = require("ui.HeroText")
local UI = require("data.ui")

local PortalText = {}

local C = UI.color
local SIZE = UI.font_size
local SKILL_COLOR = { q = { 1.0, 0.72, 0.36 }, e = { 0.62, 0.86, 1.0 }, r = { 1.0, 0.46, 0.34 } }

local function number(value)
    return (string.format("%.1f", value):gsub("%.0$", ""))
end

local function percent(value)
    return number(value * 100)
end

local function line(text, color, size)
    return { text = text, color = color or C.text, size = size or SIZE.small }
end

function PortalText.boss_name(id)
    return I18n.t("portal.boss." .. id .. ".name")
end

function PortalText.date(combat)
    return I18n.t("portal.date", { date = CalendarText.date(combat.workshop.day),
        title = I18n.t("portal.boss." .. combat.expedition.boss .. ".title") })
end

local function gear_line(entry)
    local label = I18n.t("hero.slots." .. entry.slot)
    local item = entry.item
    if item == nil then
        return line(entry.slot == "weapon" and I18n.t("hero.unarmed") or I18n.t("hero.tooltip.gear_empty", { slot = label }), C.text_dim)
    end
    local vars = { slot = label, name = I18n.item_name(item), level = item.level, pct = math.floor(item.durability + 0.5) }
    if entry.broken then
        return line(I18n.t("hero.tooltip.gear_broken", vars), C.danger)
    end
    return line(I18n.t("hero.tooltip.gear", vars), item:grade_info().color)
end

function PortalText.hero_tooltip(combat)
    local hero, stats = combat.hero, combat.hero.stats
    local lines = {
        line(combat.workshop:personalize(I18n.t("portal.tooltip.title")), C.gold, SIZE.body),
        line(I18n.t("portal.tooltip.vital", { hp = math.ceil(hero.hp), max = math.floor(hero.max_hp + 0.5),
            attack = number(hero:attack_power()), reduction = percent(stats.reduction) })),
        line(I18n.t("portal.tooltip.offense", { crit = percent(stats.crit), mult = number(stats.crit_mult),
            speed = percent(stats.move_speed), invuln = string.format("%.2f", stats.roll_invuln),
            roll = string.format("%.2f", stats.roll_cooldown) })),
        line(I18n.t("portal.tooltip.utility", { resist = percent(stats.resist), cooldown = percent(stats.cooldown) }), C.text_dim),
    }
    for _, entry in ipairs(stats.gear) do
        lines[#lines + 1] = gear_line(entry)
    end
    for _, key in ipairs({ "q", "e", "r" }) do
        lines[#lines + 1] = line(HeroText.skill(key:upper(), stats.skills[key]), SKILL_COLOR[key])
    end
    return lines
end

function PortalText.slot_tooltip(combat, id)
    local stats = combat.hero.stats
    if SKILL_COLOR[id] ~= nil then
        local lines = { line(I18n.t("portal.keys." .. id), SKILL_COLOR[id], SIZE.body), line(HeroText.skill(id:upper(), stats.skills[id])) }
        local left = combat.skills.cooldowns[id]
        if left > 0 then
            lines[#lines + 1] = line(I18n.t("portal.fx.cooldown", { key = id:upper(), seconds = string.format("%.1f", left) }), C.text_dim)
        end
        return lines, SKILL_COLOR[id]
    end
    local text = I18n.t("portal.controls." .. id, {
        invuln = string.format("%.2f", stats.roll_invuln), cooldown = string.format("%.2f", stats.roll_cooldown),
    })
    local lines = { line(I18n.t("portal.keys." .. id), C.gold, SIZE.body), line(text) }
    if id == "roll" then
        lines[#lines + 1] = line(I18n.t("portal.controls.move"), C.text_dim)
        lines[#lines + 1] = line(I18n.t("portal.controls.ground"), C.danger)
    end
    return lines, C.gold
end

return PortalText

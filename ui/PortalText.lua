-- ui/PortalText.lua
-- 포탈 결투 문구 만들기 (로케일 portal.* · hero.* — 규칙 계산은 systems/Portal*, 스킬 요약은 ui/HeroText.skill).
--   hero_tooltip(combat)   : 주인공 상세 — HP · 포탈 공격력 · 피해 감소 / 치명타 · 이동속도 · 구르기 / 저항 · 쿨타임 /
--                            장착 4부위(이름 +N · 내구도 %) / Q · E · R 스킬 (ui/Tooltip.draw_box 줄 형식 { text, color, size })
--   slot_tooltip(combat, id) : 하단 조작 · 스킬 바 칸 설명 (attack · block · roll · q · e · r)
--   date(combat)           : 상단 원정 날짜 배지 "M개월 D일 · 원정 이름"

local I18n = require("systems.I18n")
local KEYS = require("data.controls").portal_keys     -- 스킬 키 표기 (A / S / D)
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

-- section 을 주면 ui/TooltipBox 가 영역 사이에 구분선을 긋는다 (없으면 Tooltip.draw_box 가 첫 줄 = 제목, 나머지 = 본문)
local function line(text, color, size, section)
    return { text = text, color = color or C.text, size = size or SIZE.small, section = section }
end

function PortalText.boss_name(id)
    return I18n.t("portal.boss." .. id .. ".name")
end

function PortalText.date(combat)
    return I18n.t("portal.date", { date = CalendarText.full(combat.workshop),
        title = I18n.t(combat.expedition.title_key or ("portal.boss." .. combat.expedition.boss .. ".title")) })
end

local function gear_line(entry)
    local label = I18n.t("hero.slots." .. entry.slot)
    local item = entry.item
    if item == nil then
        return line(entry.slot == "weapon" and I18n.t("hero.unarmed") or I18n.t("hero.tooltip.gear_empty", { slot = label }), C.text_dim,
            nil, "gear")
    end
    local vars = { slot = label, name = I18n.item_name(item), level = item.level, pct = math.floor(item.durability + 0.5) }
    if entry.broken then
        return line(I18n.t("hero.tooltip.gear_broken", vars), C.danger, nil, "gear")
    end
    return line(I18n.t("hero.tooltip.gear", vars), item:grade_info().color, nil, "gear")
end

-- [제목] — [스탯: 한 행에 하나] — [장착 4부위] — [Q · E · R 스킬]
function PortalText.hero_tooltip(combat)
    local hero, stats = combat.hero, combat.hero.stats
    local lines = {
        line(combat.workshop:personalize(I18n.t("portal.tooltip.title")), C.gold, SIZE.body, "head"),
        line(I18n.t("portal.tooltip.vital", { hp = math.ceil(hero.hp), max = math.floor(hero.max_hp + 0.5),
            attack = number(hero:attack_power()), reduction = percent(stats.reduction) }), nil, nil, "stats"),
        line(I18n.t("portal.tooltip.offense", { crit = percent(stats.crit), mult = number(stats.crit_mult),
            speed = percent(stats.move_speed), invuln = string.format("%.2f", stats.roll_invuln),
            roll = string.format("%.2f", stats.roll_cooldown) }), nil, nil, "stats"),
        line(I18n.t("portal.tooltip.utility", { resist = percent(stats.resist), cooldown = percent(stats.cooldown) }), C.text_dim,
            nil, "stats"),
    }
    for _, entry in ipairs(stats.gear) do
        lines[#lines + 1] = gear_line(entry)
    end
    for _, key in ipairs({ "q", "e", "r" }) do
        lines[#lines + 1] = line(HeroText.skill(KEYS[key], stats.skills[key]), SKILL_COLOR[key], nil, "skills")
    end
    return lines
end

-- F 공명 필살기 칸: 게이지 · 지금 투영될 진열장 무기 수 · 점화 칸 · 예상 피해 + 규칙
local function ultimate_tooltip(combat)
    local resonance = combat.resonance
    local list = require("systems.PortalResonance").volley(combat.workshop, combat.hero:attack_power())
    local damage, lit = 0, 0
    for _, spirit in ipairs(list) do
        damage, lit = damage + spirit.damage, lit + (spirit.lit and 1 or 0)
    end
    local lines = { line(I18n.t("portal.keys.ultimate"), C.gold, SIZE.body, "head"),
        line(I18n.t("portal.resonance.gauge", { pct = math.floor(resonance:ratio() * 100) }), resonance:ready() and C.gold or C.text,
            nil, "stats"),
        line(I18n.t(list[1] and list[1].fallback and "portal.resonance.fallback" or "portal.resonance.volley",
            { count = #list, lit = lit, damage = math.floor(damage + 0.5) }), C.accent, nil, "stats") }
    for _, text in ipairs(I18n.list("portal.resonance.rules")) do
        lines[#lines + 1] = line(text, C.text_dim, nil, "rules")
    end
    return lines, C.gold
end

function PortalText.slot_tooltip(combat, id)
    if id == "ultimate" then
        return ultimate_tooltip(combat)
    end
    local stats = combat.hero.stats
    if SKILL_COLOR[id] ~= nil then
        local lines = { line(I18n.t("portal.keys." .. id), SKILL_COLOR[id], SIZE.body), line(HeroText.skill(KEYS[id], stats.skills[id])) }
        local left = combat.skills.cooldowns[id]
        if left > 0 then
            lines[#lines + 1] = line(I18n.t("portal.fx.cooldown", { key = KEYS[id], seconds = string.format("%.1f", left) }), C.text_dim)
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

-- ui/HeroText.lua
-- 주인공 · 방어구 문구 만들기 (로케일 hero.* — 규칙 계산은 systems/HeroStats 가 한다).
--   armor_lines(item)   : 방어구 유물 툴팁의 스탯 줄 — 심볼 칩 한 줄 { chips = { 체력 · 방어 · 이속 } } (완전 마모면 경고 줄 먼저)
--   stat_chips(stats)   : 주인공 스탯 칩 [하트 HP] [검 공격] [방패 방어] [장화 이속%] (툴팁 · 장비창 요약 줄)
--   place_line(item)    : 3분류 배치 안내 한 줄 (무기 = 진열장 + 주인공 / 방어구 = 주인공 전용 / 유물 = 진열장 전용)
--   category_line(item) : 방어구·무기의 "분류 · 부위" 표기
--   summary(stats)      : 장비창 아래 스탯 요약 줄 (HP / 공격력 / 방어력 / 이동속도)
--   tooltip(workshop)   : 주인공 전용 툴팁 — 제목, 줄 목록 (ui/HoverTooltip 형식): 스탯 칩 한 줄 · 장착 4부위(이름 +N · 내구도 %).
--                         스킬 · 포탈 전용 수치(치명타 · 구르기 · 저항 · 쿨타임)는 표시하지 않는다

local I18n = require("systems.I18n")
local HeroStats = require("systems.HeroStats")
local PORTAL = require("data.portal_combat")
local UI = require("data.ui")

local HeroText = {}

local C = UI.color
local BROKEN = { 0.62, 0.58, 0.56 }
local CHIP_COLORS = { heart = { 1.0, 0.56, 0.52 }, sword = { 1.0, 0.86, 0.56 }, shield = { 0.62, 0.86, 1.0 }, boot = { 0.70, 0.94, 0.62 } }

-- 소수 한 자리까지 (끝의 .0 은 뗀다)
local function number(value)
    return (string.format("%.1f", value):gsub("%.0$", ""))
end

local function percent(value)
    return number(value * 100)
end

-- 심볼 칩 숫자: 정수로 반올림
local function whole(value)
    return tostring(math.floor(value + 0.5))
end

local function slot_name(slot)
    return I18n.t("hero.slots." .. slot)
end

-- "[Q] 이름 — 요약 (쿨 N초)"
function HeroText.skill(key, skill)
    local effect = PORTAL.skills[skill.id] or {}          -- 포탈 실전 효과 (회복 · 흡혈 · 장막 경감)
    local vars = {
        power = number(skill.power or 0), duration = number(skill.duration or 0),
        reduction = percent(skill.reduction or effect.reduction or 0), shield = percent(skill.shield or 0),
        reflect = percent(skill.reflect or 0), heal = percent(effect.heal or 0), lifesteal = percent(effect.lifesteal or 0),
    }
    return I18n.t("hero.tooltip.skill", {
        key = key, name = I18n.t("hero.skills." .. skill.id .. ".name"),
        summary = I18n.t("hero.skills." .. skill.id .. ".summary", vars), cooldown = number(skill.cooldown),
    })
end

function HeroText.armor_lines(item)
    local lines = {}
    local mult, stats = item:gear_mult(), item.proto.stats
    local broken = item:is_worn_out()
    if broken then
        lines[#lines + 1] = { text = I18n.t("hero.worn_out"), color = C.danger }
    end
    local chips = {}
    if (stats.max_hp or 0) > 0 then
        chips[#chips + 1] = { symbol = "heart", text = "+" .. whole(stats.max_hp * mult), color = broken and BROKEN or CHIP_COLORS.heart }
    end
    if (stats.defense or 0) > 0 then
        chips[#chips + 1] = { symbol = "shield", text = "+" .. whole(stats.defense * mult), color = broken and BROKEN or CHIP_COLORS.shield }
    end
    if (stats.move_speed or 0) > 0 then
        chips[#chips + 1] = { symbol = "boot", text = "+" .. whole(stats.move_speed * mult * 100) .. "%",
            color = broken and BROKEN or CHIP_COLORS.boot }
    end
    lines[#lines + 1] = { chips = chips, section = "stats" }
    return lines
end

function HeroText.stat_chips(stats)
    return {
        { symbol = "heart", text = whole(stats.max_hp), color = CHIP_COLORS.heart },
        { symbol = "sword", text = whole(stats.attack), color = CHIP_COLORS.sword },
        { symbol = "shield", text = whole(stats.defense), color = CHIP_COLORS.shield },
        { symbol = "boot", text = whole(stats.move_speed * 100) .. "%", color = CHIP_COLORS.boot },
    }
end

function HeroText.place_line(item)
    return I18n.t("hero.place." .. item.category)
end

function HeroText.category_line(item)
    return I18n.t("hero.category", { category = I18n.t("categories." .. item:role()), slot = slot_name(item.equip_slot) })
end

function HeroText.summary(stats)
    return I18n.t("hero.summary", {
        hp = number(stats.max_hp), attack = number(stats.attack), defense = number(stats.defense), speed = percent(stats.move_speed),
    })
end

local function gear_line(entry)
    local label = slot_name(entry.slot)
    local item = entry.item
    if item == nil then
        return { entry.slot == "weapon" and I18n.t("hero.unarmed") or I18n.t("hero.tooltip.gear_empty", { slot = label }), C.text_dim }
    end
    local vars = { slot = label, name = I18n.item_name(item), level = item.level, pct = math.floor(item.durability + 0.5) }
    if entry.broken then
        return { I18n.t("hero.tooltip.gear_broken", vars), C.danger }
    end
    return { I18n.t("hero.tooltip.gear", vars), item:grade_info().color }
end

function HeroText.tooltip(workshop)
    local stats = HeroStats.compute(workshop)
    local lines = { { chips = HeroText.stat_chips(stats), section = "stats" } }      -- 스탯 칩 · 장비 (ui/TooltipBox 구분선)
    for _, entry in ipairs(stats.gear) do
        local line = gear_line(entry)
        line[3] = "gear"
        lines[#lines + 1] = line
    end
    return workshop:personalize(I18n.t("hero.tooltip.title")), lines
end

return HeroText

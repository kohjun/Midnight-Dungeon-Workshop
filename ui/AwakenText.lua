-- ui/AwakenText.lua
-- 강화 돌파 각성 문구 (로케일 awaken.* · 수치 data/awakening.lua). 규칙 계산 없음.
--   vars(id): 특성의 효과 · hero 수치를 설명 문구 자리표시자로 — *_mult 는 ±% (1.12 → 12, 0.8 → 20), 확률 · 비율류는 % (0.25 → 25),
--             그 밖(초 · 개수 · px · 회)은 그대로. 키 이름이 곧 자리표시자 ({attack_mult} · {chance} · {every} …)
--   name(id) · desc(id) · tier_name(tier) · tier_color(tier) · tooltip_lines(item) — 유물 툴팁의 황금 각성 영역(section "awaken")

local I18n = require("systems.I18n")
local AWAKENING = require("data.awakening")
local UI = require("data.ui")

local AwakenText = {}

local GOLD = { 1.0, 0.84, 0.42 }
local PERCENT = { chance = true, ratio = true, reduction = true, crit = true, guard = true, move_speed = true, counter = true,
    block_bonus = true, thorns = true }

local function fill(vars, source)
    for key, value in pairs(source or {}) do
        if type(value) == "number" then
            if key:find("_mult$") or key == "mult" or key == "skill_power" then
                vars[key] = math.floor(math.abs(value - 1) * 100 + 0.5)
            elseif PERCENT[key] then
                vars[key] = math.floor(value * 100 + 0.5)
            else
                vars[key] = value
            end
        end
    end
end

function AwakenText.vars(id)
    local trait, vars = AWAKENING.traits[id], {}
    for _, effect in ipairs(trait.effects or {}) do
        fill(vars, effect)
    end
    fill(vars, trait.hero)
    return vars
end

function AwakenText.name(id)
    return I18n.t("awaken.traits." .. id .. ".name")
end

function AwakenText.desc(id)
    return I18n.t("awaken.traits." .. id .. ".desc", AwakenText.vars(id))
end

function AwakenText.tier(id)
    return AWAKENING.traits[id].tier
end

function AwakenText.tier_name(tier)
    return I18n.t("awaken.tiers." .. tier)
end

function AwakenText.tier_color(tier)
    return AWAKENING.tier_colors[tier] or GOLD
end

AwakenText.GOLD = GOLD

-- 유물 툴팁의 각성 영역 줄 (없으면 빈 목록)
function AwakenText.tooltip_lines(item)
    local lines = {}
    local owned = item.awakenings or {}
    if #owned == 0 and item.awaken_offer == nil then
        return lines
    end
    lines[#lines + 1] = { block = "heading", text = I18n.t("awaken.tooltip_title", { count = #owned }), color = GOLD,
        size = UI.font_size.small, section = "awaken" }      -- 영역 소제목 (ui/TooltipBlocks — 가운데 · 양옆 선)
    for _, id in ipairs(owned) do
        lines[#lines + 1] = { text = I18n.t("awaken.tooltip_line", { name = AwakenText.name(id), desc = AwakenText.desc(id) }),
            color = AwakenText.tier_color(AwakenText.tier(id)), size = UI.font_size.small, section = "awaken" }
    end
    if item.awaken_offer ~= nil then
        lines[#lines + 1] = { text = I18n.t("awaken.tooltip_pending", { level = item.awaken_offer.level }), color = GOLD,
            size = UI.font_size.small, section = "awaken" }
    end
    return lines
end

return AwakenText

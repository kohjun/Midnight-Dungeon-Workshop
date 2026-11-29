-- ui/FeedbackBuffs.lua
-- 몬스터 버프 이벤트 → 밤 레인 연출 (패치 E — systems/MonsterBuffs · LaneBuffSkills, 그림 ui/BuffIcons). Feedback 이 subscribe(feedback) 로 붙인다.
-- 포탈 결투(payload.portal)는 ui/FeedbackPortal 이 맡는다. 효과음은 data/audio.lua 의 events (buff_cast · shield_break).
--   monster:skill_cast      : 시전자 위 버프 이름 (먹선 리본 · 대상에 찍히는 임팩트 균열은 ui/BuffIcons.links → ui/InkBuffs)
--   monster:shield_broken   : 청록 · 먹 외곽의 각진 결계 파편이 사방으로 깨져 흩어진다 (패치 F — ui/InkRecipes.shield_break) ·
--                             피해 숫자 대신 "방어"
--   monster:skill_interrupted : 금빛 "시전 저지" (주인공 근접 타격의 경직)

local I18n = require("systems.I18n")
local BuffIcons = require("ui.BuffIcons")
local BUFFS = require("data.monster_buffs")
local UI = require("data.ui")
local NIGHT = require("data.layout").night

local FeedbackBuffs = {}

local SIZE = UI.font_size
local SPRITE_SCALE = NIGHT.sprite_scale
local GOLD = { 1, 0.84, 0.36 }

local function top(p)
    local r = p.monster.radius and p.monster.radius * SPRITE_SCALE or 40
    return p.y - r * 1.9
end

function FeedbackBuffs.subscribe(feedback)
    local fx = feedback._fx
    feedback:_on("monster:skill_cast", function(p)
        if p.portal then return end
        local color = BuffIcons.color(p.buff)
        fx:float_text(p.x, top(p) - 18, I18n.t("buffs.names." .. p.buff), color, { size = SIZE.small, life = 0.8, rise = 16 })
    end)
    feedback:_on("monster:shield_broken", function(p)
        if p.portal then return end
        local color = BuffIcons.color("shield_1hit")
        local r = p.monster.radius and p.monster.radius * SPRITE_SCALE or 30
        fx:ink_fx("shield_break", p.x, p.y, { size = r, color = color })
        fx:float_text(p.x, top(p) + 10, I18n.t("buffs.block"), color, { size = SIZE.body, life = 0.6, rise = 24, style = "crit" })
    end)
    feedback:_on("monster:skill_interrupted", function(p)
        if p.portal then return end
        fx:float_text(p.x, top(p) - 10, I18n.t("buffs.interrupted"), GOLD, { size = SIZE.small, life = 0.7, rise = 18 })
    end)
end

-- 버프 id → 짧은 이름 (툴팁 · 도감)
function FeedbackBuffs.name(id)
    return BUFFS.buffs[id] and I18n.t("buffs.names." .. id) or id
end

return FeedbackBuffs

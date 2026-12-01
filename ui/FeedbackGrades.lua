-- ui/FeedbackGrades.lua
-- 감정 등급 판명 연출 (appraisal:grade_revealed — 수치 data/grade_reveal.lua, 소리 systems/AudioEvents.grade_sound).
--   모든 등급: 등급 색 고리 하나 + 떠오르는 등급 글자 (예전 연출 — 일반은 여기까지)
--   희귀 · 유니크 · 전설: 등급이 높을수록 겹 고리 · 반짝 파편 · 화면 섬광 · 흔들림이 커지고, 글자가 커지며 바운스,
--   전설은 유물 위로 빛기둥(ui/Effects:beam)과 솟는 파편. 위조가 드러난 손님 유물은 축하하지 않는다 (tier = nil).
-- Feedback 이 생성 시 subscribe(feedback) 로 붙인다. FeedbackGrades.tier(item) · play(fx, grade, x, y) 는 --tune 데모와 스모크용.

local I18n = require("systems.I18n")
local REVEAL = require("data.grade_reveal")
local ITEMS = require("data.items")
local UI = require("data.ui")

local FeedbackGrades = {}

local SIZE = UI.font_size

-- 이 유물의 판명 연출 등급 값 (일반 · 위조가 드러난 손님 유물이면 nil)
function FeedbackGrades.tier(item)
    if item == nil or (not item.owned and item:is_forgery_revealed()) then
        return nil
    end
    return REVEAL.tiers[item.grade]
end

-- 등급 tier 연출만 (글자 · 기본 고리 없이) — 값은 그릴 때마다 data 에서 읽는다 (--tune 이 바로 바꾼다)
function FeedbackGrades.burst(fx, tier, color, x, y)
    for k = 1, tier.rings do
        local p = k / tier.rings
        fx:ring(x, y, color, { from = 6 + 6 * k, to = tier.ring_to * (0.4 + 0.6 * p), life = tier.ring_life * (0.55 + 0.45 * p),
            width = tier.ring_width * (1.25 - 0.45 * p) })
    end
    fx:burst(x, y, { count = tier.burst, colors = { color, REVEAL.sparkle, color }, speed_min = tier.speed * 0.3,
        speed_max = tier.speed, shape = "spark", life_max = 0.9 })
    if tier.beam ~= nil then
        fx:beam(x, y + 30, tier.beam.w, tier.beam.h, color, tier.beam.time)
    end
    if (tier.rise or 0) > 0 then                            -- 위로 솟는 파편 (빛기둥을 따라)
        fx:burst(x, y + 20, { count = tier.rise, colors = { color, REVEAL.sparkle }, angle = -math.pi / 2, spread = 0.3,
            speed_min = tier.speed * 0.5, speed_max = tier.speed * 1.3, drag = 1.2, shape = "shard", life_max = 1.1 })
    end
    if tier.flash > 0 then
        fx:flash(color, tier.flash, tier.flash_time)
    end
    if tier.shake > 0 then
        fx:shake(tier.shake)
    end
end

-- 등급 하나의 판명 연출 전체 (데모: 글자 키 fx.grade_revealed)
function FeedbackGrades.play(fx, grade, x, y, key)
    local color, tier = ITEMS.grades[grade].color, REVEAL.tiers[grade]
    fx:ring(x, y, color, { from = 10, to = 110, life = 0.6, width = 4 })
    local text = I18n.t(key or "fx.grade_revealed", { grade = I18n.grade(grade) })
    if tier == nil then
        fx:float_text(x, y - 40, text, color, { size = SIZE.large })
        return
    end
    FeedbackGrades.burst(fx, tier, color, x, y)
    fx:float_text(x, y - 44, text, color, { size = tier.text, life = tier.text_life, style = tier.text_style })
end

function FeedbackGrades.subscribe(feedback)
    local fx = feedback._fx
    feedback:_on("appraisal:grade_revealed", function(p)
        local item = p.item
        local diff = item:grade_info().rank - item:claimed_grade_info().rank
        local key = "fx.grade_revealed"
        if not item.owned and diff > 0 then
            key = "fx.grade_bargain"
        elseif not item.owned and diff < 0 then
            key = "fx.grade_forgery"
        end
        local tier = FeedbackGrades.tier(item)
        if tier == nil then                                    -- 일반 · 위조 적발: 예전 연출
            local color = ITEMS.grades[item.grade].color
            fx:ring(p.x, p.y, color, { from = 10, to = 110, life = 0.6, width = 4 })
            fx:float_text(p.x, p.y - 40, I18n.t(key, { grade = I18n.grade(item.grade) }), color, { size = SIZE.large })
            return
        end
        FeedbackGrades.play(fx, item.grade, p.x, p.y, key)
    end)
end

return FeedbackGrades

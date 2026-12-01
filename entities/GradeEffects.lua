-- entities/GradeEffects.lua
-- 등급에 따른 원형 효과 세기 (data/items.lua 의 grades[].effect · grade_effect_fields · grade_effect_limits). 그리기 · 이벤트 없음.
--   scale(effect, k) : 효과 표의 세기 값만 k 배로 바꾼 사본 (k = 1 이면 원본 그대로 — 같은 k 의 사본은 다시 쓴다)
--     "mult"  : 1.25 → 1 + 0.25k (보너스) · 0.5 → max(floor, 1 − 0.5k) (감소 — 둔화 · 과부하 경감처럼 작을수록 센 값)
--     "share" : 0.35 → min(share_cap, 0.35k) (비율) · 24 → 24k (밀어내기 거리 · 최대 보너스처럼 1 보다 큰 값)
--   mult(grade) : 그 등급의 효과 배율

local ITEMS = require("data.items")

local GradeEffects = {}

local _copies = setmetatable({}, { __mode = "k" })      -- 원본 효과 표 → { [k] = 사본 }

function GradeEffects.mult(grade)
    local info = ITEMS.grades[grade]
    return info and info.effect or 1
end

local function scaled(kind, value, k)
    local limits = ITEMS.grade_effect_limits
    if kind == "mult" then
        if value > 1 then
            return 1 + (value - 1) * k
        end
        return math.max(limits.floor, 1 - (1 - value) * k)
    end
    if value <= 1 then
        return math.min(limits.share_cap, value * k)
    end
    return value * k
end

function GradeEffects.scale(effect, k)
    if k == nil or math.abs(k - 1) < 1e-6 then
        return effect
    end
    local per = _copies[effect]
    if per == nil then
        per = {}
        _copies[effect] = per
    end
    if per[k] ~= nil then
        return per[k]
    end
    local copy = {}
    for key, value in pairs(effect) do
        local kind = type(value) == "number" and ITEMS.grade_effect_fields[key] or nil
        copy[key] = kind ~= nil and scaled(kind, value, k) or value
    end
    per[k] = copy
    return copy
end

return GradeEffects

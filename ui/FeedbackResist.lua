-- ui/FeedbackResist.lua
-- 속성 저항 피드백 (systems/MonsterResist · DamageRules — combat:damage_dealt 의 resist = 깎인 비율): 저항 개체가 받은 피해 숫자는
-- 회색으로 작게, 그 몬스터의 첫 저항 타격과 그 뒤 every 번째마다 "저항 -45%" 칩을 숫자 위에 짧게 띄운다 (문장 없음 — 마감 원칙 1).
-- 치명타 숫자는 ui/Feedback 이 그대로 그린다. Feedback 이 생성 시 subscribe(feedback) 로 붙인다.

local I18n = require("systems.I18n")
local UI = require("data.ui")
local NIGHT = require("data.layout").night

local FeedbackResist = {}

local SIZE = UI.font_size
local SPRITE_SCALE = NIGHT.sprite_scale
local NUMBER = { 0.6, 0.6, 0.64 }          -- 저항에 깎인 피해 숫자 (회색)
local LABEL = { 0.72, 0.76, 0.86 }         -- "저항 -45%" 칩
local EVERY = 6                            -- 같은 몬스터의 저항 칩은 첫 타격 뒤 이 타격마다 한 번

function FeedbackResist.subscribe(feedback)
    local fx = feedback._fx
    local seen = setmetatable({}, { __mode = "k" })
    feedback:_on("combat:damage_dealt", function(p)
        if (p.resist or 0) <= 0 or p.crit then
            return
        end
        local r = p.monster.radius * SPRITE_SCALE
        if not p.armored then                -- 방패병 경감까지 겹치면 숫자는 ui/Feedback 이 그린다
            fx:float_text(p.x, p.y - r, string.format("%d", math.floor(p.amount + 0.5)), NUMBER,
                { size = SIZE.tiny, life = 0.5, rise = 22 })
        end
        local count = (seen[p.monster] or 0) + 1
        seen[p.monster] = count
        if count % EVERY == 1 then
            fx:float_text(p.x + r * 0.6, p.y - r * 1.45, I18n.t("combat_fx.resist", { pct = math.floor(p.resist * 100 + 0.5) }), LABEL,
                { size = SIZE.small, life = 0.7, rise = 18 })
        end
    end)
end

return FeedbackResist

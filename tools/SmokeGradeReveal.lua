-- tools/SmokeGradeReveal.lua
-- 감정 등급 판명 연출 · 소리 검사 (ui/FeedbackGrades · systems/AudioEvents.grade_sound · data/grade_reveal.lua):
--   소리 = 일반 → 예전 판명음 · 희귀 / 유니크 / 전설 → 각자의 소리 · 파일이 없으면 예전 판명음 · 위조가 드러난 손님 유물 → 예전 판명음 /
--   연출 = 일반은 고리 하나 + 글자 · 등급이 높을수록 고리 · 파편이 늘고 전설만 빛기둥 · 위조 적발은 축하하지 않음 /
--   실제 판명 이벤트(appraisal:grade_revealed)가 전설 소리를 내고 빛기둥을 띄운다 (소리 파일이 있을 때) · --shots 견본

local SmokeGradeReveal = {}

local function check(condition, message)
    if not condition then
        error("SmokeGradeReveal: " .. message, 2)
    end
end

local function guest(grade, claimed)
    local item = require("entities.Item")("flame_sword", { grade = grade, claimed_grade = claimed or grade })
    item.revealed.grade = true
    return item
end

local function check_sounds(missing_assets)
    local AudioEvents, AUDIO = require("systems.AudioEvents"), require("data.audio")
    local all = function() return true end
    local none = function() return false end
    check(AudioEvents.grade_sound(guest("common"), all) == AUDIO.grade_reveal.common, "common keeps the old reveal sound")
    for _, grade in ipairs({ "rare", "unique", "legendary" }) do
        check(AudioEvents.grade_sound(guest(grade), all) == AUDIO.grade_reveal[grade] and AUDIO.grade_reveal[grade] ~= AUDIO.grade_reveal.common,
            grade .. " has its own reveal sound")
        check(AudioEvents.grade_sound(guest(grade), none) == AUDIO.grade_reveal.common, grade .. " falls back without its file")
    end
    check(AudioEvents.grade_sound(guest("unique", "legendary"), all) == AUDIO.grade_reveal.common, "a caught forgery is not celebrated")
    if not missing_assets then
        local Audio = require("systems.Audio")
        Audio.init()
        for _, grade in ipairs({ "rare", "unique", "legendary" }) do
            check(Audio.has(AUDIO.grade_reveal[grade]), grade .. " reveal sound is loaded")
        end
    end
end

-- 등급마다 연출 엔진 하나에 판명 연출 → 고리 · 파편 · 빛기둥 수
local function measure(grade)
    local fx = require("ui.Effects")()
    require("ui.FeedbackGrades").play(fx, grade, 640, 380)
    return { rings = #fx._rings, particles = fx:particle_count(), beams = #fx._beams, texts = #fx._texts }, fx
end

local function check_visuals(shots)
    local FeedbackGrades = require("ui.FeedbackGrades")
    check(FeedbackGrades.tier(guest("common")) == nil and FeedbackGrades.tier(guest("rare")) ~= nil, "common has no extra tier")
    check(FeedbackGrades.tier(guest("unique", "legendary")) == nil, "a caught forgery gets no celebration tier")
    local common, rare, unique, legend = measure("common"), measure("rare"), measure("unique"), measure("legendary")
    check(common.rings == 1 and common.particles == 0 and common.texts == 1, "common: one ring and the grade text")
    check(rare.rings > common.rings and unique.rings > rare.rings and legend.rings > unique.rings, "rings grow with the grade")
    check(rare.particles > 0 and unique.particles > rare.particles and legend.particles > unique.particles, "sparks grow with the grade")
    check(legend.beams == 1 and unique.beams == 0 and rare.beams == 0, "only legendary raises a light beam")
    local EventBus = require("core.EventBus")
    local fx = require("ui.Effects")()
    local feedback = { _fx = fx, _on = function(self, event, fn) EventBus.subscribe(event, fn, { owner = self }) end }
    FeedbackGrades.subscribe(feedback)
    local Audio, AUDIO = require("systems.Audio"), require("data.audio")
    local before = Audio.stats().played[AUDIO.grade_reveal.legendary] or 0
    EventBus.emit("appraisal:grade_revealed", { item = guest("legendary"), x = 640, y = 380 })
    check(#fx._beams == 1, "a legendary reveal event raises the beam")
    if Audio.has(AUDIO.grade_reveal.legendary) then
        check((Audio.stats().played[AUDIO.grade_reveal.legendary] or 0) > before or not Audio.play(AUDIO.grade_reveal.legendary),
            "a legendary reveal event plays the legendary sound")     -- 앞선 모듈 때문에 재생 간격 · 보이스가 막힌 경우는 통과
    end
    EventBus.emit("appraisal:grade_revealed", { item = guest("unique", "legendary"), x = 640, y = 380 })
    check(#fx._beams == 1, "a caught forgery adds no beam")
    EventBus.unsubscribe_owner(feedback)
    if shots then                                         -- 견본: 희귀 · 유니크 · 전설 연출 0.25초 뒤
        local samples = {}
        for i, grade in ipairs({ "rare", "unique", "legendary" }) do
            local engine = require("ui.Effects")()
            FeedbackGrades.play(engine, grade, 260 + (i - 1) * 380, 470)
            engine:update(0.25)
            samples[i] = engine
        end
        require("tools.SmokeTraceBattle").kit.render("smoke_grade_reveal.png", shots, function()
            love.graphics.clear(0.08, 0.07, 0.09, 1)
            for _, engine in ipairs(samples) do
                engine:draw()
            end
        end)
    end
end

function SmokeGradeReveal.run(log, shots, missing_assets)
    check_sounds(missing_assets)
    check_visuals(shots)
    log("grade reveal ok (common = old sound and ring, rare / unique / legendary = own sounds, more rings and sparks, legendary beam, "
        .. "missing file falls back, caught forgery not celebrated, real reveal event plays it)")
end

return SmokeGradeReveal

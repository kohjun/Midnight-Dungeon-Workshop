-- systems/AudioEvents.lua
-- 게임 이벤트 → 효과음 연결 (systems/Audio.init 이 한 번 부른다). 조건 없는 매핑은 data/audio.lua 의 events,
-- 조건부 매핑(발사 종류 · 강화 결과 · 과부하 켜짐 · 버튼 클릭 · [바로 매입] 정체 공개)은 여기. 모든 구독의 owner = Audio,
-- 우선순위 -150 (연출보다 뒤).
--   AudioEvents.install(Audio, on_settings) — on_settings = 설정이 바뀌면 음량을 다시 적용하는 함수
--   AudioEvents.weapon_sound(proto)        → 발사음 종류, 소리 이름 (data/audio.lua 의 weapon_sounds — 모양에 종류가 없으면 nil)
--   AudioEvents.shot_for(proto, loaded)    → 그 무기의 발사에 낼 소리 (종류 소리가 loaded(이름)이 아니면 예전 공용 발사음)
--   AudioEvents.reveal_for(payload, loaded) → 정체 공개음 (숨은 문제 둘 이상 = 무거운 다중 결함음 · 하나 = 적발음 · 없으면 nil)
--   AudioEvents.grade_sound(item, loaded)   → 감정 등급 판명음 (data/audio.lua 의 grade_reveal — 희귀 · 유니크 · 전설은 각자,
--                                              일반 · 위조가 드러난 손님 유물 · 파일 없음 = 예전 판명음)

local EventBus = require("core.EventBus")
local AUDIO = require("data.audio")

local AudioEvents = {}

local WEAPONS = AUDIO.weapon_sounds
local REVEAL = AUDIO.blind_reveal
local GRADE = AUDIO.grade_reveal

function AudioEvents.weapon_sound(proto)
    local kind = WEAPONS.by_shape[proto.shape]
    return kind, kind and WEAPONS.sounds[kind] or nil
end

function AudioEvents.shot_for(proto, loaded)
    local _, sound = AudioEvents.weapon_sound(proto)
    if sound ~= nil and loaded(sound) then
        return sound
    end
    return proto.projectile == "laser" and WEAPONS.generic.laser or WEAPONS.generic.default
end

function AudioEvents.reveal_for(payload, loaded)
    local defects = payload.defects or 0
    if defects >= REVEAL.multi_at and loaded(REVEAL.multi) then
        return REVEAL.multi
    end
    return (defects > 0 or payload.hidden) and REVEAL.single or nil
end

function AudioEvents.grade_sound(item, loaded)
    local forged = not item.owned and item:is_forgery_revealed()
    local name = not forged and GRADE[item.grade] or nil
    if name ~= nil and loaded(name) then
        return name
    end
    return GRADE.common
end

function AudioEvents.install(Audio, on_settings)
    local function on(event, handler)
        EventBus.subscribe(event, handler, { owner = Audio, priority = -150 })
    end
    local events = {}
    for event in pairs(AUDIO.events) do
        events[#events + 1] = event
    end
    table.sort(events)
    for _, event in ipairs(events) do
        local name = AUDIO.events[event]
        on(event, function() Audio.play(name) end)
    end
    on("ui:button_pressed", function() Audio.play("ui_click") end)
    on("combat:fired", function(payload)            -- 무기 종류별 발사음 (파일이 없으면 공용 발사음)
        Audio.play(AudioEvents.shot_for(payload.item.proto, Audio.has))
    end)
    on("appraisal:identity_revealed", function(payload)
        local name = AudioEvents.reveal_for(payload, Audio.has)
        if name ~= nil then
            Audio.play(name)
        end
    end)
    on("appraisal:grade_revealed", function(payload)      -- 감정 등급 판명: 희귀 · 유니크 · 전설은 높을수록 화려하게
        Audio.play(AudioEvents.grade_sound(payload.item, Audio.has))
    end)
    on("forge:started", function(p) Audio.play(p.overclock and "forge_heat" or "forge_charge") end)     -- +1 / +2 이상 가열
    on("forge:succeeded", function(p)     -- 묵직한 타격 + 성공(+1) · 대성공(연마석) · 구간 돌파(+5 · +8 · +10) 차등
        Audio.play("forge_strike")
        Audio.play(p.breakthrough and "forge_breakthrough" or (p.overclock and "forge_overclock_ok" or "forge_success"))
    end)
    on("forge:failed", function(p)       -- 파괴 = 파쇄음 · 단계 유지·하락 = 둔탁한 쇳소리 · 모두 균열음
        Audio.play(p.outcome == "destroyed" and (p.overclock and "forge_shatter" or "forge_fail") or "forge_dud")
        Audio.play("forge_crack")
    end)
    on("combat:overclock_changed", function(payload)
        if payload.enabled then
            Audio.play("overclock_on")
        end
    end)
    on("settings:changed", on_settings)
end

return AudioEvents

-- systems/AudioEvents.lua
-- 게임 이벤트 → 효과음 연결 (systems/Audio.init 이 한 번 부른다). 조건 없는 매핑은 data/audio.lua 의 events,
-- 조건부 매핑(발사 종류 · 강화 결과 · 과부하 켜짐 · 버튼 클릭)은 여기. 모든 구독의 owner = Audio, 우선순위 -150 (연출보다 뒤).
--   AudioEvents.install(Audio, on_settings) — on_settings = 설정이 바뀌면 음량을 다시 적용하는 함수

local EventBus = require("core.EventBus")
local AUDIO = require("data.audio")

local AudioEvents = {}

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
    on("combat:fired", function(payload)
        Audio.play(payload.item.proto.projectile == "laser" and "shoot_laser" or "shoot_bullet")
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

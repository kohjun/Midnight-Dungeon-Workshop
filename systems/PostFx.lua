-- systems/PostFx.lua
-- 화면 후처리의 규칙 · 상태 (수치 data/post_fx.lua — --tune 이 그 표를 실시간으로 바꾼다, systems/TuneOverrides). 그리기 금지 —
-- 캔버스 · 셰이더는 ui/PostFx 가 맡는다. 여기서는 지금 켜진 효과와 패링 색수차 임펄스의 감쇠만 계산한다.
--   active() · effect_on(name)      : 마스터 · 효과별 ON (마스터가 꺼지면 모두 꺼진 것)
--   trigger_chroma(peak, duration)  : 색수차 임펄스 (생략하면 data 의 peak_radius · decay_sec) — 더 센 임펄스가 진행 중이면 그대로
--   update(dt) · chroma_radius()    : 남은 시간 비율의 제곱으로 줄어드는 지금 반경(px) · chroma_active() = 패스를 켤 만큼 남았는가
--   subscribe()                     : 패링(portal:just_guard) = 전체 임펄스 · 강타(portal:hazard_burst 의 내려찍기 · 도약,
--                                     레인 우두머리의 방벽 강타 combat:wall_hit) = slam_scale 배 · slam_decay 초 (한 번만 건다)

local EventBus = require("core.EventBus")
local POST = require("data.post_fx")

local PostFx = {}

local _chroma = { t = 0, duration = 0, peak = 0 }
local _owner = {}
local _subscribed = false

function PostFx.params()
    return POST
end

function PostFx.active()
    return POST.enabled == true
end

function PostFx.effect_on(name)
    local spec = POST[name]
    return POST.enabled == true and type(spec) == "table" and spec.enabled == true
end

function PostFx.chroma_radius()
    if _chroma.t <= 0 or _chroma.duration <= 0 then
        return 0
    end
    local k = _chroma.t / _chroma.duration
    return _chroma.peak * k * k
end

function PostFx.chroma_active()
    return PostFx.effect_on("chromasep") and PostFx.chroma_radius() > POST.chromasep.min_radius
end

function PostFx.trigger_chroma(peak, duration)
    local spec = POST.chromasep
    peak, duration = peak or spec.peak_radius, duration or spec.decay_sec
    if not PostFx.effect_on("chromasep") or peak <= 0 or duration <= 0 or PostFx.chroma_radius() >= peak then
        return false
    end
    _chroma.peak, _chroma.duration, _chroma.t = peak, duration, duration
    return true
end

-- 강타: 패링보다 약하고 짧게
function PostFx.trigger_slam()
    local spec = POST.chromasep
    return PostFx.trigger_chroma(spec.peak_radius * spec.slam_scale, spec.slam_decay)
end

function PostFx.update(dt)
    if _chroma.t > 0 then
        _chroma.t = math.max(0, _chroma.t - dt)
    end
end

function PostFx.clear()
    _chroma.t, _chroma.duration, _chroma.peak = 0, 0, 0
end

local function headliner(monster)
    return monster ~= nil and (monster:is_boss() or monster:is_midboss())
end

function PostFx.subscribe()
    if _subscribed then
        return
    end
    _subscribed = true
    local options = { owner = _owner, priority = -100 }
    EventBus.subscribe("portal:just_guard", function() PostFx.trigger_chroma() end, options)
    EventBus.subscribe("portal:hazard_burst", function(p)
        if p.kind ~= "eruption" then
            PostFx.trigger_slam()
        end
    end, options)
    EventBus.subscribe("combat:wall_hit", function(p)
        if headliner(p.monster) then
            PostFx.trigger_slam()
        end
    end, options)
end

return PostFx

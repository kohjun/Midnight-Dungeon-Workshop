-- systems/AudioJitter.lua
-- 효과음 미세 지터 (systems/Audio 가 재생할 때마다 부른다): 같은 소리가 기계처럼 똑같이 반복되지 않게 음높이 · 음량을 살짝 흔든다.
-- 난수는 core/RNG 와 완전히 분리된 오디오 전용 생성기다 — 시계로 씨를 뿌려 실행마다 달라도 되고(비결정론),
-- 게임 난수 스트림 · 시드 결정론 · 밸런스 시뮬을 한 번도 건드리지 않는다. 범위는 data/audio.lua 의 categories.
--   AudioJitter.range(spec)  → { pitch = { lo, hi }, volume = { lo, hi } } 또는 nil (지터 없음 — 팡파르 · 종 · 목소리 · 루프 · jitter 0)
--   AudioJitter.roll(spec)   → pitch, volume 배율 (지터 없으면 1, 1)
--   AudioJitter.seed(n) · state() — 스모크 테스트 검증용

local AUDIO = require("data.audio")

local AudioJitter = {}

local MODULUS = 2147483647          -- Park-Miller 최소 표준 생성기 (2^31 - 1)
local MULTIPLIER = 16807
local _state = nil

local function clock_seed()
    local micro = math.floor((os.clock() * 1000003) % 1000003)
    return (os.time() + micro) % (MODULUS - 1) + 1
end

local function unit()
    if _state == nil then
        _state = clock_seed()
    end
    _state = (_state * MULTIPLIER) % MODULUS        -- 곱이 2^53 아래라 double 로 정확하다
    return (_state - 1) / (MODULUS - 1)
end

function AudioJitter.seed(n)
    _state = math.floor(n) % (MODULUS - 1) + 1
end

function AudioJitter.state()
    return _state
end

-- 기준 범위를 1 을 중심으로 scale 배만큼 넓히거나 좁힌다
local function scaled(range, scale)
    return { 1 + (range[1] - 1) * scale, 1 + (range[2] - 1) * scale }
end

function AudioJitter.range(spec)
    local category = AUDIO.categories[spec.category or "ui"]
    local scale = spec.jitter == nil and 1 or spec.jitter
    if category == nil or category.jitter == false or scale == false or scale <= 0 then
        return nil
    end
    return { pitch = scaled(category.pitch, scale), volume = scaled(category.volume, scale) }
end

function AudioJitter.roll(spec)
    local range = AudioJitter.range(spec)
    if range == nil then
        return 1, 1
    end
    local pitch = range.pitch[1] + (range.pitch[2] - range.pitch[1]) * unit()
    local volume = range.volume[1] + (range.volume[2] - range.volume[1]) * unit()
    return pitch, volume
end

return AudioJitter

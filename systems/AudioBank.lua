-- systems/AudioBank.lua
-- 효과음 · 루프 소스 적재 (systems/Audio 가 init · reload 에서 부른다): data/audio.lua 의 목록대로 소스를 만들고,
-- assets/sfx_custom/<이름>.ogg|wav 가 있으면 기본 파일보다 먼저 읽는다 (사람이 고른 교체 소리 — 읽기에 실패하면 기본 파일로).
--   AudioBank.path(name, spec)          → 읽을 경로, 교체 파일인지
--   AudioBank.load(stats)               → sfx 표, loops 표 (stats.loaded · missing · custom 을 채운다)
--   AudioBank.free_voice(entry)         → 재생 중이 아닌 보이스 (voices 한도 안에서 복제)
--   AudioBank.release(sfx, loops)       → 모든 소스 정지 · 해제 (다시 읽기 전)
-- 파일이 없거나 오디오 장치가 없으면 그 소리만 nil — 크래시 금지.

local AUDIO = require("data.audio")

local AudioBank = {}
local _custom_dir = nil
local _custom_enabled = true

function AudioBank.set_custom_dir(dir)
    _custom_dir = dir
end

function AudioBank.set_custom_enabled(on)
    _custom_enabled = on and true or false
end

function AudioBank.custom_enabled()
    return _custom_enabled
end

local function sorted_keys(map)
    local keys = {}
    for key in pairs(map) do
        keys[#keys + 1] = key
    end
    table.sort(keys)
    return keys
end
AudioBank.sorted_keys = sorted_keys

function AudioBank.path(name, spec)
    if _custom_enabled then
        local dir = _custom_dir or AUDIO.custom.dir
        for _, ext in ipairs(AUDIO.custom.extensions) do
            local path = dir .. "/" .. name .. "." .. ext
            if love.filesystem.getInfo(path) ~= nil then
                return path, true
            end
        end
    end
    return spec.file, false
end

local function open(path, kind)
    local ok, source = pcall(love.audio.newSource, path, kind)
    if not ok then
        print("[Audio] failed to load " .. path .. ": " .. tostring(source))
        return nil
    end
    return source
end

-- 그 소리의 소스 (교체 파일 → 기본 파일 순), 쓴 파일이 교체 파일인지
local function source_of(name, spec, kind)
    if love.audio == nil then
        return nil, false
    end
    local path, custom = AudioBank.path(name, spec)
    if custom then
        local source = open(path, kind)
        if source ~= nil then
            return source, true
        end
    end
    if love.filesystem.getInfo(spec.file) == nil then
        return nil, false
    end
    return open(spec.file, kind), false
end

local function note(stats, name, source, custom)
    if source ~= nil then
        stats.loaded = stats.loaded + 1
        if custom then
            stats.custom[#stats.custom + 1] = name
        end
    else
        stats.missing[#stats.missing + 1] = name
    end
end

function AudioBank.load(stats)
    local sfx, loops = {}, {}
    stats.loaded, stats.missing, stats.custom = 0, {}, {}
    for _, name in ipairs(sorted_keys(AUDIO.sfx)) do
        local spec = AUDIO.sfx[name]
        local source, custom = source_of(name, spec, "static")
        if source ~= nil then
            sfx[name] = { spec = spec, voices = { source }, last = -math.huge }
        end
        note(stats, name, source, custom)
    end
    for _, name in ipairs(sorted_keys(AUDIO.loops)) do
        local spec = AUDIO.loops[name]
        local source, custom = source_of(name, spec, spec.stream and "stream" or "static")
        if source ~= nil then
            source:setLooping(true)
            local tense = (spec.boss_pitch or spec.boss_gain or spec.final_pitch or spec.final_gain) ~= nil
            loops[name] = { spec = spec, source = source, target = 0, level = 0, tense = tense }
        end
        note(stats, name, source, custom)
    end
    return sfx, loops
end

function AudioBank.free_voice(entry)
    for _, voice in ipairs(entry.voices) do
        if not voice:isPlaying() then
            return voice
        end
    end
    if #entry.voices < (entry.spec.voices or 1) then
        local voice = entry.voices[1]:clone()
        entry.voices[#entry.voices + 1] = voice
        return voice
    end
    return nil
end

local function drop(source)
    source:stop()
    pcall(source.release, source)
end

function AudioBank.release(sfx, loops)
    for _, entry in pairs(sfx) do
        for _, voice in ipairs(entry.voices) do
            drop(voice)
        end
    end
    for _, loop in pairs(loops) do
        drop(loop.source)
    end
end

return AudioBank

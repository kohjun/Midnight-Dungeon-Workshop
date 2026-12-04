-- ui/CinemaPlayer.lua
-- three.js 로 미리 그린 시네마틱 영상(data/cinematics.lua — tools/cinematics/render.mjs 가 굽는다)을 비트 단위로 재생한다.
--   비트 = 행동 클립(start → hold) + 루프 클립(hold 에서 멈춘 장면, 끝과 처음이 이어지게 구웠다).
--   행동 클립이 끝나면 미리 열어 둔 루프 클립을 되감아 가며 되풀이하고, advance() 가 다음 비트의 행동 클립으로 넘긴다
--   (앞 영상의 마지막 그림이 FADE 초 동안 위에서 흐려진다). 효과음 큐(cues · 비트의 loop_cues)는 시각을 지날 때 Audio.play.
-- 파일이 하나라도 없으면 available() 이 거짓 — 부르는 쪽(states/IntroState · EndingState)은 예전 코드 연출로 돌아간다.
-- 시간은 영상 자신의 재생 위치(Video:tell)를 따른다 (게임 dt 가 튀어도 그림과 효과음이 어긋나지 않게).

local Class = require("lib.classic")
local Audio = require("systems.Audio")

local CinemaPlayer = Class:extend()

local LG = love.graphics
local FADE = 0.3                -- 비트를 넘길 때 앞 영상이 흐려지는 시간(초)
local _enabled = true

function CinemaPlayer.set_enabled(on)          -- 개발 도구(스모크 테스트)용: 영상 경로를 끄고 코드 연출을 본다
    _enabled = on ~= false
end

-- 이 필름의 클립 파일이 모두 있는지
function CinemaPlayer.available(film)
    if not _enabled or film == nil or film.beats == nil or #film.beats == 0 or LG.newVideo == nil then
        return false
    end
    for _, beat in ipairs(film.beats) do
        if love.filesystem.getInfo(beat.action) == nil or love.filesystem.getInfo(beat.loop) == nil then
            return false
        end
    end
    return true
end

local function open(path)
    local ok, video = pcall(LG.newVideo, path, { audio = false })
    if not ok then
        print("[CinemaPlayer] failed to open " .. path .. ": " .. tostring(video))
        return nil
    end
    return video
end

local function close(video)
    if video ~= nil then
        video:pause()
        video:release()
    end
end

function CinemaPlayer:new(film)
    self._film = film
    self._beat = 0
    self._mode = "action"
    self._video, self._loop, self._next, self._fading = nil, nil, nil, nil
    self._fade = 0
    self._time, self._prev, self._loop_prev = 0, 0, 0
    self:_enter(1, nil)
end

function CinemaPlayer:release()
    local done = {}
    for _, key in ipairs({ "_video", "_loop", "_next", "_fading" }) do
        local video = self[key]
        if video ~= nil and not done[video] then          -- 루프 중에는 _video 와 _loop 가 같은 영상
            done[video] = true
            close(video)
        end
        self[key] = nil
    end
end

-- 비트 index 의 행동 클립을 튼다 (미리 연 영상이 있으면 그것을)
function CinemaPlayer:_enter(index, preopened)
    local beat = self._film.beats[index]
    self._beat, self._mode = index, "action"
    self._video = preopened or open(beat.action)
    self._loop = open(beat.loop)
    self._time, self._prev = beat.start, beat.start - 1e-3
    if self._video ~= nil then
        self._video:play()
    end
end

function CinemaPlayer:beat_index()
    return self._beat
end

function CinemaPlayer:beat()
    return self._film.beats[self._beat]
end

function CinemaPlayer:in_loop()
    return self._mode == "loop"
end

function CinemaPlayer:time()
    return self._time
end

function CinemaPlayer:beat_count()
    return #self._film.beats
end

-- 지금 시각의 장면 { id, start, music }
function CinemaPlayer:stage()
    local found = self._film.stages[1]
    for _, stage in ipairs(self._film.stages) do
        if self._time >= stage.start then
            found = stage
        end
    end
    return found
end

local function fire(list, from, to)
    for _, cue in ipairs(list or {}) do
        if cue.t > from and cue.t <= to then
            Audio.play(cue.sound)
        end
    end
end

function CinemaPlayer:update(dt)
    if self._fading ~= nil then
        self._fade = self._fade - dt / FADE
        if self._fade <= 0 then
            close(self._fading)
            self._fading = nil
        end
    end
    local beat = self:beat()
    if self._mode == "action" then
        local video = self._video
        if video ~= nil then
            self._time = math.min(beat.hold, beat.start + video:tell())
        end
        fire(self._film.cues, self._prev, self._time)
        self._prev = self._time
        if video == nil or not video:isPlaying() then        -- 끝까지 돌았다 → 루프
            self._mode, self._time, self._loop_prev = "loop", beat.hold, -1e-3
            close(self._video)
            self._video = self._loop
            if self._video ~= nil then
                self._video:play()
            end
            local after = self._film.beats[self._beat + 1]
            self._next = self._next or (after and open(after.action))     -- 다음 비트를 미리 열어 둔다
        end
    elseif self._video ~= nil then
        local lt = self._video:tell()
        if not self._video:isPlaying() then
            fire(beat.loop_cues, self._loop_prev, math.huge)
            self._video:rewind()
            self._video:play()
            lt, self._loop_prev = 0, -1e-3
        end
        fire(beat.loop_cues, self._loop_prev, lt)
        self._loop_prev = lt
    end
end

-- 다음 비트로 (없으면 false). 앞 영상은 잠깐 위에서 흐려진다
function CinemaPlayer:advance()
    local index = self._beat + 1
    if self._film.beats[index] == nil then
        return false
    end
    close(self._fading)
    self._fading, self._fade = self._video, 1
    if self._fading ~= nil then
        self._fading:pause()
    end
    if self._loop ~= self._video then
        close(self._loop)
    end
    local preopened = self._next
    self._video, self._loop, self._next = nil, nil, nil
    self:_enter(index, preopened)
    return true
end

local function draw_cover(video, sw, sh, alpha)
    local vw, vh = video:getDimensions()
    local scale = math.max(sw / vw, sh / vh)
    LG.setColor(1, 1, 1, alpha)
    LG.draw(video, (sw - vw * scale) / 2, (sh - vh * scale) / 2, 0, scale, scale)
end

function CinemaPlayer:draw(sw, sh)
    LG.setColor(0, 0, 0, 1)
    LG.rectangle("fill", 0, 0, sw, sh)
    if self._video ~= nil then
        draw_cover(self._video, sw, sh, 1)
    end
    if self._fading ~= nil and self._fade > 0 then
        draw_cover(self._fading, sw, sh, self._fade)
    end
    LG.setColor(1, 1, 1, 1)
end

return CinemaPlayer

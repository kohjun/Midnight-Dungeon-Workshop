-- states/IntroState.lua
-- 새 런의 7장면 · 14비트 2.5D 모션 코믹스 인트로 (시간표 data/intro.lua, 장면 ui/IntroScenes, 문구 로케일 intro.lines):
--   스승의 공방 → 마나 폭풍·균열 포탈·길드 결계 → 스승의 밤 방어 → 스승의 실종 → 공방 상속·결계 유지비 계약
--   → 진열장 아래의 공명 회로(25칸 소켓 · 마력 도선 · 문 앞의 주인공) → 과부하·금속 피로, 낮과 밤의 이중 생활
-- 내레이션 비트마다 문장이 타자기로 찍히고, 장면 시계는 비트의 hold 에서 멈춰 입력을 기다린다 (멈춰도 불티·전투는 계속):
--   클릭 / Space / Enter: 찍는 중이면 문장 즉시 완성, 다 찍혔으면 다음 비트 (마지막 비트 뒤 → 끝)
--   Esc (오른쪽 위 흰 글씨 "ESC로 건너뛰기" — ui/IntroSkipHint, 상자 없이 사인파로 깜빡이는 글자, 그 글자를 클릭해도): 바로 끝.
--   다 찍힌 채 기다릴 때는 아래에 "클릭 또는 Space 로 계속" 이 은은하게 깜빡인다.
-- data/cinematics.lua 의 three.js 시네마틱 영상(tools/cinematics — 비트마다 행동 클립 + 루프 클립)이 모두 있으면 코드 장면 대신
-- 그 영상을 튼다 (ui/CinemaPlayer): 문장 · 비트 · 장면 규칙은 같고, 비트의 hold 에서는 루프 클립이 돌며 입력을 기다린다.
-- 장면이 열리는 동안(text_at 전)의 입력은 무시하고, 장면마다 배경음(stage.music)을 바꾸고, 효과음 큐를 시각에 맞춰 튼다.
-- params: { run = RunState 매개변수 } — 끝나면 lens_iris 전환으로 낮 공방(RunState). run 이 없으면 타이틀로.

local Class = require("lib.classic")
local StateManager = require("core.StateManager")
local Viewport = require("core.Viewport")
local Input = require("core.Input")
local Text = require("lib.text")
local utf8 = require("utf8")
local Audio = require("systems.Audio")
local I18n = require("systems.I18n")
local Progress = require("systems.Progress")
local Draw = require("ui.Draw")
local IntroSkipHint = require("ui.IntroSkipHint")
local Effects = require("ui.Effects")
local IntroScenes = require("ui.IntroScenes")
local TitleLogo = require("ui.TitleLogo")
local TransitionManager = require("ui.TransitionManager")
local CinemaPlayer = require("ui.CinemaPlayer")
local Art = require("ui.StoryArt")
local INTRO = require("data.intro")
local CINEMA = require("data.cinematics").intro
local AUDIO = require("data.audio")
local LAYOUT = require("data.layout")
local UI = require("data.ui")

local IntroState = Class:extend()

local LG = love.graphics
local NARRATION_W = 1040
local NARRATION_H = 84
local TEXT = { 0.94, 0.89, 0.78 }

function IntroState:enter(params)
    Audio.init()
    Audio.set_scene("menu")
    self._run = params and params.run
    self._time, self._beat, self._typed = 0, 1, 0
    self._art_beat, self._art = nil, nil
    self._done = false
    self._fx = Effects()
    self._scenes = IntroScenes(self._fx)
    self._lightning = 1
    self._pointer = { x = 0, y = 0 }
    local name = (self._run and self._run.name) or Progress.player_name() or I18n.t("story.default_name")
    self._address = I18n.t("story.address", { name = name })
    self._cinema = CinemaPlayer.available(CINEMA) and CinemaPlayer(CINEMA) or nil
    self._music = nil
end

function IntroState:exit()
    if self._art then self._art:release() end
    self._art = nil
    if self._cinema ~= nil then
        self._cinema:release()
        self._cinema = nil
    end
end

-- 개발 도구(스모크 테스트)용: 영상 시네마틱으로 도는지
function IntroState:is_cinematic()
    return self._cinema ~= nil
end

function IntroState:_beats()
    return self._cinema ~= nil and CINEMA.beats or INTRO.beats
end

-- 개발 도구(스모크 테스트)용: 지금 장면 id · 비트 번호
function IntroState:get_stage()
    return self:_stage().id
end

function IntroState:get_beat()
    return self._beat
end

function IntroState:_stage()
    if self._cinema ~= nil then
        return self._cinema:stage()
    end
    for _, stage in ipairs(INTRO.stages) do
        if self._time < stage.stop then
            return stage
        end
    end
    return INTRO.stages[#INTRO.stages]
end

function IntroState:_line(index)
    local line = I18n.list("intro.lines")[index]
    return line and Text.fill(line, { address = self._address }) or nil
end

function IntroState:_finish()
    if self._done then
        return
    end
    self._done = true
    if self._run == nil then
        StateManager.switch("TitleState", { from_intro = true })
        return
    end
    local run = self._run       -- 감정 확대경 조리개가 닫혔다 열리며 낮 공방으로
    TransitionManager.start("lens_iris", function()
        StateManager.switch("RunState", run)
    end)
end

-- 영상 시네마틱의 클릭 · Space · Enter: 장면이 열리는 동안은 무시 → 문장 완성 → 다음 비트(다음 행동 클립)
function IntroState:_advance_cinema()
    local beat = CINEMA.beats[self._beat]
    if self._time < beat.text_at then
        return
    end
    if self._typed < utf8.len(self:_line(self._beat) or "") then
        self._typed = math.huge
    elseif self._cinema:advance() then
        self._beat, self._typed = self._beat + 1, 0
    else
        self:_finish()
    end
end

-- 클릭 · Space · Enter: 문장 완성 → 다음 비트
function IntroState:_advance()
    if self._cinema ~= nil then
        self:_advance_cinema()
        return
    end
    local beat = INTRO.beats[self._beat]
    if beat == nil then
        self:_finish()
        return
    end
    local line = self:_line(self._beat) or ""
    if self._time < beat.start then
        self._time = beat.start
    end
    if self._typed < utf8.len(line) then
        self._typed = math.huge
        return
    end
    self._time = math.max(self._time, beat.hold)
    self._beat, self._typed = self._beat + 1, 0
end

-- 다 찍힌 문장이 hold 에서 입력을 기다리는 중인지
function IntroState:is_waiting()
    local beat = self:_beats()[self._beat]
    local line = self:_line(self._beat)
    local held = self._cinema ~= nil and self._cinema:in_loop() or (beat ~= nil and self._time >= beat.hold)
    return beat ~= nil and line ~= nil and held and self._typed >= utf8.len(line)
end

function IntroState:_update_cinema(dt)
    self._cinema:update(dt)
    self._time = self._cinema:time()
    if self._time >= CINEMA.beats[self._beat].text_at then
        self._typed = self._typed + dt * INTRO.chars_per_second
    end
    local music = self._cinema:stage().music
    if music ~= self._music and AUDIO.scenes[music] ~= nil then     -- 장면마다 배경음 · 앰비언스
        self._music = music
        Audio.set_scene(music)
    end
end

function IntroState:update(dt)
    Audio.update(dt)          -- 배경음 크로스페이드
    IntroSkipHint.update(self._pointer)
    if self._cinema ~= nil then
        self:_update_cinema(dt)
        return
    end
    local beat = INTRO.beats[self._beat]
    self._time = math.min(beat and beat.hold or INTRO.duration, self._time + dt)
    if beat ~= nil and self._time >= beat.start then
        self._typed = self._typed + dt * INTRO.chars_per_second
    end
    local stage = self:_stage()
    self._scenes:update(dt, stage.id, self._time)
    self._fx:update(dt)
    local strike = INTRO.lightning[self._lightning]
    if strike ~= nil and self._time >= strike then      -- 마나 폭풍: 보라 벼락 + 섬광 + 흔들림 + 천둥
        self._lightning = self._lightning + 1
        self._scenes:strike(INTRO.portal.x, INTRO.ground_y - INTRO.portal.size * 0.8)
        self._fx:flash({ 0.75, 0.55, 1.0 }, 0.55, 0.45)
        self._fx:shake(0.75)
        Audio.play("intro_thunder")
    end
    if beat == nil and self._time >= INTRO.duration then
        self:_finish()
    end
end

function IntroState:_draw_narration(sw, sh)
    local beat = self:_beats()[self._beat]
    local line = self:_line(self._beat)
    if beat == nil or line == nil or (self._time < (beat.text_at or beat.start) and self._typed <= 0) then
        return
    end
    local y = sh - INTRO.letterbox - NARRATION_H
    LG.setColor(0, 0, 0, 0.6)
    LG.rectangle("fill", 0, y, sw, NARRATION_H)
    local shown = Text.prefix(line, math.floor(math.min(self._typed, 1e6)))
    local x = (sw - NARRATION_W) / 2
    local _, wrapped = Draw.font("story_large"):getWrap(line, NARRATION_W)
    local text_y = y + (NARRATION_H - #wrapped * Draw.font("story_large"):getHeight()) / 2
    Draw.text(shown, x + 2, text_y + 2, NARRATION_W, "center", "story_large", { 0, 0, 0 }, 0.8)
    Draw.text(shown, x, text_y, NARRATION_W, "center", "story_large", TEXT)
    if self:is_waiting() then
        Draw.label_text(I18n.t("intro.continue"), 0, sh - INTRO.letterbox + 12, sw, "center", "label", UI.color.accent,
            0.45 + 0.4 * math.sin(love.timer.getTime() * 4))
    end
end

-- 장면 경계 암전 (첫 장면은 페이드인, 마지막 장면은 타이틀로 그대로 이어지므로 끝에서 어두워지지 않는다)
function IntroState:_stage_fade(stage)
    local into = (self._time - stage.start) / INTRO.fade
    local out = stage.id == INTRO.stages[#INTRO.stages].id and 1 or (stage.stop - self._time) / INTRO.fade
    return 1 - math.max(0, math.min(1, into, out))
end

function IntroState:draw()
    local sw, sh = Viewport.width(), Viewport.height()
    -- 삽화는 이 비트의 배경만 교체한다. 시계와 음악, 효과음은 원래 장면을 따라간다.
    local index = math.min(self._beat, #self:_beats())
    if self._art_beat ~= index then
        if self._art then self._art:release() end
        self._art_beat, self._art = index, Art.load(("I%02d"):format(index))
    end
    local since = self._time - (self._cinema and CINEMA or INTRO).logo_at
    local bar = INTRO.letterbox * math.max(0, math.min(1, 1 - since))
    if self._art then
        Art.draw(self._art, 0, bar, sw, sh - 2 * bar)
    elseif self._cinema then
        self._cinema:draw(sw, sh)
    else
        self._fx:push_shake()
        self._scenes:draw(self:_stage().id, self._time)
        self._fx:draw()
        self._fx:pop_shake()
    end
    if since >= 0 then
        local k = math.min(1, since / INTRO.logo_time)
        local logo = LAYOUT.title.logo
        TitleLogo.draw(logo.cx, logo.y, logo.w, k, 1.2 - 0.2 * k)
    end
    LG.setColor(0, 0, 0, 1)
    LG.rectangle("fill", 0, 0, sw, bar)
    LG.rectangle("fill", 0, sh - bar, sw, bar)
    local fade = not self._cinema and self:_stage_fade(self:_stage()) or 0
    if fade > 0 then
        LG.setColor(0, 0, 0, fade)
        LG.rectangle("fill", 0, 0, sw, sh)
    end
    self:_draw_narration(sw, sh)
    if not self._cinema then self._fx:draw_flash() end
    IntroSkipHint.draw(love.timer.getTime(), self._pointer)
end

function IntroState:mousemoved(x, y)
    self._pointer.x, self._pointer.y = x, y
end

function IntroState:keypressed(key)
    if Input.is_action(key, "back") then
        self:_finish()
    elseif Input.is_action(key, "confirm") then
        self:_advance()
    end
end

function IntroState:mousepressed(x, y, button)
    self._pointer.x, self._pointer.y = x, y
    if IntroSkipHint.contains(x, y) then
        Audio.play("ui_click")
        self:_finish()
    elseif Input.is_mouse_action(button, "confirm") then
        self:_advance()
    end
end

return IntroState

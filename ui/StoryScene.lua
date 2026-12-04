-- 열흘째 밤 정산이 끝나면 셔터 뒤에서 일지를 연다. 읽는 동안 상점과 승리 연출은 기다린다.
local Class = require("lib.classic")
local EventBus = require("core.EventBus")
local Input = require("core.Input")
local Audio = require("systems.Audio")
local I18n = require("systems.I18n")
local Archive = require("systems.StoryArchive")
local Art = require("ui.StoryArt")
local Illustration = require("ui.StoryIllustration")
local Button = require("ui.Button")
local Draw = require("ui.Draw")
local Parchment = require("ui.Parchment")
local RoomBackdrop = require("ui.RoomBackdrop")
local Transition = require("ui.TransitionManager")
local MONTH = require("data.calendar").month_days
local StoryScene = Class:extend()

local LG = love.graphics
local PAPER = { x = 190, y = 68, w = 900, h = 584 }
local INK, RUST, EDGE = Parchment.INK, Parchment.RED_INK, Parchment.EDGE
local X, W, BODY_Y, BODY_H = 261, 758, 203, 318
local CHOICE = 6
local TITLE = { { role = "display", size = 36 }, "title", "card_title" }

local function text(key, vars)
    return I18n.t("story_scene." .. key, vars)
end

-- 한 장의 지면을 먼저 조판한다. 다음 문장이 나타나도 앞 문장의 위치는 바뀌지 않는다.
local function typeset(lines)
    local rows = {}
    for size = 23, 15, -1 do
        local spec = { role = "story", size = size }
        local font, h = Draw.font(spec), 0
        local line_h = font:getHeight() * font:getLineHeight()
        for i, line in ipairs(lines) do
            local quote = line:sub(1, 3) == "“" or line:sub(1, 3) == "‘" or line:sub(1, 1) == '"'
            local indent = quote and 18 or 0
            local _, wrap = font:getWrap(line, W - indent)
            rows[i] = { line = line, x = X + indent, offset = h, quote = quote, width = W - indent }
            h = h + math.max(1, #wrap) * line_h
        end
        local gap = math.min(17, (BODY_H - h) / math.max(1, #lines - 1))
        if gap >= 9 or size == 15 then
            local start = BODY_Y + math.min(27, math.max(0, BODY_H - h - (#lines - 1) * gap) / 2)
            for i, row in ipairs(rows) do row.y = start + row.offset + (i - 1) * gap end
            return rows, spec
        end
    end
end

local function button(x, width, label, key, action, primary)
    return Button({ x = x, y = 562, w = width, h = 44 }, label, {
        style = primary and "primary" or "normal", key_hint = key, on_click = action,
    })
end

function StoryScene:new(workshop)
    self._x, self._y = -1, -1
    self._skip = button(X, 152, function() return text("skip") end, "Esc", function() self:skip() end)
    self._next = button(X + W - 184, 184, function()
        return text(self.shown == #self._rows and "close" or "advance")
    end, "Space", function() self:advance() end, true)
    self._blank = button(X + W - 462, 224, function() return text("sign_blank") end, "1", function() self:choose(1) end)
    self._sign = button(X + W - 224, 224, function() return text("sign_self") end, "2", function() self:choose(2) end)
    EventBus.subscribe("phase:night_ended", function(p)
        if p.workshop ~= workshop or workshop.master_trace or workshop.endless or p.day % MONTH ~= 0 then return end
        local chapter = p.day / MONTH
        if chapter >= 1 and chapter <= 12 and Archive.record(workshop, chapter) then
            self:open(chapter)
        end
    end, { owner = workshop })
end

function StoryScene:open(chapter)
    local scene = Archive.scene(chapter)
    self.chapter, self.shown, self._time = chapter, 1, 0
    self._title, self._knocks = scene.title, scene.knocks or {}
    self._art = Art.load(string.format("D%03d", chapter * 10))
    if self._art then
        self._rows = Illustration.captions(scene.lines)
    else
        self._rows, self._font = typeset(scene.lines)
    end
    local left, right, y = X, X + W, 562
    if self._art then left, right, y = Illustration.controls() end
    self._skip.rect.x, self._skip.rect.y = left, y
    self._next.rect.x, self._next.rect.y = right - 184, y
    self._blank.rect.x, self._blank.rect.y = right - 462, y
    self._sign.rect.x, self._sign.rect.y = right - 224, y
    self._started, self._second_tap = false, nil
    Audio.set_scene("day")
    Audio.set_intensity(0)
end

function StoryScene:is_open()
    return self.chapter ~= nil
end

function StoryScene:choosing()
    return self.chapter == CHOICE and self.shown == #self._rows
end

function StoryScene:_sound()
    local count = self._knocks[self.shown]
    if count and count > 0 then
        Audio.play("cursor_tap")
        if count > 1 then self._second_tap = 0.24 end
    end
end

function StoryScene:_close()
    if self._art then self._art:release() end
    self.chapter, self._art = nil, nil
end

function StoryScene:advance()
    if not self:is_open() or self:choosing() then return end
    if self.shown == #self._rows then
        Archive.markSceneRead(self.chapter)
        self:_close()
        return
    end
    self.shown, self._time = self.shown + 1, 0
    self:_sound()
end

function StoryScene:choose(i)
    if not self:choosing() or (i ~= 1 and i ~= 2) then return end
    Archive.choose(i)
    Archive.markSceneRead(self.chapter)
    Audio.play("quill_scratch")
    self:_close()
end

function StoryScene:skip()
    if self.chapter == CHOICE then Archive.choose(1) end
    self:_close()
end

function StoryScene:update(dt)
    if not self:is_open() then return false end
    Audio.update(dt)
    if Transition.is_active() then return true end
    if not self._started then
        self._started = true
        Audio.play("parchment_unroll")
        self:_sound()
    end
    self._time = self._time + dt
    if self._second_tap then
        self._second_tap = self._second_tap - dt
        if self._second_tap <= 0 then
            self._second_tap = nil
            Audio.play("cursor_tap")
        end
    end
    if self.shown < #self._rows and self._time >= (self._rows[self.shown].hold or 2.15) then self:advance() end
    self._skip:update(dt, self._x, self._y)
    if self:choosing() then
        self._blank:update(dt, self._x, self._y)
        self._sign:update(dt, self._x, self._y)
    else
        self._next:update(dt, self._x, self._y)
    end
    return true
end

function StoryScene:keypressed(key)
    if Input.is_action(key, "back") then self._skip:press()
    elseif self._art and key == "left" and self.shown > 1 then
        self.shown, self._time, self._second_tap = self.shown - 1, 0, nil
        self:_sound()
    elseif self:choosing() then
        if key == "1" or key == "kp1" then self._blank:press() end
        if key == "2" or key == "kp2" then self._sign:press() end
    elseif Input.is_action(key, "confirm") or (self._art and key == "right") then self._next:press() end
end

function StoryScene:mousemoved(x, y)
    self._x, self._y = x, y
end

function StoryScene:mousepressed(x, y, button_id)
    if not Input.is_mouse_action(button_id, "primary") then return end
    if self._skip:contains(x, y) then self._skip:press()
    elseif self:choosing() then
        if self._blank:contains(x, y) then self._blank:press()
        elseif self._sign:contains(x, y) then self._sign:press() end
    elseif self._next:contains(x, y) or (self._art and Illustration.contains(x, y))
        or (not self._art and x >= PAPER.x and x <= PAPER.x + PAPER.w and y >= PAPER.y and y < 540) then
        self._next:press()
    end
end

local function rule(y)
    Draw.set_color(EDGE, 0.65)
    LG.setLineWidth(1)
    LG.line(X, y, X + W, y)
end

function StoryScene:_paper()
    RoomBackdrop.draw("day")
    LG.setColor(0.035, 0.016, 0.013, 0.38)
    LG.rectangle("fill", 0, 0, 1280, 720)
    Parchment.draw_paper(PAPER, 1)
    Parchment.draw_rods(PAPER, 1)
    Draw.text(text("heading", { day = self.chapter * MONTH, chapter = self.chapter }), X, 107, W, "left", "value_small", RUST)
    LG.setLineWidth(1.3)
    for i = 1, 12 do
        local x, y = X + W - (12 - i) * 16 - 5, 116
        Draw.set_color(i <= self.chapter and RUST or EDGE, i <= self.chapter and 1 or 0.48)
        LG.polygon(i <= self.chapter and "fill" or "line", x, y - 4, x + 4, y, x, y + 4, x - 4, y)
    end
    Draw.text(self._title, X, 137, W, "left", Draw.fit_size(self._title, W, TITLE), INK)
    rule(190)
    for i = 1, self.shown do
        local row = self._rows[i]
        local alpha = i == self.shown and math.min(1, 0.32 + self._time * 3.5) or 1
        Draw.text(row.line, row.x, row.y, row.width, "left", self._font, row.quote and RUST or INK, alpha)
    end
    rule(538)
    if not self:choosing() then
        Draw.text(self.shown .. " / " .. #self._rows, X, 573, W, "center", "value_small", EDGE)
    end
end

function StoryScene:draw()
    if self._art then
        local heading = text("heading", { day = self.chapter * MONTH, chapter = self.chapter })
        Illustration.draw(self._art, heading, self._title, self._rows, self.shown, self._time, self:choosing())
    else
        self:_paper()
    end
    self._skip:draw()
    if self:choosing() then
        self._blank:draw()
        self._sign:draw()
    else
        self._next:draw()
    end
end

return StoryScene

-- ui/GuildClerkView.lua
-- 길드 창 왼쪽 카운터의 접수원 엘리나 (ui/GuildModalView 가 소유 — 규칙 없음, 수치 data/guild_clerk.lua, 대사 로케일 clerk.*).
--   그리기: 위쪽 양피지 말풍선(대사가 타이핑되며 페이드 인, 꼬리는 엘리나 쪽) → 엘리나(원화 3포즈, 오른쪽 = 업무 패널을 본다 —
--   뒤집지 않음) → 그 아래를 가리는 어두운 목재 · 황동 카운터 상판과 이름표("엘리나 · 길드 접수원").
--   움직임: 대기 = 아주 작은 세로 스케일 · Y 사인파 호흡 + 몇 초마다(fx 난수) 고개·몸을 살짝 기울였다 돌아온다. 포즈가 바뀌면 톡 튄다.
--   포즈: say(kind) 의 상황 접두어로 — greet_* · sorry_* = 대기(idle) / tab_* · pick_* = 안내(present, present_hold 초) /
--   thanks_* = 감사(thanks, thanks_hold 초 뒤 대기로). 클릭(탭 · 카드 · 품목 · 구매 · 수락 · 보상)에만 반응한다 — 호버로는 바뀌지 않는다.
--   원화가 없으면(--missing-assets) 같은 자리에 실루엣 프레임(두건 · 어깨 · 리본)으로 그리고 말풍선은 그대로.

local Class = require("lib.classic")
local Text = require("lib.text")
local RNG = require("core.RNG")
local I18n = require("systems.I18n")
local Draw = require("ui.Draw")
local Frame = require("ui.Frame")
local SpriteBank = require("ui.SpriteBank")
local IdleSwayShader = require("ui.IdleSwayShader")
local PortraitAnim = require("ui.PortraitAnim")
local CLERK = require("data.guild_clerk")
local ART = require("data.art")
local UI = require("data.ui")

local GuildClerkView = Class:extend()

local LG = love.graphics
local C = UI.color
local FONT = { role = "body", size = 15 }
local PAPER, INK = { 0.86, 0.78, 0.60 }, { 0.16, 0.10, 0.06 }
local WOOD, WOOD_DARK, BRASS = { 0.27, 0.17, 0.10 }, { 0.12, 0.07, 0.04 }, { 0.80, 0.62, 0.30 }
local COUNTER_H = 92
local BUBBLE_PAD = 14

function GuildClerkView:new(workshop)
    self._workshop = workshop
    self.pose, self.line, self.line_kind = "idle", "", nil
    self._time, self._typed, self._fade, self._pose_timer, self._pop = 0, 0, 0, 0, 0
    self._last = {}
    self._sway_at, self._sway_dir = self:_next_sway(0), 1
    self:greet()
end

function GuildClerkView:_next_sway(now)
    return now + RNG.stream("fx"):float(CLERK.sway.every[1], CLERK.sway.every[2])
end

-- 상황 kind 의 대사 한 줄 (바로 전과 같은 변주는 피한다) + 그 상황의 포즈
function GuildClerkView:say(kind, vars)
    local count = CLERK.lines[kind]
    assert(count ~= nil, "GuildClerkView: unknown line kind '" .. tostring(kind) .. "'")
    local pick = RNG.stream("fx"):int(1, count)
    if count > 1 and pick == self._last[kind] then
        pick = pick % count + 1
    end
    self._last[kind] = pick
    vars = vars or {}
    vars.day, vars.max = vars.day or self._workshop.day, vars.max or self._workshop.max_days
    self.line_kind, self.line = kind, self._workshop:personalize(I18n.t("clerk." .. kind .. "." .. pick, vars))
    self._typed, self._fade = 0, 0
    local pose = kind:find("^thanks") and "thanks" or ((kind:find("^tab") or kind:find("^pick")) and "present" or "idle")
    if pose ~= self.pose then
        self._pop = 1
    end
    self.pose = pose
    self._pose_timer = pose == "thanks" and CLERK.thanks_hold or (pose == "present" and CLERK.present_hold or 0)
end

-- 창을 열 때: 밤 · 포탈 원정일 · 결계 유지비 임박 · 골드 부족 · 첫 며칠 · 평소 아침 순으로 인사를 고른다
function GuildClerkView:greet()
    local w, G = self._workshop, CLERK.greet
    local due, amount = w.tribute:next_due(w.day)
    if not w:is_day() then
        self:say("greet_night")
    elseif require("systems.PortalExpedition").for_day(w, w.day) ~= nil then
        self:say("greet_portal")
    elseif due ~= nil and due - w.day <= G.upkeep_days then
        self:say("greet_upkeep", { days = due - w.day, amount = amount })
    elseif w.gold < G.low_gold then
        self:say("greet_low_gold")
    elseif w.day <= G.first_days then
        self:say("greet_first")
    else
        self:say("greet_morning")
    end
end

function GuildClerkView:update(dt)
    self._time = self._time + dt
    self._typed = self._typed + dt * CLERK.type_speed
    self._fade = math.min(1, self._fade + dt / CLERK.fade)
    self._pop = math.max(0, self._pop - dt / CLERK.pop.time)
    if self._pose_timer > 0 then
        self._pose_timer = self._pose_timer - dt
        if self._pose_timer <= 0 and self.pose ~= "idle" then
            self.pose, self._pop = "idle", 1
        end
    end
    if self._time >= self._sway_at + CLERK.sway.time then
        self._sway_at, self._sway_dir = self:_next_sway(self._time), -self._sway_dir
    end
end

-- 지금 기울기 (라디안): 간헐적으로 sin 반 주기만큼 기울였다 돌아온다
function GuildClerkView:_tilt()
    local k = (self._time - self._sway_at) / CLERK.sway.time
    if k < 0 or k > 1 then
        return 0
    end
    return math.sin(k * math.pi) * CLERK.sway.angle * self._sway_dir
end

-- 다 찍혔는가 (개발 도구용)
function GuildClerkView:is_typed()
    return self._typed >= #self.line
end

local function silhouette(w, h)
    Draw.set_color({ 0.20, 0.15, 0.13 })
    LG.ellipse("fill", 0, -h * 0.80, w * 0.16, h * 0.13, 28)              -- 머리
    LG.polygon("fill", -w * 0.34, 0, -w * 0.28, -h * 0.52, -w * 0.10, -h * 0.66, w * 0.10, -h * 0.66, w * 0.28, -h * 0.52, w * 0.34, 0)
    Draw.set_color({ 0.42, 0.14, 0.16 })
    LG.polygon("fill", -w * 0.06, -h * 0.92, -w * 0.18, -h * 0.98, -w * 0.16, -h * 0.86)    -- 리본
    Draw.set_color(BRASS, 0.8)
    LG.setLineWidth(2)
    LG.ellipse("line", 0, -h * 0.80, w * 0.16, h * 0.13, 28)
end

-- 대기 시트(ui/PortraitAnim)가 있으면 그 시트 — 바닥 가운데를 카운터 경계선에 고정. 없으면 정지 원화 + 부분 흔들림 셰이더 +
-- 눈 깜빡임 패치 (그림 전체를 늘이는 호흡은 셰이더가 꺼졌을 때만)
function GuildClerkView:_draw_figure(cx, bottom, height)
    LG.setColor(1, 1, 1, 1)
    if PortraitAnim.draw_sheet(PortraitAnim.clerk_sheet(self.pose), cx, bottom, height, self._time, { key = self }) then
        return
    end
    local name = CLERK.poses[self.pose]
    local image = SpriteBank.image(name)
    local sway = image ~= nil and IdleSwayShader.active()
    local breathe = sway and 0 or math.sin(self._time * CLERK.breathe.speed)
    local pop = 1 + (CLERK.pop.scale - 1) * self._pop
    LG.push()
    LG.translate(cx, bottom + breathe * CLERK.breathe.bob)
    LG.rotate(self:_tilt())
    LG.scale(pop, pop * (1 + CLERK.breathe.amount * breathe))
    if image ~= nil then
        local iw, ih = image:getDimensions()
        local s = height / ih
        LG.setColor(1, 1, 1, 1)
        local swaying = IdleSwayShader.begin(name, self, self._time, "elina")
        LG.draw(image, 0, 0, 0, s, s, iw * 0.5, ih)
        if swaying then
            IdleSwayShader.finish()
        end
        PortraitAnim.draw_blink(name, self, self._time, function(patch)
            LG.draw(patch, 0, 0, 0, s, s, iw * 0.5, ih)
        end)
    else
        silhouette(height * 0.62, height)
    end
    LG.pop()
end

-- 말풍선 상자 높이 (대사 전체 기준 — 타이핑 중에도 크기가 흔들리지 않게)
function GuildClerkView:bubble_height(width)
    local _, rows = Draw.font(FONT):getWrap(self.line, width - BUBBLE_PAD * 2)
    return math.max(78, #rows * Draw.font(FONT):getHeight() * 1.18 + BUBBLE_PAD * 2)
end

function GuildClerkView:_draw_bubble(x, y, w, tail_x)
    local h = self:bubble_height(w)
    local a = self._fade
    Draw.set_color({ 0, 0, 0 }, 0.4 * a)
    LG.rectangle("fill", x + 3, y + 5, w, h, 12, 12)
    Draw.set_color(PAPER, a)
    LG.rectangle("fill", x, y, w, h, 12, 12)
    LG.polygon("fill", tail_x - 12, y + h - 1, tail_x + 12, y + h - 1, tail_x + 2, y + h + 16)
    Draw.set_color(INK, 0.85 * a)
    LG.setLineWidth(2)
    LG.rectangle("line", x, y, w, h, 12, 12)
    LG.line(tail_x - 12, y + h, tail_x + 2, y + h + 16, tail_x + 12, y + h)
    local shown = Text.prefix(self.line, math.floor(self._typed))
    local font = Draw.font(FONT)
    local _, rows = font:getWrap(shown, w - BUBBLE_PAD * 2)
    local step = font:getHeight() * 1.18
    for i, row in ipairs(rows) do
        Draw.text(row, x + BUBBLE_PAD, y + BUBBLE_PAD + (i - 1) * step, w - BUBBLE_PAD * 2 + 4, "left", FONT, INK, a)
    end
    return h
end

local function counter(x, y, w, h)
    Draw.set_color(WOOD_DARK)
    LG.rectangle("fill", x, y, w, h, 6, 6)
    Draw.set_color(WOOD)
    LG.rectangle("fill", x + 4, y + 10, w - 8, h - 14, 4, 4)
    Draw.set_color(BRASS)
    LG.rectangle("fill", x, y, w, 7, 3, 3)                      -- 상판의 황동 띠
    Draw.set_color(WOOD_DARK, 0.6)
    LG.setLineWidth(1)
    for i = 1, 3 do                                             -- 나뭇결
        local ly = y + 10 + i * (h - 14) / 4
        LG.line(x + 10, ly, x + w - 10, ly + 2)
    end
end

-- rect = 카운터 구역 { x, y, w, h }
function GuildClerkView:draw(rect)
    Frame.inset(rect.x, rect.y, rect.w, rect.h, 10, { 0.07, 0.05, 0.05, 0.96 })
    Draw.glow(rect.x + rect.w * 0.5, rect.y + rect.h * 0.52, rect.w * 0.55, { 1.0, 0.72, 0.38 }, 0.10)   -- 등잔불
    local bubble_x, bubble_w = rect.x + 14, rect.w - 28
    local counter_y = rect.y + rect.h - COUNTER_H
    local bubble_h = self:bubble_height(bubble_w)
    local top = rect.y + 14 + bubble_h + 18
    local height = math.max(120, (counter_y - top) / (1 - ART.clerk.sink) * ART.clerk.height)
    local cx = rect.x + rect.w * 0.47
    self:_draw_figure(cx, counter_y + height * ART.clerk.sink, height)
    counter(rect.x + 6, counter_y, rect.w - 12, COUNTER_H - 6)
    Frame.plate(I18n.t("clerk.nameplate"), rect.x + rect.w / 2, counter_y + 34, { style = "wood", min_w = rect.w * 0.62 })
    self:_draw_bubble(bubble_x, rect.y + 14, bubble_w, cx + 18)
end

return GuildClerkView

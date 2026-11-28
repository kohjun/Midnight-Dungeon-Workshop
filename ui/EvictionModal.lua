-- ui/EvictionModal.lua
-- 퇴거 경고 창: D-0 결계 유지비가 모자란 채 [영업 마감] / [유지비 납부]를 눌렀다 (systems/Tribute · DayCycle.evict — 좌표
-- data/layout.lua 의 eviction, 문구 eviction.*). 밤은 시작되지 않는다 (게임 정지).
--   어두운 판(Frame.panel → ui/UiSkin panel_frame): 붉은 머리 "결계 유지비 미납" · 숫자 칩 세 줄 — 유지비 N G · 보유 N G ·
--   부족 N G(붉게 맥동) / [자금 마련](Esc · Enter — 창을 닫고 낮으로: 손님 · 처분 · 경매 · 돌발 용사) [퇴거 확정](파산 — 결과 화면).

local Class = require("lib.classic")
local Tween = require("lib.tween")
local Viewport = require("core.Viewport")
local Input = require("core.Input")
local I18n = require("systems.I18n")
local DayCycle = require("systems.DayCycle")
local Draw = require("ui.Draw")
local Frame = require("ui.Frame")
local Button = require("ui.Button")
local Lettering = require("ui.Lettering")
local HudSymbols = require("ui.HudSymbols")
local LAYOUT = require("data.layout")
local UI = require("data.ui")

local EvictionModal = Class:extend()

local LG = love.graphics
local C = UI.color
local L = LAYOUT.eviction

function EvictionModal.open(workshop)
    return EvictionModal(workshop)
end

-- [자금 마련] (1) · [퇴거 확정] (2)
function EvictionModal.button_rect(i)
    local gap = 24
    local x = L.x + (L.w - L.button_w * 2 - gap) / 2 + (i - 1) * (L.button_w + gap)
    return { x = x, y = L.y + L.h - L.button_h - 40, w = L.button_w, h = L.button_h }
end

function EvictionModal:new(workshop)
    self._workshop, self.kind = workshop, "eviction"
    self.avoid_rect = L                     -- 가운데 알림 배너가 이 창의 숫자를 가리지 않게 비켜 선다 (states/RunState)
    self.closed = workshop.tribute:due_today(workshop.day) == nil
    self._time = 0
    self._anim = { alpha = 0, rise = 24 }
    self._tweens = Tween.Group()
    self._tweens:to(self._anim, 0.3, { alpha = 1, rise = 0 }):ease("out_back")
    self._buttons = {
        Button(EvictionModal.button_rect(1), function() return I18n.t("eviction.raise") end, {
            style = "accent", emphasis = true, icon = "coin", key_hint = "Esc", on_click = function() self.closed = true end }),
        Button(EvictionModal.button_rect(2), function() return I18n.t("eviction.confirm") end, {
            style = "danger", icon = "dismiss", on_click = function() self:confirm() end }),
    }
end

function EvictionModal:confirm()
    DayCycle.evict(self._workshop)
    self.closed = true
end

function EvictionModal:update(dt, pointer_x, pointer_y)
    self._time = self._time + dt
    self._tweens:update(dt)
    for _, button in ipairs(self._buttons) do
        button:update(dt, pointer_x, pointer_y)
    end
end

function EvictionModal:mousepressed(x, y)
    for _, button in ipairs(self._buttons) do
        if button:contains(x, y) then
            button:press()
        end
    end
    return true
end

function EvictionModal:keypressed(key)
    if Input.is_action(key, "back") or key == "return" or key == "kpenter" then
        self._buttons[1]:press()
    end
end

function EvictionModal:can_cancel()
    return true
end

-- 숫자 칩 한 줄: [심볼] 문구 (가운데 정렬)
local function row(symbol, text, y, color, size, alpha)
    local font = Draw.font(size)
    local width = font:getWidth(text) + 34
    local x = L.x + (L.w - width) / 2
    HudSymbols.draw(symbol, x + 12, y + font:getHeight() / 2, 22)
    Draw.label_text(text, x + 32, y, width, "left", size, color, alpha)
end

function EvictionModal:draw()
    local a, w = self._anim.alpha, self._workshop
    LG.setColor(0, 0, 0, 0.72 * a)
    LG.rectangle("fill", 0, 0, Viewport.width(), Viewport.height())
    LG.push()
    LG.translate(0, self._anim.rise)
    Frame.panel(L.x, L.y, L.w, L.h, { style = "dark", texture = "stone", texture_alpha = 0.16, alpha = a })
    Lettering.draw(I18n.t("eviction.title"), L.x, L.y + 20, L.w, "center", "title", "blood", a)
    local due = w.tribute:due_today(w.day) or 0
    local short = math.max(0, due - w.gold)
    row("seal", I18n.t("eviction.due", { amount = due }), L.y + 86, C.gold, "value_small", a)
    row("coin", I18n.t("eviction.gold", { gold = w.gold }), L.y + 122, C.text, "value_small", a)
    local pulse = 0.65 + 0.35 * math.sin(self._time * 6)
    row("hourglass", I18n.t("eviction.short", { shortfall = short }), L.y + 160, C.danger, "value", a * pulse)
    for _, button in ipairs(self._buttons) do
        button:draw()
    end
    LG.pop()
end

return EvictionModal

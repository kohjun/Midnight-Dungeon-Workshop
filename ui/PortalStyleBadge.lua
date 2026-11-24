-- ui/PortalStyleBadge.lua
-- 포탈 결투 화면 오른쪽 위 스타일 등급 배지 (ui/PortalHudView 가 그린다 — 상태 systems/PortalStyle, 배치 layout.portal.style).
--   어두운 철판 원 + 다음 등급까지 차오르는 게이지 링(등급 색) + 가운데 큰 장식 글자(D 잿빛 · C 청동 · B 은빛 · A 금빛 · S 진홍 불꽃)
--   + 아래 "스타일" 이름표. 등급이 바뀌면 톡 튀며 커지고(오르면 빛 번짐), S 는 링이 맥동한다.

local Class = require("lib.classic")
local EventBus = require("core.EventBus")
local I18n = require("systems.I18n")
local Draw = require("ui.Draw")
local Lettering = require("ui.Lettering")
local LAYOUT = require("data.layout")
local UI = require("data.ui")

local PortalStyleBadge = Class:extend()

local LG = love.graphics
local C = UI.color
local L = LAYOUT.portal.style
local COLORS = { D = { 0.55, 0.52, 0.56 }, C = { 0.78, 0.52, 0.30 }, B = { 0.80, 0.84, 0.92 }, A = { 1.0, 0.80, 0.36 }, S = { 1.0, 0.32, 0.30 } }
local LETTER = { D = "silver", C = "ember", B = "silver", A = "gold", S = "blood" }

function PortalStyleBadge.color(rank)
    return COLORS[rank] or C.text
end

function PortalStyleBadge:new()
    self.pop, self.glow = 0, 0
    EventBus.subscribe("portal:style_rank", function(p)
        self.pop, self.glow = 1, p.up and 1 or 0
    end, { owner = self, priority = -100 })
end

function PortalStyleBadge:destroy()
    EventBus.unsubscribe_owner(self)
end

function PortalStyleBadge:update(dt)
    self.pop, self.glow = math.max(0, self.pop - dt * 3), math.max(0, self.glow - dt * 1.6)
end

function PortalStyleBadge:draw(style, time)
    local rank = style:rank()
    local color = PortalStyleBadge.color(rank)
    local cx, cy, r = L.x, L.y, L.radius
    local scale = 1 + 0.35 * self.pop * math.cos(self.pop * 8)
    LG.setColor(0, 0, 0, 0.5)
    LG.circle("fill", cx + 3, cy + 5, r + 6, 48)
    Draw.set_color({ 0.06, 0.04, 0.07 }, 0.92)
    LG.circle("fill", cx, cy, r + 4, 48)
    Draw.set_color({ 0.62, 0.46, 0.30 })
    LG.setLineWidth(2)
    LG.circle("line", cx, cy, r + 4, 48)
    Draw.set_color(color, 0.25)
    LG.setLineWidth(7)
    LG.circle("line", cx, cy, r - 4, 48)
    local pulse = rank == "S" and 0.25 * math.sin(time * 8) or 0
    Draw.set_color(color, 0.95 + pulse)
    LG.arc("line", "open", cx, cy, r - 4, -math.pi / 2, -math.pi / 2 + math.pi * 2 * math.max(0.02, style:progress()), 48)
    if self.glow > 0 then
        LG.setBlendMode("add")
        Draw.glow(cx, cy, r * 2.2, color, self.glow * 0.7)
        LG.setBlendMode("alpha")
    end
    LG.push()
    LG.translate(cx, cy)
    LG.scale(scale)
    Lettering.draw(rank, -r, -26, r * 2, "center", "headline", LETTER[rank] or "gold")
    LG.pop()
    Draw.text(I18n.t("portal.style.label"), cx - 60, cy + r + 8, 120, "center", UI.font_size.tiny, C.text_dim)
end

return PortalStyleBadge

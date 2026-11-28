-- ui/ForgeStrike.lua
-- 용광로 망치 타격 손맛 (모든 강화 — 규칙 계산 없음, Forge 이벤트만 본다). ui/AmbientEffects 가 소유한다.
--   모으기(forge:started): 망치를 머리 위로 천천히 들어 올리고(ease-out) 멈춘 짧은 정적 — +1 은 0.22초, +2 이상은 가열 0.42초
--     (data/forge.lua 의 anticipation) 동안 모루 위로 빛이 모여든다.
--   내려찍기(forge:resolved): 망치가 모루를 내려찍는 순간 화면 미세 흔들림 · 모루 위 불꽃 · 금빛 스파크 폭발 · 충격 고리
--     성공 = 금빛 · 연마석 대성공 = 더 크게 · 구간 돌파(+5 · +8 · +10) = 하얀 섬광 + 겹고리 / 실패 = 짧은 붉은 섬광 + 회색 쇳가루
--     (소리는 systems/Audio — 타격 forge_strike · 돌파 forge_breakthrough · 균열 forge_crack)
--   FurnaceView 가 draw_hammer 로 망치를 그린다 (망치 원화 cursor_hammer 가 없으면 생략).
--   각성(forge:awakened): 고른 특성 이름의 황금 알림 + 등급 색 섬광.

local Class = require("lib.classic")
local EventBus = require("core.EventBus")
local I18n = require("systems.I18n")
local Draw = require("ui.Draw")
local AwakenText = require("ui.AwakenText")
local SpriteBank = require("ui.SpriteBank")
local ART = require("data.art")
local FORGE = require("data.forge")
local UI = require("data.ui")

local ForgeStrike = Class:extend()

local LG = love.graphics
local C = UI.color
local FIRE = { 1.0, 0.55, 0.15 }
local SPARKS = { C.gold, { 1, 1, 1 }, FIRE }
local ASH = { { 0.55, 0.52, 0.52 }, { 0.35, 0.33, 0.34 }, { 0.8, 0.3, 0.2 } }
local REST, RAISED, DOWN = -0.9, -1.55, -0.1     -- 망치 각도 (라디안)
local SLAM_TIME = 0.16
local STRIKE = FORGE.strike         -- 흔들림 · 스파크 수 (쓸 때마다 읽는다 — --tune 이 실시간으로 바꾼다)

function ForgeStrike:new(fx)
    self._fx = fx
    self.charge, self.slam = nil, 0       -- charge = { t, duration } (모으는 중) · slam = 내려찍은 뒤 남은 시간
    EventBus.subscribe("forge:started", function(p)
        self.charge = { t = 0, duration = p.duration or 0.22 }
    end, { owner = self, priority = -100 })
    EventBus.subscribe("forge:resolved", function(p)
        self.charge, self.slam = nil, SLAM_TIME
        self:_impact(p)
    end, { owner = self, priority = -100 })
    EventBus.subscribe("forge:awakened", function(p)      -- 각성 특성을 고른 순간: 황금 알림 + 금빛 고리
        EventBus.emit("ui:message", { kind = "good", text = I18n.t("awaken.toast", {
            name = I18n.item_name(p.item), trait = AwakenText.name(p.trait) }) })
        fx:flash(AwakenText.tier_color(AwakenText.tier(p.trait)), 0.3, 0.3)
    end, { owner = self, priority = -100 })
end

function ForgeStrike:destroy()
    EventBus.unsubscribe_owner(self)
end

-- 내려찍는 순간의 화면 손맛
function ForgeStrike:_impact(p)
    local fx, x, y = self._fx, p.x, p.y + 12
    if p.success then
        local big = p.overclock or p.breakthrough
        fx:shake(p.breakthrough and STRIKE.shake_break or (big and STRIKE.shake_big or STRIKE.shake))
        local played = fx.vfx ~= nil and fx:vfx("anvil_spark", x, y - 10, { scale = big and 1.25 or 0.95 })
        if played then
            if p.breakthrough then
                fx:flash({ 1, 1, 1 }, 0.5, 0.35)
                fx:vfx("parry_flash", x, y - 12, { scale = 1.3 })
            end
        else
            fx:burst(x, y, { count = math.floor(big and STRIKE.sparks_big or STRIKE.sparks), colors = SPARKS, speed_min = 140, speed_max = big and 560 or 380, shape = "spark",
                angle = -math.pi / 2, spread = 2.4, gravity = 520, life_max = 0.9 })
            fx:burst(x, y, { count = 18, colors = { FIRE, C.gold }, speed_max = 160, gravity = -90, angle = -math.pi / 2, spread = 1.0,
                life_max = 0.7, size_max = 5 })
            fx:ring(x, y, C.gold, { from = 8, to = big and 150 or 90, life = 0.4, width = 5 })
            if p.breakthrough then
                fx:flash({ 1, 1, 1 }, 0.5, 0.35)
                fx:ring(x, y, { 1, 1, 1 }, { from = 20, to = 240, life = 0.6, width = 7 })
                fx:ring(x, y, C.gold, { from = 10, to = 320, life = 0.8, width = 4 })
            end
        end
    elseif p.outcome ~= "destroyed" then          -- 유지 · 하락 (파괴는 ui/ForgeDrama 의 균열 연출)
        fx:shake(STRIKE.shake_fail)
        fx:flash({ 0.7, 0.08, 0.06 }, 0.32, 0.22)
        fx:burst(x, y, { count = 26, colors = ASH, speed_min = 80, speed_max = 300, gravity = 600, shape = "square", size_max = 4,
            life_max = 0.7 })
    end
end

function ForgeStrike:update(dt)
    if self.charge ~= nil then
        self.charge.t = self.charge.t + dt
    end
    self.slam = math.max(0, self.slam - dt)
end

-- 망치 각도: 모으는 동안 들어 올려 멈춤 → 내려찍은 직후 모루에 닿은 자세 → 다시 쉼. 그릴 것이 없으면 nil
function ForgeStrike:hammer_angle()
    if self.slam > 0 then
        local k = 1 - self.slam / SLAM_TIME
        return k < 0.35 and DOWN or DOWN + (REST - DOWN) * ((k - 0.35) / 0.65)
    elseif self.charge ~= nil then
        local p = math.min(1, self.charge.t / math.max(0.01, self.charge.duration * 0.7))
        return REST + (RAISED - REST) * (1 - (1 - p) ^ 3)
    end
    return nil
end

-- 용광로 칸 오른쪽 위에서 모루 작업면(fx, fy) 위로 휘두르는 망치 + 모으는 동안 작업면에 모이는 빛
function ForgeStrike:draw_hammer(x, y, w, fx, fy)
    local angle = self:hammer_angle()
    local hammer = SpriteBank.image("cursor_hammer")
    if angle == nil then
        return
    end
    if self.charge ~= nil then
        local p = math.min(1, self.charge.t / math.max(0.01, self.charge.duration))
        LG.setBlendMode("add")
        Draw.set_color(FIRE, 0.2 + 0.5 * p)
        LG.circle("line", fx, fy - 6, 42 * (1 - p) + 8, 32)
        Draw.glow(fx, fy - 6, 30 + 20 * p, C.gold, 0.25 + 0.45 * p)
        LG.setBlendMode("alpha")
    end
    if hammer == nil then
        return
    end
    local hs = ART.anvil.hammer_size / hammer:getWidth()
    LG.push()
    LG.translate(x + w - 4, y + 18)
    LG.rotate(angle)
    LG.setColor(1, 1, 1, 1)
    LG.draw(hammer, -0.92 * hammer:getWidth() * hs, -0.92 * hammer:getHeight() * hs, 0, hs, hs)
    LG.pop()
    if self.slam > SLAM_TIME * 0.5 then                   -- 내려찍은 순간 작업면의 하얀 섬광
        LG.setBlendMode("add")
        Draw.glow(fx, fy - 4, 46, { 1, 1, 1 }, (self.slam / SLAM_TIME) * 0.8)
        LG.setBlendMode("alpha")
    end
end

return ForgeStrike

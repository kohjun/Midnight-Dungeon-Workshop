-- ui/ChainCounter.lua
-- 밤 레인 연쇄 처치 카운터 (ui/AttackEffects 가 소유 · 갱신 · 그린다 — 규칙 계산 없음, combat:monster_killed 만 본다).
-- 전투 시간 기준 window 초 안에 쓰러진 마리 수를 세어 show 마리부터 레인 오른쪽 위(배속 칸 아래 — 새벽 막대 · 중간 보스 바 ·
-- 가운데 알림 배너를 피한다)에 "연쇄 ×N"을 띄우고(늘 때마다 톡 튐),
-- burst 마리에 처음 닿으면 폭발 고리 · 섬광 + "ui:chain_burst" (효과음은 data/audio.lua 의 events). 처치가 끊기면 life 초 뒤 사라진다.
-- 수치 · 시안은 data/ui.lua 의 chain (style 1 = 금박 숫자 · 2 = 붉은 잉크 도장 — --tune 손맛 탭에서 고른다).

local Class = require("lib.classic")
local EventBus = require("core.EventBus")
local I18n = require("systems.I18n")
local Draw = require("ui.Draw")
local Lettering = require("ui.Lettering")
local LAYOUT = require("data.layout")
local UI = require("data.ui")

local ChainCounter = Class:extend()

local LG = love.graphics
local CHAIN = UI.chain              -- 쓸 때마다 읽는다 (--tune 이 바꾼다)
local LANE = LAYOUT.night.lane
local TIER_STYLES = { "silver", "gold", "ember", "blood" }      -- 마리 수가 늘수록 (show · burst · burst x1.5 · x2)
local TIER_GLOWS = {
    { 0.72, 0.80, 0.96 }, UI.color.gold, UI.color.overclock, UI.color.danger,
}
local X, Y = LANE.x + LANE.w - 130, 204       -- 배속 틀 · [피해] 버튼 아래

-- 글자 가운데 (스모크 테스트가 픽셀을 본다)
function ChainCounter.anchor()
    return X, Y
end

function ChainCounter:new(fx)
    self._fx = fx
    self:reset()
    EventBus.subscribe("phase:night_started", function() self:reset() end, { owner = self, priority = -100 })
    EventBus.subscribe("combat:monster_killed", function(p) self:_on_kill(p) end, { owner = self, priority = -100 })
end

function ChainCounter:destroy()
    EventBus.unsubscribe_owner(self)
end

function ChainCounter:reset()
    self._kills, self.count, self.best, self.timer, self.pop, self._burst = {}, 0, 0, 0, 0, false
end

function ChainCounter:_on_kill(p)
    local now = p.combat ~= nil and p.combat.elapsed or 0
    local kills = self._kills
    kills[#kills + 1] = now
    while #kills > 0 and now - kills[1] > CHAIN.window do
        table.remove(kills, 1)
    end
    if #kills < CHAIN.show then
        return
    end
    self.count, self.best, self.timer, self.pop = #kills, math.max(self.best, #kills), CHAIN.life, 1
    if #kills >= CHAIN.burst and not self._burst then
        self._burst = true
        self._fx:ring(X, Y + 20, UI.color.gold, { from = 20, to = 260, life = 0.55, width = 6 })
        self._fx:burst(X, Y + 12, { count = 24, colors = { UI.color.gold, { 1, 1, 1 }, UI.color.overclock },
            speed_min = 90, speed_max = 310, shape = "spark", life_max = 0.65 })
        self._fx:flash(UI.color.gold, 0.22, 0.25)
        EventBus.emit("ui:chain_burst", { count = #kills })
    end
end

function ChainCounter:update(dt)
    self.pop = math.max(0, self.pop - dt * 5)
    if self.timer > 0 then
        self.timer = math.max(0, self.timer - dt)
        if self.timer == 0 then
            self.count, self._burst = 0, false
        end
    end
end

local function tier(count)
    local burst = CHAIN.burst
    return count >= burst * 2 and 4 or (count >= burst * 1.5 and 3 or (count >= burst and 2 or 1))
end

function ChainCounter:draw()
    if self.timer <= 0 or self.count < CHAIN.show then
        return
    end
    local alpha = math.min(1, self.timer / 0.3)
    local level = tier(self.count)
    local bounce = 0.38 * self.pop * math.cos((1 - self.pop) * 10)
    local scale = 1 + math.max(0, bounce) + 0.08 * (level - 1)
    local jitter = level >= 3 and self.pop * 2.5 or 0
    local jx = jitter > 0 and math.sin(self.timer * 120) * jitter or 0
    local text = I18n.t("fx.chain", { count = self.count })
    Draw.glow(X, Y + 6, 72 + level * 14, TIER_GLOWS[level], (0.28 + 0.24 * self.pop) * alpha)
    LG.push()
    LG.translate(X + jx, Y)
    if math.floor(CHAIN.style + 0.5) == 2 then      -- 시안 2: 비스듬한 붉은 잉크 도장
        LG.rotate(-0.12)
        Lettering.draw(text, -240 / scale, -18, 480 / scale, "center", "headline", "blood", alpha)
    else                                            -- 시안 1: 단계마다 색이 오르는 금박 숫자
        LG.scale(scale, scale)
        Lettering.draw(text, -240, -18, 480, "center", "headline", TIER_STYLES[level], alpha)
    end
    LG.pop()
end

return ChainCounter

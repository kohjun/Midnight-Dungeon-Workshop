-- ui/FlawHint.lua
-- 공방 개조 '자동 판별 보조'(data/upgrades.lua 의 keen_insight → 효과 flaw_hint 단계): 손님이 유물을 올린 뒤 hint.delays[단계] 초가
-- 지나면 아직 드러나지 않은 결함(저주 · 균열) 자리에 희미하게 맥동하는 점선 고리를, 2단계부터는 등급 위조가 의심되는 유물의
-- 왼쪽 위에 보랏빛 "?" 인장을 띄운다 — 직접 UV 로 훑어야 값이 깎이는 것은 그대로(표식은 어디를 볼지만 알려 준다).
-- ui/AmbientEffects 가 소유하고(update), ui/DayLayoutView 가 작업대 위에 그린다. 규칙 계산 없음.

local Class = require("lib.classic")
local EventBus = require("core.EventBus")
local Appraisal = require("systems.Appraisal")
local Draw = require("ui.Draw")
local ITEMS = require("data.items")
local UPGRADES = require("data.upgrades")

local FlawHint = Class:extend()

local LG = love.graphics
local FLAW_COLORS = { curse = { 0.78, 0.36, 1.0 }, crack = { 1.0, 0.36, 0.28 } }
local FORGERY = { 0.72, 0.52, 1.0 }

function FlawHint:new()
    self.t, self.item = 0, nil
    EventBus.subscribe("appraisal:customer_arrived", function(p)
        self.t, self.item = 0, p.item
    end, { owner = self, priority = -100 })
end

function FlawHint:destroy()
    EventBus.unsubscribe_owner(self)
end

function FlawHint:update(dt)
    self.t = self.t + dt
end

-- 지금 표식이 보이는가 (단계 · 지연이 지났고 아직 사지 않은 그 손님 유물)
function FlawHint:active(workshop)
    local level = workshop.upgrades:stat("flaw_hint", 0)
    local item = workshop.appraisal:bench_item()
    if level <= 0 or item == nil or item.owned or item ~= self.item then
        return nil
    end
    local delay = UPGRADES.hint.delays[math.min(level, #UPGRADES.hint.delays)]
    return self.t >= delay and level or nil, item, delay
end

local function dashed_ring(x, y, r, color, alpha)
    Draw.set_color(color, alpha)
    LG.setLineWidth(2)
    for i = 0, 11 do
        local a = i / 12 * math.pi * 2
        LG.arc("line", "open", x, y, r, a, a + math.pi / 12, 4)
    end
end

function FlawHint:draw(workshop, time)
    local level, item, delay = self:active(workshop)
    if level == nil then
        return
    end
    local cx, cy, size = Appraisal.bench_geometry()
    local fade = math.min(1, (self.t - delay) / 0.5)
    local pulse = 0.5 + 0.5 * math.sin(time * 4)
    if item.flaw ~= nil and not item.revealed.flaw then             -- 결함 의심 자리
        local x, y = cx + item.flaw_mark.x * size, cy + item.flaw_mark.y * size
        local color = FLAW_COLORS[item.flaw] or FLAW_COLORS.crack
        dashed_ring(x, y, 15 + 3 * pulse, color, (0.28 + 0.22 * pulse) * fade)
        Draw.set_color(color, 0.35 * fade)
        LG.circle("fill", x, y, 2.5, 8)
    end
    local forged = ITEMS.grades[item.grade].rank < ITEMS.grades[item.claimed_grade].rank
    if level >= 2 and forged and not item.revealed.grade then       -- 등급 위조 의심: 왼쪽 위 보랏빛 인장
        local x, y = cx - size * 0.44, cy - size * 0.44
        dashed_ring(x, y, 11, FORGERY, (0.3 + 0.2 * pulse) * fade)
        Draw.text("?", x - 10, y - 9, 20, "center", "button", FORGERY, (0.55 + 0.3 * pulse) * fade)
    end
end

return FlawHint

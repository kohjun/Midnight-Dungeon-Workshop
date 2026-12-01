-- systems/BlinkTimer.lua
-- 눈 깜빡임 타이머 (수치 data/idle_anim.lua 의 blink, 덧그림 ui/PortraitAnim). 그리기 금지 — 상태만.
--   open(다음 깜빡임까지 interval 초) → closed(closed 초) → open, double_chance 확률로 closed → gap(double_gap 초) → closed → open.
-- 난수는 연출 전용 스트림 RNG.stream("fx") (게임 규칙 난수와 무관). rng 를 주면 그것을 쓴다(시험용 — float(min, max) · chance(p)).
--   BlinkTimer(rng) · update(dt) → 감았는가 · is_closed() · state ("open" | "closed" | "gap") · blinks(지금까지 감은 횟수)

local Class = require("lib.classic")
local RNG = require("core.RNG")
local IDLE = require("data.idle_anim")

local BlinkTimer = Class:extend()

function BlinkTimer:new(rng)
    self._rng = rng or RNG.stream("fx")
    self.state, self.blinks = "open", 0
    self._again = false
    self._left = self:_wait()
end

function BlinkTimer:_wait()
    local range = IDLE.blink.interval
    return self._rng:float(range[1], range[2])
end

function BlinkTimer:_close()
    self.state, self._left = "closed", IDLE.blink.closed
    self.blinks = self.blinks + 1
end

function BlinkTimer:is_closed()
    return self.state == "closed"
end

function BlinkTimer:update(dt)
    local left = math.max(0, dt or 0)
    while left > 0 do
        if self._left > left then
            self._left = self._left - left
            break
        end
        left = left - self._left
        if self.state == "open" then
            self._again = self._rng:chance(IDLE.blink.double_chance)
            self:_close()
        elseif self.state == "closed" and self._again then
            self._again = false
            self.state, self._left = "gap", IDLE.blink.double_gap
        elseif self.state == "gap" then
            self:_close()
        else
            self.state, self._left = "open", self:_wait()
        end
    end
    return self:is_closed()
end

return BlinkTimer

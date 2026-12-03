-- systems/CombatLocks.lua
-- Combat 믹스인: 밤 동안 진열장 칸 봉인 — 그 칸의 무기는 사격하지 않는다 (Combat._update_weapons 가 is_locked 로 묻는다).
--   webs : 문지기 골렘의 거미줄 · 분기 군주의 덩굴 (칸 → 남은 클릭 수). 플레이어가 그 칸을 클릭해 걷어 내거나(hit_web),
--          건 뒤 duration 초가 지나면 저절로 풀린다(tick_webs — 2026-12-03, 예전에는 그 밤 내내 남았다).
--   spin_web(index, clicks, duration) : 거미줄 · 덩굴 걸기 / web_time(index) : 남은 초 (없으면 nil)
-- 새벽(Combat:end_night)과 밤 시작(Combat:start)에 비운다. 그리기 금지 (ui/GridView 가 webs 를 읽는다).

local EventBus = require("core.EventBus")
local Grid = require("systems.Grid")

local CombatLocks = {}

local METHODS = {}

function METHODS:is_locked(index)
    return self.webs[index] ~= nil
end

function METHODS:spin_web(index, clicks, duration)
    self.webs[index] = clicks
    self._web_left = self._web_left or {}
    self._web_left[index] = duration
end

function METHODS:web_time(index)
    return self.webs[index] ~= nil and self._web_left ~= nil and self._web_left[index] or nil
end

local function release(self, index, expired)
    self.webs[index] = nil
    if self._web_left ~= nil then
        self._web_left[index] = nil
    end
    local x, y = Grid.cell_center(index)
    EventBus.emit("boss:web_cleared", { index = index, x = x, y = y, expired = expired })
end

-- 시간이 다 된 거미줄 · 덩굴을 푼다 (BossPatterns:update 가 매 프레임 — Combat 이 webs 를 비우면 남은 시간도 버린다)
function METHODS:tick_webs(dt)
    local left = self._web_left
    if left == nil then
        return
    end
    for index, time in pairs(left) do
        if self.webs[index] == nil then
            left[index] = nil
        elseif time - dt <= 0 then
            release(self, index, true)
        else
            left[index] = time - dt
        end
    end
end

-- 거미줄 칸 클릭: 남은 클릭 수를 줄이고 0 이면 해제. 거미줄이 있던 칸이면 true
function METHODS:hit_web(index)
    local left = self.webs[index]
    if left == nil then
        return false
    end
    left = left - 1
    if left <= 0 then
        release(self, index, false)
    else
        self.webs[index] = left
        local x, y = Grid.cell_center(index)
        EventBus.emit("boss:web_struck", { index = index, left = left, x = x, y = y })
    end
    return true
end

function CombatLocks.install(class)
    for name, method in pairs(METHODS) do
        class[name] = method
    end
end

return CombatLocks

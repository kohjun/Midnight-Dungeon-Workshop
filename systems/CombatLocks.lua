-- systems/CombatLocks.lua
-- Combat 믹스인: 밤 동안 진열장 칸 봉인 — 그 칸의 무기는 사격하지 않는다 (Combat._update_weapons 가 is_locked 로 묻는다).
--   webs : 문지기 골렘의 거미줄 (칸 → 남은 클릭 수). 플레이어가 그 칸을 클릭해 걷어 낸다 (hit_web)
-- 새벽(Combat:end_night)과 밤 시작(Combat:start)에 비운다. 그리기 금지 (ui/GridView 가 webs 를 읽는다).

local EventBus = require("core.EventBus")
local Grid = require("systems.Grid")

local CombatLocks = {}

local METHODS = {}

function METHODS:is_locked(index)
    return self.webs[index] ~= nil
end

-- 거미줄 칸 클릭: 남은 클릭 수를 줄이고 0 이면 해제. 거미줄이 있던 칸이면 true
function METHODS:hit_web(index)
    local left = self.webs[index]
    if left == nil then
        return false
    end
    left = left - 1
    local x, y = Grid.cell_center(index)
    if left <= 0 then
        self.webs[index] = nil
        EventBus.emit("boss:web_cleared", { index = index, x = x, y = y })
    else
        self.webs[index] = left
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

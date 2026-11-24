-- ui/PortalCamera.lua
-- 포탈 결투 화면의 시간 · 카메라 손맛 (states/PortalBattleState 가 소유 — 규칙 계산 없음, 수치 data/portal_combat.lua 의 feel).
--   저스트 가드(portal:just_guard): just_slow.real 초(실제 시간) 동안 결투 시간 배속 just_slow.scale (슬로모션) +
--     카메라 미세 줌 zoom.scale — 주인공과 보스가 맞부딪힌 자리를 중심으로 재빨리 들어가 hold 초 머문 뒤 out 초에 걸쳐 부드럽게 돌아온다
--   push() / pop() 사이에 그린 것(결투장 · 연출)만 줌이 걸린다 — HUD 는 그대로.

local Class = require("lib.classic")
local EventBus = require("core.EventBus")
local PORTAL = require("data.portal_combat")

local PortalCamera = Class:extend()

local FEEL = PORTAL.feel
local ZOOM_IN = 0.06

function PortalCamera:new()
    self.slow, self.zoom_t, self.fx, self.fy = 0, nil, 640, 400
    EventBus.subscribe("portal:just_guard", function(p)
        self.slow = FEEL.just_slow.real
        self.zoom_t = 0
        local bx = p.bx or p.x + (p.facing or 1) * 120
        self.fx, self.fy = (p.x + math.max(math.min(bx, p.x + 160), p.x - 160)) / 2, p.y - 90
    end, { owner = self, priority = -100 })
end

function PortalCamera:destroy()
    EventBus.unsubscribe_owner(self)
end

-- 실제 시간 dt 로 진행
function PortalCamera:update(dt)
    self.slow = math.max(0, self.slow - dt)
    if self.zoom_t ~= nil then
        self.zoom_t = self.zoom_t + dt
        if self.zoom_t >= ZOOM_IN + FEEL.zoom.hold + FEEL.zoom.out then
            self.zoom_t = nil
        end
    end
end

-- 결투 시간 배속 (슬로모션 중이면 just_slow.scale)
function PortalCamera:time_scale()
    return self.slow > 0 and FEEL.just_slow.scale or 1
end

function PortalCamera:is_slow()
    return self.slow > 0
end

-- 지금 줌 배율 (1 = 기본)
function PortalCamera:zoom()
    local t = self.zoom_t
    if t == nil then
        return 1
    end
    local peak = FEEL.zoom.scale - 1
    if t < ZOOM_IN then
        return 1 + peak * (t / ZOOM_IN)
    elseif t < ZOOM_IN + FEEL.zoom.hold then
        return 1 + peak
    end
    local k = math.min(1, (t - ZOOM_IN - FEEL.zoom.hold) / FEEL.zoom.out)
    return 1 + peak * (1 - k) * (1 - k)
end

function PortalCamera:push()
    local z = self:zoom()
    love.graphics.push()
    if z ~= 1 then
        love.graphics.translate(self.fx, self.fy)
        love.graphics.scale(z)
        love.graphics.translate(-self.fx, -self.fy)
    end
end

function PortalCamera:pop()
    love.graphics.pop()
end

return PortalCamera

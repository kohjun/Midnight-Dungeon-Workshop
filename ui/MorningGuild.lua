-- ui/MorningGuild.lua
-- 밤이 끝나고 새 아침(낮)이 되면 길드 창을 [길드 의뢰] 탭으로 스스로 연다 (RunState 가 매 프레임 update). 규칙 계산 없음.
--   열 때: 오늘 고를 의뢰 후보가 남아 있거나 받을 보상이 있을 때 (GuildQuests:wants_attention) — 하루 한 번만, 화면 전환 · 다른 창이
--   끝난 뒤(길드 보급 상점을 닫고 아침이 오면 그 뒤에).
--   열지 않을 때: 튜토리얼 진행 중 · '스승의 흔적' 포탈 원정 당일 낮(원정 예고 확인이 먼저) · 런을 시작하거나 이어 한 그날.
--   자동으로 열린 창도 ESC · [닫기] 한 번으로 닫힌다 (ui/GuildModalView).

local Class = require("lib.classic")
local PortalExpedition = require("systems.PortalExpedition")
local TransitionManager = require("ui.TransitionManager")

local MorningGuild = Class:extend()

function MorningGuild:new(workshop)
    self._workshop = workshop
    self.checked_day = workshop.day          -- 시작한 날 · 이어 한 날은 열지 않는다
    self.opened = 0                          -- 스스로 연 횟수 (개발 도구용)
end

-- 지금 아침에 열어야 하는가 (규칙: 위 머리말)
function MorningGuild:wants(workshop)
    local tutorial = workshop.tutorial
    if tutorial ~= nil and tutorial:is_active() then
        return false
    end
    if PortalExpedition.for_day(workshop, workshop.day) ~= nil then
        return false
    end
    return workshop.quests:wants_attention()
end

function MorningGuild:update(overlays)
    local w = self._workshop
    if w.phase ~= "day" or w.result ~= nil or w.day == self.checked_day or TransitionManager.is_active() or overlays:any_open() then
        return false
    end
    self.checked_day = w.day
    if not self:wants(w) then
        return false
    end
    overlays:open("guild")
    self.opened = self.opened + 1
    return true
end

return MorningGuild

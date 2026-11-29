-- ui/MorningGuild.lua
-- 밤이 끝나고 새 아침(낮)이 되면 길드 창을 [길드 의뢰] 탭으로 스스로 연다 (RunState 가 매 프레임 update). 규칙 계산 없음.
--   열 때: 3일 주기로 새 의뢰 후보가 갱신된 날(2 · 5 · 8 …일, 고를 수 있을 때 — 셋 중 하나를 반드시 골라야 닫히는 "guild_pick")
--   또는 받을 보상이 있을 때(수락한 의뢰 핀 게시판 "quests" — [보상 수령]) (GuildQuests:morning_attention) — 하루 한 번만, 화면 전환 · 다른 창이
--   끝난 뒤(길드 보급 상점을 닫고 아침이 오면 그 뒤에).
--   열지 않을 때: 튜토리얼 진행 중 · '스승의 흔적' 포탈 원정 당일 낮(원정 예고 확인이 먼저) · 런을 시작하거나 이어 한 그날
--   (단 갱신일 낮에 아직 고르지 않은 후보가 남은 채로 이어 하면 그 자리에서 반드시 고르는 창을 연다 — 종료로 선택을 건너뛰지 않게).
--   보상만 있어 열린 핀 게시판은 ESC · [닫기] 한 번으로 닫힌다 (ui/AcceptedQuestBoardView).
-- 그보다 먼저(낮 · 밤 모두, 다른 창 · 화면 전환이 없을 때): 점진적 해금 안내(ui/UnlockNotice — 2 · 3일차 아침 엘리나 · 1일차 밤
--   과부하 레버) → 강화 각성 3택1(ui/ForgeAwakenModal — +5 · +8 · +10 돌파) → 무기 3성 분기(ui/EvolutionBranchModal) →
--   돌발 용사 매입 제안(ui/SpecialBuyerModal — 낮) 순으로 연다.

local Class = require("lib.classic")
local PortalExpedition = require("systems.PortalExpedition")
local TransitionManager = require("ui.TransitionManager")
local UnlockNotice = require("ui.UnlockNotice")
local ForgeAwakenModal = require("ui.ForgeAwakenModal")
local EvolutionBranchModal = require("ui.EvolutionBranchModal")
local SpecialBuyerModal = require("ui.SpecialBuyerModal")

local MorningGuild = Class:extend()

function MorningGuild:new(workshop)
    self._workshop = workshop
    local q = workshop.quests                -- 시작한 날 · 이어 한 날은 열지 않는다 (고르지 않은 갱신일 후보가 남았으면 연다)
    self.checked_day = not (q:is_refresh_day(workshop.day) and q:selectable_count() > 0) and workshop.day or nil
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
    return workshop.quests:morning_attention(workshop.day)
end

function MorningGuild:update(overlays)
    local w = self._workshop
    if w.result ~= nil or TransitionManager.is_active() or overlays:any_open()
        or (overlays.is_busy ~= nil and overlays:is_busy()) then        -- 흡수 연출이 끝난 뒤 3성 분기 창
        return false
    end
    if UnlockNotice.wants(w) then                   -- 해금 안내가 아침 길드 창보다 먼저
        overlays:open("unlock")
        return false
    elseif ForgeAwakenModal.wants(w) then           -- 강화 돌파 각성 3택1
        overlays:open("awaken")
        return false
    elseif EvolutionBranchModal.wants(w) then       -- 무기 3성 진화 분기 2택1
        overlays:open("evolution")
        return false
    elseif SpecialBuyerModal.wants(w) then          -- 돌발 용사 진열장 고가 매입 제안
        overlays:open("buyer")
        return false
    end
    if w.phase ~= "day" or w.day == self.checked_day then
        return false
    end
    self.checked_day = w.day
    if not self:wants(w) then
        return false
    end
    local q = w.quests
    overlays:open((q:is_refresh_day(w.day) and q:selectable_count() > 0) and "guild_pick" or "quests")
    self.opened = self.opened + 1
    return true
end

return MorningGuild

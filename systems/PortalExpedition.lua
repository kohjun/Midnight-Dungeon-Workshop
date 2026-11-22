-- systems/PortalExpedition.lua
-- '스승의 흔적' 포탈 원정의 일정 · 진입 · 정산 (수치 data/portal_combat.lua 의 expeditions · bosses.*.reward).
-- 원정 밤(30일차 정찰 · 60일차 최종 결전)에는 공방 수성 대신 포탈 내부 1:1 결투를 치른다. 1~4단계 계약에는 원정이 없다.
--   for_day(workshop, day) : 그 날 밤의 원정 (캠페인 · 일정이 맞으면 data 항목, 아니면 nil)
--   begin(workshop)        : Workshop:start_night 가 부른다 — phase = "portal", 레인 밤 집계를 비우고(Combat:quiet_night),
--                            최종 결전이면 돌입 순간의 봉인진 점화 수를 스냅숏(master_trace.final_lit), workshop.portal = PortalCombat
--                            → "phase:portal_started" { workshop, day, boss, final, lit }
--   finish(workshop)       : 결투가 끝난 뒤 (화면 = states/PortalBattleState, 시뮬 = tools/BalancePortal)
--     승리 · 정찰: 아직 안 열린 수기 1편(남았으면) + 연마석 + 골드 → DayCycle.finish_night (새벽 정산 · 결계 유지비 · 다음 날)
--     승리 · 최종: 스냅숏 점화 수로 결말 확정(master_trace.final — 4/4 면 진엔딩, 아니면 숨은 결말) → DayCycle.finish_night → 승리
--     패배(주인공 HP 0): 그 자리에서 런 종료 (workshop.result = "defeat")
--   → "phase:portal_ended" { day, outcome, boss, final, rewards = { journal, stones, gold } }
-- 원정 밤은 진열장 · 방벽을 쓰지 않으므로 새벽 무피해 보너스 · 저주 대가 · 과부하 시험도 없다.

local EventBus = require("core.EventBus")
local DayCycle = require("systems.DayCycle")
local PortalCombat = require("systems.PortalCombat")
local PORTAL = require("data.portal_combat")

local PortalExpedition = {}

function PortalExpedition.for_day(workshop, day)
    if workshop.master_trace == nil then
        return nil
    end
    for _, expedition in ipairs(PORTAL.expeditions) do
        if expedition.day == day and day <= workshop.max_days then
            return expedition
        end
    end
    return nil
end

function PortalExpedition.tonight(workshop)
    return PortalExpedition.for_day(workshop, workshop.day)
end

function PortalExpedition.begin(workshop)
    local expedition = PortalExpedition.tonight(workshop)
    assert(expedition ~= nil, "PortalExpedition.begin: no expedition tonight")
    local trace = workshop.master_trace
    workshop.phase = "portal"
    workshop.combat:quiet_night()
    if expedition.final then
        trace.final_lit = trace:lit_count()
    end
    workshop.portal = PortalCombat(workshop, expedition)
    EventBus.emit("phase:portal_started", { workshop = workshop, day = workshop.day, boss = expedition.boss,
        final = expedition.final == true, lit = trace:lit_count() })
    return true
end

local function grant_rewards(workshop, boss)
    local reward, got = PORTAL.bosses[boss].reward or {}, {}
    if reward.journal then
        got.journal = workshop.master_trace:grant_journal()
    end
    if (reward.stones or 0) > 0 then
        workshop:add_stones(reward.stones, "portal")
        got.stones = reward.stones
    end
    if (reward.gold or 0) > 0 then
        workshop:add_gold(reward.gold, "portal")
        got.gold = reward.gold
    end
    return got
end

-- 결투 결과를 반영한다. 반환: 보상 표 (패배 · 최종 결전이면 빈 표)
function PortalExpedition.finish(workshop)
    local portal = workshop.portal
    assert(portal ~= nil and portal.outcome ~= nil, "PortalExpedition.finish: the duel is not over")
    local expedition, trace = portal.expedition, workshop.master_trace
    local won, rewards = portal.outcome == "won", {}
    trace.expeditions[workshop.day] = portal.outcome
    if expedition.final then
        trace:resolve_final(won, trace.final_lit or 0)
    elseif won then
        rewards = grant_rewards(workshop, expedition.boss)
    end
    workshop.portal = nil
    EventBus.emit("phase:portal_ended", { day = workshop.day, outcome = portal.outcome, boss = expedition.boss,
        final = expedition.final == true, rewards = rewards })
    if won then
        DayCycle.finish_night(workshop)
    else
        workshop.result = "defeat"
    end
    return rewards
end

return PortalExpedition

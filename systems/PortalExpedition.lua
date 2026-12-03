-- systems/PortalExpedition.lua
-- '스승의 흔적' 포탈 원정의 일정 · 진입 · 정산 (수치 data/portal_combat.lua 의 expeditions · bosses.*.reward).
-- 원정 밤(30일차 정찰 · 60일차 최종 결전)에는 공방 수성 대신 포탈 내부 1:1 결투를 치른다. 1~4단계 계약에는 원정이 없다.
--   for_day(workshop, day) : 그 날 밤의 원정 (캠페인 · 일정이 맞으면 data 항목, 아니면 nil)
--   begin(workshop)        : Workshop:start_night 가 부른다 — phase = "portal", 레인 밤 집계를 비우고(Combat:quiet_night),
--                            최종 결전이면 돌입 순간의 봉인진 점화 수를 스냅숏(master_trace.final_lit), workshop.portal = PortalCombat
--                            → "phase:portal_started" { workshop, day, boss, final, lit }
--   finish(workshop)       : 결투가 끝난 뒤 (화면 = states/PortalBattleState, 시뮬 = tools/BalancePortal)
--     승리 · 정찰: 아직 안 열린 수기 1편(남았으면) + 연마석 + 골드 — 골드 · 연마석은 결투의 최종 스타일 등급 배율(D/C x1 · B x1.15 ·
--                  A x1.35 · S x1.6, data/portal_combat.lua 의 style.reward_mult)을 곱한다 → DayCycle.finish_night (새벽 정산 · 길드 상점 · 다음 날 — 결계 유지비는 돌입 전 낮에 냈다)
--     승리 · 최종: 스냅숏 점화 수로 결말 확정(master_trace.final — 4/4 면 진엔딩, 아니면 숨은 결말) → DayCycle.finish_night → 승리
--     패배(주인공 HP 0): 그 자리에서 런 종료 (workshop.result = "defeat")
--   → "phase:portal_ended" { day, outcome, boss, final, grade, rewards = { journal, stones, gold, grade, mult } }
-- 원정 밤은 진열장 · 방벽을 쓰지 않으므로 새벽 무피해 보너스 · 저주 대가 · 과부하 시험도 없다.
-- 심연 무한 모드(어떤 계약이든)는 20일마다 포탈 정예 결전(systems/EndlessMode.elite_offer — 강화판 수문장/스승, kind = "elite")을
--   그날 낮에 도전하기로 고른 밤만 치른다: 보상 = 원정 표의 reward(스타일 배율 곱함), 패배 = 무한 모드 종료 → "phase:portal_ended" 의 elite = k

local EventBus = require("core.EventBus")
local DayCycle = require("systems.DayCycle")
local PortalCombat = require("systems.PortalCombat")
local PORTAL = require("data.portal_combat")

local PortalExpedition = {}

function PortalExpedition.for_day(workshop, day)
    local elite = workshop.endless ~= nil and workshop.endless:expedition_for(day) or nil
    if elite ~= nil or workshop.master_trace == nil then
        return elite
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
        final = expedition.final == true, lit = trace ~= nil and trace:lit_count() or 0, elite = expedition.elite })
    return true
end

local function grant_rewards(workshop, expedition, grade, mult)
    local reward, got = expedition.reward or PORTAL.bosses[expedition.boss].reward or {}, { grade = grade, mult = mult }
    if reward.journal and workshop.master_trace ~= nil then
        got.journal = workshop.master_trace:grant_journal()
    end
    if (reward.stones or 0) > 0 then
        got.stones = math.floor(reward.stones * mult + 0.5)
        workshop:add_stones(got.stones, "portal")
    end
    if (reward.gold or 0) > 0 then
        got.gold = math.floor(reward.gold * mult * workshop:gold_growth() + 0.5)
        workshop:add_gold(got.gold, "portal")
    end
    local catalyst = PORTAL.style.catalysts and PORTAL.style.catalysts[grade]     -- A = 중급 · S = 상급 진화 촉매
    if catalyst ~= nil then
        got.catalyst = catalyst
        workshop.evolution:add_catalyst(catalyst, 1)
    end
    return got
end

-- 결투 결과를 반영한다. 반환: 보상 표 (패배 · 최종 결전이면 빈 표)
function PortalExpedition.finish(workshop)
    local portal = workshop.portal
    assert(portal ~= nil and portal.outcome ~= nil, "PortalExpedition.finish: the duel is not over")
    local expedition, trace = portal.expedition, workshop.master_trace
    local won, rewards = portal.outcome == "won", {}
    local grade = portal.style:finish()
    if trace ~= nil then
        trace.expeditions[workshop.day] = portal.outcome
    end
    if expedition.final then
        trace:resolve_final(won, trace.final_lit or 0)
        rewards = { grade = grade, mult = 1 }
    elseif won then
        rewards = grant_rewards(workshop, expedition, grade, portal.style:reward_mult())
    end
    workshop.portal = nil
    EventBus.emit("phase:portal_ended", { day = workshop.day, outcome = portal.outcome, boss = expedition.boss,
        final = expedition.final == true, grade = grade, rewards = rewards, elite = expedition.elite })
    if won then
        DayCycle.finish_night(workshop)
    else
        workshop.result = "defeat"
    end
    return rewards
end

return PortalExpedition

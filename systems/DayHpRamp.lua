-- systems/DayHpRamp.lua
-- 일차가 쌓일수록 마물을 단단하게 하는 체력 곡선 (패치 E — 그리기 없음, 수치 data/combat.lua 의 day_hp_ramp ·
-- 계약별 목표 data/difficulties.lua 의 hp_ramp · 포탈 몫 data/portal_combat.lua 의 hp_ramp_share).
-- 기존 체력 계산(실효 일차의 hp_growth · late · 계절 · 하룻밤 상한)은 그대로 두고 그 위에 곱한다. 달력 일차(실효 일차가 아니다)로 잰다:
--   1 ~ start 일       : 1.00 (초반 보호 — 진입 장벽 · 첫 달 퇴거를 바꾸지 않는다)
--   start ~ pivot 일   : 1 + (목표 - 1) × p ^ curve,  p = (일차 - start) / (pivot - start)  — 처음엔 거의 그대로, 갈수록 가파르게
--   pivot 일 이후      : 1 + (목표 - 1) × (tail + (1 - tail) × e^(-(일차 - pivot) / tail_days)) — 추가 배율이 tail 몫으로 완충된다
--                        (기존 성장 — 실효 일차의 hp_growth · late — 이 그 뒤를 이어받아 전체 체력은 계속 오른다: tools/SmokeMonsterBuffs 가
--                        계약마다 1 ~ 마지막 날 '기존 체력 × 곡선'이 한 번도 줄지 않는지 검사. 120일 계약 · 심연 무한 모드의 후반이
--                        곡선을 두 번 얹어 수직으로 막히지 않게)
-- 밤 레인 마물 · 우두머리는 WaveCrowd.threat 가(화면 "위협도 N%"에도 실린다), 포탈 결투 보스는 PortalCombat 이 hp_ramp_share 몫만 쓴다.

local COMBAT = require("data.combat")
local DIFFICULTIES = require("data.difficulties")
local PORTAL = require("data.portal_combat")

local DayHpRamp = {}

-- target: 그 계약의 pivot 일차 배율 (data/difficulties.lua 의 hp_ramp, 없으면 1 = 곡선 없음)
function DayHpRamp.at(day, target)
    local R = COMBAT.day_hp_ramp
    target = target or 1
    if not R.enabled or target <= 1 or day <= R.start then
        return 1
    end
    if day <= R.pivot then
        local p = (day - R.start) / (R.pivot - R.start)
        return 1 + (target - 1) * p ^ R.curve
    end
    return 1 + (target - 1) * (R.tail + (1 - R.tail) * math.exp(-(day - R.pivot) / R.tail_days))
end

function DayHpRamp.target(difficulty_id)
    local mode = DIFFICULTIES.modes[difficulty_id]
    return mode and mode.hp_ramp or 1
end

-- 그 계약 · 그 일차의 밤 레인 배율
function DayHpRamp.for_contract(difficulty_id, day)
    return DayHpRamp.at(day, DayHpRamp.target(difficulty_id))
end

-- 포탈 결투 보스: 같은 곡선의 hp_ramp_share 몫 (1 = 레인과 같게 · 0 = 쓰지 않음)
function DayHpRamp.portal(difficulty_id, day)
    return 1 + (DayHpRamp.for_contract(difficulty_id, day) - 1) * PORTAL.hp_ramp_share
end

return DayHpRamp

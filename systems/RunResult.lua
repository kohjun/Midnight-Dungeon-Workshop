-- systems/RunResult.lua
-- 런이 끝날 때의 정산 표 (states/RunState._end_run 이 부른다 — 결과 화면 GameOverState · 엔딩 EndingState 로 넘긴다).
--   build(workshop, reason): Workshop:summary + 시드 + (계약 승리) 클리어 기록 · 해금 · 엔딩 판정 · 본 엔딩 · 진엔딩 훈장 ·
--     승리 순간의 공방 스냅숏 endless_snapshot(결과 화면의 [심연 무한 모드 이어하기] — systems/RunSave 형식) /
--     (심연 무한 모드 런) 무한 모드 요약 result.endless · 최고 도달 일수 기록 (systems/EndlessMode.finish — 엔딩 없음)
--   그 뒤 장인 명성(RP)을 적립해 result.rp 에 내역을 담는다.
-- 그리기 금지.

local RNG = require("core.RNG")
local Progress = require("systems.Progress")
local MasterLore = require("systems.MasterLore")
local MetaProgression = require("systems.MetaProgression")
local Endings = require("systems.Endings")
local EndlessMode = require("systems.EndlessMode")
local RunSave = require("systems.RunSave")

local RunResult = {}

function RunResult.build(workshop, reason)
    local result = workshop:summary(reason)
    result.seed = RNG.get_seed()
    if workshop.endless ~= nil then
        EndlessMode.finish(workshop, result)
    elseif reason == "victory" then
        result.endless_snapshot = RunSave.snapshot(workshop)      -- 승리 순간 그대로 (결과 화면 → 심연 무한 모드)
        local lore_before = MasterLore.snapshot()
        result.unlocked = Progress.mark_cleared(workshop.difficulty_id)
        result.lore_new = MasterLore.newly_unlocked(lore_before)    -- 이번 클리어로 새로 열린 '스승의 기록'
        result.ending = Endings.decide(workshop)
        result.ending_new = MetaProgression.record_ending(result.ending)
        result.medal_new = Progress.record_ending(result.ending)         -- 진엔딩 훈장 (data/endings.lua 의 medal)
    end
    result.rp = MetaProgression.award(result)
    return result
end

return RunResult

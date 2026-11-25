-- systems/MasterLore.lua
-- '스승의 기록' 해금 판정 (data/master_lore.lua — 도감 탭 ui/CompendiumLore, 결과 화면 GameOverState · 엔딩 EndingState 알림). 그리기 금지.
--   기록은 progress.txt 의 클리어 기록으로 계산한다 — 그 계약(entry.clear)을 클리어했거나 full_unlock(악몽)을 클리어했으면 열림.
--   그래서 예전 프로필도 이미 클리어한 계약만큼 손실 없이 열려 있다. 읽은 기록은 Progress.lore_seen (새 기록 배지).
--   snapshot() → 지금 열린 기록 집합, newly_unlocked(before) → 그 뒤 새로 열린 id 목록 (systems/RunResult 가 계약 승리 때 쓴다).

local Progress = require("systems.Progress")
local LORE = require("data.master_lore")

local MasterLore = {}

function MasterLore.order()
    return LORE.order
end

function MasterLore.entry(id)
    return LORE.entries[id]
end

function MasterLore.is_unlocked(id)
    local entry = LORE.entries[id]
    return entry ~= nil and (Progress.is_cleared(entry.clear) or Progress.is_cleared(LORE.full_unlock))
end

function MasterLore.is_new(id)
    return MasterLore.is_unlocked(id) and not Progress.lore_seen(id)
end

function MasterLore.mark_seen(id)
    if MasterLore.is_unlocked(id) then
        Progress.mark_lore_seen(id)
    end
end

-- 열린 기록 수 · 전체 · 아직 읽지 않은 수
function MasterLore.counts()
    local unlocked, unseen = 0, 0
    for _, id in ipairs(LORE.order) do
        if MasterLore.is_unlocked(id) then
            unlocked = unlocked + 1
            unseen = unseen + (Progress.lore_seen(id) and 0 or 1)
        end
    end
    return unlocked, #LORE.order, unseen
end

function MasterLore.snapshot()
    local set = {}
    for _, id in ipairs(LORE.order) do
        set[id] = MasterLore.is_unlocked(id) or nil
    end
    return set
end

function MasterLore.newly_unlocked(before)
    local list = {}
    for _, id in ipairs(LORE.order) do
        if MasterLore.is_unlocked(id) and not before[id] then
            list[#list + 1] = id
        end
    end
    return list
end

return MasterLore

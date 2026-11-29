-- tools/BalanceFight.lua
-- 밸런스 시뮬레이터의 '전투 체감' 기록과 보고 (tools/BalanceReport 가 track · report 를 부른다). 읽기만 한다.
--   기준 일차(CHECKPOINTS — 앞뒤 하루씩, 1일차는 1~2일) 밤마다 우두머리가 아닌 마물에 대해
--     hp  = 쓰러진 마물의 최대 체력 평균 (그 밤의 위협도 · 계절 · 상한 체력 배율 · 일차 체력 곡선이 모두 실린 값)
--     ttk = 등장(포탈)부터 쓰러질 때까지 걸린 시간 평균 (Monster.age — 사거리 한계선까지 걸어오는 시간 포함)
--     kills = 밤당 처치 수 · leaks = 밤당 방벽에 닿은 마물 수(같은 마물은 한 번)
--   패치 E: 몬스터 버프 — 밤당 시전 · 1회 방어막이 막아 낸 타격 수 (systems/MonsterBuffs 이벤트)
-- 여러 프로세스로 나눠 돌린 결과를 합칠 수 있게 합계 줄(fight-raw)도 찍는다.

local BalanceFight = {}

local CHECKPOINTS = { 1, 15, 30, 45 }

local function bucket(day)
    for _, at in ipairs(CHECKPOINTS) do
        if day >= math.max(1, at - 1) and day <= at + (at == 1 and 1 or 1) then
            return at
        end
    end
    return nil
end

local function is_headliner(monster)
    return monster == nil or monster:is_boss() or (monster.spec and monster.spec.midboss)
end

function BalanceFight.track(w, record, on)
    record.fight = {}
    record.buff_casts, record.shield_blocks, record.buff_nights = 0, 0, 0
    local leaked = {}
    local function slot()
        local at = bucket(w.day)
        if at == nil then
            return nil
        end
        record.fight[at] = record.fight[at] or { nights = 0, n = 0, ttk = 0, hp = 0, leaks = 0 }
        return record.fight[at]
    end
    on("phase:night_started", function()
        leaked = {}
        record.buff_nights = record.buff_nights + 1
        local s = slot()
        if s ~= nil then
            s.nights = s.nights + 1
        end
    end)
    on("combat:monster_killed", function(p)
        local s = slot()
        if s ~= nil and not is_headliner(p.monster) then
            s.n, s.ttk, s.hp = s.n + 1, s.ttk + (p.monster.age or 0), s.hp + (p.monster.max_hp or 0)
        end
    end)
    on("combat:wall_hit", function(p)
        local s = slot()
        if s ~= nil and not is_headliner(p.monster) and not leaked[p.monster] then
            leaked[p.monster] = true
            s.leaks = s.leaks + 1
        end
    end)
    on("monster:skill_cast", function() record.buff_casts = record.buff_casts + 1 end)
    on("monster:shield_broken", function() record.shield_blocks = record.shield_blocks + 1 end)
end

function BalanceFight.report(emit, records)
    local parts, raw = {}, {}
    for _, at in ipairs(CHECKPOINTS) do
        local sum = { nights = 0, n = 0, ttk = 0, hp = 0, leaks = 0 }
        for _, r in ipairs(records) do
            local s = r.fight and r.fight[at]
            if s ~= nil then
                for key in pairs(sum) do
                    sum[key] = sum[key] + s[key]
                end
            end
        end
        if sum.nights > 0 and sum.n > 0 then
            parts[#parts + 1] = string.format("D%d hp %.0f ttk %.1fs kills %.0f leaks %.1f", at, sum.hp / sum.n, sum.ttk / sum.n,
                sum.n / sum.nights, sum.leaks / sum.nights)
        end
        raw[#raw + 1] = string.format("D%d %d %d %.1f %.0f %d", at, sum.nights, sum.n, sum.ttk, sum.hp, sum.leaks)
    end
    emit("fight: %s", #parts > 0 and table.concat(parts, " | ") or "-")
    local nights, casts, blocks = 0, 0, 0
    for _, r in ipairs(records) do
        nights, casts, blocks = nights + (r.buff_nights or 0), casts + (r.buff_casts or 0), blocks + (r.shield_blocks or 0)
    end
    emit("buffs: casts/night %.2f | shield blocks/night %.2f", nights > 0 and casts / nights or 0, nights > 0 and blocks / nights or 0)
    emit("fight-raw: %s | nights %d casts %d blocks %d", table.concat(raw, " ; "), nights, casts, blocks)
end

return BalanceFight

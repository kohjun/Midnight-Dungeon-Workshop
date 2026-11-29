-- tools/BalancePatch.lua
-- 밸런스 보고의 개편 패치 A 줄 (tools/BalanceReport 가 track · report 를 부른다): 하루 손님 수 · 유료 호출 · [바로 매입] ·
-- 흡수 진화(런당 흡수 · 최고 성급 분포 · 촉매) · 4성 스킬 시전 · 길드 경매 거래 / 개편 패치 B: 돌발 용사 매입 제안 · 수락 /
-- 개편 패치 C: 3x3 첫 확장 일차 · 저항에 깎인 타격 비율 · 흡수 환급 골드 · D-0 납부(아침 / 저녁 자금 마련 뒤) · 퇴거.

local BalancePatch = {}

function BalancePatch.track(w, record, on)
    on("appraisal:summoned", function(p)
        record.guests = (record.guests or 0) + 1
        record.paid_calls = (record.paid_calls or 0) + (p.cost > 0 and 1 or 0)
        record.call_gold = (record.call_gold or 0) + p.cost
    end)
    on("appraisal:identity_revealed", function(p)
        record.blind = (record.blind or 0) + 1
        record.blind_caught = (record.blind_caught or 0) + (p.hidden and 1 or 0)
    end)
    on("appraisal:forgery_revealed", function() record.uv_caught = (record.uv_caught or 0) + 1 end)
    on("appraisal:flaw_revealed", function(p)
        if not p.item.owned and not p.item.declared then
            record.uv_caught = (record.uv_caught or 0) + 1
        end
    end)
    on("evolution:star_up", function(p) record.max_star = math.max(record.max_star or 1, p.star) end)
    on("combat:weapon_skill", function() record.skill_casts = (record.skill_casts or 0) + 1 end)
    on("upgrades:purchased", function(p)
        if p.id == "conduit" and p.level == 1 then
            record.grid3_day = record.grid3_day or w.day
        end
    end)
    on("combat:damage_dealt", function(p)
        record.hits = (record.hits or 0) + 1
        record.resisted = (record.resisted or 0) + (((p.resist or 0) > 0) and 1 or 0)
    end)
    on("evolution:absorbed", function(p) record.refund_gold = (record.refund_gold or 0) + (p.refund or 0) end)
    -- 패치 G: 의뢰 종류별 수락 · 실패 (위약금 = 보유 골드 몫이라 AI 가 무엇을 놓치는지)
    local function count(key, quest)
        record[key] = record[key] or {}
        record[key][quest.kind] = (record[key][quest.kind] or 0) + 1
    end
    on("quest:accepted", function(p) count("quests_taken", p.quest) end)
    on("quest:failed", function(p)
        count("quests_failed", p.quest)
        record.quest_fines = (record.quest_fines or 0) + (p.paid or 0) + (p.surcharge or 0)
    end)
    on("economy:tribute_paid", function(p)
        local late = w.appraisal ~= nil and (w.summons_today or 0) > 0       -- 손님을 받은 뒤 = 낮 동안 마련해 낸 납부
        record.paid_late = (record.paid_late or 0) + (late and 1 or 0)
    end)
end

local function mean(records, key, per)
    local total, count = 0, 0
    for _, record in ipairs(records) do
        local base = per and (record[per] or 0) or 1
        if base > 0 then
            total, count = total + (record[key] or 0) / base, count + 1
        end
    end
    return count > 0 and total / count or 0
end

function BalancePatch.report(emit, records)
    emit("guests: %.2f/day (paid %.2f/day · %.0f G/run calls) · blind buys %.1f/run (caught %.1f) · UV catches %.1f/run",
        mean(records, "guests", "days_survived"), mean(records, "paid_calls", "days_survived"), mean(records, "call_gold"),
        mean(records, "blind"), mean(records, "blind_caught"), mean(records, "uv_caught"))
    local stars = { 0, 0, 0, 0, 0 }
    for _, record in ipairs(records) do
        local star = math.max(1, math.min(5, record.max_star or 1))
        stars[star] = stars[star] + 1
    end
    local n = math.max(1, #records)
    emit("evolution: absorbs %.1f/run · catalysts %.1f/run · best star 1/2/3/4/5 = %d/%d/%d/%d/%d%% · skill casts %.1f/night",
        mean(records, "absorbs"), mean(records, "catalysts_used"), math.floor(stars[1] * 100 / n + 0.5), math.floor(stars[2] * 100 / n + 0.5),
        math.floor(stars[3] * 100 / n + 0.5), math.floor(stars[4] * 100 / n + 0.5), math.floor(stars[5] * 100 / n + 0.5),
        mean(records, "skill_casts", "days_survived"))
    emit("auction: bought %.1f/run · sold %.1f/run", mean(records, "auction_bought"), mean(records, "auction_sold"))
    -- 개편 패치 B: 돌발 용사 매입 제안 (tools/BalanceBuyer)
    emit("buyer: offers %.1f/run · sold %.1f/run · %.0f G/run", mean(records, "buyer_offers"), mean(records, "buyer_sold"),
        mean(records, "buyer_gold"))
    -- 개편 패치 C: 2x2 → 3x3 첫 확장 · 속성 저항 · 흡수 환급 · D-0 낮 납부
    emit("patch C: 3x3 by day %.1f · resisted hits %.0f%% · absorb refund %.0f G/run · upkeep paid after raising funds %.1f/run",
        mean(records, "grid3_day"), mean(records, "resisted", "hits") * 100, mean(records, "refund_gold"), mean(records, "paid_late"))
    local kinds, taken, failed = {}, {}, {}
    for _, record in ipairs(records) do
        for kind, n in pairs(record.quests_taken or {}) do taken[kind] = (taken[kind] or 0) + n end
        for kind, n in pairs(record.quests_failed or {}) do failed[kind] = (failed[kind] or 0) + n end
    end
    for kind in pairs(taken) do kinds[#kinds + 1] = kind end
    table.sort(kinds)
    local parts = {}
    for _, kind in ipairs(kinds) do
        parts[#parts + 1] = string.format("%s %.1f (failed %.0f%%)", kind, taken[kind] / n, (failed[kind] or 0) * 100 / taken[kind])
    end
    emit("quests per run: %s | fines %.0f G/run", table.concat(parts, " | "), mean(records, "quest_fines"))
end

return BalancePatch

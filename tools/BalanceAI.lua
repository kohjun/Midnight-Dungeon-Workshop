-- tools/BalanceAI.lua
-- 밸런스 시뮬레이터(tools/BalanceSim)용 휴리스틱 플레이어. 실제 게임 API(Appraisal·Forge·Workshop·GuildShop)만 호출한다.
--   손님: UV 스윕(배터리 소모) → 드러난 정보로 기대 판매가 추정 → 마진이 충분하면 매입, 아니면 돌려보내기
--   매입품: 작업대에서 완세척 → (강화하지 않고) 진열장 빈 칸에 배치 / 더 약한 진열품과 교체 / 판매.
--           저주 대가 유물은 방벽이 넉넉하고 진열장 대가 합계가 예산 안일 때만 진열 (tools/BalanceGrid.toll_ok)
--   용광로: 하루 최대 2번 — 닳은 진열품 정비 → 가장 강한 진열 무기 성장 (tools/BalanceForge.plan_day)
--   하루 마무리: 상납일인데 모자라면 보관함 → 진열장(약한 것부터) 순으로 처분, 여유가 있으면 진열장 확장·방벽 보강
--   [의뢰]·[길드]: tools/BalanceGuild — 의뢰 수락·납품, 연마석(하루 제한)·UV·정화수 보급. 세척이 끝난 보관품은 진열장으로 바로
--   길드 상점(상납 직후): 방벽 수리 · 정화수/UV 보충. 밤: 앞 15초(과부하 시험 의뢰가 있으면 그 목표까지) 과부하
--   (거의 닳은 진열품이 있으면 쓰지 않는다). 방벽이 위험하면 저주 대가 유물부터 내린다.
--   '스승의 흔적' 캠페인: 은빛 인장 매입 · 계열별 봉인 후보 키우기·점화는 tools/BalanceTrace, 포탈 결투는 tools/BalancePortal.

local LAYOUT = require("data.layout")
local ITEMS = require("data.items")
local BALANCE = require("data.balance")
local BalanceGrid = require("tools.BalanceGrid")
local BalanceGuild = require("tools.BalanceGuild")
local BalanceForge = require("tools.BalanceForge")
local BalanceTrace = require("tools.BalanceTrace")
local BalanceHero = require("tools.BalanceHero")
local BalanceNight = require("tools.BalanceNight")
local BalanceEvolve = require("tools.BalanceEvolve")
local BalanceAuction = require("tools.BalanceAuction")
local BalanceBuyer = require("tools.BalanceBuyer")
local BalanceBuy = require("tools.BalanceBuy")
local EVOLUTION = require("data.weapon_evolution")

local BalanceAI = {}

local open_empty_cell, power, weakest_on_grid = BalanceGrid.open_empty_cell, BalanceGrid.power, BalanceGrid.weakest
local toll_ok = BalanceGrid.toll_ok
local weapon_balance, is_weapon, not_weapon = BalanceGrid.weapon_balance, BalanceGrid.is_weapon, BalanceGrid.not_weapon

local SCAN_DT = 1 / 40          -- 스윕 한 점당 렌즈 시간 (81점 ≈ 2초 = 배터리 약 32%)
local TOP_UP_BELOW = 30         -- 영업 중 손님을 받기 전 UV · 정화수가 이 % 아래면 보급품을 산다
local SCRUB_STEP = 30           -- 한 번 문지르는 거리(px)
local BUY_MARGIN = 1.15         -- 기대 판매가 ≥ 제시가 × 이 배율이면 매입
local WEAPON_BUY_MARGIN = 0.9   -- 진열장 무기가 목표보다 적을 때의 무기 매입 기준
local SWAP_MARGIN = 1.25        -- 새 유물이 진열장 최약체보다 이만큼 비싸면 교체
local BASE_CALLS = 3            -- 하루 정규 손님 중 앞 BASE_CALLS 명(아침 무료 1 포함): 호출비 + CALL_RESERVE + 오늘 상납금이 있으면 부른다
local CALL_RESERVE = 40         -- 부른 손님의 유물을 살 돈은 남겨 둔다
local SUMMON_RESERVE = 250      -- 그다음(상한 5명까지)은 SUMMON_RESERVE + 이틀 안의 상납금까지 남을 때만
local UPGRADE_RESERVE = 120

local function bench_center()
    local s = LAYOUT.day.bench_slot
    return s.x + s.w / 2, s.y + s.h / 2
end

-- 오늘 포함 within 일 안에 내야 할 상납금 (없으면 0)
BalanceAI.due_soon = BalanceGuild.due_soon

local function sweep(w)
    if BalanceGuild.hinted_scan(w, SCAN_DT) then             -- 공방 개조 '자동 판별 보조': 표식 자리만 훑는다
        return
    end
    local a, s = w.appraisal, LAYOUT.day.bench_slot
    for row = 0, 8 do
        for col = 0, 8 do
            local item = a:bench_item()
            if item == nil or item.revealed.complete then
                return
            end
            if a:scan(s.x + 10 + col * 22.5, s.y + 10 + row * 22.5, SCAN_DT, true) == "empty" then
                if w.scrolls > 0 then
                    a:use_scroll()
                end
                return
            end
        end
    end
end

-- 지금 드러난 정보로 추정한 세척 후 처분가 (기준 가치 × 50% — systems/ItemValuation). 드러나지 않은 결함은 모른다
local function expected_sale(w, item)
    local grade = item.revealed.grade and item.grade or item.claimed_grade
    local value = item.proto.value * BALANCE.economy.value_scale * ITEMS.grades[grade].mult * w.appraisal:clean_mult() * EVOLUTION.value_mult[item:star_level()]
    if item.flaw ~= nil and item.revealed.flaw then
        value = value * ITEMS.flaws[item.flaw].value_mult
    end
    return value * BALANCE.economy.sale_ratio * (1 + w:meta_value("sale_bonus"))
end

local function to_bench(w, item)
    local area, index = w.inventory:locate(item)
    if area == "bench" then
        return true
    end
    return area ~= nil and w.inventory:get("bench", 1) == nil and w:move_item(area, index, "bench", 1)
end

local function sell(w, item, record)
    local worn = item:is_worn_out()
    if to_bench(w, item) and w.appraisal:sell() then
        record.sold = record.sold + 1
        record.sold_worn = record.sold_worn + (worn and 1 or 0)
        return true
    end
    return false
end

local function clean(w)
    local cx, cy = bench_center()
    for _ = 1, 200 do
        if w.appraisal:scrub(cx, cy, SCRUB_STEP) ~= "ok" then
            return
        end
    end
end

-- 작업대 위 보유 유물 처리: 세척 → 진열/교체/판매 (강화는 하루 계획에서 진열품만)
-- 세척할 만한가: 무기(공격력 x1.5) · 증폭기는 늘 / 그 밖은 오르는 처분가가 드는 정화수 값(상점 값 기준)보다 클 때만
local function worth_cleaning(w, item)
    if item:is_weapon() or item.proto.subtype == "amplifier" then
        return true
    end
    local water = (item.contamination or 0) * w.appraisal:water_per_point()          -- 오염도(%) → 정화수(%)
    local pack = require("data.shop").offers.water_barrel
    return expected_sale(w, item) * (1 - 1 / w.appraisal:clean_mult()) >= water * w.shop:price("water_barrel") / pack.amount
end

local function process(w, item, record)
    if not to_bench(w, item) then
        return
    end
    if worth_cleaning(w, item) then
        clean(w)
    end
    if item:is_armor() then                     -- 방어구: 더 좋으면 장착, 아니면 되판다 (진열장에는 못 놓는다)
        return BalanceHero.process_armor(w, item, record, sell)
    end
    if BalanceTrace.stash(w, item) then         -- 캠페인 봉인 후보는 팔지 않고 둔다
        return
    end
    if BalanceEvolve.try_absorb(w, item, record, false) then        -- 같은 원형 무기가 있으면 흡수 진화 재료로
        return
    end
    local weapons, target, empty = weapon_balance(w)
    local cell = open_empty_cell(w)
    -- 빈 칸: 무기는 언제나, 비무기는 무기 몫을 남겨 둘 수 있을 때만 (저주 대가 유물은 예산 안에서만)
    if cell ~= nil and (item:is_weapon() or empty > target - weapons) and toll_ok(w, item) then
        w:move_item("bench", 1, "grid", cell)
        return
    end
    -- 교체: 무기가 모자라면 새 무기가 가장 약한 비무기를, 아니면 같은 종류의 가장 약한 것을 밀어낸다
    local filter = item:is_weapon() and is_weapon or not_weapon
    local margin = SWAP_MARGIN
    if item:is_weapon() and weapons < target then
        filter, margin = not_weapon, 0
    end
    local weakest, index = weakest_on_grid(w, function(other) return filter(other) and not BalanceTrace.keeps(w, other) end)
    if weakest ~= nil and power(item) > power(weakest) * margin and toll_ok(w, item, weakest) then
        w:move_item("bench", 1, "grid", index)      -- 교체: 약한 유물이 작업대로 밀려난다
        item = weakest
    end
    if not BalanceHero.take_weapon(w, item, record, sell) and not BalanceEvolve.try_absorb(w, item, record, true) then
        sell(w, item, record)           -- 남는 무기는 주인공이 들거나 같은 계열 무기의 진화 재료로, 아니면 판다
    end
end

local function handle_customer(w, record)
    local a = w.appraisal
    local item = a:bench_item()
    if BalanceHero.skips(w, item) then return a:dismiss() end     -- 감정 자원이 빠듯하면 방어구 손님은 돌려보낸다
    local priors = item.adventurer and w.history:priors(item.adventurer) or 0
    if priors > 0 or BalanceTrace.wants_scan(w) then
        sweep(w)                    -- 전과가 있으면 UV 로 훑는다 (전과 0 = 언제나 정직 — 배터리를 아끼고 [바로 매입])
    end
    if item:is_forged() and item.revealed.flaw then return a:dismiss() end     -- UV 로 찾은 위조품은 사지 않는다
    local price = item:asking_price()
    local keep = BalanceGuild.savings(w)
    local margin = BUY_MARGIN
    if item:is_weapon() then
        local weapons, target = weapon_balance(w)
        margin = weapons < target and WEAPON_BUY_MARGIN or margin     -- 무기가 모자라면 마진이 적어도 산다
    end
    local wanted = BalanceTrace.wants(w, item) and BalanceTrace.can_afford(w, price, keep)     -- 인장 · 빈 계열 후보
    wanted = wanted or BalanceHero.wants(w, item, price, keep)                              -- 더 좋은 방어구 (여유 골드 안에서)
    local worth = BalanceBuy.worth(w, item, expected_sale(w, item))       -- 처분가 · 진열 수익 · 진화 재료 가치
    if (wanted or worth >= price * margin and w.gold - price >= keep * 0.5) and a:buy() then
        record.bought = record.bought + 1
        process(w, item, record)
    else
        a:dismiss()
    end
end

-- 손님 호출 (하루 5명 — 아침 1명 무료, 그 뒤 유료 · 부를수록 비싸진다 — data/balance.lua 의 workshop.summon)
local function should_summon(w)
    local cost = w.appraisal:summon_cost()
    if w.appraisal:visits_left() <= 0 then
        return false
    elseif cost <= 0 then
        return true
    elseif w.summons_today < BASE_CALLS then
        return w.gold >= cost + CALL_RESERVE + BalanceGuild.savings(w)
    end
    return w.gold >= cost + SUMMON_RESERVE + math.max(BalanceGuild.savings(w), BalanceAI.due_soon(w, 2))
end

-- 상납일인데 모자라면 보관함 → 진열장(약한 것부터) 순으로 처분
local function raise_tribute(w, record)
    local amount = BalanceAI.due_soon(w, 0)
    for index = 1, w.inventory:size("storage") do
        local item = w.inventory:get("storage", index)
        if w.gold >= amount then
            return
        end
        if item ~= nil and not BalanceTrace.keeps(w, item) then
            sell(w, item, record)
        end
    end
    local spare = function(item) return not BalanceTrace.keeps(w, item) end
    while w.gold < amount do
        local weakest = weakest_on_grid(w, function(item) return not_weapon(item) and spare(item) end) or weakest_on_grid(w, spare)
            or weakest_on_grid(w)
        if weakest == nil or not sell(w, weakest, record) then
            break
        end
    end
    -- 마지막 수단: 주인공 장비(신발 → 갑옷 → 투구 → 무기) → 아껴 둔 '스승의 흔적' 봉인 후보 (퇴거보다 낫다)
    for _, at in ipairs({ { "hero", 4 }, { "hero", 3 }, { "hero", 2 }, { "hero", 1 }, { "storage", 1 }, { "storage", 2 }, { "storage", 3 } }) do
        local item = w.inventory:get(at[1], at[2])
        if w.gold >= amount then
            return
        elseif item ~= nil then
            sell(w, item, record)
        end
    end
end

-- 세척이 끝난 보관품은 작업대를 거치지 않고 진열장 빈 칸으로 바로 옮긴다 (강화는 다음 정비 때)
local function place_direct(w, item)
    if BalanceTrace.parks(w, item) then         -- 캠페인: 아껴 둘 봉인 후보는 보관함에 그대로
        return true
    end
    local cell = open_empty_cell(w)
    if cell == nil or not item.cleaned or item:is_armor() or not toll_ok(w, item) then
        return false
    end
    return w:move_item("storage", select(2, w.inventory:locate(item)), "grid", cell)
end

-- 방벽이 위험하면 저주 대가 유물을 내린다 (팔아서 다음 매입·유지비에 보탠다)
local function shed_tolls(w, record)
    for _ = 1, 4 do
        local item = BalanceGrid.toll_to_shed(w)
        if item == nil or not sell(w, item, record) then
            return
        end
        record.shed = (record.shed or 0) + 1
    end
end

function BalanceAI.play_day(w, record)
    w:settle_tribute()                                  -- D-0 아침: 낼 수 있으면 바로 낸다 (모자라면 낮 동안 마련 → 끝에 다시)
    BalanceGrid.set_intel(w)                            -- 오늘 밤 제보의 속성 저항 → 진열 무기 속성 섞기 (tools/BalanceGrid)
    BalanceGuild.open_showcase(w)                       -- 2x2 시작: 3x3 첫 확장은 아침에 바로
    BalanceHero.set_reserve(function(shop) return math.max(BalanceAI.due_soon(shop, 0), BalanceGuild.savings(shop)) end)
    BalanceGuild.answer(w)
    BalanceGuild.buy_supplies(w)
    BalanceGuild.buy_stones(w)
    shed_tolls(w, record)
    BalanceHero.tidy(w, record, sell)
    for _ = 1, 12 do
        BalanceGuild.top_up(w, TOP_UP_BELOW)            -- 손님마다: 배터리 · 정화수가 바닥이면 [길드]에서 보급
        local waiting = w.appraisal:has_customer()      -- 아침 무료 손님이 이미 와 있다
        local arrived = waiting or (should_summon(w) and w.appraisal:summon_customer())
        if not arrived then
            break
        end
        handle_customer(w, record)
        BalanceBuyer.answer(w, record)                  -- 돌발 용사 진열장 고가 매입 제안 (tools/BalanceBuyer)
    end
    BalanceGuild.buy_upgrades(w, UPGRADE_RESERVE)                  -- 진열장 확장 · 방벽 같은 핵심 개조가 경매보다 먼저
    BalanceAuction.play(w, record, BalanceAI.due_soon(w, 10), function(item) process(w, item, record) end)   -- 길드 경매 (하루 한 번)
    BalanceEvolve.use_catalysts(w, record)
    for index = 1, w.inventory:size("storage") do       -- 남은 보관품(상점 유물·봉인 상자) 정리
        local item = w.inventory:get("storage", index)
        if item ~= nil and not place_direct(w, item) then
            process(w, item, record)
        end
    end
    BalanceTrace.plan_day(w, record)
    BalanceForge.plan_day(w, record)
    BalanceGuild.deliver(w)
    BalanceBuyer.answer(w, record)                      -- 진열장이 늦게 차서 저녁에 온 용사
    raise_tribute(w, record)
    w:settle_tribute()                                  -- 마련한 자금으로 D-0 결계 유지비 납부 (그래도 모자라면 BalanceSim 이 퇴거)
    BalanceGuild.buy_upgrades(w, UPGRADE_RESERVE)
end

BalanceAI.night_tick = BalanceNight.tick         -- 밤 과부하 · 상납 직후 길드 상점 (tools/BalanceNight)
BalanceAI.shop = BalanceNight.shop

return BalanceAI

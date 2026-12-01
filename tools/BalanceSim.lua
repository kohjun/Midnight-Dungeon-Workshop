-- tools/BalanceSim.lua
-- 헤드리스 밸런스 시뮬레이션: 난이도마다 N번(기본 100) 휴리스틱 AI(tools/BalanceAI)로 런을 끝까지 돌리고 tools/BalanceReport 로
-- 기록·보고한다 (승리/파산/패배·소프트락 · 엔딩 분포 · 강화 템포 · 연마석 · 마모 · 방벽 피해 몫 · 결계 유지비 · 일차별 골드 …).
--   lovec . --balance-sim [runs] [difficulty]   (main.lua 의 스모크 훅 → SmokeTest.install_if_requested 가 넘겨준다)
--   difficulty 를 주면 그 난이도만 돌린다 (5단계 진엔딩 캠페인 master_trace 포함). 여러 난이도를 돌리면 끝에 전체 엔딩 분포를 더한다.
-- 실제 세이브는 건드리지 않는다 (진행도·메타·설정 메모리 전용, 런마다 메타 진행도 초기화 = 영구 강화 없는 첫 플레이 기준).
-- 소프트락: 아침에 골드 < SOFTLOCK_GOLD 이고 보유 유물이 하나도 없어 더 이상 벌 방법이 없는 상태.
-- 이 모듈은 게임을 켤 때마다 require 된다 (SmokeTest) — 게임 모듈은 함수 안에서만 require 한다.

local BalanceSim = {}

local FLAG = "--balance-sim"
local DEFAULT_RUNS = 100
local SEED_BASE = tonumber(os.getenv("BALANCE_SEED_BASE") or "") or 9000   -- 한 판만 다시 볼 때: 시드 - 1 을 주고 1회
local NIGHT_DT = 1 / 20
local MAX_NIGHT_STEPS = 2000
local SOFTLOCK_GOLD = 30
local TRACE = os.getenv("BALANCE_TRACE") ~= nil

local function log(fmt, ...)
    print("[BALANCE] " .. string.format(fmt, ...))
    io.stdout:flush()
end

local function owned_count(w)
    local count = 0
    for _, area in ipairs({ "grid", "storage", "bench", "furnace", "hero" }) do
        for index = 1, w.inventory:size(area) do
            local item = w.inventory:get(area, index)
            if item ~= nil and item.owned then
                count = count + 1
            end
        end
    end
    return count
end

-- BALANCE_TRACE=1: 날마다 방벽·골드·진열 요약
local function trace_day(w, seed)
    local cursed, weapons = 0, 0
    for index = 1, w.inventory:size("grid") do
        local item = w.inventory:get("grid", index)
        cursed = cursed + ((item and (item.flaw == "curse" or item.proto.archetype == "curse")) and 1 or 0)
        weapons = weapons + ((item and item:is_weapon()) and 1 or 0)
    end
    log("seed %d day %d hp %d/%d gold %d weapons %d cursed %d%s", seed, w.day, w.hp, w.max_hp, w.gold, weapons, cursed,
        require("tools.BalanceTrace").describe(w))
end

function BalanceSim.run_one(difficulty, seed)
    local RNG = require("core.RNG")
    local Workshop = require("systems.Workshop")
    local BalanceAI = require("tools.BalanceAI")
    local BalanceReport = require("tools.BalanceReport")
    local BalancePortal = require("tools.BalancePortal")
    require("systems.MetaProgression").use_memory_only()
    RNG.set_seed(seed)
    local w = Workshop({ difficulty = difficulty, starter = true })     -- 모든 기능이 열린 런 (점진적 해금 없음)
    local record = BalanceReport.new_record()
    require("core.EventBus").subscribe("forge:awaken_offered", function(p)      -- 각성 3택1: AI 가 바로 고른다
        w.awaken:choose(p.item, require("tools.BalanceForge").pick_awakening(p.choices))
        record.awakened = (record.awakened or 0) + 1
    end, { owner = record })
    require("core.EventBus").subscribe("evolution:branch_offered", function(p)  -- 무기 3성 분기: AI 가 바로 고른다
        w.evolution:choose_branch(p.item, require("tools.BalanceEvolve").pick_branch(p.item))
    end, { owner = record })
    BalanceReport.track(w, record)
    w:begin()
    for _ = 1, w.max_days * 4 do
        if w.result ~= nil then
            break
        end
        if w.phase == "day" then
            record.gold[w.day] = w.gold
            if w.gold < SOFTLOCK_GOLD and owned_count(w) == 0 then
                record.softlock = true
            end
            BalancePortal.restore(w)                -- 지난 원정에 들고 간 진열 무기를 되돌린다
            BalanceAI.play_day(w, record)
            if TRACE then
                trace_day(w, seed)
            end
            BalancePortal.prepare(w)                -- '스승의 흔적' 원정 밤: 진열 무기를 주인공이 들고 간다
            if not w:start_night() then                -- D-0 결계 유지비를 끝내 마련하지 못했다 → 퇴거 확정
                assert(w.tribute:due_today(w.day) ~= nil, "BalanceSim: AI could not start the night on day " .. w.day)
                require("systems.DayCycle").evict(w)
            end
        elseif w.phase == "portal" then
            BalancePortal.fight(w, record)          -- 포탈 내부 1:1 결투 (실제 PortalCombat 규칙 · AI 조종)
        elseif w.phase == "night" then
            for _ = 1, MAX_NIGHT_STEPS do
                BalanceAI.night_tick(w)
                w:update(NIGHT_DT)
                if w.phase ~= "night" or w.result ~= nil then
                    break
                end
            end
        elseif w.phase == "shop" then
            BalanceAI.shop(w)
            w:close_shop()
        end
    end
    BalanceReport.finish(w, record)
    require("core.EventBus").unsubscribe_owner(record)
    w:destroy()
    return record
end

-- 개발용 일괄 실험: BALANCE_SET="difficulties.modes.apprentice.pace=0.3;waves.lord.hp_mult=1.4" — data 숫자를 그 값으로 (여러 값을
-- 동시에 돌려 보려고 파일 대신 환경 변수로, systems/TuneOverrides.set 경로 규칙 — true / false 도 받는다)
local function apply_env_overrides()
    for path, value in (os.getenv("BALANCE_SET") or ""):gmatch("([%w_%.]+)=([%w%-%.]+)") do
        local parsed = value == "true" or (value ~= "false" and tonumber(value))
        local ok = require("systems.TuneOverrides").set(path, parsed)
        log("override %s = %s%s", path, value, ok and "" or " (ignored)")
    end
end

-- BALANCE_SHOPLOG=1: 길드 상점 품목별 구매 수 · 골드 (런 평균) — 상점 지출이 어디로 가는지
local function shop_tally()
    local tally = {}
    if os.getenv("BALANCE_SHOPLOG") ~= nil then
        require("core.EventBus").subscribe("shop:purchased", function(p)
            local entry = tally[p.id] or { count = 0, gold = 0 }
            entry.count, entry.gold, tally[p.id] = entry.count + 1, entry.gold + (p.price or 0), entry
        end, { owner = tally })
    end
    return tally
end

local function shop_report(tally, runs)
    for _, id in ipairs(require("data.shop").order) do
        local entry = tally[id]
        if entry ~= nil then
            log("shop %s: %.1f bought/run, %d G/run", id, entry.count / runs, math.floor(entry.gold / runs + 0.5))
        end
        tally[id] = nil
    end
end

function BalanceSim.run(runs, only)
    apply_env_overrides()
    local DIFFICULTIES = require("data.difficulties")
    local BalanceReport = require("tools.BalanceReport")
    local started = love.timer.getTime()
    local all, covered = {}, 0
    local tally = shop_tally()
    for _, difficulty in ipairs(DIFFICULTIES.order) do
        if only == nil or only == difficulty then
            local records = {}
            for i = 1, runs do
                records[i] = BalanceSim.run_one(difficulty, SEED_BASE + i)
                all[#all + 1] = records[i]
                if records[i].result == "bankrupt" then          -- 퇴거한 판: 다시 볼 수 있게 시드 · 일차 · 그날 아침 골드
                    log("bankrupt run: seed %d day %d gold %d", SEED_BASE + i, records[i].day or 0, records[i].gold[records[i].day or 0] or -1)
                end
            end
            BalanceReport.summarize(difficulty, records)
            shop_report(tally, runs)
            covered = covered + 1
        end
    end
    if covered > 1 then
        BalanceReport.pooled(all)
    end
    log("done in %.1fs", love.timer.getTime() - started)
end

-- 돌릴 횟수와 (있으면) 난이도 하나
local function runs_from(raw_args)
    for i, value in ipairs(raw_args or {}) do
        if value == FLAG then
            local runs = tonumber(raw_args[i + 1])
            local only = runs and raw_args[i + 2] or raw_args[i + 1]
            if only ~= nil and (only:sub(1, 2) == "--" or require("data.difficulties").modes[only] == nil) then
                only = nil
            end
            return runs or DEFAULT_RUNS, only
        end
    end
    return nil
end

-- SmokeTest.install_if_requested 가 플래그를 보면 호출한다. 게임 대신 시뮬레이션만 돌리고 종료한다.
function BalanceSim.install_if_requested(raw_args)
    local runs, only = runs_from(raw_args)
    if runs == nil then
        return false
    end
    require("systems.Progress").use_memory_only()
    require("systems.MetaProgression").use_memory_only()
    local Settings = require("systems.Settings")
    Settings.use_memory_only()
    Settings.set("mute", true)
    love.run = function()
        local ok, err = xpcall(BalanceSim.run, debug.traceback, runs, only)
        if not ok then
            print("[BALANCE] FAIL: " .. tostring(err))
        end
        return function()
            return ok and 0 or 1
        end
    end
    return true
end

return BalanceSim

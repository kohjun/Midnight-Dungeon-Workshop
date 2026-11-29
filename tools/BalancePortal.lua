-- tools/BalancePortal.lua
-- 밸런스 시뮬의 포탈 원정 조종기 — 실제 PortalCombat 규칙(이동 · 예고 장판 회피 · 방어/저스트 가드 · Q/E/R · 장비 스탯/내구도)을
-- 사람처럼 조종한다 (tools/BalanceSim 이 phase "portal" 에서 부른다). 실수 · 반응 지연은 "portal_ai" 난수로 정해 결정론을 지킨다.
--   prepare(w)  : 원정 낮 — 진열장이 꺼지는 밤이므로 가장 강한 진열 무기(봉인 공명 슬롯 제외 — 최종 결전의 점화 스냅숏을 지킨다)를
--                 주인공 무기와 맞바꿔 들고 간다. restore(w) 가 다음 낮에 되돌린다
--   intent(...) : 한 틱의 조종 — 위험(원형 장판 안 · 가로 레인 위 · 다가오는 탄)부터 피하고, 없으면 보스와 거리를 맞춰 공격 ·
--                 스킬(R = 아이기스 · 막판, E = 체력이 낮을 때, Q = 사거리 안) · 공명 게이지가 가득 차면 F 공명 필살기(보스가 공중에
--                 뜨지 않았을 때). 다가오는 탄을 저스트 가드 타이밍에 막으면 되받아치는 탄(reflectable)은 보스에게 되돌아간다(반사)
--   fight(w, record) : 결투를 끝까지 돌리고 PortalExpedition.finish — 시간 한도(LIMIT 초)를 넘기면 패배로 친다

local RNG = require("core.RNG")
local Physics = require("systems.PortalPhysics")
local PortalExpedition = require("systems.PortalExpedition")
local PORTAL = require("data.portal_combat")

local BalancePortal = {}

local DT = 1 / 30
local LIMIT = 300
local REACT = { 0.12, 0.3 }       -- 새 위험을 알아채는 데 걸리는 시간(초)
local MISS = 0.12                 -- 새 위험을 놓칠 확률
local JUST = 0.4                  -- 막을 수 있는 공격을 저스트 가드 타이밍에 맞출 확률 (아니면 그냥 막거나 피한다)
local MARGIN = 26

local function new_brain()
    return { rng = RNG.stream("portal_ai"), seen = setmetatable({}, { __mode = "k" }) }
end

-- 그 위험을 이제 볼 수 있는가 (반응 지연 · 놓침)
local function noticed(brain, hazard)
    local note = brain.seen[hazard]
    if note == nil then
        note = { at = brain.rng:float(REACT[1], REACT[2]), miss = brain.rng:chance(MISS), just = brain.rng:chance(JUST) }
        brain.seen[hazard] = note
    end
    return not note.miss and hazard.t >= note.at, note
end

local function escape_y(hero, center_y, half)
    local _, y1, _, y2 = Physics.bounds()
    local down = hero.y >= center_y
    if (down and center_y + half + MARGIN > y2) or (not down and center_y - half - MARGIN < y1) then
        down = not down
    end
    return down and 1 or -1
end

-- 가로 레인 공격이 주인공에게 닿기까지 남은 시간(초): 예고가 끝나는 데 남은 시간 + 돌진하는 보스 / 파동 앞머리가 오는 시간
local function lane_eta(combat, h)
    local hero, boss = combat.hero, combat.boss
    local spec = boss.pattern or {}
    local source = h.wave and (h.front or h.x1) or boss.x
    local dir = h.dir or (h.x2 >= h.x1 and 1 or -1)
    return math.max(0, h.warn - h.t) + math.max(0, (hero.x - source) * dir) / math.max(1, spec.speed or 600)
end

-- 가장 급한 위험에 대한 조종 (없으면 nil)
local function evade(combat, brain, intent)
    local hero = combat.hero
    for _, h in ipairs(combat.hazards) do
        local seen, note = noticed(brain, h)
        if seen and not h.done then
            if h.kind == "circle" and Physics.in_ellipse(hero.x, hero.y, h.x, h.y, h.r + MARGIN) then
                local dx, dy = Physics.direction(hero.x - h.x, (hero.y - h.y) / Physics.SQUASH)
                if dx == 0 and dy == 0 then dx = -hero.facing end
                intent.move_x, intent.move_y = dx, dy
                intent.roll = h.warn - h.t < 0.4 or h.follow ~= nil
                return intent
            elseif h.kind == "lane" and Physics.in_lane(hero.y, h.y, h.half + MARGIN) then
                local eta = lane_eta(combat, h)
                if note.just and eta < 0.6 then
                    intent.block = eta < 0.14                         -- 저스트 가드: 닿기 직전에 막기를 새로 누른다
                    return intent
                end
                intent.move_y = escape_y(hero, h.y, h.half)
                intent.roll = eta < 0.35 and math.abs(hero.y - h.y) < h.half
                return intent
            elseif h.kind == "bullet" and (hero.x - h.x) * h.vx > 0 and math.abs(hero.x - h.x) < 220
                and math.abs(hero.y - h.y) < h.r + 30 then
                intent.block = not note.just or math.abs(hero.x - h.x) / math.abs(h.vx) < 0.14
                return intent
            end
        end
    end
    return nil
end

local function use_skills(combat, intent)
    local hero, boss, skills = combat.hero, combat.boss, combat.skills
    if skills:ready("r") and (boss.aegis ~= nil or boss.hp < boss.max_hp * 0.45) then
        intent.skill = "r"
    elseif skills:ready("e") and hero.hp < hero.max_hp * 0.55 then
        intent.skill = "e"
    elseif skills:ready("q") and math.abs(boss.x - hero.x) < 170 and Physics.depth_ok(hero.y, boss.y) and boss.groggy <= 0 then
        intent.skill = "q"
    elseif skills:ready("q") and boss.groggy > 0 then
        intent.skill = "q"
    end
end

function BalancePortal.intent(combat, brain)
    local intent = { move_x = 0, move_y = 0 }
    intent.ultimate = combat.resonance:ready() and not combat.boss.airborne and not combat.boss.dead
    if evade(combat, brain, intent) ~= nil then
        return intent
    end
    local hero, boss = combat.hero, combat.boss
    if boss.airborne then
        return intent
    end
    local ranged = hero.stats.ranged
    local want = ranged and 300 or 70
    local side = hero.x <= boss.x and -1 or 1
    local tx, ty = boss.x + side * want, boss.y
    local dx, dy = tx - hero.x, ty - hero.y
    if math.abs(dx) > 18 then intent.move_x = dx > 0 and 1 or -1 end
    if math.abs(dy) > 10 then intent.move_y = dy > 0 and 1 or -1 end
    local reach = ranged and PORTAL.hero.ranged.range * 0.8 or PORTAL.hero.melee.reach + boss.width / 2
    if math.abs(boss.x - hero.x) <= reach and Physics.depth_ok(hero.y, boss.y, Physics.DEPTH * 0.8) then
        intent.attack = true
        use_skills(combat, intent)
    end
    return intent
end

-- 원정 낮: 진열장에서 가장 강한 무기를 주인공이 들고 간다 (봉인 공명 슬롯은 건드리지 않는다)
function BalancePortal.prepare(w)
    if PortalExpedition.tonight(w) == nil then
        return
    end
    local best, index = w.inventory:get("hero", 1), nil
    for cell = 1, w.inventory:size("grid") do
        local item = w.inventory:get("grid", cell)
        if item ~= nil and item:is_weapon() and not item:is_worn_out() and w.master_trace.slot_at(cell) == nil
            and (best == nil or best:is_worn_out() or item:attack() > best:attack()) then
            best, index = item, cell
        end
    end
    if index ~= nil and w:move_item("grid", index, "hero", 1) then
        w._portal_swap = { item = best, cell = index }
    end
end

-- 다음 낮: 빌려 간 무기를 진열장 칸으로 되돌린다
function BalancePortal.restore(w)
    local swap = w._portal_swap
    if swap == nil or not w:is_day() then
        return
    end
    w._portal_swap = nil
    if w.inventory:locate(swap.item) == "hero" then
        w:move_item("hero", 1, "grid", swap.cell)
    end
end

function BalancePortal.fight(w, record)
    local combat, brain = w.portal, new_brain()
    for _ = 1, math.floor(LIMIT / DT) do
        combat:update(DT, BalancePortal.intent(combat, brain))
        if combat.outcome ~= nil then
            break
        end
    end
    if combat.outcome == nil then
        combat.outcome = "lost"
    end
    local hero, boss = combat.hero, combat.boss
    record.portal = record.portal or {}
    record.portal[#record.portal + 1] = {
        boss = combat.expedition.boss, outcome = combat.outcome, time = combat.time, hp = hero.hp / hero.max_hp,
        boss_hp = boss.hp / boss.max_hp, just = combat.stats.just_guards, hits = combat.stats.hits_taken,
        attack = hero.stats.attack, max_hp = hero.max_hp, aegis = boss.aegis_done, casts = combat.skills.casts.q + combat.skills.casts.e
            + combat.skills.casts.r, timeout = combat.time >= LIMIT - 1,
        grade = combat.style:finish(), fired = combat.resonance.fired, parries = combat.stats.parries or 0,
    }
    PortalExpedition.finish(w)
end

-- 보고 한 줄 (원정이 있었던 계약만): 보스별 도전 · 승리율 · 평균 결투 시간 · 남은 HP · 저스트 가드 · 시간 초과
function BalancePortal.report(emit, records)
    local by = {}
    for _, r in ipairs(records) do
        for _, fight in ipairs(r.portal or {}) do
            local b = by[fight.boss] or { n = 0, won = 0, time = 0, hp = 0, just = 0, hits = 0, timeout = 0, attack = 0, boss_hp = 0,
                fired = 0, parries = 0, grades = {} }
            b.fired, b.parries = b.fired + (fight.fired or 0), b.parries + (fight.parries or 0)
            if fight.outcome == "won" and fight.grade ~= nil then
                b.grades[fight.grade] = (b.grades[fight.grade] or 0) + 1
            end
            by[fight.boss] = b
            b.n, b.time, b.just, b.hits, b.attack = b.n + 1, b.time + fight.time, b.just + fight.just, b.hits + fight.hits, b.attack + fight.attack
            b.max_hp = (b.max_hp or 0) + (fight.max_hp or 0)
            b.won = b.won + (fight.outcome == "won" and 1 or 0)
            b.hp, b.boss_hp = b.hp + (fight.outcome == "won" and fight.hp or 0), b.boss_hp + (fight.outcome == "won" and 0 or fight.boss_hp)
            b.timeout = b.timeout + (fight.timeout and 1 or 0)
        end
    end
    for _, id in ipairs({ "warden", "master" }) do
        local b = by[id]
        if b ~= nil then
            local lost = math.max(1, b.n - b.won)
            emit("portal %s: %d fights (%.0f%% of runs) · won %.0f%% · avg %.0fs · hp left %.0f%% (wins) · boss hp left %.0f%% (losses) · "
                .. "just guards %.1f · hits taken %.1f · hero attack %.1f · hero hp %.0f · timeouts %d", id, b.n, b.n / #records * 100,
                b.won / b.n * 100, b.time / b.n, b.hp / math.max(1, b.won) * 100, b.boss_hp / lost * 100, b.just / b.n,
                b.hits / b.n, b.attack / b.n, b.max_hp / b.n, b.timeout)
            local grades = {}
            for _, rank in ipairs(PORTAL.style.ranks) do
                grades[#grades + 1] = string.format("%s %.0f%%", rank, (b.grades[rank] or 0) / math.max(1, b.won) * 100)
            end
            emit("portal %s climax: resonance %.2f/fight · parries %.2f/fight · style (wins) %s", id, b.fired / b.n, b.parries / b.n,
                table.concat(grades, " · "))
        end
    end
end

return BalancePortal

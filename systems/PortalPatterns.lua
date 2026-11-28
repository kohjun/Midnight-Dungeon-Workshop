-- systems/PortalPatterns.lua
-- 포탈 보스의 공격 패턴과 바닥 예고 장판(hazard) 처리 (systems/PortalBoss · PortalCombat 이 부른다, 수치 data/portal_combat.lua).
-- 모든 공격은 먼저 바닥에 평면 잉크색 예고(warn 초)를 깔고 나서 들어간다 — 화면(ui/PortalArenaView)은 combat.hazards 를 그대로 그린다.
--   hazard.kind : "lane"(가로 띠 — 돌진 · 파동, W/S 로 피한다) · "circle"(원형 장판 — 강타 · 도약 · 분출, Space 로 빠진다) ·
--                 "aim"(부채꼴 탄막 조준선) · "bullet"(투사체 — 사이로 피하거나 막는다)
--   patterns    : charge(파수꾼 직선 균열 돌진) · slam(지면 강타) · fan(부채꼴 균열 탄막) /
--                 wave(스승 횡단 균열 파동) · leap(망치 도약 강타 — 주인공을 쫓는 장판) · eruption(발밑 3연속 균열 분출 + 침식)
--   막을 수 있는 공격(blockable): 돌진 · 탄막 · 파동 · 구체 / 막을 수 없는 바닥 공격: 강타 · 도약 · 분출 (피해야 한다)
--   되받아칠 수 있는 탄(reflectable — 파수꾼 부채꼴 균열탄 · 스승 보랏빛 균열 구체 volley): 저스트 가드로 막으면 보스에게 되돌아간다
--   (PortalCombat:parry → 되돌아가는 탄이 보스에 닿으면 parry_hit)

local EventBus = require("core.EventBus")
local Physics = require("systems.PortalPhysics")
local PORTAL = require("data.portal_combat")

local PortalPatterns = {}

local HERO_W = PORTAL.hero.width
local P = {}

local function hazard(combat, spec)
    spec.t = 0
    combat.hazards[#combat.hazards + 1] = spec
    return spec
end

-- 돌진 · 파동이 향하는 쪽 끝 x
local function far_edge(from_x, dir)
    local x1, _, x2 = Physics.bounds()
    return dir > 0 and x2 or x1
end

-- ── 파수꾼 ────────────────────────────────────────────────
P.charge = {
    start = function(boss, combat, spec)
        local hero = combat.hero
        local dir = hero.x >= boss.x and 1 or -1
        boss.facing = dir
        return { dir = dir, lane = hazard(combat, { kind = "lane", y = hero.y, half = spec.half, x1 = boss.x, x2 = far_edge(boss.x, dir),
            warn = spec.telegraph, owner = boss }), stage = "warn", hit = false }
    end,
    update = function(boss, combat, spec, run, dt)
        if run.stage == "warn" then
            boss.y = boss.y + (run.lane.y - boss.y) * math.min(1, dt * 8)
            if run.lane.t >= spec.telegraph then
                run.stage, boss.y = "dash", run.lane.y
            end
            return false
        end
        boss.x = boss.x + run.dir * spec.speed * dt
        local hero = combat.hero
        if not run.hit and Physics.hits_box(boss.x, boss.y, boss.width, hero.x, hero.y, HERO_W, spec.half) then
            run.hit = true
            combat:hit_hero({ damage = spec.damage, x = boss.x - run.dir * boss.width, blockable = true, kind = "charge" })
        end
        local edge = far_edge(boss.x, run.dir)
        if (edge - boss.x) * run.dir <= 0 then
            boss.x, run.lane.done = edge, true
            return true, 0.4
        end
        return false
    end,
}

P.slam = {
    start = function(boss, combat, spec)
        return { zone = hazard(combat, { kind = "circle", x = boss.x, y = boss.y, r = spec.radius, warn = spec.telegraph,
            damage = spec.damage, owner = boss, hit_kind = "slam" }) }
    end,
    update = function(boss, combat, spec, run)
        return run.zone.done == true, spec.recover
    end,
}

P.fan = {
    start = function(boss, combat, spec)
        local hero = combat.hero
        boss.facing = hero.x >= boss.x and 1 or -1
        local dx, dy = Physics.direction(hero.x - boss.x, (hero.y - boss.y) * 1.6)
        return { aim = hazard(combat, { kind = "aim", x = boss.x, y = boss.y, dx = dx, dy = dy, spread = spec.spread,
            count = spec.count, warn = spec.telegraph, owner = boss }) }
    end,
    update = function(boss, combat, spec, run)
        if run.aim.t < spec.telegraph then
            return false
        end
        run.aim.done = true
        local base = math.atan2(run.aim.dy, run.aim.dx)
        for i = 1, spec.count do
            local angle = base + (i - (spec.count + 1) / 2) * spec.spread / math.max(1, spec.count - 1)
            hazard(combat, { kind = "bullet", x = boss.x + boss.facing * 40, y = boss.y, vx = math.cos(angle) * spec.speed,
                vy = math.sin(angle) * spec.speed * 0.45, r = spec.radius, damage = spec.damage, life = 3.5, warn = 0,
                reflectable = spec.reflectable })
        end
        return true, 0.5
    end,
}

-- ── 스승 ──────────────────────────────────────────────────
P.wave = {
    start = function(boss, combat, spec)
        local dir = combat.hero.x >= boss.x and 1 or -1
        boss.facing = dir
        return { lane = hazard(combat, { kind = "lane", y = combat.hero.y, half = spec.half, x1 = boss.x, x2 = far_edge(boss.x, dir),
            warn = spec.telegraph, owner = boss, wave = true, dir = dir }), hit = false }
    end,
    update = function(boss, combat, spec, run, dt)
        local lane = run.lane
        if lane.t < spec.telegraph then
            return false
        end
        local before = lane.front or lane.x1
        lane.front = before + lane.dir * spec.speed * dt
        local hero = combat.hero
        local crossed = (hero.x - before) * lane.dir >= -HERO_W / 2 and (hero.x - lane.front) * lane.dir <= HERO_W / 2
        if not run.hit and crossed and Physics.in_lane(hero.y, lane.y, lane.half) then
            run.hit = true
            combat:hit_hero({ damage = spec.damage, x = before, blockable = true, kind = "wave" })
        end
        if (lane.x2 - lane.front) * lane.dir <= 0 then
            lane.done = true
            return true, 0.3
        end
        return false
    end,
}

P.leap = {
    start = function(boss, combat, spec)
        boss.airborne = true
        return { zone = hazard(combat, { kind = "circle", x = combat.hero.x, y = combat.hero.y, r = spec.radius,
            warn = spec.track + spec.lock, track = spec.track, follow = combat.hero, damage = spec.damage, owner = boss,
            hit_kind = "leap" }), from_x = boss.x, from_y = boss.y }
    end,
    update = function(boss, combat, spec, run)
        local zone = run.zone
        local k = math.min(1, zone.t / zone.warn)
        boss.x, boss.y = run.from_x + (zone.x - run.from_x) * k, run.from_y + (zone.y - run.from_y) * k
        if zone.done then
            boss.airborne, boss.x, boss.y = false, zone.x, zone.y
            return true, spec.recover
        end
        return false
    end,
}

P.eruption = {
    start = function()
        return { spawned = 0, timer = 0, zones = {} }
    end,
    update = function(boss, combat, spec, run, dt)
        run.timer = run.timer - dt
        if run.spawned < spec.count and run.timer <= 0 then
            run.spawned, run.timer = run.spawned + 1, spec.interval
            run.zones[#run.zones + 1] = hazard(combat, { kind = "circle", x = combat.hero.x, y = combat.hero.y, r = spec.radius,
                warn = spec.telegraph, damage = spec.damage, erosion = spec.erosion, owner = boss, hit_kind = "eruption" })
        end
        local last = run.zones[spec.count]
        return last ~= nil and last.done == true, 0.4
    end,
}

-- 스승: 보랏빛 균열 구체 연사 — 조준선 예고 뒤 interval 초마다 주인공을 노린 구체 (되받아칠 수 있다)
P.volley = {
    start = function(boss, combat, spec)
        local hero = combat.hero
        boss.facing = hero.x >= boss.x and 1 or -1
        local dx, dy = Physics.direction(hero.x - boss.x, (hero.y - boss.y) * 1.6)
        return { aim = hazard(combat, { kind = "aim", x = boss.x, y = boss.y, dx = dx, dy = dy, spread = 0.2, count = 1,
            warn = spec.telegraph, owner = boss }), fired = 0, timer = 0 }
    end,
    update = function(boss, combat, spec, run, dt)
        if run.aim.t < spec.telegraph then
            return false
        end
        run.aim.done, run.timer = true, run.timer - dt
        if run.fired < spec.count and run.timer <= 0 then
            local hero = combat.hero
            local dx, dy = Physics.direction(hero.x - boss.x, hero.y - boss.y)
            boss.facing = dx >= 0 and 1 or -1
            run.fired, run.timer = run.fired + 1, spec.interval
            hazard(combat, { kind = "bullet", style = "orb", x = boss.x + boss.facing * 44, y = boss.y, vx = dx * spec.speed,
                vy = dy * spec.speed, r = spec.radius, damage = spec.damage, life = 4, warn = 0, reflectable = spec.reflectable })
        end
        return run.fired >= spec.count and run.timer <= 0, 0.4
    end,
}

function PortalPatterns.start(id, boss, combat, spec)
    return P[id].start(boss, combat, spec)
end

-- 진행. 반환: 끝났는지, 끝난 뒤 쉬는 시간(초)
function PortalPatterns.update(id, boss, combat, spec, run, dt)
    return P[id].update(boss, combat, spec, run, dt)
end

-- 장판 · 투사체 진행과 판정 (예고가 끝나는 순간 원형 장판이 터진다)
function PortalPatterns.update_hazards(combat, dt)
    local hero, kept = combat.hero, {}
    for _, h in ipairs(combat.hazards) do
        h.t = h.t + dt
        if h.kind == "circle" and not h.done then
            if h.follow ~= nil and h.t <= h.track then
                h.x, h.y = h.follow.x, h.follow.y
            end
            if h.t >= h.warn then
                h.done, h.burst = true, 0.35
                EventBus.emit("portal:hazard_burst", { x = h.x, y = h.y, r = h.r, kind = h.hit_kind })
                if Physics.in_ellipse(hero.x, hero.y, h.x, h.y, h.r) then
                    combat:hit_hero({ damage = h.damage, x = h.x, blockable = false, erosion = h.erosion, kind = h.hit_kind })
                end
            end
        elseif h.kind == "bullet" then
            h.x, h.y, h.life = h.x + h.vx * dt, h.y + h.vy * dt, h.life - dt
            local boss = combat.boss
            if h.reflected then                                         -- 되받아친 탄: 보스에 닿으면 반사 피해
                if not boss.dead and not boss.airborne and Physics.hits_box(h.x, h.y, h.r * 2, boss.x, boss.y, boss.width, h.r + 30) then
                    h.done = true
                    combat:parry_hit(h)
                end
            elseif Physics.hits_box(h.x, h.y, h.r * 2, hero.x, hero.y, HERO_W, h.r + 14) then
                h.done = true
                local result = combat:hit_hero({ damage = h.damage, x = h.x - h.vx * 0.05, blockable = true, kind = "bullet" })
                if result == "just" and h.reflectable then
                    combat:parry(h)
                end
            end
            local x1, y1, x2, y2 = Physics.bounds()
            h.done = h.done or h.life <= 0 or h.x < x1 - 40 or h.x > x2 + 40 or h.y < y1 - 30 or h.y > y2 + 30
        end
        if h.burst ~= nil then
            h.burst = h.burst - dt
        end
        if not h.done or (h.burst ~= nil and h.burst > 0) then
            kept[#kept + 1] = h
        end
    end
    combat.hazards = kept
end

return PortalPatterns

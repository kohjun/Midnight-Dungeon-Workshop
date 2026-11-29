-- tools/SmokeNightRoles.lua
-- 긴 밤 · 4단 웨이브 · 중간급 3역할 · 주인공 레인 자동 요격 헤드리스 검사 (SmokeTest 가 SmokeCrowd 다음에 실행, 수치는 data 에서 읽는다):
--   ① 원화: assets/sheets/mid_monsters.png → mid_rusher · mid_tank · mid_artillery — 시트 칸의 실루엣과 비교해 공성병만 좌우가
--      뒤집혔고(나머지는 그대로 — 셋 다 왼쪽 방벽을 본다) 밝은 종이색 테두리가 남지 않았다 (--missing-assets 면 건너뜀)
--   ② 밤 길이 · 웨이브: 견습 1일 = night.base 초 · 실효 일차가 오를수록 길어지고 상한 · 난이도 보너스(악몽 ≤ 50초) ·
--      웨이브 눈금 3개(2~4단 시작, 스폰 창 안 오름차순) · 단계마다 구성(돌격 = 사냥개 · 공성 = 공성병) ·
--      편차(악몽이 견습보다 이동속도 · 체력이 넓게 흩어진다)
--   ③ 역할: 사냥개 = 고블린의 2배 넘는 속도 · 공성병 경직 저항 · 포격술사는 레인 stop_min~stop_max 지점에 멈춰(anchored) 충전
--      (combat:charge_started · role_state.charge 0 → 1) → 균열탄(combat:bolt_fired) → 방벽 명중(combat:bolt_hit · 방벽 HP 감소 ·
--      원인 "bolt") · 주인공 타격 = 충전 끊김(combat:charge_broken) + 경직(그동안 충전이 멈춘다)
--   ④ 주인공 레인 AI: 원거리 무기를 들어도 손이 닿는 거리에서만 친다(근접) · 방벽 코앞 빠른 위협 > 멈춘 포격술사 > 선두 ·
--      포격술사 쪽으로 달려가며 오른쪽을, 돌아올 때 왼쪽을 본다 · 목표가 없으면 방벽 앞 대기 지점 · 몬스터는 주인공을 지나쳐
--      방벽으로 간다(주인공은 피격되지 않는다) · 방벽에서 멀면 방어하지 않는다 · 밤 장비 마모(+10 불멸 면역)

local SmokeNightRoles = {}

local DT = 1 / 60
local GRID = 28

local function check(condition, message)
    if not condition then
        error("SmokeNightRoles: " .. message, 2)
    end
end

local function capture(event)
    local EventBus, list = require("core.EventBus"), {}
    local token = EventBus.subscribe(event, function(p) list[#list + 1] = p end, { priority = -1000 })
    return list, function() EventBus.unsubscribe(token) end
end

-- 가림 상자(stride 3 로 찾은 solid 픽셀)를 GRID x GRID 로 샘플한 실루엣
local function silhouette(data, x0, x1, solid)
    local bx0, by0, bx1, by1 = math.huge, math.huge, -1, -1
    for y = 0, data:getHeight() - 1, 3 do
        for x = x0, x1 - 1, 3 do
            if solid(data:getPixel(x, y)) then
                bx0, by0, bx1, by1 = math.min(bx0, x), math.min(by0, y), math.max(bx1, x), math.max(by1, y)
            end
        end
    end
    local cells = {}
    for gy = 0, GRID - 1 do
        for gx = 0, GRID - 1 do
            local px = math.floor(bx0 + (bx1 - bx0) * (gx + 0.5) / GRID)
            local py = math.floor(by0 + (by1 - by0) * (gy + 0.5) / GRID)
            cells[gy * GRID + gx + 1] = solid(data:getPixel(px, py))
        end
    end
    return cells
end

local function agreement(a, b, mirror)
    local same = 0
    for gy = 0, GRID - 1 do
        for gx = 0, GRID - 1 do
            local bx = mirror and GRID - 1 - gx or gx
            same = same + (a[gy * GRID + gx + 1] == b[gy * GRID + bx + 1] and 1 or 0)
        end
    end
    return same / (GRID * GRID)
end

local function check_sprites(missing_assets)
    local ART, ANIM = require("data.art"), require("data.animations")
    local names = { "mid_rusher", "mid_tank", "mid_artillery" }
    for _, id in ipairs(names) do
        check(ART.monsters[id] ~= nil and not ART.monsters[id].flip and ANIM.monsters[id] ~= nil and ANIM.monster_gaits[id] ~= nil,
            id .. " is registered as monster art (faces left, no flip) with a mesh preset and a gait")
    end
    local sheet_path = "assets/sheets/mid_monsters.png"
    if missing_assets or love.filesystem.getInfo(sheet_path) == nil then
        return
    end
    local sheet = love.image.newImageData(sheet_path)
    local function paper(r, g, b)           -- 시트 배경 #F2EFE9 에서 충분히 멀면 그림
        return math.abs(r - 0.949) + math.abs(g - 0.937) + math.abs(b - 0.914) > 0.25
    end
    local function opaque(_, _, _, a)
        return a > 0.5
    end
    local w = sheet:getWidth()
    for i, id in ipairs(names) do
        local data = love.image.newImageData("assets/sprites/" .. id .. ".png")
        local cell = silhouette(sheet, math.floor((i - 1) * w / 3 + w * 0.02), math.floor(i * w / 3 - w * 0.02), paper)
        local sprite = silhouette(data, 0, data:getWidth(), opaque)
        local straight, mirrored = agreement(cell, sprite, false), agreement(cell, sprite, true)
        local flipped = id == "mid_tank"                       -- 시트에서 오른쪽을 보던 공성병만 뒤집는다
        check(flipped and mirrored > straight + 0.08 or not flipped and straight > mirrored + 0.08,
            string.format("%s faces left (sheet match straight %.2f / mirrored %.2f)", id, straight, mirrored))
        local edge, light = 0, 0                               -- 불투명 경계 픽셀에 밝은 종이색 테두리가 남지 않았다
        for y = 1, data:getHeight() - 2, 2 do
            for x = 1, data:getWidth() - 2, 2 do
                local r, g, b, a = data:getPixel(x, y)
                if a > 0.5 and (select(4, data:getPixel(x - 1, y)) < 0.1 or select(4, data:getPixel(x + 1, y)) < 0.1) then
                    edge, light = edge + 1, light + ((r + g + b) / 3 > 0.82 and 1 or 0)
                end
            end
        end
        check(edge > 50 and light / edge < 0.03, string.format("%s has no light paper fringe (%d of %d edge pixels)", id, light, edge))
    end
end

local function check_waves()
    local WaveSpawner, WaveCrowd, RNG = require("systems.WaveSpawner"), require("systems.WaveCrowd"), require("core.RNG")
    local WAVES, DIFF = require("data.waves"), require("data.difficulties")
    local function spawner(difficulty, wave_day)
        return WaveSpawner(1, RNG.stream("smoke_roles"), { rules = DIFF.modes[difficulty] }, nil, wave_day)
    end
    local first = spawner("apprentice", 1)
    check(first.duration == WAVES.night.base + DIFF.modes.apprentice.night.bonus, "an apprentice first night lasts night.base seconds")
    check(spawner("apprentice", 20).duration > first.duration and WaveCrowd.night_duration(200, 0) == WAVES.night.max,
        "nights grow with the wave day up to night.max")
    local apprentice, broker, veteran, abyss = spawner("apprentice", 20), spawner("broker", 20), spawner("veteran", 20), spawner("abyss", 60)
    check(veteran.duration > broker.duration and broker.duration >= apprentice.duration and abyss.duration <= 50,
        string.format("harder contracts get longer nights (%.1f / %.1f / %.1f, abyss max %.1f)", apprentice.duration, broker.duration,
            veteran.duration, abyss.duration))
    local marks = broker:wave_marks()
    check(#marks == #WAVES.phases - 1 and marks[1] > 0 and marks[#marks] < broker.duration, "one wave mark per later phase")
    for i = 2, #marks do
        check(marks[i] > marks[i - 1], "wave marks ascend")
    end
    local seen, speeds = {}, { apprentice = {}, abyss = {} }
    for _ = 1, 60 * 55 do                                      -- 브로커 실효 20일: 단계마다 나온 종류
        for _, monster in ipairs(broker:update(DT) or {}) do
            local id = WAVES.phases[broker._phase].id
            seen[id] = seen[id] or {}
            seen[id][monster.type_id] = true
        end
    end
    check(broker._phase == #WAVES.phases and broker:is_done(), "the night walks through all phases")
    check(seen.rush and seen.rush.mid_rusher and seen.siege and seen.siege.mid_tank, "rush brings rift stalkers, siege brings crushers")
    for _, name in ipairs({ "apprentice", "abyss" }) do
        local list, _ = speeds[name], require("core.RNG").set_seed(4242)      -- 앞선 검사의 난수 소비와 무관하게 같은 표본
        local s = spawner(name, 20)
        for _ = 1, 60 * 50 do
            for _, monster in ipairs(s:update(DT) or {}) do
                if monster.type_id == "slime" then
                    list[#list + 1] = monster.speed
                end
            end
        end
    end
    local function spread(list)
        local low, high = math.min(unpack(list)), math.max(unpack(list))
        return (high - low) / math.max(1e-9, low)
    end
    check(#speeds.abyss > 5 and spread(speeds.abyss) > spread(speeds.apprentice), string.format(
        "nightmare spreads speed more than apprentice (%d: %.3f vs %d: %.3f)", #speeds.abyss, spread(speeds.abyss), #speeds.apprentice,
        spread(speeds.apprentice)))
end

-- 진열장이 빈 공방의 밤: 웨이브 스폰 없이 몬스터 · 역할 · 주인공만 돌린다
local function quiet_night(weapon)
    local w = require("systems.Workshop")({ difficulty = "broker" })
    w.max_hp, w.hp = 5000, 5000
    if weapon ~= nil then
        w.inventory:place(require("systems.ItemFactory").make_ready(weapon, "rare", 3), "hero", 1)
    end
    check(w:start_night(), "the night should start")
    local combat = w.combat
    combat.monsters = {}
    local function step(seconds)
        for _ = 1, math.floor(seconds / DT + 0.5) do
            combat:_update_monsters(DT)
            combat.roles:update(DT)
            combat.hero:update(DT)
            combat:_remove_dead()
        end
    end
    return w, combat, step
end

local function spawn(combat, id, x)
    local LAYOUT = require("data.layout")
    local monster = require("entities.Monster")(id, x, LAYOUT.night.field.y + LAYOUT.night.field.h / 2, 50, 0, 1, LAYOUT.night.field_scale)
    combat.monsters[#combat.monsters + 1] = monster
    return monster
end

local function check_roles()
    local ENEMIES, LAYOUT = require("data.enemies"), require("data.layout")
    local SPEC, ART = ENEMIES.monsters, ENEMIES.roles.artillery
    check(SPEC.mid_rusher.speed > SPEC.goblin.speed * 2 and SPEC.mid_tank.hp > SPEC.ogre.hp, "rusher is fast, crusher is beefy")
    local w, combat, step = quiet_night(nil)
    local tank = spawn(combat, "mid_tank", 1000)
    check(math.abs(tank:stagger(1) - (1 - SPEC.mid_tank.stagger_resist)) < 1e-9 and tank:rank() == "mid", "crushers resist stagger")
    combat.monsters = {}
    combat.hero.ai.x = -1000                                   -- 주인공을 멀리 치워 둔다 (방어 · 타격 없음)
    combat.hero._cooldown = math.huge
    local lane = LAYOUT.night.lane
    local gunner = spawn(combat, "mid_artillery", lane.x + lane.w * 0.95)
    local charges, stop_c = capture("combat:charge_started")
    local fired, stop_f = capture("combat:bolt_fired")
    local hits, stop_h = capture("combat:bolt_hit")
    local damaged, stop_d = capture("workshop:damaged")
    local hp = w.hp
    step(30)
    local ratio = (gunner.x - lane.x) / lane.w
    check(gunner.anchored and ratio >= ART.stop_min - 0.01 and ratio <= ART.stop_max + 0.01,
        string.format("artillery stops mid-lane (%.2f of the lane)", ratio))
    check(#charges >= 2 and #fired >= 2 and #hits >= 1 and w.hp < hp, "artillery charges, fires rift bolts and hits the wall")
    check(damaged[1] ~= nil and damaged[1].reason == "bolt" and hits[1].damage >= 1, "bolt hits count as 'bolt' wall damage")
    local broken, stop_b = capture("combat:charge_broken")
    for _ = 1, 600 do                                          -- 충전 한가운데에서 주인공이 친다
        step(DT)
        if gunner.role_state.phase == "charge" and gunner.role_state.charge > 0.4 then
            break
        end
    end
    check(gunner.role_state.charge > 0.4, "a charge is under way")
    combat.hero.ai.x, combat.hero._cooldown = gunner.x - gunner.radius - 4, 0
    combat.hero:update(DT)
    check(#broken == 1 and gunner.role_state.phase == "wait" and gunner.stagger_time > 0 and combat.roles.broken == 1,
        "a hero strike breaks the charge and staggers the bombardier")
    stop_c(); stop_f(); stop_h(); stop_d(); stop_b()
    w:destroy()
end

local function check_hero_ai()
    local HERO, LAYOUT, LaneHeroAI = require("data.hero"), require("data.layout"), require("systems.LaneHeroAI")
    local SIEGE = require("data.combat").siege
    local scale = LAYOUT.night.field_scale
    local w, combat, step = quiet_night("lightning_orb")              -- 원거리 무기를 들어도 밤 레인에서는 근접
    local ai = combat.hero.ai
    local home, engage = LaneHeroAI.home(), LaneHeroAI.engage_range()
    check(ai.x == LaneHeroAI.door() and ai.mode == "exit" and ai.facing == 1 and engage == HERO.lane.engage * scale,
        "nightfall: the hero starts inside the workshop door facing the lane")
    step(1)
    check(ai.x >= home and ai.mode == "advance", "the hero walks out of the door")
    local x0 = ai.x
    step(2)
    check(ai.x > x0 + 10 and ai.moving and ai.facing == 1 and ai.target == nil, "with nothing near, the hero advances toward the portal")
    local strikes, stop = capture("combat:hero_strike")
    local gunner = spawn(combat, "mid_artillery", combat.range_x - 8)             -- 사거리 안쪽 끝 (그 너머는 쫓지 않는다)
    gunner.anchored, gunner.speed = true, 0; step(DT * 4)
    check(gunner.x - ai.x <= engage or (ai.target == nil and ai.mode == "advance"), "an enemy beyond the engage range does not stop the advance")
    for _ = 1, 900 do
        step(DT)
        if #strikes >= 1 then break end
    end
    check(#strikes >= 1 and ai.mode == "fight", "the advancing hero meets the enemy and fights it")
    check(math.abs(strikes[1].hero_x - strikes[1].x) <= gunner.radius + HERO.lane.reach * scale + 1,
        "strikes land only within arm's reach (melee even with an orb)")
    check(#combat.projectiles == 0, "the hero fires no projectiles on the night lane")
    gunner.hp = 1
    step(2)
    local after = ai.x
    step(2)
    check(gunner.dead and (ai.x > after or ai.x >= LaneHeroAI.front(combat._workshop) - 1) and ai.mode == "advance", "after the kill the hero keeps advancing (or holds the front)")
    local front = LaneHeroAI.front(combat._workshop); ai.x = front + 5
    step(1)
    check(math.abs(ai.x - (front + 5)) < 1 and not ai.moving, "at the front line the hero holds its ground")
    -- 주인공을 지나쳐 방벽에 붙은 마물: 방벽에 남아 계속 치고, 주인공이 달려 돌아온다
    combat.monsters = {}
    combat.hero._cooldown = math.huge
    local runner = spawn(combat, "mid_rusher", home + 30)
    local hits, stop_w = capture("combat:wall_hit")
    step(1)                                                         -- 방벽에 붙어 첫 타 → 남아서 버틴다
    check(runner.sieging and not runner.dead and #hits == 1, "a monster that reaches the wall stays there (siege) after its first hit")
    step(SIEGE.interval + 0.1)
    check(#hits >= 2 and math.abs(hits[2].damage - runner.damage * SIEGE.damage_share) < 1e-6,
        "a sieging monster hits the wall again every interval at the reduced share")
    check(ai.mode == "defend" and ai.target == runner and ai.facing == -1, "the hero turns back toward the wall attacker")
    combat.hero._cooldown = 0
    for _ = 1, 600 do
        step(DT)
        if runner.dead then break end
        runner.hp = math.min(runner.hp, 1)
    end
    check(runner.dead and ai:near_wall(), "the hero runs back to the wall and cuts the attacker down")
    combat.monsters = {}
    local boss = spawn(combat, "gatekeeper_golem", 0); boss.x = home - HERO.lane.home + boss.radius - 1   -- 방벽에 닿은 우두머리
    step(DT * 2)
    check(boss.dead and not boss.sieging, "bosses still crash into the wall and vanish")
    ai.x = home + HERO.lane.guard_range * scale + 50
    check(not ai:near_wall() and combat.hero:guard(boss, 10) == 10, "far from the wall the hero does not guard")
    local orb, before = w:hero_gear().weapon, w:hero_gear().weapon.durability
    combat.monsters, combat.hero._cooldown = {}, math.huge
    step(10)
    check(orb.durability < before and before - orb.durability < 0.5, "equipped gear wears slowly through the night")
    ai.x = home + 400
    ai:reset()
    check(ai.x == LaneHeroAI.door() and ai.mode == "exit" and ai.facing == 1, "a new night starts the hero inside the door again")
    stop(); stop_w()
    w:destroy()
end

function SmokeNightRoles.run(log, missing_assets)
    check_sprites(missing_assets)
    check_waves()
    check_roles()
    check_hero_ai()
    log("night roles ok (mid sprites face left/clean edges, 35~50 s nights with 4 phases & wave marks, variance by "
        .. "difficulty, rusher/crusher/bombardier roles, rift bolts & charge breaks, melee hero: walks out, advances toward the portal, "
        .. "fights what it meets within reach, keeps advancing, holds the front line; wall attackers stay and keep hitting, the hero "
        .. "runs back to cut them down; bosses still crash and vanish; guard only near the wall, gear wear, resets each night)")
end

return SmokeNightRoles

-- tools/SmokePatchDRange.lua
-- 패치 D-2 검사 (tools/SmokePatchD 가 부른다):
--   ① 사거리: 기본 한계선 = 방벽 충돌선과 포탈 사이 가운데 · 포탈에서 막 나온 몬스터는 진열장 무기 · 주인공이 노리지 않는다(발사 0) →
--      한계선 안으로 들어오면 발사가 시작된다 · 포격술사가 멈추는 자리는 기본 사거리 안
--   ② 공방 개조 '조준 증폭' 3단계: 한계선이 포탈 쪽으로 넓어진다(0.98 상한 — 포탈 바로 앞) · 다음 밤부터 기본 한계선 너머의 몬스터도 쏜다 ·
--      예전 저장(노드 없음) = 0단계
--   ③ 몸놀림: 주인공 선딜 → 타격 → 후딜 → 대기 · 제자리 마물은 걸음 0 · 걷는 마물은 튀어 오른다 · 처치 = 사망 잔상(정해진 시간 뒤 사라짐)
--   (--shots: smoke_d2_range_marker.png · smoke_d2_range_upgraded.png · smoke_d2_upgrade_tree.png · smoke_d2_shop.png · smoke_d2_motion.png)

local SmokePatchDRange = {}

local function check(condition, message)
    if not condition then
        error("SmokePatchDRange: " .. message, 2)
    end
end

local K = require("tools.SmokeTraceBattle").kit
local DT = 1 / 60
local LAYOUT = require("data.layout")
local NIGHT = LAYOUT.night

local function spawn(combat, id, x)
    local monster = require("entities.Monster")(id, x, NIGHT.field.y + NIGHT.field.h / 2, 50, 0, 1, NIGHT.field_scale)
    monster.hp, monster.max_hp = 1e6, 1e6
    combat.monsters[#combat.monsters + 1] = monster
    return monster
end

-- 웨이브 스폰을 멈춘 밤 (진열장 화염 검 하나)
local function night(w)
    w.gold = w.gold + 100000
    check(w:start_night(), "the night starts")
    local combat = w.combat
    combat.monsters, combat._spawner.update = {}, function() return {} end
    combat.hero.ai.x, combat.hero._cooldown = -1000, math.huge             -- 주인공은 비켜 둔다 (진열장 무기만 본다)
    return combat
end

local function fired_within(combat, seconds)
    local EventBus, count = require("core.EventBus"), 0
    local token = EventBus.subscribe("combat:fired", function() count = count + 1 end, { priority = -1000 })
    for _ = 1, math.floor(seconds / DT) do
        combat:update(DT)
    end
    EventBus.unsubscribe(token)
    return count
end

local function check_range(shots)
    local CombatRange, Workshop = require("systems.CombatRange"), require("systems.Workshop")
    local mid = (CombatRange.WALL_X + CombatRange.PORTAL_X) / 2
    check(math.abs(CombatRange.limit_x(nil) - mid) < 1, string.format("the default range line is mid-lane (%.0f)", CombatRange.limit_x(nil)))
    local ART = require("data.enemies").roles.artillery
    check(NIGHT.lane.x + NIGHT.lane.w * ART.stop_max < CombatRange.limit_x(nil), "bombardiers stop inside the default range")
    local w = Workshop({ difficulty = "broker", starter = true })
    local combat = night(w)
    check(combat.range_x == CombatRange.limit_x(w), "the night keeps the workshop's range line")
    local fresh = spawn(combat, "goblin", CombatRange.PORTAL_X - 10)
    fresh.speed = 0
    check(combat:nearest_monster(NIGHT.lane.x, fresh.y) == nil, "a monster fresh out of the portal is out of range")
    check(fired_within(combat, 2.5) == 0, "no weapon fires at a monster that has just spawned")
    check(combat.hero.ai:pick() == nil, "the hero does not chase it either")
    K.render("smoke_d2_range_marker.png", shots, function()
        local inside = spawn(combat, "ogre", combat.range_x - 40)
        inside.speed = 0
        require("ui.LaneView").draw(w, 1.0, nil, nil)
        table.remove(combat.monsters)
    end)
    fresh.x = combat.range_x - 6
    check(combat:nearest_monster(NIGHT.lane.x, fresh.y) == fresh, "crossing the line puts it in range")
    check(fired_within(combat, 2.5) >= 1, "weapons open fire once it crosses the range line")
    w:destroy()
    return mid
end

local function check_upgrade(shots, mid)
    local CombatRange, Workshop = require("systems.CombatRange"), require("systems.Workshop")
    local w = Workshop({ difficulty = "broker", starter = true })
    check(w.upgrades:rank("range") == 0 and CombatRange.bonus(w) == 0, "a fresh (or old) save has no range upgrade")
    w.gold = 100000
    for _, id in ipairs({ "foundation", "conduit", "range", "range", "range" }) do
        check(w.upgrades:buy(id), "buy " .. id)
    end
    local limit = CombatRange.limit_x(w)
    local bonus = require("data.upgrades").nodes.range.levels[3].range_bonus
    check(w.upgrades:rank("range") == 3 and limit > mid + (bonus - 0.02) * CombatRange.span() and limit < CombatRange.PORTAL_X,
        string.format("rank 3 pushes the line toward the portal (%.0f)", limit))
    local combat = night(w)
    check(combat.range_x == limit, "the next night uses the wider line")
    local far = spawn(combat, "goblin", mid + 60)
    far.speed = 0
    check(combat:nearest_monster(NIGHT.lane.x, far.y) == far and fired_within(combat, 2.5) >= 1,
        "with the upgrade the weapons reach past the old mid-lane line")
    K.render("smoke_d2_range_upgraded.png", shots, function() require("ui.LaneView").draw(w, 1.0, nil, nil) end)
    w:destroy()
    local fresh = Workshop({ difficulty = "broker" })
    local tree = require("ui.UpgradeTreeModal").open(fresh)
    tree:update(0.5, 0, 0)
    K.render("smoke_d2_upgrade_tree.png", shots, function() tree:draw() end)
    fresh:destroy()                   -- 공방은 업적 · 유물 효과를 EventBus 에 구독한다 — 남기면 뒤 시나리오의 업적을 가로챈다
end

local function check_motion(shots)
    local EventBus, Monster = require("core.EventBus"), require("entities.Monster")
    local LaneHeroMotion, EntityMotion = require("ui.LaneHeroMotion"), require("ui.EntityMotion")
    local ANIM = require("data.animations")
    local M = ANIM.hero.motion
    local motion = LaneHeroMotion()
    local ai = { x = 700, facing = 1 }
    local left = 1
    local hero = { next_strike_in = function() return left end }
    motion:update(DT, ai, hero)
    check(motion.phase == nil, "far from the next strike the hero stands ready")
    left = M.windup * 0.4
    motion:update(DT, ai, hero)
    local pulled = motion:pose(300, 4).dx                     -- pose() 는 같은 표를 다시 쓴다 — 값만 받아 둔다
    check(motion.phase == "windup" and pulled < 0, "just before the strike the hero pulls back (windup)")
    motion:strike()
    motion:update(M.strike * 0.5, ai, hero)
    local hit = motion:pose(300, 4)
    check(motion.phase == "strike" and hit.dx > pulled and hit.sprite == "attack", "the strike lunges forward")
    motion:update(M.strike, ai, hero)
    check(motion.phase == "recover", "the strike springs back (recover)")
    left = 1
    motion:update(M.recover + 0.01, ai, hero)
    check(motion.phase == nil, "then back to ready")
    local w = require("systems.Workshop")({ difficulty = "broker" })
    local fx = require("ui.Effects")()
    local motion2 = EntityMotion(fx, w)
    local goblin = Monster("goblin", 900, 450, 1, 0.3, 1, NIGHT.field_scale)
    local combat = { monsters = { goblin } }
    for _ = 1, 30 do
        motion2:update(DT, combat)
    end
    check(motion2:pose(goblin, 1).dy == 0, "a monster that stands still does not walk in place")
    local hop = 0
    for _ = 1, 40 do
        goblin.x = goblin.x - goblin.speed * DT
        motion2:update(DT, combat)
        hop = math.min(hop, motion2:pose(goblin, 1).dy)
    end
    check(hop < 0, "a walking monster steps and hops")
    EventBus.emit("combat:monster_killed", { monster = goblin, gold = 0, x = goblin.x, y = goblin.y })
    check(#motion2:ghosts() == 1 and motion2:ghosts()[1].kind == "death", "a kill leaves a death ghost")
    local p = motion2:ghost_pose(motion2:ghosts()[1], 1)
    check(p.alpha > 0.9, "the death ghost starts opaque")
    motion2:update(ANIM.death.time * 0.6, combat)
    local fading = motion2:ghost_pose(motion2:ghosts()[1], 1)
    check(math.abs(fading.rot) > 0.2 and fading.alpha < 0.8, "it buckles and fades")
    motion2:update(ANIM.death.time, combat)
    check(#motion2:ghosts() == 0, "and disappears")
    motion2:destroy()
    w:destroy()
end

local function check_shop(shots)
    local Workshop = require("systems.Workshop")
    local w = Workshop({ difficulty = "broker" })
    local view = require("ui.GuildModalView").open(w, "shop")
    view:update(0.4, 0, 0)
    K.render("smoke_d2_shop.png", shots, function() view:draw() end)
    w:destroy()
end

function SmokePatchDRange.run(log, shots)
    local mid = check_range(shots)
    check_upgrade(shots, mid)
    check_motion(shots)
    require("tools.SmokePatchDSheets").run(log, shots)              -- 30프레임 6x5 격자 시트 → 밤 레인의 몸 · 지우면 코드 모션
    require("tools.SmokePatchDFilm").render(shots)
    check_shop(shots)
end

return SmokePatchDRange

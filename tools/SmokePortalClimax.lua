-- tools/SmokePortalClimax.lua
-- 포탈 결투 클라이맥스 (2단계): ① 진열장 공명 필살기 ② 저스트 가드 슬로모션 · 미세 줌 · 투사체 반사 ③ 실시간 스타일 등급 · 결과 도장 ·
--   보상 배율 · 프로필 최고 등급
--   ① 게이지(기본 타격 · 콤보 3타 · 저스트 가드) → 가득 차면 발동(freeze 정지 · 영체 수 = 진열장 작동 무기 수 · 점화 칸 = 점화 수 ·
--      한 발 = 공격력 × share (점화 x lit_mult) · 적중마다 보스 피해) · 빈 진열장 = 영체 망치 3발 폴백 · 스승 아이기스 파훼 게이지
--   ② 저스트 가드 → 슬로모션(배속 scale) · 줌 > 1 → 복귀 / 되받아칠 수 있는 탄을 저스트 가드 → 보스 쪽으로 방향 전환 · 보스 피해 ·
--      경직 · 공명 게이지
--   ③ D → S 상승 · 피격 1단계 · 큰 피격 2단계 하락 · 비전투 감쇠 · 결과 굳힘 · S 승리 보상 x1.6 · 결과 창 도장 픽셀 ·
--      progress.txt 최고 등급 기록(낮은 등급은 덮지 않음) · 내보내기/읽기 왕복 · 예전 파일(키 없음) 호환
-- --shots: smoke_portal_resonance.png · smoke_portal_parry.png · smoke_portal_style.png · smoke_portal_result_stamp.png

local SmokePortalClimax = {}

local DT = 1 / 60

local function check(cond, label)
    if not cond then
        error("SmokePortalClimax: " .. label, 2)
    end
end

-- '스승의 흔적' 공방을 원정 날로 맞춰 결투를 연다 (tools/DevPortal 과 같은 진열장 · 장비)
local function duel(boss, gear, lit)
    local Workshop, DevPortal = require("systems.Workshop"), require("tools.DevPortal")
    local w = Workshop({ difficulty = "master_trace" })
    DevPortal.prepare(w, { boss = boss, gear = gear or "kit", lit = lit or 4 })
    check(w:start_night() and w.portal ~= nil, "the portal duel opens on day " .. w.day)
    local combat = w.portal
    combat.intro, combat.boss.timer = 0, 99            -- 등장 배너 생략 · 보스가 먼저 덤비지 않게
    return w, combat
end

local function run(combat, seconds, intent)
    for _ = 1, math.floor(seconds / DT + 0.5) do
        combat:update(DT, intent or {})
    end
end

local function check_resonance(K, shots)
    local PORTAL, PortalResonance = require("data.portal_combat"), require("systems.PortalResonance")
    local SPEC = PORTAL.resonance
    local w, combat = duel("warden", "kit", 4)
    local r = combat.resonance
    combat:strike_boss(10, { source = "attack", combo = 1 })
    check(r.gauge == SPEC.gain.attack, "a basic hit fills the gauge")
    combat:strike_boss(10, { source = "attack", combo = #PORTAL.hero.melee.combo })
    check(r.gauge == SPEC.gain.attack * 2 + SPEC.gain.combo, "the third combo hit adds a bonus")
    local before = r.gauge
    combat:just_guard()
    check(r.gauge == before + SPEC.gain.just_guard and not r:ready(), "a Just Guard fills it a lot")
    combat.boss.timer = 99
    combat.boss.skill, combat.boss.buffs = nil, nil     -- 등장하자마자 쓰는 버프 스킬(피해 감소 · 방어막)이 피해 합을 바꾸지 않게
    local list = PortalResonance.volley(w, combat.hero:attack_power())
    local weapons, lit, expected = 0, 0, 0
    for index = 1, w.inventory:size("grid") do
        local item = w.inventory:get("grid", index)
        if item ~= nil and item:is_weapon() then
            weapons = weapons + 1
        end
    end
    for _, spirit in ipairs(list) do
        lit, expected = lit + (spirit.lit and 1 or 0), expected + spirit.damage
        local want = spirit.item:attack() * SPEC.share * (spirit.lit and SPEC.lit_mult or 1)
        check(math.abs(spirit.damage - want) < 1e-6, "spirit damage = weapon attack x share (x lit mult)")
    end
    check(#list == math.min(weapons, SPEC.max_spirits) and lit == w.master_trace:lit_count() and lit == 4, "one spirit per showcase weapon, lit sockets glow")
    r.gauge = SPEC.full
    local hp = combat.boss.hp
    run(combat, DT, { ultimate = true })
    check(r.freeze > 0 and #r.spirits == #list and r.fired == 1 and r.gauge == 0, "F fires: freeze + spirits rise")
    check(combat.style.score >= PORTAL.style.gain.resonance, "firing the ultimate raises the style score")
    run(combat, SPEC.freeze * 0.5)
    check(combat.boss.hp == hp and combat.time < 0.05, "the freeze holds the duel still")
    run(combat, SPEC.freeze + SPEC.rise + SPEC.spacing * 3 + SPEC.travel * 0.4)
    local hero, arena = combat.hero, require("ui.PortalArenaView")()
    local hud = require("ui.PortalHudView")(combat, w)
    K.render("smoke_portal_resonance.png", shots, function() arena:draw(combat, w, 1.0); hud:draw(1.0) end)
    run(combat, SPEC.spacing * #list + SPEC.travel + 0.2)
    check(#r.spirits == 0 and hp - combat.boss.hp >= expected - 1e-6, "every spirit hits the boss (crits only add)")
    hud:destroy()
    w:destroy()
    local bare, bare_combat = duel("warden", "none")
    local fallback = PortalResonance.volley(bare, bare_combat.hero:attack_power())
    check(#fallback == SPEC.fallback.count and fallback[1].fallback and fallback[1].damage == bare_combat.hero:attack_power() * SPEC.fallback.mult,
        "empty showcase: three spirit hammers from the hero's attack")
    bare_combat.resonance.gauge = SPEC.full
    local bare_hp = bare_combat.boss.hp
    run(bare_combat, SPEC.freeze + SPEC.rise + SPEC.spacing * 3 + SPEC.travel + 0.3, { ultimate = true })
    check(bare_combat.boss.hp < bare_hp, "the fallback volley still lands (no soft lock)")
    bare:destroy()
    local m, master = duel("master", "kit", 4)
    master.boss:take_damage(master.boss.max_hp * 0.55, {})
    check(master.boss.aegis ~= nil, "the master raises the rift aegis below half")
    master.resonance.gauge = SPEC.full
    local count = #PortalResonance.volley(m, master.hero:attack_power())
    run(master, SPEC.freeze + SPEC.rise + SPEC.spacing * count + SPEC.travel + 0.3, { ultimate = true })
    check(master.boss.aegis == nil or master.boss.aegis.gauge >= math.min(0.99, SPEC.aegis_gauge * count) - 1e-6,
        "each spirit cracks the aegis")
    m:destroy()
end

local function check_parry(K, shots)
    local PORTAL, Camera = require("data.portal_combat"), require("ui.PortalCamera")
    local w, combat = duel("warden")
    local camera = Camera()
    local EventBus = require("core.EventBus")
    local events = {}
    for _, name in ipairs({ "portal:reflected", "portal:parry_hit" }) do
        EventBus.subscribe(name, function() events[name] = (events[name] or 0) + 1 end, { owner = events })
    end
    local hero, boss = combat.hero, combat.boss
    boss.x, boss.y = hero.x + 320, hero.y
    run(combat, DT, { block = true })
    combat.hazards[#combat.hazards + 1] = { kind = "bullet", x = hero.x + 46, y = hero.y, vx = -330, vy = 0, r = 14, damage = 13,
        life = 3, warn = 0, t = 0, reflectable = true }
    local hp, gauge = boss.hp, combat.resonance.gauge
    run(combat, 0.1, { block = true })
    local bullet = combat.hazards[#combat.hazards]
    check(events["portal:reflected"] == 1 and bullet.reflected and bullet.vx > 0, "a Just Guard turns the bullet back toward the boss")
    check(camera:is_slow() and camera:time_scale() == PORTAL.feel.just_slow.scale, "slow motion right after the Just Guard")
    camera:update(0.1)
    check(camera:zoom() > 1.03, "the camera zooms in")
    K.render("smoke_portal_parry.png", shots, function()
        camera:push(); require("ui.PortalArenaView")():draw(combat, w, 1.0); camera:pop()
    end)
    camera:update(PORTAL.feel.just_slow.real)
    check(not camera:is_slow() and camera:time_scale() == 1, "slow motion ends")
    camera:update(1)
    check(camera:zoom() == 1, "the zoom returns to 1")
    run(combat, 1.2)
    check(events["portal:parry_hit"] == 1 and boss.hp < hp and boss.stagger >= 0
        and combat.resonance.gauge >= gauge + PORTAL.resonance.gain.just_guard + PORTAL.resonance.gain.reflect - 1e-6,
        "the reflected bullet hits the boss (damage · stagger · resonance)")
    check(combat.stats.parries == 1, "the parry is counted")
    EventBus.unsubscribe_owner(events)
    camera:destroy()
    w:destroy()
end

local function check_style(K, shots)
    local PORTAL, PortalStyle, Progress = require("data.portal_combat"), require("systems.PortalStyle"), require("systems.Progress")
    local style, seen = PortalStyle(), { D = true }
    for _ = 1, 200 do
        style:on_strike("attack", 3)
        seen[style:rank()] = true
    end
    check(seen.C and seen.B and seen.A and seen.S and style:rank() == "S", "combos climb D → C → B → A → S")
    style:on_hurt(1, 100)
    check(style:rank() == "A", "a hit drops one rank")
    style:on_hurt(30, 100)
    check(style:rank() == "C", "a heavy hit drops two ranks")
    style:update(PORTAL.style.decay.after + 30)
    check(style:rank() == "D", "idling decays the rank")
    local w, combat = duel("warden")
    combat.style.score = PORTAL.style.max
    combat.style:add("attack")
    local hud = require("ui.PortalHudView")(combat, w)
    K.render("smoke_portal_style.png", shots, function() require("ui.PortalArenaView")():draw(combat, w, 1.0); hud:draw(1.0) end)
    hud:destroy()
    combat.boss.hp = 1
    combat:strike_boss(50, { source = "attack" })
    run(combat, DT)
    check(combat.outcome == "won" and combat.style.final == "S", "the rank freezes at the moment the boss falls")
    local stones = w.tempering_stones
    local rewards = require("systems.PortalExpedition").finish(w)
    local spec = PORTAL.bosses.warden.reward
    check(rewards.grade == "S" and rewards.stones == math.floor(spec.stones * 1.6 + 0.5) and rewards.gold == math.floor(spec.gold * 1.6 * w:gold_growth() + 0.5)
        and w.tempering_stones >= stones + rewards.stones, "an S rank multiplies the rewards by 1.6 (gold x the 10-day step)")
    local result = { outcome = "won", rewards = rewards, final = false, timer = 2, lit = 0, time = 21, hp = 0.8, grade = "S", best_new = true }
    local data = K.render("smoke_portal_result_stamp.png", shots, function() require("ui.PortalResultView").draw(result, 1.0) end)
    local s = require("data.layout").portal.stamp
    check(K.any_pixel(data, s.x + s.radius * 0.85, s.y, 6, function(r, g, b) return r > 0.4 and g < 0.3 and b < 0.3 end), "the red wax stamp is drawn")
    w:destroy()
    Progress.use_memory_only()
    check(Progress.best_style("warden") == nil and Progress.record_style("warden", "B") and Progress.record_style("warden", "A")
        and not Progress.record_style("warden", "C") and Progress.best_style("warden") == "A", "the best rank only goes up")
    local text = Progress.export()
    check(text:find("portal_style=warden:A", 1, true) ~= nil, "progress.txt keeps the best rank")
    Progress.use_memory_only()
    Progress.import(text)
    check(Progress.best_style("warden") == "A" and Progress.best_style("master") == nil, "the best rank restores")
    Progress.import("tutorial_done=1\ncleared=apprentice\nplayer_name=\nmedals=\n")
    check(Progress.tutorial_done() and Progress.is_cleared("apprentice") and Progress.best_style("warden") == nil,
        "an older progress.txt (no portal_style) still loads")
    Progress.use_memory_only()
end

function SmokePortalClimax.run(log, shots)
    local K = require("tools.SmokeTraceBattle").kit
    check_resonance(K, shots)
    check_parry(K, shots)
    check_style(K, shots)
    log("portal climax ok (resonance gauge · F volley = showcase weapons · lit sockets · fallback hammers · aegis crack · "
        .. "Just Guard slow-mo + zoom · parry reflect · style D→S · hurt drops · decay · S reward x1.6 · stamp · best rank in progress.txt)")
end

return SmokePortalClimax

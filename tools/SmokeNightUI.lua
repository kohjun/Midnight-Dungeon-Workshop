-- tools/SmokeNightUI.lua
-- 밤 화면 등급 윤곽선 · 중간급 연출 · 배속 [x1 | x2 | x3] · 새벽 웨이브 막대 오프스크린 검사 (SmokeTest 가 SmokeLaneHero 다음에 실행 —
-- SmokeTraceBattle 의 kit 로 그린다):
--   ① 윤곽선(ui/OutlineShader): 일반 = 없음(원화의 먹선 그대로) · 중간급 = 진홍-주황 2px · 보스급 = 심연 자홍 2~3px 맥동 —
--      밤 레인에 공성병 · 문지기 골렘 · 고블린을 세워 그리면 공성병 둘레에 주황 · 골렘 둘레에 자홍 픽셀, 포탈 결투장의 수문장 ·
--      스승(ui/PortalFigures)도 자홍 (원화가 없으면 도형 폴백에도 같은 윤곽선)
--   ② 툴팁: 중간급 등급 줄 · 역할 특성 줄(채워진 자리표시자) · 포격 충전 % · 경직 상태
--   ③ 배속: 세 칸이 레인 오른쪽 위에 나란히 · 칸을 누르면 그 배속 · Tab 은 x1 → x2 → x3 → x1 · 지금 칸은 황금 테두리
--   ④ 새벽 막대(ui/DawnBar): 방벽 오른쪽 ~ 배속 칸 왼쪽 · 웨이브 눈금 = 2~4단 시작 · 왼쪽(지난 밤)은 남보라, 오른쪽 끝 해는 호박빛
--   (--shots: smoke_night_roles.png · smoke_speed_dawn.png · smoke_portal_outline.png)

local SmokeNightUI = {}

local function kit()
    return require("tools.SmokeTraceBattle").kit
end

local function check(condition, message)
    if not condition then
        error("SmokeNightUI: " .. message, 2)
    end
end

local function orange(r, g, b)
    return r > 0.78 and g > 0.28 and g < 0.58 and b < 0.32
end

local function magenta(r, g, b)
    return r > 0.6 and g < 0.42 and b > 0.78
end

local function gold(r, g, b)
    return r > 0.8 and g > 0.6 and b < 0.45 and r > b * 2
end

-- (x, y) 둘레 정사각형 안 test 를 만족하는 픽셀 수
local function count(data, x, y, radius, test)
    local n = 0
    for py = math.floor(y - radius), math.ceil(y + radius) do
        for px = math.floor(x - radius), math.ceil(x + radius) do
            if px >= 0 and py >= 0 and px < data:getWidth() and py < data:getHeight() and test(data:getPixel(px, py)) then
                n = n + 1
            end
        end
    end
    return n
end

local function place(combat, id, x, y)
    local LAYOUT = require("data.layout")
    local monster = require("entities.Monster")(id, x, y, 1, 0, 1, LAYOUT.night.field_scale)
    combat.monsters[#combat.monsters + 1] = monster
    return monster
end

local function check_depth()
    local depth, tip = require("ui.LaneDepth"), require("ui.MonsterTooltip")
    local combat = { monsters = {} }
    local front = place(combat, "goblin", 760, 451)
    local back = place(combat, "goblin", 760, 450)
    depth.update(combat.monsters, 0.2)
    local shift = depth.offset(front)
    check(shift > 0 and shift < front.radius and depth.offset(back) < 0, "crowded actors separate within their contact radii")
    local hero = { feet = function() return 760, (depth.feet(front) + depth.feet(back)) * 0.5, 132 end }
    local order = depth.order(combat.monsters, {}, hero)
    check(order[1].index == 2 and order[2].index == 3 and order[3].index == 1, "feet sort the hero between two monsters")
    check(front.y == 451 and back.y == 450 and combat.monsters[1] == front, "visual sorting preserves targeting order and coordinates")
    check(tip.hovered(combat, back.x, back.y + depth.offset(back)) == back, "hover tests the visible sprite")
    check(depth.shot_y({ target = front, x = front.x, y = front.y }) == front.y + shift, "a shot meets its visible target")
    back.x = 940
    depth.update(combat.monsters, 0.03)
    check(depth.offset(front) > 0 and depth.offset(front) < shift, "the offset eases away after passing")
end

local function check_styles()
    local OutlineShader = require("ui.OutlineShader")
    local mid, a, b = OutlineShader.style("mid", 0), OutlineShader.style("boss", 0.1), OutlineShader.style("boss", 0.6)
    check(OutlineShader.style(nil, 0) == nil and mid.width == 2 and orange(mid.color[1], mid.color[2], mid.color[3]),
        "normal monsters keep their ink lines; mid-tier = 2px orange")
    check(magenta(a.color[1], a.color[2], a.color[3]) and a.width >= 2 and a.width <= 3 and b.width >= 2 and b.width <= 3
        and math.abs(a.width - b.width) > 0.05, "boss tier = 2~3px magenta, pulsing")
end

local function check_lane(w, ui, shots)
    local MonsterTooltip, I18n, LAYOUT = require("ui.MonsterTooltip"), require("systems.I18n"), require("data.layout")
    local combat = w.combat
    combat.monsters = {}
    local y = LAYOUT.night.field.y + LAYOUT.night.field.h * 0.55
    local tank = place(combat, "mid_tank", 820, y)
    local golem = place(combat, "gatekeeper_golem", 1060, y - 30)
    local goblin = place(combat, "goblin", 680, y)
    local gunner = place(combat, "mid_artillery", 950, y - 60)
    gunner.anchored, gunner.speed = true, 0
    gunner.role_state = { phase = "charge", timer = 1, charge = 0.6, stop_x = gunner.x }
    combat.roles.bolts = { { x = 760, y = y - 70, monster = gunner, damage = 2, speed = 300, radius = 11, age = 0.3 } }
    for _, monster in ipairs(combat.monsters) do
        monster.speed = 0
    end
    local data = kit().render("smoke_night_roles.png", shots, function()
        require("ui.NightLayoutView").draw(w, ui.input, 4.0, { attacks = ui.attacks, motion = ui.motion })
        MonsterTooltip.draw(gunner, 960, 380)
    end)
    local r = LAYOUT.night.sprite_scale
    check(count(data, tank.x, tank.y, tank.radius * r * 1.6, orange) >= 20, "the crusher has an orange mid-tier outline")
    check(count(data, golem.x, golem.y, golem.radius * r * 1.6, magenta) >= 20, "the golem has a magenta boss outline")
    check(MonsterTooltip.tier(tank) == "mid" and MonsterTooltip.tier(golem) == "boss" and MonsterTooltip.tier(goblin) == "normal",
        "tooltip tiers: mid-tier / boss / normal")
    local has_trait = false
    for _, line in ipairs(MonsterTooltip.traits(tank)) do
        has_trait = has_trait or (line:find("%", 1, true) ~= nil and not line:find("{", 1, true))
    end
    check(has_trait, "the crusher lists its stagger resistance trait")
    local status_text = {}
    for _, status in ipairs(MonsterTooltip.statuses(gunner)) do
        status_text[#status_text + 1] = status[1]
    end
    check(table.concat(status_text, "|"):find(I18n.t("monster_tip.charging", { pct = 60 }), 1, true) ~= nil,
        "a charging bombardier shows its charge %")
    gunner.role_state, gunner.stagger_time = nil, 0.3
    local staggered = false
    for _, status in ipairs(MonsterTooltip.statuses(gunner)) do
        staggered = staggered or status[1] == I18n.t("monster_tip.staggered")
    end
    check(staggered, "a staggered monster shows the stagger status")
    combat.monsters, combat.roles.bolts = {}, {}
end

-- 날마다 강해지는 마물: 위협이 찬 고블린은 발밑 붉은 기운 · 붉은 색조 · 툴팁 위협도 줄 · 새벽 막대 "위협도 N%" (systems/WaveCrowd.threat)
local function check_threat(w, ui, shots)
    local MonsterTooltip, I18n, LAYOUT = require("ui.MonsterTooltip"), require("systems.I18n"), require("data.layout")
    local combat = w.combat
    combat.monsters = {}
    local y = LAYOUT.night.field.y + LAYOUT.night.field.h * 0.55
    local plain, grown = place(combat, "goblin", 760, y), place(combat, "goblin", 1000, y)
    grown.threat, grown.threat_percent = 1, 380
    for _, monster in ipairs(combat.monsters) do
        monster.speed = 0
    end
    local data = kit().render("smoke_night_threat.png", shots, function()
        require("ui.NightLayoutView").draw(w, ui.input, 4.0, { attacks = ui.attacks, motion = ui.motion })
    end)
    local red = function(r, g, b) return r > 0.35 and r > g * 1.8 and r > b * 1.8 end
    local foot = plain.radius * LAYOUT.night.sprite_scale
    check(count(data, grown.x, grown.y + foot, foot * 1.2, red) > count(data, plain.x, plain.y + foot, foot * 1.2, red) + 10,
        "a high-threat monster glows red at its feet")
    check(MonsterTooltip.traits(grown)[1] == I18n.t("monster_tip.trait_threat", { percent = 380 })
        and MonsterTooltip.traits(plain)[1] ~= MonsterTooltip.traits(grown)[1], "the tooltip names the threat only when it has grown")
    check(combat.threat ~= nil and combat.threat.percent >= 100, "the night carries its threat (dawn bar label)")
    combat.monsters = {}
end

local function check_portal(shots)
    local PortalFigures, PortalBoss = require("ui.PortalFigures"), require("systems.PortalBoss")
    for _, id in ipairs({ "warden", "master" }) do
        local boss = PortalBoss({ hp_mult = 1 }, id)
        boss.x, boss.y = 640, 560
        local data = kit().render(id == "master" and "smoke_portal_outline.png" or nil, shots, function()
            PortalFigures.boss(boss, 1.0, 0)
        end)
        check(count(data, 640, 560 - boss.height * 0.5, boss.height * 0.6, magenta) >= 30, id .. " has a magenta boss outline")
    end
end

local function check_speed_and_dawn(w, ui, shots)
    local Settings, LAYOUT, DawnBar = require("systems.Settings"), require("data.layout"), require("ui.DawnBar")
    local SpeedToggle = require("ui.SpeedToggle")
    local group = LAYOUT.buttons.speed
    for i = 1, 2 do
        local r = SpeedToggle.segment_rect(i)
        check(r.y == group.y and r.x == group.x + (i - 1) * r.w and r.x + r.w <= LAYOUT.night.lane.x + LAYOUT.night.lane.w,
            "speed segment " .. i .. " sits in the lane's top-right group")
    end
    for _, i in ipairs({ 2, 1, 2 }) do
        local r = SpeedToggle.segment_rect(i)
        ui.input:mousemoved(r.x + r.w / 2, r.y + r.h / 2)
        ui.input:update(1 / 60)
        ui.input:mousepressed(r.x + r.w / 2, r.y + r.h / 2, 1)
        ui.input:mousereleased(r.x + r.w / 2, r.y + r.h / 2, 1)
        check(Settings.get("night_speed") == i, "clicking x" .. i .. " sets the night speed")
    end
    ui.input:keypressed("tab")
    check(Settings.get("night_speed") == 1, "Tab cycles x2 -> x1")
    ui.input:keypressed("tab")
    check(Settings.get("night_speed") == 2, "Tab cycles x1 -> x2")
    Settings.set("night_speed", 2)
    local combat = w.combat
    combat.elapsed = combat.duration * 0.6
    local x, y, bw, bh = DawnBar.rect()
    check(x > LAYOUT.night.wall.x + LAYOUT.night.wall.w and x + bw < group.x, "the dawn bar sits between the wall and the speed group")
    check(#combat.wave_marks == #require("data.waves").phases - 1, "the dawn bar has one mark per later wave")
    local data = kit().render("smoke_speed_dawn.png", shots, function()
        require("ui.NightLayoutView").draw(w, ui.input, 4.0, { attacks = ui.attacks, motion = ui.motion })
    end)
    local active = SpeedToggle.segment_rect(2)
    check(count(data, active.x + active.w / 2, active.y + 1.5, 4, gold) >= 3, "the active x2 segment has a gold border")
    local r1, g1, b1 = data:getPixel(math.floor(x + 6), math.floor(y + bh / 2))
    check(b1 > r1 and b1 > 0.25, "the elapsed night end of the bar is indigo/violet")
    check(count(data, x + bw + 17, y + bh / 2, 9, function(r, g, b) return r > 0.85 and g > 0.55 and b < 0.55 end) >= 4,
        "the dawn sun glows amber at the right end")
    Settings.set("night_speed", 1)
end

local function check_arrival(w, ui, shots)
    local weather, arrival = require("ui.LaneWeather"), require("ui.LaneArrival")
    local settings, bus = require("systems.Settings"), require("core.EventBus")
    local combat, original = w.combat, settings.get("shake")
    local boss = place(w.combat, "gatekeeper_golem", 1160, 465)
    bus.emit("combat:boss_arrived", { monster = boss, x = boss.x, y = boss.y })
    combat:_remove_dead()
    check(arrival.sample(combat, 5).push == 0, "camera survives the frame's monster cleanup")
    settings.set("shake", 1)
    local full = arrival.sample(combat, 5.34).push
    check(full > 0 and arrival.sample({}, 5.34) == nil, "the zoom belongs to this combat")
    kit().render("smoke_boss_arrival.png", shots, function()
        require("ui.NightLayoutView").draw(w, ui.input, 5.34, { attacks = ui.attacks, motion = ui.motion })
    end)
    check(require("ui.MonsterTooltip").hovered(w.combat, 1160, 465) == boss, "the boss is still under the pointer")
    settings.set("shake", 0.5)
    check(arrival.sample(combat, 5.34).push == full * 0.5, "half motion halves the zoom")
    settings.set("shake", 0)
    check(arrival.sample(combat, 5.34).push == 0, "camera motion can be disabled")
    settings.set("shake", original)
    check(arrival.sample(combat, 6.4) == nil, "the portal camera returns to the lane")
    local winter = 3 * require("data.calendar").season_days + 1
    check(weather.kind(winter, { seasons = true }) == "snow", "the seasonal contract has winter snow")
    local kinds = {}
    for _, day in ipairs({ 1, 2, 3, 7 }) do
        kinds[weather.kind(day)] = true
        kit().render(nil, false, function() weather.draw({ day = day }, 1.2) end)
    end
    check(kinds.rain and kinds.fog and kinds.fireflies and kinds.snow, "ordinary nights vary without rolling battle RNG")
end

function SmokeNightUI.run(log, shots)
    check_depth()
    check_styles()
    local w = require("systems.Workshop")({ difficulty = "broker" })
    w.max_hp, w.hp = 100000, 100000
    require("ui.Slots").set_mode_provider(function() return "night" end)
    check(w:start_night(), "the night should start")
    local ui = kit().attach_ui(w)
    ui.step(0.5)
    check_lane(w, ui, shots)
    check_threat(w, ui, shots)
    check_speed_and_dawn(w, ui, shots)
    check_arrival(w, ui, shots)
    ui.destroy()
    w:destroy()
    require("ui.Slots").set_mode_provider(nil)
    check_portal(shots)
    log("night UI ok (tier outlines: none / mid orange / boss magenta pulsing on the lane and in the portal arena, mid-tier "
        .. "tooltip tier/traits/charge/stagger, x1/x2/x3 segments by click and Tab with a gold active border, dawn bar between the "
        .. "wall and the speed group with wave marks, indigo night and amber sun; daily threat glow, tooltip and dawn-bar label)")
end

return SmokeNightUI

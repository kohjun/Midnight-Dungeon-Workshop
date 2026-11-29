-- tools/SmokeProgression.lua
-- 1 · 2 · 3일차 점진적 해금 · 작업대 우클릭 빠른 배치 · 감정 가속 / 자동 판별 보조 노드 (강화 돌파 각성은 tools/SmokeAwaken):
--   ① 해금: 1일차 낮엔 핵심 루프만([길드] · [의뢰] · [공방 개조] 버튼 잠김 · 장비창 잠김 · 방어구 손님 없음 · 장비창으로 옮기기 거절 ·
--      UV · 정화수 하한 15%) → 1일차 밤 과부하 레버(안내 카드) → 2일차 아침 길드 · 의뢰(엘리나 안내) → 3일차 아침 장비창 · 개조 ·
--      방어구 손님(엘리나 안내), 저장 왕복(해금 상태 그대로) · 버전 8 저장 = 모두 열림 · 숙련자 런(모두 열림 · 안내 없음),
--      계약서 [1일차부터 모든 기능 열기] 토글(F7 · 클리어한 프로필은 기본 켜짐 · 튜토리얼 토글과 함께 켜지지 않음)
--   ② 작업대 우클릭: 무기 · 유물 → 진열장 첫 빈칸 → 가득하면 거치대 / 방어구 → 빈 부위 → 입고 있으면 거치대 / 갈 곳이 없으면 거절
--   ③ 감정 가속(렌즈 반경 x1.45 · 세척 x2.6) · 자동 판별 보조(1단계 1.6초 뒤 결함 표식 · 2단계 0.6초 뒤 + 위조 인장)
-- --shots: smoke_unlock_overclock.png · smoke_unlock_guild.png · smoke_unlock_workshop.png · smoke_quick_place.png · smoke_flaw_hint.png

local SmokeProgression = {}

local K = nil

local function check(cond, label)
    if not cond then
        error("SmokeProgression: " .. label, 2)
    end
end

local function ready(id, grade, level)
    return require("systems.ItemFactory").make_ready(id, grade or "rare", level or 0)
end

local function notice_shot(w, name, shots)
    local UnlockNotice = require("ui.UnlockNotice")
    local view = UnlockNotice.open(w)
    view:update(2.5, 0, 0)
    local data = K.render(name, shots, function() view:draw() end)
    local r = view:confirm_rect()
    check(K.any_pixel(data, r.x + r.w / 2, r.y + r.h / 2, 20, function(red, g) return red + g > 0.9 end), name .. ": confirm drawn")
    view:keypressed("return")
    check(view.closed, name .. ": Enter closes the notice")
end

local function check_unlock(shots)
    local Workshop, RunSave, EventBus = require("systems.Workshop"), require("systems.RunSave"), require("core.EventBus")
    local UnlockNotice = require("ui.UnlockNotice")
    local w = Workshop({ difficulty = "apprentice", progressive = true })
    w:begin()
    local ui = K.attach_ui(w)
    check(w.unlock.progressive and not w.unlock:is_open("guild") and not w.unlock:is_open("quests") and not w:gear_open()
        and not w.unlock:is_open("upgrades") and not w.unlock:is_open("overclock"), "day 1 morning: only the core loop is open")
    for id, day in pairs({ guild = 2, quests = 2, upgrades = 3 }) do
        local button = ui.input:button(id)
        local message = button._opts.disabled_message()
        check(not button:is_enabled() and message:find(tostring(day), 1, true) ~= nil, "day 1: [" .. id .. "] is locked until day " .. day)
    end
    check(w:customer_rules().no_armor, "no armor guests while the hero's gear is locked")
    w.supplies:spend("uv", 500)
    w.supplies:spend("water", 500)
    check(w.supplies.uv == 15 and w.supplies.water == 15, "day 1: UV and water never drop below the floor while the shop is shut")
    local sword = ready("flame_sword")
    w.inventory:place(sword, "storage", 1)
    check(not w:move_item("storage", 1, "hero", 1) and w.inventory:locate(sword) == "storage", "the locked hero slots refuse a weapon")
    check(w:quick_move("storage", 1) and w.inventory:locate(sword) == "grid", "right-click with locked gear sends the weapon to the showcase")
    w:set_overclock(true)
    check(not w.combat.overclock and w.unlock:pending_notice() == nil, "no lever by day")
    check(w:start_night() and w.unlock:is_open("overclock") and w.unlock:pending_notice().id == "overclock",
        "day 1 night: the overclock lever opens with a short notice")
    check(UnlockNotice.wants(w), "the night-1 lever card wants to open (no tutorial)")
    notice_shot(w, "smoke_unlock_overclock.png", shots)
    w:set_overclock(true)
    check(w.combat.overclock, "the lever works on the first night")
    w.combat:end_night()
    for day = 2, 3 do
        w.day, w.phase = day, "day"
        EventBus.emit("phase:day_started", { day = day, income = 0 })
        local notice = w.unlock:pending_notice()
        check(notice ~= nil and notice.clerk and UnlockNotice.wants(w), "day " .. day .. " morning: Elina's unlock notice waits")
        if day == 2 then
            check(w.unlock:is_open("guild") and w.unlock:is_open("quests") and not w:gear_open() and ui.input:button("guild"):is_enabled(),
                "day 2 morning: guild + request board open, gear still locked")
            local data = RunSave.snapshot(w)
            local back = RunSave.resume(RunSave.deserialize(RunSave.serialize(data)), Workshop)
            check(back.unlock.progressive and back.unlock:is_open("guild") and not back:gear_open() and back.unlock:pending_notice().id == "guild",
                "save round trip keeps the unlock state")
            back:destroy()
            data.version, data.saved_version = 8, 8
            local old = Workshop({ difficulty = "apprentice" })
            RunSave.restore(old, data)
            check(not old.unlock.progressive and old:gear_open() and old.unlock:pending_notice() == nil, "a version-8 save opens everything")
            old:destroy()
            notice_shot(w, "smoke_unlock_guild.png", shots)
        else
            check(w:gear_open() and w.unlock:is_open("upgrades") and not w:customer_rules().no_armor, "day 3: gear · upgrades · armor guests")
            notice_shot(w, "smoke_unlock_workshop.png", shots)
        end
    end
    check(w.unlock:pending_notice() == nil and w.unlock:supply_floor() == 0, "all notices seen; no supply floor once the shop opens")
    ui.destroy()
    w:destroy()
    local veteran = Workshop({ difficulty = "broker" })
    check(not veteran.unlock.progressive and veteran:gear_open() and veteran.unlock:is_open("overclock")
        and veteran.unlock:pending_notice() == nil, "an everything-open run has no locks and no notices")
    veteran:destroy()
end

local function check_contract_toggle()
    local Progress = require("systems.Progress")
    Progress.use_memory_only()
    local DifficultyState = require("states.DifficultyState")
    local fresh = DifficultyState()
    fresh:enter()
    check(not fresh:is_open_all_on() and not fresh:is_replay_on(), "fresh profile: everything-open toggle starts OFF")
    fresh:keypressed("f7")
    check(fresh:is_open_all_on(), "F7 turns it on")
    fresh:keypressed("f6")
    check(fresh:is_replay_on() and not fresh:is_open_all_on(), "the tutorial toggle turns everything-open off (they never stack)")
    fresh:exit()
    Progress.mark_cleared("apprentice")
    local veteran = DifficultyState()
    veteran:enter()
    check(veteran:is_open_all_on(), "a profile that cleared a contract starts with everything-open ON")
    veteran:exit()
    Progress.use_memory_only()
end

local function check_quick_place(shots)
    local Workshop, EventBus = require("systems.Workshop"), require("core.EventBus")
    local w = Workshop({ difficulty = "broker" })
    local ui = K.attach_ui(w)
    require("ui.Slots").set_mode_provider(function() return "day" end)
    local function bench(id, grade)
        local item = ready(id, grade)
        w.inventory:place(item, "bench", 1)
        return item
    end
    local sword = bench("flame_sword")
    local x, y, bw, bh = require("ui.Slots").rect("bench", 1)
    ui.input:mousepressed(x + bw / 2, y + bh / 2, 2)
    check(w.inventory:locate(sword) == "grid" and w.free_grid_cell ~= nil, "right-click on the bench: weapon → first free showcase cell")
    while w:free_grid_cell() ~= nil do
        w.inventory:place(ready("mana_crystal"), "grid", w:free_grid_cell())
    end
    local orb = bench("lightning_orb")
    check(w:quick_move("bench", 1) and w.inventory:locate(orb) == "storage", "showcase full: the weapon goes to the spare rack")
    local helm = bench("kettle_helm")
    check(w:quick_move("bench", 1) and w.inventory:locate(helm) == "hero", "armor → the hero's empty slot")
    local helm2 = bench("guild_sallet")
    check(w:quick_move("bench", 1) and w.inventory:locate(helm2) == "storage" and w.inventory:locate(helm) == "hero",
        "armor while the slot is worn → spare rack (no swap)")
    w.inventory:place(ready("storm_rod"), "storage", w.inventory:find_empty("storage"))
    local spare = bench("hex_scythe")
    local rejected = false
    EventBus.subscribe("equip:rejected", function() rejected = true end, { owner = check })
    check(not w:quick_move("bench", 1) and rejected and w.inventory:locate(spare) == "bench", "nowhere to go: refused, stays on the bench")
    EventBus.unsubscribe_owner(check)
    K.render("smoke_quick_place.png", shots, function() require("ui.DayLayoutView").draw(w, ui.input, 1.0) end)
    ui.destroy()
    w:destroy()
end

local function check_appraisal_nodes(shots)
    local Workshop, Appraisal, FlawHint = require("systems.Workshop"), require("systems.Appraisal"), require("ui.FlawHint")
    local BALANCE, UPGRADES = require("data.balance"), require("data.upgrades")
    local w = Workshop({ difficulty = "broker" })
    w.gold = 1e6
    local base = w.appraisal:lens_radius()
    local function max_out(id, cap)
        while w.upgrades:next_level(id) ~= nil and (cap == nil or w.upgrades:rank(id) < cap) do
            check(w.upgrades:buy(id), "buy " .. id)
        end
    end
    max_out("foundation")
    max_out("lens_tune")
    max_out("precision", 1)                  -- 1단계 (2단계부터는 결함을 자동으로 드러내 표식이 필요 없다)
    max_out("swift_appraisal")
    local precision_bonus = UPGRADES.nodes.precision.levels[1].radius_bonus
    local swift = UPGRADES.nodes.swift_appraisal.levels[#UPGRADES.nodes.swift_appraisal.levels]
    check(math.abs(w.appraisal:lens_radius() - (BALANCE.appraisal.scan_radius + precision_bonus) * swift.scan_mult) < 1e-6
        and base < w.appraisal:lens_radius(), "swift appraisal 3: lens radius x" .. swift.scan_mult)
    local dirty = ready("flame_sword")
    dirty.contamination, dirty.cleaned = 100, false
    w.inventory:place(dirty, "bench", 1)
    local cx, cy = Appraisal.bench_geometry()
    w.appraisal:scrub(cx, cy, 10)
    check(math.abs((100 - dirty.contamination) - 10 * BALANCE.appraisal.scrub_per_pixel * swift.scrub_mult) < 1e-6,
        "swift appraisal 3: scrubbing x" .. swift.scrub_mult)
    w.inventory:remove(dirty)
    local hint = FlawHint()
    local guest = require("entities.Item")("flame_sword", { grade = "common", claimed_grade = "rare", flaw = "curse",
        flaw_mark = { x = 0.2, y = -0.2 }, contamination = 40 })
    w.appraisal:present_customer(guest)
    hint:update(5)
    check(hint:active(w) == nil, "no hint without keen insight")
    max_out("keen_insight", 1)
    hint.t = UPGRADES.hint.delays[1] - 0.1
    check(hint:active(w) == nil, "level 1: no mark before the delay")
    hint:update(0.2)
    check(hint:active(w) == 1, "level 1: the flaw mark shows after the delay")
    max_out("keen_insight")
    hint.t = UPGRADES.hint.delays[2] + 0.6
    local data = K.render("smoke_flaw_hint.png", shots, function() hint:draw(w, 1.0) end)
    local size = require("data.layout").day.bench_slot.item_size
    check(hint:active(w) == 2 and K.any_pixel(data, cx + 0.2 * size, cy - 0.2 * size, 20, function(r, _, b) return r + b > 0.25 end)
        and K.any_pixel(data, cx - 0.44 * size, cy - 0.44 * size, 14, function(r, _, b) return r + b > 0.25 end),
        "level 2: flaw ring + forgery seal are drawn")
    hint:destroy()
    w:destroy()
end

function SmokeProgression.run(log, shots)
    K = require("tools.SmokeTraceBattle").kit
    check_unlock(shots)
    check_contract_toggle()
    check_quick_place(shots)
    check_appraisal_nodes(shots)
    log("progression ok (day 1 core loop · night-1 lever card · day 2 guild/requests · day 3 gear/upgrades/armor · supply floor · "
        .. "save round trip · v8 = all open · contract F7 toggle · bench right-click routing · swift appraisal · keen insight marks)")
end

return SmokeProgression

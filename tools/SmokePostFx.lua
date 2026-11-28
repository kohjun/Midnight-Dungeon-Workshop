-- tools/SmokePostFx.lua
-- 화면 후처리(lib/moonshine · systems/PostFx · ui/PostFx) 검사 (SmokeTest 가 SmokePolishPanel 다음에 실행):
--   ① 초기화: 체인이 창 크기로 만들어지고 효과 4종(glow → chromasep → colorgradesimple → vignette)이 lib/moonshine 에서 읽힌다 ·
--      render 는 한 프레임에 한 번 · 평소엔 색수차 패스가 꺼져 있다 · 비네트가 모서리를 누르고 색보정이 푸른빛을 낮춘다 · 글로우가 흰 면을 번지게
--   ② 폴백: 마스터 OFF · 효과 전부 OFF · 강제 실패(force_failure) = render 를 그대로 (원본과 같은 픽셀) → 실패를 풀면 다시 체인
--   ③ resize: 같은 크기는 그대로 · 새 크기로 다시 만듦 · 0 / nil 무시 · StateManager 의 resize 훅이 체인 크기를 바꾼다
--   ④ 패링 색수차: trigger_chroma → 피크 반경 · 더 약한 강타는 덮지 않음 · 그리면 chromasep 패스가 켜지고 가장자리 색이 갈린다 →
--      decay_sec 뒤 반경 0 · 다음 프레임에 패스가 저절로 꺼진다 · 효과 OFF 면 시작하지 않는다 · 이벤트(portal:just_guard · 내려찍기 강타 ·
--      분출은 제외 · 우두머리 방벽 강타 · 일반 마물은 제외) · 실제 포탈 결투의 저스트 가드
--   ⑤ --tune: 스키마 경로가 모두 풀리고 범위 안 · set → changed → serialize → reset → apply 왕복 · [후처리] 탭(마스터 · 효과 토글 ·
--      슬라이더 끌기 · [패링 색수차 테스트] · [기본값 복원])
--   (--shots: smoke_postfx_off.png · smoke_postfx_on.png · smoke_postfx_parry.png · smoke_tune_postfx.png)

local SmokePostFx = {}

local function check(condition, message)
    if not condition then
        error("SmokePostFx: " .. message, 2)
    end
end

local LG = love.graphics
local POST = require("data.post_fx")
local PostFx, SysPostFx = require("ui.PostFx"), require("systems.PostFx")
local TuneOverrides = require("systems.TuneOverrides")
local K = require("tools.SmokeTraceBattle").kit

-- 시험 장면: 회색 바탕 + 가운데 흰 사각형 (540~740, 260~460)
local function scene(counter)
    return function()
        counter.n = counter.n + 1
        LG.clear(0.5, 0.5, 0.5, 1)
        LG.setColor(1, 1, 1, 1)
        LG.rectangle("fill", 540, 260, 200, 200)
    end
end

local function frame(render)
    return K.render(nil, false, function() PostFx.draw(render) end)
end

local function px(data, x, y)
    local s = data:getWidth() / 1280
    return data:getPixel(math.floor(x * s), math.floor(y * s))
end

local function same_pixels(a, b, points)
    for _, p in ipairs(points) do
        local r1, g1, b1 = px(a, p[1], p[2])
        local r2, g2, b2 = px(b, p[1], p[2])
        if math.abs(r1 - r2) + math.abs(g1 - g2) + math.abs(b1 - b2) > 0.01 then
            return false
        end
    end
    return true
end

local PROBES = { { 4, 4 }, { 300, 360 }, { 640, 360 }, { 536, 360 }, { 1270, 710 } }

local function check_chain()
    SysPostFx.clear()
    check(PostFx.rebuild(), "the moonshine chain builds (" .. tostring(PostFx.status().error) .. ")")
    local status, w, h = PostFx.status(), LG.getDimensions()
    check(status.ready and not status.failed and status.w == w and status.h == h, "the chain is ready at the window size")
    local moonshine = require("lib.moonshine")
    check(#POST.order == 4 and POST.order[1] == "glow" and POST.order[2] == "chromasep" and POST.order[3] == "colorgradesimple"
        and POST.order[4] == "vignette", "the pass order is glow, chromasep, colorgradesimple, vignette")
    for _, name in ipairs(POST.order) do
        check(type(moonshine.effects[name]) == "function", name .. " loads from lib/moonshine")
    end
    local counter = { n = 0 }
    local on = frame(scene(counter))
    local plain = K.render(nil, false, scene({ n = 0 }))
    status = PostFx.status()
    check(counter.n == 1, "the game renders once per frame through the chain")
    check(status.enabled.glow and status.enabled.colorgradesimple and status.enabled.vignette and not status.enabled.chromasep,
        "idle: glow, grade and vignette run, the chroma pass is off")
    local r_on, _, b_on = px(on, 4, 4)
    local r_raw = px(plain, 4, 4)
    check(r_on < r_raw - 0.02, string.format("the vignette darkens the corner (%.3f -> %.3f)", r_raw, r_on))
    local mr_on, _, mb_on = px(on, 300, 360)
    local mr_raw, _, mb_raw = px(plain, 300, 360)
    check(math.abs(mr_on - mr_raw) < 0.02 and mb_on < mb_raw - 0.02, string.format(
        "the grade cools blue, the middle keeps its red (r %.3f -> %.3f, b %.3f -> %.3f)", mr_raw, mr_on, mb_raw, mb_on))
    check(b_on <= r_on + 0.02, "the corner tint stays warm-dark")
    check(select(4, px(on, 300, 360)) > 0.99, "the frame comes out opaque (glow's additive alpha does not let the target show through)")
    local gr_on = px(on, 536, 360)
    check(gr_on > px(plain, 536, 360) + 0.05, "the glow blooms past the white edge")
    return plain
end

local function check_fallbacks(plain)
    local function raw_through(label)
        local counter = { n = 0 }
        local data = frame(scene(counter))
        check(counter.n == 1 and same_pixels(data, plain, PROBES), label .. " draws the raw frame")
    end
    TuneOverrides.set("post_fx.enabled", false)
    check(not SysPostFx.active() and not SysPostFx.trigger_chroma(), "master OFF: inactive and no chroma")
    raw_through("master OFF")
    TuneOverrides.reset("post_fx.enabled")
    for _, name in ipairs(POST.order) do
        TuneOverrides.set("post_fx." .. name .. ".enabled", false)
    end
    raw_through("every effect OFF")
    for _, name in ipairs(POST.order) do
        TuneOverrides.reset("post_fx." .. name .. ".enabled")
    end
    check(not PostFx.force_failure(true), "a forced failure does not build")
    local status = PostFx.status()
    check(status.failed and not status.ready and status.error ~= nil, "the failure is recorded")
    raw_through("a failed chain")
    check(PostFx.resize(800, 450) == false and PostFx.status().failed, "resize does not retry a failed chain")
    check(PostFx.force_failure(false) and PostFx.status().ready, "clearing the failure rebuilds the chain")
end

local function check_resize()
    local StateManager = require("core.StateManager")
    local w, h = LG.getDimensions()
    check(PostFx.resize(w, h) and PostFx.status().w == w, "the same size keeps the chain")
    check(PostFx.resize(640, 360) and PostFx.status().w == 640 and PostFx.status().h == 360, "a new size rebuilds")
    frame(scene({ n = 0 }))
    check(not PostFx.status().failed, "the rebuilt chain draws")
    check(not PostFx.resize(0, 0) and not PostFx.resize(nil, nil) and PostFx.status().w == 640, "0 / nil sizes are ignored")
    StateManager.dispatch("resize", 800, 450)
    check(PostFx.status().w == 800 and PostFx.status().h == 450, "StateManager's resize reaches the chain")
    StateManager.dispatch("resize", w, h)
    check(PostFx.status().w == w and PostFx.status().h == h and PostFx.status().ready, "back at the window size")
    frame(scene({ n = 0 }))
    check(not PostFx.status().failed, "draws after several resizes")
end

local function edge_diff(a, b)
    local total = 0
    for y = 300, 420, 6 do
        for x = 530, 552 do
            local r1, g1, b1 = px(a, x, y)
            local r2, g2, b2 = px(b, x, y)
            total = total + math.abs(r1 - r2) + math.abs(g1 - g2) + math.abs(b1 - b2)
        end
    end
    return total
end

local function boss_stub(boss)
    return { x = 570, y = 450, is_boss = function() return boss end, is_midboss = function() return false end }
end

local function check_chroma()
    local spec, EventBus = POST.chromasep, require("core.EventBus")
    SysPostFx.clear()
    check(SysPostFx.trigger_chroma(), "the parry chroma starts")
    check(math.abs(SysPostFx.chroma_radius() - spec.peak_radius) < 1e-6 and SysPostFx.chroma_active(), "it starts at the peak radius")
    check(not SysPostFx.trigger_slam(), "a weaker slam does not cut a stronger chroma")
    local peak = frame(scene({ n = 0 }))
    check(PostFx.status().enabled.chromasep, "the chromasep pass turns on while it lasts")
    SysPostFx.update(spec.decay_sec * 0.5)
    check(math.abs(SysPostFx.chroma_radius() - spec.peak_radius * 0.25) < 1e-6, "it decays with the square of the time left")
    SysPostFx.update(spec.decay_sec)
    check(SysPostFx.chroma_radius() == 0 and not SysPostFx.chroma_active(), "it reaches 0 after decay_sec")
    local after = frame(scene({ n = 0 }))
    check(not PostFx.status().enabled.chromasep, "the pass switches itself off again")
    local diff = edge_diff(peak, after)
    check(diff > 1, string.format("the colours split along the white edge (diff %.2f)", diff))
    TuneOverrides.set("post_fx.chromasep.enabled", false)
    check(not SysPostFx.trigger_chroma(), "chroma OFF: nothing starts")
    TuneOverrides.reset("post_fx.chromasep.enabled")
    EventBus.emit("portal:just_guard", { x = 400, y = 500, facing = 1, bx = 600, by = 500 })
    check(math.abs(SysPostFx.chroma_radius() - spec.peak_radius) < 1e-6, "a portal Just Guard fires the full chroma")
    SysPostFx.clear()
    EventBus.emit("portal:hazard_burst", { x = 400, y = 500, r = 80, kind = "eruption" })
    check(SysPostFx.chroma_radius() == 0, "rift eruptions do not fire it")
    EventBus.emit("portal:hazard_burst", { x = 400, y = 500, r = 80, kind = "slam" })
    check(math.abs(SysPostFx.chroma_radius() - spec.peak_radius * spec.slam_scale) < 1e-6, "a boss slam fires a weaker one")
    SysPostFx.update(spec.slam_decay)
    check(SysPostFx.chroma_radius() == 0, "the slam chroma is shorter")
    EventBus.emit("combat:wall_hit", { monster = boss_stub(false), damage = 0, x = 570, y = 450 })
    check(SysPostFx.chroma_radius() == 0, "a common monster at the wall does not fire it")
    EventBus.emit("combat:wall_hit", { monster = boss_stub(true), damage = 0, x = 570, y = 450 })
    check(SysPostFx.chroma_radius() > 0, "a boss crashing into the wall fires the slam chroma")
    SysPostFx.clear()
end

-- 실제 포탈 결투의 저스트 가드 → 색수차 (--shots: 그 순간의 결투장)
local function check_portal(shots)
    local w = require("systems.Workshop")({ difficulty = "master_trace" })
    require("tools.DevPortal").prepare(w, { boss = "warden", gear = "kit", lit = 4 })
    check(w:start_night() and w.portal ~= nil, "the warden duel opens")
    local combat = w.portal
    combat.intro, combat.boss.timer = 0, 99
    SysPostFx.clear()
    combat:just_guard()
    check(SysPostFx.chroma_active(), "a real Just Guard in the duel fires the chroma")
    local arena, hud = require("ui.PortalArenaView")(), require("ui.PortalHudView")(combat, w)
    SysPostFx.update(1 / 60)
    K.render("smoke_postfx_parry.png", shots, function()
        PostFx.draw(function() arena:draw(combat, w, 1.0); hud:draw(1.0) end)
    end)
    check(PostFx.status().enabled.chromasep, "the parry frame runs the chroma pass")
    hud:destroy()
    w:destroy()
    SysPostFx.clear()
end

function SmokePostFx.run(log, shots)
    local ok, err = pcall(function()
        local plain = check_chain()
        check_fallbacks(plain)
        check_resize()
        check_chroma()
        check_portal(shots)
        require("tools.SmokePostFxTune").run(shots)
    end)
    for _, path in ipairs(require("ui.TunePanelPostFx").paths()) do
        TuneOverrides.reset(path)
    end
    require("core.StateManager").set_dev_layer(nil)
    SysPostFx.clear()
    PostFx.force_failure(false)
    if not ok then
        error(err, 0)
    end
    log("post fx ok (moonshine chain glow > chromasep > grade > vignette at window size, master/effects OFF and forced failure "
        .. "draw the raw frame, resize same/new/invalid + StateManager hook, parry chroma peak > decay > auto-off, Just Guard / "
        .. "slam / boss wall hit triggers, --tune overrides round-trip, [Post FX] tab toggles/sliders/test/defaults)")
end

return SmokePostFx

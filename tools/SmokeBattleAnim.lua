-- tools/SmokeBattleAnim.lua
-- 2D 격자 스프라이트 시트 애니메이션 검사 (SmokeTest 가 SmokePatchD 다음에 실행 — 규격 data/battle_anim.lua · 상태
-- systems/SheetAnimPlayer · 그리기 ui/SheetAtlas · 그림 규격 _research/battle_anim_spec.md):
--   ① 규격 표 (order = sheets · 칸 수 · 너비 · 발 중심 · <id>.png · 이벤트 범위 · 공격마다 "hit" · 주인공 5종)
--   ② 재생 상태 (fps · 반복 · 한 번 재생 done · 건너뛴 프레임 이벤트 한 번 · restart · seek · speed · switch · 결정론)
--   ③ 세이브 폴더의 규격 경로(assets/anim/)에 임시 6x5 · 8x4 PNG → 쿼드 수 · 프레임 색 · 발 중심 = (x, y) · 뒤집기 · size · 찌그러짐 · 색
--   ④ 너비 > 4096 · 정수가 아닌 칸 · 규격과 다른 칸 · 깨진 파일 · 파일 없음 · 꺼짐 · 빈 폴더 = draw false (크래시 없음)
--   임시 파일 · 규격은 끝나면(실패해도) 지운다. --shots: smoke_battle_anim.png

local SmokeBattleAnim = {}

local P = require("systems.SheetAnimPlayer")
local A = require("ui.SheetAtlas")
local BG = { 0, 0.3, 0 }
local TOL = 0.035
local TOP, TOP2 = 40, 330                 -- 첫 줄 · 둘째 줄 칸 위
local TEMP = { grid65 = "smoke_grid65.png", grid84 = "smoke_grid84.png", wide = "smoke_wide.png", odd = "smoke_odd.png",
    cell = "smoke_cell.png", broken = "smoke_broken.png", absent = "smoke_absent.png" }
local TEMP_KEYS = { "grid65", "grid84", "wide", "odd", "cell", "broken", "absent" }

local function check(condition, message)
    if not condition then
        error("SmokeBattleAnim: " .. message, 2)
    end
end

local function names(list)
    return table.concat(list, ",")
end

local function color65(i) return { 0.1 + 0.16 * ((i - 1) % 6), 0.1 + 0.2 * math.floor((i - 1) / 6), 0.55 } end
local function color84(i) return { 0.05 + 0.12 * ((i - 1) % 8), 0.15 + 0.25 * math.floor((i - 1) / 8), 0.9 } end

local function pixel_is(data, x, y, want, what)
    local r, g, b = data:getPixel(math.floor(x), math.floor(y))
    check(math.abs(r - want[1]) < TOL and math.abs(g - want[2]) < TOL and math.abs(b - want[3]) < TOL,
        string.format("%s: pixel (%d, %d) = %.2f %.2f %.2f, want %.2f %.2f %.2f", what, x, y, r, g, b, want[1], want[2], want[3]))
end

local function has_event(spec, wanted)
    for _, name in pairs(spec.events or {}) do
        if (type(name) == "table" and names(name) or name):find(wanted, 1, true) then return true end
    end
    return false
end

-- ① 규격 표
local function check_specs()
    local BATTLE = require("data.battle_anim")
    local seen = {}
    for _, id in ipairs(BATTLE.order) do
        check(not seen[id], id .. " is listed twice in order")
        seen[id] = true
        local s = P.spec(id)
        check(s ~= nil, id .. " in order has a sheet spec")
        check(s.frame_count >= 1 and s.frame_count <= s.cols * s.rows, id .. " frame_count fits the grid")
        check(s.frame_w * s.cols <= BATTLE.max_width, id .. " sheet is at most " .. BATTLE.max_width .. " px wide")
        check(s.frame_w >= 64 and s.frame_h >= 64 and s.frame_w % 1 == 0 and s.frame_h % 1 == 0, id .. " has whole cells")
        check(s.anchor.x >= 0 and s.anchor.x <= 1 and s.anchor.y >= 0 and s.anchor.y <= 1, id .. " anchor inside the cell")
        check(math.abs(s.anchor.y * s.frame_h - s.baseline) <= 1, id .. " baseline matches anchor.y")
        check(s.fps > 0 and s.scale > 0 and type(s.loop) == "boolean" and type(s.flip) == "boolean", id .. " fps · scale · loop · flip")
        check(s.file == id .. ".png", id .. " file is <id>.png")
        for frame, name in pairs(s.events or {}) do
            check(type(frame) == "number" and frame >= 1 and frame <= s.frame_count, id .. " event frame in range")
            check(type(name) == "string" or type(name) == "table", id .. " event name")
        end
        check(not id:match("_attack$") or has_event(s, "hit"), id .. " marks its impact frame")
    end
    for id in pairs(BATTLE.sheets) do
        check(seen[id], id .. " is in order")
    end
    for _, id in ipairs({ "hero_idle", "hero_walk", "hero_attack", "hero_block", "hero_hit" }) do
        check(seen[id], "hero sheet " .. id)
    end
    return #BATTLE.order
end

-- ② 재생 상태
local function check_player()
    local loop = P.resolve({ cols = 6, rows = 5, frame_count = 30, fps = 30, loop = true, events = { [8] = "step", [23] = "step" } })
    local p = P(loop)
    check(p.frame == 1 and p.time == 0 and not p.done and #p:consume_events() == 0, "a new player starts on frame 1")
    for k = 1, 4 do
        p:update(0.045)
        check(p:frame_index() == math.floor(1.35 * k) + 1, "fps stepping (frame " .. p.frame .. " after " .. k .. " steps)")
    end
    check(#p:consume_events() == 0, "no event before frame 8")
    p:update(0.1)
    check(p.frame == 9 and names(p:consume_events()) == "step", "the frame 8 event fires")
    check(#p:consume_events() == 0, "an event fires once")
    p:update(0.6)
    check(p.frame == 27 and names(p:consume_events()) == "step", "a dt that skips frames 10..27 still fires frame 23 once")
    p:update(0.2)
    check(p.frame == 3 and not p.done and #p:consume_events() == 0, "a loop wraps 30 -> 1")
    check(math.abs(p.time - 2.4 / 30) < 1e-9 and p:progress() < 0.1, "time and progress restart each lap")
    p:update(10)
    check(p.frame == 3 and names(p:consume_events()) == "step,step", "a multi-lap dt fires each event frame once")

    local once = P.resolve({ cols = 6, rows = 5, frame_count = 30, fps = 30, loop = false,
        events = { [1] = "start", [13] = { "hit", "shake" } } })
    local q = P(once)
    check(names(q:consume_events()) == "start", "a frame 1 event fires when the clip starts")
    q:update(0.31)
    check(q.frame == 10 and #q:consume_events() == 0, "one-shot stepping")
    q:update(5)
    check(q.done and q.frame == 30 and q:progress() == 1 and math.abs(q.time - q:duration()) < 1e-9, "a one-shot clamps and is done")
    check(names(q:consume_events()) == "hit,shake", "the impact frame fires once (event list)")
    q:update(1)
    check(q.frame == 30 and q.done and #q:consume_events() == 0, "a finished one-shot stays on its last frame")
    q:restart()
    check(q.frame == 1 and not q.done and q.time == 0 and q:progress() == 0, "restart rewinds")
    q:update(0.5)
    check(q.frame == 16 and names(q:consume_events()) == "start,hit,shake", "events fire again after restart")
    q:seek(0.21)
    check(q.frame == 7 and #q:consume_events() == 0, "seek jumps without firing skipped events")
    local fast = P(once, { speed = 2 })
    fast:update(0.11)
    check(fast.frame == 7, "speed scales playback")
    check(not p:switch(loop) and p:switch(once) and p.frame == 1 and not p.done, "switch restarts only for another clip")
    local a, b = P(loop), P(loop)
    for i = 1, 40 do
        a:update((i % 7 + 1) * 0.013)
        b:update((i % 7 + 1) * 0.013)
    end
    check(a.frame == b.frame and a.time == b.time and names(a:consume_events()) == names(b:consume_events()), "deterministic")
    local unknown = P("smoke_no_such_anim")
    check(unknown.frame == 1 and P.frame_count(unknown.spec) == 30 and unknown.spec.fps == 30, "an unknown id plays the default clip")
    check(P.frame_count(P.resolve({ cols = 8, rows = 4, frame_count = 40 })) == 32, "frame_count is clamped to the grid")
end

-- ③ · ④ 임시 시트
local function paint(path, w, h, fn)
    local data = love.image.newImageData(w, h)
    data:mapPixel(fn)
    data:encode("png", path)
    data:release()
end

local function write_temp()
    local BATTLE, dir = require("data.battle_anim"), require("data.battle_anim").dir
    local grid65 = {}
    for key, value in pairs(BATTLE.sheets.hero_walk) do        -- 실제 주인공 걷기 규격 (칸 크기 · 발 중심 · 격자) 그대로
        grid65[key] = value
    end
    grid65.file, grid65.scale, grid65.flip = TEMP.grid65, 1, false
    P.define("smoke_grid65", grid65)
    P.define("smoke_grid84", { file = TEMP.grid84, cols = 8, rows = 4, frame_count = 30, frame_w = 64, frame_h = 48,
        anchor = { x = 0.5, y = 44 / 48 }, baseline = 44, scale = 1 })
    P.define("smoke_wide", { file = TEMP.wide, cols = 6, rows = 1, frame_count = 6, frame_w = 700, frame_h = 4 })
    P.define("smoke_odd", { file = TEMP.odd, frame_w = 20, frame_h = 20 })
    P.define("smoke_cell", { file = TEMP.cell, frame_w = 20, frame_h = 20 })
    P.define("smoke_broken", { file = TEMP.broken })
    P.define("smoke_absent", { file = TEMP.absent })
    love.filesystem.createDirectory(dir)
    local s = P.spec("smoke_grid65")
    local fw, fh, ax, bl = s.frame_w, s.frame_h, s.anchor.x * s.frame_w, s.baseline
    paint(dir .. "/" .. TEMP.grid65, fw * s.cols, fh * s.rows, function(x, y)
        local cx, cy = x % fw, y % fh
        if cx < 8 then
            return 0, 0, 0, 1                                     -- 칸 왼쪽 띠 (뒤집기)
        elseif math.abs(cx - ax) <= 3 and math.abs(cy - bl) <= 3 then
            return 1, 1, 1, 1                                     -- 발 중심 표식
        end
        local c = color65(math.floor(y / fh) * s.cols + math.floor(x / fw) + 1)
        return c[1], c[2], c[3], 1
    end)
    paint(dir .. "/" .. TEMP.grid84, 512, 192, function(x, y)
        local c = color84(math.floor(y / 48) * 8 + math.floor(x / 64) + 1)
        return c[1], c[2], c[3], 1
    end)
    local gray = function() return 0.5, 0.5, 0.5, 1 end
    paint(dir .. "/" .. TEMP.wide, 4200, 4, gray)                  -- 6 x 700 = 4200 > 4096
    paint(dir .. "/" .. TEMP.odd, 125, 100, gray)                  -- 125 / 6 은 정수가 아니다
    paint(dir .. "/" .. TEMP.cell, 144, 120, gray)                 -- 24 px 칸 (규격 20)
    love.filesystem.write(dir .. "/" .. TEMP.broken, "not a png")
    A.reload()
    return fw, fh, ax, bl
end

local function remove_temp()
    local dir = require("data.battle_anim").dir
    A.set_dir(nil)
    A.set_enabled(true)
    for _, key in ipairs(TEMP_KEYS) do
        love.filesystem.remove(dir .. "/" .. TEMP[key])          -- 세이브 폴더의 파일만 지워진다
        P.define("smoke_" .. key, nil)
    end
    while dir ~= "" do                                           -- 비어 있는 세이브 폴더만 지워진다
        love.filesystem.remove(dir)
        dir = dir:match("^(.*)/[^/]*$") or ""
    end
    A.reload()
end

local function check_sheets(shots, fw, fh, ax, bl)
    local LG = love.graphics
    check(A.has("smoke_grid65") and A.quad_count("smoke_grid65") == 30, "a 6x5 sheet loads with 30 quads")
    check(A.has("smoke_grid84") and A.quad_count("smoke_grid84") == 32, "an 8x4 sheet loads with 32 quads")
    local w84, h84 = A.frame_size("smoke_grid84")
    check(w84 == 64 and h84 == 48 and A.reason("smoke_grid65") == "ok", "cell size and reason")
    for key, reason in pairs({ wide = "too_wide", odd = "grid", cell = "cell", broken = "broken", absent = "missing" }) do
        local id = "smoke_" .. key
        check(not A.has(id) and A.reason(id) == reason and A.quad_count(id) == 0, id .. " is treated as missing (" .. A.reason(id) .. ")")
    end
    check(not A.has("smoke_unknown_id") and A.reason("smoke_unknown_id") == "unknown", "an undefined id is missing")
    local player = P("smoke_grid65")
    player:update(0.21)
    check(player.frame == 7, "the player is on frame 7")
    local f1, f30, f84 = color65(1), color65(30), color84(9)
    local fx = { a = 200, b = 420, c = 640, d = 820, e = 1000, f = 1120 }
    local fy, fy2, fy84 = TOP + bl, TOP2 + bl, TOP + 44
    local results = {}
    local data = require("tools.SmokeTraceBattle").kit.render("smoke_battle_anim.png", shots, function()
        require("ui.Draw").clear(BG)
        LG.setColor(1, 1, 1, 1)
        local function put(...) results[#results + 1] = A.draw(...) end
        put("smoke_grid65", 1, fx.a, fy)
        put("smoke_grid65", 30, fx.b, fy)
        put("smoke_grid65", 1, fx.c, fy, { flip = true })
        put("smoke_grid65", 1, fx.d, fy, { size = 80 })
        put("smoke_grid84", 9, fx.e, fy84)
        put("smoke_grid84", 32, fx.f, fy84)
        put("smoke_grid65", 1, fx.b, fy2, { alpha = 0 })
        results[#results + 1] = A.draw_player(player, fx.a, fy2)
        put("smoke_grid65", 1, fx.c, fy2, { color = { 1, 0, 0 } })
        put("smoke_grid65", 1, fx.d + 60, fy2, { sy = 0.5 })
        results[#results + 1] = not A.draw("smoke_absent", 1, fx.f, fy2) and not A.draw("smoke_wide", 1, fx.f, fy2)
        for i = 1, 30 do
            A.draw("smoke_grid65", i, 28 + (i - 1) * 41, 704, { scale = 0.22 })
        end
    end)
    for i, ok in ipairs(results) do
        check(ok, "draw call " .. i .. " returned the expected result")
    end
    pixel_is(data, fx.a + 30, fy - 60, f1, "frame 1 = top-left cell")
    pixel_is(data, fx.b + 30, fy - 60, f30, "frame 30 = bottom-right cell")
    pixel_is(data, fx.a, fy, { 1, 1, 1 }, "the foot point lands on (x, y)")
    pixel_is(data, fx.a - 2, fy - 2, { 1, 1, 1 }, "the foot marker")
    pixel_is(data, fx.a - ax + 3, fy - 60, { 0, 0, 0 }, "the cell's left strip")
    pixel_is(data, fx.a - ax - 3, fy - 60, BG, "nothing left of the cell")
    pixel_is(data, fx.a, fy + (fh - bl) + 3, BG, "nothing below the cell")
    pixel_is(data, fx.c + ax - 4, fy - 60, { 0, 0, 0 }, "flip mirrors the strip to the right")
    pixel_is(data, fx.c - ax + 3, fy - 60, f1, "flip keeps the cell colour")
    pixel_is(data, fx.c, fy, { 1, 1, 1 }, "flip keeps the foot point")
    pixel_is(data, fx.d + 20, fy - 40, f1, "size = 80 draws a half-size cell")
    pixel_is(data, fx.d + 45, fy - 40, BG, "size = 80 ends 40 px right of the foot")
    pixel_is(data, fx.e + 10, fy84 - 20, f84, "8x4 frame 9 = row 2 col 1")
    pixel_is(data, fx.f + 10, fy84 - 20, color84(30), "8x4 frame 32 clamps to frame_count 30")
    pixel_is(data, fx.b + 30, fy2 - 60, BG, "alpha 0 draws nothing")
    pixel_is(data, fx.a + 30, fy2 - 60, color65(7), "draw_player draws frame 7 (colour restored after alpha 0)")
    pixel_is(data, fx.c + 30, fy2 - 60, { f1[1], 0, 0 }, "opts.color tints")
    pixel_is(data, fx.d + 90, fy2 - 60, f1, "sy squashes toward the foot")
    pixel_is(data, fx.d + 90, fy2 - 100, BG, "sy = 0.5 halves the height")
    pixel_is(data, fx.f + 10, fy2 - 20, BG, "missing sheets draw nothing")

    A.set_enabled(false)
    check(not A.has("smoke_grid65") and not A.draw("smoke_grid65", 1, 0, 0) and A.reason("smoke_grid65") == "disabled", "disabled")
    A.set_enabled(true)
    A.set_dir("smoke_battle_anim_empty")
    check(not A.has("smoke_grid65") and A.reason("smoke_grid65") == "missing", "an empty dir has no sheets")
    A.set_dir(nil)
    check(A.has("smoke_grid65"), "the spec dir is back")
end

-- 실제 규격 id: 파일이 없으면 false (--missing-assets 면 전부)
local function check_real(missing_assets)
    local found = 0
    for _, entry in ipairs(A.status()) do
        local on_disk = love.filesystem.getInfo(entry.path, "file") ~= nil
        check(on_disk or (not entry.found and not A.draw(entry.id, 1, 0, 0)), entry.id .. " without a file draws nothing")
        check(not missing_assets or not entry.found, entry.id .. " is missing with --missing-assets")
        found = found + (entry.found and 1 or 0)
    end
    return found
end

function SmokeBattleAnim.run(log, shots, missing_assets)
    remove_temp()                                                -- 이전 실행이 강제 종료되어 남은 임시 파일까지
    local specs, found
    local ok, err = pcall(function()
        specs = check_specs()
        check_player()
        found = check_real(missing_assets)
        check_sheets(shots, write_temp())
    end)
    remove_temp()
    if not ok then
        error(err, 0)
    end
    check(not A.has("smoke_grid65") and P.spec("smoke_grid65") == nil, "temp sheets and specs are gone")
    log("battle anim ok (%d sheet specs, %d sheets found; player fps/loop/clamp/events once/restart/seek/speed; temp 6x5 + 8x4 "
        .. "sheets: quads, frame colours, foot anchor, flip, size, squash, tint; too-wide / non-integer / wrong-cell / broken / "
        .. "missing / disabled fall back; temp files removed)", specs, found)
end

return SmokeBattleAnim

-- tools/SmokeIdleAnim.lua
-- 대기 생동감 검사 (data/idle_anim.lua · systems/BlinkTimer · ui/IdleSwayShader · ui/PortraitAnim · ui/SheetBodies · tools/sprite_pipe.py):
--   ① 규격: 대기 시트마다 종류(kind) 값으로 채워진다 · 칸 크기 자유
--   ② 깜빡임 타이머: open → closed → (연속 두 번이면 gap → closed) → open · 큰 dt 도 차례대로
--   ③ 임시 격자 시트(세이브 폴더 assets/anim/hero · monsters · npcs · guests): 4종 모두 시트로 자동 전환 — 주인공 대기 = hero_stand ·
--      선 몬스터 = <원화>_idle(걷는 몬스터는 아님) · 엘리나 표정 변형은 없으면 elina_idle · 손님 · 바닥 가운데 고정 · 프레임이 넘어간다
--      → 지우면 다시 셰이더 폴백
--   ④ 부분 흔들림 셰이더: 기본 보호(얼굴 원 · 바닥은 그대로, 가장자리만 바뀐다) · 개체마다 다르게 · 마스크(흰 쪽만) ·
--      깨진 마스크 · 꺼짐 · 셰이더 실패에도 크래시 없이 원본 그대로
--   ⑤ 눈 깜빡임 패치: 감은 순간에만 겹친다 · 패치가 없으면 아무것도 안 그린다
--   ⑥ 실제 원화(에셋이 있을 때): 엘리나 · 손님 얼굴 자리는 시간이 흘러도 그대로 · tools/sprite_pipe.py --self-test
--   --shots: smoke_idle_day.png · smoke_idle_clerk.png · smoke_idle_night.png

local SmokeIdleAnim = {}
local IDLE = require("data.idle_anim")
local BATTLE = require("data.battle_anim")
local LG = love.graphics
local SHEETS = { hero_stand = { 0.1, 0.9, 0.2 }, goblin_idle = { 0.9, 0.1, 0.9 }, elina_idle = { 0.95, 0.8, 0.1 },
    guest_bern_idle = { 0.1, 0.8, 0.95 } }
local SHEET_IDS = { "hero_stand", "goblin_idle", "elina_idle", "guest_bern_idle" }
local CELL, NAME = 32, "smoke_idle"

local function check(condition, message)
    if not condition then
        error("SmokeIdleAnim: " .. message, 2)
    end
end

local function remove_tree(paths)
    for _, path in ipairs(paths) do
        love.filesystem.remove(path)
        local dir = path:match("^(.*)/[^/]*$") or ""
        while dir ~= "" do                                  -- 비어 있는 세이브 폴더만 지워진다
            love.filesystem.remove(dir)
            dir = dir:match("^(.*)/[^/]*$") or ""
        end
    end
end

local function check_specs()
    local Player = require("systems.SheetAnimPlayer")
    for _, id in ipairs(IDLE.order) do
        local spec = Player.spec(id)
        check(spec ~= nil and IDLE.kinds[spec.kind] ~= nil and spec.cols == IDLE.kinds[spec.kind].cols and spec.frame_w == false
            and Player.frame_count(spec) == spec.cols * spec.rows and spec.fps > 0, id .. " resolves through its kind")
    end
    check(Player.spec("hero_idle").frame_w == BATTLE.defaults.frame_w, "battle sheets keep their own defaults")
end

local function check_blink()
    local closed, gap, wait, twice = IDLE.blink.closed, IDLE.blink.double_gap, IDLE.blink.interval[1], true
    local rng = { float = function(_, low) return low end, chance = function() return twice end }
    local timer = require("systems.BlinkTimer")(rng)
    check(timer.state == "open" and not timer:update(wait - 0.01), "eyes stay open until the interval ends")
    check(timer:update(0.02) and timer.state == "closed" and timer.blinks == 1, "then they close")
    check(not timer:update(closed) and timer.state == "gap", "a double blink reopens for a moment")
    twice = false
    check(timer:update(gap) and timer.blinks == 2, "and closes again")
    check(not timer:update(closed) and timer.state == "open", "then stays open")
    timer:update(wait + closed * 0.5)
    check(timer.state == "closed" and timer.blinks == 3, "a single blink follows the next interval")
    timer:update(100)
    check(timer.blinks > 10 and timer.state ~= nil, "a huge dt steps through whole blinks")
end

local function write_sheets()
    local Player, paths = require("systems.SheetAnimPlayer"), {}
    for _, id in ipairs(SHEET_IDS) do
        local spec, color = Player.spec(id), SHEETS[id]
        local path = BATTLE.dir .. "/" .. spec.file
        love.filesystem.createDirectory(path:match("^(.*)/[^/]*$"))
        local data = love.image.newImageData(CELL * spec.cols, CELL * spec.rows)
        data:mapPixel(function(x, y)                        -- 프레임마다 밝기가 달라 프레임이 넘어가는지 보인다
            local k = (math.floor(y / CELL) * spec.cols + math.floor(x / CELL)) / (spec.cols * spec.rows)
            return color[1] * (0.6 + 0.4 * k), color[2] * (0.6 + 0.4 * k), color[3] * (0.6 + 0.4 * k), 1
        end)
        data:encode("png", path)
        data:release()
        paths[#paths + 1] = path
    end
    require("ui.SheetAtlas").reload()
    return paths
end

local function shot(draw, w, h)
    local canvas = LG.newCanvas(w or 256, h or 256)
    LG.push("all")
    LG.setCanvas({ canvas, stencil = true })
    LG.clear(0, 0, 0, 0)
    LG.setColor(1, 1, 1, 1)
    draw()
    LG.setCanvas()
    LG.pop()
    local data = canvas:newImageData()
    canvas:release()
    return data
end

-- 두 그림이 사각형 안에서 다른 픽셀 수
local function differs(a, b, x0, y0, x1, y1)
    local n = 0
    for y = y0, y1 do
        for x = x0, x1 do
            local r, g, bl, al = a:getPixel(x, y)
            local r2, g2, b2, a2 = b:getPixel(x, y)
            if math.abs(r - r2) + math.abs(g - g2) + math.abs(bl - b2) + math.abs(al - a2) > 0.02 then
                n = n + 1
            end
        end
    end
    return n
end

local function check_sheets()
    local Atlas, Bodies, Portrait = require("ui.SheetAtlas"), require("ui.SheetBodies"), require("ui.PortraitAnim")
    local still = { phase = nil, speed = 0 }
    check(Bodies.hero_clip("idle", still, nil) == "hero_idle" and Portrait.clerk_sheet("idle") == nil
        and Portrait.guest_sheet("bern") == nil, "without sheets nothing switches")
    local paths = write_sheets()
    for _, id in ipairs(SHEET_IDS) do
        check(Atlas.has(id), id .. " sheet is picked up (" .. Atlas.reason(id) .. ")")
    end
    check(Bodies.hero_clip("idle", still, nil) == "hero_stand", "an idle hero plays hero/idle.png")
    check(Bodies.hero_clip("idle", { speed = 500 }, nil) == "hero_walk", "a moving hero does not")
    local goblin = { type_id = "goblin", max_hp = 10, stagger_time = 0 }
    local state = { phase = "walk", speed_ratio = 0 }
    Bodies.update_monster(state, goblin, 1 / 60)
    check(state.sheet ~= nil and state.sheet.id == "goblin_idle", "a standing monster plays its idle sheet")
    state.speed_ratio = 1
    Bodies.update_monster(state, goblin, 1 / 60)
    check(state.sheet == nil, "a walking monster with no walk sheet keeps the code motion")
    check(Portrait.clerk_sheet("idle") == "elina_idle" and Portrait.clerk_sheet("thanks") == "elina_idle"
        and Portrait.guest_sheet("bern") == "guest_bern_idle" and Portrait.guest_sheet("rina") == nil, "portrait sheets resolve")
    check(Portrait.frame("elina_idle", 0) ~= Portrait.frame("elina_idle", 0.5), "portrait frames advance with time")
    local data = shot(function() check(Portrait.draw_sheet("elina_idle", 128, 200, 100, 0), "the sheet draws") end)
    local color = SHEETS.elina_idle
    local r, g = data:getPixel(128, 198)
    local _, _, _, above = data:getPixel(128, 95)
    local _, _, _, below = data:getPixel(128, 203)
    check(math.abs(r / g - color[1] / color[2]) < 0.1 and above == 0 and below == 0, "the cell's bottom centre sits on the anchor")
    local card = { x = 0, y = 0, w = 256, h = 256, guest_x = 128, guest_r = 60 }
    local guest = { adventurer = "bern", uid = 3 }
    require("ui.AdventurerPortrait").draw(card, guest, 50)
    data = shot(function() require("ui.AdventurerPortrait").draw(card, guest, 60) end)
    local _, pg, pb = data:getPixel(128, 150)
    check(pb > 0.4 and pg > 0.4, "the guest portrait shows its idle sheet inside the circle")
    remove_tree(paths)
    Atlas.reload()
    check(not Atlas.has("hero_stand") and Portrait.clerk_sheet("idle") == nil, "removing the sheets falls back")
end

local function checker()
    local data = love.image.newImageData(64, 96)
    data:mapPixel(function(x, y)
        local on = (math.floor(x / 4) + math.floor(y / 4)) % 2 == 0
        return on and 1 or 0.1, on and 0.2 or 0.9, 0.3, 1
    end)
    return LG.newImage(data)
end

local function check_shader()
    local Sway = require("ui.IdleSwayShader")
    local image = checker()
    local keep = IDLE.sway.strength
    IDLE.sway.strength = 3
    local plain = shot(function() LG.draw(image) end)
    local function swayed(name, key, time, kind)
        return shot(function()
            local on = Sway.begin(name, key, time, kind)
            LG.draw(image)
            local _ = on and Sway.finish()
        end)
    end
    if Sway.active() then
        local key_a, key_b = {}, {}
        local edge, face, floor, apart = 0, 0, 0, 0
        for step = 1, 4 do
            local a, b = swayed(nil, key_a, step * 0.37, "guest"), swayed(nil, key_b, step * 0.37, "guest")
            edge = edge + differs(plain, a, 0, 4, 9, 30)
            face = face + differs(plain, a, 26, 38, 38, 50)
            floor = floor + differs(plain, a, 0, 93, 63, 95)
            apart = apart + differs(a, b, 0, 4, 9, 30)
        end
        check(edge > 0, "the outer edge sways")
        check(face == 0, "the face circle is untouched")
        check(floor == 0, "the ground line is untouched")
        check(apart > 0, "two entities do not sway in step")
        local mask_path = IDLE.masks_dir .. "/" .. NAME .. "_mask.png"
        love.filesystem.createDirectory(IDLE.masks_dir)
        local mask = love.image.newImageData(64, 96)
        mask:mapPixel(function(x) return x < 32 and 1 or 0, x < 32 and 1 or 0, x < 32 and 1 or 0, 1 end)
        mask:encode("png", mask_path)
        Sway.reload()
        check(Sway.has_mask(NAME), "the mask is picked up")
        local masked = swayed(NAME, key_a, 0.9, "guest")
        check(differs(plain, masked, 0, 0, 27, 95) > 0 and differs(plain, masked, 36, 0, 63, 95) == 0, "only the white half of the mask sways")
        love.filesystem.write(mask_path, "not a png")
        Sway.reload()
        check(not Sway.has_mask(NAME) and differs(plain, swayed(NAME, key_a, 0.9, "guest"), 26, 38, 38, 50) == 0,
            "a broken mask falls back to the default rule")
        remove_tree({ mask_path })
        Sway.reload()
    end
    IDLE.sway.enabled = false
    check(not Sway.active() and differs(plain, swayed(nil, {}, 1, "hero"), 0, 0, 63, 95) == 0, "switched off = the plain picture")
    IDLE.sway.enabled = true
    Sway.force_failure(true)
    check(not Sway.active() and Sway.status().state == "failed" and differs(plain, swayed(nil, {}, 1, "hero"), 0, 0, 63, 95) == 0,
        "a failed shader = the plain picture")
    Sway.force_failure(false)
    IDLE.sway.strength = keep
    return Sway.active()
end

local function check_blink_patch()
    local Portrait = require("ui.PortraitAnim")
    local path = IDLE.blink_dir .. "/" .. NAME .. "_blink.png"
    local key, painted, time = {}, 0, 0
    check(not Portrait.draw_blink(NAME, key, 0, function() painted = painted + 1 end), "no patch = nothing drawn")
    love.filesystem.createDirectory(IDLE.blink_dir)
    local data = love.image.newImageData(8, 8)
    data:mapPixel(function() return 1, 1, 1, 1 end)
    data:encode("png", path)
    Portrait.reload()
    local open, closed = 0, 0
    while time < 30 do
        time = time + 0.03
        local drew = Portrait.draw_blink(NAME, key, time, function() painted = painted + 1 end)
        check(drew == Portrait.timer(key):is_closed(), "the patch is drawn exactly while the eyes are closed")
        open, closed = open + (drew and 0 or 1), closed + (drew and 1 or 0)
    end
    check(closed > 0 and open > closed * 5 and painted == closed, "blinks are short and rare")
    remove_tree({ path })
    Portrait.reload()
end

-- 실제 원화: 얼굴 자리는 시간이 흘러도 같은 픽셀
local function check_art(swaying)
    local SpriteBank, Portrait = require("ui.SpriteBank"), require("ui.AdventurerPortrait")
    if not swaying or SpriteBank.image("elina_idle") == nil or not Portrait.has_art("rina") then
        return false
    end
    local w = require("systems.Workshop")({ difficulty = "broker" })
    local clerk = require("ui.GuildClerkView")(w)
    clerk._sway_at, clerk._pop = 1e9, 0
    local function elina(time)
        clerk._time = time
        return shot(function() clerk:_draw_figure(256, 500, 400) end, 512, 512)
    end
    local a, b = elina(10), elina(13.7)
    check(differs(a, b, 240, 148, 272, 180) == 0, "Elina's face does not move")
    check(differs(a, b, 0, 0, 511, 400) > 0, "Elina's hair and clothes do")
    check(differs(a, b, 0, 480, 511, 511) == 0, "Elina stays planted on the counter line")
    w:destroy()
    local card = { x = 0, y = 0, w = 256, h = 256, guest_x = 128, guest_r = 80 }
    local guest = { adventurer = "rina", uid = 5 }
    Portrait.draw(card, guest, 100)
    local function face(time) return shot(function() Portrait.draw(card, guest, time) end) end
    a, b = face(110), face(113.3)
    check(differs(a, b, 118, 112, 138, 132) == 0, "a guest's face does not move")
    return true
end

local function check_pipe(log, missing_assets)
    local script = love.filesystem.getSource() .. "/tools/sprite_pipe.py"
    local probe = not missing_assets and io.open(script, "r") or nil
    if probe == nil then
        return "skipped"
    end
    probe:close()
    local handle = io.popen(string.format('python "%s" --self-test 2>&1', script), "r")
    local output = handle and handle:read("*a") or ""
    local _ = handle and handle:close()
    if output:find("SELF-TEST OK", 1, true) then
        return "ok"
    elseif output:find("AssertionError", 1, true) or output:find("Traceback", 1, true) and not output:find("No module named", 1, true) then
        error("SmokeIdleAnim: tools/sprite_pipe.py --self-test failed:\n" .. output:sub(-600))
    end
    log("idle anim: python with Pillow + NumPy not available - sprite_pipe self-test skipped")
    return "skipped"
end

function SmokeIdleAnim.run(log, shots, missing_assets)
    check_specs()
    check_blink()
    check_sheets()
    local swaying = check_shader()
    check_blink_patch()
    local art = check_art(swaying)
    local pipe = check_pipe(log, missing_assets)
    if shots then
        require("tools.SmokeIdleShots").run(shots)
    end
    log("idle anim ok (4 kinds switch to idle sheets and back, blink timer, sway shader %s: edges only / face + ground fixed / per-entity "
        .. "phase / mask / broken mask / off / failure, blink patch, real art %s, sprite_pipe self-test %s)",
        swaying and "on" or "unavailable", art and "checked" or "absent", pipe)
end

return SmokeIdleAnim

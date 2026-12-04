-- tools/SmokePatchDSheets.lua
-- 패치 D-2 검사 (tools/SmokePatchDRange 가 부른다): 30프레임 6x5 격자 시트가 밤 레인의 몸(ui/SheetBodies)에 이어지는가.
--   임시 시트(세이브 폴더 assets/anim — hero_idle · hero_walk · hero_attack · goblin_walk · goblin_attack · goblin_death)를 쓰면
--   주인공: 제자리 = hero_idle (그 자리 픽셀이 시트 색) · 걸으면 hero_walk(움직인 만큼 프레임이 넘어간다) ·
--           선딜이 시작되면 hero_attack 이 돌아 실제 타격 순간에 "hit" 프레임 (그 순간 다시 맞춘다)
--   몬스터: 멈춰 있으면 걷기 프레임도 멈추고 · 걸으면 넘어간다 · 방벽 예비 동작 = goblin_attack ("hit" 프레임이 방벽에 닿는 순간) ·
--           큰 피격 = 피격 클립이 없으니 걷기 그대로 · 처치 = 죽음 클립 길이만큼 잔상 · 그린 자리의 픽셀이 시트 색
--   시트를 지우면 같은 장면이 코드 모션으로 (state.sheet = nil · drawable = false · draw 가 false) — 임시 파일은 지운다
--   (--shots: smoke_d2_sheet_bodies.png)

local SmokePatchDSheets = {}

local function check(condition, message)
    if not condition then
        error("SmokePatchDSheets: " .. message, 2)
    end
end

local DT = 1 / 60
local NIGHT = require("data.layout").night
local FIXTURES = "smoke_lane_clips"
local CLIPS = {                                    -- 클립마다 한 색 (프레임마다 조금씩 밝아진다 — 픽셀로 시트인지 알아본다)
    hero_idle = { 0.1, 0.9, 0.1 }, hero_walk = { 0.1, 0.2, 0.95 }, hero_attack = { 0.95, 0.1, 0.1 },
    goblin_walk = { 0.9, 0.1, 0.9 }, goblin_attack = { 0.95, 0.9, 0.1 }, goblin_death = { 0.1, 0.9, 0.9 },
}
local IDS = { "hero_idle", "hero_walk", "hero_attack", "goblin_walk", "goblin_attack", "goblin_death" }

local function write_sheets()
    require("ui.SheetAtlas").set_dir(FIXTURES)
    love.filesystem.createDirectory(FIXTURES)
    for _, id in ipairs(IDS) do
        local c, s = CLIPS[id], require("systems.SheetAnimPlayer").spec(id)
        local fw, fh = s.frame_w, s.frame_h
        local data = love.image.newImageData(fw * s.cols, fh * s.rows)
        data:mapPixel(function(x, y)
            local cx, cy = x % fw, y % fh
            if math.abs(cx - fw / 2) > fw * 0.2 or cy < fh * 0.2 or cy >= s.baseline then
                return 0, 0, 0, 0                                     -- 칸마다 발 중심에 선 몸 (위 20% · 발 아래는 비움)
            end
            local k = (math.floor(y / fh) * s.cols + math.floor(x / fw)) / 60
            return c[1] * (0.9 + k * 0.1), c[2] * (0.9 + k * 0.1), c[3] * (0.9 + k * 0.1), 1
        end)
        data:encode("png", FIXTURES .. "/" .. s.file)
        data:release()
    end
    require("ui.SheetAtlas").reload()
end

local function remove_sheets()
    local SheetAnimPlayer = require("systems.SheetAnimPlayer")
    for _, id in ipairs(IDS) do
        love.filesystem.remove(FIXTURES .. "/" .. SheetAnimPlayer.spec(id).file)
    end
    local dir = FIXTURES
    while dir ~= "" do                                               -- 비어 있는 세이브 폴더만 지워진다
        love.filesystem.remove(dir)
        dir = dir:match("^(.*)/[^/]*$") or ""
    end
    require("ui.SheetAtlas").reload()
end

-- canvas 에 그려 (x, y) 픽셀 색
local function sample(draw, x, y, shots, name)
    local canvas = love.graphics.newCanvas(1280, 720)
    love.graphics.setCanvas(canvas)
    love.graphics.clear(0, 0, 0, 0)
    love.graphics.setColor(1, 1, 1, 1)
    draw()
    love.graphics.setCanvas()
    local data = canvas:newImageData()
    if shots and name then
        data:encode("png", name)
    end
    local r, g, b, a = data:getPixel(math.floor(x), math.floor(y))
    data:release()
    canvas:release()
    return r, g, b, a
end

local function near(r, g, b, color)
    return math.abs(r - color[1]) < 0.15 and math.abs(g - color[2]) < 0.15 and math.abs(b - color[3]) < 0.15
end

local function check_hero(w, fx, shots)
    local LaneHero, SheetBodies = require("ui.LaneHero"), require("ui.SheetBodies")
    local M = require("data.animations").hero.motion
    local ai = { x = 720, facing = 1, mode = "fight", moving = false }
    local left = 1
    local fake = setmetatable({ combat = { hero = { ai = ai, next_strike_in = function() return left end } } }, { __index = w })
    local view = LaneHero(fx, fake)
    for _ = 1, 10 do view:update(DT) end
    check(view.sheet.drawable and view.sheet.player.id == "hero_idle", "a standing hero plays hero_idle")
    local r, g, b = sample(function() view:draw(1) end, view.motion.x, require("data.art").hero.ground_y - 60, false)
    check(near(r, g, b, CLIPS.hero_idle), ("the hero body is drawn from the sheet (got %.2f %.2f %.2f)"):format(r, g, b))
    for _ = 1, 30 do
        ai.x = ai.x + 140 * DT
        view:update(DT)
    end
    check(view.sheet.player.id == "hero_walk" and view.sheet.player.frame > 1, "a walking hero plays hero_walk and its frames advance")
    for _ = 1, 30 do view:update(DT) end
    check(view.sheet.player.id == "hero_idle", "when it stops it goes back to idle")
    left = M.windup
    while left > 0 do
        left = left - DT
        view:update(DT)
    end
    local player = view.sheet.player
    local hit = SheetBodies.event_time(player.spec, "hit")
    check(player.id == "hero_attack" and math.abs(player.time - hit) <= 3 / player.spec.fps,
        ("the windup runs the attack clip up to its hit frame (%.3f vs %.3f)"):format(player.time, hit))
    left = 1
    view:_struck({ monster = { x = ai.x + 60, y = 500, radius = 14 }, counter = false })
    view:update(DT)
    check(player.id == "hero_attack" and player.spec.events[player.frame] == "hit", "the real strike lands on the hit frame")
    view:destroy()
end

local function check_monster(w, fx, shots)
    local Monster, EntityMotion, SheetBodies = require("entities.Monster"), require("ui.EntityMotion"), require("ui.SheetBodies")
    local EventBus, ANIM = require("core.EventBus"), require("data.animations")
    local motion = EntityMotion(fx, w)
    local goblin = Monster("goblin", 900, 450, 1, 0.3, 1, NIGHT.field_scale)
    local combat = { monsters = { goblin } }
    for _ = 1, 20 do motion:update(DT, combat) end
    local state = motion:state(goblin)
    check(state.sheet ~= nil and state.sheet.id == "goblin_walk" and state.sheet.frame == 1, "a goblin standing still holds its walk frame")
    for _ = 1, 30 do
        goblin.x = goblin.x - goblin.speed * DT
        motion:update(DT, combat)
    end
    check(state.sheet.frame > 1, "a walking goblin advances its walk frames")
    local pose = motion:pose(goblin, 1)
    check(pose.dy == 0 and pose.rot == 0 and pose.sheet == state.sheet, "while a sheet draws, the code gait does not stack on top")
    local r = goblin.radius * NIGHT.sprite_scale
    local cr, cg, cb = sample(function()
        SheetBodies.draw_monster(goblin.x, goblin.y + r * 0.95, r * 2.9, motion:pose(goblin, 1), { 1, 1, 1 }, nil)
    end, goblin.x, goblin.y + r * 0.95 - r * 1.2, shots, "smoke_d2_sheet_bodies.png")
    check(near(cr, cg, cb, CLIPS.goblin_walk), ("the goblin body is drawn from the sheet (got %.2f %.2f %.2f)"):format(cr, cg, cb))
    local eta = (ANIM.wall.windup + ANIM.wall.lunge) * 0.5
    goblin.x = NIGHT.wall.x + NIGHT.wall.w + goblin.radius + goblin.speed * eta
    motion:update(DT, combat)
    local hit = SheetBodies.event_time(state.sheet.spec, "hit")
    check(state.sheet.id == "goblin_attack" and math.abs(state.sheet.speed - hit / eta) < 0.05,
        "the wall windup plays goblin_attack timed so its hit frame meets the wall")
    EventBus.emit("combat:monster_killed", { monster = goblin, gold = 0, x = goblin.x, y = goblin.y })
    combat.monsters = {}
    local ghost = motion:ghosts()[1]
    check(ghost ~= nil and ghost.sheet ~= nil and ghost.sheet.id == "goblin_death" and math.abs(ghost.life - 1) < 1e-6,
        "a kill plays the death clip for its full length")
    motion:update(0.6, combat)
    check(#motion:ghosts() == 1 and ghost.sheet.frame > 15, "the death clip runs while the ghost lives")
    motion:update(0.5, combat)
    check(#motion:ghosts() == 0, "and the ghost goes when the clip ends")
    -- 시트를 지우면 코드 모션으로
    remove_sheets()
    local walker = Monster("goblin", 900, 450, 1, 0.3, 1, NIGHT.field_scale)
    combat.monsters = { walker }
    for _ = 1, 30 do
        walker.x = walker.x - walker.speed * DT
        motion:update(DT, combat)
    end
    local fallback = motion:pose(walker, 1)
    check(motion:state(walker).sheet == nil and fallback.sheet == nil, "without the sheet the goblin goes back to code motion")
    check(not SheetBodies.draw_monster(walker.x, walker.y, 40, fallback, { 1, 1, 1 }, nil), "and the sheet draw declines")
    motion:destroy()
end

function SmokePatchDSheets.run(log, shots)
    local w = require("systems.Workshop")({ difficulty = "broker" })
    local fx = require("ui.Effects")()
    write_sheets()
    local ok, err = pcall(function()
        check_hero(w, fx, shots)
        check_monster(w, fx, shots)
        local LaneHero = require("ui.LaneHero")
        local view = LaneHero(fx, setmetatable({ combat = { hero = { ai = { x = 720, facing = 1 } } } }, { __index = w }))
        view:update(DT)
        check(not view.sheet.drawable, "without sheets the hero draws its code silhouette")
        view:destroy()
    end)
    remove_sheets()
    require("ui.SheetAtlas").set_dir(nil)
    w:destroy()
    if not ok then
        error(err, 0)
    end
end

return SmokePatchDSheets

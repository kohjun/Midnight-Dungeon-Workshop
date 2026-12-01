-- ui/SheetBodies.lua
-- 밤 레인의 몸을 격자 스프라이트 시트로 그린다 (규격 data/battle_anim.lua · 재생 systems/SheetAnimPlayer · 그리기 ui/SheetAtlas).
-- 클립 시트가 assets/anim 에 있으면 그리고 true, 없으면 false → 호출 측(ui/LaneHero · ui/LaneView)이 지금의 코드 모션
-- (원화 + 메시 변형 · 코드 실루엣 · 도형)을 그린다. 그래서 빈 assets/anim · --missing-assets 는 예전 화면 그대로다.
--   주인공 : 방어 = hero_block / 선딜 · 타격 · 후딜 = hero_attack — 선딜이 시작될 때 "hit" 프레임까지 남은 선딜 시간만큼 앞에서
--            돌리고, 실제 타격 순간(combat:hero_strike)에는 "hit" 프레임으로 맞춘다 / 움직이면 hero_walk(움직인 속도만큼 빠르게
--            — 한 바퀴 = 두 걸음 = ui/LaneHeroMotion 의 걸음 거리 x 2) / 그 밖 hero_idle
--   몬스터 : 방벽 예비 동작 · 돌진 = <art>_attack ("hit" 프레임이 방벽에 닿는 순간에 오도록 재생 속도를 맞춘다) /
--            경직 · 큰 피격 직후 = <art>_hit / 그 밖 = <art>_walk (실제로 움직인 속도 몫 — 멈추면 프레임도 멈춘다) /
--            서 있으면(방벽에 붙음 · 포격 자리) <art>_idle (data/idle_anim.lua) /
--            처치 잔상 = <art>_death (한 번 재생, 끝에서 흐려진다). 클립이 없으면 걷기 클립 → 그것도 없으면 코드 모션.
-- 시트로 그리는 동안은 코드 보행(튀어 오름 · 기울기 · 짓눌림)을 겹치지 않는다 — 위치(돌진 · 넉백)만 따른다 (ui/EntityMotion).

local SheetAnimPlayer = require("systems.SheetAnimPlayer")
local SheetAtlas = require("ui.SheetAtlas")
local SpriteBank = require("ui.SpriteBank")
local OutlineShader = require("ui.OutlineShader")
local ANIM = require("data.animations")
local ART = require("data.art")
local BATTLE = require("data.battle_anim")
local IDLE = require("data.idle_anim")

local SheetBodies = {}

local LG = love.graphics
local WALL = ANIM.wall

-- 이름이 붙은 이벤트가 들어서는 시각(초) — 없으면 nil
local function event_time(spec, name)
    local first = nil
    for frame, event in pairs(spec.events or {}) do
        local found = event == name
        if type(event) == "table" then
            for _, each in ipairs(event) do
                found = found or each == name
            end
        end
        if found and (first == nil or frame < first) then
            first = frame
        end
    end
    return first and (first - 1) / (spec.fps or 30) or nil
end
SheetBodies.event_time = event_time

local function player_for(holder, key, id)
    local player = holder[key]
    if player == nil then
        player = SheetAnimPlayer(id)
        holder[key] = player
        return player, true
    end
    return player, player:switch(id)
end

-- ── 주인공 ──────────────────────────────────────────────

-- 지금 몸 상태의 클립 id. pose_name = ui/LaneHero 의 pose, motion = ui/LaneHeroMotion
function SheetBodies.hero_clip(pose_name, motion, current)
    if pose_name == "block" then
        return "hero_block"
    elseif motion.phase ~= nil then
        return "hero_attack"
    elseif current ~= nil and current.id == "hero_attack" and not current.done and motion.speed < BATTLE.play.moving * 3 then
        return "hero_attack"                                         -- 휘두른 뒤 끝까지 (뛰기 시작하면 끊는다)
    elseif motion.speed > BATTLE.play.moving then
        return "hero_walk"
    end
    return SheetAtlas.has("hero_stand") and "hero_stand" or "hero_idle"      -- 대기 시트 (data/idle_anim.lua — hero/idle.png)
end

-- state = ui/LaneHero 가 갖는 빈 표. 매 프레임 LaneHeroMotion:update 뒤에
function SheetBodies.update_hero(state, dt, pose_name, motion)
    local id = SheetBodies.hero_clip(pose_name, motion, state.player)
    state.drawable = SheetAtlas.has(id)
    if not state.drawable then
        state.phase = motion.phase
        return
    end
    local player, changed = player_for(state, "player", id)
    player:set_speed(1)
    if id == "hero_attack" then
        local hit = event_time(player.spec, "hit") or 0
        if motion.phase == "strike" and state.phase ~= "strike" then
            player:seek(hit)                                         -- 실제 타격 순간 = hit 프레임
        elseif motion.phase == "windup" and (changed or state.phase ~= "windup") then
            player:seek(math.max(0, hit - ANIM.hero.motion.windup * (1 - motion.windup)))   -- 남은 선딜만큼 앞에서
        end
    elseif id == "hero_walk" then
        local cycle = 2 * ANIM.hero.motion.stride * ART.hero.height     -- 한 바퀴 = 두 걸음
        player:set_speed(motion.speed * player:duration() / cycle)
    end
    state.phase = motion.phase
    player:update(dt)
end

-- ui/LaneHero 가 변환(돌아섬)을 건 상태에서. 발 = (x, feet_y), height = 코드 실루엣 키. 그렸으면 true
function SheetBodies.draw_hero(state, x, feet_y, height, facing)
    if not state.drawable or state.player == nil then
        return false
    end
    LG.setColor(1, 1, 1, 1)
    return SheetAtlas.draw_player(state.player, x, feet_y, { size = height, flip = facing < 0 })
end

-- ── 몬스터 ──────────────────────────────────────────────

local function art(monster)
    return monster.art_id or monster.type_id
end

-- 큰 피격 (ui/EntityMotion 의 combat:damage_dealt): 최대 체력의 hurt_share 이상이면 피격 클립 (hurt_gap 안에는 다시 안 함)
function SheetBodies.hurt(state, monster, amount)
    local play = BATTLE.play
    if (state.hurt_gap or 0) <= 0 and (amount or 0) >= monster.max_hp * play.hurt_share then
        state.hurt, state.hurt_gap, state.hurt_new = play.hurt_time, play.hurt_gap, true
    end
end

-- state = ui/EntityMotion 의 몬스터 상태 (phase · timer · speed_ratio). 시트로 그릴 수 있으면 state.sheet, 아니면 nil
function SheetBodies.update_monster(state, monster, dt)
    state.hurt = math.max(0, (state.hurt or 0) - dt)
    state.hurt_gap = math.max(0, (state.hurt_gap or 0) - dt)
    local base, kind = art(monster), "walk"
    if state.phase == "windup" or state.phase == "lunge" then
        kind = "attack"
    elseif (monster.stagger_time or 0) > 0 or state.hurt > 0 then
        kind = "hit"
    end
    if kind == "walk" and (state.speed_ratio or 0) < IDLE.still and SheetAtlas.has(base .. "_idle") then
        kind = "idle"                                                -- 서 있다: 대기 시트 (data/idle_anim.lua)
    end
    local id = base .. "_" .. kind
    if not SheetAtlas.has(id) then
        kind, id = "walk", base .. "_walk"
        if not SheetAtlas.has(id) then
            state.sheet = nil
            return
        end
    end
    local player, changed = player_for(state, "_sheet_player", id)
    state.sheet = player
    if kind == "attack" then
        if changed then                                              -- hit 프레임이 방벽에 닿는 순간에 오게
            local lead = (state.phase == "windup" and WALL.windup - state.timer or 0) + WALL.lunge
                - (state.phase == "lunge" and state.timer or 0)
            local hit = event_time(player.spec, "hit")
            player:set_speed((hit ~= nil and lead > 0.02) and hit / lead or 1)
        end
    elseif kind == "hit" then
        if state.hurt_new and not changed then
            player:restart()
        end
        player:set_speed(1)
    elseif kind == "idle" then
        player:set_speed(1)
    else
        player:set_speed(state.speed_ratio or 0)                     -- 멈추면 다리도 멈춘다
    end
    state.hurt_new = false
    player:update(dt)
end

-- 처치: 죽음 클립이 있으면 잔상 전용 새 플레이어(처음부터 한 번), 없으면 nil (잔상은 코드 모션)
function SheetBodies.die(monster)
    local id = art(monster) .. "_death"
    if not SheetAtlas.has(id) then
        return nil
    end
    return SheetAnimPlayer(id)
end

-- 몬스터 몸. 발 = (x, y), size = 코드 몸 한 변(px), pose = ui/EntityMotion 포즈(pose.sheet = 플레이어).
-- tint = 색 곱, outline = 등급 윤곽선(ui/OutlineShader.style) 또는 nil. 그렸으면 true
function SheetBodies.draw_monster(x, y, size, pose, tint, outline)
    local player = pose and pose.sheet
    if player == nil or not SheetAtlas.has(player.id) then
        return false
    end
    local alpha = pose.alpha or 1
    local function paint()
        SheetAtlas.draw_player(player, 0, 0, { size = size })
    end
    LG.push()
    LG.translate(x + (pose.dx or 0), y + (pose.dy or 0))
    LG.rotate(pose.rot or 0)
    LG.scale(pose.sx or 1, pose.sy or 1)
    if outline ~= nil then
        OutlineShader.around(paint, outline.width, outline)
    end
    if pose.flash then
        LG.setColor(1, 1, 1, alpha)
        SpriteBank.paint_silhouette(paint)
    else
        LG.setColor(tint[1], tint[2], tint[3], alpha)
        paint()
    end
    if (pose.glow_alpha or 0) > 0.01 then                            -- 방벽 공격 예비 동작의 붉은 기운
        local glow = pose.glow_color
        LG.setBlendMode("add")
        LG.setColor(glow[1], glow[2], glow[3], 0.55 * pose.glow_alpha * alpha)
        paint()
        LG.setBlendMode("alpha")
    end
    LG.pop()
    LG.setColor(1, 1, 1, 1)
    return true
end

return SheetBodies

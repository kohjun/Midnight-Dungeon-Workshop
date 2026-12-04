-- ui/SheetBodies.lua
-- 밤 레인의 몸을 격자 스프라이트 시트로 그린다 (규격 data/battle_anim.lua · 재생 systems/SheetAnimPlayer · 그리기 ui/SheetAtlas).
-- 클립 시트가 assets/anim 에 있으면 그리고 true, 없으면 false → 호출 측(ui/LaneHero · ui/LaneView)이 지금의 코드 모션
-- (원화 + 메시 변형 · 코드 실루엣 · 도형)을 그린다. 그래서 빈 assets/anim · --missing-assets 는 예전 화면 그대로다.
--   주인공 : hero_block / hero_attack (선딜 · 실제 피해 · 복귀에 맞춰 재생) / hero_walk · hero_run (이동 거리) / hero_idle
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
local SOCKETS = require("data.hero_sockets")
local Draw = require("ui.Draw")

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
    elseif motion.speed > BATTLE.play.moving then
        local threshold = current and current.id == "hero_run" and 0.72 or 0.9
        if motion.speed > ART.hero.height * threshold and SheetAtlas.has("hero_run") then return "hero_run" end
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
    local player = player_for(state, "player", id)
    player:set_speed(1)
    if id == "hero_attack" then
        -- 예측이 바뀌어도 타격 전에 접촉 프레임으로 넘어가지 않는다.
        local fps = player.spec.fps
        local hit = (event_time(player.spec, "hit") or 0) * fps
        local frame = hit
        if motion.phase == "windup" then
            frame = math.min(hit - 0.001, hit * motion.windup)
        elseif motion.phase == "recover" then
            frame = hit + 3 + (player.spec.frame_count - hit - 4) * math.min(1, motion.timer / ANIM.hero.motion.recover)
        elseif state.phase == "strike" then
            frame = hit + math.min(2, 3 * motion.timer / ANIM.hero.motion.strike)
        end
        player:seek((frame + 0.00001) / fps)
    elseif id == "hero_walk" or id == "hero_run" then
        -- 발이 바닥에 닿은 동안의 원화 좌표상 이동량. 걷기↔달리기 전환에도 같은 발을 이어 간다.
        local distance = (motion.stride - (state.stride or motion.stride)) * ANIM.hero.motion.stride
        local cycle = (id == "hero_run" and 588 or 420) / 585
        state.step = ((state.step or 0) + distance / cycle) % 1
        player:seek(state.step * player:duration())
    else
        player:update(dt)
    end
    state.phase, state.stride = motion.phase, motion.stride
end

-- ui/LaneHero 가 변환(돌아섬)을 건 상태에서. 발 = (x, feet_y), height = 코드 실루엣 키. 그렸으면 true
function SheetBodies.draw_hero(state, x, feet_y, height, facing, aura)
    if not state.drawable or state.player == nil then
        return false
    end
    LG.setColor(1, 1, 1, 1)
    local p = state.player
    local drawn = SheetAtlas.draw_player(p, x, feet_y, { size = height, flip = facing < 0 })
    local point = SOCKETS[p.id] and SOCKETS[p.id][p.frame]
    if drawn and aura and point then
        local size = height * p.spec.scale / (p.id == "hero_attack" and 240/154 or p.id == "hero_run" and 192/140 or 1.15)
        local hx, hy = x + point[1]*size*facing, feet_y + point[2]*size
        local hit = state.phase == "strike"
        Draw.glow(hx, hy, size * (hit and 0.26 or 0.16), aura, hit and 0.85 or 0.52)
        Draw.glow(x + point[3]*size*facing, feet_y + point[4]*size, size * 0.13, aura, 0.39)
    end
    return drawn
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
    if state.phase == "windup" or state.phase == "lunge" or (state.follow_through or 0) > 0 then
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
        local hit = event_time(player.spec, "hit")
        if hit and (state.follow_through or 0) > 0 then
            if state.just_hit then player:seek(hit) end
            player:set_speed(1)
        elseif changed then                                         -- hit 프레임이 방벽에 닿는 순간에 오게
            local lead = state.attack_eta or ((state.phase == "windup" and WALL.windup - state.timer or 0) + WALL.lunge
                - (state.phase == "lunge" and state.timer or 0))
            player:set_speed((hit ~= nil and lead > 0.02) and hit / lead or 1)
            dt = 0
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
    LG.setColor(tint[1], tint[2], tint[3], alpha)
    paint()
    if pose.flash then SpriteBank.hit_light(paint, alpha, pose.flash_amount) end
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

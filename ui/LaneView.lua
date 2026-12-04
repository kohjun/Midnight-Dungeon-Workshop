-- ui/LaneView.lua
-- 밤 화면 오른쪽 와이드 전투 레인 (LAYOUT.night.lane): 별 하늘·먼 산·달, 지평선 아래 돌길(몬스터가 걷는 field),
-- 오른쪽 던전 포탈(portal 스프라이트, 몬스터가 여기서 나온다), 왼쪽 공방 방벽(내구도 색), 몬스터, 새벽까지 진행 막대.
-- 몬스터는 스프라이트(원화 → 생성 스프라이트, 피격 반동·점멸)가 있으면 그것, 없으면 ui/MonsterShapes 도형.
-- 감전 스파크와 보스 상태(보호막·면역·강탈 골드·이름·체력)를 겹쳐 그린다. 투사체·광선은 ui/AttackEffects.
-- 움직임은 ui/EntityMotion 의 포즈(보행·방벽 공격 예비 동작/돌진·피격 점멸·넉백, 메시 변형 프리셋)를 받아 그리고,
-- 방벽에 부딪힌 몬스터의 잔상(타격 스쿼시 → 물러나며 사라짐)도 여기서 그린다. 포탈에는 마나 소용돌이(ui/AmbientEffects).
-- 바닥의 그림자 위에 주인공과 몬스터를 발 위치 순으로 겹치고, 그 위에 마력 파동 · 망치 궤적 · 룬 방패를 그린다.

local Viewport = require("core.Viewport")
local I18n = require("systems.I18n")
local Draw = require("ui.Draw")
local ThreatLook = require("ui.ThreatLook")
local BuffIcons = require("ui.BuffIcons")
local LaneRangeMarker = require("ui.LaneRangeMarker")
local SpriteBank = require("ui.SpriteBank")
local SpriteCatalog = require("ui.SpriteCatalog")
local SheetBodies = require("ui.SheetBodies")
local Frame = require("ui.Frame")
local MonsterShapes = require("ui.MonsterShapes")
local MonsterAttack = require("ui.MonsterAttack")
local AmbientEffects = require("ui.AmbientEffects")
local LaneScenery = require("ui.LaneScenery")
local LaneDepth = require("ui.LaneDepth")
local LaneArrival = require("ui.LaneArrival")
local LaneWeather = require("ui.LaneWeather")
local MidBossView = require("ui.MidBossView")
local OutlineShader = require("ui.OutlineShader")
local MidRoleView = require("ui.MidRoleView")
local DawnBar = require("ui.DawnBar")
local StatusVfx = require("ui.StatusVfx")
local LAYOUT = require("data.layout")
local UI = require("data.ui")

local LaneView = {}

local C = UI.color
local SIZE = UI.font_size
local LG = love.graphics
local NIGHT = LAYOUT.night
local PORTAL_GLOW = { 0.72, 0.3, 0.95 }
local BURN_COLOR = { 1.0, 0.5, 0.15 }
local SLOW_COLOR = { 0.55, 0.85, 1.0 }
local SHOCK_COLOR = { 0.6, 0.8, 1.0 }
local IMMUNITY_COLORS = { physical = { 0.8, 0.8, 0.85 }, elemental = { 0.55, 0.75, 1.0 } }
local WHITE = { 1, 1, 1 }
local SPRITE_SCALE = 2.9     -- 스프라이트 한 변 = 몬스터 반경 × 배율
local NO_GHOSTS = {}

-- 오른쪽 던전 포탈 (몬스터가 여기서 쏟아져 나온다)
local function draw_portal(time)
    local portal, field = NIGHT.portal, NIGHT.field
    local cy = field.y + field.h / 2 - portal.size * 0.18
    Draw.glow(portal.x, cy, portal.size * 0.75, PORTAL_GLOW, 0.55 + 0.15 * math.sin(time * 3))
    local image = SpriteBank.image("building_portal")
    if image ~= nil then
        SpriteBank.draw_fit(image, portal.x, cy, portal.size)
    else
        Draw.set_color(PORTAL_GLOW, 0.9)
        LG.ellipse("fill", portal.x, cy, portal.size * 0.22, portal.size * 0.36, 32)
    end
    AmbientEffects.draw_vortex(portal.x, cy + portal.size * 0.06, portal.size, time)
end

local function draw_wall(workshop)
    local wall = NIGHT.wall
    local ratio = workshop.hp / workshop.max_hp
    Draw.set_color(Draw.lerp_color(C.danger, C.wall, ratio))
    LG.rectangle("fill", wall.x, wall.y + 30, wall.w, wall.h - 30)
    for x = wall.x, wall.x + wall.w - 10, 16 do                -- 총안
        LG.rectangle("fill", x, wall.y + 12, 10, 20)
    end
    Draw.set_color({ 0, 0, 0 }, 0.35)
    for row = 0, math.floor(wall.h / 18) - 2 do
        local y = wall.y + 30 + row * 18
        LG.line(wall.x, y, wall.x + wall.w, y)
        LG.line(wall.x + (row % 2) * 9 + 6, y, wall.x + (row % 2) * 9 + 6, y + 18)
    end
    Draw.set_color({ 0.03, 0.02, 0.025 })
    LG.setLineWidth(4)
    LG.line(wall.x + wall.w, wall.y + 30, wall.x + wall.w, wall.y + wall.h)
end

local function body_color(monster)
    if monster.flash > 0 then
        return { 1, 1, 1 }
    end
    local color = monster.spec.color
    if monster:is_slowed() then
        color = Draw.lerp_color(color, SLOW_COLOR, 0.5)
    end
    if monster:is_burning() then
        color = Draw.lerp_color(color, BURN_COLOR, 0.35)
    end
    return color
end

-- 스프라이트용 색 곱: 평소 흰색(위협이 오를수록 붉게), 둔화·화상·감전이면 물든다
local function sprite_tint(monster)
    local color = monster.spec.tint or WHITE          -- 중간 보스 고유 색조
    color = ThreatLook.tint(color, monster)           -- 날마다 강해지는 마물: 붉게 (ui/ThreatLook)
    if monster:is_slowed() then
        color = Draw.lerp_color(color, SLOW_COLOR, 0.5)
    end
    if monster:is_burning() then
        color = Draw.lerp_color(color, BURN_COLOR, 0.4)
    end
    if monster:is_shocked() then
        color = Draw.lerp_color(color, SHOCK_COLOR, 0.3)
    end
    return color
end

-- 보스 상태: 붉은 보호막 · 면역 오라와 표식 · 강탈한 골드 · 이름과 체력 막대
local function draw_boss_status(monster, time)
    local r, x, y = monster.radius * NIGHT.sprite_scale, monster.x, monster.y
    if monster.shield_time > 0 then
        local pulse = 0.5 + 0.3 * math.sin(time * 10)
        Draw.set_color(C.danger, 0.18 * pulse + 0.1)
        LG.circle("fill", x, y, r * 1.55, 32)
        Draw.set_color(C.danger, pulse)
        LG.setLineWidth(3)
        LG.circle("line", x, y, r * 1.55, 32)
    end
    if monster.immunity ~= nil then
        local color = IMMUNITY_COLORS[monster.immunity]
        Draw.set_color(color, 0.22 + 0.1 * math.sin(time * 4))
        LG.circle("fill", x, y, r * 1.35, 28)
        Draw.shadow_text(I18n.t("boss.immune_" .. monster.immunity), x - 70, y - r * 2.9, 140, "center", "label", color)
    end
    local state = monster.pattern
    if state ~= nil and state.stolen ~= nil and state.stolen > 0 then
        Draw.shadow_text(I18n.t("boss.stolen", { amount = state.stolen }), x - 70, y - r * 2.9, 140, "center", "label", C.gold)
    end
    Draw.text(I18n.t("monsters." .. monster.type_id), x - 70, y + r + 6, 140, "center", SIZE.tiny, C.danger)
    Draw.bar(x - r, y - r * 2.2, r * 2, 6, monster.hp / monster.max_hp, C.danger)
end

-- 그림 크기 = 충돌 반경 × sprite_scale (밸런스와 무관하게 크게 보이도록). pose: ui/EntityMotion 포즈 또는 nil.
-- 중간급 · 보스급은 등급 윤곽선(ui/OutlineShader)을 그림 아래에 깐다
local function draw_body(monster, x, y, r, pose, time)
    local outline = OutlineShader.style(monster:rank(), time)
    if SheetBodies.draw_monster(x, y + r * 0.95, r * SPRITE_SCALE, pose, sprite_tint(monster), outline) then
        return                                  -- 격자 스프라이트 시트 (assets/anim — 있을 때만, 발 = 그림자 자리)
    end
    local image, art = SpriteCatalog.monster_image(monster)
    if image ~= nil then
        local flash = pose and pose.flash or (not pose and monster.flash > 0)
        if pose then pose.foot_offset = 1.2 / SPRITE_SCALE end
        SpriteBank.draw_monster(image, monster, x, y - r * 0.25, r * SPRITE_SCALE, sprite_tint(monster), flash, art, pose, outline)
        return
    end
    LG.push()                                   -- 도형 폴백도 같은 포즈(위치·기울기·스쿼시)를 따른다
    LG.translate(x + (pose and pose.dx or 0), y + (pose and pose.dy or 0))
    LG.rotate(pose and pose.rot or 0)
    LG.scale(pose and pose.sx or 1, pose and pose.sy or 1)
    local color = (pose and pose.flash) and { 1, 1, 1 } or body_color(monster)
    local function shape() MonsterShapes.draw(monster.spec.shape, 0, 0, r, math.sin(monster.anim * 9), color) end
    if outline ~= nil then OutlineShader.around(shape, outline.width, outline) end
    shape()
    LG.pop()
end

local function draw_monster(monster, time, r, pose)
    local x, y = monster.x, monster.y
    local boss = monster:is_boss()
    local px = x + (pose and pose.dx or 0)
    LG.push()
    LG.translate(0, LaneDepth.offset(monster))
    if boss then
        Draw.set_color(C.danger, 0.14 + 0.08 * math.sin(time * 4))
        LG.circle("fill", px, y, r * 1.6, 28)
    end
    if monster:is_midboss() or monster.spec.lord then -- 중간 보스 · 분기 군주: 붉은/보라/초록 잉크 오라 (ui/MidBossView)
        MidBossView.aura(monster, px, y, r, time)
    end
    if pose and pose.glow_alpha > 0.01 then           -- 방벽 공격 예비 동작: 붉은 기운
        Draw.glow(px, y, r * 1.8, pose.glow_color, 0.7 * pose.glow_alpha)
    end
    draw_body(monster, x, y, r, pose, time)
    MonsterAttack.draw(monster, px, y, r, pose)
    BuffIcons.auras(monster, px, y, r, time)          -- 패치 E 버프: 보호막 · 붉은 기운 · 방패 테두리
    StatusVfx.draw(monster, time)
    LG.pop()
end

local function draw_status(monster, time)
    local r = monster.radius * NIGHT.sprite_scale * ThreatLook.scale(monster)
    local x, y, boss = monster.x, monster.y, monster:is_boss()
    LG.push()
    LG.translate(0, LaneDepth.offset(monster))
    local bar_y = boss and y - r * 2.2 or y - r * 1.6
    if boss then
        draw_boss_status(monster, time)
    elseif monster.hp < monster.max_hp then
        Draw.bar(x - r, bar_y, r * 2, 4, monster.hp / monster.max_hp, C.danger)
    end
    BuffIcons.icons(monster, x, bar_y - 1, time)                       -- 체력 막대 위 버프 아이콘
    BuffIcons.telegraph(monster, x, y, r, time)                       -- 시전 예고: 몸 둘레 파편이 안쪽으로 빨려 든다
    LG.pop()
end

local function draw_actors(monsters, motion, time, arrival)
    local hero = motion and motion.hero
    local ghosts = motion and motion:ghosts() or NO_GHOSTS
    local list = LaneDepth.order(monsters, ghosts, hero)
    for _, actor in ipairs(list) do
        local monster, r = monsters[actor.index], actor.radius
        if monster then
            actor.pose = motion and motion:pose(monster, time, actor.pose or {})
            local x = monster.x + (actor.pose and actor.pose.dx or 0)
            ThreatLook.draw_glow(monster, x, actor.feet - r * 0.95, r, time)
            LaneScenery.contact_shadow(x, actor.feet, r, actor.pose and actor.pose.shadow_scale or 1)
            BuffIcons.telegraph_ground(monster, x, actor.feet, r, time)
        elseif actor.index > #monsters + #ghosts then
            LaneScenery.contact_shadow(actor.x, actor.feet, actor.height * 0.33, 1)
        end
    end
    for _, actor in ipairs(list) do
        local monster, ghost = monsters[actor.index], ghosts[actor.index - #monsters]
        if monster then
            local reveal = arrival and arrival.boss == monster and arrival.push > 0
            if reveal then
                LG.push()
                LaneArrival.zoom(monster.x, actor.feet, arrival.push)
            end
            draw_monster(monster, time, actor.radius, actor.pose)
            if reveal then LG.pop() end
        elseif ghost then
            local pose = motion:ghost_pose(ghost, time)
            local y = ghost.y + LaneDepth.offset(ghost.monster)
            if pose.glow_alpha > 0 then
                Draw.glow(ghost.x + pose.dx, y, actor.radius * 1.6, pose.glow_color, 0.6 * pose.glow_alpha)
            end
            draw_body(ghost.monster, ghost.x, y, actor.radius, pose, time)
        else
            hero:draw(time)
        end
    end
end

-- motion: ui/EntityMotion (없으면 포즈 없이 정지 그림)
function LaneView.draw(workshop, time, motion, ambient)
    local lane = NIGHT.lane
    local combat = workshop.combat
    Viewport.set_scissor(lane.x, lane.y, lane.w, lane.h)
    local arrival = LaneArrival.sample(combat, time)
    LG.push()
    if arrival then LaneArrival.zoom(arrival.x, arrival.y, arrival.push * 0.6) end
    if not LaneScenery.draw_background(lane) then      -- 원화 배경·건물(ui/LaneScenery), 없으면 코드 배경
        LaneScenery.draw_fallback(lane, time)
    end
    LG.pop()
    local hit = motion and motion.wall_hit or 0
    LaneScenery.draw_lights(combat, time, hit)
    LG.push()
    if arrival then LaneArrival.zoom(arrival.x, arrival.y, arrival.push * 1.45) end
    if not LaneScenery.draw_portal(time) then
        draw_portal(time)
    end
    if ambient ~= nil and ambient.draw_portal_embers ~= nil then
        ambient:draw_portal_embers()
    end
    LG.pop()
    LaneWeather.draw(workshop, time)
    if arrival then LaneArrival.focus(arrival) end
    local building = LaneScenery.draw_workshop(time, hit)
    LaneRangeMarker.draw(workshop, time)                -- 바닥의 사거리 한계선 (몬스터 발밑)
    draw_actors(combat.monsters, motion, time, arrival)
    for _, monster in ipairs(combat.monsters) do        -- 버프 시전 먹선 리본 (시전자 → 대상)
        draw_status(monster, time)
        BuffIcons.links(monster, time, monster.radius * NIGHT.sprite_scale * ThreatLook.scale(monster))
    end
    MidRoleView.draw(combat, time)                      -- 포격술사 보라 충전 예고 · 날아가는 균열탄
    if motion ~= nil then
        motion.hero:draw_effects(time)
    end
    MidBossView.draw_overlay(combat, lane, time)        -- 중간 보스 전용 이름·체력 바 + 출현 경고 배너
    if building then
        LaneScenery.draw_ward(time, hit, motion and motion.wall_hit_y)
    else
        draw_wall(workshop)
    end
    Viewport.set_scissor()
    Frame.border(lane.x, lane.y, lane.w, lane.h, "iron")
    DawnBar.draw(combat, time)                          -- 새벽 진행 막대: 달 → 해 · 웨이브 눈금 · 남은 시간 / 소탕 시간
    local speed = LAYOUT.buttons.speed                           -- 밤 전투 중 설정을 열면 전투가 멈춘다는 안내
    Draw.label_text(I18n.t("lane.pause_hint"), lane.x, speed.y + speed.h + 4, lane.w - 8, "right", SIZE.tiny, C.text_dim)
end

LaneView.SPRITE_SCALE = SPRITE_SCALE     -- 개발 도구(스모크 도감 이미지)용

return LaneView

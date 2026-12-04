-- ui/LaneHero.lua
-- 밤 전투 레인의 주인공 (수치 data/animations.lua 의 hero · 배치 data/art.lua 의 hero, 그림 ui/LaneHeroArt).
-- 공방주는 검사가 아니다 — 진열장 공명 회로(ui/ConduitView)의 마력이 문 앞에서 공명 건틀릿과 망치를 든 주인공에게 흘러들고,
-- 주인공은 그 힘으로 망치를 휘두른다(근접만 — 원거리로 쏘지 않는다). 주인공의 실제 전투(밤이 시작되면 공방 문을 나서 돌길 좌우
-- 자동 요격 · 근접 타격 · 방어 · 반격 · 장비 마모)는
-- systems/HeroCombat · LaneHeroAI 가 하고, 여기서는 그 위치(x · facing · moving)와 이벤트에 맞춰 포즈와 효과만 만든다
-- (ui/EntityMotion 이 소유 · 갱신, ui/LaneView 가 발 위치에 맞춰 그린다). 왼쪽(방벽 쪽)으로 달릴 때는 좌우로 뒤집는다.
-- 몸놀림은 ui/LaneHeroMotion: 보이는 위치는 실제 위치를 스프링으로 따라가고, 걸음은 움직인 거리로 진행하며(멈추면 다리도 멈춘다),
-- 속도에 비례해 앞으로 기울고, 돌아설 때 잠깐 오므라든다. 타격은 선딜(뒤로 젖혀 망치를 당긴다) → 타격(앞으로 급가속) →
-- 후딜(탄성 복귀) 3단계.
--   대기      : protagonist_idle + 미세한 호흡. 장착한 무기(장비창 무기 칸) — 없으면 진열장 최고 강화 유물 — 의 속성 색으로
--               망치 끝과 건틀릿에 오라가 감돈다 (focus)
--   근접 내려찍기 : combat:hero_strike — 주인공이 장착 무기로 방벽 앞 마물을 실제로 칠 때 protagonist_attack 으로
--               그 마물에게 먹선 타격을 남긴다 (패치 F — 붓터치 궤적 · 짧은 먹선 임팩트 균열 · 각진 파편 · 잉크 비말,
--               ui/InkRecipes.hero_strike — 반격은 방어 포즈를 유지한 채 타격만)
--   방어      : combat:hero_guard 이면 protagonist_block + 황금 룬 방패 파동
-- 원화가 없으면 코드 실루엣으로 같은 포즈·효과가 그대로 돈다. 격자 스프라이트 시트(assets/anim 의 hero_* — ui/SheetBodies)가
-- 있으면 몸은 그 클립으로 그린다 (선딜에 맞춰 hero_attack 의 hit 프레임이 실제 타격 순간에 온다).

local Class = require("lib.classic")
local EventBus = require("core.EventBus")
local RNG = require("core.RNG")
local Grid = require("systems.Grid")
local LaneHeroArt = require("ui.LaneHeroArt")
local LaneHeroMotion = require("ui.LaneHeroMotion")
local LaneDepth = require("ui.LaneDepth")
local SheetBodies = require("ui.SheetBodies")
local IdleSwayShader = require("ui.IdleSwayShader")
local ANIM = require("data.animations")
local ART = require("data.art")
local ITEMS = require("data.items")
local LAYOUT = require("data.layout")
local LANE = require("data.hero").lane

local LaneHero = Class:extend()

local SPEC = ANIM.hero
local HERO = ART.hero
local NIGHT = LAYOUT.night
local WALL_X = NIGHT.wall.x + NIGHT.wall.w

-- 발 중심 x, 발바닥 y, 키, facing(1 = 오른쪽). workshop 을 주면 지금 돌길 위 위치 (systems/LaneHeroAI), 없으면 방벽 앞 대기 지점
function LaneHero.anchor(workshop)
    local ai = workshop and workshop.combat and workshop.combat.hero and workshop.combat.hero.ai
    if ai ~= nil then
        return ai.x, HERO.ground_y, HERO.height, ai.facing
    end
    return WALL_X + HERO.x_offset, HERO.ground_y, HERO.height, 1
end

-- 지금 달리는 중인가
function LaneHero.moving(workshop)
    local ai = workshop and workshop.combat and workshop.combat.hero and workshop.combat.hero.ai
    return ai ~= nil and ai.moving
end

-- 주인공이 동조하는 유물: 장착한 무기 → 진열장에서 가장 높이 강화된 작동 중인 유물 (같으면 앞 칸, 없으면 nil)
function LaneHero.focus(workshop)
    local inventory = workshop.inventory
    local weapon = workshop:hero_gear().weapon
    if weapon ~= nil and not weapon:is_worn_out() then
        return weapon
    end
    local best = nil
    for index = 1, Grid.SIZE do
        local item = inventory:get("grid", index)
        if item ~= nil and not item:is_worn_out() and (best == nil or item.level > best.level) then
            best = item
        end
    end
    return best
end

function LaneHero:new(fx, workshop)
    self._fx = fx
    self._workshop = workshop
    self._rng = RNG.stream("fx")
    self.motion = LaneHeroMotion()
    self:reset()
    local function on(event, handler)
        EventBus.subscribe(event, handler, { owner = self, priority = -100 })
    end
    on("combat:hero_strike", function(p) self:_struck(p) end)
    on("combat:hero_guard", function(p) self:_guard(p) end)
    on("phase:night_started", function() self:reset() end)
end

function LaneHero:destroy()
    EventBus.unsubscribe_owner(self)
end

function LaneHero:reset()
    self.pose, self.action = "idle", nil          -- pose: "idle" | "attack" | "block" · action: "cast" | "melee" | "block"
    self._pose_time, self._pose_total = 0, 1
    self._cooldown, self._melee_cooldown = 0, 0
    self.flash = 0                                -- 유물이 쏠 때 스치는 황금 마력 섬광 1 → 0
    self.waves, self.smashes, self.shields = {}, {}, {}
    self._guard_facing = nil
    self.sheet = {}
    if self.motion ~= nil then
        self.motion:reset(nil)
    end
end

-- 지금 오라 색 (동조하는 유물의 속성 색)
function LaneHero:color()
    local item = LaneHero.focus(self._workshop)
    return item and ITEMS.elements[item.element].color or SPEC.default_color
end

function LaneHero:_strike(pose, action, time)
    self.pose, self.action, self._pose_time, self._pose_total = pose, action, time, time
end

-- 주인공이 방벽 앞 마물을 쳤다 (systems/HeroCombat): 근접 망치 내려찍기 궤적. 반격이면 방어 포즈는 그대로 둔다
function LaneHero:_struck(p)
    local monster = p.monster
    local hero_x = p.hero_x or LaneHero.anchor(self._workshop)
    local facing = monster.x >= hero_x and 1 or -1
    local y = monster.y + LaneDepth.offset(monster)
    if not p.counter then
        self:_strike("attack", "melee", SPEC.melee.pose_time)
        self.motion:strike(monster.x, y, facing)
    end
    local size = monster.radius * NIGHT.sprite_scale
    local color, fx = self:color(), self._fx
    self.smashes[#self.smashes + 1] = { x = monster.x, y = y, size = size, life = SPEC.melee.arc_time, color = color }
    if fx ~= nil and fx.ink_fx ~= nil then           -- 패치 F: 붓터치 궤적 · 먹선 임팩트 · 각진 파편 · 잉크 비말 (ui/InkRecipes)
        fx:ink_fx("hero_strike", monster.x, y, { size = size, facing = facing, color = color, crit = p.crit })
    end
end

-- 공방주가 실제로 피해를 막았다. 방어 직후 달려 나가도 방패 방향은 고정한다.
function LaneHero:_guard(p)
    self:_strike("block", "block", SPEC.block.pose_time)
    if self.sheet.player and self.sheet.player.id == "hero_block" then self.sheet.player:restart() end
    local x = LaneHero.anchor(self._workshop)
    self._guard_facing = p.monster.x >= x and 1 or -1
    self.shields[#self.shields + 1] = { life = SPEC.block.shield_time, facing = self._guard_facing }
end

local function age(list, dt)
    for i = #list, 1, -1 do
        list[i].life = list[i].life - dt
        if list[i].life <= 0 then
            table.remove(list, i)
        end
    end
end

function LaneHero:update(dt)
    self._cooldown = math.max(0, self._cooldown - dt)
    self._melee_cooldown = math.max(0, self._melee_cooldown - dt)
    self.flash = math.max(0, self.flash - dt / SPEC.flash)
    if self._pose_time > 0 then
        self._pose_time = self._pose_time - dt
        if self._pose_time <= 0 then
            self.pose, self.action = "idle", nil
        end
    end
    age(self.waves, dt)
    age(self.smashes, dt)
    age(self.shields, dt)
    local hero = self._workshop.combat and self._workshop.combat.hero
    self.motion:update(dt, hero and hero.ai, hero)
    SheetBodies.update_hero(self.sheet, dt, self.pose, self.motion)
end

-- 방어 포즈의 뒤로 밀림 (공격의 앞뒤 움직임은 LaneHeroMotion 의 3단계)
function LaneHero:_lean()
    if self.action ~= "block" then
        return 0
    end
    return -SPEC.block.recoil * math.sin(math.pi * (1 - math.max(0, self._pose_time) / self._pose_total))
end

-- 시트와 원화에 같은 접지점(그림자·깊이 정렬·방패)을 제공한다.
function LaneHero:feet()
    local x, y, height, facing = LaneHero.anchor(self._workshop)
    local motion = self.motion
    local direction = self.action == "block" and self._guard_facing or (motion.x and motion.facing)
    return motion.x or x, motion.ground_y or y, height, direction or facing
end

function LaneHero:draw(time)
    local x, ground_y, height, facing = self:feet()
    local ai = self._workshop.combat and self._workshop.combat.hero and self._workshop.combat.hero.ai
    local running = ai ~= nil and (ai.mode == "fight" or ai.mode == "defend")
    local gait = running and SPEC.run or SPEC.walk
    local full = LANE.speed * NIGHT.field_scale * (running and 1 or LANE.advance)
    local m = self.motion:pose(full, gait.hop * height)
    m.running = running
    if SheetBodies.draw_hero(self.sheet, x, ground_y, height, facing, self:color()) then
        return                                        -- 격자 시트: 몸짓은 클립이 맡고 위치만 따른다 (튀어 오름 · 기울기 없음)
    end
    -- 부분 흔들림 셰이더가 돌면 몸 전체를 늘이는 호흡은 쓰지 않는다 (ui/IdleSwayShader — 머리카락 · 옷자락만)
    local breathe = IdleSwayShader.active() and 0 or SPEC.breathe.amount * math.sin(time * SPEC.breathe.speed)
    local sprite = self.pose == "block" and "block" or (self.pose == "attack" and "attack" or m.sprite)
    local feet_y = ground_y + m.hop
    local dx = (self:_lean() + m.dx) * facing
    m.target_dx = self.motion.target_x and (self.motion.target_x - x - dx) * facing
    m.target_dy = self.motion.target_y and self.motion.target_y - feet_y
    love.graphics.push()
    love.graphics.translate(x, feet_y)
    love.graphics.rotate(m.tilt * facing)
    love.graphics.scale(m.sx, m.sy)
    love.graphics.translate(-x, -feet_y)
    LaneHeroArt.figure(sprite, x, feet_y, height, time, {
        dx = dx, breathe = breathe, aura = self:color(), flash = self.flash, facing = facing, motion = m, shadow = false,
    })
    love.graphics.pop()
end

-- 몬스터 위에 그린다: 마력 파동 · 룬 방패 (타격 먹선 이펙트는 ui/Effects 의 fx.ink)
function LaneHero:draw_effects(time)
    local x, ground_y, height, facing = self:feet()
    local gx, gy = LaneHeroArt.point("attack", "gauntlet", x, ground_y, height, facing)
    for _, wave in ipairs(self.waves) do
        love.graphics.push()                                  -- 파동은 주인공이 보는 쪽으로
        love.graphics.translate(gx, gy)
        love.graphics.scale(facing, 1)
        LaneHeroArt.wave(0, 0, 1 - wave.life / SPEC.cast.wave_time, wave.color, SPEC.cast.wave_reach)
        love.graphics.pop()
    end
    for _, shield in ipairs(self.shields) do
        love.graphics.push()
        love.graphics.translate(x, ground_y)
        love.graphics.scale(shield.facing, 1)
        LaneHeroArt.shield(height * 0.2, -height * 0.55, 1 - shield.life / SPEC.block.shield_time,
            SPEC.block.shield_radius, time)
        love.graphics.pop()
    end
end

return LaneHero

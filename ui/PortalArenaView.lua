-- ui/PortalArenaView.lua
-- 포탈 내부 결투장 그리기 (states/PortalBattleState 가 소유 — 규칙 계산 없음, 상태는 systems/PortalCombat).
--   배경   : assets/backgrounds/portal_arena.png 를 화면을 덮게(비율 유지) 깐다 (data/art.lua 의 portal_arena). 없으면 코드로 그린
--            보랏빛 석교 — 달 · 먼 폐허 실루엣 · 돌바닥 이음매 · 난간
--   예고   : 바닥에 납작한 잉크색 장판 — 가로 레인(돌진 · 파동: 띠가 보스 쪽에서부터 차오르고, 파동이면 앞머리가 지나간다) ·
--            원형 장판(타원 — 안쪽이 차오르고 다 차면 터진다, 주인공을 쫓는 장판은 점선 맥동) · 부채꼴 조준선
--   몸체   : 주인공 · 보스 · 보스 탄 · 주인공 탄을 발끝 Y 순서로(Y-소팅) — 그림자를 먼저 모두 깔고 몸을 그린다 (ui/PortalFigures)
--   잔상   : 구르기 중 어두운 먹칠 잔상 / 번쩍임: flash_boss · flash_hero (ui/FeedbackPortal 이 부른다)
--   공명   : 필살기 발동 순간(freeze)과 영체가 나는 동안 화면을 어둡게(feel.ultimate_dim) 깔고 그 위에 영체(systems/PortalResonance 의
--            spirits — 등 뒤 줄 → 보스, ui/PortalFigures.spirit)를 그린다. 되받아친 탄은 황금빛 궤적(ui/PortalFigures.bullet)

local Class = require("lib.classic")
local Draw = require("ui.Draw")
local PortalFigures = require("ui.PortalFigures")
local BuffIcons = require("ui.BuffIcons")
local Physics = require("systems.PortalPhysics")
local ART = require("data.art")
local PORTAL = require("data.portal_combat")
local ITEMS = require("data.items")
local LAYOUT = require("data.layout")

local PortalArenaView = Class:extend()

local LG = love.graphics
local W, H = LAYOUT.screen.w, LAYOUT.screen.h
local INK = { 0.07, 0.03, 0.09 }
local CRIMSON = { 0.95, 0.22, 0.32 }
local VIOLET = { 0.72, 0.46, 1 }
local GHOST_GAP = 0.035

function PortalArenaView:new()
    self._image = nil
    local path = ART.portal_arena.image
    if love.filesystem.getInfo(path) ~= nil then
        local ok, image = pcall(LG.newImage, path, { mipmaps = true })
        if ok then
            image:setFilter("linear", "linear")
            self._image = image
        else
            print("[PortalArenaView] failed to load " .. path .. ": " .. tostring(image))
        end
    end
    self.ghosts, self._ghost_timer = {}, 0
    self.boss_flash, self.hero_flash = 0, 0
end

-- "illustration" | "code" (개발 도구용)
function PortalArenaView:kind()
    return self._image and "illustration" or "code"
end

function PortalArenaView:flash_boss()
    self.boss_flash = 1
end

function PortalArenaView:flash_hero()
    self.hero_flash = 1
end

function PortalArenaView:update(dt, combat)
    self.boss_flash, self.hero_flash = math.max(0, self.boss_flash - dt * 8), math.max(0, self.hero_flash - dt * 6)
    for i = #self.ghosts, 1, -1 do
        local ghost = self.ghosts[i]
        ghost.life = ghost.life - dt
        if ghost.life <= 0 then
            table.remove(self.ghosts, i)
        end
    end
    local hero = combat.hero
    self._ghost_timer = self._ghost_timer - dt
    if hero:pose() == "roll" and self._ghost_timer <= 0 then
        self._ghost_timer = GHOST_GAP
        self.ghosts[#self.ghosts + 1] = { x = hero.x, y = hero.y, facing = hero.facing, life = 0.28 }
    end
end

local function draw_backdrop(self, time)
    if self._image ~= nil then
        local iw, ih = self._image:getDimensions()
        local s = math.max(W / iw, H / ih)
        LG.setColor(1, 1, 1, 1)
        LG.draw(self._image, (W - iw * s) / 2, (H - ih * s) / 2, 0, s, s)
        Draw.set_color({ 0, 0, 0 }, ART.portal_arena.dim)
        LG.rectangle("fill", 0, 0, W, H)
        return
    end
    local _, y1 = Physics.bounds()
    for i = 0, 11 do                                   -- 보랏빛 밤하늘
        Draw.set_color(Draw.lerp_color({ 0.05, 0.03, 0.09 }, { 0.22, 0.09, 0.28 }, i / 11))
        LG.rectangle("fill", 0, i * y1 / 12, W, y1 / 12 + 1)
    end
    Draw.glow(W * 0.66, H * 0.13, 70, { 1, 0.95, 0.85 }, 0.5)
    Draw.set_color({ 0.96, 0.92, 0.84 })
    LG.circle("fill", W * 0.66, H * 0.13, 34, 40)
    Draw.set_color({ 0.12, 0.06, 0.15 })                -- 먼 폐허 · 바위 실루엣
    for i = 0, 7 do
        local x = i * 170 + 30
        LG.polygon("fill", x, y1, x + 40, y1 - 90 - (i % 3) * 30, x + 90, y1 - 40, x + 140, y1)
    end
    Draw.set_color({ 0.17, 0.12, 0.13 })                -- 돌바닥 + 이음매
    LG.rectangle("fill", 0, y1 - 18, W, H - y1 + 18)
    Draw.set_color({ 0.06, 0.04, 0.05 })
    LG.setLineWidth(2)
    for row = 0, 9 do
        local y = y1 + row * row * 4 + row * 10
        LG.line(0, y, W, y)
        for col = 0, 14 do
            local x = col * 92 + (row % 2) * 46
            LG.line(x, y, x - 6, y + row * 8 + 10)
        end
    end
    Draw.set_color({ 0.26, 0.2, 0.2 })                  -- 난간
    LG.rectangle("fill", 0, y1 - 34, W, 18)
    Draw.set_color(VIOLET, 0.08 + 0.03 * math.sin(time))
    LG.rectangle("fill", 0, 0, W, H)
end

local function draw_lane(h, time)
    local a, b = math.min(h.x1, h.x2), math.max(h.x1, h.x2)
    local k = math.min(1, h.t / h.warn)
    local urgent = k > 0.72 and (0.5 + 0.5 * math.sin(time * 28)) or 0
    Draw.set_color(INK, 0.5)
    LG.rectangle("fill", a, h.y - h.half, b - a, h.half * 2)
    local fill_to = h.x1 + (h.x2 - h.x1) * k
    Draw.set_color(CRIMSON, 0.34 + 0.12 * math.sin(time * 14) + 0.16 * urgent)
    LG.rectangle("fill", math.min(h.x1, fill_to), h.y - h.half, math.abs(fill_to - h.x1), h.half * 2)
    if k > 0.05 and k < 1 then                         -- 충전 앞선 발광 띠
        LG.setBlendMode("add")
        Draw.set_color({ 1.0, 0.72, 0.55 }, 0.65 + 0.25 * urgent)
        LG.setLineWidth(4)
        LG.line(fill_to, h.y - h.half, fill_to, h.y + h.half)
        LG.setBlendMode("alpha")
    end
    Draw.set_color(CRIMSON, 0.85 + 0.15 * urgent)
    LG.setLineWidth(2 + urgent)
    LG.line(a, h.y - h.half, b, h.y - h.half)
    LG.line(a, h.y + h.half, b, h.y + h.half)
    if h.front ~= nil then                             -- 파동 앞머리
        Draw.glow(h.front, h.y - 30, h.half * 1.4, VIOLET, 0.7)
        Draw.set_color({ 1, 0.85, 1 }, 0.9)
        LG.setLineWidth(5)
        LG.line(h.front, h.y - h.half - 70, h.front, h.y + h.half)
    end
end

local function draw_circle(h, time)
    local ry = h.r * Physics.SQUASH
    if h.burst ~= nil and h.burst > 0 then             -- 터지는 순간
        local k = 1 - h.burst / 0.35
        Draw.glow(h.x, h.y, h.r * (0.9 + k * 0.4), { 1, 0.55, 0.35 }, 0.55 * (1 - k))
        Draw.set_color({ 1, 0.55, 0.35 }, 0.7 * (1 - k))
        LG.setLineWidth(6)
        LG.ellipse("line", h.x, h.y, h.r * (1 + k * 0.3), ry * (1 + k * 0.3), 40)
        Draw.set_color(VIOLET, 0.35 * (1 - k))
        LG.ellipse("fill", h.x, h.y, h.r, ry, 40)
        return
    end
    local k = math.min(1, h.t / h.warn)
    local urgent = k > 0.75 and (0.5 + 0.5 * math.sin(time * 30)) or 0
    Draw.set_color(INK, 0.45)
    LG.ellipse("fill", h.x, h.y, h.r, ry, 40)
    Draw.set_color(CRIMSON, 0.28 + 0.18 * urgent)
    LG.ellipse("fill", h.x, h.y, h.r * k, ry * k, 40)
    LG.setBlendMode("add")
    Draw.set_color({ 1.0, 0.65, 0.45 }, 0.35 + 0.45 * urgent)
    LG.setLineWidth(2)
    LG.ellipse("line", h.x, h.y, h.r * k, ry * k, 40)
    LG.setBlendMode("alpha")
    local tracking = h.follow ~= nil and h.t <= h.track
    Draw.set_color(CRIMSON, tracking and 0.5 + 0.4 * math.sin(time * 16) or (0.85 + 0.15 * urgent))
    LG.setLineWidth((tracking and 2 or 3) + urgent)
    LG.ellipse("line", h.x, h.y, h.r, ry, 40)
end

local function draw_aim(h)
    local k = math.min(1, h.t / h.warn)
    local base = math.atan2(h.dy, h.dx)
    Draw.set_color(CRIMSON, 0.6 * k)
    LG.setLineWidth(2)
    for i = 1, h.count do
        local angle = base + (i - (h.count + 1) / 2) * h.spread / math.max(1, h.count - 1)
        LG.line(h.x, h.y - 46, h.x + math.cos(angle) * 300, h.y - 46 + math.sin(angle) * 300 * 0.45)
    end
end

local function draw_hazards(combat, time)
    for _, h in ipairs(combat.hazards) do
        if h.kind == "lane" then
            draw_lane(h, time)
        elseif h.kind == "circle" then
            draw_circle(h, time)
        elseif h.kind == "aim" and not h.done then
            draw_aim(h)
        end
    end
end

-- 발끝 Y 순서로 몸체를 모은다
local function bodies(combat, workshop)
    local list = { { y = combat.hero.y, w = 60, kind = "hero" }, { y = combat.boss.y, w = combat.boss.width, kind = "boss" } }
    for _, h in ipairs(combat.hazards) do
        if h.kind == "bullet" and not h.done then
            list[#list + 1] = { y = h.y, w = h.r * 2.4, kind = "bullet", ref = h }
        end
    end
    local weapon = workshop:hero_gear().weapon
    local color = weapon and ITEMS.elements[weapon.element].color or { 1, 0.85, 0.5 }
    for _, shot in ipairs(combat.shots) do
        list[#list + 1] = { y = shot.y, w = 24, kind = "shot", ref = shot, color = color }
    end
    table.sort(list, function(a, b) return a.y < b.y end)
    return list
end

function PortalArenaView:draw(combat, workshop, time)
    draw_backdrop(self, time)
    draw_hazards(combat, time)
    for _, ghost in ipairs(self.ghosts) do             -- 구르기 먹칠 잔상
        Draw.set_color(INK, ghost.life / 0.28 * 0.55)
        LG.ellipse("fill", ghost.x, ghost.y - 60, 26, 52, 20)
    end
    local list = bodies(combat, workshop)
    local boss = combat.boss
    for _, body in ipairs(list) do
        local x = body.kind == "hero" and combat.hero.x or body.kind == "boss" and boss.x or body.ref.x
        if not (body.kind == "boss" and boss.dead) then
            PortalFigures.shadow(x, body.y, body.w * PortalFigures.depth_scale(body.y), body.kind == "boss" and boss.airborne and 0.25 or 0.45)
        end
    end
    if not boss.dead then                               -- 패치 F: 보스 시전 예고 = 발밑 먹선 결계 문양 (몸보다 먼저)
        BuffIcons.telegraph_ground(boss, boss.x, boss.y, boss.width * PortalFigures.depth_scale(boss.y) * 0.75, time)
    end
    for _, body in ipairs(list) do
        if body.kind == "hero" then
            PortalFigures.hero(combat.hero, workshop, time, self.hero_flash)
        elseif body.kind == "boss" and not boss.dead then
            PortalFigures.boss(boss, time, self.boss_flash)
        elseif body.kind == "bullet" then
            PortalFigures.bullet(body.ref, time)
        elseif body.kind == "shot" then
            PortalFigures.shot(body.ref, body.color)
        end
    end
    if not boss.dead then                               -- 패치 E 보스 버프: 몸 둘레 · 머리 위 아이콘 · 시전 링 · 시전 고리
        local s = PortalFigures.depth_scale(boss.y)
        local body_y, head = boss.y - boss.height * s * 0.5, boss.y - boss.height * s - 14
        local rr = boss.width * s * 0.75
        BuffIcons.auras(boss, boss.x, body_y, rr, time)
        BuffIcons.icons(boss, boss.x, head, time)
        BuffIcons.telegraph(boss, boss.x, body_y, rr, time)
        BuffIcons.links(boss, time, rr, body_y)
    end
    local resonance = combat.resonance
    if resonance.freeze > 0 or #resonance.spirits > 0 then       -- 공명 필살기: 암전 위로 영체 일제 사격
        local dim = resonance.freeze > 0 and 1 or 0.6
        Draw.set_color(INK, PORTAL.feel.ultimate_dim * dim)
        LG.rectangle("fill", 0, 0, W, H)
        for _, spirit in ipairs(resonance.spirits) do
            local x, y, k = resonance:spirit_position(spirit)
            PortalFigures.spirit(spirit, x, y, k, time)
        end
    end
end

return PortalArenaView

-- ui/StarRankUp.lua
-- 무기 성급 상승 연출 (Rank-up — evolution:star_up, 수치 data/rank_up.lua). ui/AmbientEffects 가 소유 · 갱신, RunState 가 버튼 위 ·
-- 연출 파티클 아래에 그린다. 규칙 계산 없음.
--   ① 떠오름 : 무기가 칸에서 화면 가운데로 커지며 올라오고 화면이 어두워진다
--   ② 터짐   : 무기 뒤 먹빛 메달 · 회전하는 빛살 · 충격 고리 · 불티 · 흔들림 · 섬광 · 소리 (도달한 성급의 tiers[N] 세기)
--   ③ 별 찍기 : 등급 상한 개수의 별 칸에 1성부터 하나씩 금빛 별이 찍힌다 — 마지막(새 별)은 크게 튀며 불티
--   ④ 제목 "N성" · 아래 성급 키워드 (2 특성 해금 · 3 분기 선택 · 4 액티브 스킬 · 5 궁극) → 머무름 → 흐려짐
-- 4성 이상은 메달 둘레를 도는 금빛 조각(orbit), 5성은 궁극 색 + 역회전 빛살 겹. 연출 중 새 성급이 또 오르면 그 성급으로 다시 시작.
-- StarRankUp.is_busy() — 연출 중이면 스스로 열리는 창(3성 분기 …)이 기다린다 (ui/RunOverlays).

local Class = require("lib.classic")
local EventBus = require("core.EventBus")
local Audio = require("systems.Audio")
local I18n = require("systems.I18n")
local Draw = require("ui.Draw")
local Lettering = require("ui.Lettering")
local ItemRenderer = require("ui.ItemRenderer")
local EvolutionText = require("ui.EvolutionText")
local Slots = require("ui.Slots")
local EVOLUTION = require("data.weapon_evolution")
local RANK = require("data.rank_up")

local StarRankUp = Class:extend()

local LG = love.graphics
local INK = { 0.04, 0.03, 0.03 }
local BRASS = { 0.80, 0.62, 0.30 }
local DIM_STAR = { 0.26, 0.22, 0.18 }
local WHITE = { 1, 1, 1 }
local _live = setmetatable({}, { __mode = "k" })     -- 연출 중인 인스턴스 (is_busy)

local function ease_out(k)
    return 1 - (1 - k) ^ 3
end

function StarRankUp:new(fx, workshop)
    self._fx, self._workshop = fx, workshop
    self._play = nil
    EventBus.subscribe("evolution:star_up", function(p) self:start(p.item, p.star) end, { owner = self, priority = -100 })
end

function StarRankUp:destroy()
    EventBus.unsubscribe_owner(self)
    _live[self] = nil
end

function StarRankUp.is_busy()
    return next(_live) ~= nil
end

function StarRankUp:is_playing()
    return self._play ~= nil
end

-- 그 무기가 지금 보이는 칸의 가운데 · 크기 (안 보이면 화면 가운데에서 시작)
local function origin(workshop, item)
    local area, index = nil, nil
    if workshop ~= nil then
        area, index = workshop.inventory:locate(item)
    end
    if area ~= nil and Slots.is_visible(area) then
        local x, y = Slots.center(area, index)
        return x, y, Slots.item_size(area)
    end
    return RANK.center.x, RANK.center.y, RANK.icon * 0.5
end

-- 성급 연출 시작 (star = 도달한 성급 — 2 ~ 5)
function StarRankUp:start(item, star)
    local tier = RANK.tiers[math.min(star, EVOLUTION.max_star)]
    if tier == nil then
        return
    end
    local again = self._play ~= nil and self._play.item == item
    local x, y, size = origin(self._workshop, item)
    if again then                                        -- 연달아 오르면 가운데에서 바로 다시 터진다
        x, y, size = RANK.center.x, RANK.center.y, RANK.icon * self._play.tier.scale
    end
    local cap = math.max(star, item:max_star())
    self._play = { item = item, star = star, cap = cap, tier = tier, t = again and RANK.rise or 0, x0 = x, y0 = y, size0 = size,
        burst = false, stamped = 0, total = RANK.rise + RANK.stamp * star + RANK.hold + RANK.fade }
    _live[self] = true
end

function StarRankUp:_color()
    return self._play.tier.ultimate and EVOLUTION.colors.ultimate or EVOLUTION.colors.star
end

-- 별 k 의 자리
local function star_pos(play, k)
    local scale = play.tier.scale
    local width = (play.cap - 1) * RANK.star_gap * scale
    return RANK.center.x - width / 2 + (k - 1) * RANK.star_gap * scale, RANK.center.y + RANK.star_y * scale
end

function StarRankUp:_burst()
    local play, fx = self._play, self._fx
    local tier, color, cx, cy = play.tier, self:_color(), RANK.center.x, RANK.center.y
    local radius = RANK.icon * tier.scale * RANK.medallion
    fx:shake(tier.shake)
    fx:flash(color, tier.flash, 0.35)
    for k = 1, tier.rings do
        fx:ring(cx, cy, k % 2 == 0 and BRASS or color, { from = radius * 0.8, to = radius * 1.5 + k * 60 * tier.scale,
            life = 0.42 + 0.12 * k, width = 3 + k })
    end
    fx:burst(cx, cy, { count = tier.burst, colors = { color, WHITE, BRASS }, speed_min = 120, speed_max = 420 * tier.scale,
        life_min = 0.45, life_max = 1.1, size_max = 5, drag = 1.4, shape = "shard" })
    Audio.play(tier.sound)
end

function StarRankUp:_stamp(k)
    local play = self._play
    local x, y = star_pos(play, k)
    local last = k == play.star
    self._fx:burst(x, y, { count = last and 22 or 8, colors = { self:_color(), WHITE }, speed_min = 40, speed_max = last and 240 or 120,
        life_max = 0.6, size_max = last and 4 or 3 })
    if last then
        self._fx:ring(x, y, self:_color(), { from = RANK.star_r, to = RANK.star_r * 4, life = 0.4, width = 3 })
    end
    Audio.play(RANK.stamp_sound)
end

function StarRankUp:update(dt)
    local play = self._play
    if play == nil then
        return
    end
    play.t = play.t + dt
    if not play.burst and play.t >= RANK.rise then
        play.burst = true
        self:_burst()
    end
    while play.stamped < play.star and play.t >= RANK.rise + RANK.stamp * (play.stamped + 1) do
        play.stamped = play.stamped + 1
        self:_stamp(play.stamped)
    end
    if play.t >= play.total then
        self._play = nil
        _live[self] = nil
    end
end

-- 0 → 1 → 0 (나타남 · 흐려짐)
function StarRankUp:_alpha()
    local play = self._play
    local fade_from = play.total - RANK.fade
    if play.t >= fade_from then
        return math.max(0, 1 - (play.t - fade_from) / RANK.fade)
    end
    return math.min(1, play.t / 0.15)
end

-- 빛살: 가운데는 진하고 끝으로 갈수록 사라지는 가는 쐐기 (꼭짓점 색 메시 — 한 번에 그린다). count = 빛살 수, width = 밑동 폭 배
local function draw_rays(play, color, alpha, spin, count, width)
    local len, half = RANK.ray_len * play.tier.scale, RANK.ray_width * width
    local cx, cy, vertices = RANK.center.x, RANK.center.y, {}
    for i = 1, count do
        local a = spin + i * math.pi * 2 / count
        local strength = RANK.ray_alpha * alpha * (i % 2 == 0 and 0.6 or 1)
        local r, g, b = color[1], color[2], color[3]
        vertices[#vertices + 1] = { cx, cy, 0, 0, r, g, b, strength }
        vertices[#vertices + 1] = { cx + math.cos(a - half) * len, cy + math.sin(a - half) * len, 0, 0, r, g, b, 0 }
        vertices[#vertices + 1] = { cx + math.cos(a + half) * len, cy + math.sin(a + half) * len, 0, 0, r, g, b, 0 }
    end
    if #vertices > 0 then
        LG.setColor(1, 1, 1, 1)
        LG.draw(LG.newMesh(vertices, "triangles", "stream"))
    end
end

local function draw_star(x, y, r, color, alpha)
    Draw.set_color(INK, alpha)
    EvolutionText.fill_star(x, y, r + 2.5)
    Draw.set_color(color, alpha)
    EvolutionText.fill_star(x, y, r)
end

function StarRankUp:draw()
    local play = self._play
    if play == nil then
        return
    end
    local tier, color, alpha, t = play.tier, self:_color(), self:_alpha(), play.t
    local cx, cy = RANK.center.x, RANK.center.y
    LG.push("all")
    Draw.set_color(INK, tier.dim * alpha)                          -- 화면을 어둡게
    LG.rectangle("fill", -20, -20, 1320, 760)
    local after = math.max(0, t - RANK.rise)
    local opened = play.burst and math.min(1, after / 0.25) or 0
    if opened > 0 then                                             -- 회전 빛살 (5성: 금빛 역회전 겹)
        draw_rays(play, color, alpha * opened, t * RANK.ray_spin, tier.rays, 1)
        if tier.ultimate then                                      -- 5성: 금빛 가는 빛살이 거꾸로 돈다
            draw_rays(play, EVOLUTION.colors.star, alpha * opened * 0.8, -t * RANK.ray_spin * 1.4 + 0.2, math.floor(tier.rays / 2), 0.5)
        end
        local radius = RANK.icon * tier.scale * RANK.medallion * (0.6 + 0.4 * ease_out(opened))
        Draw.set_color(INK, 0.92 * alpha)                          -- 먹빛 메달 + 황동 테 + 성급 색 안쪽 테
        LG.circle("fill", cx, cy, radius, 48)
        LG.setLineWidth(5)
        Draw.set_color(BRASS, alpha)
        LG.circle("line", cx, cy, radius, 48)
        LG.setLineWidth(2)
        Draw.set_color(color, alpha * (0.6 + 0.4 * math.sin(t * 6)))
        LG.circle("line", cx, cy, radius - 7, 48)
        for k = 1, tier.orbit do                                   -- 메달 둘레를 도는 금빛 조각
            local a = t * 1.6 + k * math.pi * 2 / tier.orbit
            local ox, oy = cx + math.cos(a) * (radius + 16), cy + math.sin(a) * (radius + 16)
            Draw.set_color(k % 2 == 0 and BRASS or color, alpha)
            LG.polygon("fill", ox, oy - 6, ox + 4, oy, ox, oy + 6, ox - 4, oy)
        end
    end
    local k = ease_out(math.min(1, t / RANK.rise))                -- 칸 → 가운데로 떠오르며 커진다 (터질 때 한 번 부푼다)
    local size = play.size0 + (RANK.icon * tier.scale - play.size0) * k
    size = size * (1 + RANK.pop * math.exp(-after * 9) * (play.burst and 1 or 0))
    ItemRenderer.draw(play.item, play.x0 + (cx - play.x0) * k, play.y0 + (cy - play.y0) * k, size, { time = t, badges = false })
    if play.burst then
        for s = 1, play.cap do                                     -- 별 줄: 빈 칸 → 하나씩 찍힘 (마지막 = 새 별)
            local x, y = star_pos(play, s)
            local r = RANK.star_r * tier.scale
            draw_star(x, y, r, DIM_STAR, alpha)
            if s <= play.stamped then
                local since = t - (RANK.rise + RANK.stamp * s)
                local grow = 1 + RANK.star_pop * math.exp(-since * 10) * (s == play.star and 1.4 or 0.6)
                draw_star(x, y, r * grow, color, alpha)
            end
        end
        Lettering.draw(I18n.t("evolution.star", { star = play.star }), 0, cy + RANK.title_y * tier.scale, 1280, "center",
            { role = "display", size = 46 }, tier.ultimate and "ember" or "gold", alpha * opened)
        Draw.text(I18n.t("evolution.rank_up." .. play.star), 0, cy + RANK.label_y * tier.scale, 1280, "center",
            { role = "ui", size = 20 }, color, alpha * math.min(1, play.stamped / play.star))
    end
    LG.pop()
end

return StarRankUp

-- tools/SmokeRankUp.lua
-- 무기 성급 상승 연출 검사 (tools/SmokeAbsorb 이 끝에 부른다 — ui/StarRankUp, 수치 data/rank_up.lua):
--   ① 단계 세기: 2 → 5성으로 갈수록 어둡기 · 빛살 · 고리 · 불티 · 흔들림 · 크기가 커진다 (5성 = 궁극 색)
--   ② 흐름: evolution:star_up → 연출 중(is_busy — 스스로 열리는 창이 기다린다) → 터짐 한 번 · 별이 성급 수만큼 찍힘 → 끝나면 한가
--   ③ 연달아 오르면 같은 무기는 가운데에서 새 성급으로 다시 터진다 · 실제 흡수로 2성이 되면 연출이 시작된다
--   ④ 그림: 2 · 3 · 4 · 5성 별이 다 찍힌 순간 — 가운데 먹빛 메달 · 마지막 별 자리가 금빛 (--shots: smoke_rank_up_2~5.png)

local SmokeRankUp = {}

local DT = 1 / 60

local function check(condition, message)
    if not condition then
        error("SmokeRankUp: " .. message, 2)
    end
end

local function check_tiers()
    local RANK = require("data.rank_up")
    for star = 3, 5 do
        local a, b = RANK.tiers[star - 1], RANK.tiers[star]
        check(b.dim >= a.dim and b.rays > a.rays and b.rings >= a.rings and b.burst > a.burst and b.shake > a.shake and b.scale > a.scale,
            "rank-up tier " .. star .. " is grander than " .. (star - 1))
    end
    check(RANK.tiers[5].ultimate and not RANK.tiers[4].ultimate, "only 5-Star uses the ultimate colors")
end

-- 연출이 다 찍힌 순간까지 진행한 장면을 그린다 (마지막 별 자리 · 메달 가운데 픽셀)
local function render_tier(K, s, rank, item, star, shots)
    local RANK, EventBus = require("data.rank_up"), require("core.EventBus")
    EventBus.emit("evolution:star_up", { item = item, star = star })
    local stop = RANK.rise + RANK.stamp * star + 0.25
    for _ = 1, math.floor(stop / DT) do
        rank:update(DT)
        s.ui.fx:update(DT)
    end
    local data = K.render("smoke_rank_up_" .. star .. ".png", shots, function()
        s.draw()
        rank:draw()
    end)
    local play = rank._play
    local scale = RANK.tiers[star].scale
    local width = (play.cap - 1) * RANK.star_gap * scale
    local sx = math.floor(RANK.center.x - width / 2 + (star - 1) * RANK.star_gap * scale)
    local sy = math.floor(RANK.center.y + RANK.star_y * scale)
    local r, g, b = data:getPixel(sx, sy)                 -- 2 ~ 4성 금빛 · 5성 궁극 색 (보라)
    local lit = RANK.tiers[star].ultimate and (r > 0.6 and b > 0.6) or (r > 0.6 and g > 0.4)
    check(play.stamped == star and lit, string.format("the new %d-Star is stamped in its color (%.2f, %.2f, %.2f)", star, r, g, b))
    local edge = math.floor(RANK.icon * scale * RANK.medallion) - 3
    local mr, mg, mb = data:getPixel(RANK.center.x + edge, RANK.center.y)
    check(mr + mg + mb < 0.9, star .. "-Star: a dark ink medallion sits behind the weapon")
    for _ = 1, math.ceil((RANK.hold + RANK.fade + 0.2) / DT) do
        rank:update(DT)
    end
end

function SmokeRankUp.run(K, shots, weapon, scene)
    local StarRankUp, EventBus, RANK = require("ui.StarRankUp"), require("core.EventBus"), require("data.rank_up")
    check_tiers()
    local s = scene(K)
    local w = s.w
    local rank = StarRankUp(s.ui.fx, w)
    local ok, err = xpcall(function()
        local sword = weapon(w, "flame_sword", "grid", 12)
        check(not rank:is_playing() and not StarRankUp.is_busy(), "idle before any rank-up")
        EventBus.emit("evolution:star_up", { item = sword, star = 2 })
        check(rank:is_playing() and StarRankUp.is_busy(), "a star-up starts the rank-up and holds self-opening windows")
        local bursts = 0
        for _ = 1, math.floor((RANK.rise + 0.05) / DT) do
            rank:update(DT)
            bursts = rank._play.burst and 1 or 0
        end
        check(bursts == 1, "the burst lands after the rise")
        for _ = 1, math.floor(0.2 / DT) do
            rank:update(DT)
        end
        EventBus.emit("evolution:star_up", { item = sword, star = 3 })       -- 연달아: 가운데에서 새 성급으로
        check(rank._play.star == 3 and rank._play.x0 == RANK.center.x and rank._play.t >= RANK.rise, "a chained star-up re-bursts at the centre")
        for _ = 1, math.ceil((rank._play.total + 0.1) / DT) do
            rank:update(DT)
        end
        check(not rank:is_playing() and not StarRankUp.is_busy(), "the rank-up ends and frees the windows")
        sword.star, sword.evo_gauge = 1, 0                             -- 실제 흡수로 1 → 2성
        local EVOLUTION = require("data.weapon_evolution")
        for _ = 1, math.ceil(EVOLUTION.need[1] / EVOLUTION.unit[1]) do
            w.evolution:absorb(weapon(w, "flame_sword", "storage", 1), sword)
        end
        check(sword.star == 2 and rank:is_playing() and rank._play.star == 2, "absorbing up to 2-Star plays the rank-up")
        rank._play = nil
        for star = 2, 5 do
            render_tier(K, s, rank, sword, star, shots)
        end
    end, debug.traceback)
    rank:destroy()
    s.destroy()
    if not ok then
        error(err, 0)
    end
end

return SmokeRankUp

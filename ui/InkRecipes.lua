-- ui/InkRecipes.lua
-- 이벤트별 먹선 이펙트 조합 (패치 F — 엔진 ui/InkFx, 수치 data/ink_vfx.lua 의 recipes). fx:ink(name, x, y, opts) 가 부른다.
--   hero_strike  : 주인공 타격 — 붓터치 궤적 + 짧은 먹선 임팩트 균열 + 중력을 받으며 도는 각진 파편 5~8 + 잉크 비말 2~3
--                  opts: size(맞은 몸 반지름 px) · facing(1 | -1) · color(무기 속성 색) · crit
--   shield_break : 1회 방어막 파괴 — 청록 · 먹 외곽의 각진 결계 파편이 사방으로 + 작은 균열 · opts: size · color
--   cursor_click : 커서 클릭 — 작은 붓터치 반원 1 + 황동 · 먹 외곽 금속 파편 4~6 + 미세 먼지 2 · opts: color · turn(호 방향)
--   sigil_burst  : 스킬 시전 순간 — 바닥에 납작한 결계 문양이 번지고 파편이 튄다 · opts: size · color · squash
-- 원 · 글로우 · 직선 스파크 · 가산 혼합 없음. 난수는 InkFx 의 rng("fx").

local InkTextures = require("ui.InkTextures")
local INK = require("data.ink_vfx")

local InkRecipes = {}

local P = INK.palette
local TAU = math.pi * 2

local function amount(rng, range)
    local n = type(range) == "table" and rng:int(range[1], range[2]) or range
    return math.max(1, math.floor(n * INK.density + 0.5))
end

local function toned(color)
    local r, g, b = InkTextures.tone(color or P.brass)
    return { r, g, b }
end

local function mix(a, b, t)
    return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t }
end

function InkRecipes.hero_strike(ink, x, y, opts)
    local R, rng = INK.recipes.hero_strike, ink.rng
    local size, facing = opts.size or 40, opts.facing or 1
    local element = toned(opts.color)
    local core = opts.crit and P.ember or mix(P.brass, element, 0.5)
    ink:stamp("brush_arc", x - facing * size * 0.2, y + size * 0.3, { size = size * R.arc_size, aspect = 1, flip = facing,
        rot = facing * (0.55 + rng:float(-0.12, 0.12)), sweep = facing * R.arc_sweep * 0.3, life = R.arc_life, pop = 0.78,
        hold = 0.3, color = core, raw = true })
    ink:stamp("impact_cross", x, y, { size = size * R.stamp_size * (opts.crit and 1.3 or 1), rot = rng:float(0, TAU),
        life = R.stamp_life, pop = 0.45, hold = 0.45, color = opts.crit and P.ember or P.bone, raw = true })
    local colors = { element, P.brass, P.bone, core }
    for _ = 1, amount(rng, R.shards) do
        local angle = -math.pi / 2 + facing * 0.45 + rng:float(-1.2, 1.2)
        ink:bit("ink_shard", x, y, { angle = angle, speed = rng:float(R.speed[1], R.speed[2]),
            size = rng:float(R.shard_size[1], R.shard_size[2]), aspect = 0.5, color = colors[rng:int(1, #colors)], raw = true,
            life = rng:float(R.life[1], R.life[2]), gravity = R.gravity, drag = R.drag, spin = rng:float(-R.spin, R.spin) })
    end
    for _ = 1, amount(rng, R.blots) do
        ink:bit("ink_blot", x + rng:float(-6, 6), y + rng:float(-4, 4), { angle = -math.pi / 2 + rng:float(-1.4, 1.4),
            speed = rng:float(60, 170), size = rng:float(R.blot_size[1], R.blot_size[2]), color = opts.crit and P.blood or P.ink,
            raw = true, outline = 0, life = rng:float(R.life[1], R.life[2]), gravity = R.gravity * 1.2, drag = R.drag,
            spin = rng:float(-4, 4) })
    end
end

function InkRecipes.shield_break(ink, x, y, opts)
    local R, rng = INK.recipes.shield_break, ink.rng
    local color = toned(opts.color or P.holy)
    local size = opts.size or 30
    ink:stamp("impact_cross", x, y, { size = size * R.stamp_size * 2, rot = rng:float(0, TAU), life = R.stamp_life, pop = 0.5,
        hold = 0.4, color = color, raw = true })
    local colors = { color, P.holy, P.bone }
    for _ = 1, amount(rng, R.shards) do
        local angle = rng:float(0, TAU)
        local radius = size * rng:float(0.6, 1.2)
        ink:bit("ink_shard", x + math.cos(angle) * radius, y + math.sin(angle) * radius * 0.8, { angle = angle,
            speed = rng:float(R.speed[1], R.speed[2]), size = rng:float(R.shard_size[1], R.shard_size[2]), aspect = 0.55,
            color = colors[rng:int(1, #colors)], raw = true, life = rng:float(R.life[1], R.life[2]), gravity = R.gravity,
            drag = R.drag, spin = rng:float(-R.spin, R.spin) })
    end
end

function InkRecipes.cursor_click(ink, x, y, opts)
    local R, rng = INK.recipes.cursor_click, ink.rng
    local color = toned(opts.color or P.brass)
    ink:stamp("brush_arc", x, y + R.arc_size * 0.1, { size = R.arc_size, rot = opts.turn or 0, sweep = 0.35, life = R.arc_life,
        pop = 0.7, hold = 0.25, color = mix(P.brass, color, 0.4), raw = true, outline = INK.outline * 0.8 })
    local colors = { P.brass, color, P.bone }
    for _ = 1, amount(rng, R.shards) do
        local angle = -math.pi / 2 + rng:float(-1.6, 1.6)
        ink:bit("ink_shard", x, y, { angle = angle, speed = rng:float(R.speed[1], R.speed[2]),
            size = rng:float(R.shard_size[1], R.shard_size[2]), aspect = 0.55, color = colors[rng:int(1, #colors)], raw = true,
            life = rng:float(R.life[1], R.life[2]), gravity = R.gravity, drag = R.drag, spin = rng:float(-R.spin, R.spin) })
    end
    for i = 1, math.max(1, math.floor(R.smoke * INK.density + 0.5)) do
        ink:bit("rough_smoke", x + (i - 1.5) * 8, y + 4, { angle = -math.pi / 2 + (i - 1.5) * 1.4, speed = rng:float(14, 30),
            size = rng:float(R.smoke_size[1], R.smoke_size[2]), aspect = 0.8, color = P.steel, raw = true, alpha = 0.55,
            outline = 0.4, life = rng:float(R.life[1], R.life[2]), grow = 0.6, drag = 3, spin = rng:float(-2, 2) })
    end
end

function InkRecipes.sigil_burst(ink, x, y, opts)
    local R, rng = INK.recipes.telegraph, ink.rng
    local color = toned(opts.color or P.indigo)
    local size = opts.size or 60
    ink:stamp("ink_sigil", x, y, { size = size * 1.6, squash = opts.squash or R.squash, rot = rng:float(0, TAU), sweep = 1.2,
        life = 0.45, pop = 0.5, hold = 0.35, color = color, raw = true })
    for _ = 1, amount(rng, R.shards) do
        local angle = rng:float(-math.pi, 0)
        ink:bit("ink_shard", x, y - size * 0.2, { angle = angle, speed = rng:float(120, 260), size = rng:float(6, 11),
            aspect = 0.5, color = color, raw = true, life = rng:float(0.3, 0.5), gravity = 560, drag = 2.2, spin = rng:float(-12, 12) })
    end
end

return InkRecipes

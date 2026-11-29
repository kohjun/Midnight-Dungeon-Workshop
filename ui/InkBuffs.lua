-- ui/InkBuffs.lua
-- 몬스터 버프의 먹선 그림 (패치 F — 상태는 systems/MonsterBuffs 가 엔티티에 남긴 값을 읽기만 한다, 수치 data/ink_vfx.lua 의
-- recipes.telegraph · skill_link · aura). ui/BuffIcons 가 이름 그대로 넘겨준다.
--   telegraph_ground(entity, x, feet_y, r, time) : 시전 예고 동안 발밑 바닥에 납작한 먹선 결계 문양이 거칠게 돌며 스며든다
--   telegraph(entity, x, y, r, time)             : 같은 동안 몸 둘레의 각진 파편 · 비말이 안쪽으로 빨려 든다
--   links(entity, time, r, cy)                   : 시전 순간부터 시전자 → 대상마다 포물선 먹선 리본(2~3겹 · 끝이 가늘어짐 ·
--                                                  먹 외곽 + 저채도 버프 색 심지)이 날아가고, 길을 따라 비말이 흩어지며,
--                                                  닿는 순간 대상에 먹선 임팩트 균열이 찍힌다 (자신에게 건 버프 = 발밑 결계 문양)
--   auras(entity, x, y, r, time)                 : 1회 방어막 = 깨진 호 조각 · 공격 2배 = 위로 솟는 먹선 불꽃 파편 ·
--                                                  체력 증가 = 몸 둘레로 떠오르는 먹 비말 ·
--                                                  방어력 증가 / 피해 감소 = 옆 · 발밑 철제 방패 꺾쇠
-- 원 · 동심원 · 직선 레이저 · 글로우 · 가산 혼합 없음.

local MonsterBuffs = require("systems.MonsterBuffs")
local InkTextures = require("ui.InkTextures")
local InkStroke = require("ui.InkStroke")
local BUFFS = require("data.monster_buffs")
local INK = require("data.ink_vfx")
local NIGHT = require("data.layout").night

local InkBuffs = {}

local LG = love.graphics
local TAU = math.pi * 2
local P = INK.palette

local function toned(id)
    local buff = BUFFS.buffs[id]
    local r, g, b = InkTextures.tone(buff and buff.color or P.bone)
    return { r, g, b }
end

local function skill_color(entity)
    return toned(BUFFS.skills[entity.skill.id].buff)
end

function InkBuffs.telegraph_ground(entity, x, feet_y, r, time)
    local progress = MonsterBuffs.telegraph_progress(entity)
    if progress == nil then
        return
    end
    local R = INK.recipes.telegraph
    local size = r * R.sigil_size * (0.7 + 0.3 * progress)
    LG.push()
    LG.translate(x, feet_y)
    LG.scale(1, R.squash)
    InkTextures.draw("ink_sigil", 0, 0, time * R.spin, size, size, skill_color(entity), 0.3 + 0.7 * math.min(1, progress * 1.6),
        nil, true)
    LG.pop()
end

function InkBuffs.telegraph(entity, x, y, r, time)
    local progress = MonsterBuffs.telegraph_progress(entity)
    if progress == nil then
        return
    end
    local R = INK.recipes.telegraph
    local color = skill_color(entity)
    for i = 1, R.shards do
        local frac = (progress * 1.7 + (i - 1) / R.shards) % 1
        local a = (i - 1) / R.shards * TAU + time * 0.9
        local dist = r * R.reach * (1 - frac)
        local s = R.shard_size * (0.8 + 0.9 * (1 - frac))
        local tex = i % 2 == 0 and "ink_blot" or "ink_shard"
        InkTextures.draw(tex, x + math.cos(a) * dist, y + math.sin(a) * dist * 0.6, a + math.pi, s, tex == "ink_blot" and s or s * 0.5,
            i % 2 == 0 and P.ink or color, math.sin(math.pi * frac), tex == "ink_blot" and 0 or nil, true)
    end
end

local function self_link(entity, cy, k, r, color, fade)
    local size = r * 2.4 * (0.55 + 0.6 * math.min(1, k * 3))
    LG.push()
    LG.translate(entity.x, cy + r * 0.9)
    LG.scale(1, INK.recipes.telegraph.squash)
    InkTextures.draw("ink_sigil", 0, 0, k * 1.5, size, size, color, fade, nil, true)
    LG.pop()
    local s = r * 1.6 * (0.6 + 0.5 * math.min(1, k * 4))
    InkTextures.draw("impact_cross", entity.x, cy, 0.4, s, s, color, fade * math.max(0, 1 - k * 1.6), nil, true)
end

local function link(entity, target, index, k, r, color, fade)
    local R = INK.recipes.skill_link
    local head = math.min(1, k / R.travel)
    local tail = math.max(0, (k - R.travel * 0.45) / (1 - R.travel * 0.45))
    local tr = (target.radius or 20) * NIGHT.sprite_scale
    local x0, y0, x1, y1 = entity.x, entity.y - r * 0.4, target.x, target.y - tr * 0.2
    local dx, dy = x1 - x0, y1 - y0
    local dist = math.max(1, math.sqrt(dx * dx + dy * dy))
    local cx, cy = (x0 + x1) / 2, (y0 + y1) / 2 - dist * R.lift
    if tail < head then
        for j = 1, R.strands do
            local off = (j - (R.strands + 1) / 2) * R.spread
            local points = InkStroke.bezier(x0, y0, cx - dy / dist * off, cy + dx / dist * off, x1, y1, tail, head, R.segments)
            InkStroke.ribbon(points, InkStroke.taper(#points / 2, R.width * (1 - 0.3 * (j - 1)), 0.7, index * 3 + j),
                j == 1 and color or P.ink, fade * (j == 1 and 1 or 0.75))
        end
    end
    for b = 1, R.blots do                                       -- 지나간 길에 흩어지는 비말 (떨어지며 옅어진다)
        local u = b / (R.blots + 1)
        local age = k - u * R.travel
        if age > 0 then
            local t = u
            local a, bb, c = (1 - t) * (1 - t), 2 * (1 - t) * t, t * t
            local bx = a * x0 + bb * cx + c * x1 + math.sin(b * 2.3 + index) * 7
            local by = a * y0 + bb * cy + c * y1 + age * R.time * 90
            local alpha = fade * math.max(0, 1 - age * 2.6)
            InkTextures.draw("ink_blot", bx, by, b * 1.7, 8, 8, P.ink, alpha, 0, true)
            InkTextures.draw("ink_shard", bx + 6, by - 4, b * 2.1 + index, 7, 3.5, color, alpha, nil, true)
        end
    end
    if k >= R.travel then                                       -- 닿는 순간 먹선 임팩트 균열
        local q = (k - R.travel) / (1 - R.travel)
        local s = tr * 2 * R.stamp_size * (0.55 + 0.6 * math.min(1, q * 4))
        InkTextures.draw("impact_cross", x1, y1, index * 1.3 + 0.4, s, s, color, math.max(0, 1 - q), nil, true)
    end
end

-- r = 시전자 몸 반지름 · cy = 몸 가운데 y (밤 레인은 entity.y, 포탈 보스는 발 위 몸 가운데)
function InkBuffs.links(entity, time, r, cy)
    local state = entity.skill
    local R = INK.recipes.skill_link
    if state == nil or state.last_targets == nil or (state.since or math.huge) > R.time then
        return
    end
    r = r or (entity.radius or 20) * NIGHT.sprite_scale
    local k = state.since / R.time
    local color = toned(BUFFS.skills[state.id].buff)
    local fade = k < R.travel and 1 or math.max(0, 1 - (k - R.travel) / (1 - R.travel))
    LG.setBlendMode("alpha")
    for index, target in ipairs(state.last_targets) do
        if target == entity then
            self_link(entity, cy or entity.y, k, r, color, fade)
        elseif not target.dead then
            link(entity, target, index, k, r, color, fade)
        end
    end
end

local function shield_arcs(x, y, r, time)
    local R = INK.recipes.aura
    local color = toned("shield_1hit")
    local span = TAU / R.shield_arcs * (1 - R.shield_gap)
    for i = 1, R.shield_arcs do
        local mid = (i - 1) / R.shield_arcs * TAU + time * 0.6
        local points = InkStroke.arc(x, y, r * 1.28, r * 1.16, mid - span / 2, mid + span / 2, 8)
        InkStroke.ribbon(points, InkStroke.taper(#points / 2, 5.5, 0.5, i), color, 0.85 + 0.1 * math.sin(time * 5 + i))
    end
end

local function flames(x, y, r, time)
    local R = INK.recipes.aura
    local color = toned("atk_x2")
    for i = 1, R.flames do
        local phase = (time * R.flame_rise + (i - 1) / R.flames) % 1
        local fx = x + (i - (R.flames + 1) / 2) * r * 0.36 + math.sin(time * 5 + i * 1.9) * r * 0.06
        local fy = y - r * 0.15 - phase * r * 1.2
        local s = r * 0.5 * R.flame_size * (1 - phase * 0.55)
        InkTextures.draw("ink_shard", fx, fy, -math.pi / 2 + math.sin(i * 2.7) * 0.25, s, s * 0.42, i % 2 == 0 and P.blood or color,
            math.sin(math.pi * phase), nil, true)
    end
end

local function vitals(x, y, r, time)                              -- 체력 증가: 몸 둘레로 천천히 떠오르는 먹 비말 · 십자 파편
    local color = toned("hp_up")
    for i = 1, 4 do
        local phase = (time * 0.55 + (i - 1) / 4) % 1
        local side = (i % 2 == 0) and 1 or -1
        local fx = x + side * r * (0.75 + 0.15 * math.sin(i * 1.7)) + math.sin(time * 2 + i) * r * 0.05
        local fy = y + r * 0.5 - phase * r * 1.5
        local s = r * 0.26 * (1 - phase * 0.4)
        local alpha = math.sin(math.pi * phase)
        InkTextures.draw("ink_blot", fx, fy, i * 1.3, s, s, color, alpha, 0, true)
        InkTextures.draw("ink_shard", fx, fy - s * 0.9, 0, s * 0.9, s * 0.3, P.bone, alpha * 0.8, nil, true)
    end
end

local function brackets(id, x, y, r)
    local color = toned(id)
    local d = r * 0.28
    if id == "def_x2" then                                         -- 옆구리 방패 꺾쇠 [ ]
        local sx, top, bottom = r * 1.18, y - r * 0.55, y + r * 0.45
        InkStroke.bracket({ x - sx + d, top, x - sx, top, x - sx, bottom, x - sx + d, bottom }, 3.5, color, 0.9)
        InkStroke.bracket({ x + sx - d, top, x + sx, top, x + sx, bottom, x + sx - d, bottom }, 3.5, color, 0.9)
    else                                                           -- 발밑 모서리 꺾쇠 └ ┘
        local fy, sx = y + r * 0.95, r * 0.95
        InkStroke.bracket({ x - sx, fy - d, x - sx, fy, x - sx + d * 1.4, fy }, 4, color, 0.9)
        InkStroke.bracket({ x + sx, fy - d, x + sx, fy, x + sx - d * 1.4, fy }, 4, color, 0.9)
    end
end

function InkBuffs.auras(entity, x, y, r, time)
    if entity.buffs == nil then
        return
    end
    LG.setBlendMode("alpha")
    if MonsterBuffs.has(entity, "atk_x2") then flames(x, y, r, time) end
    if MonsterBuffs.has(entity, "shield_1hit") then shield_arcs(x, y, r, time) end
    if MonsterBuffs.has(entity, "hp_up") then vitals(x, y, r, time) end
    for _, id in ipairs({ "def_x2", "self_fortify" }) do
        if MonsterBuffs.has(entity, id) then brackets(id, x, y, r) end
    end
end

return InkBuffs

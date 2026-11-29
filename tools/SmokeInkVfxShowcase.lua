-- tools/SmokeInkVfxShowcase.lua
-- 패치 F 먹선 VFX 견본 한 장 (tools/SmokeInkVfx 가 부른다 — --shots: smoke_ink_vfx.png). 중간 톤 바탕에 네 칸:
--   왼쪽 위  UV 스캔 장면 (작업대 유물 위 켜진 렌즈 — 안쪽 남보라 틴트 · 빗금 · 먹선 · 황동 돋보기)
--   오른쪽 위 몬스터 스킬 — 시전자 발밑 결계 문양 + 빨려 드는 파편, 대상 셋으로 날아가는 포물선 먹선 리본 · 닿은 대상의 임팩트 균열
--   왼쪽 아래 주인공 타격 (보통 · 치명타) 파편 · 방어막 파괴
--   오른쪽 아래 커서 망치 클릭 셋 + 버프 오라 (방어막 깨진 호 · 공격 2배 먹선 불꽃 · 방어 2배 꺾쇠 · 자기 강화 발밑 꺾쇠)
-- 검사: 형광 하얀 번짐(세 채널 모두 0.96 넘는 픽셀)이 이펙트 칸에 없다 · 칸마다 먹선(어두운 외곽) 픽셀 · 시전자와 대상 사이 곧은 선의
-- 가운데에 밝은 레이저가 없다 (리본은 위로 휜다)

local Showcase = {}

local BG = { 0.30, 0.27, 0.26 }

local function count(data, x0, y0, w, h, test)
    local n = 0
    for y = math.max(0, math.floor(y0)), math.min(data:getHeight() - 1, math.floor(y0 + h)) do
        for x = math.max(0, math.floor(x0)), math.min(data:getWidth() - 1, math.floor(x0 + w)) do
            if test(data:getPixel(x, y)) then n = n + 1 end
        end
    end
    return n
end

local function ink(r, g, b) return r + g + b < 0.32 end
local function blown(r, g, b) return r > 0.96 and g > 0.96 and b > 0.96 end
local function bright(r, g, b) return r + g + b > 1.6 end

local function body(m)
    local LG = love.graphics
    local r = m.radius * require("data.layout").night.sprite_scale
    LG.setColor(0.14, 0.12, 0.12, 1)
    LG.ellipse("fill", m.x, m.y, r * 0.8, r, 20)
    LG.setColor(0, 0, 0, 0.35)
    LG.ellipse("fill", m.x, m.y + r * 0.95, r, r * 0.3, 20)
    return r
end

local function scene()
    local Monster, MonsterBuffs, LAYOUT = require("entities.Monster"), require("systems.MonsterBuffs"), require("data.layout")
    local function put(id, x, y)
        return Monster(id, x, y, 1, 0, 1, LAYOUT.night.field_scale)
    end
    local s = {}
    s.caster = put("slime", 760, 230)
    s.targets = { put("goblin", 990, 150), put("goblin", 1080, 260), put("goblin", 1190, 180) }
    MonsterBuffs.give_skill(s.caster, "ally_shield_3", nil, 0)
    s.caster.skill.state, s.caster.skill.timer, s.caster.skill.last_targets, s.caster.skill.since = "telegraph", 0.25, s.targets, 0.27
    s.auras = { put("goblin", 1000, 560), put("ogre", 1110, 560), put("shield_bearer", 1220, 560) }
    MonsterBuffs.apply(s.auras[1], "shield_1hit")
    MonsterBuffs.apply(s.auras[2], "atk_x2")
    MonsterBuffs.apply(s.auras[2], "def_x2")
    MonsterBuffs.apply(s.auras[3], "self_fortify")
    return s
end

function Showcase.run(check, shots)
    local K = require("tools.SmokeTraceBattle").kit
    local Draw, InkBuffs, UvLens = require("ui.Draw"), require("ui.InkBuffs"), require("ui.UvLens")
    local Effects, CursorFx, CURSORS = require("ui.Effects"), require("ui.CursorFx"), require("data.cursors")
    local ItemRenderer, Item = require("ui.ItemRenderer"), require("entities.Item")
    local fx = Effects()
    fx:ink_fx("hero_strike", 170, 540, { size = 46, facing = 1, color = { 1.0, 0.45, 0.2 } })
    fx:ink_fx("hero_strike", 360, 540, { size = 46, facing = -1, color = { 0.45, 0.7, 1.0 }, crit = true })
    fx:ink_fx("shield_break", 540, 540, { size = 34, color = { 0.36, 0.92, 0.86 } })
    fx:update(0.05)
    CursorFx.clear()
    for i = 1, 3 do
        CursorFx.spawn_click(700 + i * 70, 560, "default", CURSORS.hammer.ripple, true)
    end
    CursorFx.update(0.05)
    local s = scene()
    local sword = Item("flame_sword", { flaw = "curse" })
    local data = K.render("smoke_ink_vfx.png", shots, function()
        Draw.clear(BG)
        love.graphics.setColor(0.18, 0.15, 0.13, 1)                  -- 작업대 판
        love.graphics.rectangle("fill", 60, 60, 520, 260, 10, 10)
        ItemRenderer.draw(sword, 300, 190, 150, { time = 1 })
        UvLens.draw_inside(sword, 330, 180, 74, { x = 60, y = 60, w = 520, h = 260 }, { x = 300, y = 190, size = 150 }, 1.2)
        UvLens.draw_frame(330, 180, 74, 1)
        local cr = body(s.caster)
        InkBuffs.telegraph_ground(s.caster, s.caster.x, s.caster.y + cr * 0.95, cr, 1.0)
        for _, t in ipairs(s.targets) do body(t) end
        InkBuffs.telegraph(s.caster, s.caster.x, s.caster.y, cr, 1.0)
        InkBuffs.links(s.caster, 1.0, cr)
        for _, m in ipairs(s.auras) do
            InkBuffs.auras(m, m.x, m.y, body(m), 1.3)
        end
        fx:draw()
        CursorFx.draw()
    end)
    check(count(data, 640, 0, 640, 720, blown) + count(data, 0, 360, 640, 360, blown) == 0,
        "no blown-out white glow in the skill, strike, click and aura panels")
    check(count(data, 80, 440, 520, 220, ink) >= 60, "hero strikes and the shield break leave ink-outlined shards")
    check(count(data, 740, 500, 240, 120, ink) >= 20, "hammer clicks leave ink-outlined metal shards")
    check(count(data, 700, 100, 560, 240, ink) >= 60, "the skill cast draws ink sigils and ribbons")
    check(count(data, 940, 480, 330, 160, ink) >= 40, "buff auras are ink fragments and brackets")
    check(count(data, 250, 100, 160, 160, ink) >= 30, "the UV lens has an ink and brass frame")
    for _, t in ipairs(s.targets) do
        local mx, my = (s.caster.x + t.x) / 2, (s.caster.y + t.y) / 2
        check(count(data, mx - 3, my - 3, 6, 6, bright) == 0, "no straight bright laser between the caster and a target")
    end
    CursorFx.clear()
end

return Showcase

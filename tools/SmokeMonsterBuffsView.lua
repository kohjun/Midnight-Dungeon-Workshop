-- tools/SmokeMonsterBuffsView.lua
-- 패치 E 화면 검사 (tools/SmokeMonsterBuffs 가 부른다 — ui/BuffIcons · LaneView · PortalArenaView):
--   밤 레인: 버프 4개 마물의 아이콘 줄이 체력 막대 바로 위(겹치지 않음) · 방어막 청록 테두리 · 시전 예고 링 · 시전 빛줄기 ·
--   방어막 아이콘 그림(assets/ui/buffs 가 없으면 벡터) / 포탈: 보스 머리 위 아이콘이 위 HUD(보스 체력 바) 아래
--   (--shots: smoke_buff_lane.png · smoke_buff_portal.png)

local SmokeMonsterBuffsView = {}

local function check(condition, message)
    if not condition then
        error("SmokeMonsterBuffsView: " .. message, 2)
    end
end

local ICONS = require("data.monster_buffs").icons             -- --tune 이 바꿀 수 있으니 data 에서 읽는다
local SIZE, GAP = ICONS.size, ICONS.gap

local function count(data, x, y, radius, test)
    local n = 0
    for py = math.floor(y - radius), math.ceil(y + radius) do
        for px = math.floor(x - radius), math.ceil(x + radius) do
            if px >= 0 and py >= 0 and px < data:getWidth() and py < data:getHeight() and test(data:getPixel(px, py)) then
                n = n + 1
            end
        end
    end
    return n
end

local function teal(r, g, b) return g > 0.6 and b > 0.55 and r < 0.6 end
-- 아이콘은 색상 우세로 본다: 사람 원화(assets/ui/buffs)의 잔 해칭이 17px 에서 섞여 중간 톤이 된다 (벡터 폴백도 통과)
local function icon_teal(r, g, b) return g > r + 0.12 and b > r + 0.08 and g > 0.35 end
local function icon_red(r, g, b) return r > g + 0.2 and r > b + 0.2 and r > 0.45 end

-- LaneView 와 같은 자리: 체력 막대 y · 첫 아이콘 가운데
local function slots(monster, count_icons)
    local LAYOUT, ThreatLook = require("data.layout"), require("ui.ThreatLook")
    local r = monster.radius * LAYOUT.night.sprite_scale * ThreatLook.scale(monster)
    local bar_y = monster:is_boss() and monster.y - r * 2.2 or monster.y - r * 1.6
    local total = count_icons * SIZE + (count_icons - 1) * GAP
    return bar_y, monster.x - total / 2 + SIZE / 2, bar_y - 1 - SIZE - 4 + SIZE / 2
end

local function lane(K, shots)
    local MonsterBuffs, LAYOUT = require("systems.MonsterBuffs"), require("data.layout")
    local w = require("systems.Workshop")({ difficulty = "broker" })
    w.day, w.gold, w.max_hp, w.hp = 20, 1e6, 100000, 100000
    require("ui.Slots").set_mode_provider(function() return "night" end)
    check(w:start_night(), "night starts")
    local ui = K.attach_ui(w)
    ui.step(0.3)
    local combat = w.combat
    combat.monsters = {}
    local y = LAYOUT.night.field.y + LAYOUT.night.field.h * 0.55
    local function put(id, x, yy)
        local m = require("entities.Monster")(id, x, yy, 1, 0, 1, LAYOUT.night.field_scale)
        m.speed, m.hp = 0, m.max_hp * 0.7
        combat.monsters[#combat.monsters + 1] = m
        return m
    end
    local caster = put("slime", 1010, y - 40)
    local goblins = { put("goblin", 900, y - 70), put("goblin", 930, y + 30), put("goblin", 1080, y + 40) }
    local ogre = put("ogre", 760, y)
    for _, g in ipairs(goblins) do MonsterBuffs.apply(g, "shield_1hit") end
    for _, id in ipairs({ "shield_1hit", "atk_x2", "def_x2", "self_fortify" }) do MonsterBuffs.apply(ogre, id) end
    MonsterBuffs.give_skill(caster, "ally_shield_3", nil, 0)
    caster.skill.state, caster.skill.timer, caster.skill.last_targets, caster.skill.since = "telegraph", 0.25, goblins, 0.2
    local data = K.render("smoke_buff_lane.png", shots, function()
        require("ui.NightLayoutView").draw(w, ui.input, 4.0, { attacks = ui.attacks, motion = ui.motion })
    end)
    local bar_y, ix, iy = slots(ogre, 4)
    check(iy + SIZE / 2 + 4 <= bar_y, "the icon row (with its timers) sits above the HP bar")
    check(count(data, ix, iy, 6, icon_teal) >= 6, "the first icon (1-hit shield) is drawn above the ogre's bar")
    check(count(data, ix + (SIZE + GAP), iy, 6, icon_red) >= 6, "the attack x2 icon sits next to it")
    local g = goblins[1]
    check(count(data, g.x, g.y, g.radius * LAYOUT.night.sprite_scale * 1.4, teal) >= 30, "a shielded goblin has a teal shield ring")
    -- 패치 F: 시전 예고 = 발밑 먹선 결계 문양 (머리 위 링 없음) · 버프 연결 = 포물선 먹선 리본 (직선 빛줄기 없음)
    local cr = caster.radius * LAYOUT.night.sprite_scale
    local feet = caster.y + cr * 0.95
    check(count(data, caster.x - cr * 0.9, feet, 8, teal) + count(data, caster.x + cr * 0.9, feet, 8, teal) >= 6,
        "the caster shows an ink sigil under its feet")
    local LINK = require("data.ink_vfx").recipes.skill_link
    local x0, y0, x1, y1 = caster.x, caster.y - cr * 0.4, g.x, g.y - g.radius * LAYOUT.night.sprite_scale * 0.2
    local dist = math.sqrt((x1 - x0) ^ 2 + (y1 - y0) ^ 2)
    local u = 0.35                                       -- 2차 베지어의 u 지점 (가운데 줄 — 위로 휜 포물선)
    local bx = (1 - u) ^ 2 * x0 + 2 * (1 - u) * u * (x0 + x1) / 2 + u * u * x1
    local by = (1 - u) ^ 2 * y0 + 2 * (1 - u) * u * ((y0 + y1) / 2 - dist * LINK.lift) + u * u * y1
    local function inked(r, gg, b) return teal(r, gg, b) or (r + gg + b < 0.35) end
    check(count(data, bx, by, 12, inked) >= 6, "a curved ink ribbon arcs from the caster toward its target")
    local sy = (y0 + y1) / 2
    check(count(data, (x0 + x1) / 2, sy, 4, function(r, gg, b) return r + gg + b > 2.2 end) == 0,
        "no bright straight laser on the chord between caster and target")
    ui.destroy()
    w:destroy()
    require("ui.Slots").set_mode_provider(nil)
end

local function portal(K, shots)
    local MonsterBuffs, LAYOUT, PortalFigures = require("systems.MonsterBuffs"), require("data.layout"), require("ui.PortalFigures")
    local w = require("systems.Workshop")({ difficulty = "master_trace" })
    require("tools.DevPortal").prepare(w, { boss = "warden", gear = "kit", lit = 4 })
    check(w:start_night() and w.portal ~= nil, "the warden duel opens")
    local combat = w.portal
    combat.intro = 0
    local boss = combat.boss
    MonsterBuffs.apply(boss, "shield_1hit")
    MonsterBuffs.apply(boss, "self_fortify")
    local arena = require("ui.PortalArenaView")()
    local data = K.render("smoke_buff_portal.png", shots, function()
        arena:draw(combat, w, 2.0)
        require("ui.PortalHudView")(combat, w):draw(2.0)
    end)
    local s = PortalFigures.depth_scale(boss.y)
    local head = boss.y - boss.height * s - 14
    local x0 = boss.x - (2 * SIZE + GAP) / 2 + SIZE / 2
    check(count(data, x0, head - 4 - SIZE / 2, 6, icon_teal) >= 6, "the boss shield icon floats above its head")
    check(head - SIZE - 30 > LAYOUT.portal.boss_bar.y + LAYOUT.portal.boss_bar.h, "the boss icons stay below the HUD boss bar")
    w:destroy()
end

function SmokeMonsterBuffsView.run(shots)
    local K = require("tools.SmokeTraceBattle").kit
    lane(K, shots)
    portal(K, shots)
end

return SmokeMonsterBuffsView

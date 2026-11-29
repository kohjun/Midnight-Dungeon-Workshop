-- ui/FeedbackPortal.lua
-- 포탈 결투 이벤트 → 연출 (states/PortalBattleState 가 소유 — 이벤트는 systems/Portal*, 효과음은 data/audio.lua 의 events).
--   portal:hit (보스)   : 주인공 공격 · 스킬 = 먹선 타격(붓터치 · 임팩트 균열 · 각진 파편 — ui/InkRecipes, 패치 F) · 그 밖 = 파편 ·
--                        피해 숫자(치명타 크게) · 보스 흰 번쩍임 · 짧은 히트스톱(on_hitstop)
--   portal:hero_hit    : 맞음 = 붉은 번쩍임 · 흔들림 · 피해 숫자 / 막음 = 강철 불티 / 피함 = 먹칠 고리
--   portal:just_guard  : 황금 충격파 고리 · "저스트 가드!" · 금빛 플래시 · 히트스톱
--   portal:roll · skill: 발밑 먹칠 · 스킬 키 색 고리와 불티
--   portal:aegis_*     : 보랏빛 섬광 / 결정 파편 · 흔들림 · "아이기스 파훼! 그로기"
--   portal:gear_*      : 장비 마모 경고 · 완전 마모 토스트 (ui/PortalHudView)
--   portal:boss_down · hero_down : 큰 폭발 · 섬광
--   monster:* (portal)  : 보스 버프 시전 = 바닥 먹선 결계 문양 · 1회 방어막 파괴 "방어" = 각진 결계 파편 · 저스트 가드로 버프 해제
--                        (패치 E · F — ui/BuffIcons 색, ui/InkRecipes)

local Class = require("lib.classic")
local EventBus = require("core.EventBus")
local I18n = require("systems.I18n")
local BuffIcons = require("ui.BuffIcons")
local UI = require("data.ui")

local FeedbackPortal = Class:extend()

local C = UI.color
local SIZE = UI.font_size
local GOLD, VIOLET, STEEL, INK = { 1, 0.84, 0.36 }, { 0.72, 0.46, 1 }, { 0.82, 0.84, 0.9 }, { 0.06, 0.03, 0.08 }
local KEY_COLOR = { q = { 1.0, 0.62, 0.28 }, e = { 0.62, 0.86, 1.0 }, r = { 1.0, 0.36, 0.24 } }

local function vfx(fx, id, x, y, opts)
    return fx.vfx ~= nil and fx:vfx(id, x, y, opts)
end

-- fx: ui/Effects, hud: ui/PortalHudView, arena: ui/PortalArenaView, on_hitstop(seconds)
function FeedbackPortal:new(fx, hud, arena, on_hitstop)
    local function on(event, handler)
        EventBus.subscribe(event, handler, { owner = self, priority = -100 })
    end
    local facing = 1
    on("portal:hero_attack", function(p) facing = p.facing or facing end)
    on("portal:hit", function(p)
        if p.target ~= "boss" then return end
        arena:flash_boss()
        if p.source == "attack" or p.source == "skill" then     -- 패치 F: 주인공 타격 = 먹선 붓터치 · 임팩트 균열 · 각진 파편
            fx:ink_fx("hero_strike", p.x, p.y, { size = p.crit and 60 or 48, facing = facing, color = p.aegis and VIOLET or GOLD,
                crit = p.crit })
        elseif not vfx(fx, p.aegis and "impact_void" or "hit_spark", p.x, p.y, { scale = p.crit and 1.2 or 0.9 }) then
            fx:burst(p.x, p.y, { count = p.crit and 18 or 9, colors = { GOLD, C.text, p.aegis and VIOLET or GOLD }, speed_min = 80,
                speed_max = 280, life_max = 0.4, size_max = 4, shape = "spark" })
        end
        fx:float_text(p.x + 20, p.y - 20, tostring(math.floor(p.amount + 0.5)), p.crit and GOLD or (p.aegis and VIOLET or C.text),
            { size = p.crit and SIZE.large or SIZE.body })
        if p.source ~= "reflect" then
            on_hitstop(p.crit and 0.05 or 0.03)
        end
    end)
    on("portal:hero_hit", function(p)
        local y = p.y - 80
        if p.result == "hit" then
            arena:flash_hero()
            fx:flash(C.danger, 0.22, 0.18)
            fx:shake(0.35)
            fx:float_text(p.x, y, "-" .. math.floor(p.damage + 0.5), C.danger, { size = SIZE.body })
        elseif p.result == "blocked" then
            if not vfx(fx, "hit_spark", p.x, y, { scale = 0.75, tint = STEEL }) then
                fx:burst(p.x, y, { count = 10, colors = { STEEL, C.text }, speed_min = 60, speed_max = 200, life_max = 0.3, shape = "spark" })
            end
            fx:float_text(p.x, y, "-" .. math.floor(p.damage + 0.5), STEEL, { size = SIZE.small })
        elseif p.result == "dodged" then
            fx:ring(p.x, p.y - 40, INK, { from = 10, to = 46, life = 0.3, width = 4 })
        end
    end)
    on("portal:just_guard", function(p)              -- 슬로모션 · 미세 줌은 ui/PortalCamera
        if not vfx(fx, "parry_flash", p.x + (p.facing or 1) * 24, p.y - 76, { scale = 1.15 }) then
            fx:ring(p.x, p.y - 70, GOLD, { from = 16, to = 200, life = 0.5, width = 9 })
            fx:ring(p.x, p.y - 70, C.text, { from = 8, to = 110, life = 0.32, width = 4 })
            fx:burst(p.x + (p.facing or 1) * 30, p.y - 80, { count = 26, colors = { GOLD, C.text }, speed_min = 160, speed_max = 460,
                life_max = 0.5, size_max = 4, shape = "spark" })
        end
        fx:flash(GOLD, 0.42, 0.22)
        fx:float_text(p.x, p.y - 150, I18n.t("portal.just"), GOLD, { size = SIZE.large })
        on_hitstop(0.07)
    end)
    on("portal:reflected", function(p)               -- 저스트 가드로 탄을 되받아침
        if not vfx(fx, "parry_flash", p.x, p.y - 46, { scale = 0.75 }) then
            fx:ring(p.x, p.y - 46, GOLD, { from = 6, to = 70, life = 0.3, width = 5 })
        end
        fx:float_text(p.x, p.y - 110, I18n.t("portal.parry"), GOLD, { size = SIZE.body })
    end)
    on("portal:parry_hit", function(p)
        if vfx(fx, "parry_flash", p.x, p.y, { scale = 1.1 }) then
            vfx(fx, "impact_void", p.x, p.y, { scale = 0.95 })
        else
            fx:burst(p.x, p.y, { count = 30, colors = { GOLD, C.text, VIOLET }, speed_min = 120, speed_max = 420, life_max = 0.6,
                size_max = 5, shape = "spark" })
            fx:ring(p.x, p.y, GOLD, { from = 10, to = 130, life = 0.4, width = 6 })
        end
        fx:shake(0.4)
        on_hitstop(0.06)
    end)
    on("portal:resonance_fired", function(p)        -- 공명 필살기: 황금 섬광 · 흔들림 (암전 · 영체는 ui/PortalArenaView)
        fx:flash(GOLD, 0.5, 0.35)
        fx:shake(0.5)
        fx:ring(p.x, p.y - 120, GOLD, { from = 20, to = 260, life = 0.6, width = 8 })
        fx:float_text(p.x, p.y - 220, I18n.t(p.fallback and "portal.resonance.fallback_cry" or "portal.resonance.cry"), GOLD,
            { size = SIZE.large })
    end)
    on("portal:resonance_hit", function(p)
        fx:burst(p.x, p.y, { count = p.lit and 18 or 10, colors = { p.lit and GOLD or C.text, GOLD }, speed_min = 100, speed_max = 340,
            life_max = 0.45, size_max = 4, shape = "spark" })
    end)
    on("portal:style_rank", function(p)
        if p.up then
            hud:toast(I18n.t("portal.style.rank_up", { rank = p.rank }), "good")
        end
    end)
    on("portal:roll", function(p)
        if not vfx(fx, "roll_dust", p.x, p.y + 4, { scale = 0.95, flip_x = p.facing or 1 }) then
            fx:burst(p.x, p.y, { count = 8, colors = { INK, { 0.3, 0.24, 0.26 } }, speed_min = 30, speed_max = 120, gravity = 120,
                life_max = 0.4, size_max = 5 })
        end
    end)
    on("portal:hazard_burst", function(p)
        local id = p.kind == "eruption" and "impact_void" or "boss_slam"
        vfx(fx, id, p.x, p.y - 10, { scale = math.max(0.9, (p.r or 76) / 76) })
    end)
    on("portal:skill", function(p)
        local color = KEY_COLOR[p.key] or GOLD
        fx:ring(p.x, p.y - 60, color, { from = 10, to = p.key == "r" and 140 or 90, life = 0.4, width = 5 })
        fx:burst(p.x, p.y - 60, { count = 16, colors = { color, C.text }, speed_min = 80, speed_max = 260, life_max = 0.45, shape = "spark" })
        if p.key == "r" then
            fx:flash(C.overclock, 0.3, 0.3)
            fx:shake(0.3)
        end
    end)
    on("portal:aegis_raised", function(p)
        fx:flash(VIOLET, 0.35, 0.45)
        fx:ring(p.x, p.y - 100, VIOLET, { from = 20, to = 180, life = 0.6, width = 6 })       -- 안내 문구는 ui/PortalHudView 가운데
    end)
    on("portal:aegis_broken", function(p)
        if vfx(fx, "impact_void", p.x, p.y - 100, { scale = 1.4 }) then
            vfx(fx, "boss_slam", p.x, p.y - 80, { scale = 1.1 })
        else
            fx:burst(p.x, p.y - 100, { count = 40, colors = { VIOLET, C.text, { 0.9, 0.7, 1 } }, speed_min = 120, speed_max = 420,
                gravity = 260, life_max = 0.9, size_max = 6, shape = "square" })
        end
        fx:shake(0.6)
        fx:flash(C.text, 0.4, 0.25)
        fx:float_text(p.x, p.y - 220, I18n.t("portal.aegis_broken"), GOLD, { size = SIZE.large })
        on_hitstop(0.12)
    end)
    on("portal:gear_wear_warning", function(p)
        hud:toast(I18n.t("portal.fx.gear_warning", { name = I18n.item_name(p.item), slot = I18n.t("hero.slots." .. p.slot) }), "warn")
    end)
    on("portal:gear_worn_out", function(p)
        hud:toast(I18n.t("portal.fx.gear_worn_out", { name = I18n.item_name(p.item), slot = I18n.t("hero.slots." .. p.slot) }), "bad")
    end)
    on("portal:boss_down", function(p)
        if vfx(fx, "boss_slam", p.x, p.y - 70, { scale = 1.5 }) then
            vfx(fx, "impact_void", p.x, p.y - 90, { scale = 1.4 })
        else
            fx:burst(p.x, p.y - 90, { count = 60, colors = { GOLD, VIOLET, C.text }, speed_min = 120, speed_max = 480, gravity = 200,
                life_max = 1.2, size_max = 6 })
        end
        fx:flash(C.text, 0.5, 0.5)
        fx:shake(0.8)
    end)
    on("portal:hero_down", function()
        fx:flash({ 0, 0, 0 }, 0.6, 0.8)
        fx:shake(0.7)
    end)
    on("monster:skill_cast", function(p)
        if not p.portal then return end
        local color = BuffIcons.color(p.buff)
        fx:ink_fx("sigil_burst", p.x, p.y, { size = 90, color = color })      -- 패치 F: 바닥에 번지는 먹선 결계 문양
        fx:float_text(p.x, p.y - 250, I18n.t("buffs.names." .. p.buff), color, { size = SIZE.body })
    end)
    on("monster:shield_broken", function(p)
        if not p.portal then return end
        local color = BuffIcons.color("shield_1hit")
        fx:ink_fx("shield_break", p.x, p.y, { size = 56, color = color })
        fx:float_text(p.x, p.y - 40, I18n.t("buffs.block"), color, { size = SIZE.large, style = "crit" })
    end)
    on("monster:buff_dispelled", function(p)
        if not p.portal then return end
        fx:ink_fx("shield_break", p.x, p.y, { size = 60, color = GOLD })
        fx:float_text(p.x, p.y - 70, I18n.t("buffs.dispelled", { name = I18n.t("buffs.names." .. p.buff) }), GOLD, { size = SIZE.large })
    end)
end

function FeedbackPortal:destroy()
    EventBus.unsubscribe_owner(self)
end

return FeedbackPortal

-- ui/TunePanelDemos.lua
-- --tune 손맛 탭의 [테스트] 데모 (개발 도구 — 배포 빌드에서 빠진다). 지금 화면에서 그 손맛을 바로 한 번 보여 준다.
--   forge  : 낮 공방 — 용광로 위에서 망치 모으기 → 내려찍기 (+1 → 대성공 → 구간 돌파 차례로). 연출 이벤트(forge:started ·
--            forge:resolved)만 보내고 유물 · 골드 · 연마석 · 각성은 건드리지 않는다 (forge:succeeded 는 보내지 않는다)
--   lane   : 밤 레인 — 주인공 앞에 고블린 3마리 (이동 · 교전 반경 · 경직 확인)
--   portal : 포탈 결투 — 저스트 가드 슬로모션 · 줌 ↔ 공명 필살기 정지 (차례로)
-- 반환: 짧은 알림 문구 (해당 화면이 아니면 어디서 되는지)

local EventBus = require("core.EventBus")
local StateManager = require("core.StateManager")
local I18n = require("systems.I18n")
local Audio = require("systems.Audio")
local FORGE = require("data.forge")
local PORTAL = require("data.portal_combat")
local LAYOUT = require("data.layout")

local Demos = {}

local FORGE_KINDS = { "normal", "big", "break" }
local GOBLINS = 3
local _forge_turn, _portal_turn = 0, 0

local function workshop()
    local state = StateManager.current()
    if StateManager.current_name() ~= "RunState" or state.get_workshop == nil then
        return nil
    end
    return state:get_workshop()
end

local function forge(panel)
    local w = workshop()
    if w == nil or w.phase ~= "day" then
        return I18n.t("tune.demo.need_day")
    end
    _forge_turn = _forge_turn % #FORGE_KINDS + 1
    local kind = FORGE_KINDS[_forge_turn]
    local slot = LAYOUT.day.furnace_slot
    local x, y = slot.x + slot.w / 2, slot.y + slot.h / 2
    local big = kind ~= "normal"
    local duration = big and FORGE.risky_anticipation or FORGE.anticipation
    EventBus.emit("forge:started", { x = x, y = y, overclock = big, duration = duration, level = 1 })
    panel:after(duration, function()
        EventBus.emit("forge:resolved", { success = true, outcome = "success", x = x, y = y, overclock = big,
            breakthrough = kind == "break", level = 1 })
        Audio.play("forge_strike")
        Audio.play(kind == "break" and "forge_breakthrough" or (big and "forge_overclock_ok" or "forge_success"))
    end)
    return I18n.t("tune.demo.forge", { kind = I18n.t("tune.demo.kinds." .. kind) })
end

local function lane()
    local w = workshop()
    local combat = w and w.combat
    if combat == nil or not combat.active or combat.hero == nil then
        return I18n.t("tune.demo.need_night")
    end
    local field = LAYOUT.night.field
    local x = combat.hero.ai.x + 180
    local count = 0
    for i = 1, GOBLINS do
        if combat:summon("goblin", x + (i - 1) * 46, field.y + field.h * (0.3 + 0.2 * (i - 1))) ~= nil then
            count = count + 1
        end
    end
    return I18n.t("tune.demo.lane", { count = count })
end

local function portal()
    local state = StateManager.current()
    if StateManager.current_name() ~= "PortalBattleState" or state.get_combat == nil then
        return I18n.t("tune.demo.need_portal")
    end
    local combat = state:get_combat()
    local hero, boss = combat.hero, combat.boss
    _portal_turn = _portal_turn % 2 + 1
    if _portal_turn == 2 and combat.resonance ~= nil then
        combat.resonance.gauge = PORTAL.resonance.full
        if combat.resonance:fire() then
            return I18n.t("tune.demo.resonance")
        end
    end
    EventBus.emit("portal:just_guard", { x = hero.x, y = hero.y, facing = hero.facing, bx = boss.x, by = boss.y })
    return I18n.t("tune.demo.portal")
end

local RUN = { forge = forge, lane = lane, portal = portal }

function Demos.run(panel, id)
    local run = RUN[id]
    assert(run ~= nil, "TunePanelDemos: unknown demo '" .. tostring(id) .. "'")
    return run(panel)
end

return Demos

-- ui/TunePanelDemos.lua
-- --tune 손맛 탭의 [테스트] 데모 (개발 도구 — 배포 빌드에서 빠진다). 지금 화면에서 그 손맛을 바로 한 번 보여 준다.
--   forge  : 낮 공방 — 용광로 위에서 망치 모으기 → 내려찍기 (+1 → 대성공 → 구간 돌파 차례로). 연출 이벤트(forge:started ·
--            forge:resolved)만 보내고 유물 · 골드 · 연마석 · 각성은 건드리지 않는다 (forge:succeeded 는 보내지 않는다)
--   lane   : 밤 레인 — 주인공 앞에 고블린 3마리 (이동 · 교전 반경 · 경직 확인)
--   ramp   : 지금 계약의 일차 체력 곡선 값 (1 · 15 · 30 · 45일차) — 어느 화면에서나
--   buffs  : 밤 레인 = 주인공 앞 마물 넷에게 버프 4종 + 첫 마물 시전 예고 / 포탈 결투 = 보스에게 방어막 · 자기 강화
--   absorb : 낮 공방 — 보이는 무기들이 첫 무기로 빨려 드는 연출만 (아무것도 흡수하지 않는다)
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
local ABSORB_AREAS, ABSORB_MAX = { "grid", "storage", "hero", "bench" }, 3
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

local function absorb()
    local w = workshop()
    if w == nil or w.phase ~= "day" then
        return I18n.t("tune.demo.need_day")
    end
    local weapons = {}
    for _, area in ipairs(ABSORB_AREAS) do
        for index = 1, w.inventory:size(area) do
            local item = w.inventory:get(area, index)
            if item ~= nil and item.owned and item.category == "weapon" and #weapons <= ABSORB_MAX then
                weapons[#weapons + 1] = item
            end
        end
    end
    local target = table.remove(weapons, 1)
    local select = StateManager.current():get_input().absorb
    if #weapons == 0 or select:is_busy() then
        return I18n.t("tune.demo.need_weapons")
    end
    select:pull(target, weapons, nil, nil, true)
    return I18n.t("tune.demo.absorb", { count = #weapons })
end

local function ramp()
    local w = workshop()
    local state = StateManager.current()
    if w == nil and state.get_combat ~= nil then
        w = state:get_combat().workshop
    end
    if w == nil then
        return I18n.t("tune.demo.need_day")
    end
    local DayHpRamp = require("systems.DayHpRamp")
    local function at(day) return string.format("%.2f", DayHpRamp.for_contract(w.difficulty_id, day)) end
    return I18n.t("tune.demo.ramp", { d1 = at(1), d15 = at(15), d30 = at(30), d45 = at(45) })
end

local function buffs()
    local MonsterBuffs, BUFFS = require("systems.MonsterBuffs"), require("data.monster_buffs")
    local state = StateManager.current()
    if StateManager.current_name() == "PortalBattleState" and state.get_combat ~= nil then
        local boss = state:get_combat().boss
        MonsterBuffs.apply(boss, "shield_1hit")
        MonsterBuffs.apply(boss, "self_fortify")
        return I18n.t("tune.demo.buffs", { count = 1 })
    end
    local w = workshop()
    local combat = w and w.combat
    if combat == nil or not combat.active or #combat.monsters == 0 then
        return I18n.t("tune.demo.need_monsters")
    end
    local count = 0
    for _, monster in ipairs(combat.monsters) do
        if not monster.dead and count < #BUFFS.order then
            count = count + 1
            MonsterBuffs.apply(monster, BUFFS.order[count])
            if count == 1 then                                 -- 첫 마물: 방어막 부여 시전 예고 → 곧 시전
                MonsterBuffs.give_skill(monster, "ally_shield_3", nil, 0.01)
            end
        end
    end
    return I18n.t("tune.demo.buffs", { count = count })
end

local RUN = { forge = forge, lane = lane, portal = portal, absorb = absorb, ramp = ramp, buffs = buffs }

function Demos.run(panel, id)
    local run = RUN[id]
    assert(run ~= nil, "TunePanelDemos: unknown demo '" .. tostring(id) .. "'")
    return run(panel)
end

return Demos

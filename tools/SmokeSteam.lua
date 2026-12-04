-- tools/SmokeSteam.lua
-- 도전과제 24종 (data/achievements.lua · systems/Achievements) · 스팀 어댑터 (systems/SteamBridge):
--   목록(20~24종 · 스팀 API 이름 ACH_ 대문자 · 겹치지 않음 · 특수 유물 8종 그대로 · ko/en 이름 · 조건) / 트리거마다 실제 이벤트로 해금
--   (계약 승리 · 계약별 · 엔딩 · +7 강화 · +5 / +10 각성 · 개조 트리 완성 · 포탈 S 등급 · 반사 · 공명 마무리 · 무한 70 / 100일) ·
--   한 번만(중복 해금 없음) · 무한 모드의 끝은 계약 승리가 아님 · 결과 표에 새로 딴 도전과제 / SDK 없음 = 크래시 없이 로컬 기록만 ·
--   가짜 바인딩 = 이미 딴 것 전부 setAchievement + storeStats, 새로 딴 것 바로 전달, 바인딩 오류도 삼킨다 / 예전 프로필 동기화
--   (클리어 · 본 엔딩 · 포탈 최고 등급 · 무한 최고 일수 → 빠진 도전과제) / save_meta.lua 왕복 / 도감 [도전과제] 탭 렌더 · 탭 전환 ·
--   조건 문구가 두 줄 안(ko · en).  --shots: smoke_achievements_tab.png · smoke_achievements_tab_en.png

local SmokeSteam = {}

local function check(cond, label)
    if not cond then
        error("SmokeSteam: " .. label, 2)
    end
end

local function fresh()
    require("systems.MetaProgression").use_memory_only()
    require("systems.Progress").use_memory_only()
end

local function check_list()
    local ACHIEVEMENTS, I18n = require("data.achievements"), require("systems.I18n")
    local seen, relics = {}, 0
    check(#ACHIEVEMENTS.order >= 20 and #ACHIEVEMENTS.order <= 24, "20~24 achievements")
    for _, id in ipairs(ACHIEVEMENTS.order) do
        local spec = ACHIEVEMENTS.list[id]
        check(spec ~= nil and type(spec.steam) == "string" and spec.steam:match("^ACH_[A-Z0-9_]+$") and not seen[spec.steam],
            "stable unique Steam API name: " .. id)
        seen[spec.steam] = true
        relics = relics + (spec.relic ~= nil and 1 or 0)
        for _, code in ipairs({ "ko", "en" }) do
            I18n.set_language(code)
            check(I18n.t("achievements." .. id .. ".name") ~= "achievements." .. id .. ".name", code .. " name: " .. id)
        end
    end
    I18n.set_language("ko")
    check(relics == 8, "the 8 special relic achievements keep their relics")
end

local function check_triggers()
    local EventBus, MetaProgression = require("core.EventBus"), require("systems.MetaProgression")
    local Workshop, Achievements = require("systems.Workshop"), require("systems.Achievements")
    fresh()
    local w = Workshop({ difficulty = "broker" })
    local has = MetaProgression.has_achievement
    local unlocked = {}
    EventBus.subscribe("meta:achievement_unlocked", function(p) unlocked[#unlocked + 1] = p.id end, { owner = unlocked })
    EventBus.emit("forge:awakened", { item = {}, trait = "keen_edge", level = 5 })
    check(has("awaken_5") and not has("awaken_10"), "+5 awakening")
    EventBus.emit("forge:awakened", { item = {}, trait = "keen_edge", level = 10 })
    check(has("awaken_10"), "+10 awakening")
    EventBus.emit("forge:succeeded", { item = {}, level = 7 })
    check(has("forge_master") and w.unlocked_relics.starforge_hammer, "+7 forge keeps its relic")
    EventBus.emit("phase:portal_ended", { outcome = "won", boss = "warden", grade = "A" })
    check(not has("portal_s_warden"), "an A rank is not S")
    EventBus.emit("phase:portal_ended", { outcome = "won", boss = "warden", grade = "S" })
    EventBus.emit("phase:portal_ended", { outcome = "lost", boss = "master", grade = "S" })
    check(has("portal_s_warden") and not has("portal_s_master"), "portal S rank (wins only)")
    EventBus.emit("portal:parry_hit", { x = 0, y = 0, amount = 10 })
    EventBus.emit("portal:ended", { outcome = "won", boss = "master", finisher = "attack" })
    check(has("portal_parry") and not has("portal_resonance"), "parry reflect")
    EventBus.emit("portal:ended", { outcome = "won", boss = "master", finisher = "resonance" })
    check(has("portal_resonance"), "resonance finish")
    EventBus.emit("phase:day_started", { day = 120, income = 0 })
    check(not has("endless_70"), "day 120 of a contract is not the endless abyss")
    w.endless = { destroy = function() end }
    EventBus.emit("phase:day_started", { day = 70, income = 0 })
    check(has("endless_70") and not has("endless_100"), "endless day 70")
    EventBus.emit("phase:day_started", { day = 100, income = 0 })
    check(has("endless_100"), "endless day 100")
    w.endless = nil
    local endless_end = { reason = "victory", difficulty = "broker", endless = {} }
    Achievements.judge_run(endless_end, w)
    check(not has("first_clear") and #endless_end.achievements_new == 0, "the end of an endless run is not a contract clear")
    local result = { reason = "victory", difficulty = "broker", ending = "monopoly" }
    EventBus.emit("run:ended", result)
    check(has("first_clear") and has("broker_clear") and has("monopoly_ending") and not has("veteran_clear")
        and #result.achievements_new == 3, "contract clear · that contract · ending (shown on the result screen)")
    local count = #unlocked
    EventBus.emit("run:ended", { reason = "victory", difficulty = "broker", ending = "monopoly" })
    EventBus.emit("forge:awakened", { item = {}, trait = "keen_edge", level = 10 })
    check(#unlocked == count, "no duplicate unlocks")
    w.gold = 10 ^ 9
    for _, id in ipairs(require("data.upgrades").order) do
        while w.upgrades:can_buy(id) do
            w.upgrades:buy(id)
        end
    end
    check(Achievements.upgrades_maxed(w.upgrades) and has("all_upgrades"), "every upgrade node maxed")
    EventBus.unsubscribe_owner(unlocked)
    w:destroy()
end

local function fake_api(fail)
    local api = { set = {}, stores = 0, callbacks = 0 }
    api.init = function() return true end
    api.runCallbacks = function() api.callbacks = api.callbacks + 1 end
    api.userStats = {
        setAchievement = function(name)
            if fail then error("steam exploded") end
            api.set[name] = (api.set[name] or 0) + 1
            return true
        end,
        storeStats = function() api.stores = api.stores + 1 end,
    }
    return api
end

local function check_bridge()
    local SteamBridge, MetaProgression = require("systems.SteamBridge"), require("systems.MetaProgression")
    local Progress, StateManager = require("systems.Progress"), require("core.StateManager")
    fresh()
    SteamBridge.reset()
    check(SteamBridge.init(nil) == false and not SteamBridge.available(), "no SDK: no crash, local only")
    check(MetaProgression.unlock_achievement("tycoon") and MetaProgression.has_achievement("tycoon"), "local record without the SDK")
    SteamBridge.reset()
    fresh()
    Progress.mark_cleared("apprentice")
    Progress.mark_cleared("veteran")
    Progress.record_style("master", "S")
    Progress.record_endless(73, "master_trace")
    MetaProgression.record_ending("true_dawn")
    MetaProgression.unlock_achievement("golem_slayer")
    local api = fake_api(false)
    check(SteamBridge.init(api) and SteamBridge.available(), "a Steam binding connects")
    for _, id in ipairs({ "first_clear", "veteran_clear", "portal_s_master", "endless_70", "true_dawn_ending", "golem_slayer" }) do
        check(MetaProgression.has_achievement(id) and SteamBridge.sent(id), "profile sync + push: " .. id)
    end
    check(not MetaProgression.has_achievement("broker_clear") and not MetaProgression.has_achievement("endless_100"),
        "sync only fills what the profile earned")
    check(api.set.ACH_SLAY_GOLEM == 1 and api.stores >= 1, "earlier achievements are pushed, then storeStats")
    local stores = api.stores
    MetaProgression.unlock_achievement("portal_parry")
    check(api.set.ACH_PORTAL_PARRY_REFLECT == 1 and api.stores == stores + 1, "a new unlock goes straight to Steam")
    StateManager.update(0)
    check(api.callbacks >= 1, "runCallbacks every frame (StateManager service)")
    SteamBridge.reset()
    fresh()
    MetaProgression.unlock_achievement("tycoon")
    check(SteamBridge.init(fake_api(true)) and not SteamBridge.sent("tycoon"), "a failing binding is swallowed")
    MetaProgression.unlock_achievement("rift_slayer")
    check(MetaProgression.has_achievement("rift_slayer"), "local records keep working when Steam fails")
    SteamBridge.reset()
    local path = "smoke_steam_meta.lua"
    assert(love.filesystem.write(path, MetaProgression.serialize({ rp = 1, levels = {}, achievements = { portal_parry = true,
        tycoon = true }, endings = {} })))
    local back = MetaProgression.read_file(path)
    love.filesystem.remove(path)
    check(back.achievements.portal_parry and back.achievements.tycoon and not back.achievements.first_clear, "save_meta.lua round trip")
    fresh()
end

local function check_tab(K, shots)
    local CompendiumModal, CompendiumAchievements = require("ui.CompendiumModal"), require("ui.CompendiumAchievements")
    local I18n, MetaProgression, ACHIEVEMENTS = require("systems.I18n"), require("systems.MetaProgression"), require("data.achievements")
    fresh()
    MetaProgression.unlock_achievement("first_clear")
    MetaProgression.unlock_achievement("forge_master")
    local modal = CompendiumModal.open()
    local r = CompendiumModal.tab_rect(2)
    modal:mousepressed(r.x + 4, r.y + 4)
    check(modal.tab == "achievements", "the achievements tab opens")
    local area = CompendiumModal.achievements_area()
    local shipped = love.filesystem.getInfo("assets/fonts/body.ttf") ~= nil     -- 시스템 대체 글꼴은 폭이 달라 배포 글꼴에서만 맞춤 검사
    for _, code in ipairs({ "ko", "en" }) do
        I18n.set_language(code)
        for index, id in ipairs(ACHIEVEMENTS.order) do
            local card = CompendiumAchievements.card_rect(area, index)
            local text = CompendiumAchievements.condition_text(id)
            local width, height = CompendiumAchievements.condition_box(card)
            local font = require("ui.Draw").font(CompendiumAchievements.condition_size(text, width, height))
            local _, lines = font:getWrap(text, width)
            check(card.y + card.h <= area.y + area.h + 1 and (not shipped or (#lines <= 2 and #lines * font:getHeight() <= height)),
                code .. ": achievement card fits: " .. id)
        end
        modal:update(1, 0, 0)
        K.render(code == "ko" and "smoke_achievements_tab.png" or "smoke_achievements_tab_en.png", shots, function() modal:draw() end)
    end
    I18n.set_language("ko")
    modal:keypressed("tab")
    check(modal.tab == "lore", "Tab moves on to the master's records")
    modal:keypressed("tab")
    check(modal.tab == "combos", "Tab reaches the relic combinations")
    modal:keypressed("tab")
    check(modal.tab == "relics", "Tab cycles back to relics")
    fresh()
end

function SmokeSteam.run(log, shots)
    local K = require("tools.SmokeTraceBattle").kit
    check_list()
    check_triggers()
    check_bridge()
    check_tab(K, shots)
    log("steam ok (24 achievements with ACH_ ids, every trigger, no duplicates, endless ≠ contract clear, no-SDK fallback, "
        .. "fake binding push + storeStats + callbacks, failing binding swallowed, profile sync, save round trip, achievements tab ko/en)")
end

return SmokeSteam

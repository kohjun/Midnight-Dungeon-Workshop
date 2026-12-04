-- 인접 배치 → 실제 발동 → 다른 계약 · 타이틀 도감 → 메타 저장 왕복. 프로필은 메모리에서만 바꾼다.
local Meta = require("systems.MetaProgression")
local Book = require("ui.CompendiumModal")
local Bus = require("core.EventBus")
local I18n = require("systems.I18n")
local Workshop = require("systems.Workshop")
local K = require("tools.SmokeTraceBattle").kit
local SmokeComboCodex = {}

local function open(w)
    local modal = Book.open(w)
    local rect = Book.tab_rect(4)
    modal:mousepressed(rect.x + 15, rect.y + 15)
    assert(modal.tab == "combos")
    modal:update(1, 0, 0)
    return modal
end

local function trigger()
    local w = Workshop({ difficulty = "broker" })
    local fire = K.ready(w, "flame_sword", 1, 7)
    K.ready(w, "lightning_orb", 1, 8)
    local pending = open(w)._combos[1]
    assert(pending.active and not pending.found and not pending.a and pending.text == I18n.t("combo.plasma.hint"))
    assert(w:start_night())
    local goblin = require("entities.Monster")("goblin", 900, 440, 10, 0, 1, 1)
    w.combat.monsters = { goblin }
    local notices = 0
    local expected = I18n.t("combo.discovered", { name = I18n.t("combo.plasma.name") })
    local token = Bus.subscribe("ui:message", function(p) if p.text == expected then notices = notices + 1 end end)
    w.combat:damage_monster(goblin, 1, fire, false, "fire", true)
    assert(not Meta.has_combo("plasma"), "ordinary attacks must not reveal a recipe")
    goblin:apply_shock(1)
    for _ = 1, 2 do w.combat:damage_monster(goblin, 1, fire, false, "fire", true) end
    assert(Meta.has_combo("plasma") and notices == 1, "one discovery toast despite repeated activations")
    Bus.unsubscribe(token)
    w:destroy()
    local other = Workshop({ difficulty = "broker" })
    assert(open(other)._combos[1].found, "new runs retain discoveries")
    other:destroy()
end

local function round_trip()
    local path = "smoke_combo_meta.lua"
    assert(love.filesystem.write(path, Meta.serialize()))
    local loaded = Meta.read_file(path)
    assert(loaded.combos.plasma and not loaded.combos.twin)
    assert(love.filesystem.write(path, "return { rp = 12, achievements = {'tycoon'} }"))
    loaded = Meta.read_file(path)
    love.filesystem.remove(path)
    assert(loaded.rp == 12 and loaded.achievements.tycoon and next(loaded.combos) == nil, "legacy saves start with no discoveries")
end

function SmokeComboCodex.run(log, shots)
    local previous = I18n.language()
    Meta.use_memory_only()
    trigger()
    local found, total = Meta.combo_counts()
    assert(found == 1 and total == 5 and not Meta.record_combo("unknown"))
    for _, locale in ipairs({ "ko", "en" }) do
        I18n.set_language(locale)
        local book = open()
        local plasma = book._combos[1]
        assert(plasma.found and not plasma.active and plasma.a and plasma.b and plasma.name == I18n.t("combo.plasma.name"))
        assert(plasma.condition == I18n.t("combo.plasma.condition") and plasma.text == I18n.t("combo.plasma.effect"))
        K.render("smoke_combo_codex_" .. locale .. ".png", shots, function() book:draw() end)
        book:keypressed("tab")
        assert(book.tab == "relics")
    end
    round_trip()
    for _, id in ipairs(require("data.relic_combos").order) do Meta.record_combo(id) end
    assert(Meta.combo_counts() == total)
    local all = open()
    K.render("smoke_combo_codex_full.png", shots, function() all:draw() end)
    Meta.use_memory_only()
    I18n.set_language(previous)
    log("combo codex ok (real activation, unique toast, title and workshop, ko/en, meta save round trip)")
end

return SmokeComboCodex

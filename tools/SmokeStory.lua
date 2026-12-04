local SmokeStory = {}

function SmokeStory.run(log, shots)
    local Progress = require("systems.Progress")
    local Archive = require("systems.StoryArchive")
    local EventBus = require("core.EventBus")
    local I18n = require("systems.I18n")
    local render = require("tools.SmokeTraceBattle").kit.render
    local saved, language = Progress.export(), I18n.language()
    Progress.use_memory_only()
    Progress.import("lore_seen=beyond_gate\n")
    assert(Progress.storyFlag("legacy_gate"))
    Progress.import(Progress.export())
    assert(Progress.storyFlag("legacy_gate"))
    for _, code in ipairs({ "ko", "en" }) do
        Progress.import("")
        I18n.set_language(code)
        local w = { max_days = 120 }
        local scene = require("ui.StoryScene")(w)
        local function night(day)
            EventBus.emit("phase:night_ended", { workshop = w, day = day })
        end
        night(5)
        assert(not scene:is_open())
        for i = 1, 12 do
            night(i * 10)
            assert(scene.chapter == i and Archive.hasChapter(i))
            for _ = 2, #Archive.scene(i).lines do scene:advance() end
            scene:update(0.65)
            local capture = i == 6 or i == 12
            if capture then render("story_" .. code .. i .. ".png", shots, function() scene:draw() end) end
            if i == 6 then
                assert(scene:choosing())
                scene:choose(code == "ko" and 2 or 1)
                local key = code == "ko" and "signed" or "blank"
                local lines = Archive.chapter(i).lines
                assert(lines[#lines] == I18n.t("story_scene." .. key))
            elseif i == 4 then
                scene:skip()
                assert(Archive.isNew("chapters", i))
            else
                scene:advance()
                assert(not Archive.isNew("chapters", i))
            end
            assert(not scene:is_open())
            night(i * 10)
            assert(not scene:is_open())
        end
        EventBus.unsubscribe_owner(w)
        local owner, trace = {}, { journals = 4 }
        Archive.bind({ master_trace = trace }, owner)
        assert(Archive.hasJournal(4) and not Archive.hasJournal(5))
        trace.journals = 6
        EventBus.emit("master:journal_unlocked", { index = 6 })
        EventBus.unsubscribe_owner(owner)
        Progress.mark_cleared("apprentice")
        local exported = Progress.export()
        Progress.import(exported)
        assert(Progress.export() == exported and Archive.hasChapter(12) and Archive.hasJournal(6))
        assert(Archive.isNew("chapters", 2) and Archive.isNew("chapters", 3))
        assert(#Archive.chapter(2).lines == #Archive.scene(2).lines + 2)
        local modal = require("ui.CompendiumModal").open()
        modal:set_tab("lore")
        for _, target in ipairs({ { "chapters", 2 }, { "journals", 6 } }) do
            modal._lore:set_section(target[1], target[2])
            modal:update(0.6, 0, 0)
            render("archive_" .. code .. target[1] .. ".png", shots, function() modal:draw() end)
            assert(not Archive.isNew(target[1], target[2]))
        end
        assert(Archive.isNew("journals", 5))
        Progress.import("")
        assert(not Archive.record({ max_days = 30 }, 4))
        assert(not Archive.record({ max_days = 60, master_trace = trace }, 1))
    end
    Progress.import(saved)
    I18n.set_language(language)
    log("story ok (12 nights ko/en, replay, skip, signature, legacy, notes, journal sync and archive rendering)")
end

return SmokeStory

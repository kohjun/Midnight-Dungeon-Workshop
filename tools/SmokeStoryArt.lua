-- Exercise the real scene renderers without modifying the player's illustration folder.
local SmokeStoryArt = {}
local Art = require("ui.StoryArt")
local Progress = require("systems.Progress")
local Archive = require("systems.StoryArchive")
local EventBus = require("core.EventBus")
local render = require("tools.SmokeTraceBattle").kit.render

local function check_scenes(shots)
    local w = { max_days = 120 }
    local scene = require("ui.StoryScene")(w)
    for i = 1, 12 do
        assert(Archive.record(w, i))
        scene:open(i)
        assert(scene._art, "missing illustrated diary " .. i)
        for _ = 2, #Archive.scene(i).lines do scene:advance() end
        scene:update(0.8)
        if i == 6 then
            render("story_art_choice.png", shots, function() scene:draw() end)
            scene:choose(2)
        else
            scene:skip()
        end
        assert(not scene._art and not scene:is_open())
    end
    EventBus.unsubscribe_owner(w)

    local modal = require("ui.CompendiumModal").open()
    modal:set_tab("lore")
    modal._lore:set_section("journals", 6)
    assert(not modal._lore.art.image, "sealed journal should not reveal art")
    modal._lore:set_section("investigation", 4)
    assert(not modal._lore.art.image, "sealed investigation should not reveal art")
    Progress.mark_cleared("abyss")
    Archive.bind({ master_trace = { journals = 6 } }, w)
    EventBus.unsubscribe_owner(w)
    modal = require("ui.CompendiumModal").open()
    modal:set_tab("lore")
    for _, spec in ipairs({ { "chapters", 12, "D%03d", 10 }, { "investigation", 6, "R%02d", 1 }, { "journals", 6, "J%02d", 1 } }) do
        for i = 1, spec[2] do
            modal._lore:set_section(spec[1], i)
            local art = modal._lore.art
            assert(art.id == string.format(spec[3], i * spec[4]) and art.image, spec[1] .. i)
        end
    end
    modal:update(0.55, 0, 0)
    render("story_art_book.png", shots, function() modal:draw() end)
    modal:keypressed("space")
    assert(modal._lore.art.expanded)
    render("story_art_zoom.png", shots, function() modal:draw() end)
    modal:keypressed("escape")
    assert(not modal.closed and not modal._lore.art.expanded)
    modal:keypressed("escape")

    local workshop = require("systems.Workshop")({ difficulty = "master_trace" })
    workshop.master_trace.journals = 3
    local journal = require("ui.MasterJournalModal").open(workshop)
    journal:update(1, 0, 0)
    assert(journal.art.id == "J03" and journal.art.image)
    render("story_art_journal.png", shots, function() journal:draw() end)
    journal:mousepressed(journal.art.rect.x + 12, journal.art.rect.y + 12)
    assert(journal.art.expanded)
    journal:keypressed("escape")
    assert(not journal.closed and not journal.art.expanded)
    journal:select(4)
    assert(not journal.art.image, "locked in current campaign, even if archived")
    journal:keypressed("escape")
    workshop:destroy()

    local intro = require("states.IntroState")()
    intro:enter()
    for i = 1, 14 do
        intro._beat = i
        render(i == 1 and "story_art_intro.png" or nil, shots, function() intro:draw() end)
        assert((intro._art ~= nil) == (i ~= 2), "intro fallback at " .. i)
    end
    intro:exit()
    for i, ending in ipairs({ "relocation", "monopoly", "true_dawn", "new_gatekeeper", "abyss" }) do
        assert(Art.endingId(ending) == string.format("F%02d", i))
        local state = require("states.EndingState")()
        state:enter({ ending = ending })
        assert(state._art)
        state:update(1)
        render(i == 1 and "story_art_ending.png" or nil, shots, function() state:draw() end)
        state:exit()
    end
end

function SmokeStoryArt.run(log, shots, missing)
    if missing then return end
    local root = "assets/story/"
    local names = { "d010_식은 찻잔.PNG", "D010.jpg", "D010.png", "D020.jpeg", "D030_창가 자리.PNG", "D040.png.bak" }
    for i = 4, 12 do names[#names + 1] = string.format("D%03d.png", i * 10) end
    for prefix, n in pairs({ I = 14, R = 6, J = 6, F = 5 }) do
        for i = 1, n do names[#names + 1] = string.format("%s%02d.png", prefix, i) end
    end
    local fs, lg = love.filesystem, love.graphics
    if fs.getInfo(root .. "README.md") then assert(fs.getInfo(root, "directory")) end
    local info, items, load = fs.getInfo, fs.getDirectoryItems, lg.newImage
    local saved, last = Progress.export(), nil
    Progress.use_memory_only()
    fs.getInfo = function(path, ...)
        if path == root then return { type = "directory" } end
        return info(path, ...)
    end
    fs.getDirectoryItems = function(path, ...)
        if path == root then return names end
        return items(path, ...)
    end
    lg.newImage = function(path, ...)
        if type(path) == "string" and path:sub(1, #root) == root then
            last = path:sub(#root + 1)
            if last == "D010.png" or last == "I02.png" then error("intentional corrupt file") end
            return load("assets/intro/cut1.png")
        end
        return load(path, ...)
    end
    local ok, message = xpcall(function()
        assert(Art.load("D010") and last == "D010.jpg")
        assert(not Art.load("D01") and not Art.load("C01"))
        assert(Art.load("I02") == nil)
        check_scenes(shots)
    end, debug.traceback)
    fs.getInfo, fs.getDirectoryItems, lg.newImage = info, items, load
    Progress.import(saved)
    assert(ok, message)
    log("story art ok (optional overrides, damaged files, choices, spoiler locks, zoom, mixed intro, 5 endings)")
end

return SmokeStoryArt

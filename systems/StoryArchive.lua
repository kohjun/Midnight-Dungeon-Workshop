-- Only active player sessions bind journal events. Balance simulations never write a profile.
local Progress = require("systems.Progress")
local I18n = require("systems.I18n")
local EventBus = require("core.EventBus")
local TRACE = require("data.master_trace")
local Archive = {}
local limits = { chapters = 12, journals = #TRACE.journals }
local knocks = { [1] = { [4] = 2, [7] = 1 }, [10] = { [3] = 2 }, [12] = { [4] = 2, [6] = 1 } }

function Archive.hasChapter(i) return Progress.storyFlag("chapters" .. i) end
function Archive.hasJournal(i) return Progress.storyFlag("journals" .. i) end

function Archive.record(w, i)
    if w.master_trace or i < 1 or i > limits.chapters or i % 1 ~= 0 or i * 10 > w.max_days then return false end
    return Progress.addStoryFlags({ "chapters" .. i })
end

function Archive.choose(choice)
    if Archive.hasChapter(6) and choice == 2 then Progress.addStoryFlags({ "signed" }) end
end

function Archive.bind(w, owner)
    local trace = w.master_trace
    if not trace then return end
    local function sync()
        local flags = {}
        for i = 1, math.min(trace.journals, limits.journals) do flags[i] = "journals" .. i end
        Progress.addStoryFlags(flags)
    end
    sync() -- also imports already collected pages from pre-archive saves
    EventBus.subscribe("master:journal_unlocked", sync, { owner = owner })
end

function Archive.scene(i)
    local entry = I18n.list("workshop_diary." .. i)
    return { title = entry.title, lines = entry.lines, knocks = knocks[i] }
end

function Archive.journal(i)
    return I18n.list("trace.journal.entries." .. TRACE.journals[i].id)
end

local function notes(i)
    local result = {}
    if i == 2 then
        if Progress.is_cleared("apprentice") or Progress.is_cleared("abyss") then result[#result + 1] = "repair" end
        if Archive.hasJournal(5) then result[#result + 1] = "brooch" end
    elseif i == 3 and Archive.hasJournal(5) then
        result[1] = "sunshine"
    elseif i == 6 then
        result[1] = Progress.storyFlag("signed") and "signed" or "blank"
    end
    return result
end

function Archive.chapter(i)
    local entry, lines = Archive.scene(i), {}
    for n, line in ipairs(entry.lines) do lines[n] = line end
    for _, key in ipairs(notes(i)) do lines[#lines + 1] = I18n.t("story_scene." .. key) end
    return { title = entry.title, lines = lines }
end

local function readFlags(section, i)
    local flags = { "read_" .. section .. i }
    if section == "chapters" then
        for _, key in ipairs(notes(i)) do flags[#flags + 1] = "read_" .. key end
    end
    return flags
end

function Archive.isNew(section, i)
    if not Progress.storyFlag(section .. i) then return false end
    for _, key in ipairs(readFlags(section, i)) do
        if not Progress.storyFlag(key) then return true end
    end
    return false
end

function Archive.markRead(section, i)
    if Archive.isNew(section, i) then Progress.addStoryFlags(readFlags(section, i)) end
end

function Archive.markSceneRead(i)
    if Archive.hasChapter(i) then Progress.addStoryFlags({ "read_chapters" .. i }) end
end

function Archive.unread()
    local count = 0
    for section, limit in pairs(limits) do
        for i = 1, limit do
            if Archive.isNew(section, i) then count = count + 1 end
        end
    end
    return count
end

return Archive

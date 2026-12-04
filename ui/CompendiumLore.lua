-- 스승의 기록 안에서 공방 일지 · 조사 기록 · 오르웬의 수기를 다시 읽는다.
-- 왼쪽 목록과 오른쪽 양피지는 독립적이다. 가리키기만 해서는 새 기록 표시가 사라지지 않는다.
local Class = require("lib.classic")
local I18n = require("systems.I18n")
local MasterLore = require("systems.MasterLore")
local Progress = require("systems.Progress")
local Archive = require("systems.StoryArchive")
local Draw = require("ui.Draw")
local Icons = require("ui.Icons")
local Page = require("ui.CompendiumPage")
local Illustration = require("ui.ArchiveIllustration")
local CursorManager = require("ui.CursorManager")
local LORE = require("data.master_lore")
local C = require("data.ui").color

local CompendiumLore = Class:extend()
local LG = love.graphics
local LIST_W, TOP, GAP = 340, 48, 8
local SECTIONS = { "chapters", "investigation", "journals" }
local COUNTS = { chapters = 12, investigation = #LORE.order, journals = 6 }
local ART_ID = { chapters = "D%03d", investigation = "R%02d", journals = "J%02d" }
local COLORS = { chapters = C.gold, investigation = LORE.kind_colors.record, journals = LORE.kind_colors.core }
local TAB_FILL, SELECTED = { 0.12, 0.105, 0.12 }, { 0.23, 0.175, 0.115 }
local CARD_SIZES = { 17, 16, 15, 14, 13 }

function CompendiumLore:new(area)
    self._area, self._time = area, 0
    self.art = Illustration(area.x + area.w - 252, area.y + area.h + 11)
    self._paper = { x = area.x + LIST_W + 22, y = area.y + TOP, w = area.w - LIST_W - 30, h = area.h - TOP - 4 }
end

function CompendiumLore.section_rect(area, i)
    local w = (area.w - 2 * GAP) / 3
    return { x = area.x + (i - 1) * (w + GAP), y = area.y, w = w, h = 36 }
end

function CompendiumLore.card_rect(area, i, section)
    local step = (area.h - TOP) / COUNTS[section or "investigation"]
    return { x = area.x, y = area.y + TOP + (i - 1) * step, w = LIST_W, h = step - 4 }
end

local function investigation(i)
    local id = LORE.order[i]
    local spec = LORE.entries[id]
    local entry = { id = id, open = MasterLore.is_unlocked(id), new = MasterLore.is_new(id),
        label = I18n.t("lore.kinds." .. spec.kind), color = LORE.kind_colors[spec.kind] }
    if entry.open then
        local key = "lore.entries." .. id
        local legacy = id == "beyond_gate" and Progress.storyFlag("legacy_gate")
        entry.title = I18n.t(key .. ".title")
        entry.lines = I18n.list(key .. (legacy and ".legacy_lines" or ".lines"))
    else
        entry.title = I18n.t("lore.requires", { name = I18n.t("difficulty." .. spec.clear .. ".name") })
        entry.hint = entry.title
        if spec.clear ~= LORE.full_unlock then entry.hint = entry.hint .. "\n" .. I18n.t("archive.alternate") end
    end
    return entry
end

local function record(section, i)
    if section == "investigation" then return investigation(i) end
    local journal = section == "journals"
    local open = (journal and Archive.hasJournal or Archive.hasChapter)(i)
    local entry = { id = i, open = open, new = open and Archive.isNew(section, i), journal = journal, color = COLORS[section] }
    entry.label = I18n.t(journal and "archive.journal" or "archive.chapter", { index = i, day = i * 10 })
    if open then
        local text = (journal and Archive.journal or Archive.chapter)(i)
        entry.title, entry.lines = text.title, text.lines
        if not journal then entry.body_count = #Archive.scene(i).lines end
    else
        entry.title = I18n.t("archive.sealed")
        entry.hint = I18n.t(journal and "archive.journal_hint" or "archive.chapter_hint", { day = i * 10 })
        if journal and Progress.is_veiled("master_trace") then entry.hint = I18n.t("archive.veiled") end
    end
    return entry
end

-- 도감이 열린 동안 전투와 진행도 변화는 멈춘다. 항목과 번역은 탭에 들어올 때 한 번만 모은다.
function CompendiumLore:open()
    self._shelves = {}
    for _, section in ipairs(SECTIONS) do
        local shelf = { found = 0, unread = 0 }
        for i = 1, COUNTS[section] do
            local entry = record(section, i)
            shelf[i] = entry
            if entry.open then
                shelf.found = shelf.found + 1
                shelf.first = shelf.first or i
            end
            if entry.new then shelf.unread = shelf.unread + 1 end
        end
        self._shelves[section] = shelf
    end
    for _, section in ipairs({ "investigation", "chapters", "journals" }) do
        if self._shelves[section].unread > 0 then return self:set_section(section) end
    end
    for _, section in ipairs(SECTIONS) do
        if self._shelves[section].found > 0 then return self:set_section(section) end
    end
    self:set_section("chapters")
end

function CompendiumLore:set_section(section, index)
    local shelf = self._shelves[section]
    self.section, self._hover = section, nil
    index = index or shelf.last
    if not index then
        for i, entry in ipairs(shelf) do
            if entry.new then index = i break end
        end
    end
    self:select(shelf[index or shelf.first or 1].id)
end

function CompendiumLore:select(id)
    local shelf = self._shelves[self.section]
    for i, entry in ipairs(shelf) do
        if entry.id == id then
            self.selected, shelf.last = id, i
            if entry.new then
                if self.section == "investigation" then MasterLore.mark_seen(id)
                else Archive.markRead(self.section, i) end
                shelf.unread, entry.new = shelf.unread - 1, false
            end
            self._book = entry.open and Page.prepare(self._paper, entry) or nil
            local number = self.section == "chapters" and i * 10 or i
            self.art:select(entry.open and string.format(ART_ID[self.section], number) or nil)
            return
        end
    end
end

local function within(r, x, y)
    return x >= r.x and x <= r.x + r.w and y >= r.y and y <= r.y + r.h
end

function CompendiumLore:_at(x, y)
    for i, section in ipairs(SECTIONS) do
        if within(CompendiumLore.section_rect(self._area, i), x, y) then return nil, section end
    end
    for i, entry in ipairs(self._shelves[self.section]) do
        if within(CompendiumLore.card_rect(self._area, i, self.section), x, y) then return entry.id end
    end
end

function CompendiumLore:update(dt, x, y)
    self._time = self._time + dt
    self.art:update(x, y)
    if self.art.expanded then return end
    self._hover, self._tab_hover = self:_at(x, y)
    if self._hover or self._tab_hover then CursorManager.request("hover", 1) end
end

function CompendiumLore:mousepressed(x, y)
    local id, section = self:_at(x, y)
    if section then self:set_section(section)
    elseif id then self:select(id)
    else Page.mousepressed(self._paper, self._book, x, y) end
end

function CompendiumLore:keypressed(key)
    local shelf = self._shelves[self.section]
    if key == "up" or key == "down" then
        local next_i = (shelf.last - 1 + (key == "up" and -1 or 1)) % #shelf + 1
        self:select(shelf[next_i].id)
    elseif key == "left" or key == "right" then
        for i, section in ipairs(SECTIONS) do
            if self.section == section then
                return self:set_section(SECTIONS[(i - 1 + (key == "left" and -1 or 1)) % #SECTIONS + 1])
            end
        end
    elseif key == "pageup" or key == "pagedown" then
        Page.turn(self._book, key == "pageup" and -1 or 1)
    end
end

local function dot(x, y)
    Draw.set_color(C.danger)
    LG.circle("fill", x, y, 4, 12)
end

function CompendiumLore:_draw_section(i, section)
    local r, shelf = CompendiumLore.section_rect(self._area, i), self._shelves[section]
    local active, color = self.section == section, COLORS[section]
    Draw.panel(r.x, r.y, r.w, r.h, (active or self._tab_hover == section) and SELECTED or TAB_FILL,
        active and color or C.slot_border, 5)
    Draw.label_text(I18n.t("archive." .. section), r.x + 19, r.y + 8, r.w - 113, "left", 17, active and color or C.text)
    local count = I18n.t("lore.count", { count = shelf.found, total = #shelf })
    Draw.text(count, r.x + r.w - 94, r.y + 8, 66, "right", 16, color)
    if shelf.unread > 0 then dot(r.x + r.w - 15, r.y + 17) end
end

function CompendiumLore:_draw_card(i, entry)
    local r = CompendiumLore.card_rect(self._area, i, self.section)
    local selected = self.selected == entry.id
    local compact, cy = self.section == "chapters", r.y + r.h / 2
    local color = entry.open and entry.color or C.text_dim
    Draw.panel(r.x, r.y, r.w, r.h, (selected or self._hover == entry.id) and SELECTED or TAB_FILL,
        selected and color or C.slot_border, 5)
    local tx, ty = r.x + 16, cy + 2
    if compact then
        Draw.text(entry.label, tx, cy - 8, 74, "left", 14, color)
        tx, ty = tx + 78, cy - 10
    else
        Draw.text(entry.label, tx, cy - 21, r.w - 34, "left", 14, color)
    end
    if not entry.open then
        Icons.draw("lock", tx + 7, ty + 9, 14, C.text_dim)
        tx = tx + 23
    end
    local width = r.x + r.w - tx - 20
    Draw.text(entry.title, tx, ty, width, "left", Draw.fit_size(entry.title, width, CARD_SIZES), entry.open and C.text or C.text_dim)
    if entry.new then dot(r.x + r.w - 12, cy) end
end

function CompendiumLore:draw()
    local area, shelf = self._area, self._shelves[self.section]
    for i, section in ipairs(SECTIONS) do self:_draw_section(i, section) end
    for i, entry in ipairs(shelf) do self:_draw_card(i, entry) end
    Page.draw(self._paper, shelf[shelf.last], self._book, self._time)
    self.art:draw_button()
    Draw.text(I18n.t("archive.keys"), area.x + 3, area.y + area.h + 22, LIST_W + 70, "left", 14, C.text_dim)
end

return CompendiumLore

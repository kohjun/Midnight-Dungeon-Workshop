-- ui/DeliveryPicker.lua
-- 납품 의뢰(단조 · 정화)의 [납품]을 누르면 뜨는 선택 상자 — 임시 거치대 · 작업대에서 조건에 맞는 유물을 보여 주고, 플레이어가
-- 하나를 눌러 넘긴다 (ui/GuildQuestTab · AcceptedQuestBoardView 가 자기 창 위에 띄운다). 규칙은 systems/GuildQuests:deliver(index, item)
-- · systems/QuestRules.candidates. 칸: 유물 그림 · 이름(등급 색) · +N · 오염도 · 판매가. [취소] 또는 상자 밖 클릭 · ESC 로 닫는다.
--   좌표(스모크 테스트): picker:slot_rect(i) · picker:cancel_rect() · picker.entries

local Class = require("lib.classic")
local I18n = require("systems.I18n")
local QuestRules = require("systems.QuestRules")
local Button = require("ui.Button")
local Draw = require("ui.Draw")
local Frame = require("ui.Frame")
local ItemRenderer = require("ui.ItemRenderer")
local QuestText = require("ui.QuestText")
local UI = require("data.ui")

local DeliveryPicker = Class:extend()

local LG = love.graphics
local C = UI.color
local SIZE = UI.font_size
local BOX = { x = 330, y = 196, w = 620, h = 330 }
local SLOT_W, SLOT_H, GAP = 134, 176, 12

function DeliveryPicker:new(workshop, index, on_done)
    self._workshop, self._index, self._on_done = workshop, index, on_done
    self.quest = workshop.quests.board[index]
    self.entries = QuestRules.candidates(workshop, self.quest)
    self.closed, self._time, self._hover = false, 0, nil
    self._cancel = Button(self:cancel_rect(), function() return I18n.t("guild_ui.cancel") end, {
        key_hint = "Esc", on_click = function() self.closed = true end,
    })
end

function DeliveryPicker:slot_rect(i)
    local n = math.max(1, #self.entries)
    local total = n * SLOT_W + (n - 1) * GAP
    return { x = BOX.x + (BOX.w - total) / 2 + (i - 1) * (SLOT_W + GAP), y = BOX.y + 70, w = SLOT_W, h = SLOT_H }
end

function DeliveryPicker:cancel_rect()
    return { x = BOX.x + BOX.w / 2 - 70, y = BOX.y + BOX.h - 54, w = 140, h = 40 }
end

local function inside(r, x, y)
    return x >= r.x and x <= r.x + r.w and y >= r.y and y <= r.y + r.h
end

function DeliveryPicker:update(dt, px, py)
    self._time = self._time + dt
    self._cancel:update(dt, px, py)
    self._hover = nil
    for i = 1, #self.entries do
        if inside(self:slot_rect(i), px, py) then
            self._hover = i
        end
    end
end

-- 칸을 누르면 그 유물을 넘긴다. 상자 밖을 누르면 닫는다
function DeliveryPicker:mousepressed(x, y)
    if self._cancel:contains(x, y) then
        self._cancel:press()
        return true
    end
    for i, entry in ipairs(self.entries) do
        if inside(self:slot_rect(i), x, y) then
            local ok = self._workshop.quests:deliver(self._index, entry.item)
            self.closed = true
            if self._on_done ~= nil then
                self._on_done(ok, entry.item)
            end
            return true
        end
    end
    if not inside(BOX, x, y) then
        self.closed = true
    end
    return true
end

function DeliveryPicker:draw()
    LG.setColor(0, 0, 0, 0.55)
    LG.rectangle("fill", BOX.x - 600, BOX.y - 400, BOX.w + 1200, BOX.h + 800)
    Frame.panel(BOX.x, BOX.y, BOX.w, BOX.h, { style = "wood", texture = "wood", texture_alpha = 0.3 })
    local title = I18n.t("guild_ui.deliver_pick", { name = QuestText.name(self.quest) })
    Draw.text(title, BOX.x + 20, BOX.y + 18, BOX.w - 40, "center", Draw.fit_size(title, BOX.w - 40, { "item_name", SIZE.body }), C.gold)
    Draw.text(I18n.t("guild_ui.deliver_pick_hint"), BOX.x + 20, BOX.y + 46, BOX.w - 40, "center", SIZE.small, C.text_dim)
    if #self.entries == 0 then
        Draw.text(I18n.t("quest_ui.deliver_missing"), BOX.x + 20, BOX.y + 140, BOX.w - 40, "center", SIZE.body, C.text_dim)
    end
    for i, entry in ipairs(self.entries) do
        local r, item = self:slot_rect(i), entry.item
        local hover = self._hover == i
        Frame.inset(r.x, r.y, r.w, r.h, 10, { 0.08, 0.06, 0.05, 0.96 })
        ItemRenderer.draw(item, r.x + r.w / 2, r.y + 56, 80, { time = self._time })
        local name = I18n.item_name(item)
        Draw.text(name, r.x + 6, r.y + 104, r.w - 12, "center", Draw.fit_size(name, r.w - 12, { SIZE.small, SIZE.tiny, 12 }),
            item:grade_info().color)
        local line = string.format("+%d · %s %d%%", item.level, I18n.t("guild_ui.grime"), math.floor(item.contamination + 0.5))
        Draw.text(line, r.x + 6, r.y + 126, r.w - 12, "center", SIZE.tiny, C.text_dim)
        Draw.text(I18n.t("guild_ui.sale_value", { price = entry.price }), r.x + 6, r.y + 146, r.w - 12, "center", SIZE.small, C.gold)
        Draw.set_color(hover and C.gold or { 0.62, 0.48, 0.26 }, hover and (0.75 + 0.25 * math.sin(self._time * 6)) or 0.6)
        LG.setLineWidth(hover and 3 or 1.5)
        LG.rectangle("line", r.x - 1, r.y - 1, r.w + 2, r.h + 2, 10, 10)
    end
    self._cancel:draw()
end

return DeliveryPicker

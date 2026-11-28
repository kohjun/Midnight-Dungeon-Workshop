-- ui/AcceptedQuestBoardView.lua
-- 수락한 의뢰 핀 게시판 (ui/RunOverlays 의 menu — kind "quests", 낮 공방 [의뢰] 버튼, 열려 있는 동안 게임 정지, 좌표 LAYOUT.quest_board).
-- 길드 창을 거치지 않고 내가 맡은 길드 의뢰(진행 중 · 보상 대기)만 코르크 게시판에 꽂아 보여 준다 — 그림 ui/QuestPinCards.
--   의뢰서마다: 제목 · 분야/위험도 · 목표 · 진행 게이지 · 남은 기한 · 보상, 아래 [보상 수령](달성) 또는 [납품](납품 의뢰 진행 중)
--   맡은 의뢰가 없으면 가운데 안내 쪽지. 왼쪽 아래 [길드 의뢰 보기] = 이 창을 닫고 길드 창 [길드 의뢰] 탭을 연다(redirect).
--   [납품]은 넘길 유물을 고르는 상자(ui/DeliveryPicker)를 띄운다 — ESC 는 그 상자부터 닫는다.
--   규칙은 systems/GuildQuests (claim · deliver · delivery_block). 오른쪽 위 [닫기] · ESC.
--   좌표(스모크 테스트): view:card_rect(n) · view:button_rect(n) · view.picker · AcceptedQuestBoardView.guild_rect() · close_rect()

local Class = require("lib.classic")
local Tween = require("lib.tween")
local Input = require("core.Input")
local Viewport = require("core.Viewport")
local I18n = require("systems.I18n")
local QuestRules = require("systems.QuestRules")
local Button = require("ui.Button")
local Draw = require("ui.Draw")
local Lettering = require("ui.Lettering")
local QuestPinCards = require("ui.QuestPinCards")
local DeliveryPicker = require("ui.DeliveryPicker")
local QUESTS = require("data.quests")
local LAYOUT = require("data.layout")
local UI = require("data.ui")

local AcceptedQuestBoardView = Class:extend()

local LG = love.graphics
local L = LAYOUT.quest_board
local K, CARD = L.cork, L.card
local C = UI.color
local SIZE = UI.font_size
local BUTTON_SPACE = 56          -- 카드 아래 [보상 수령] · [납품] 자리 (보상은 한 행에 하나 — ui/QuestPinCards)

function AcceptedQuestBoardView.close_rect()
    return L.close
end

function AcceptedQuestBoardView.guild_rect()
    return L.guild
end

function AcceptedQuestBoardView.open(workshop)
    return AcceptedQuestBoardView(workshop)
end

function AcceptedQuestBoardView:new(workshop)
    self._workshop = workshop
    self.closed, self.kind, self.redirect = false, "quests", nil
    self._time = 0
    self._anim = { scale = 0.95, alpha = 0 }
    self._tweens = Tween.Group()
    self._tweens:to(self._anim, 0.24, { scale = 1, alpha = 1 }):ease("out_back")
    self._close = Button(L.close, function() return I18n.t("guild_ui.close") end, {
        key_hint = "Esc", on_click = function() self.closed = true end,
    })
    self._guild = Button(L.guild, function() return I18n.t("board.open_guild") end, { icon = "banner",
        on_click = function()
            self.redirect, self.closed = "guild", true
        end })
    self:_rebuild()
end

local function signature(w)
    local parts = { w.day }
    for _, quest in ipairs(w.quests.board) do
        parts[#parts + 1] = quest.id .. quest.state
    end
    return table.concat(parts, "|")
end

-- 꽂을 의뢰: 맡은(진행 중 · 보상 대기) 길드 의뢰만, 게시판 가운데 정렬
function AcceptedQuestBoardView:_rebuild()
    local w = self._workshop
    self._signature = signature(w)
    self.entries = {}
    for index, quest in ipairs(w.quests.board) do
        if quest.state == "accepted" or quest.state == "done" then
            self.entries[#self.entries + 1] = { quest = quest, index = index }
        end
    end
    local n = #self.entries
    local cw = math.min(CARD.w, (K.w - 40 - CARD.gap * math.max(0, n - 1)) / math.max(1, n))
    local x0 = K.x + (K.w - (n * cw + (n - 1) * CARD.gap)) / 2
    self._buttons = {}
    for i, entry in ipairs(self.entries) do
        entry.rect = { x = x0 + (i - 1) * (cw + CARD.gap), y = CARD.top, w = cw, h = CARD.h }
        entry.tilt = (i % 2 == 0 and 1 or -1) * CARD.tilt
        self._buttons[i] = self:_card_button(i, entry)
    end
end

function AcceptedQuestBoardView:card_rect(n)
    return self.entries[n] and self.entries[n].rect
end

function AcceptedQuestBoardView:button_rect(n)
    local r = self:card_rect(n)
    return r and { x = r.x + 26, y = r.y + r.h - BUTTON_SPACE + 8, w = r.w - 52, h = L.button_h }
end

function AcceptedQuestBoardView:_card_button(n, entry)
    local quests, quest = self._workshop.quests, entry.quest
    if quest.state == "done" then
        return Button(self:button_rect(n), function() return I18n.t("guild_ui.claim") end, { style = "accent", icon = "coin",
            on_click = function() quests:claim(entry.index) end })
    elseif QuestRules.is_delivery(quest) then
        return Button(self:button_rect(n), function() return I18n.t("guild_ui.deliver") end, { icon = "stash",
            enabled = function() return quests:delivery_block(quest) == nil end,
            disabled_message = function() return I18n.t(quests:delivery_block(quest) or "quest_ui.deliver_none") end,
            on_click = function() self.picker = DeliveryPicker(self._workshop, entry.index) end })
    end
    return nil
end

function AcceptedQuestBoardView:update(dt, px, py)
    self._time = self._time + dt
    self._tweens:update(dt)
    if self.picker ~= nil then
        self.picker:update(dt, px, py)
        if self.picker.closed then
            self.picker = nil
        end
    end
    if signature(self._workshop) ~= self._signature then
        self:_rebuild()
    end
    self._close:update(dt, px, py)
    self._guild:update(dt, px, py)
    for _, button in pairs(self._buttons) do
        button:update(dt, px, py)
    end
end

-- 모든 클릭을 소비한다
function AcceptedQuestBoardView:mousepressed(x, y)
    if self.picker ~= nil then
        return self.picker:mousepressed(x, y)
    end
    for _, button in ipairs({ self._close, self._guild }) do
        if button:contains(x, y) then
            button:press()
            return true
        end
    end
    for _, button in pairs(self._buttons) do
        if button:contains(x, y) then
            button:press()
            return true
        end
    end
    return true
end

function AcceptedQuestBoardView:keypressed(key)
    if Input.is_action(key, "back") then
        if self.picker ~= nil then
            self.picker.closed = true
            return
        end
        self.closed = true
    end
end

function AcceptedQuestBoardView:can_cancel()
    return true
end

function AcceptedQuestBoardView:draw()
    local w = self._workshop
    LG.setColor(0, 0, 0, 0.7 * self._anim.alpha)
    LG.rectangle("fill", 0, 0, Viewport.width(), Viewport.height())
    LG.push()
    LG.translate(L.x + L.w / 2, L.y + L.h / 2)
    LG.scale(self._anim.scale)
    LG.translate(-(L.x + L.w / 2), -(L.y + L.h / 2))
    QuestPinCards.board(L)
    Lettering.draw(I18n.t("board.title"), L.x, L.title_y, L.w, "center", "title", "gold")
    local g = L.guild
    local count = I18n.t("board.pinned", { count = #self.entries, max = QUESTS.max_active })
    Draw.text(count, K.x + K.w - 200, g.y + 11, 200, "right", SIZE.small, C.text_dim)
    if #self.entries == 0 then
        local note = { x = K.x + (K.w - 420) / 2, y = K.y + 130, w = 420, h = 170 }
        QuestPinCards.note(note, I18n.t("board.empty"), I18n.t("board.empty_hint"))
    end
    for i, entry in ipairs(self.entries) do
        QuestPinCards.card(w, entry.quest, entry.rect, entry.quest.posted or i, entry.tilt, self._time, BUTTON_SPACE)
    end
    for _, button in pairs(self._buttons) do
        button:draw()
    end
    local picks = w.quests:selectable_count()
    if picks > 0 then
        local text = I18n.t("board.offers_waiting", { count = picks })
        local room = K.x + K.w - 210 - (g.x + g.w + 14)
        Draw.text(text, g.x + g.w + 14, g.y + 11, room, "left", Draw.fit_size(text, room, { SIZE.small, SIZE.tiny }), C.accent)
    end
    self._guild:draw()
    self._close:draw()
    LG.pop()
    if self.picker ~= nil then
        self.picker:draw()
    end
end

return AcceptedQuestBoardView

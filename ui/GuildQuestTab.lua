-- ui/GuildQuestTab.lua
-- 길드 창 [길드 의뢰] 탭 (ui/GuildModalView 가 소유 — 규칙은 systems/GuildQuests · BlackMarket, 그림 조각 ui/GuildQuestCards).
--   위 → 아래: 진행 중인 의뢰 줄(최대 2 — 진행 문구 · 진행 막대 · 달성하면 [보상 수령], 납품 의뢰는 [납품]) → 암시장 제안 줄
--   ([수락] [거절], 봉인 상자를 수락했으면 상자 3개 버튼) → 오늘의 의뢰 카드 3장([수락] — 하나를 고르면 나머지는 "오늘의 의뢰 선택
--   마감", 맡은 의뢰가 가득 · 밤이면 그 사유로 막힘). 엘리나: 카드 호버 = 안내, 수락 · 납품 · 보상 = 감사, 막힘 = 달래는 대사.
--   좌표(스모크 테스트): card_rect(i) · accept_rect(i) · strip_rect(n) · strip_button_rect(n) · market_rect() · box_rect(i)

local Class = require("lib.classic")
local I18n = require("systems.I18n")
local Button = require("ui.Button")
local Draw = require("ui.Draw")
local GuildQuestCards = require("ui.GuildQuestCards")
local QuestRules = require("systems.QuestRules")
local EVENTS = require("data.events")
local QUESTS = require("data.quests")
local LAYOUT = require("data.layout")
local UI = require("data.ui")

local GuildQuestTab = Class:extend()

local L = LAYOUT.guild
local BODY = L.body
local C = UI.color
local SIZE = UI.font_size
local RIGHT_W = 116
local TITLE_H = 22
local SORRY = { closed = "sorry_closed", full = "sorry_full", night = "sorry_night" }

function GuildQuestTab:new(workshop, clerk)
    self._workshop, self._clerk = workshop, clerk
    self._signature, self._buttons = nil, {}
    self:_rebuild()
end

local function signature(w)
    local parts = { tostring(w.black_market.event), tostring(w.black_market.accepted), tostring(w.quests.picked_day), w.day }
    for _, quest in ipairs(w.quests.board) do
        parts[#parts + 1] = quest.id .. quest.state
    end
    for _, offer in ipairs(w.quests.offers) do
        parts[#parts + 1] = offer.id .. offer.state
    end
    return table.concat(parts, "|")
end

-- 자리: 진행 중 줄 · 암시장 줄 · 카드 3장 (내용이 바뀔 때만 다시 잡는다)
function GuildQuestTab:_layout()
    local w = self._workshop
    local x, y, width = BODY.x, BODY.y, BODY.w
    self.strips = {}
    for index, quest in ipairs(w.quests.board) do
        if quest.state == "accepted" or quest.state == "done" then
            self.strips[#self.strips + 1] = { quest = quest, index = index }
        end
    end
    self.strip_title_y = #self.strips > 0 and y or nil
    y = y + (#self.strips > 0 and TITLE_H or 0)
    for _, entry in ipairs(self.strips) do
        entry.rect = { x = x, y = y, w = width, h = L.strip_h }
        y = y + L.strip_h + L.strip_gap
    end
    self.market = w.black_market.event ~= nil and { x = x, y = y, w = width, h = L.strip_h } or nil
    y = y + (self.market and L.strip_h + L.strip_gap or 0)
    self.offers_title_y = y
    y = y + TITLE_H + 4
    local cw = (width - L.card_gap * 2) / 3
    self.cards = {}
    for i = 1, QUESTS.daily_offers do
        self.cards[i] = { x = x + (i - 1) * (cw + L.card_gap), y = y, w = cw, h = BODY.y + BODY.h - y }
    end
end

function GuildQuestTab:card_rect(i)
    return self.cards[i]
end

function GuildQuestTab:accept_rect(i)
    local r = self.cards[i]
    return { x = r.x + 14, y = r.y + r.h - GuildQuestCards.BUTTON_SPACE + 6, w = r.w - 28, h = L.button_h }
end

function GuildQuestTab:strip_rect(n)
    return self.strips[n] and self.strips[n].rect
end

function GuildQuestTab:strip_button_rect(n)
    local r = self:strip_rect(n)
    return r and { x = r.x + r.w - RIGHT_W + 6, y = r.y + 4, w = RIGHT_W - 12, h = r.h - 8 }
end

function GuildQuestTab:market_rect()
    return self.market
end

-- 암시장 줄 오른쪽 버튼 자리 i (수락 · 거절 = 1 · 2, 봉인 상자 1~3)
function GuildQuestTab:box_rect(i)
    local r, bw = self.market, 98
    return r and { x = r.x + r.w - (4 - i) * (bw + 6), y = r.y + 4, w = bw, h = r.h - 8 }
end

function GuildQuestTab:_offer_button(i)
    local quests, clerk = self._workshop.quests, self._clerk
    return Button(self:accept_rect(i), function() return I18n.t("guild_ui.accept") end, {
        style = "accent", icon = "quest",
        visible = function() return quests.offers[i] ~= nil and quests.offers[i].state == "offer" end,
        enabled = function() return quests:pick_block() == nil end,
        disabled_message = function()
            local block = quests:pick_block()
            clerk:say(SORRY[block] or "sorry_closed")
            return I18n.t("guild_ui." .. (block or "closed"), { max = QUESTS.max_active })
        end,
        on_click = function()
            if quests:accept(i) then
                clerk:say("thanks_accept")
            end
        end,
    })
end

function GuildQuestTab:_strip_button(n, entry)
    local quests, clerk, quest = self._workshop.quests, self._clerk, entry.quest
    if quest.state == "done" then
        return Button(self:strip_button_rect(n), function() return I18n.t("guild_ui.claim") end, { style = "accent", icon = "coin",
            on_click = function()
                if quests:claim(entry.index) then
                    clerk:say("thanks_reward")
                end
            end })
    elseif QuestRules.is_delivery(quest) then
        return Button(self:strip_button_rect(n), function() return I18n.t("guild_ui.deliver") end, { icon = "stash",
            enabled = function() return quests:delivery_block(quest) == nil end,
            disabled_message = function() return I18n.t(quests:delivery_block(quest) or "quest_ui.deliver_none") end,
            on_click = function()
                if quests:deliver(entry.index) then
                    clerk:say("thanks_deliver")
                end
            end })
    end
    return nil
end

function GuildQuestTab:_market_buttons()
    local market, clerk = self._workshop.black_market, self._clerk
    if market.event == "mystery_boxes" and market.accepted then
        for index, box in ipairs(EVENTS.events.mystery_boxes.boxes) do
            self._buttons[#self._buttons + 1] = Button(self:box_rect(index), function()
                return market.opened[index] and I18n.t("market.box_opened") or I18n.t("market.box_open", { price = box.price })
            end, { enabled = function() return (market:box_availability(index)) end,
                disabled_message = function() return select(2, market:box_availability(index)) end,
                on_click = function() market:open_box(index) end })
        end
    elseif not market.accepted then
        self._buttons[#self._buttons + 1] = Button(self:box_rect(2), function() return I18n.t("guild_ui.market_accept") end,
            { style = "accent", on_click = function()
                if market:accept() then
                    clerk:say("thanks_accept")
                end
            end })
        self._buttons[#self._buttons + 1] = Button(self:box_rect(3), function() return I18n.t("guild_ui.market_decline") end,
            { on_click = function() market:decline() end })
    end
end

function GuildQuestTab:_rebuild()
    self._signature = signature(self._workshop)
    self:_layout()
    self._buttons = {}
    for n, entry in ipairs(self.strips) do
        self._buttons[#self._buttons + 1] = self:_strip_button(n, entry)
    end
    if self.market ~= nil then
        self:_market_buttons()
    end
    for i = 1, #self._workshop.quests.offers do
        self._buttons[#self._buttons + 1] = self:_offer_button(i)
    end
end

local function inside(r, x, y)
    return r ~= nil and x >= r.x and x <= r.x + r.w and y >= r.y and y <= r.y + r.h
end

function GuildQuestTab:update(dt, px, py)
    if signature(self._workshop) ~= self._signature then
        self:_rebuild()
    end
    for _, button in ipairs(self._buttons) do
        button:update(dt, px, py)
    end
    local key, kind = nil, nil
    for i, r in ipairs(self.cards) do
        if inside(r, px, py) and self._workshop.quests.offers[i] ~= nil then
            key, kind = "quest:" .. i, "hover_quest"
        end
    end
    for n, entry in ipairs(self.strips) do
        if inside(entry.rect, px, py) and entry.quest.state == "done" then
            key, kind = "claim:" .. n, "hover_claim"
        end
    end
    self._clerk:hover(key, kind)
end

function GuildQuestTab:mousepressed(x, y)
    for _, button in ipairs(self._buttons) do
        if button:contains(x, y) then
            button:press()
            return true
        end
    end
    return false
end

function GuildQuestTab:draw()
    local w = self._workshop
    if self.strip_title_y ~= nil then
        GuildQuestCards.section(I18n.t("guild_ui.in_progress"), BODY.x, self.strip_title_y, BODY.w)
    end
    for _, entry in ipairs(self.strips) do
        GuildQuestCards.strip(w, entry.quest, entry.rect, RIGHT_W)
    end
    if self.market ~= nil then
        GuildQuestCards.market(w, self.market, w.black_market.accepted and 3 * 104 or 2 * 104)
    end
    GuildQuestCards.section(I18n.t("guild_ui.offers_title"), BODY.x, self.offers_title_y, BODY.w)
    local offers = w.quests.offers
    if #offers == 0 then
        local r = self.cards[1]
        Draw.text(I18n.t("guild_ui.no_offers"), BODY.x, r.y + 60, BODY.w, "center", SIZE.body, C.text_dim)
    end
    local block = w.quests:pick_block()
    for i, offer in ipairs(offers) do
        local r = self.cards[i]
        local state = offer.state == "offer" and (block ~= nil and block ~= "closed" and "blocked" or "offer") or offer.state
        GuildQuestCards.card(w, offer, r, state)
        if state == "closed" then
            GuildQuestCards.banner(I18n.t("guild_ui.closed"), r)
        elseif state == "blocked" then
            GuildQuestCards.banner(I18n.t("guild_ui." .. block, { max = QUESTS.max_active }), r)
        end
    end
    for _, button in ipairs(self._buttons) do
        button:draw()
    end
end

return GuildQuestTab

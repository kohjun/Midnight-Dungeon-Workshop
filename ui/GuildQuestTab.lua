-- ui/GuildQuestTab.lua
-- 길드 창 [길드 의뢰] 탭 (ui/GuildModalView 가 소유 — 규칙은 systems/GuildQuests, 그림 조각 ui/GuildQuestCards · GuildRefreshPanel).
--   위: 갱신 패널(다음 갱신 DAY N · 이번 주기 일정 띠 · 이번 의뢰 게시일 · 상태 — 갱신일 강제 선택 중이면 붉은 경고)
--   아래: 이번 의뢰 카드 3장(기한 · 위약금 · [수락] — 하나를 고르면 나머지는 "선택 마감", 맡은 의뢰가 가득 · 밤이면 그 사유로 막힘).
--   진행 중인 의뢰 · 보상 수령 · 납품은 [의뢰] 핀 게시판(ui/AcceptedQuestBoardView)이 맡는다.
--   엘리나는 클릭에만 반응한다: 카드를 누르면 그 의뢰 안내(pick_quest), 수락 = 감사, 막힘 = 달래는 대사.
--   locked = 길드 창이 갱신일 강제 선택 중이면 참 (GuildModalView 가 매 프레임 넣는다).
--   좌표(스모크 테스트): card_rect(i) · accept_rect(i) · GuildQuestTab.REFRESH (갱신 패널)

local Class = require("lib.classic")
local I18n = require("systems.I18n")
local Button = require("ui.Button")
local Draw = require("ui.Draw")
local GuildQuestCards = require("ui.GuildQuestCards")
local GuildRefreshPanel = require("ui.GuildRefreshPanel")
local QUESTS = require("data.quests")
local LAYOUT = require("data.layout")
local UI = require("data.ui")

local GuildQuestTab = Class:extend()

local L = LAYOUT.guild
local BODY = L.body
local C = UI.color
local SIZE = UI.font_size
local SORRY = { closed = "sorry_closed", full = "sorry_full", night = "sorry_night" }
GuildQuestTab.REFRESH = L.refresh

function GuildQuestTab:new(workshop, clerk)
    self._workshop, self._clerk = workshop, clerk
    self._time, self.locked = 0, false
    self._hover, self._stamp = { 0, 0, 0 }, {}
    local top = L.refresh.y + L.refresh.h + 12
    local cw = (BODY.w - L.card_gap * 2) / 3
    self.cards = {}
    for i = 1, QUESTS.offer_count do
        self.cards[i] = { x = BODY.x + (i - 1) * (cw + L.card_gap), y = top, w = cw, h = BODY.y + BODY.h - top }
    end
    self._buttons = {}
    for i = 1, QUESTS.offer_count do
        self._buttons[i] = self:_offer_button(i)
    end
end

function GuildQuestTab:card_rect(i)
    return self.cards[i]
end

function GuildQuestTab:accept_rect(i)
    local r = self.cards[i]
    return { x = r.x + 14, y = r.y + r.h - GuildQuestCards.BUTTON_SPACE + 6, w = r.w - 28, h = L.button_h }
end

local function next_day(w)
    return GuildRefreshPanel.day(w.quests:next_refresh(w.day))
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
            return I18n.t("guild_ui." .. (block or "closed"), { max = QUESTS.max_active, date = next_day(self._workshop) })
        end,
        on_click = function()
            if quests:accept(i) then
                self._stamp[i] = self._time
                clerk:say("thanks_accept")
            end
        end,
    })
end

local function inside(r, x, y)
    return r ~= nil and x >= r.x and x <= r.x + r.w and y >= r.y and y <= r.y + r.h
end

function GuildQuestTab:update(dt, px, py)
    self._time = self._time + dt
    local speed = math.min(1, dt * 12)
    for i, r in ipairs(self.cards) do
        local offer = self._workshop.quests.offers[i]
        local hot = offer ~= nil and offer.state == "offer" and inside(r, px, py)
        self._hover[i] = (self._hover[i] or 0) + ((hot and 1 or 0) - (self._hover[i] or 0)) * speed
    end
    for _, button in ipairs(self._buttons) do
        button:update(dt, px, py)
    end
end

function GuildQuestTab:mousepressed(x, y)
    for _, button in ipairs(self._buttons) do
        if button:is_visible() and button:contains(x, y) then
            button:press()
            return true
        end
    end
    for i, r in ipairs(self.cards) do                      -- 카드 몸통을 누르면 엘리나가 그 의뢰를 소개한다
        local offer = self._workshop.quests.offers[i]
        if inside(r, x, y) and offer ~= nil and offer.state == "offer" then
            self._clerk:say("pick_quest")
            return true
        end
    end
    return false
end

function GuildQuestTab:draw()
    local w = self._workshop
    GuildRefreshPanel.draw(w, L.refresh, self.locked, self._time)
    local offers = w.quests.offers
    if #offers == 0 then
        local r = self.cards[1]
        Draw.text(I18n.t("guild_ui.no_offers", { date = next_day(w) }), BODY.x, r.y + 80, BODY.w, "center", SIZE.body, C.text_dim)
    end
    local block = w.quests:pick_block()
    for i, offer in ipairs(offers) do
        local r = self.cards[i]
        local state = offer.state == "offer" and (block ~= nil and block ~= "closed" and "blocked" or "offer") or offer.state
        local stamp_age = self._stamp[i] and (self._time - self._stamp[i]) or nil
        GuildQuestCards.card(w, offer, r, state, { hover = self._hover[i] or 0, stamp_age = stamp_age, time = self._time })
        if state == "closed" then
            GuildQuestCards.banner(I18n.t("guild_ui.closed", { date = next_day(w) }), r)
        elseif state == "blocked" then
            GuildQuestCards.banner(I18n.t("guild_ui." .. block, { max = QUESTS.max_active }), r)
        end
    end
    for _, button in ipairs(self._buttons) do
        button:draw()
    end
end

return GuildQuestTab

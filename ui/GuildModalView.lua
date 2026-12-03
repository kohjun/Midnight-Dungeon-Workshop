-- ui/GuildModalView.lua
-- 그레이븐 던전 관리 길드 창 (ui/RunOverlays 의 menu — 열려 있는 동안 게임 정지, 좌표 LAYOUT.guild).
--   왼쪽 카운터(약 33%): 접수원 엘리나 + 이름표 + 말풍선 (ui/GuildClerkView)
--   오른쪽 업무 구역: 큰 탭 3개 [길드 의뢰] [길드 상점] [경매장] (의뢰 탭에는 고를 의뢰가 있으면 배지 1, 경매 중이면 경매장 탭에 남은 초)
--   → 탭 내용 (경매장 ui/GuildAuctionTab — 하루 한 번 [경매 시작] · 40초 · 팝니다 / 삽니다 매물)
--   (ui/GuildQuestTab — 맨 위 DAY 갱신 패널 + 카드 3장 · ui/GuildShopTab — 보유 골드 · 연마석 · 날짜 · 유지비 줄 + 진열 선반)
--   상단 [길드]가 의뢰 탭으로 열고, 밤이 끝나 아침이 오면 RunState 가 고를 의뢰 · 받을 보상이 있을 때 의뢰 탭으로 스스로 연다
--   ([의뢰] = 수락한 의뢰 핀 게시판 ui/AcceptedQuestBoardView · [공방 개조] = 설계도 창 ui/UpgradeTreeModal 은 길드를 거치지 않는다).
--   ESC · 오른쪽 위 [닫기] 한 번으로 닫는다 — 단 갱신일 아침에 스스로 열린 창(opts.must_pick)은 새 후보 셋 중 하나를 수락할 때까지
--   닫히지 않는다 ([닫기]는 어둡게 · ESC 는 엘리나의 재촉 대사, 고를 수 없게 되면(가득 · 후보 없음) 풀린다).
--   엘리나는 클릭에만 반응한다 — 탭을 누르면 그 탭 안내 대사.
--   좌표(스모크 테스트): GuildModalView.tab_rect(i) · close_rect(), view:tab_view() (지금 탭 객체), view.clerk

local Class = require("lib.classic")
local Tween = require("lib.tween")
local Input = require("core.Input")
local Viewport = require("core.Viewport")
local I18n = require("systems.I18n")
local Button = require("ui.Button")
local Draw = require("ui.Draw")
local Frame = require("ui.Frame")
local Lettering = require("ui.Lettering")
local CalendarText = require("ui.CalendarText")
local GuildClerkView = require("ui.GuildClerkView")
local GuildQuestTab = require("ui.GuildQuestTab")
local GuildShopTab = require("ui.GuildShopTab")
local GuildAuctionTab = require("ui.GuildAuctionTab")
local LAYOUT = require("data.layout")
local UI = require("data.ui")
local THEME = require("data.ui_theme")
local UiSkin = require("ui.UiSkin")

local GuildModalView = Class:extend()

GuildModalView.TABS = { "quests", "shop", "auction" }
local LG = love.graphics
local L = LAYOUT.guild
local C = UI.color
local SIZE = UI.font_size
local GOLD, IRON = { 1.0, 0.82, 0.38 }, { 0.12, 0.11, 0.13 }

function GuildModalView.tab_rect(i)
    local t = L.tabs
    local w = (t.w - t.gap * (#GuildModalView.TABS - 1)) / #GuildModalView.TABS
    return { x = t.x + (i - 1) * (w + t.gap), y = t.y, w = w, h = t.h }
end

function GuildModalView.close_rect()
    return L.close
end

function GuildModalView.open(workshop, tab, opts)
    return GuildModalView(workshop, tab, opts)
end

function GuildModalView:new(workshop, tab, opts)
    self._workshop = workshop
    self.closed, self.kind = false, "guild"
    self.must_pick = opts ~= nil and opts.must_pick == true
    self._time, self._pointer = 0, { x = 0, y = 0 }
    self._anim = { scale = 0.95, alpha = 0 }
    self._tweens = Tween.Group()
    self._tweens:to(self._anim, 0.24, { scale = 1, alpha = 1 }):ease("out_back")
    self.clerk = GuildClerkView(workshop)
    self._views = {
        quests = GuildQuestTab(workshop, self.clerk), shop = GuildShopTab(workshop, self.clerk),
        auction = GuildAuctionTab(workshop, self.clerk),
    }
    self.tab = self._views[tab] ~= nil and tab or "quests"
    self._close = Button(GuildModalView.close_rect(), function() return I18n.t("guild_ui.close") end, {
        key_hint = "Esc", on_click = function() self.closed = true end,
        enabled = function() return not self:locked() end,
        disabled_message = function()
            self.clerk:say("pick_required")
            return I18n.t("guild_ui.must_pick")
        end,
    })
    if self.must_pick then
        self.clerk:say("greet_pick")
    end
    self._views.quests.locked = self:locked()
end

function GuildModalView:tab_view()
    return self._views[self.tab]
end

function GuildModalView:set_tab(tab)
    if tab ~= self.tab and self._views[tab] ~= nil then
        self.tab = tab
        self.clerk:say("tab_" .. tab)
    end
end

function GuildModalView:update(dt, pointer_x, pointer_y)
    self._time = self._time + dt
    self._pointer.x, self._pointer.y = pointer_x, pointer_y
    self._tweens:update(dt)
    self.clerk:update(dt)
    self._close:update(dt, pointer_x, pointer_y)
    self._views.quests.locked = self:locked()
    self:tab_view():update(dt, pointer_x, pointer_y)
end

-- 모든 클릭을 소비한다
function GuildModalView:mousepressed(x, y)
    if self._close:contains(x, y) then
        self._close:press()
        return true
    end
    for i, tab in ipairs(GuildModalView.TABS) do
        local r = GuildModalView.tab_rect(i)
        if x >= r.x and x <= r.x + r.w and y >= r.y and y <= r.y + r.h then
            self:set_tab(tab)
            return true
        end
    end
    self:tab_view():mousepressed(x, y)
    return true
end

-- 갱신일 아침 창: 아직 고를 수 있는 새 후보가 남아 있으면 닫을 수 없다
function GuildModalView:locked()
    return self.must_pick and self._workshop.quests:selectable_count() > 0
end

function GuildModalView:keypressed(key)
    if Input.is_action(key, "back") then
        if self:locked() then
            self._close:press()           -- 어두운 [닫기]: 엘리나의 재촉 + 사유 토스트
            return
        end
        self.closed = true
    end
end

function GuildModalView:can_cancel()
    return not self:locked()
end

function GuildModalView:_tabs()
    local badge = self._workshop.quests:selectable_count() > 0 and 1 or 0
    for i, tab in ipairs(GuildModalView.TABS) do
        local r, active = GuildModalView.tab_rect(i), tab == self.tab
        local p = self._pointer
        local hover = p.x >= r.x and p.x <= r.x + r.w and p.y >= r.y and p.y <= r.y + r.h
        if not UiSkin.tab(active, r.x, r.y, r.w, r.h, (active or hover) and 1 or 0.86) then     -- 원화 탭 리본 (없으면 코드 그림)
            Draw.set_color(active and THEME.surface_tab_active or (hover and THEME.surface_iron_hover or THEME.surface_iron))
            LG.rectangle("fill", r.x, r.y, r.w, r.h, 8, 8)
            Draw.set_color(active and GOLD or THEME.border_brass, active and 1 or 0.7)
            LG.setLineWidth(active and 2.5 or 1.5)
            LG.rectangle("line", r.x + 1, r.y + 1, r.w - 2, r.h - 2, 8, 8)
        end
        local label = I18n.t("guild_ui.tabs." .. tab)
        Draw.label_text(label, r.x, r.y + (r.h - Draw.font("button"):getHeight()) / 2, r.w, "center",
            Draw.fit_size(label, r.w - 20, { "button", SIZE.small }), active and GOLD or C.text)
        local count = (tab == "quests" and badge > 0) and badge         -- 고를 의뢰 (보상 수령은 [의뢰] 핀 게시판) · 경매 남은 초
            or (tab == "auction" and self._workshop.auction.active and math.ceil(self._workshop.auction.time_left)) or nil
        if count ~= nil then
            Draw.set_color(C.danger)
            LG.circle("fill", r.x + r.w - 16, r.y + 12, 12, 20)
            Draw.text(tostring(count), r.x + r.w - 28, r.y + 3, 24, "center", "label", { 1, 1, 1 })
        end
    end
end

function GuildModalView:_header()
    local w, h = self._workshop, L.header
    Draw.text(I18n.t("guild_ui.header", { gold = w.gold, stones = w.tempering_stones, date = CalendarText.full(w) }), h.x + 4,
        h.y + 6, h.w * 0.5, "left", SIZE.small, C.gold)
    local due, amount = w.tribute:next_due(w.day)
    local line = due == nil and I18n.t("guild_ui.upkeep_done")
        or (due == w.day and I18n.t("guild_ui.upkeep_today", { amount = amount })
        or I18n.t("guild_ui.upkeep", { date = CalendarText.date(due), amount = amount, days = due - w.day }))
    local short = due ~= nil and w.gold < amount
    Draw.text(line, h.x + h.w * 0.45, h.y + 6, h.w * 0.55 - 4, "right", Draw.fit_size(line, h.w * 0.55 - 4, { SIZE.small, SIZE.tiny }),
        short and C.danger or C.text_dim)
end

function GuildModalView:draw()
    LG.setColor(0, 0, 0, 0.68 * self._anim.alpha)
    LG.rectangle("fill", 0, 0, Viewport.width(), Viewport.height())
    LG.push()
    LG.translate(L.x + L.w / 2, L.y + L.h / 2)
    LG.scale(self._anim.scale)
    LG.translate(-(L.x + L.w / 2), -(L.y + L.h / 2))
    Frame.panel(L.x, L.y, L.w, L.h, { style = "dark", texture = "stone", texture_alpha = 0.14 })
    Lettering.draw(I18n.t("guild_ui.title"), L.x, L.title_y, L.w, "center", "title", "gold")
    self.clerk:draw(L.counter)
    self:_tabs()
    if self.tab == "shop" then                -- 의뢰 탭은 골드 · 일수 · 유지비 대신 DAY 갱신 패널
        self:_header()
    end
    self:tab_view():draw()                    -- 갱신일 아침 잠금 안내는 의뢰 탭 갱신 패널이 붉게 맥동한다
    self._close:draw()
    LG.pop()
    local view = self:tab_view()
    if view.draw_overlay ~= nil then          -- 경매 매물 정보 툴팁
        view:draw_overlay()
    end
end

return GuildModalView

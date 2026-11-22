-- ui/GuildModalView.lua
-- 그레이븐 던전 관리 길드 창 (ui/RunOverlays 의 menu — 열려 있는 동안 게임 정지, 좌표 LAYOUT.guild).
--   왼쪽 카운터(약 33%): 접수원 엘리나 + 이름표 + 말풍선 (ui/GuildClerkView)
--   오른쪽 업무 구역: 큰 탭 3개 [길드 의뢰] [길드 상점] [공방 개조] (의뢰 탭에는 할 일 수 배지) → 보유 골드 · 연마석 · "N일 / M일" ·
--   다음 결계 유지비 줄 → 탭 내용 (ui/GuildQuestTab · GuildShopTab · GuildUpgradeTab)
--   상단 [길드] = 의뢰 탭 · [의뢰] = 의뢰 탭 · [공방 개조] = 개조 탭으로 열고, 밤이 끝나 아침이 오면 RunState 가 고를 의뢰 · 받을 보상이
--   있을 때 의뢰 탭으로 스스로 연다. ESC · 오른쪽 위 [X] 한 번으로 닫는다. 탭을 바꾸면 엘리나가 그 탭 안내 대사.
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
local GuildUpgradeTab = require("ui.GuildUpgradeTab")
local LAYOUT = require("data.layout")
local UI = require("data.ui")

local GuildModalView = Class:extend()

GuildModalView.TABS = { "quests", "shop", "upgrades" }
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

function GuildModalView.open(workshop, tab)
    return GuildModalView(workshop, tab)
end

function GuildModalView:new(workshop, tab)
    self._workshop = workshop
    self.closed, self.kind = false, "guild"
    self._time, self._pointer = 0, { x = 0, y = 0 }
    self._anim = { scale = 0.95, alpha = 0 }
    self._tweens = Tween.Group()
    self._tweens:to(self._anim, 0.24, { scale = 1, alpha = 1 }):ease("out_back")
    self.clerk = GuildClerkView(workshop)
    self._views = {
        quests = GuildQuestTab(workshop, self.clerk), shop = GuildShopTab(workshop, self.clerk),
        upgrades = GuildUpgradeTab(workshop, self.clerk),
    }
    self.tab = tab or "quests"
    self._close = Button(GuildModalView.close_rect(), function() return I18n.t("guild_ui.close") end, {
        key_hint = "Esc", on_click = function() self.closed = true end,
    })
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

function GuildModalView:keypressed(key)
    if Input.is_action(key, "back") then
        self.closed = true
    end
end

function GuildModalView:can_cancel()
    return true
end

function GuildModalView:_tabs()
    local badge = self._workshop.quests:pending_total()
    for i, tab in ipairs(GuildModalView.TABS) do
        local r, active = GuildModalView.tab_rect(i), tab == self.tab
        local p = self._pointer
        local hover = p.x >= r.x and p.x <= r.x + r.w and p.y >= r.y and p.y <= r.y + r.h
        Draw.set_color(active and { 0.36, 0.22, 0.08 } or (hover and { 0.18, 0.16, 0.19 } or IRON))
        LG.rectangle("fill", r.x, r.y, r.w, r.h, 8, 8)
        Draw.set_color(active and GOLD or { 0.55, 0.45, 0.28 }, active and 1 or 0.7)
        LG.setLineWidth(active and 2.5 or 1.5)
        LG.rectangle("line", r.x + 1, r.y + 1, r.w - 2, r.h - 2, 8, 8)
        local label = I18n.t("guild_ui.tabs." .. tab)
        Draw.label_text(label, r.x, r.y + (r.h - Draw.font("button"):getHeight()) / 2, r.w, "center",
            Draw.fit_size(label, r.w - 20, { "button", SIZE.small }), active and GOLD or C.text)
        if tab == "quests" and badge > 0 then                  -- 할 일 수 배지 (고를 의뢰 · 받을 보상 · 암시장 제안)
            Draw.set_color(C.danger)
            LG.circle("fill", r.x + r.w - 14, r.y + 12, 10, 20)
            Draw.text(tostring(badge), r.x + r.w - 24, r.y + 3, 20, "center", "label", { 1, 1, 1 })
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
    self:_header()
    self:tab_view():draw()
    self._close:draw()
    LG.pop()
end

return GuildModalView

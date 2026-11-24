-- ui/PortalHudView.lua
-- 포탈 결투 전용 HUD (states/PortalBattleState 가 소유 — 규칙 계산 없음, 배치 data/layout.lua 의 portal).
--   왼쪽 위  : 주인공 HP 바 · 장착 4부위 미니 아이콘과 내구도 · 과부하 각성 남은 시간 · 균열 침식 — 가리키면 주인공 스탯/스킬 상세
--   가운데 위: 보스 이름 · HP 바 · 균열 아이기스(보호막 줄무늬 + 파훼 게이지) · 2페이즈 · 그로기 · 원정 날짜 배지
--   아래     : 바닥 아래 12% 여백의 조작 · 스킬 바 (X 공격 · C 방어 · Space 구르기 · A · S · D · F 공명 필살기) — 실시간 쿨타임
--              오버레이, F 칸은 공명 게이지가 아래에서 위로 차오르고 100% 면 황금으로 맥동 · 가리키면 스킬 · 조작 설명 (ui/PortalText)
--   오른쪽 위: 실시간 스타일 등급 배지 (ui/PortalStyleBadge) · 그 아래 ESC 안내
--   가운데   : 등장 배너(결투 전 정지 동안) · 아이기스 안내 · 토스트(장비 마모 등)

local Class = require("lib.classic")
local I18n = require("systems.I18n")
local Draw = require("ui.Draw")
local UiSkin = require("ui.UiSkin")
local Icons = require("ui.Icons")
local Tooltip = require("ui.Tooltip")
local Lettering = require("ui.Lettering")
local ItemRenderer = require("ui.ItemRenderer")
local ItemStatus = require("ui.ItemStatus")
local PortalText = require("ui.PortalText")
local PortalStyleBadge = require("ui.PortalStyleBadge")
local HERO = require("data.hero")
local LAYOUT = require("data.layout")
local UI = require("data.ui")

local PortalHudView = Class:extend()

local LG = love.graphics
local C = UI.color
local SIZE = UI.font_size
local L = LAYOUT.portal
local W = LAYOUT.screen.w
local PANEL, BORDER = { 0.05, 0.03, 0.07 }, { 0.62, 0.46, 0.82 }
local INK = { 0.12, 0.08, 0.04 }                 -- 금빛 공명 게이지 위의 글자 · 아이콘
local HP_COLOR, BOSS_COLOR, VIOLET = { 0.86, 0.22, 0.24 }, { 0.78, 0.18, 0.42 }, { 0.72, 0.46, 1 }
local KEYS = require("data.controls").portal_keys          -- 방향키 이동 · X 공격 · C 방어 · Space 회피 · A / S / D 스킬
local SLOTS = {
    { id = "attack", key = KEYS.attack, icon = "hammer" }, { id = "block", key = KEYS.block, icon = "shield" },
    { id = "roll", key = KEYS.roll, icon = "back" }, { id = "q", key = KEYS.q, icon = "flame" },
    { id = "e", key = KEYS.e, icon = "shield" }, { id = "r", key = KEYS.r, icon = "star" },
    { id = "ultimate", key = KEYS.ultimate, icon = "grid" },          -- F 공명 필살기 (진열장 무기 투영)
}
local HOVER_DELAY = 0.25

-- 스킬 바 i 번째 칸 x, y, w, h
function PortalHudView.slot_rect(i)
    local bar = L.skill_bar
    local total = #SLOTS * bar.slot_w + (#SLOTS - 1) * bar.gap
    return (W - total) / 2 + (i - 1) * (bar.slot_w + bar.gap), bar.y, bar.slot_w, bar.slot_h
end

PortalHudView.SLOTS = SLOTS

function PortalHudView:new(combat, workshop)
    self._combat, self._workshop = combat, workshop
    self.toasts, self.hover, self._hover_time = {}, nil, 0
    self.badge = PortalStyleBadge()
end

function PortalHudView:destroy()
    self.badge:destroy()
end

function PortalHudView:toast(text, kind)
    table.insert(self.toasts, 1, { text = text, kind = kind or "info", life = 2.6 })
    while #self.toasts > 3 do
        table.remove(self.toasts)
    end
end

local function inside(px, py, x, y, w, h)
    return px >= x and px <= x + w and py >= y and py <= y + h
end

function PortalHudView:update(dt, pointer)
    self.badge:update(dt)
    for i = #self.toasts, 1, -1 do
        self.toasts[i].life = self.toasts[i].life - dt
        if self.toasts[i].life <= 0 then
            table.remove(self.toasts, i)
        end
    end
    local found = nil
    local panel = L.hero_panel
    if inside(pointer.x, pointer.y, panel.x, panel.y, panel.w, panel.h) then
        found = "hero"
    end
    for i, slot in ipairs(SLOTS) do
        if inside(pointer.x, pointer.y, PortalHudView.slot_rect(i)) then
            found = slot.id
        end
    end
    self._hover_time = found ~= nil and found == self.hover and self._hover_time + dt or 0
    self.hover, self._pointer = found, pointer
end

-- 지금 보이는 툴팁 (개발 도구용): id, 줄 목록
function PortalHudView:tooltip()
    if self.hover == nil or self._hover_time < HOVER_DELAY then
        return nil
    end
    if self.hover == "hero" then
        return "hero", PortalText.hero_tooltip(self._combat), C.gold
    end
    local lines, accent = PortalText.slot_tooltip(self._combat, self.hover)
    return self.hover, lines, accent
end

function PortalHudView:_hero_panel(time)
    local p, hero = L.hero_panel, self._combat.hero
    if not UiSkin.draw("panel_frame", p.x, p.y, p.w, p.h, { alpha = 0.92 }) then
        Draw.panel(p.x, p.y, p.w, p.h, PANEL, BORDER, 8, 0.88)
    end
    Draw.text(I18n.t("portal.hud.hero"), p.x + 12, p.y + 6, 120, "left", "item_name", C.gold)
    local max_hp = math.floor(hero.max_hp + 0.5)
    Draw.text(I18n.t("portal.hud.hp", { hp = math.min(math.ceil(hero.hp), max_hp), max = max_hp }), p.x + 12, p.y + 6, p.w - 24,
        "right", SIZE.small, C.text)
    Draw.bar(p.x + 12, p.y + 30, p.w - 24, 14, hero.hp / hero.max_hp, HP_COLOR)
    if hero.shield > 0 then
        Draw.bar(p.x + 12, p.y + 30, p.w - 24, 5, hero.shield / hero.max_hp, { 0.7, 0.86, 1 }, { 0, 0, 0, 0 })
    end
    local gear = self._workshop:hero_gear()
    for i, slot in ipairs(HERO.slots) do
        local x, y = p.x + 12 + (i - 1) * 46, p.y + 52
        Draw.panel(x, y, 40, 40, { 0.1, 0.08, 0.12 }, { 0.3, 0.26, 0.34 }, 5)
        local item = gear[slot]
        if item ~= nil then
            ItemRenderer.draw(item, x + 20, y + 18, 30, { time = time, badges = false })
            ItemStatus.draw(item, x, y, 40, 40, time)
        else
            Draw.text(I18n.t("hero.slots." .. slot), x - 4, y + 13, 48, "center", SIZE.tiny, C.text_dim)
        end
    end
    local x = p.x + 12 + 4 * 46 + 4
    if hero:is_overdrive() then
        Draw.text(I18n.t("portal.hud.overdrive", { seconds = string.format("%.1f", hero.overdrive) }), x, p.y + 56, p.x + p.w - x - 8,
            "left", SIZE.small, math.sin(time * 9) > 0 and C.gold or C.overclock)
    end
    if hero.erosion > 0 then
        Draw.text(I18n.t("portal.hud.erosion"), x, p.y + 76, p.x + p.w - x - 8, "left", SIZE.small, VIOLET)
    end
end

function PortalHudView:_boss_bar(time)
    local b, boss = L.boss_bar, self._combat.boss
    if not UiSkin.draw("panel_frame", b.x, b.y, b.w, b.h, { alpha = 0.92 }) then
        Draw.panel(b.x, b.y, b.w, b.h, PANEL, BORDER, 8, 0.88)
    end
    local name = PortalText.boss_name(boss.id)
    Lettering.draw(name, b.x + 12, b.y + 4, b.w - 24, "left", Draw.fit_size(name, b.w * 0.6, { "item_name", SIZE.body }), "silver")
    local date = PortalText.date(self._combat)
    Draw.text(date, b.x + 12, b.y + 8, b.w - 24, "right", Draw.fit_size(date, b.w * 0.4, { SIZE.small, SIZE.tiny }), C.text_dim)
    Draw.bar(b.x + 12, b.y + 34, b.w - 24, 16, boss.hp / boss.max_hp, BOSS_COLOR)
    local aegis = boss.spec.aegis
    if aegis ~= nil and not boss.aegis_done then
        local mx = b.x + 12 + (b.w - 24) * aegis.at
        Draw.set_color(C.gold, 0.8)
        LG.setLineWidth(2)
        LG.line(mx, b.y + 31, mx, b.y + 53)
    end
    local status, color = nil, C.text_dim
    if boss.aegis ~= nil then
        Draw.set_color(VIOLET, 0.35 + 0.15 * math.sin(time * 6))
        LG.rectangle("fill", b.x + 12, b.y + 34, (b.w - 24) * boss.hp / boss.max_hp, 16, 8, 8)
        Draw.bar(b.x + 12, b.y + 54, b.w - 24, 6, boss.aegis.gauge, VIOLET)
        status, color = I18n.t("portal.hud.aegis", { pct = math.floor(boss.aegis.gauge * 100) }), VIOLET
    elseif boss.groggy > 0 then
        status, color = I18n.t("portal.hud.groggy"), C.gold
    elseif boss.phase == 2 then
        status, color = I18n.t("portal.hud.phase2"), C.danger
    end
    if status ~= nil then
        Draw.text(status, b.x + 12, b.y + b.h - 18, b.w - 24, "center", SIZE.tiny, color)
    end
end

function PortalHudView:_skill_bar()
    local combat = self._combat
    local hero, skills = combat.hero, combat.skills
    for i, slot in ipairs(SLOTS) do
        local x, y, w, h = PortalHudView.slot_rect(i)
        local active = (slot.id == "block" and hero.blocking) or (slot.id == "attack" and hero.swing > 0)
            or (slot.id == "r" and hero:is_overdrive())
        if slot.id == "ultimate" then
            active = combat.resonance:ready()
        end
        if not UiSkin.draw("slot_frame", x, y, w, h, { alpha = 0.95 }) then
            Draw.panel(x, y, w, h, PANEL, active and C.gold or BORDER, 7, 0.9)
        end
        local ratio = slot.id == "ultimate" and combat.resonance:ratio() or 0
        if slot.id == "ultimate" then                     -- 공명 게이지: 아래에서 위로 차오르고 100% 면 황금 맥동
            Draw.set_color(active and C.gold or { 0.55, 0.42, 0.22 }, active and 0.45 + 0.3 * math.sin(self._time * 7) or 0.55)
            LG.rectangle("fill", x + 3, y + 3 + (h - 6) * (1 - ratio), w - 6, (h - 6) * ratio, 5, 5)
        end
        Icons.draw(slot.icon, x + w / 2, y + 30, 26, ratio > 0.62 and INK or (active and C.gold or C.text), 0.9)   -- 금빛 게이지 위는 먹색
        local left, total = 0, 1
        if skills.cooldowns[slot.id] ~= nil then
            left, total = skills.cooldowns[slot.id], hero.stats.skills[slot.id].cooldown
        elseif slot.id == "roll" then
            left, total = hero.roll_cd, hero.stats.roll_cooldown
        end
        if left > 0 then
            Draw.set_color({ 0, 0, 0 }, 0.62)
            LG.rectangle("fill", x + 2, y + 2, w - 4, (h - 4) * math.min(1, left / math.max(0.01, total)), 6, 6)
            Draw.text(string.format("%.1f", left), x, y + 22, w, "center", SIZE.small, C.text)
        end
        Draw.label_text(slot.key, x + 4, y + 3, w - 8, "left", SIZE.tiny, C.gold)
        local label = I18n.t("portal.keys." .. slot.id)
        Draw.text(label, x + 2, y + h - 18, w - 4, "center", Draw.fit_size(label, w - 4, { SIZE.tiny, 11 }),
            ratio > 0.3 and INK or C.text_dim)
    end
end

function PortalHudView:_messages(time)
    local combat, boss = self._combat, self._combat.boss
    if combat:in_intro() then
        local text = I18n.t("portal.arrival." .. boss.id)
        Lettering.draw(text, 0, L.message_y - 30, W, "center", "headline", "blood", math.min(1, combat.intro * 1.5))
    elseif boss.aegis ~= nil then
        Draw.shadow_text(I18n.t("portal.aegis_hint"), 0, L.message_y, W, "center", SIZE.large, VIOLET, 0.65 + 0.35 * math.sin(time * 5))
    end
    for i, toast in ipairs(self.toasts) do
        local font = Draw.font(SIZE.small)
        local tw = font:getWidth(toast.text) + 28
        local y = L.boss_bar.y + L.boss_bar.h + 8 + (i - 1) * 28
        Draw.set_color({ 0.03, 0.03, 0.05 }, 0.88 * math.min(1, toast.life * 3))
        LG.rectangle("fill", (W - tw) / 2, y, tw, 24, 12, 12)
        Draw.text(toast.text, 0, y + 4, W, "center", SIZE.small, toast.kind == "bad" and C.danger or toast.kind == "warn" and C.accent or C.text)
    end
    Draw.text(I18n.t("portal.hud.pause"), W - 160, L.pause_y, 146, "right", SIZE.tiny, C.text_dim)
end

function PortalHudView:draw(time)
    self._time = time
    self:_hero_panel(time)
    self.badge:draw(self._combat.style, time)
    self:_boss_bar(time)
    self:_skill_bar()
    self:_messages(time)
    local _, lines, accent = self:tooltip()
    if lines ~= nil then
        Tooltip.draw_box(lines, self._pointer.x, self._pointer.y, accent)
    end
end

return PortalHudView

-- ui/EvolutionBranchModal.lua
-- 무기 3성 진화 분기 2택1 (systems/WeaponEvolution 의 pending · choose_branch — 수치 data/weapon_evolution.lua 의 branches, 문구 evolution.*).
--   어두운 석판 창: 머리에 진화한 무기 그림 · "3성 진화 · {무기}" 제목, 그 아래 카드 2장 — 집중(focus: 단일 대상) / 확산(spread: 범위 · 유틸).
--   카드마다 계열 색 테두리 · 맥동하는 문장 · 종류 · 분기 이름(금박) · 수치 효과 · [1]/[2] 칩. 클릭 · 1 / 2 키로 반드시 하나를 고른다
--   (ESC 로 닫히지 않는다 · 게임 정지). EvolutionBranchModal.wants(workshop) = 고를 무기가 있는가 (ui/MorningGuild 가 연다).

local Class = require("lib.classic")
local Tween = require("lib.tween")
local Viewport = require("core.Viewport")
local I18n = require("systems.I18n")
local Draw = require("ui.Draw")
local Frame = require("ui.Frame")
local Icons = require("ui.Icons")
local Lettering = require("ui.Lettering")
local ItemRenderer = require("ui.ItemRenderer")
local EvolutionText = require("ui.EvolutionText")
local CursorManager = require("ui.CursorManager")
local EVOLUTION = require("data.weapon_evolution")
local ITEMS = require("data.items")
local LAYOUT = require("data.layout")
local UI = require("data.ui")

local EvolutionBranchModal = Class:extend()

local LG = love.graphics
local C = UI.color
local L = LAYOUT.evolution
local EMBLEM = { focus = "flame", spread = "gem" }
local DESC_FONT = { role = "body", size = 16 }

function EvolutionBranchModal.wants(workshop)
    return workshop.result == nil and (workshop.phase == "day" or workshop.phase == "shop") and workshop.evolution:pending() ~= nil
end

function EvolutionBranchModal.open(workshop)
    return EvolutionBranchModal(workshop, workshop.evolution:pending())
end

function EvolutionBranchModal:new(workshop, item)
    self._workshop, self.item = workshop, item
    self.closed, self.kind = item == nil, "evolution"
    self.choices = EVOLUTION.branch_order
    self._time, self._hover = 0, nil
    self._anim = { alpha = 0, rise = 30 }
    self._tweens = Tween.Group()
    self._tweens:to(self._anim, 0.35, { alpha = 1, rise = 0 }):ease("out_back")
end

function EvolutionBranchModal.card_rect(i)
    local card = L.card
    local total = #EVOLUTION.branch_order * card.w + (#EVOLUTION.branch_order - 1) * card.gap
    return { x = L.x + (L.w - total) / 2 + (i - 1) * (card.w + card.gap), y = L.y + card.y, w = card.w, h = card.h }
end

function EvolutionBranchModal:pick(i)
    local id = self.choices[i]
    if id ~= nil and not self.closed and self._workshop.evolution:choose_branch(self.item, id) then
        self.closed = true
    end
end

function EvolutionBranchModal:update(dt, pointer_x, pointer_y)
    self._time = self._time + dt
    self._tweens:update(dt)
    self._hover = nil
    for i = 1, #self.choices do
        local r = EvolutionBranchModal.card_rect(i)
        if pointer_x >= r.x and pointer_x <= r.x + r.w and pointer_y >= r.y and pointer_y <= r.y + r.h then
            self._hover = i
            CursorManager.request("hover", 1)
        end
    end
end

function EvolutionBranchModal:mousepressed(x, y)
    for i = 1, #self.choices do
        local r = EvolutionBranchModal.card_rect(i)
        if x >= r.x and x <= r.x + r.w and y >= r.y and y <= r.y + r.h then
            self:pick(i)
        end
    end
    return true
end

function EvolutionBranchModal:keypressed(key)
    local index = tonumber(key)
    if index ~= nil then
        self:pick(index)
    end
end

function EvolutionBranchModal:can_cancel()
    return false
end

local function draw_card(self, i, id)
    local r = EvolutionBranchModal.card_rect(i)
    local arch = self.item.proto.archetype
    local color = (ITEMS.archetypes[arch] or {}).color or EVOLUTION.colors.star
    local hover = self._hover == i
    local pulse = 0.5 + 0.5 * math.sin(self._time * 3 + i)
    LG.push()
    LG.translate(0, (hover and -6 or 0) + self._anim.rise * (1 + i * 0.3))
    LG.setColor(0, 0, 0, 0.5)
    LG.rectangle("fill", r.x + 5, r.y + 8, r.w, r.h, 12, 12)
    Draw.set_color({ 0.12, 0.09, 0.10 })
    LG.rectangle("fill", r.x, r.y, r.w, r.h, 12, 12)
    LG.setBlendMode("add")
    Draw.glow(r.x + r.w / 2, r.y + 84, 86 + 10 * pulse, color, (hover and 0.4 or 0.22) + 0.1 * pulse)
    LG.setBlendMode("alpha")
    Draw.set_color(color, hover and 1 or 0.8)
    LG.setLineWidth(hover and 3 or 2)
    LG.rectangle("line", r.x, r.y, r.w, r.h, 12, 12)
    LG.rectangle("line", r.x + 6, r.y + 6, r.w - 12, r.h - 12, 9, 9)
    Draw.text(I18n.t("evolution.kinds." .. id), r.x, r.y + 18, r.w, "center", "label", color)
    Draw.set_color(color, 0.25 + 0.15 * pulse)
    LG.circle("fill", r.x + r.w / 2, r.y + 84, 36, 40)
    Icons.draw(EMBLEM[id] or "star", r.x + r.w / 2, r.y + 84, 38, color, 1)
    Lettering.draw(EvolutionText.branch_name(arch, id), r.x + 10, r.y + 136, r.w - 20, "center", "item_name", "gold")
    local font, desc = Draw.font(DESC_FONT), EvolutionText.branch_desc(arch, id)
    local _, rows = font:getWrap(desc, r.w - 40)
    for k, row in ipairs(rows) do
        Draw.text(row, r.x + 20, r.y + 180 + (k - 1) * font:getHeight() * 1.25, r.w - 40, "center", DESC_FONT, C.text)
    end
    Draw.set_color(color, 0.9)
    LG.rectangle("line", r.x + r.w / 2 - 22, r.y + r.h - 46, 44, 28, 6, 6)
    Draw.label_text(tostring(i), r.x + r.w / 2 - 22, r.y + r.h - 42, 44, "center", "button", color)
    LG.pop()
end

function EvolutionBranchModal:draw()
    local a = self._anim.alpha
    LG.setColor(0, 0, 0, 0.78 * a)
    LG.rectangle("fill", 0, 0, Viewport.width(), Viewport.height())
    if self.item == nil then
        return
    end
    Frame.panel(L.x, L.y, L.w, L.h, { style = "dark", texture = "stone", texture_alpha = 0.16, alpha = a })
    ItemRenderer.draw(self.item, L.x + L.w / 2, L.y + L.item_y, 64, { time = self._time })
    Lettering.draw(I18n.t("evolution.branch_title", { name = I18n.item_name(self.item) }), L.x, L.y + L.title_y, L.w,
        "center", "title", "gold", a)
    Draw.text(I18n.t("evolution.branch_sub"), L.x, L.y + L.sub_y, L.w, "center", "button", C.text_dim, a)
    for i, id in ipairs(self.choices) do
        draw_card(self, i, id)
    end
    Draw.text(I18n.t("evolution.branch_hint"), L.x, L.y + L.hint_y, L.w, "center", "label", C.text_dim, a)
end

return EvolutionBranchModal

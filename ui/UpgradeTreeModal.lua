-- ui/UpgradeTreeModal.lua
-- 공방 개조 설계도 창 (ui/RunOverlays 의 menu — kind "upgrades", 열려 있는 동안 게임 정지, 좌표 LAYOUT.upgrade_tree).
-- 낮 공방의 [공방 개조] 버튼이 길드를 거치지 않고 바로 연다. 제목 · 보유 골드 · 연마석 · 진열장 단계 · 방벽 최대 줄 →
-- 가지뻗기 트리와 상세(ui/UpgradeTreeView) → 오른쪽 위 [닫기](Esc). 규칙 계산 없음.
--   좌표(스모크 테스트): UpgradeTreeModal.close_rect(), view.tree (ui/UpgradeTreeView)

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
local UpgradeTreeView = require("ui.UpgradeTreeView")
local UPGRADES = require("data.upgrades")
local LAYOUT = require("data.layout")
local UI = require("data.ui")

local UpgradeTreeModal = Class:extend()

local LG = love.graphics
local L = LAYOUT.upgrade_tree
local C = UI.color
local SIZE = UI.font_size

function UpgradeTreeModal.close_rect()
    return L.close
end

function UpgradeTreeModal.open(workshop)
    return UpgradeTreeModal(workshop)
end

function UpgradeTreeModal:new(workshop)
    self._workshop = workshop
    self.closed, self.kind = false, "upgrades"
    self._anim = { scale = 0.95, alpha = 0 }
    self._tweens = Tween.Group()
    self._tweens:to(self._anim, 0.24, { scale = 1, alpha = 1 }):ease("out_back")
    self.tree = UpgradeTreeView(workshop)
    self._close = Button(L.close, function() return I18n.t("guild_ui.close") end, {
        key_hint = "Esc", on_click = function() self.closed = true end,
    })
end

function UpgradeTreeModal:update(dt, pointer_x, pointer_y)
    self._tweens:update(dt)
    self._close:update(dt, pointer_x, pointer_y)
    self.tree:update(dt, pointer_x, pointer_y)
end

-- 모든 클릭을 소비한다
function UpgradeTreeModal:mousepressed(x, y)
    if self._close:contains(x, y) then
        self._close:press()
        return true
    end
    self.tree:mousepressed(x, y)
    return true
end

function UpgradeTreeModal:keypressed(key)
    if Input.is_action(key, "back") then
        self.closed = true
    end
end

function UpgradeTreeModal:can_cancel()
    return true
end

function UpgradeTreeModal:draw()
    local w, h = self._workshop, L.header
    LG.setColor(0, 0, 0, 0.68 * self._anim.alpha)
    LG.rectangle("fill", 0, 0, Viewport.width(), Viewport.height())
    LG.push()
    LG.translate(L.x + L.w / 2, L.y + L.h / 2)
    LG.scale(self._anim.scale)
    LG.translate(-(L.x + L.w / 2), -(L.y + L.h / 2))
    Frame.panel(L.x, L.y, L.w, L.h, { style = "dark", texture = "stone", texture_alpha = 0.14 })
    Lettering.draw(I18n.t("guild_ui.tree_title"), L.x, L.title_y, L.w, "center", "title", "gold")
    local line = I18n.t("guild_ui.tree_header", { gold = w.gold, stones = w.tempering_stones, date = CalendarText.full(w),
        stage = UPGRADES.grid_stages[w.upgrades:grid_stage()].label, max_hp = w.max_hp })
    Draw.text(line, h.x, h.y, h.w, "center", Draw.fit_size(line, h.w, { SIZE.small, SIZE.tiny }), C.gold)
    self.tree:draw()
    self._close:draw()
    LG.pop()
end

return UpgradeTreeModal

-- 도감과 캠페인 수기에서 같은 삽화 열람기를 사용한다. 선택한 원화 한 장만 참조한다.
local Class = require("lib.classic")
local Input = require("core.Input")
local Viewport = require("core.Viewport")
local I18n = require("systems.I18n")
local Art = require("ui.StoryArt")
local Draw = require("ui.Draw")
local Cursor = require("ui.CursorManager")
local C = require("data.ui").color
local LG = love.graphics
local Illustration = Class:extend()
local DARK, LIGHT = { 0.085, 0.065, 0.06 }, { 0.22, 0.16, 0.09 }

function Illustration:new(x, y)
    self.rect = { x = x, y = y, w = 244, h = 42 }
    self.expanded = false
end

-- 잠김 · 닫기 · 다른 도감 탭은 nil. 동일 항목을 다시 눌러도 파일을 다시 읽지 않는다.
function Illustration:select(id)
    self.expanded, self.hover = false, false
    if self.id == id then return end
    if self.image then self.image:release() end
    self.id, self.image = id, nil
    if id then self.image = Art.load(id) end
end

function Illustration:contains(x, y)
    local r = self.rect
    return self.image and x >= r.x and x <= r.x + r.w and y >= r.y and y <= r.y + r.h
end

function Illustration:update(x, y)
    self.hover = self.expanded or self:contains(x, y)
    if self.hover then Cursor.request("hover", 1) end
end

function Illustration:mousepressed(x, y)
    if self.expanded or self:contains(x, y) then
        self.expanded = not self.expanded
        return true
    end
end

function Illustration:keypressed(key)
    if self.image and key == "space" then
        self.expanded = not self.expanded
        return true
    end
    if self.expanded and Input.is_action(key, "back") then
        self.expanded = false
        return true
    end
end

function Illustration:draw_button()
    if not self.image then return end
    local r = self.rect
    local text = I18n.t("archive.view_art")
    Draw.panel(r.x, r.y, r.w, r.h, self.hover and LIGHT or DARK, self.hover and C.gold or C.accent, 5)
    Art.draw(self.image, r.x + 5, r.y + 4, 62, 34)
    Draw.label_text(text, r.x + 69, r.y + 12, r.w - 76, "center", Draw.fit_size(text, r.w - 76, { 15, 14, 13 }), C.gold)
end

function Illustration:draw_full()
    if not self.expanded or not self.image then return false end
    local w, h = Viewport.width(), Viewport.height()
    LG.setColor(0.023, 0.018, 0.022, 1)
    LG.rectangle("fill", 0, 0, w, h)
    Art.draw(self.image, 0, 0, w, h - 40)
    Draw.label_text(I18n.t("archive.back_to_text"), 0, h - 31, w, "center", 16, C.gold)
    return true
end

return Illustration

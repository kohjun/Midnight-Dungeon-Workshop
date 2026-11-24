-- ui/UnlockNotice.lua
-- 점진적 해금 안내 팝업 (systems/RunUnlock 의 pending_notice — 수치 data/unlock_schedule.lua, 문구 로케일 unlock.* · clerk.unlock_*).
--   2 · 3일차 아침: 왼쪽 카운터에 길드 접수원 엘리나(ui/GuildClerkView — 원화 · 호흡 · 말풍선 대사) + 오른쪽에 새로 열린 기능 목록
--   1일차 밤 과부하 레버: 엘리나 없이 가운데 짧은 카드 (튜토리얼 런은 튜토리얼 단계가 대신 안내하므로 띄우지 않는다)
--   [알겠습니다] · Enter · Space · ESC 로 닫으면 acknowledge — 열려 있는 동안 게임은 멈춘다 (ui/RunOverlays 의 시스템 메뉴 층).
--   UnlockNotice.wants(workshop) = 지금 띄울 안내가 있는가 (ui/MorningGuild 가 아침 길드 창보다 먼저 연다).

local Class = require("lib.classic")
local Tween = require("lib.tween")
local Input = require("core.Input")
local Viewport = require("core.Viewport")
local I18n = require("systems.I18n")
local Button = require("ui.Button")
local Draw = require("ui.Draw")
local Frame = require("ui.Frame")
local Icons = require("ui.Icons")
local Lettering = require("ui.Lettering")
local GuildClerkView = require("ui.GuildClerkView")
local LAYOUT = require("data.layout")
local UI = require("data.ui")

local UnlockNotice = Class:extend()

local LG = love.graphics
local C = UI.color
local L = LAYOUT.unlock_notice
local FEATURE_ICONS = { overclock = "flame", guild = "banner", quests = "quest", gear = "shield", upgrades = "hammer" }
local DESC_FONT = { role = "body", size = 15 }

-- 지금 띄울 안내가 있는가 (튜토리얼 런의 과부하 레버 안내는 튜토리얼 단계가 맡는다 — 본 것으로 넘긴다)
function UnlockNotice.wants(workshop)
    local notice = workshop.unlock:pending_notice()
    if notice == nil or workshop.result ~= nil then
        return false
    end
    if not notice.clerk and workshop.tutorial ~= nil then
        workshop.unlock:acknowledge(notice.id)
        return false
    end
    local phase = workshop.phase
    return (notice.clerk and phase == "day") or (not notice.clerk and phase == "night")
end

function UnlockNotice.open(workshop)
    return UnlockNotice(workshop, workshop.unlock:pending_notice())
end

function UnlockNotice:new(workshop, notice)
    self._workshop, self.notice = workshop, notice
    self.closed, self.kind = false, "unlock"
    self._time = 0
    self._anim = { scale = 0.94, alpha = 0 }
    self._tweens = Tween.Group()
    self._tweens:to(self._anim, 0.26, { scale = 1, alpha = 1 }):ease("out_back")
    self._box = notice.clerk and L.clerk or L.card
    if notice.clerk then
        self.clerk = GuildClerkView(workshop)
        self.clerk:say(notice.line)
    end
    local box = self._box
    local r = { x = box.x + box.w - L.confirm.w - 28, y = box.y + box.h - L.confirm.h - 22, w = L.confirm.w, h = L.confirm.h }
    if not notice.clerk then
        r.x = box.x + (box.w - r.w) / 2
    end
    self._confirm = Button(r, function() return I18n.t("unlock.confirm") end, {
        style = "accent", icon = "play", key_hint = "Enter", on_click = function() self:close() end,
    })
end

function UnlockNotice:confirm_rect()
    return self._confirm.rect
end

function UnlockNotice:close()
    if not self.closed then
        self._workshop.unlock:acknowledge(self.notice.id)
        self.closed = true
    end
end

function UnlockNotice:update(dt, pointer_x, pointer_y)
    self._time = self._time + dt
    self._tweens:update(dt)
    if self.clerk ~= nil then
        self.clerk:update(dt)
    end
    self._confirm:update(dt, pointer_x, pointer_y)
end

function UnlockNotice:mousepressed(x, y)
    if self._confirm:contains(x, y) then
        self._confirm:press()
    end
    return true
end

function UnlockNotice:keypressed(key)
    if Input.is_action(key, "back") or Input.is_action(key, "confirm") or key == "space" or key == "return" then
        self:close()
    end
end

function UnlockNotice:can_cancel()
    return true
end

-- 새로 열린 기능 한 줄: 메달 아이콘 + 이름(금빛) + 설명 (줄바꿈). 반환: 다음 줄 y
local function feature_row(id, x, y, w, time)
    local pulse = 0.5 + 0.5 * math.sin(time * 3)
    Draw.set_color(C.gold, 0.18 + 0.12 * pulse)
    LG.circle("fill", x + 24, y + 22, 24, 32)
    Draw.set_color(C.gold, 0.9)
    LG.setLineWidth(2)
    LG.circle("line", x + 24, y + 22, 24, 32)
    Icons.draw(FEATURE_ICONS[id] or "star", x + 24, y + 22, 26, C.gold, 1)
    local tx, tw = x + 60, w - 60
    Draw.text(I18n.t("unlock.features." .. id .. ".name"), tx, y, tw, "left", "item_name", C.gold)
    local desc = I18n.t("unlock.features." .. id .. ".desc")
    local font = Draw.font(DESC_FONT)
    local _, rows = font:getWrap(desc, tw)
    local step = font:getHeight() * 1.22
    for i, row in ipairs(rows) do
        Draw.text(row, tx, y + 26 + (i - 1) * step, tw + 4, "left", DESC_FONT, C.text)
    end
    return y + math.max(52, 30 + #rows * step) + 14
end

function UnlockNotice:draw()
    local a, box = self._anim.alpha, self._box
    LG.setColor(0, 0, 0, 0.66 * a)
    LG.rectangle("fill", 0, 0, Viewport.width(), Viewport.height())
    LG.push()
    LG.translate(box.x + box.w / 2, box.y + box.h / 2)
    LG.scale(self._anim.scale)
    LG.translate(-(box.x + box.w / 2), -(box.y + box.h / 2))
    Frame.panel(box.x, box.y, box.w, box.h, { style = "dark", texture = "stone", texture_alpha = 0.14 })
    local body_x = box.x + 30
    if self.clerk ~= nil then
        self.clerk:draw(L.counter)
        body_x = L.counter.x + L.counter.w + 26
    end
    local body_w = box.x + box.w - 30 - body_x
    Draw.text(I18n.t("unlock.new"), body_x, box.y + L.title_y - 22, body_w, "left", "label", C.accent)
    Lettering.draw(I18n.t("unlock.notice." .. self.notice.id), body_x, box.y + L.title_y, body_w, "left", "title", "gold")
    local y = box.y + L.title_y + 54
    for _, id in ipairs(self.notice.features) do
        y = feature_row(id, body_x, y, body_w, self._time)
    end
    self._confirm:draw()
    LG.pop()
end

return UnlockNotice

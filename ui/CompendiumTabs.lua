-- ui/CompendiumTabs.lua
-- 유물 도감 창 왼쪽 위 탭: [유물] [도전과제] [스승의 기록] (ui/CompendiumModal 이 쓴다 — 좌표는 data/layout.lua 의 compendium 기준).
--   rect(i) · hit(x, y) → 탭 id · next(id) = Tab 키 순환 · draw(active, time) — [스승의 기록]에 읽지 않은 기록 수 배지(systems/MasterLore).

local I18n = require("systems.I18n")
local MasterLore = require("systems.MasterLore")
local Archive = require("systems.StoryArchive")
local Draw = require("ui.Draw")
local Frame = require("ui.Frame")
local UiSkin = require("ui.UiSkin")
local THEME = require("data.ui_theme")
local LAYOUT = require("data.layout")
local UI = require("data.ui")

local CompendiumTabs = {}

local C = UI.color
local SIZE = UI.font_size
local L = LAYOUT.compendium
local TABS = { "relics", "achievements", "lore", "combos" }
local LABELS = { relics = "steam.tab_relics", achievements = "steam.tab_achievements", lore = "lore.tab", combos = "compendium.combos" }
local TAB = { w = 150, h = 32, gap = 8 }

CompendiumTabs.IDS = TABS

function CompendiumTabs.rect(index)
    return { x = L.x + 24 + (index - 1) * (TAB.w + TAB.gap), y = L.y + 16, w = TAB.w, h = TAB.h }
end

function CompendiumTabs.hit(x, y)
    for index, id in ipairs(TABS) do
        local r = CompendiumTabs.rect(index)
        if x >= r.x and x <= r.x + r.w and y >= r.y and y <= r.y + r.h then
            return id
        end
    end
    return nil
end

function CompendiumTabs.next(id)
    for index, tab in ipairs(TABS) do
        if tab == id then
            return TABS[index % #TABS + 1]
        end
    end
    return TABS[1]
end

-- 읽지 않은 '스승의 기록' 수 (배지)
function CompendiumTabs.badge(id)
    if id ~= "lore" then
        return 0
    end
    local _, _, unseen = MasterLore.counts()
    return unseen + Archive.unread()
end

function CompendiumTabs.draw(active_id, time)
    for index, id in ipairs(TABS) do
        local r, active = CompendiumTabs.rect(index), active_id == id
        local skinned = UiSkin.tab(active, r.x, r.y, r.w, r.h)     -- 원화 탭 리본 (없으면 코드 그림)
        if not skinned then
            Frame.inset(r.x, r.y, r.w, r.h, 7, active and THEME.surface_tab_active or THEME.surface_iron)
        end
        if active and not skinned then
            Draw.set_color(C.gold, 0.9)
            love.graphics.setLineWidth(2)
            love.graphics.rectangle("line", r.x + 1, r.y + 1, r.w - 2, r.h - 2, 7, 7)
        end
        local label = I18n.t(LABELS[id])
        Draw.label_text(label, r.x, r.y + (r.h - 18) / 2, r.w, "center", Draw.fit_size(label, r.w - 12, { "button", SIZE.small, SIZE.tiny }),
            active and C.gold or C.text_dim)
        local badge = CompendiumTabs.badge(id)
        if badge > 0 then                   -- 새 기록: 탭 오른쪽 위 붉은 배지
            local bx, by = r.x + r.w - 6, r.y + 2
            Draw.set_color(C.danger, 0.85 + 0.15 * math.sin((time or 0) * 5))
            love.graphics.circle("fill", bx, by, 10, 20)
            Draw.label_text(tostring(badge), bx - 10, by - 8, 20, "center", SIZE.tiny, { 1, 1, 1 })
        end
    end
end

return CompendiumTabs

-- ui/UpgradeTreeZones.lua
-- 공방 개조 설계도의 갈래 영역 (ui/UpgradeTreeView 가 연결선 · 노드 아래에 그린다): 갈래마다 옅은 색 영역 상자 + 바깥쪽 갈래 이름
-- (data/upgrades.lua 의 zones · branch_colors, 좌표 LAYOUT.upgrade_tree.tree.zones). rect(zone) · label_rect(zone) 은 스모크 테스트용

local I18n = require("systems.I18n")
local Draw = require("ui.Draw")
local TooltipBox = require("ui.TooltipBox")
local UPGRADES = require("data.upgrades")
local LAYOUT = require("data.layout")

local UpgradeTreeZones = {}

local LG = love.graphics
local T = LAYOUT.upgrade_tree.tree
local Z = T.zones
local LABEL_SIZE = "label"

local function row_y(row)
    return T.y + 18 + row * T.row
end

function UpgradeTreeZones.rect(zone)
    local side = Z[zone.side]
    local top = row_y(zone.rows[1]) - Z.top
    return { x = side.x, y = top, w = side.w, h = row_y(zone.rows[2]) + Z.bottom - top }
end

-- 갈래 이름 칸: 왼쪽 영역은 상자 왼쪽 끝, 오른쪽 영역은 오른쪽 끝 (노드 열 바깥)
function UpgradeTreeZones.label_rect(zone)
    local r = UpgradeTreeZones.rect(zone)
    local x = zone.side == "left" and r.x + 4 or r.x + r.w - Z.label_w - 4
    return { x = x, y = r.y, w = Z.label_w, h = r.h }
end

function UpgradeTreeZones.draw()
    for _, zone in ipairs(UPGRADES.zones) do
        local r, color = UpgradeTreeZones.rect(zone), UPGRADES.branch_colors[zone.branch]
        Draw.set_color(color, 0.06)
        LG.rectangle("fill", r.x, r.y, r.w, r.h, 8, 8)
        Draw.set_color(color, 0.28)
        LG.setLineWidth(1.5)
        LG.rectangle("line", r.x + 0.5, r.y + 0.5, r.w - 1, r.h - 1, 8, 8)
        local label = UpgradeTreeZones.label_rect(zone)
        local rows, step = TooltipBox.rows(I18n.t("guild_ui.branch." .. zone.branch), LABEL_SIZE, label.w)
        local y = label.y + (label.h - #rows * step) / 2
        for i, text in ipairs(rows) do
            Draw.text(text, label.x, y + (i - 1) * step, label.w, "center", LABEL_SIZE, color)
        end
    end
end

return UpgradeTreeZones

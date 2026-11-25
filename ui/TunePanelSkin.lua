-- ui/TunePanelSkin.lua
-- --tune [UI] 탭 (개발 도구 — 배포 빌드에서 빠진다): 9-슬라이스 스킨 슬롯(data/ui_skin.lua) 10개의 인식 상태(파일 · 크기),
-- 고른 슬롯의 여백 L · R · T · B 슬라이더(실시간 — 쿼드는 여백마다 새로 만든다) · 미리보기,
-- [스킨 다시 읽기] = UiSkin.reload() · [이미지 스킨 | 코드 폴백] 토글 = UiSkin.set_enabled (코드 그림과 바로 비교).
-- 스킨 이미지는 사람이 직접 그려 assets/ui/ 에 넣는다 — 이 탭은 넣은 그림의 여백만 맞춘다.

local I18n = require("systems.I18n")
local TuneOverrides = require("systems.TuneOverrides")
local Draw = require("ui.Draw")
local UiSkin = require("ui.UiSkin")
local W = require("ui.TunePanelWidgets")
local SCHEMA = require("data.tune_schema")
local UI = require("data.ui")

local Skin = {}

local LG = love.graphics
local C = UI.color
local LINE_H = 21
local PREVIEW_H = 92
Skin.LIST_TOP = 32            -- 탭 영역 위에서 슬롯 목록까지 (스모크 테스트가 같은 값으로 누른다)
Skin.LINE_H = LINE_H

local function areas(area)
    local half = (area.w - 8) / 2
    local reload = W.rect(area.x, area.y, half, 24)
    local mode = W.rect(area.x + half + 8, area.y, half, 24)
    local list = W.rect(area.x, area.y + Skin.LIST_TOP, area.w, LINE_H * #require("data.ui_skin").order)
    local sliders = W.rect(area.x, list.y + list.h + 8, area.w, W.ROW * 4)
    local preview = W.rect(area.x, area.y + area.h - PREVIEW_H, area.w, PREVIEW_H)
    return reload, mode, list, sliders, preview
end

local function slider_rows(sliders, slot)
    local rows = {}
    for i, side in ipairs(SCHEMA.ui.sides) do
        rows[i] = { path = "ui_skin.slots." .. slot .. "." .. side, side = side,
            rect = W.rect(sliders.x, sliders.y + (i - 1) * W.ROW, sliders.w, W.ROW) }
    end
    return rows
end

-- 고른 슬롯을 그 쓰임새 모양으로 (이미지가 없거나 꺼져 있으면 점선 칸)
local function draw_preview(rect, slot)
    Draw.set_color(W.BG, 0.6)
    LG.rectangle("fill", rect.x, rect.y, rect.w, rect.h, 4, 4)
    local cx, cy = rect.x + rect.w / 2, rect.y + rect.h / 2
    local ok
    if slot == "bar_frame" or slot == "bar_fill" then
        ok = UiSkin.bar(cx - 140, cy - 8, 280, 16, 0.62, C.gold)
    elseif slot == "divider" then
        ok = UiSkin.divider(cx - 140, cy, 280, C.gold, 1)
    elseif slot:sub(1, 4) == "btn_" then
        ok = UiSkin.draw(slot, cx - 90, cy - 20, 180, 40)
    elseif slot == "slot_frame" then
        ok = UiSkin.draw(slot, cx - 34, cy - 34, 68, 68)
    else
        ok = UiSkin.draw(slot, cx - 150, cy - 38, 300, 76)
    end
    if not ok then
        Draw.set_color(C.text_disabled, 0.7)
        LG.setLineWidth(1)
        LG.rectangle("line", cx - 150.5, cy - 30.5, 301, 61, 4, 4)
        Draw.text(I18n.t("tune.ui.mode_code"), rect.x, cy - 9, rect.w, "center", W.LABEL, C.text_disabled)
    end
end

function Skin.draw(panel, area)
    local reload, mode, list, sliders, preview = areas(area)
    W.button(reload, I18n.t("tune.ui.reload"), { hot = W.inside(reload, panel.px, panel.py) })
    W.button(mode, I18n.t(UiSkin.enabled() and "tune.ui.mode_image" or "tune.ui.mode_code"),
        { active = UiSkin.enabled(), hot = W.inside(mode, panel.px, panel.py) })
    for i, status in ipairs(UiSkin.status()) do
        local row = W.rect(list.x, list.y + (i - 1) * LINE_H, list.w, LINE_H)
        if panel.slot == status.slot then
            Draw.set_color(C.gold, 0.18)
            LG.rectangle("fill", row.x, row.y, row.w, row.h)
        end
        Draw.text(status.slot, row.x + 6, row.y + 3, 160, "left", W.SMALL, C.text)
        local text = status.found and (I18n.t("tune.ui.found") .. "  " .. status.width .. "x" .. status.height)
            or I18n.t("tune.ui.missing")
        Draw.text(text, row.x + 170, row.y + 3, 120, "left", W.SMALL, status.found and C.good or C.text_disabled)
        local insets = string.format("%d %d %d %d", status.left, status.right, status.top, status.bottom)
        Draw.text(insets, row.x + row.w - 110, row.y + 3, 104, "right", W.SMALL, C.text_dim)
    end
    for _, row in ipairs(slider_rows(sliders, panel.slot)) do
        W.slider(row.rect, I18n.t("tune.ui.sides." .. row.side), TuneOverrides.get(row.path), TuneOverrides.default(row.path),
            SCHEMA.ui.inset, panel:dragging(row.path) or W.inside(row.rect, panel.px, panel.py))
    end
    draw_preview(preview, panel.slot)
end

function Skin.press(panel, area, x, y)
    local reload, mode, list, sliders = areas(area)
    if W.inside(reload, x, y) then
        UiSkin.reload()
        local found = 0
        for _, status in ipairs(UiSkin.status()) do
            found = found + (status.found and 1 or 0)
        end
        panel:toast(I18n.t("tune.ui.reloaded", { count = found, total = #UiSkin.status() }))
        return true
    elseif W.inside(mode, x, y) then
        UiSkin.set_enabled(not UiSkin.enabled())
        return true
    elseif W.inside(list, x, y) then
        local status = UiSkin.status()[math.floor((y - list.y) / LINE_H) + 1]
        if status ~= nil then
            panel.slot = status.slot
        end
        return true
    end
    for _, row in ipairs(slider_rows(sliders, panel.slot)) do
        if W.inside(row.rect, x, y) then
            panel:start_drag(row.path, row.rect, SCHEMA.ui.inset, x)
            return true
        end
    end
    return W.inside(area, x, y)
end

return Skin

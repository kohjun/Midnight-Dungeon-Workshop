-- ui/TunePanelSkin.lua
-- --tune [UI] 탭 (개발 도구 — 배포 빌드에서 빠진다): 9-슬라이스 스킨 슬롯 11개(data/ui_skin.lua) · 2D VFX 시트 10종(ui/VfxSprites).
-- assets/ui/ · assets/vfx/ 파일은 부팅 시 자동 적용되며, 여기서 [스킨 적용: ON/OFF] · [VFX 적용: ON/OFF] 로 코드 폴백과 즉시 비교한다.
-- 고른 슬롯의 여백 L · R · T · B 및 배율 슬라이더를 끌면 게임 화면과 아래 미리보기에 실시간 반영되고, [현재 값 저장]으로 저장한다.

local I18n = require("systems.I18n")
local TuneOverrides = require("systems.TuneOverrides")
local Draw = require("ui.Draw")
local UiSkin = require("ui.UiSkin")
local VfxSprites = require("ui.VfxSprites")
local W = require("ui.TunePanelWidgets")
local SCHEMA = require("data.tune_schema")
local SKIN = require("data.ui_skin")
local UI = require("data.ui")

local Skin = {}

local LG = love.graphics
local C = UI.color
local LINE_H = 21
local PREVIEW_H = 98
Skin.LIST_TOP = 32            -- 탭 영역 위에서 슬롯 목록까지 (스모크 테스트가 같은 값으로 누른다)
Skin.LINE_H = LINE_H

local function areas(area)
    local half = (area.w - 8) / 2
    local reload = W.rect(area.x, area.y, half, 24)
    local mode = W.rect(area.x + half + 8, area.y, half, 24)
    local list = W.rect(area.x, area.y + Skin.LIST_TOP, area.w, LINE_H * #SKIN.order)
    local sliders = W.rect(area.x, list.y + list.h + 8, area.w, W.ROW * 5)
    local tools_y = sliders.y + sliders.h + 6
    local vfx_btn = W.rect(area.x, tools_y, half, 24)
    local folder_btn = W.rect(area.x + half + 8, tools_y, half, 24)
    local preview = W.rect(area.x, area.y + area.h - PREVIEW_H, area.w, PREVIEW_H)
    return reload, mode, list, sliders, vfx_btn, folder_btn, preview
end

local function slider_rows(sliders, slot)
    local rows = {}
    for i, side in ipairs(SCHEMA.ui.sides) do
        rows[i] = { path = "ui_skin.slots." .. slot .. "." .. side, label = "tune.ui.sides." .. side, spec = SCHEMA.ui.inset,
            rect = W.rect(sliders.x, sliders.y + (i - 1) * W.ROW, sliders.w, W.ROW) }
    end
    rows[5] = { path = "ui_skin.slots." .. slot .. ".scale", label = "tune.ui.scale", spec = SCHEMA.ui.scale,
        rect = W.rect(sliders.x, sliders.y + 4 * W.ROW, sliders.w, W.ROW) }
    return rows
end

local function count_found(list)
    local n = 0
    for _, item in ipairs(list) do
        n = n + (item.found and 1 or 0)
    end
    return n, #list
end

-- 고른 슬롯을 그 쓰임새 모양으로 미리보기 (이미지가 없거나 꺼져 있으면 코드 폴백 표시)
local function draw_preview(rect, slot)
    Draw.set_color(W.BG, 0.65)
    LG.rectangle("fill", rect.x, rect.y, rect.w, rect.h, 4, 4)
    local cx, cy = rect.x + rect.w / 2, rect.y + rect.h / 2 - 7
    local ok
    if slot == "bar_frame" or slot == "bar_fill" or slot == "gauge_frame" then
        ok = UiSkin.bar(cx - 140, cy - 8, 280, 16, 0.62, C.gold)
    elseif slot == "divider" then
        ok = UiSkin.divider(cx - 140, cy, 280, C.gold, 1)
    elseif slot:sub(1, 4) == "btn_" then
        ok = UiSkin.draw(slot, cx - 90, cy - 20, 180, 40)
    elseif slot == "slot_frame" then
        ok = UiSkin.draw(slot, cx - 32, cy - 32, 64, 64)
    else
        ok = UiSkin.draw(slot, cx - 150, cy - 32, 300, 64)
    end
    if not ok then
        Draw.set_color(C.text_disabled, 0.7)
        LG.setLineWidth(1)
        LG.rectangle("line", cx - 150.5, cy - 26.5, 301, 53, 4, 4)
        Draw.text(I18n.t("tune.ui.mode_code"), rect.x, cy - 9, rect.w, "center", W.LABEL, C.text_disabled)
    end
    Draw.text(I18n.t("tune.ui.guide"), rect.x + 6, rect.y + rect.h - 17, rect.w - 12, "center", W.SMALL, C.text_dim)
end

function Skin.draw(panel, area)
    local reload, mode, list, sliders, vfx_btn, folder_btn, preview = areas(area)
    local skin_on, vfx_on = UiSkin.enabled(), VfxSprites.enabled()
    local vx_n, vx_t = count_found(VfxSprites.status())
    W.button(reload, I18n.t("tune.ui.reload"), { hot = W.inside(reload, panel.px, panel.py) })
    W.button(mode, I18n.t(skin_on and "tune.ui.mode_image" or "tune.ui.mode_code"),
        { ok = skin_on, hot = W.inside(mode, panel.px, panel.py) })
    for i, status in ipairs(UiSkin.status()) do
        local row = W.rect(list.x, list.y + (i - 1) * LINE_H, list.w, LINE_H)
        local hot = W.inside(row, panel.px, panel.py)
        if panel.slot == status.slot then
            Draw.set_color(C.gold, 0.22)
            LG.rectangle("fill", row.x, row.y, row.w, row.h)
        elseif hot then
            Draw.set_color(C.text, 0.07)
            LG.rectangle("fill", row.x, row.y, row.w, row.h)
        end
        local name = I18n.t("tune.ui.slots." .. status.slot)
        Draw.text(name, row.x + 6, row.y + 3, 152, "left", W.SMALL, C.text)
        local state_text = status.found and (I18n.t(skin_on and "tune.ui.found" or "tune.ui.paused") .. " " .. status.width .. "x" .. status.height)
            or I18n.t("tune.ui.missing")
        local state_col = status.found and (skin_on and C.good or W.CHANGED) or C.text_disabled
        Draw.text(state_text, row.x + 162, row.y + 3, 134, "left", W.SMALL, state_col)
        local insets = string.format("%d %d %d %d", status.left, status.right, status.top, status.bottom)
        Draw.text(insets, row.x + row.w - 104, row.y + 3, 98, "right", W.SMALL, C.text_dim)
    end
    for _, row in ipairs(slider_rows(sliders, panel.slot)) do
        W.slider(row.rect, I18n.t(row.label), TuneOverrides.get(row.path), TuneOverrides.default(row.path),
            row.spec, panel:dragging(row.path) or W.inside(row.rect, panel.px, panel.py))
    end
    W.button(vfx_btn, I18n.t(vfx_on and "tune.ui.vfx_on" or "tune.ui.vfx_off", { count = vx_n, total = vx_t }),
        { ok = vfx_on, hot = W.inside(vfx_btn, panel.px, panel.py) })
    W.button(folder_btn, I18n.t("tune.ui.open_folder"), { hot = W.inside(folder_btn, panel.px, panel.py) })
    draw_preview(preview, panel.slot)
end

function Skin.press(panel, area, x, y)
    local reload, mode, list, sliders, vfx_btn, folder_btn = areas(area)
    if W.inside(reload, x, y) then
        UiSkin.reload()
        VfxSprites.reload()
        local sk_n, sk_t = count_found(UiSkin.status())
        local vx_n, vx_t = count_found(VfxSprites.status())
        panel:toast(I18n.t("tune.ui.reloaded", { count = sk_n, total = sk_t, vfx = vx_n, vfx_total = vx_t }))
        return true
    elseif W.inside(mode, x, y) then
        local next_on = not UiSkin.enabled()
        UiSkin.set_enabled(next_on)
        panel:toast(I18n.t(next_on and "tune.ui.mode_image" or "tune.ui.mode_code"))
        return true
    elseif W.inside(vfx_btn, x, y) then
        local next_on = not VfxSprites.enabled()
        VfxSprites.set_enabled(next_on)
        local vx_n, vx_t = count_found(VfxSprites.status())
        panel:toast(I18n.t(next_on and "tune.ui.vfx_on" or "tune.ui.vfx_off", { count = vx_n, total = vx_t }))
        return true
    elseif W.inside(folder_btn, x, y) then
        panel:open_folder(SKIN.dir)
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
            panel:start_drag(row.path, row.rect, row.spec, x)
            return true
        end
    end
    return W.inside(area, x, y)
end

return Skin

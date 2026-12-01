-- ui/TunePanelFeel.lua
-- --tune [손맛] 탭 (개발 도구 — 배포 빌드에서 빠진다): data/tune_schema.lua 의 feel 그룹(용광로 · 밤 레인 · 포탈 결투)마다
-- 머리줄 + [테스트] 데모 버튼(+ group.toggle 이 있으면 그 경로의 ON/OFF 버튼), 항목마다 슬라이더(기본값 눈금 · 바뀐 값은 호박색). 끌면 그 값이 data 표에 바로 들어간다.

local I18n = require("systems.I18n")
local Viewport = require("core.Viewport")
local TuneOverrides = require("systems.TuneOverrides")
local W = require("ui.TunePanelWidgets")
local SCHEMA = require("data.tune_schema")

local Feel = {}

local TEST_W = 78
local TOGGLE_W = 56
local GAP = 4

function Feel.rows(area, scroll)
    local rows, y = {}, area.y - (scroll or 0)
    for _, group in ipairs(SCHEMA.feel) do
        rows[#rows + 1] = { kind = "group", group = group, rect = W.rect(area.x, y, area.w, W.ROW),
            test = W.rect(area.x + area.w - TEST_W, y, TEST_W, W.ROW - 3),
            toggle = group.toggle and W.rect(area.x + area.w - TEST_W - TOGGLE_W - 6, y, TOGGLE_W, W.ROW - 3) or nil }
        y = y + W.ROW
        for _, item in ipairs(group.items) do
            rows[#rows + 1] = { kind = "item", item = item, rect = W.rect(area.x, y, area.w, W.ROW) }
            y = y + W.ROW
        end
        y = y + GAP
    end
    return rows
end

-- 끝까지 내렸을 때의 스크롤 (항목이 패널보다 길면 휠로 내린다)
function Feel.max_scroll(area)
    local rows = Feel.rows(area)
    local last = rows[#rows].rect
    return math.max(0, last.y + last.h - (area.y + area.h))
end

function Feel.draw(panel, area)
    Viewport.set_scissor(area.x - 4, area.y, area.w + 8, area.h)
    for _, row in ipairs(Feel.rows(area, panel.feel_scroll)) do
        if row.kind == "group" then
            local taken = TEST_W + 8 + (row.toggle and TOGGLE_W + 6 or 0)
            W.heading(row.rect.x, row.rect.y, row.rect.w - taken, I18n.t("tune.groups." .. row.group.id))
            W.button(row.test, I18n.t("tune.test"), { hot = W.inside(row.test, panel.px, panel.py) })
            if row.toggle ~= nil then
                local on = TuneOverrides.get(row.group.toggle) == true
                W.button(row.toggle, I18n.t(on and "tune.postfx.on" or "tune.postfx.off"),
                    { ok = on, dim = not on, hot = W.inside(row.toggle, panel.px, panel.py) })
            end
        else
            local item = row.item
            local hot = panel:dragging(item.path) or W.inside(row.rect, panel.px, panel.py)
            W.slider(row.rect, I18n.t("tune.item." .. item.label), TuneOverrides.get(item.path),
                TuneOverrides.default(item.path), item, hot)
        end
    end
    Viewport.set_scissor()
end

function Feel.press(panel, area, x, y)
    if not W.inside(area, x, y) then
        return false
    end
    for _, row in ipairs(Feel.rows(area, panel.feel_scroll)) do
        if row.kind == "group" and row.toggle ~= nil and W.inside(row.toggle, x, y) then
            TuneOverrides.set(row.group.toggle, TuneOverrides.get(row.group.toggle) ~= true)
            return true
        elseif row.kind == "group" and W.inside(row.test, x, y) then
            panel:demo(row.group.demo)
            return true
        elseif row.kind == "item" and W.inside(row.rect, x, y) then
            panel:start_drag(row.item.path, row.rect, row.item, x)
            return true
        end
    end
    return false
end

return Feel

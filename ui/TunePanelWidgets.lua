-- ui/TunePanelWidgets.lua
-- --tune 패널(ui/TunePanel — 개발 도구, 배포 빌드에서 빠진다)의 작은 위젯: 반투명 판 · 버튼 · 슬라이더 · 값 글자.
-- 좌표는 논리 해상도 1280x720. 그리기 · 판정만 하고 값은 TuneOverrides 가 바꾼다.

local Draw = require("ui.Draw")
local UI = require("data.ui")

local W = {}

local LG = love.graphics
local C = UI.color
W.BG = { 0.04, 0.035, 0.05 }
W.LINE = { 0.62, 0.52, 0.32 }
W.TRACK = { 0.22, 0.2, 0.25 }
W.CHANGED = { 1.0, 0.72, 0.3 }
W.SMALL = { role = "body", size = 13 }
W.LABEL = { role = "ui", size = 13 }
W.HEAD = { role = "ui", size = 14 }
W.ROW = 23                                  -- 슬라이더 한 줄 높이

function W.inside(rect, x, y)
    return rect ~= nil and x ~= nil and x >= rect.x and x < rect.x + rect.w and y >= rect.y and y < rect.y + rect.h
end

function W.rect(x, y, w, h)
    return { x = x, y = y, w = w, h = h }
end

function W.frame(rect, alpha)
    Draw.set_color(W.BG, alpha or 0.94)
    LG.rectangle("fill", rect.x, rect.y, rect.w, rect.h, 6, 6)
    Draw.set_color(W.LINE, 0.9)
    LG.setLineWidth(1.5)
    LG.rectangle("line", rect.x + 0.5, rect.y + 0.5, rect.w - 1, rect.h - 1, 6, 6)
end

-- 버튼 (opts.ok = 적용 ON 녹색, opts.active = 선택 · 강조 금색, opts.hot = 호버, opts.dim = 비활성)
function W.button(rect, label, opts)
    opts = opts or {}
    local fill = opts.ok and { 0.14, 0.34, 0.2 } or (opts.active and { 0.42, 0.32, 0.12 }
        or (opts.hot and { 0.24, 0.2, 0.26 } or { 0.14, 0.12, 0.16 }))
    local border = opts.ok and C.good or (opts.active and C.gold or W.LINE)
    Draw.set_color(fill, opts.dim and 0.5 or 0.95)
    LG.rectangle("fill", rect.x, rect.y, rect.w, rect.h, 4, 4)
    Draw.set_color(border, opts.dim and 0.4 or 0.9)
    LG.setLineWidth(1)
    LG.rectangle("line", rect.x + 0.5, rect.y + 0.5, rect.w - 1, rect.h - 1, 4, 4)
    local size = Draw.fit_size(label, rect.w - 8, { W.LABEL, { role = "ui", size = 12 }, { role = "ui", size = 11 } })
    Draw.text_in_rect(label, rect, size, opts.dim and C.text_disabled or C.text)
end

-- 값 → 화면 글자 (step 의 소수 자릿수만큼)
function W.format(value, step)
    if type(value) ~= "number" then
        return tostring(value)
    end
    local digits = 0
    local text = string.format("%.6g", step or 1)
    local dot = text:find("%.")
    if dot ~= nil then
        digits = #text - dot
    end
    return string.format("%." .. digits .. "f", value)
end

-- 슬라이더 칸 셋: 이름 · 막대 · 값
function W.slider_parts(rect)
    local label = W.rect(rect.x, rect.y, 150, rect.h)
    local value = W.rect(rect.x + rect.w - 58, rect.y, 58, rect.h)
    local track = W.rect(label.x + label.w + 6, rect.y + rect.h / 2 - 4, rect.w - label.w - value.w - 16, 8)
    return label, track, value
end

local function ratio(value, spec)
    return math.max(0, math.min(1, ((value or spec.min) - spec.min) / math.max(1e-9, spec.max - spec.min)))
end

-- 한 줄 슬라이더 (spec = { min, max, step }, default = 기본값 — 눈금으로 표시, 다르면 값이 호박색)
function W.slider(rect, name, value, default, spec, hot)
    local label, track, box = W.slider_parts(rect)
    local font_h = Draw.font(W.SMALL):getHeight()
    local size = Draw.fit_size(name, label.w, { W.SMALL, { role = "body", size = 12 }, { role = "body", size = 11 } })
    Draw.text(name, label.x, label.y + (label.h - font_h) / 2, label.w, "left", size, C.text_dim)
    Draw.set_color(W.TRACK, 1)
    LG.rectangle("fill", track.x, track.y, track.w, track.h, 4, 4)
    local k = ratio(value, spec)
    Draw.set_color(hot and C.gold or { 0.85, 0.66, 0.26 }, 1)
    LG.rectangle("fill", track.x, track.y, track.w * k, track.h, 4, 4)
    if default ~= nil then
        local dx = track.x + track.w * ratio(default, spec)
        Draw.set_color(C.text, 0.7)
        LG.setLineWidth(1)
        LG.line(dx, track.y - 3, dx, track.y + track.h + 3)
    end
    Draw.set_color(C.text, 1)
    LG.circle("fill", track.x + track.w * k, track.y + track.h / 2, hot and 7 or 6)
    local changed = default ~= nil and value ~= default
    Draw.text(W.format(value, spec.step), box.x, box.y + (box.h - font_h) / 2, box.w, "right", W.SMALL,
        changed and W.CHANGED or C.text)
end

-- 막대 위 x → 단계에 맞춘 값
function W.slider_value(rect, x, spec)
    local _, track = W.slider_parts(rect)
    local k = math.max(0, math.min(1, (x - track.x) / math.max(1, track.w)))
    local raw = spec.min + (spec.max - spec.min) * k
    local step = spec.step or 0.01
    local snapped = spec.min + math.floor((raw - spec.min) / step + 0.5) * step
    snapped = math.max(spec.min, math.min(spec.max, snapped))
    return tonumber(string.format("%.6g", snapped))
end

-- 그룹 머리줄 (이름 + 가는 줄)
function W.heading(x, y, w, text)
    Draw.text(text, x, y, w, "left", W.HEAD, C.gold)
    Draw.set_color(W.LINE, 0.5)
    LG.setLineWidth(1)
    LG.line(x, y + W.ROW - 3.5, x + w, y + W.ROW - 3.5)
end

return W

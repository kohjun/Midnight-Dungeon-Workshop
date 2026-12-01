-- ui/ButtonLines.lua
-- 여러 줄 버튼 라벨 ("\n" — 키 큰 가로 버튼, 예: [손님 호출] 비용 / 오늘 손님 수). ui/Button 의 _draw_row 가 부른다.
--   split(label)          : 줄 목록
--   draw(opts, r, lines, …) : 아이콘 오른쪽에 줄마다 가운데 정렬, 버튼 폭 · 높이에 맞는 가장 큰 글자 (단축키 칩은 모서리)

local Draw = require("ui.Draw")
local ButtonDecor = require("ui.ButtonDecor")

local ButtonLines = {}

local SPECS = { "button_small", { role = "ui", size = 12 }, { role = "ui", size = 11 } }

function ButtonLines.split(label)
    local lines = {}
    for line in (label .. "\n"):gmatch("(.-)\n") do
        lines[#lines + 1] = line
    end
    return lines
end

local function widest(font, lines)
    local w = 0
    for _, line in ipairs(lines) do
        w = math.max(w, font:getWidth(line))
    end
    return w
end

-- overflow = 개발 도구의 넘침 목록 (ui/Button.watch_overflow — 없으면 nil)
function ButtonLines.draw(opts, r, lines, text_color, alpha, overflow)
    local icon = opts.icon or opts.sprite
    local icon_w, gap = icon and 18 or 0, icon and 5 or 0
    local reserve = opts.key_hint and (ButtonDecor.hint_width(opts.key_hint) + 2) or 0      -- 오른쪽 위 단축키 칩 자리
    local avail = r.w - 12 - icon_w - gap - reserve
    local spec, font = opts.text or "button", Draw.font(opts.text or "button")
    for _, candidate in ipairs(SPECS) do
        if widest(font, lines) <= avail and font:getHeight() * #lines <= r.h - 8 then
            break
        end
        spec, font = candidate, Draw.font(candidate)
    end
    local text_w, step = widest(font, lines), font:getHeight()
    if overflow ~= nil and text_w > avail then
        overflow[#overflow + 1] = { label = table.concat(lines, " / "), need = text_w, have = avail }
    end
    local left = -(text_w + icon_w + gap) / 2 - reserve / 2
    if icon ~= nil then
        ButtonDecor.icon(opts, left + icon_w / 2, 0, icon_w, text_color, alpha)
        left = left + icon_w + gap
    end
    local top = -step * #lines / 2
    for i, line in ipairs(lines) do
        Draw.label_text(line, left, top + (i - 1) * step, text_w + 2, "center", spec, text_color, alpha)
    end
end

return ButtonLines

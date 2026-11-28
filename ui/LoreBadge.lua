-- ui/LoreBadge.lua
-- 새로 열린 '스승의 기록' 알림 (systems/RunResult 의 result.lore_new — 엔딩 화면 EndingState 오른쪽 위 배지 · 결과 화면 GameOverState 한 줄).
--   corner(ids, right, y, alpha, time): 붉은 원판 +N · "스승의 기록 +N" (오른쪽 정렬)
--   line(ids, y, alpha, time): 가운데 한 줄 "스승의 기록 +N — 제목 | 제목" — 앞에 붉은 원판 배지 (도감 [스승의 기록] 탭 배지와 같은 색)

local I18n = require("systems.I18n")
local Draw = require("ui.Draw")
local Viewport = require("core.Viewport")
local LORE = require("data.master_lore")
local UI = require("data.ui")

local LoreBadge = {}

local C = UI.color
local SIZE = UI.font_size
local CORE = LORE.kind_colors.core

local function dot(cx, cy, count, alpha, time)
    Draw.set_color(C.danger, (0.85 + 0.15 * math.sin((time or 0) * 5)) * alpha)
    love.graphics.circle("fill", cx, cy, 11, 20)
    Draw.label_text("+" .. count, cx - 12, cy - 8, 24, "center", SIZE.tiny, { 1, 1, 1 }, alpha)
end

function LoreBadge.corner(ids, right, y, alpha, time)
    if ids == nil or #ids == 0 then
        return
    end
    local text = I18n.t("lore.badge", { count = #ids })
    local width = Draw.font("button"):getWidth(text)
    Draw.label_text(text, right - width, y, width, "right", "button", CORE, alpha)
    dot(right - width - 18, y + 9, #ids, alpha, time)
end

function LoreBadge.line(ids, y, alpha, time)
    if ids == nil or #ids == 0 then
        return
    end
    local titles = {}
    for _, id in ipairs(ids) do
        titles[#titles + 1] = I18n.t("lore.entries." .. id .. ".title")
    end
    local text = I18n.t("lore.result_line", { count = #ids, names = table.concat(titles, " | ") })      -- "|" = 얇은 세로 구분선
    local size = Draw.fit_size(text, 860, { SIZE.body, SIZE.small, SIZE.tiny, 12 })
    local width = math.min(860, Draw.font(size):getWidth(text))
    local x = (Viewport.width() - width) / 2
    dot(x - 18, y + Draw.font(size):getHeight() / 2, #ids, alpha, time)
    Draw.text(text, x, y, width, "left", size, CORE, alpha)
end

return LoreBadge

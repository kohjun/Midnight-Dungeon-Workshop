-- ui/ContractColumn.lua
-- 계약서 카드(ui/ContractCards)의 세로 열 공용 조각 — 다섯 장이 같은 높이에 같은 칸을 두어 나란히 비교된다. 그리기 전용, 규칙 없음.
--   카드 안 고정 칸 (카드 위에서): 인장(가운데) → 등급 글자 → 이름 → 태그 줄(사계절 · 진엔딩 훈장 · 클리어) → 구분선 →
--   핵심 조건 3줄 (계약 기간 · 초기 자금 · 결계 유지비 — data/difficulties.lua 에서 바로 읽은 숫자, 왼쪽 이름 / 오른쪽 값) → 구분선 →
--   소제목(특수 규칙 · 해금 조건) + 항목마다 한 줄(길면 두 줄) → 구분선 → 플레이타임 · 단축키.
--   글자 그림자는 쓰지 않는다 (밝은 벨럼 = 짙은 먹 글자, 그을린 · 룬 카드 = 밝은 글자로 대비를 낸다).
--   구분선은 UiSkin 의 divider 슬롯을 먼저, 없으면 가운데 마름모가 박힌 얇은 선.

local I18n = require("systems.I18n")
local Draw = require("ui.Draw")
local UiSkin = require("ui.UiSkin")
local DIFFICULTIES = require("data.difficulties")
local UI = require("data.ui")

local ContractColumn = {}

local LG = love.graphics
ContractColumn.PAD = 14
ContractColumn.RULE_SIZE = UI.font_size.tiny
ContractColumn.TOP = { seal = 30, tier = 51, name = 66, tag = 98, divider1 = 120, terms = 127, divider2 = 194, title = 200, rules = 218 }
ContractColumn.FOOTER = 42              -- 아래 구분선 (카드 아래 끝에서)
local TERM_H, RULE_GAP, MARK = 20, 2, 3.2
local TERMS = { "days", "gold", "tribute" }

-- 이 계약의 핵심 조건 { { label, value }, ... } (숫자는 data 에서 바로)
function ContractColumn.terms(id)
    local mode = DIFFICULTIES.modes[id]
    local vars = { days = mode.days, gold = mode.start_gold, mult = string.format("%g", mode.tribute_mult) }
    local rows = {}
    for i, key in ipairs(TERMS) do
        rows[i] = { I18n.t("difficulty_select.terms." .. key), I18n.t("difficulty_select.values." .. key, vars) }
    end
    return rows
end

-- 얇은 가로 구분선 (UiSkin divider → 마름모 먹줄)
function ContractColumn.divider(x, y, w, color, alpha)
    alpha = alpha or 1
    if UiSkin.divider(x, y, w, color, 0.7 * alpha) then
        return
    end
    Draw.set_color(color, 0.6 * alpha)
    LG.setLineWidth(1)
    local mid = x + w / 2
    LG.line(x, y + 0.5, mid - 7, y + 0.5)
    LG.line(mid + 7, y + 0.5, x + w, y + 0.5)
    LG.polygon("fill", mid, y - 3, mid + 3.5, y + 0.5, mid, y + 4, mid - 3.5, y + 0.5)
end

-- 핵심 조건 줄: 왼쪽 이름(흐린 색) · 오른쪽 값(진한 색)
function ContractColumn.draw_terms(rows, x, y, w, label_color, value_color, alpha)
    for i, row in ipairs(rows) do
        local ry = y + (i - 1) * TERM_H
        Draw.text(row[1], x, ry, w, "left", "label", label_color, alpha)
        Draw.text(row[2], x, ry - 1, w, "right", "button", value_color, alpha)
    end
    return y + #rows * TERM_H
end

-- 소제목 (가운데, 작은 글자)
function ContractColumn.section_title(text, x, y, w, color, alpha)
    Draw.text(text, x, y, w, "center", "label", color, alpha)
end

-- 규칙 항목의 줄들 (항목마다 앞에 작은 마름모, 넘치면 그 항목 안에서 줄바꿈)
local function item_rows(text, w)
    local font = Draw.font(ContractColumn.RULE_SIZE)
    local _, rows = font:getWrap(text, w - 12)
    return rows, math.floor(font:getHeight() * 1.18 + 0.5)
end

function ContractColumn.rules_height(lines, w)
    local h = 0
    for i, line in ipairs(lines) do
        local rows, step = item_rows(line, w)
        h = h + #rows * step + (i > 1 and RULE_GAP or 0)
    end
    return h
end

-- 규칙 항목들. redact(i) 가 참인 항목은 검은 잉크로 지운다 (봉인 카드). 반환: 끝 y
function ContractColumn.draw_rules(lines, x, y, w, color, mark_color, alpha, redact)
    for i, line in ipairs(lines) do
        local rows, step = item_rows(line, w)
        Draw.set_color(mark_color, alpha)
        local my = y + step / 2 - 1
        LG.polygon("fill", x + 3, my - MARK, x + 3 + MARK, my, x + 3, my + MARK, x + 3 - MARK, my)
        for k, row in ipairs(rows) do
            Draw.text(row, x + 12, y + (k - 1) * step, w - 12, "left", ContractColumn.RULE_SIZE, color, alpha)
        end
        if redact ~= nil and redact(i) then
            local font = Draw.font(ContractColumn.RULE_SIZE)
            local bw, bh = math.min(w - 12, font:getWidth(rows[1] or "")), font:getHeight()
            Draw.set_color({ 0.02, 0.015, 0.02 }, 0.97)
            LG.rectangle("fill", x + 10, y, bw + 4, bh, 5, 5)
            for k = 0, 4 do
                LG.circle("fill", x + 10 + (k + 0.5) * (bw + 4) / 5, y + (k % 2 == 0 and 1 or bh - 1), 3 + k % 2, 10)
            end
            LG.circle("fill", x + 10 + bw * 0.3, y + bh + 4, 2.5, 8)
        end
        y = y + #rows * step + RULE_GAP
    end
    return y
end

-- 규칙 칸에 쓸 수 있는 높이 (카드 높이 h)
function ContractColumn.rules_room(h)
    return h - ContractColumn.FOOTER - 6 - ContractColumn.TOP.rules
end

return ContractColumn

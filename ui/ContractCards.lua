-- ui/ContractCards.lua
-- 난이도 계약서 카드 (states/DifficultyState): 좌표와 그리기. 한 줄에 세로 열 5장 (data/difficulties.lua 의 rows,
-- 카드 크기 · 줄 높이는 data/layout.lua 의 difficulty.cards — 가운데 정렬). 다섯 장 모두 같은 칸 배치(ui/ContractColumn)라
-- 계약 기간 · 초기 자금 · 결계 유지비 · 특수 규칙을 옆 카드와 한눈에 비교한다. 정보는 줄바꿈 · 구분선으로 나누고(가운뎃점 없음),
-- 글자 그림자는 쓰지 않는다 (밝은 벨럼 위 짙은 먹 · 어두운 카드 위 밝은 글자).
--   일반 카드 : 계약 증서(ui/ContractVellum) — 위 가운데 단계 색 밀랍 인장(숫자) · 등급 · 이름(먹 장식 글자, 그림자 없음) ·
--              태그 줄(사계절) · 핵심 조건 3줄 · 특수 규칙 · 플레이타임 · 황동 [F키] 꼬리표 · 클리어하면 오른쪽 위 붉은 도장. 호버 = 들림 · 확대
--   잠긴 카드 : 잿빛 종이 — 핵심 조건은 그대로 보이고 특수 규칙 칸에 쇠사슬 · 자물쇠 + 해금 조건 꼬리표
--   봉인 카드 : 5단계 스승의 흔적이 잠겨 있는 동안(악몽 클리어 전, Progress.is_veiled) — 그을린 증서 · 붉은 밀랍 인장 · '???' ·
--              먹으로 지운 조항 (문구 difficulty.<id>.veiled.*, 누르면 해금 안내만)
--   캠페인 카드: 봉인이 풀린 진엔딩 캠페인 — 룬 은빛 틀(ui/RuneArt) · 은빛 이름 · 진엔딩 훈장을 봤으면 오른쪽 위 훈장 + 태그 줄
-- 규칙(해금 판정 · 훈장 기록)은 systems/Progress. face(id) / medal_center(rect) 는 스모크 테스트용.

local I18n = require("systems.I18n")
local Progress = require("systems.Progress")
local Edition = require("systems.Edition")
local Calendar = require("systems.Calendar")
local Draw = require("ui.Draw")
local Icons = require("ui.Icons")
local Lettering = require("ui.Lettering")
local RuneArt = require("ui.RuneArt")
local Vellum = require("ui.ContractVellum")
local Column = require("ui.ContractColumn")
local TransitionSeal = require("ui.TransitionSeal")
local UiSheen = require("ui.UiSheen")
local CALENDAR = require("data.calendar")
local DIFFICULTIES = require("data.difficulties")
local ENDINGS = require("data.endings")
local LAYOUT = require("data.layout")
local UI = require("data.ui")

local ContractCards = {}

local C = UI.color
local SIZE = UI.font_size
local CARDS = LAYOUT.difficulty.cards
local LG = love.graphics
local PAD, TOP = Column.PAD, Column.TOP
local CLEAN = { shadow = false }
local INK_BLACK = { 0.02, 0.015, 0.02 }
local BLOTS = { { 0.18, 0.22, 14 }, { 0.30, 0.78, 18 }, { 0.80, 0.30, 11 }, { 0.78, 0.86, 15 } }
local REDACTED_LINE = 2         -- 봉인 카드에서 먹으로 지운 조항 줄
local VIOLET_LIGHT = { 0.82, 0.70, 1.00 }       -- 캠페인 카드 등급 글자
local CAMPAIGN_TEXT = { 0.94, 0.92, 1.00 }      -- 캠페인 카드 조항 (보랏빛 도는 흰색)
local SEALED_TEXT = { 0.86, 0.80, 0.72 }        -- 그을린 증서 위 글자
local MEDAL_INSET, MEDAL_Y, MEDAL_R = 28, 28, 13    -- 훈장 원판: 카드 오른쪽 끝에서 안쪽 · 카드 위에서 아래 · 반지름
ContractCards.RULE_SIZE = Column.RULE_SIZE

-- 카드 안쪽 글자 폭
function ContractCards.inner_width()
    return CARDS.w - PAD * 2
end

-- 특수 규칙 항목 글자 폭 (앞의 마름모 표식 몫을 뺀다 — 스모크 테스트가 ko · en 문구를 잰다)
function ContractCards.rule_width()
    return ContractCards.inner_width() - 12
end

-- 그 계약 카드의 얼굴: "veiled"(봉인 '???') | "campaign"(봉인이 풀린 진엔딩 캠페인) | "contract"(일반 · 잠김)
function ContractCards.face(id)
    if Progress.is_veiled(id) then
        return "veiled"
    end
    return DIFFICULTIES.modes[id].campaign ~= nil and "campaign" or "contract"
end

-- 그 캠페인의 훈장 엔딩(data/endings.lua 의 medal)을 본 적이 있는지
function ContractCards.has_medal(id)
    local campaign = DIFFICULTIES.modes[id].campaign
    for _, ending in ipairs(ENDINGS.order) do
        local spec = ENDINGS.list[ending]
        if campaign ~= nil and spec.medal and spec.campaign == campaign and Progress.has_medal(ending) then
            return true
        end
    end
    return false
end

-- 캠페인 카드의 훈장 원판 중심 (호버 확대 전 화면 좌표 — 스모크 테스트가 금빛 픽셀을 확인한다)
function ContractCards.medal_center(rect)
    return rect.x + rect.w - MEDAL_INSET, rect.y + MEDAL_Y
end

-- index 번째 카드 자리 (order 순서)
function ContractCards.rect(index)
    local first = 1
    for row, count in ipairs(DIFFICULTIES.rows) do
        if index < first + count then
            local spec = CARDS.rows[row]
            local total = count * CARDS.w + (count - 1) * CARDS.gap
            local x0 = (LAYOUT.screen.w - total) / 2
            return { x = x0 + (index - first) * (CARDS.w + CARDS.gap), y = spec.y, w = CARDS.w, h = spec.h }
        end
        first = first + count
    end
    error("ContractCards: no card slot for index " .. tostring(index))
end

-- 해금 조건 문구: "'그레이븐의 베테랑'" (둘이면 "또는"으로 잇고, 셋 이상 — 1~3단계 계약 중 하나 — 이면 "1~3단계 중 하나")
function ContractCards.requirement_text(id)
    local names, requirements = {}, Progress.unlock_requirements(id)
    if #requirements > 2 then
        return I18n.t("title.any_base")
    end
    for _, required in ipairs(requirements) do
        names[#names + 1] = I18n.t("title.quoted", { name = I18n.t("difficulty." .. required .. ".name") })
    end
    return table.concat(names, I18n.t("title.requirement_join"))
end

-- 태그 줄: 사계절 표식 (네 계절 색 점 + "사계절", 짙은 청록 먹) — 가운데 정렬
local SEASON_INK = { 0.08, 0.34, 0.40 }
local function seasons_mark(cx, y, alpha)
    local text = I18n.t("title.seasons_badge")
    local font = Draw.font("label")
    local tw, dots = font:getWidth(text), #CALENDAR.season_order * 9
    local left = cx - (tw + dots + 4) / 2
    for i, season in ipairs(CALENDAR.season_order) do
        Draw.set_color(Calendar.season_color(season), alpha)
        LG.circle("fill", left + 4 + (i - 1) * 9, y + font:getHeight() / 2, 3.5, 12)
    end
    Draw.text(text, left + dots + 4, y, tw, "left", "label", SEASON_INK, alpha)
end

-- 이름 한 줄 (칸에 맞게 글자를 줄인다 — 그림자 없는 장식 글자)
local function draw_name(name, x, y, w, style, alpha)
    local spec = Draw.fit_size(name, w, { "card_title", "item_name", SIZE.small })
    Lettering.draw(name, x, y + (24 - Draw.font(spec):getHeight()) / 2 + 4, w, "center", spec, style, alpha, CLEAN)
end

-- 아래: 구분선 · [모래시계] 플레이타임 · [F키]
local function draw_footer(index, text, x, y, w, h, ink, alpha, tag_alpha, hourglass)
    Column.divider(x + PAD, y + h - Column.FOOTER, w - PAD * 2, ink, alpha)
    local left = x + PAD
    if hourglass ~= false then
        Icons.draw("hourglass", left + 6, y + h - 21, 13, ink, alpha)
        left = left + 16
    end
    local room = x + w - PAD - 46 - left
    Draw.text(text, left, y + h - 29, room, "left", Draw.fit_size(text, room, { "label", 12, 11 }), ink, alpha)
    Vellum.key_tag(string.format("F%d", index), x + w - PAD, y + h - 21, tag_alpha or alpha)
end

-- 잠긴 계약의 특수 규칙 칸: 쇠사슬 · 자물쇠 · 해금 조건 꼬리표 (여러 줄)
local function draw_locked_rules(card, x, y, w, h)
    local top = y + TOP.rules
    local room = Column.rules_room(h)
    Vellum.chains(x, top - 8, w, room + 8, 0.9)
    Icons.draw("lock", x + w / 2, top + 22, 28, { 0.20, 0.18, 0.18 }, 1)
    local text = Edition.full_only(card.id) and I18n.t("edition.full_only")           -- 체험판: 본편 전용 계약
        or I18n.t("title.unlock_requirement", { names = ContractCards.requirement_text(card.id) })
    local font, tw = Draw.font(SIZE.small), w - PAD * 2
    local _, rows = font:getWrap(text, tw - 12)
    local th = #rows * font:getHeight() + 8
    local ty = top + 44
    Draw.set_color({ 0.93, 0.88, 0.76 }, 0.95)                    -- 사슬 위 조건 꼬리표
    LG.rectangle("fill", x + PAD, ty, tw, th, 4, 4)
    Draw.set_color(Vellum.INK, 0.8)
    LG.setLineWidth(1)
    LG.rectangle("line", x + PAD + 0.5, ty + 0.5, tw - 1, th - 1, 4, 4)
    Draw.text(text, x + PAD + 6, ty + 4, tw - 12, "center", SIZE.small, Vellum.INK)
end

local function draw_contract(index, card, x, y, w, h, unlocked, hover, time)
    local prefix = "difficulty." .. card.id
    local tier_color = C[card.mode.tier_color] or C.text
    local ink, soft = Vellum.INK, Vellum.INK_SOFT
    local iw = w - PAD * 2
    Vellum.paper(x, y, w, h, not unlocked and "locked" or nil, hover)
    if unlocked and hover > 0.02 then
        UiSheen.draw(x, y, w, h, { corner = 8, band = 0.22 * hover, rim = 0.24 * hover, tint = C.gold, time = time })
    end
    Vellum.tier_seal(x + w / 2, y + TOP.seal, 18, unlocked and tier_color or { 0.45, 0.43, 0.42 }, index, 1)
    Draw.text(I18n.t(prefix .. ".tier"), x + PAD, y + TOP.tier, iw, "center", "label", Vellum.ink_tone(tier_color))
    if Progress.is_cleared(card.id) then
        Vellum.stamp(I18n.t("title.cleared"), x + w - 38, y + 26)
    end
    draw_name(I18n.t(prefix .. ".name"), x + PAD, y + TOP.name, iw, "ink", 1)
    if card.mode.seasons then
        seasons_mark(x + w / 2, y + TOP.tag, 1)
    end
    Column.divider(x + PAD, y + TOP.divider1, iw, soft)
    Column.draw_terms(Column.terms(card.id), x + PAD, y + TOP.terms, iw, soft, ink, 1)
    Column.divider(x + PAD, y + TOP.divider2, iw, soft)
    if unlocked then
        Column.section_title(I18n.t("difficulty_select.rules_title"), x + PAD, y + TOP.title, iw, soft, 1)
        Column.draw_rules(I18n.list(prefix .. ".rules"), x + PAD, y + TOP.rules, iw, ink, Vellum.ink_tone(tier_color), 1)
    else
        Column.section_title(I18n.t("difficulty_select.unlock_title"), x + PAD, y + TOP.title, iw, soft, 1)
        draw_locked_rules(card, x, y, w, h)
    end
    draw_footer(index, I18n.t(prefix .. ".playtime"), x, y, w, h, soft, 1)      -- [모래시계] 약 1시간
end

-- 봉인된 계약: 그을린 양피지 위 검은 잉크 얼룩 + 붉은 밀랍 인장 + 먹으로 지운 조항
local function draw_sealed(index, card, x, y, w, h, hover, time)
    local prefix = "difficulty." .. card.id .. ".veiled"
    local iw = w - PAD * 2
    Vellum.paper(x, y, w, h, "burnt", hover)
    for i, blot in ipairs(BLOTS) do     -- 번진 잉크 얼룩: 반투명 번짐 + 튄 방울
        local bx, by, r = x + blot[1] * w, y + blot[2] * h, blot[3]
        Draw.set_color(INK_BLACK, 0.42)
        LG.circle("fill", bx, by, r, 20)
        LG.circle("fill", bx + r * 0.7, by - r * 0.45, r * 0.55, 16)
        Draw.set_color(INK_BLACK, 0.7)
        LG.circle("fill", bx - r * 1.3, by + r * (i % 2 == 0 and 0.6 or -0.5), 2.5, 8)
    end
    Draw.glow(x + w / 2, y + TOP.seal, 34 + 8 * hover, C.danger, 0.22 + 0.2 * hover + 0.08 * math.sin(time * 3))
    TransitionSeal.draw_wax_seal(x + w / 2, y + TOP.seal, 21 + 1.5 * hover + math.sin(time * 2) * 0.5, 1)
    Draw.text(I18n.t(prefix .. ".tier"), x + PAD, y + TOP.tier, iw, "center", "label", C.text_disabled)
    draw_name(I18n.t(prefix .. ".name"), x + PAD, y + TOP.name, iw, "blood", 0.9)
    local rule = { 0.55, 0.36, 0.22 }
    Column.divider(x + PAD, y + TOP.divider1, iw, rule)
    local hidden = {}
    for i, row in ipairs(Column.terms(card.id)) do
        hidden[i] = { row[1], "???" }
    end
    Column.draw_terms(hidden, x + PAD, y + TOP.terms, iw, C.text_disabled, SEALED_TEXT, 0.9)
    Column.divider(x + PAD, y + TOP.divider2, iw, rule)
    Column.section_title(I18n.t("difficulty_select.rules_title"), x + PAD, y + TOP.title, iw, C.text_disabled, 1)
    Column.draw_rules(I18n.list(prefix .. ".rules"), x + PAD, y + TOP.rules, iw, SEALED_TEXT, C.danger, 0.9,
        function(i) return i == REDACTED_LINE end)
    draw_footer(index, I18n.t("title.sealed_label"), x, y, w, h, rule, 0.9, 0.55, false)
end

-- 진엔딩 캠페인: 룬 은빛 띠 틀 + 은빛 이름 (+ 훈장을 받았으면 오른쪽 위 훈장과 태그 줄 "진엔딩 훈장")
local function draw_campaign(index, card, x, y, w, h, hover, time)
    local prefix = "difficulty." .. card.id
    local iw = w - PAD * 2
    RuneArt.frame(x, y, w, h, time, hover)
    UiSheen.draw(x, y, w, h, { corner = 10, band = 0.14 + 0.24 * hover, rim = 0.22 + 0.22 * hover, tint = VIOLET_LIGHT, time = time })
    Vellum.tier_seal(x + w / 2, y + TOP.seal, 18, C[card.mode.tier_color] or VIOLET_LIGHT, index, 1)
    Draw.text(I18n.t(prefix .. ".tier"), x + PAD, y + TOP.tier, iw, "center", "label", VIOLET_LIGHT)
    draw_name(I18n.t(prefix .. ".name"), x + PAD, y + TOP.name, iw, "silver", 1)
    if ContractCards.has_medal(card.id) then
        RuneArt.medal(x + w - MEDAL_INSET, y + MEDAL_Y, MEDAL_R, { time = time })
        Draw.text(I18n.t("title.medal_badge"), x + PAD, y + TOP.tag, iw, "center", "label", C.gold)
    elseif Progress.is_cleared(card.id) then
        Draw.text(I18n.t("title.cleared"), x + PAD, y + TOP.tag, iw, "center", "label", C.gold)
    end
    Column.divider(x + PAD, y + TOP.divider1, iw, VIOLET_LIGHT)
    Column.draw_terms(Column.terms(card.id), x + PAD, y + TOP.terms, iw, C.text_dim, CAMPAIGN_TEXT, 1)
    Column.divider(x + PAD, y + TOP.divider2, iw, VIOLET_LIGHT)
    Column.section_title(I18n.t("difficulty_select.rules_title"), x + PAD, y + TOP.title, iw, VIOLET_LIGHT, 1)
    Column.draw_rules(I18n.list(prefix .. ".rules"), x + PAD, y + TOP.rules, iw, CAMPAIGN_TEXT, VIOLET_LIGHT, 0.95)
    draw_footer(index, I18n.t(prefix .. ".playtime"), x, y, w, h, C.text_dim, 1)
end

-- card = { id, mode, button } (button: ui/Button — 호버 애니메이션·확대)
function ContractCards.draw(index, card, time)
    local rect = card.button.rect
    local hover = card.button._anim.hover
    LG.push()
    LG.translate(rect.x + rect.w / 2, rect.y + rect.h / 2 - 4 * hover)
    LG.scale(card.button:scale())
    local x, y, w, h = -rect.w / 2, -rect.h / 2, rect.w, rect.h
    local face = ContractCards.face(card.id)
    if face == "veiled" then
        draw_sealed(index, card, x, y, w, h, hover, time)
    elseif face == "campaign" then
        draw_campaign(index, card, x, y, w, h, hover, time)
    else
        draw_contract(index, card, x, y, w, h, card.button:is_enabled(), hover, time)
    end
    LG.pop()
end

return ContractCards

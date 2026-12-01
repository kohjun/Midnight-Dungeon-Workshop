-- ui/QuestPinCards.lua
-- 수락한 의뢰 핀 게시판의 그림 조각 (ui/AcceptedQuestBoardView 가 부른다 — 규칙 계산 없음, 문구 ui/QuestText · 로케일 board.*).
--   board(L, time)            : 어두운 목재 틀 + 황동 모서리 + 코르크 바탕(알갱이 · 판자 이음새)
--   card(w, quest, r, tilt, time, button_space) : 핀으로 꽂힌 양피지 의뢰서 — 분야 색 띠 · 제목 · 분야/위험도 · 목표 · 진행 게이지 ·
--                               남은 기한 · 보상, 아래 button_space 는 [보상 수령] · [납품] 자리. 진행 중 = 황동 압정 /
--                               달성 = 붉은 밀랍 인장 + 비스듬한 "달성!" 도장
--   note(r, title, body)      : 빈 게시판에 꽂힌 작은 안내 쪽지

local I18n = require("systems.I18n")
local Draw = require("ui.Draw")
local Frame = require("ui.Frame")
local HudSymbols = require("ui.HudSymbols")
local QuestText = require("ui.QuestText")
local TooltipBox = require("ui.TooltipBox")
local QUESTS = require("data.quests")
local UI = require("data.ui")

local QuestPinCards = {}

local LG = love.graphics
local C = UI.color
local SIZE = UI.font_size
local PENALTY_FONT = { { role = "ui", size = 18 }, { role = "ui", size = 16 }, SIZE.small }   -- 위약금 줄 (크게, 칸에 맞춰 줄임)
local INK = { 0.16, 0.10, 0.06 }
local INK_SOFT = { 0.36, 0.26, 0.16 }
local RED = { 0.58, 0.12, 0.10 }
local PAPER, PAPER_EDGE = { 0.88, 0.80, 0.62 }, { 0.70, 0.60, 0.42 }
local CORK, CORK_DARK = { 0.40, 0.27, 0.15 }, { 0.26, 0.16, 0.08 }
local BRASS = { 0.86, 0.66, 0.30 }

-- 결정론적 0~1 (그릴 때마다 같은 코르크 알갱이 · 종이 가장자리)
local function hash(i)
    local v = math.sin(i * 12.9898) * 43758.5453
    return v - math.floor(v)
end

function QuestPinCards.board(L)
    Frame.panel(L.x, L.y, L.w, L.h, { style = "wood", texture = "wood", texture_alpha = 0.35 })
    local k = L.cork
    Draw.set_color({ 0.03, 0.02, 0.02 })
    LG.rectangle("fill", k.x - 6, k.y - 6, k.w + 12, k.h + 12, 6, 6)
    Draw.set_color(CORK)
    LG.rectangle("fill", k.x, k.y, k.w, k.h, 4, 4)
    for i = 1, 420 do                                        -- 코르크 알갱이
        local x, y = k.x + hash(i) * k.w, k.y + hash(i + 999) * k.h
        Draw.set_color(i % 3 == 0 and { 0.55, 0.40, 0.24 } or CORK_DARK, 0.55)
        LG.circle("fill", x, y, 1 + hash(i + 77) * 1.6, 5)
    end
    Draw.set_color(CORK_DARK, 0.7)                           -- 판자 이음새
    LG.setLineWidth(2)
    for i = 1, 3 do
        local x = k.x + k.w * i / 4 + (hash(i + 5) - 0.5) * 30
        LG.line(x, k.y + 2, x, k.y + k.h - 2)
    end
    Draw.set_color({ 0, 0, 0 }, 0.35)                        -- 틀 안쪽 그늘
    LG.setLineWidth(6)
    LG.rectangle("line", k.x + 3, k.y + 3, k.w - 6, k.h - 6, 4, 4)
    for _, p in ipairs({ { k.x, k.y }, { k.x + k.w, k.y }, { k.x, k.y + k.h }, { k.x + k.w, k.y + k.h } }) do
        Draw.set_color({ 0.03, 0.02, 0.02 })
        LG.circle("fill", p[1], p[2], 9, 16)
        Draw.set_color(BRASS)
        LG.circle("fill", p[1], p[2], 6, 16)
    end
end

-- 종이: 그림자 + 가장자리가 살짝 울퉁불퉁한 양피지 (index = 모양 변주)
local function paper(r, index)
    local pts = {}
    local steps = 6
    for side = 0, 3 do
        for s = 0, steps - 1 do
            local t = s / steps
            local j = (hash(index * 31 + side * 7 + s) - 0.5) * 4
            if side == 0 then
                pts[#pts + 1], pts[#pts + 2] = r.x + r.w * t, r.y + j
            elseif side == 1 then
                pts[#pts + 1], pts[#pts + 2] = r.x + r.w + j, r.y + r.h * t
            elseif side == 2 then
                pts[#pts + 1], pts[#pts + 2] = r.x + r.w * (1 - t), r.y + r.h + j
            else
                pts[#pts + 1], pts[#pts + 2] = r.x + j, r.y + r.h * (1 - t)
            end
        end
    end
    LG.setColor(0, 0, 0, 0.45)
    LG.rectangle("fill", r.x + 6, r.y + 9, r.w, r.h, 4, 4)
    Draw.set_color(PAPER_EDGE)
    for _, triangle in ipairs(love.math.triangulate(pts)) do
        LG.polygon("fill", triangle)
    end
    Draw.set_color(PAPER)
    LG.rectangle("fill", r.x + 5, r.y + 5, r.w - 10, r.h - 10, 3, 3)
end

-- 황동 압정 (진행 중)
local function tack(cx, cy)
    LG.setColor(0, 0, 0, 0.4)
    LG.ellipse("fill", cx + 4, cy + 6, 9, 5, 16)
    Draw.set_color({ 0.04, 0.03, 0.03 })
    LG.circle("fill", cx, cy, 11, 20)
    Draw.set_color({ 0.62, 0.44, 0.18 })
    LG.circle("fill", cx, cy, 9, 20)
    Draw.set_color(BRASS)
    LG.circle("fill", cx - 1, cy - 1, 6.5, 20)
    Draw.set_color({ 1, 0.95, 0.8 }, 0.8)
    LG.circle("fill", cx - 3, cy - 3, 2.2, 10)
end

local function wrapped(text, x, y, w, size, color)
    local rows, step = TooltipBox.rows(text, size, w)
    for i, row in ipairs(rows) do
        Draw.text(row, x, y + (i - 1) * step, w + 4, "left", size, color)
    end
    return y + #rows * step
end

local function rule(x, y, w)
    Draw.set_color(INK_SOFT, 0.45)
    LG.setLineWidth(1)
    LG.line(x, y + 0.5, x + w, y + 0.5)
end

function QuestPinCards.card(workshop, quest, r, index, tilt, time, button_space)
    local text = QuestText.describe(workshop, { source = "guild", id = quest.id, state = quest.state, quest = quest })
    local done = quest.state == "done"
    LG.push()
    LG.translate(r.x + r.w / 2, r.y + r.h / 2)
    LG.rotate(tilt)
    LG.translate(-(r.x + r.w / 2), -(r.y + r.h / 2))
    paper(r, index)
    Draw.set_color(QUESTS.category_colors[quest.category] or BRASS)
    LG.rectangle("fill", r.x + 16, r.y + 34, r.w - 32, 5, 2, 2)
    local x, w, y = r.x + 26, r.w - 52, r.y + 48
    Draw.text(text.name, x, y, w, "left", Draw.fit_size(text.name, w, { "item_name", SIZE.body, SIZE.small }), INK)
    y = y + 26
    Draw.text(I18n.t("quest_ui.category." .. quest.category) .. "  |  " .. text.risk, x, y, w, "left", "label", INK_SOFT)
    y = y + 22
    rule(x, y, w)
    Draw.text(I18n.t("guild_ui.goal"), x, y + 10, w, "left", "label", RED)
    y = wrapped(QuestText.goal(quest), x, y + 30, w, SIZE.small, INK) + 10
    local ratio = done and 1 or (quest.target > 0 and math.min(1, quest.progress / quest.target) or 0)
    Draw.text(I18n.t("board.progress"), x, y, w, "left", "label", RED)
    Draw.text(done and I18n.t("guild_ui.ready") or string.format("%d / %d", quest.progress, quest.target), x, y, w, "right", "label",
        done and { 0.18, 0.46, 0.16 } or INK)
    Draw.set_color({ 0.66, 0.56, 0.38 })                    -- 진행 게이지: 양피지 홈 + 먹 테두리 + 채움
    LG.rectangle("fill", x, y + 22, w, 12, 4, 4)
    Draw.set_color(INK, 0.7)
    LG.setLineWidth(1.5)
    LG.rectangle("line", x + 0.5, y + 22.5, w - 1, 11, 4, 4)
    if ratio > 0 then
        Draw.set_color(done and { 0.36, 0.66, 0.28 } or { 0.86, 0.56, 0.18 })
        LG.rectangle("fill", x + 2, y + 24, math.max(8, (w - 4) * ratio), 8, 3, 3)
    end
    y = y + 40
    if text.progress ~= nil then
        y = wrapped(text.progress, x, y, w, SIZE.tiny, INK_SOFT) + 6
    end
    local due = QuestText.deadline_short(workshop, quest)
    Draw.text(due, x, y, w, "left", Draw.fit_size(due, w, { SIZE.small, SIZE.tiny }), quest.deadline <= workshop.day and RED or INK)
    y = y + 22
    if not done and text.penalty ~= nil then                -- 기한을 넘기면 내는 위약금
        Draw.text(text.penalty, x, y, w, "left", Draw.fit_size(text.penalty, w, PENALTY_FONT), RED, 0.95)
        y = y + 26
    end
    y = y + 4
    rule(x, y, w)
    Draw.text(I18n.t("guild_ui.reward"), x, y + 10, w, "left", "label", RED)
    wrapped(text.reward, x, y + 30, w, SIZE.small, INK)
    if done then                                              -- 비스듬한 붉은 "달성!" 도장
        LG.push()
        LG.translate(r.x + r.w - 70, r.y + r.h - button_space - 12)     -- [보상 수령] 바로 위 오른쪽 (보상 글을 가리지 않게)
        LG.rotate(-0.22)
        Draw.set_color(RED, 0.75)
        LG.setLineWidth(3)
        LG.rectangle("line", -48, -16, 96, 32, 6, 6)
        Draw.label_text(I18n.t("board.done_stamp"), -48, -10, 96, "center", "button_small", RED, 0.85)
        LG.pop()
    end
    LG.pop()
    if done then                                              -- 꽂은 핀: 달성 = 붉은 밀랍 인장 · 진행 중 = 황동 압정
        HudSymbols.draw("seal", r.x + r.w / 2, r.y + 16, 40, time)
    else
        tack(r.x + r.w / 2, r.y + 16)
    end
end

-- 빈 게시판: 가운데 꽂힌 작은 쪽지
function QuestPinCards.note(r, title, body)
    paper(r, 9)
    tack(r.x + r.w / 2, r.y + 14)
    Draw.text(title, r.x + 24, r.y + 40, r.w - 48, "center", "item_name", INK)
    wrapped(body, r.x + 30, r.y + 80, r.w - 60, SIZE.small, INK_SOFT)
end

return QuestPinCards

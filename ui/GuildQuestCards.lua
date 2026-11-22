-- ui/GuildQuestCards.lua
-- 길드 창 [길드 의뢰] 탭의 그림 조각 (ui/GuildQuestTab 이 자리와 버튼을 정하고 이걸 부른다 — 규칙 계산 없음, 문구 ui/QuestText).
--   card(workshop, quest, rect, state) : 양피지 · 황동 의뢰 카드 — [분야 색 띠 · 제목 · 분야/위험도 배지] — 구분선 — [목표] —
--                                        구분선 — [보상] — [기한] (아래 [수락] 버튼 자리는 비워 둔다). state: "offer" | "taken" | "closed"
--                                        | "blocked" — 마감 · 막힘은 어둡게 덮고 가운데 사유 띠
--   strip(workshop, quest, rect)       : 진행 중 의뢰 한 줄 — 분야 색 띠 · 이름 · 진행 문구 · 진행 막대 (오른쪽 버튼 자리는 비운다)
--   market(workshop, rect)              : 암시장 제안 한 줄 (이름 · 한 줄 요약 · 상태)
--   section(text, x, y, w)              : 영역 머리글

local I18n = require("systems.I18n")
local Draw = require("ui.Draw")
local Frame = require("ui.Frame")
local QuestText = require("ui.QuestText")
local TooltipBox = require("ui.TooltipBox")
local QUESTS = require("data.quests")
local UI = require("data.ui")

local GuildQuestCards = {}

local LG = love.graphics
local C = UI.color
local SIZE = UI.font_size
local PAPER, PAPER_DIM, INK = { 0.84, 0.76, 0.58 }, { 0.42, 0.38, 0.30 }, { 0.16, 0.10, 0.06 }
local BRASS, RED = { 0.80, 0.62, 0.30 }, { 0.62, 0.12, 0.10 }
local RISK_COLORS = { none = { 0.30, 0.50, 0.30 }, low = { 0.35, 0.45, 0.20 }, mid = { 0.62, 0.42, 0.10 }, high = RED }
local PAD = 12
GuildQuestCards.BUTTON_SPACE = 52          -- 카드 아래 [수락] 버튼 자리

function GuildQuestCards.section(text, x, y, w)
    Draw.text(text, x, y, w, "left", "label", C.accent)
end

local function wrapped(text, x, y, w, size, color)
    local rows, step = TooltipBox.rows(text, size, w)
    for i, row in ipairs(rows) do
        Draw.text(row, x, y + (i - 1) * step, w + 4, "left", size, color)
    end
    return y + #rows * step
end

local function rule(x, y, w)
    Draw.set_color(INK, 0.35)
    LG.setLineWidth(1)
    LG.line(x, y + 0.5, x + w, y + 0.5)
end

function GuildQuestCards.card(workshop, quest, r, state)
    local text = QuestText.describe(workshop, { source = "guild", id = quest.id, state = quest.state, quest = quest })
    local band = QUESTS.category_colors[quest.category] or BRASS
    Draw.set_color({ 0, 0, 0 }, 0.45)
    LG.rectangle("fill", r.x + 3, r.y + 5, r.w, r.h, 10, 10)
    Draw.set_color(state == "closed" and PAPER_DIM or PAPER)
    LG.rectangle("fill", r.x, r.y, r.w, r.h, 10, 10)
    Draw.set_color(band)
    LG.rectangle("fill", r.x, r.y, r.w, 7, 6, 6)
    Draw.set_color(state == "taken" and C.gold or BRASS, state == "taken" and 1 or 0.85)
    LG.setLineWidth(state == "taken" and 3 or 2)
    LG.rectangle("line", r.x + 1, r.y + 1, r.w - 2, r.h - 2, 10, 10)
    local x, w, y = r.x + PAD, r.w - PAD * 2, r.y + 16
    Draw.text(text.name, x, y, w, "left", Draw.fit_size(text.name, w, { "item_name", SIZE.body, SIZE.small }), INK)
    y = y + 28
    local badge = I18n.t("quest_ui.category." .. quest.category) .. "  ·  " .. text.risk
    Draw.text(badge, x, y, w, "left", "label", RISK_COLORS[quest.risk] or INK)
    y = y + 24
    rule(x, y, w)
    Draw.text(I18n.t("guild_ui.goal"), x, y + 8, w, "left", "label", RED)
    y = wrapped(QuestText.goal(quest), x, y + 28, w, SIZE.small, INK)
    rule(x, y + 8, w)
    Draw.text(I18n.t("guild_ui.reward"), x, y + 16, w, "left", "label", RED)
    y = wrapped(text.reward, x, y + 36, w, SIZE.small, INK)
    local due = QuestText.deadline_short(workshop, quest)     -- 문구가 "기한 …" 으로 시작한다
    Draw.text(due, x, y + 6, w, "left", Draw.fit_size(due, w, { SIZE.tiny, 12, 11 }), INK, 0.85)
    if state == "closed" or state == "blocked" then
        Draw.set_color({ 0.05, 0.04, 0.04 }, 0.5)
        LG.rectangle("fill", r.x, r.y, r.w, r.h, 10, 10)
    end
    if state == "taken" then
        Frame.plate(I18n.t("guild_ui.taken"), r.x + r.w / 2, r.y + r.h - 44, { style = "wood", min_w = r.w - 40 })
    end
end

-- 카드 가운데 사유 띠 (마감 · 막힘)
function GuildQuestCards.banner(text, r)
    local y = r.y + r.h / 2 - 18
    Draw.set_color({ 0.06, 0.05, 0.05 }, 0.9)
    LG.rectangle("fill", r.x + 8, y, r.w - 16, 36, 6, 6)
    Draw.set_color(BRASS, 0.8)
    LG.setLineWidth(1)
    LG.rectangle("line", r.x + 8.5, y + 0.5, r.w - 17, 35, 6, 6)
    Draw.text(text, r.x + 12, y + 9, r.w - 24, "center", Draw.fit_size(text, r.w - 24, { SIZE.small, SIZE.tiny, 12 }), C.text)
end

function GuildQuestCards.strip(workshop, quest, r, right_w)
    local text = QuestText.describe(workshop, { source = "guild", id = quest.id, state = quest.state, quest = quest })
    Frame.inset(r.x, r.y, r.w, r.h, 8, { 0.10, 0.08, 0.07, 0.95 })
    Draw.set_color(QUESTS.category_colors[quest.category] or BRASS)
    LG.rectangle("fill", r.x + 4, r.y + 6, 5, r.h - 12, 2, 2)
    local w = r.w - 24 - right_w
    local done = quest.state == "done"
    Draw.text(text.name, r.x + 18, r.y + 5, w, "left", Draw.fit_size(text.name, w, { "button_small", SIZE.small, SIZE.tiny }),
        done and C.gold or C.text)
    local line = done and I18n.t("guild_ui.ready") .. "  " .. (text.progress or "") or (text.progress or "")
    Draw.text(line, r.x + 18, r.y + 25, w, "left", Draw.fit_size(line, w, { SIZE.tiny, 12, 11 }),
        done and C.good or (quest.state == "failed" and C.danger or C.text_dim))
    if quest.state == "accepted" and quest.target > 1 then
        Draw.bar(r.x + r.w - right_w - 96, r.y + 31, 84, 6, math.min(1, quest.progress / quest.target), C.accent)
    end
end

function GuildQuestCards.market(workshop, r, right_w)
    local market = workshop.black_market
    local entry = { source = "market", id = market.event, state = market.accepted and "accepted" or "pending" }
    local text = QuestText.describe(workshop, entry)
    Frame.inset(r.x, r.y, r.w, r.h, 8, { 0.12, 0.05, 0.06, 0.95 })
    Draw.set_color(C.danger)
    LG.rectangle("fill", r.x + 4, r.y + 6, 5, r.h - 12, 2, 2)
    local w = r.w - 24 - right_w
    Draw.text(I18n.t("guild_ui.market") .. " · " .. text.name, r.x + 18, r.y + 5, w, "left", "button_small", C.danger)
    local line = text.progress or text.goal
    Draw.text(line, r.x + 18, r.y + 25, w, "left", Draw.fit_size(line, w, { SIZE.tiny, 12, 11 }), C.text_dim)
end

return GuildQuestCards

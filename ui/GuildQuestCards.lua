-- ui/GuildQuestCards.lua
-- 길드 창 [길드 의뢰] 탭의 그림 조각 (ui/GuildQuestTab 이 자리와 버튼을 정하고 이걸 부른다 — 규칙 계산 없음, 문구 ui/QuestText).
--   card(workshop, quest, rect, state) : 양피지 · 황동 의뢰 카드 — [분야 색 띠 · 제목 · 분야/위험도 배지] — 구분선 — [목표] —
--                                        구분선 — [보상] — [기한] — [기한 초과 위약금] (아래 [수락] 버튼 자리는 비워 둔다). state: "offer" | "taken" | "closed"
--                                        | "blocked" — 마감 · 막힘은 어둡게 덮고 가운데 사유 띠

local I18n = require("systems.I18n")
local Draw = require("ui.Draw")
local Frame = require("ui.Frame")
local QuestText = require("ui.QuestText")
local TooltipBox = require("ui.TooltipBox")
local UiSheen = require("ui.UiSheen")
local ShockwaveShader = require("ui.ShockwaveShader")
local QUESTS = require("data.quests")
local UI = require("data.ui")

local GuildQuestCards = {}

local LG = love.graphics
local C = UI.color
local SIZE = UI.font_size
local PENALTY_FONT = { { role = "ui", size = 18 }, { role = "ui", size = 16 }, SIZE.small }   -- 위약금 줄 (크게, 칸에 맞춰 줄임)
local PAPER, PAPER_DIM, INK = { 0.84, 0.76, 0.58 }, { 0.42, 0.38, 0.30 }, { 0.16, 0.10, 0.06 }
local BRASS, RED = { 0.80, 0.62, 0.30 }, { 0.62, 0.12, 0.10 }
local RISK_COLORS = { none = { 0.30, 0.50, 0.30 }, low = { 0.35, 0.45, 0.20 }, mid = { 0.62, 0.42, 0.10 }, high = RED }
local PAD = 12
GuildQuestCards.BUTTON_SPACE = 52          -- 카드 아래 [수락] 버튼 자리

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

function GuildQuestCards.card(workshop, quest, r, state, anim)
    anim = anim or {}
    local hover = state == "offer" and (anim.hover or 0) or 0
    local stamp_age = anim.stamp_age
    local text = QuestText.describe(workshop, { source = "guild", id = quest.id, state = quest.state, quest = quest })
    local band = QUESTS.category_colors[quest.category] or BRASS
    LG.push()
    if hover > 0.01 then                                    -- 호버 시 부드럽게 떠오름
        local cx, cy = r.x + r.w / 2, r.y + r.h / 2
        LG.translate(cx, cy - 5 * hover)
        LG.scale(1 + 0.018 * hover)
        LG.translate(-cx, -cy)
    end
    Draw.set_color({ 0, 0, 0 }, 0.45 + 0.12 * hover)
    LG.rectangle("fill", r.x + 3, r.y + 5 + 3 * hover, r.w, r.h, 10, 10)
    Draw.set_color(state == "closed" and PAPER_DIM or PAPER)
    LG.rectangle("fill", r.x, r.y, r.w, r.h, 10, 10)
    Draw.set_color(band)
    LG.rectangle("fill", r.x, r.y, r.w, 7, 6, 6)
    if hover > 0.01 then
        UiSheen.draw(r.x, r.y, r.w, r.h, { corner = 10, band = 0.20 * hover, rim = 0.28 * hover, tint = C.gold, time = anim.time })
    end
    Draw.set_color(state == "taken" and C.gold or (hover > 0.2 and C.gold or BRASS), state == "taken" and 1 or 0.85)
    LG.setLineWidth(state == "taken" and 3 or (2 + hover))
    LG.rectangle("line", r.x + 1, r.y + 1, r.w - 2, r.h - 2, 10, 10)
    local x, w, y = r.x + PAD, r.w - PAD * 2, r.y + 16
    Draw.text(text.name, x, y, w, "left", Draw.fit_size(text.name, w, { "item_name", SIZE.body, SIZE.small }), INK)
    y = y + 28
    local badge = I18n.t("quest_ui.category." .. quest.category) .. "  |  " .. text.risk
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
    if text.penalty ~= nil then                                -- 기한을 넘기면 내는 위약금 (숫자만, 크게)
        Draw.text(text.penalty, x, y + 24, w, "left", Draw.fit_size(text.penalty, w, PENALTY_FONT), RED, 0.95)
    end
    if state == "closed" or state == "blocked" then
        Draw.set_color({ 0.05, 0.04, 0.04 }, 0.5)
        LG.rectangle("fill", r.x, r.y, r.w, r.h, 10, 10)
    end
    if state == "taken" then                                   -- 수락 직후 도장 내려찍기 탄성 + 황금 충격파
        local px, py = r.x + r.w / 2, r.y + r.h - 31
        local pop = (stamp_age ~= nil and stamp_age < 0.38) and (1 + 0.42 * math.exp(-stamp_age * 11) * math.cos(stamp_age * 20)) or 1
        if stamp_age ~= nil and stamp_age < 0.55 then
            local p = stamp_age / 0.55
            ShockwaveShader.draw(px, py, 24 + 86 * (1 - (1 - p) ^ 2), C.gold, 1 - p, p, 5, { seed = px * 0.05 })
        end
        LG.push()
        LG.translate(px, py)
        LG.scale(pop)
        Frame.plate(I18n.t("guild_ui.taken"), 0, -13, { style = "wood", min_w = r.w - 40 })
        LG.pop()
    end
    LG.pop()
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

return GuildQuestCards

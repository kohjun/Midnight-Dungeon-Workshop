-- ui/GuildRefreshPanel.lua
-- 길드 창 [길드 의뢰] 탭 맨 위 갱신 패널 (ui/GuildQuestTab 이 그린다 — 규칙 계산 없음, 갱신일은 systems/GuildQuests).
--   왼쪽: "다음 의뢰 갱신" + 큰 DAY N + D-n / 오늘 · 가운데: 이번 주기 일정 띠(DAY s → s+1 → s+2 → 갱신 DAY N, 오늘 강조 ·
--   지난 날 흐리게) · 오른쪽: 이번 의뢰 게시일 + 상태(고를 수 있음 · 선택 완료 · 가득 · 밤 · 첫 의뢰 전 · 갱신일 강제 선택 경고).
--   날짜는 "DAY N" 형식 (guild_ui.refresh.day).

local I18n = require("systems.I18n")
local Draw = require("ui.Draw")
local Frame = require("ui.Frame")
local Lettering = require("ui.Lettering")
local QUESTS = require("data.quests")
local UI = require("data.ui")

local GuildRefreshPanel = {}

local LG = love.graphics
local C = UI.color
local SIZE = UI.font_size
local GOLD, DIM = { 1.0, 0.82, 0.38 }, { 0.45, 0.40, 0.36 }
local LEFT_W, RIGHT_W = 168, 236

function GuildRefreshPanel.day(day)
    return I18n.t("guild_ui.refresh.day", { day = day })
end

-- 오른쪽 상태 줄: 문구 키 · 색
local function status(workshop, locked)
    local quests, day = workshop.quests, workshop.day
    if day < QUESTS.first_day then
        return I18n.t("guild_ui.refresh.first", { day = GuildRefreshPanel.day(QUESTS.first_day) }), C.text_dim
    elseif locked then
        return I18n.t("guild_ui.refresh.must"), C.danger
    end
    local block = quests:pick_block()
    if block == nil then
        return I18n.t("guild_ui.refresh.open"), C.good
    elseif block == "closed" then
        return I18n.t("guild_ui.refresh.taken"), C.gold
    end
    return I18n.t("guild_ui." .. block, { max = QUESTS.max_active }), C.danger
end

-- 가운데 일정 띠: 이번 주기 시작일 → 다음 갱신일
local function track(workshop, x, y, w, time)
    local day = workshop.day
    local next_day = workshop.quests:next_refresh(day)
    local start = workshop.quests:last_refresh(day) or math.max(1, next_day - QUESTS.refresh_every)
    local count = next_day - start
    local step = w / math.max(1, count)
    Draw.set_color(DIM, 0.8)
    LG.setLineWidth(3)
    LG.line(x, y, x + w, y)
    for i = 0, count do
        local d, cx = start + i, x + i * step
        local refresh, today = d == next_day, d == day
        if d < day then
            Draw.set_color(GOLD, 0.7)
            LG.setLineWidth(3)
            LG.line(cx, y, math.min(x + w, cx + step), y)
        end
        local r = today and 9 + math.sin(time * 4) or (refresh and 9 or 6)
        Draw.set_color(today and GOLD or (refresh and C.accent or (d < day and GOLD or DIM)), d > day and not refresh and 0.6 or 1)
        LG.circle(refresh and "line" or "fill", cx, y, r, 24)
        if refresh then
            LG.setLineWidth(2.5)
            LG.circle("line", cx, y, r - 3.5, 24)
        end
        local label = today and I18n.t("guild_ui.refresh.today_day", { day = d }) or GuildRefreshPanel.day(d)
        Draw.text(label, cx - 50, y + 13, 100, "center", Draw.fit_size(label, 100, { SIZE.tiny, 12, 11 }),
            today and GOLD or (refresh and C.accent or C.text_dim))
    end
end

function GuildRefreshPanel.draw(workshop, r, locked, time)
    local quests, day = workshop.quests, workshop.day
    Frame.inset(r.x, r.y, r.w, r.h, 10, { 0.08, 0.07, 0.08, 0.95 })
    if locked then                                           -- 갱신일 강제 선택: 붉은 테두리 맥동
        Draw.set_color(C.danger, 0.55 + 0.35 * math.sin(time * 5))
        LG.setLineWidth(2)
        LG.rectangle("line", r.x + 1, r.y + 1, r.w - 2, r.h - 2, 10, 10)
    end
    local next_day = quests:next_refresh(day)
    Draw.text(I18n.t("guild_ui.refresh.caption"), r.x + 14, r.y + 8, LEFT_W - 14, "left", "label", C.text_dim)
    local big = GuildRefreshPanel.day(next_day)
    Lettering.draw(big, r.x + 14, r.y + 26, LEFT_W - 14, "left", { role = "display", size = 30 }, "gold")
    local left = next_day - day
    Draw.text(I18n.t("guild_ui.refresh.in_days", { days = left }), r.x + 14, r.y + r.h - 22, LEFT_W - 14, "left",
        SIZE.tiny, C.accent)
    Draw.set_color(C.accent, 0.25)
    LG.setLineWidth(1)
    LG.line(r.x + LEFT_W, r.y + 12, r.x + LEFT_W, r.y + r.h - 12)
    LG.line(r.x + r.w - RIGHT_W, r.y + 12, r.x + r.w - RIGHT_W, r.y + r.h - 12)
    track(workshop, r.x + LEFT_W + 44, r.y + r.h / 2 - 8, r.w - LEFT_W - RIGHT_W - 88, time)
    local rx, rw = r.x + r.w - RIGHT_W + 14, RIGHT_W - 24
    if quests.posted_day ~= nil and day >= QUESTS.first_day then
        local posted = I18n.t("guild_ui.refresh.posted", { day = GuildRefreshPanel.day(quests.posted_day) })
        Draw.text(posted, rx, r.y + 14, rw, "left", Draw.fit_size(posted, rw, { SIZE.small, SIZE.tiny, 12 }), C.text_dim)
    end
    local text, color = status(workshop, locked)
    local rows = Draw.font(SIZE.small):getWidth(text) > rw and 2 or 1
    Draw.text(text, rx, r.y + (rows == 2 and 34 or 42), rw, "left", rows == 2 and SIZE.tiny or SIZE.small, color)
end

return GuildRefreshPanel

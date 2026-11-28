-- ui/CompendiumAchievements.lua
-- 도감의 [도전과제] 탭 (ui/CompendiumModal 이 그린다 — 판정 systems/Achievements, 목록 data/achievements.lua 24종 = 스팀 도전과제).
--   머리줄: "N / M 달성" · 심연 무한 모드 최고 기록 · 스팀 연동 상태(systems/SteamBridge)
--   카드 3열 × 8줄: 왼쪽 원판(달성 = 금빛 체크 / 미달성 = 잿빛 자물쇠) · 이름(달성이면 금색) · 오른쪽 위 특수 유물 보상 이름 ·
--   조건 문구(두 줄 안 — 넘치면 글자 크기를 줄인다, 자리표시자는 Achievements.condition_vars).
-- 문구 achievements.<id>.* · steam.* · endless.best_*.

local I18n = require("systems.I18n")
local Text = require("lib.text")
local MetaProgression = require("systems.MetaProgression")
local Progress = require("systems.Progress")
local Achievements = require("systems.Achievements")
local SteamBridge = require("systems.SteamBridge")
local Draw = require("ui.Draw")
local Frame = require("ui.Frame")
local ACHIEVEMENTS = require("data.achievements")
local UI = require("data.ui")

local CompendiumAchievements = {}

local C = UI.color
local SIZE = UI.font_size
local COLUMNS = 3
local GAP = 5
local NAME_H = 21                 -- 이름 줄 (조건 문구는 그 아래)
local ICON_R = 13
local GOLD_FILL = { 0.26, 0.2, 0.08 }
local DIM_FILL = { 0.1, 0.09, 0.11 }
local CONDITION_SIZES = { 13, 12, 11 }

-- 카드 칸 (index = data/achievements.lua 의 order 순서), area = 탭 내용 영역 { x, y, w, h }
function CompendiumAchievements.card_rect(area, index)
    local rows = math.ceil(#ACHIEVEMENTS.order / COLUMNS)
    local w = (area.w - GAP * (COLUMNS - 1)) / COLUMNS
    local h = (area.h - GAP * (rows - 1)) / rows
    local col, row = (index - 1) % COLUMNS, math.floor((index - 1) / COLUMNS)
    return { x = area.x + col * (w + GAP), y = area.y + row * (h + GAP), w = w, h = h }
end

-- 조건 문구가 두 줄 안 · 카드 높이(height — 이름 줄 아래 남은 높이) 안에 드는 가장 큰 글자 크기
function CompendiumAchievements.condition_size(text, width, height)
    for _, size in ipairs(CONDITION_SIZES) do
        local font = Draw.font(size)
        local _, lines = font:getWrap(text, width)
        if #lines <= 2 and #lines * font:getHeight() <= (height or math.huge) then
            return size
        end
    end
    return CONDITION_SIZES[#CONDITION_SIZES]
end

-- 조건 문구 글자 폭 · 남은 높이 (스모크 테스트가 같은 값으로 검사한다)
function CompendiumAchievements.condition_box(card)
    return card.w - 24 - ICON_R * 2, card.h - NAME_H - 4
end

function CompendiumAchievements.condition_text(id)
    return Text.fill(I18n.t("achievements." .. id .. ".condition"), Achievements.condition_vars(id))
end

local function icon(cx, cy, done, time)
    local lg = love.graphics
    Draw.set_color(done and C.gold or { 0.3, 0.29, 0.32 }, done and (0.85 + 0.15 * math.sin(time * 2)) or 0.9)
    lg.circle("fill", cx, cy, ICON_R)
    Draw.set_color({ 0.05, 0.04, 0.05 }, 1)
    lg.setLineWidth(2.5)
    if done then                                  -- 체크
        lg.line(cx - 6, cy, cx - 1, cy + 5, cx + 7, cy - 6)
    else                                          -- 자물쇠
        lg.rectangle("fill", cx - 6, cy - 1, 12, 9, 2, 2)
        lg.arc("line", "open", cx, cy - 2, 4.5, math.pi, math.pi * 2)
    end
end

local function card(id, r, time)
    local done, spec = MetaProgression.has_achievement(id), ACHIEVEMENTS.list[id]
    Frame.inset(r.x, r.y, r.w, r.h, 8, done and GOLD_FILL or DIM_FILL)
    icon(r.x + 8 + ICON_R, r.y + r.h / 2, done, time)
    local tx = r.x + 16 + ICON_R * 2
    local tw, th = CompendiumAchievements.condition_box(r)
    local name = I18n.t("achievements." .. id .. ".name")
    local reward = spec.relic ~= nil and I18n.t("items." .. spec.relic .. ".name") or nil
    local name_w = reward ~= nil and math.min(tw * 0.62, Draw.font(SIZE.small):getWidth(name) + 8) or tw
    Draw.text(name, tx, r.y + 3, name_w, "left", Draw.fit_size(name, name_w, { SIZE.small, SIZE.tiny, 11 }), done and C.gold or C.text)
    if reward ~= nil then                           -- 특수 유물 보상: 이름 줄 오른쪽 한 줄 (넘치면 글자를 줄인다)
        local rw = tw - name_w - 6
        Draw.text(reward, tx + name_w + 6, r.y + 5, rw, "right", Draw.fit_size(reward, rw, { 12, 11, 10 }), done and C.good or C.text_dim)
    end
    local condition = CompendiumAchievements.condition_text(id)
    Draw.text(condition, tx, r.y + NAME_H, tw, "left", CompendiumAchievements.condition_size(condition, tw, th), C.text_dim)
end

-- area: 탭 내용 영역 { x, y, w, h }, header_y: 머리줄 y
function CompendiumAchievements.draw(area, header_y, time)
    local done, total = Achievements.progress()
    local best, contract = Progress.best_endless_day()
    local record = best > 0 and I18n.t("endless.best_line", { day = best,
        contract = I18n.t("difficulty." .. (contract or "apprentice") .. ".name") }) or I18n.t("endless.best_none")
    local status = I18n.t(SteamBridge.available() and "steam.connected" or "steam.offline")
    local header = I18n.t("steam.progress", { done = done, total = total }) .. "   |   " .. record    -- "|" = 얇은 세로 구분선 (ui/Draw)
    Draw.text(header, area.x, header_y, area.w, "center", Draw.fit_size(header, area.w, { SIZE.small, SIZE.tiny, 12 }), C.gold)
    for index, id in ipairs(ACHIEVEMENTS.order) do
        card(id, CompendiumAchievements.card_rect(area, index), time)
    end
    Draw.text(status, area.x, area.y + area.h + 22, area.w * 0.38, "left", Draw.fit_size(status, area.w * 0.38, { SIZE.tiny, 12, 11 }),
        C.text_dim)
end

return CompendiumAchievements

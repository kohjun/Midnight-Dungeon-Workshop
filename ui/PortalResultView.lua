-- ui/PortalResultView.lua
-- 포탈 결투 결과 창 (states/PortalBattleState 가 그린다 — 배치 layout.portal.result · stamp). 규칙 계산 없음.
--   제목(승리 · 최종 승리 · 패배) · 걸린 시간 · 남은 HP · 보상(수기 · 연마석 · 골드 — 스타일 배율이 곱해진 값과 x 배율) 또는 결말 안내
--   승리면 창 오른쪽 위 모서리에 최종 스타일 등급 도장: 붉은 밀랍 원판 + 황금 먹선 테두리 + 큰 등급 글자 — stamp_at 초에 크게
--   떨어져 내려 꽝 찍히며(살짝 기울어짐) 둘레로 밀랍 방울이 튄다. 최고 기록을 갱신했으면 도장 아래 "최고 기록!" 꼬리표.
--   result = { outcome, rewards, final, timer, lit, time, hp, grade, best_new }

local I18n = require("systems.I18n")
local Draw = require("ui.Draw")
local UiSkin = require("ui.UiSkin")
local Lettering = require("ui.Lettering")
local PortalStyleBadge = require("ui.PortalStyleBadge")
local LAYOUT = require("data.layout")
local UI = require("data.ui")

local PortalResultView = {}

local LG = love.graphics
local C = UI.color
local SIZE = UI.font_size
local WAX, WAX_DARK, INK_GOLD = { 0.62, 0.08, 0.10 }, { 0.32, 0.03, 0.05 }, { 1.0, 0.80, 0.36 }
local CONFIRM_DELAY = 0.7

PortalResultView.CONFIRM_DELAY = CONFIRM_DELAY

-- 도장이 찍히는 정도 0~1 (stamp_at 초부터 drop 초 동안 떨어진다)
function PortalResultView.stamp_progress(result)
    local s = LAYOUT.portal.stamp
    return math.max(0, math.min(1, (result.timer - s.at) / s.drop))
end

local function draw_stamp(result)
    local s = LAYOUT.portal.stamp
    local k = PortalResultView.stamp_progress(result)
    if k <= 0 then
        return
    end
    local scale = 1 + (1 - k) * 1.4
    LG.push()
    LG.translate(s.x, s.y)
    LG.rotate(s.tilt)
    LG.scale(scale)
    local alpha = math.min(1, k * 2)
    LG.setColor(0, 0, 0, 0.45 * alpha)
    LG.circle("fill", 4, 6, s.radius, 40)
    for i = 0, 11 do                                      -- 밀랍의 울퉁불퉁한 가장자리
        local a = i / 12 * math.pi * 2
        Draw.set_color(WAX_DARK, alpha)
        LG.circle("fill", math.cos(a) * s.radius * 0.92, math.sin(a) * s.radius * 0.92, s.radius * 0.2, 12)
    end
    Draw.set_color(WAX, alpha)
    LG.circle("fill", 0, 0, s.radius * 0.95, 40)
    Draw.set_color(INK_GOLD, alpha)
    LG.setLineWidth(3)
    LG.circle("line", 0, 0, s.radius * 0.78, 40)
    LG.setLineWidth(1.5)
    LG.circle("line", 0, 0, s.radius * 0.68, 40)
    Lettering.draw(result.grade, -s.radius, -34, s.radius * 2, "center", "headline", "gold", alpha)
    Draw.text(I18n.t("portal.style.stamp"), -s.radius, s.radius * 0.38, s.radius * 2, "center", SIZE.tiny, INK_GOLD, alpha)
    LG.pop()
    if result.best_new and k >= 1 then
        local text = I18n.t("portal.style.best_new")
        local w = Draw.font(SIZE.small):getWidth(text) + 16
        Draw.panel(s.x - w / 2, s.y + s.radius + 8, w, 22, { 0.1, 0.06, 0.05 }, C.gold, 6, 0.92)
        Draw.text(text, s.x - w / 2, s.y + s.radius + 10, w, "center", SIZE.small, C.gold)
    end
end

local function lines(result)
    local list = { I18n.t("portal.result.time", { seconds = math.floor(result.time + 0.5), hp = math.floor(result.hp * 100 + 0.5) }) }
    local rewards, won = result.rewards or {}, result.outcome == "won"
    if not won then
        list[#list + 1] = I18n.t("portal.result.lost_text")
        return list
    end
    if result.final then                                        -- 최종 결전은 보상이 없다 — 등급만
        list[#list + 1] = I18n.t("portal.style.result_grade", { grade = result.grade })
    else
        list[#list + 1] = I18n.t("portal.style.result_line", { grade = result.grade, mult = (string.format("%.2f", rewards.mult or 1):gsub("0$", "")) })
    end
    if result.final then
        list[#list + 1] = I18n.t(result.lit >= 4 and "portal.result.sealed" or "portal.result.unsealed", { lit = result.lit })
    else
        list[#list + 1] = rewards.journal and I18n.t("portal.result.journal", { index = rewards.journal }) or I18n.t("portal.result.journal_none")
        list[#list + 1] = I18n.t("portal.result.stones", { amount = rewards.stones or 0 })
        list[#list + 1] = I18n.t("portal.result.gold", { amount = rewards.gold or 0 })
    end
    return list
end

function PortalResultView.draw(result, time)
    local box = LAYOUT.portal.result
    local alpha = math.min(1, result.timer * 2)
    Draw.set_color({ 0, 0, 0 }, 0.5 * alpha)
    LG.rectangle("fill", 0, 0, LAYOUT.screen.w, LAYOUT.screen.h)
    if not UiSkin.draw("panel_frame", box.x - 3, box.y - 3, box.w + 6, box.h + 6, { alpha = alpha }) then
        Draw.panel(box.x, box.y, box.w, box.h, { 0.06, 0.04, 0.08 }, { 0.62, 0.46, 0.82 }, 10, 0.95 * alpha)
    end
    local won = result.outcome == "won"
    local title = I18n.t(won and (result.final and "portal.result.final_won" or "portal.result.won") or "portal.result.lost")
    Lettering.draw(title, box.x, box.y + 22, box.w, "center", "headline", won and "gold" or "blood", alpha)
    for i, text in ipairs(lines(result)) do
        local color = i == 1 and C.text_dim or (won and i == 2 and PortalStyleBadge.color(result.grade) or C.text)
        Draw.text(text, box.x + 24, box.y + 86 + (i - 1) * 30, box.w - 48, "center", SIZE.body, color, alpha)
    end
    if won and result.grade ~= nil then
        draw_stamp(result)
    end
    if result.timer >= CONFIRM_DELAY then
        Draw.text(I18n.t("portal.result.confirm"), box.x, box.y + box.h - 40, box.w, "center", SIZE.small, C.accent,
            0.55 + 0.4 * math.sin(time * 4))
    end
end

return PortalResultView

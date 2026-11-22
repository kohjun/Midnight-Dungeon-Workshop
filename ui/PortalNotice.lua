-- ui/PortalNotice.lua
-- '스승의 흔적' 원정 낮(30 · 60일차)의 예고 띠와 툴팁 (규칙은 systems/PortalExpedition, 배치 data/layout.lua 의 portal.notice).
--   상단 경고 띠(Y 61~79)의 오른쪽 절반에 보라 균열 띠 "오늘 밤 포탈로 직접 돌입합니다 (진열장 미적용 · 장착한 무기와 방어구만 사용)"
--   — 원정 날은 언제나 결계 유지비 징수일이라 왼쪽 절반은 유지비 경고(ui/Hud)가 쓴다.
--   가리키면(ui/HoverTooltip 의 "portal" 영역) 상대 · 적용 규칙 · 지금 주인공 스탯 · (최종 결전) 봉인진 점화 수 · 보상 · 패배 조건 · 준비 요령

local I18n = require("systems.I18n")
local PortalExpedition = require("systems.PortalExpedition")
local PortalHero = require("systems.PortalHero")
local Draw = require("ui.Draw")
local LAYOUT = require("data.layout")
local UI = require("data.ui")

local PortalNotice = {}

local C = UI.color
local SIZE = UI.font_size
local RECT = LAYOUT.portal.notice
local VIOLET = { 0.46, 0.22, 0.72 }

PortalNotice.RECT = RECT

-- 오늘이 원정 낮인가 (낮 화면에서만)
function PortalNotice.active(workshop)
    return workshop.phase == "day" and PortalExpedition.tonight(workshop) ~= nil
end

function PortalNotice.draw(workshop, time)
    if not PortalNotice.active(workshop) then
        return
    end
    Draw.set_color(VIOLET, 0.62 + 0.25 * math.sin(time * 4))
    love.graphics.rectangle("fill", RECT.x, RECT.y, RECT.w, RECT.h)
    local text = I18n.t("portal.notice.band")
    Draw.text(text, RECT.x + 6, RECT.y + 1, RECT.w - 12, "center", Draw.fit_size(text, RECT.w - 12, { SIZE.tiny, 12, 11 }), { 1, 1, 1 })
end

-- 툴팁: 제목, 줄 목록 { { 문구, 색 } } (ui/HoverTooltip 형식)
function PortalNotice.tooltip(workshop)
    local expedition = PortalExpedition.tonight(workshop)
    local boss = I18n.t("portal.boss." .. expedition.boss .. ".name")
    local stats = PortalHero.compute_stats(workshop)
    local lines = {
        { I18n.t("portal.notice.body", { boss = boss }) },
        { I18n.t("portal.notice.gear", { hp = math.floor(stats.max_hp + 0.5), attack = string.format("%.1f", stats.attack),
            reduction = math.floor(stats.reduction * 100 + 0.5) }), C.gold },
    }
    if expedition.final then
        lines[#lines + 1] = { I18n.t("portal.notice.final", { lit = workshop.master_trace:lit_count() }), { 0.75, 0.86, 1 } }
    else
        lines[#lines + 1] = { I18n.t("portal.notice.reward"), C.good }
    end
    lines[#lines + 1] = { I18n.t("portal.notice.tip"), C.text_dim }
    lines[#lines + 1] = { I18n.t("portal.notice.defeat"), C.danger }
    return I18n.t("portal.notice.title", { title = I18n.t("portal.boss." .. expedition.boss .. ".title") }), lines
end

return PortalNotice

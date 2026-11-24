-- ui/EndlessResultView.lua
-- 심연 무한 정산 화면 (states/GameOverState 가 무한 모드 런의 결과일 때 위쪽 통계 대신 그린다 — 규칙 systems/EndlessMode.finish).
--   헤드라인 "심연 무한 정산" + 끝난 사유(방벽 붕괴 · 퇴거 · 포탈 패배 · 중단) / 큰 금박 "88일 도달" + 신기록 붉은 밀랍 배지
--   (아니면 지금까지 최고 기록 줄) / 무한 모드 생존 일수 · 처치 · 총 수익 · 결계 유지비 · 정예 결전 승리 / 최고 강화 장비 요약.
-- 문구 endless.result.*, 좌표는 아래 상수 (결과 화면의 읽기 판 X 300~980 · Y 86~496 안).

local Viewport = require("core.Viewport")
local I18n = require("systems.I18n")
local Draw = require("ui.Draw")
local Lettering = require("ui.Lettering")
local UI = require("data.ui")

local EndlessResultView = {}

local C = UI.color
local SIZE = UI.font_size
local HEADLINE_Y = 102
local REASON_Y = 160
local DAY_Y = 192
local RECORD_Y = 252
local STATS_Y = 292
local LINE_H = 30
local BADGE = { x = 896, y = 214, r = 46 }
local WAX = { 0.62, 0.08, 0.08 }

local function badge(alpha, time)
    local lg = love.graphics
    local pulse = 1 + 0.04 * math.sin(time * 4)
    lg.push()
    lg.translate(BADGE.x, BADGE.y)
    lg.rotate(-0.14)
    lg.scale(pulse, pulse)
    for i = 0, 11 do                              -- 밀랍 가장자리 방울
        local a = i / 12 * math.pi * 2
        Draw.set_color(WAX, alpha)
        lg.circle("fill", math.cos(a) * BADGE.r * 0.92, math.sin(a) * BADGE.r * 0.92, BADGE.r * 0.24)
    end
    Draw.set_color(WAX, alpha)
    lg.circle("fill", 0, 0, BADGE.r)
    Draw.set_color(C.gold, alpha)
    lg.setLineWidth(2.5)
    lg.circle("line", 0, 0, BADGE.r * 0.78)
    lg.pop()
    local text = I18n.t("endless.result.record_badge")
    local spec = Draw.fit_size(text, BADGE.r * 1.5, { SIZE.small, SIZE.tiny, 11 })
    Draw.text(text, BADGE.x - BADGE.r, BADGE.y - Draw.font(spec):getHeight() / 2, BADGE.r * 2, "center", spec, C.gold, alpha)
end

local function best_line(best)
    if best == nil then
        return I18n.t("endless.result.best_none")
    end
    local text = I18n.t("endless.result.best", { name = best.name, level = best.level })
    if (best.awakenings or 0) > 0 then
        text = text .. I18n.t("endless.result.awakened", { count = best.awakenings })
    end
    return text
end

-- result: 결과 표 (result.endless = EndlessMode.result + previous · record)
function EndlessResultView.draw(result, alpha, time)
    local e, sw = result.endless, Viewport.width()
    Lettering.draw(I18n.t("endless.result.headline"), 0, HEADLINE_Y - 8, sw, "center", "headline", "blood", alpha)
    local reason = e.cause or result.reason or "abandoned"       -- 포탈 정예 결전에서 졌으면 "portal"
    Draw.centered_text(I18n.t("endless.result.reason." .. reason), REASON_Y, SIZE.body, C.text_dim, alpha)
    Lettering.draw(I18n.t("endless.result.reached", { day = e.day }), 0, DAY_Y, sw, "center", "title", "gold", alpha)
    if e.record then
        badge(alpha, time)
        Draw.centered_text(I18n.t("endless.result.record_new", { previous = e.previous or 0 }), RECORD_Y, SIZE.body, C.gold, alpha)
    else
        Draw.centered_text(I18n.t("endless.result.record_keep", { best = e.previous or 0 }), RECORD_Y, SIZE.body, C.text_dim, alpha)
    end
    local lines = {
        I18n.t("endless.result.days", { start = e.start_day or 0, days = e.days or 0 }),
        I18n.t("endless.result.kills", { kills = e.kills or 0, elites = e.elites_won or 0 }),
        I18n.t("endless.result.gold", { earned = e.gold_earned or 0, tributes = e.tributes or 0 }),
        best_line(e.best),
    }
    for i, line in ipairs(lines) do
        local spec = Draw.fit_size(line, 660, { SIZE.body, SIZE.small, SIZE.tiny })
        Draw.centered_text(line, STATS_Y + (i - 1) * LINE_H, spec, i == #lines and C.accent or C.text, alpha)
    end
end

return EndlessResultView

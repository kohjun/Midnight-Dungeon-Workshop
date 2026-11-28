-- states/GameOverState.lua
-- 런 결과 정산 화면: 결과·통계·장인 명성(RP) 정산 내역, [영구 능력치 강화] 모달.
-- 승리면 헤드라인이 본 엔딩 이름 (장식 글자·안내 색은 data/endings.lua 의 style — 금 · 은 · 핏빛), 처음 본 엔딩이면 "새 엔딩" 안내,
-- 진엔딩 훈장을 처음 받았으면(result.medal_new — systems/Progress.record_ending) 해금 줄 아래에 훈장(ui/RuneArt)과 "진엔딩 훈장 획득".
-- SPACE/ENTER/ESC 또는 빈 곳 클릭 → TitleState(메뉴), R → 같은 시드·난이도로 RunState 재도전. 배경은 타이틀 배경을 어둡게 깐다.
-- 계약 승리면 [심연 무한 모드 이어하기](E · 클릭 — result.endless_snapshot, systems/EndlessMode)로 같은 공방을 다음 날부터 잇는다.
-- 심연 무한 모드 런의 결과면 위쪽은 심연 무한 정산(ui/EndlessResultView). 이번에 딴 도전과제는 읽기 판 아래 한 줄.

local Audio = require("systems.Audio")
local Class = require("lib.classic")
local Tween = require("lib.tween")
local StateManager = require("core.StateManager")
local Input = require("core.Input")
local Viewport = require("core.Viewport")
local I18n = require("systems.I18n")
local MetaProgression = require("systems.MetaProgression")
local Edition = require("systems.Edition")
local LoreBadge = require("ui.LoreBadge")
local Button = require("ui.Button")
local MetaUpgradeView = require("ui.MetaUpgradeView")
local Draw = require("ui.Draw")
local CalendarText = require("ui.CalendarText")
local Lettering = require("ui.Lettering")
local RuneArt = require("ui.RuneArt")
local EndlessResultView = require("ui.EndlessResultView")
local TitleBackdrop = require("ui.TitleBackdrop")
local DIFFICULTIES = require("data.difficulties")
local ENDINGS = require("data.endings")
local LAYOUT = require("data.layout")
local UI = require("data.ui")

local GameOverState = Class:extend()

-- 결과별 헤드라인: 문구 키(gameover.<key>) · 장식 글자 스타일(ui/Lettering)
local HEADLINES = {
    victory = { key = "victory", lettering = "gold" },
    defeat = { key = "defeat", lettering = "blood" },
    bankrupt = { key = "bankrupt", lettering = "blood" },
    abandoned = { key = "abandoned", lettering = "silver" },
}
local DEFAULT_HEADLINE = { key = "closed", lettering = "silver" }
-- 엔딩 style(data/endings.lua) → 헤드라인 장식 글자 · "새 엔딩" 안내 색 (UI.color 이름)
local ENDING_STYLES = {
    gold = { lettering = "gold", color = "gold" },
    silver = { lettering = "silver", color = "stone" },
    blood = { lettering = "blood", color = "danger" },
}
local MEDAL_R = 13              -- 훈장 획득 줄 앞 훈장 원판 반지름
local HEADLINE_Y = 110
local DIFFICULTY_Y = 164
local STATS_Y = 206
local STATS_LINE_HEIGHT = 27    -- 통계 한 행 (로케일 문구의 "\n" 은 행을 나눈다 — 항목마다 한 행, 최대 7행이 RP 줄 위에 든다)
local RP_Y = 420
local UNLOCK_Y = 540
local HINT_Y = 668
local ACHIEVEMENT_Y = 506
local READ_PANEL = { x = 300, y = 86, w = 680, h = 410 }

-- result: RunState 가 넘긴 { reason, seed, day, gold, kills, gold_earned, items_lost, days_survived,
--                           tributes_paid, difficulty, name, unlocked, rp = MetaProgression.compute 내역 }
function GameOverState:enter(result)
    Audio.set_scene("menu")
    self._result = result or {}
    self._backdrop = TitleBackdrop()
    self._fade = { alpha = 0 }
    self._tweens = Tween.Group()
    self._tweens:to(self._fade, UI.anim.gameover_fade, { alpha = 1 }):ease("out_quad")
    self._modal = nil
    local x, y = Viewport.mouse_position()
    self._pointer = { x = x, y = y }
    -- 계약 승리: [영구 능력치 강화] 옆에 [심연 무한 모드 이어하기] — 체험판 완료면 그 자리가 [본편 상점](주소가 있을 때)
    self._demo_done = Edition.is_demo() and self._result.reason == "victory"
    local store = self._demo_done and Edition.store_url() or nil
    local pair = (self._result.endless_snapshot ~= nil and Edition.endless()) or store ~= nil
    self._meta_button = Button(pair and LAYOUT.gameover.meta_pair or LAYOUT.gameover.meta_button, function()
        return I18n.t("title.meta_button", { rp = MetaProgression.rp() })
    end, { style = "accent", on_click = function() self._modal = MetaUpgradeView.open() end })
    self._endless_button = nil
    if store ~= nil then
        self._endless_button = Button(LAYOUT.gameover.endless_button, function() return I18n.t("edition.store") end, {
            style = "accent", on_click = function() love.system.openURL(store) end,
        })
    elseif pair then
        self._endless_button = Button(LAYOUT.gameover.endless_button, function() return I18n.t("endless.button") end, {
            style = "danger", icon = "moon", key_hint = "E", on_click = function() self:_start_endless() end,
        })
    end
    self._time = 0
    if self._result.medal_new then
        Audio.play("forge_success")         -- 진엔딩 훈장: 맑은 울림
    end
end

function GameOverState:exit()
    self._tweens:clear()
end

-- 승리 순간의 공방으로 심연 무한 모드 (계약 마지막 날 다음 날 아침)
function GameOverState:_start_endless()
    StateManager.switch("RunState", { endless = self._result.endless_snapshot })
end

function GameOverState:update(dt)
    Audio.update(dt)          -- 배경음 크로스페이드
    self._time = self._time + dt
    self._tweens:update(dt)
    self._backdrop:update(dt)
    self._meta_button:update(dt, self._pointer.x, self._pointer.y)
    if self._endless_button ~= nil then
        self._endless_button:update(dt, self._pointer.x, self._pointer.y)
    end
    if self._modal ~= nil then
        self._modal:update(dt, self._pointer.x, self._pointer.y)
        if self._modal.closed then
            self._modal = nil
        end
    end
end

function GameOverState:_draw_rp(alpha)
    local C, SIZE = UI.color, UI.font_size
    local rp = self._result.rp
    if rp == nil then
        return
    end
    Lettering.draw(I18n.t("gameover.rp_total", { rp = rp.total }), 0, RP_Y - 4, Viewport.width(), "center", "title", "gold", alpha)
    local detail = I18n.t("gameover.rp_detail", {
        days = rp.days, tributes = rp.tributes, kills = rp.kills, clear = rp.clear, mult = string.format("%.1f", rp.mult),
    })
    Draw.centered_text(detail, RP_Y + 36, SIZE.small, C.text_dim, alpha)
end

-- 진엔딩 훈장 획득 줄: 왼쪽에 금빛 훈장, 가운데 정렬 (y = 글자 줄 위)
function GameOverState:_draw_medal(y, alpha)
    local SIZE, C = UI.font_size, UI.color
    local text = I18n.t("gameover.medal_new")
    local width = Draw.font(SIZE.large):getWidth(text)
    local left = (Viewport.width() - width - MEDAL_R * 2 - 12) / 2
    RuneArt.medal(left + MEDAL_R, y + 14, MEDAL_R, { alpha = alpha, time = self._time })
    Draw.text(text, left + MEDAL_R * 2 + 12, y, width + 2, "left", SIZE.large, C.gold, alpha)
end

function GameOverState:draw()
    local result, alpha = self._result, self._fade.alpha
    local C, SIZE = UI.color, UI.font_size
    self._backdrop:draw(nil, 0.72)
    love.graphics.setColor(0.02, 0.02, 0.04, 0.55 * alpha)          -- 통계 뒤 읽기 판
    love.graphics.rectangle("fill", READ_PANEL.x, READ_PANEL.y, READ_PANEL.w, READ_PANEL.h, 14, 14)

    local difficulty = result.difficulty or DIFFICULTIES.default
    local mode = DIFFICULTIES.modes[difficulty]
    if result.endless ~= nil then              -- 심연 무한 정산 (도달 일수 · 신기록 · 처치 · 수익 · 최고 강화 장비)
        EndlessResultView.draw(result, alpha, self._time)
        self:_draw_footer(result, alpha)
        return
    end
    local headline = HEADLINES[result.reason] or DEFAULT_HEADLINE
    local text, lettering = I18n.t("gameover." .. headline.key), headline.lettering
    if result.ending ~= nil then        -- 승리: 본 엔딩 이름 (처음 본 엔딩이면 표시)
        local look = ENDING_STYLES[ENDINGS.list[result.ending].style] or ENDING_STYLES.gold
        lettering = look.lettering
        text = I18n.t("gameover.ending_headline", { name = I18n.t("ending." .. result.ending .. ".name") })
        if result.ending_new then
            Draw.centered_text(I18n.t("gameover.ending_new"), HEADLINE_Y - 34, SIZE.small, C[look.color] or C.gold, alpha)
        end
    end
    Lettering.draw(text, 0, HEADLINE_Y - 8, Viewport.width(), "center", "headline", lettering, alpha)
    Draw.centered_text(I18n.t("gameover.owner_line", {
        tier = I18n.t("difficulty." .. difficulty .. ".tier"), mode = I18n.t("difficulty." .. difficulty .. ".name"),
        name = result.name or "-",
    }), DIFFICULTY_Y, SIZE.body, C[mode.tier_color] or C.text, alpha)

    local lines = {
        I18n.t("gameover.stat_days", { days = result.days_survived or 0, reached = CalendarText.span(result.day or 0, mode.days) }),
        I18n.t("gameover.stat_tributes", { count = result.tributes_paid or 0 }),
        I18n.t("gameover.stat_gold", { gold = result.gold or 0, earned = result.gold_earned or 0 }),
        I18n.t("gameover.stat_kills", { kills = result.kills or 0, lost = result.items_lost or 0 }),
        I18n.t("gameover.stat_seed", { seed = tostring(result.seed or "-") }),
    }
    local rows = {}
    for _, line in ipairs(lines) do
        for row in line:gmatch("[^\n]+") do
            rows[#rows + 1] = row
        end
    end
    for i, row in ipairs(rows) do
        Draw.centered_text(row, STATS_Y + (i - 1) * STATS_LINE_HEIGHT, SIZE.body, C.text, alpha)
    end
    self:_draw_rp(alpha)
    local unlocked = result.unlocked or {}
    for i, id in ipairs(unlocked) do
        Draw.centered_text(I18n.t("gameover.unlocked", {
            tier = I18n.t("difficulty." .. id .. ".tier"), mode = I18n.t("difficulty." .. id .. ".name"),
        }), UNLOCK_Y + (i - 1) * 30, SIZE.large, C.gold, alpha)
    end
    if result.medal_new then
        self:_draw_medal(UNLOCK_Y + #unlocked * 30, alpha)
    end
    if not self._demo_done then             -- 새로 열린 '스승의 기록' (도감 탭에 배지)
        LoreBadge.line(result.lore_new, UNLOCK_Y + (#unlocked + (result.medal_new and 1 or 0)) * 30, alpha, self._time)
    end
    if self._demo_done then             -- 체험판 완료: 키워드 한 줄 (본편에서 열리는 것)
        local names = {}
        for _, id in ipairs(Edition.full_features()) do
            names[#names + 1] = I18n.t("edition.features." .. id)
        end
        Draw.centered_text(I18n.t("edition.complete"), UNLOCK_Y, SIZE.large, C.gold, alpha)
        Draw.centered_text(I18n.t("edition.full_line", { list = table.concat(names, "  |  ") }), UNLOCK_Y + 32, SIZE.body, C.text,
            alpha)                      -- "|" = 얇은 세로 구분선 (ui/Draw)
    end
    self:_draw_footer(result, alpha)
end

-- 이번에 딴 도전과제 한 줄 · RP · 버튼 · 안내 · 모달 (무한 정산과 함께 쓴다)
function GameOverState:_draw_footer(result, alpha)
    local C, SIZE = UI.color, UI.font_size
    if result.endless ~= nil then
        self:_draw_rp(alpha)
    end
    local names = {}
    for _, id in ipairs(result.achievements_new or {}) do
        names[#names + 1] = I18n.t("achievements." .. id .. ".name")
    end
    if #names > 0 then
        local line = I18n.t("steam.unlocked_line", { names = table.concat(names, "  |  ") })
        Draw.centered_text(line, ACHIEVEMENT_Y, Draw.fit_size(line, 900, { SIZE.body, SIZE.small, SIZE.tiny }), C.gold, alpha)
    end
    self._meta_button:draw()
    if self._endless_button ~= nil then
        self._endless_button:draw()
    end
    Draw.centered_text(I18n.t(self._endless_button ~= nil and not self._demo_done and "gameover.hint_endless" or "gameover.hint"), HINT_Y, SIZE.small,
        C.text_dim, alpha)
    if self._modal ~= nil then
        self._modal:draw()
    end
end

function GameOverState:mousemoved(x, y)
    self._pointer.x, self._pointer.y = x, y
end

function GameOverState:mousepressed(x, y, button)
    self._pointer.x, self._pointer.y = x, y
    if not Input.is_mouse_action(button, "confirm") then
        return
    end
    if self._modal ~= nil then
        self._modal:mousepressed(x, y)
    elseif self._meta_button:contains(x, y) then
        self._meta_button:press()
    elseif self._endless_button ~= nil and self._endless_button:contains(x, y) then
        self._endless_button:press()
    else
        StateManager.switch("TitleState", { menu = true })
    end
end

function GameOverState:keypressed(key)
    if self._modal ~= nil then
        self._modal:keypressed(key)
    elseif key == "e" and self._endless_button ~= nil and not self._demo_done then
        self._endless_button:press()
    elseif Input.is_action(key, "retry") and self._result.seed ~= nil then
        StateManager.switch("RunState", { seed = self._result.seed, difficulty = self._result.difficulty, name = self._result.name,
            progressive = self._result.progressive })
    elseif Input.is_action(key, "confirm") or Input.is_action(key, "back") then
        StateManager.switch("TitleState", { menu = true })
    end
end

return GameOverState

-- ui/DawnSummary.lua
-- 새벽 방어 정산 결과창 (RunState 소유). 밤 웨이브를 다 소탕하면(Combat:time_to_dawn ~= nil) 셔터를 내리기 전에 띄운다:
--   "N일차 밤 방어 성공" · 처치 수 · 처치 보상 골드 · 과부하 보너스 골드 · 방벽 무피해 보너스(Workshop:dawn_bonus) · 획득 연마석 · 총합.
-- 열려 있는 동안 전투는 멈춘다(is_blocking). 넘기기는 [다음 날로] 버튼 · Space 뿐 — 창 바깥 · 배경 클릭은 아무 일도 하지 않는다.
-- [다음 날로] 위 [피해 그래프](막대 아이콘) = 그 밤의 분석판(ui/NightSummaryView — 요약 카드 · 순위 · 막대 · 피해 · 점유율 · 처치,
-- systems/CombatMeter)을 정산 위에 펼친다(다시 누르거나 Esc = 닫기, 열린 채 Space · [다음 날로]도 그대로 넘긴다). 넘기면 → 무피해 보너스 지급 → 상단 HUD 의
-- 골드·연마석이 밤이 시작될 때 값에서 지금 값까지 빠르게 카운트업(반짝임 + coin_tally) → 남은 고요한 시간을 건너뛰고(skip_to_dawn)
-- dawn_candle 셔터 → 다음 날(또는 길드 상점). 화면이 없는 시뮬레이션은 DayCycle 이 보너스를 바로 지급한다.
-- 개발 도구용 set_auto_confirm(초): 열린 뒤 그 시간이 지나면 저절로 확인 (스모크 테스트가 무한 대기하지 않게).

local Class = require("lib.classic")
local EventBus = require("core.EventBus")
local I18n = require("systems.I18n")
local Audio = require("systems.Audio")
local Draw = require("ui.Draw")
local Frame = require("ui.Frame")
local Lettering = require("ui.Lettering")
local CalendarText = require("ui.CalendarText")
local ItemRenderer = require("ui.ItemRenderer")
local NightSummaryView = require("ui.NightSummaryView")
local SeasonBadge = require("ui.SeasonBadge")
local Button = require("ui.Button")
local TransitionManager = require("ui.TransitionManager")
local UiSheen = require("ui.UiSheen")
local Input = require("core.Input")
local LAYOUT = require("data.layout")
local UI = require("data.ui")

local DawnSummary = Class:extend()

local C = UI.color
local P = LAYOUT.dawn_summary
local LG = love.graphics
local TALLY_TIME = 1.1
local CHAIN = UI.chain
local ROW_H = 34
local SEASON_OFFSET = 24

local _auto = nil

function DawnSummary.set_auto_confirm(seconds)
    _auto = seconds
end

function DawnSummary.button_rect()
    return { x = P.x + (P.w - P.button_w) / 2, y = P.y + P.h - P.button_h - 20, w = P.button_w, h = P.button_h }
end

-- [다음 날로] 바로 위 [피해 그래프] 버튼
function DawnSummary.graph_rect()
    local next_day = DawnSummary.button_rect()
    return { x = P.x + (P.w - P.graph_w) / 2, y = next_day.y - P.graph_gap - P.graph_h, w = P.graph_w, h = P.graph_h }
end

function DawnSummary:new(workshop, hud)
    self._workshop, self._hud = workshop, hud
    self.state = "idle"             -- idle → open → tally → done → (셔터) → idle
    self._time = 0
    self:_reset()
    self._button = Button(DawnSummary.button_rect(), function() return I18n.t("dawn.next_day") end, {
        style = "primary", emphasis = true, icon = "sun", key_hint = "Space", on_click = function() self:confirm() end,
    })
    self.graph_open = false
    self._graph = Button(DawnSummary.graph_rect(), function() return I18n.t(self.graph_open and "meter.back" or "meter.graph") end, {
        icon = "chart", text = "button_small", active = function() return self.graph_open end,
        on_click = function() self.graph_open = not self.graph_open end,
    })
    EventBus.subscribe("phase:night_started", function()
        self:_reset()
        self.state = "idle"
    end, { owner = self })
    EventBus.subscribe("combat:monster_killed", function(p)
        local stats = self._stats
        stats.kills, stats.kill_gold = stats.kills + 1, stats.kill_gold + p.gold
        self:_count_chain(p.combat ~= nil and p.combat.elapsed or 0)
        if p.combat ~= nil and p.combat.overclock then
            stats.overclock_gold = stats.overclock_gold + p.gold * (1 - 1 / workshop.overclock_rules.gold_mult)
        end
    end, { owner = self, priority = -150 })
    EventBus.subscribe("economy:stones_changed", function(p)
        if p.reason == "drop" and p.amount > 0 then
            self._stats.stones = self._stats.stones + p.amount
        end
    end, { owner = self, priority = -150 })
end

function DawnSummary:destroy()
    EventBus.unsubscribe_owner(self)
end

function DawnSummary:_reset()
    local w = self._workshop
    self._stats = { kills = 0, kill_gold = 0, overclock_gold = 0, stones = 0, gold0 = w.gold, stones0 = w.tempering_stones,
        damage = 0, chain = 0, recent = {} }
    self.graph_open = false
end

-- 연쇄 최고: 전투 시간 chain.window 초 안에 쓰러진 마리 수의 최대 (ui/ChainCounter 와 같은 규칙)
function DawnSummary:_count_chain(now)
    local stats = self._stats
    local recent = stats.recent
    recent[#recent + 1] = now
    while #recent > 0 and now - recent[1] > CHAIN.window do
        table.remove(recent, 1)
    end
    stats.chain = math.max(stats.chain, #recent)
end

-- 그 밤 피해를 가장 많이 준 유물과 피해량 (없으면 nil — 딜미터 systems/CombatMeter, 주인공 제외)
function DawnSummary:best_weapon()
    return self._workshop.meter:best_item()
end

function DawnSummary:is_blocking()
    return self.state == "open" or self.state == "tally"
end

-- 그 밤 정산 수치 (damage = 딜미터 합계 — 화상 포함, 넘친 피해 제외)
function DawnSummary:stats()
    self._stats.damage = self._workshop.meter.total
    return self._stats
end

function DawnSummary:_open()
    self.state, self._time = "open", 0
    self._bonus = self._workshop:dawn_bonus()
    self._hud:hold(self._stats.gold0, self._stats.stones0)       -- HUD 는 밤이 시작될 때 값에서 멈춰 있다가 카운트업
    EventBus.emit("dawn:summary_opened", { day = self._workshop.day, kills = self._stats.kills })
end

function DawnSummary:confirm()
    if self.state ~= "open" then
        return
    end
    self._workshop:claim_dawn_bonus()
    self.state, self._time = "tally", 0
    self._hud:count_to(TALLY_TIME)
    Audio.play("coin_tally")
    EventBus.emit("dawn:tallied", { day = self._workshop.day })
end

function DawnSummary:update(dt)
    local w = self._workshop
    if w.phase ~= "night" or w.result ~= nil then
        self.state = "idle"
        return
    end
    self._time = self._time + dt
    if self.state == "idle" and not TransitionManager.is_active() and w.combat:time_to_dawn() ~= nil then
        self:_open()
    elseif self.state == "open" then
        self._button:update(dt, self._pointer_x or 0, self._pointer_y or 0)
        self._graph:update(dt, self._pointer_x or 0, self._pointer_y or 0)
        if _auto ~= nil and self._time >= _auto then
            self:confirm()
        end
    elseif self.state == "tally" and self._time >= TALLY_TIME then
        self.state = "done"
        w.combat:skip_to_dawn()
        TransitionManager.start("dawn_candle", function() w.combat:release_dawn() end, {
            wait = function() return w.phase ~= "night" or w.result ~= nil end,
        })
    end
end

function DawnSummary:mousemoved(x, y)
    self._pointer_x, self._pointer_y = x, y
end

-- 열려 있으면 입력을 먹는다: [다음 날로] = 확인 · [피해 그래프] = 그래프 열고 닫기 · 그 밖의 클릭은 아무 일도 하지 않는다
function DawnSummary:mousepressed(x, y)
    if self.state ~= "open" then
        return self:is_blocking()
    end
    if self._graph:contains(x, y) then
        self._graph:press()
    elseif self._button:contains(x, y) then
        self._button:press()
    end
    return true
end

-- Space = 확인 (그래프가 열려 있어도) · Esc = 그래프 닫기
function DawnSummary:keypressed(key)
    if self.state == "open" then
        if key == "space" then
            self._button:press()
        elseif Input.is_action(key, "back") and self.graph_open then
            self.graph_open = false
        end
    end
    return self:is_blocking()
end

local function row(label, value, y, color, size, alpha, dx)
    local a = alpha or 1
    local ox = dx or 0
    Draw.label_text(label, P.x + 34 + ox, y, P.w - 68, "left", size or "button", C.text, a)
    Draw.label_text(value, P.x + 34 - ox, y, P.w - 68, "right", size or "button", color, a)
end

function DawnSummary:draw()
    if self.state ~= "open" and self.state ~= "tally" then
        return
    end
    local open_p = self.state == "open" and math.min(1, self._time / 0.20) or 1
    local pop = self.state == "open" and (0.93 + 0.07 * (1 - (1 - open_p) ^ 3 + 0.12 * math.sin(open_p * math.pi))) or 1
    local alpha = self.state == "tally" and math.max(0, 1 - self._time / TALLY_TIME) or open_p
    LG.setColor(0, 0, 0, 0.55 * alpha)
    LG.rectangle("fill", 0, LAYOUT.top_bar.h, LAYOUT.screen.w, LAYOUT.screen.h - LAYOUT.top_bar.h)   -- HUD 는 밝게 둔다
    LG.push()
    LG.translate(P.x + P.w / 2, P.y + P.h / 2)
    LG.scale(pop)
    LG.translate(-(P.x + P.w / 2), -(P.y + P.h / 2))
    Frame.panel(P.x, P.y, P.w, P.h, { style = "dark", texture = "stone", texture_alpha = 0.2, alpha = alpha })
    local s, w = self:stats(), self._workshop
    Lettering.draw(I18n.t("dawn.title", { date = CalendarText.date(w.day) }), P.x, P.y + 22, P.w, "center", "title", "gold", alpha)
    Draw.text(I18n.t("dawn.kills", { count = s.kills, progress = CalendarText.full(w), chain = s.chain,
        damage = math.floor(s.damage + 0.5) }), P.x, P.y + 62, P.w, "center", "label", C.text_dim, alpha)
    self:_draw_rows(s, w, alpha)
    if self.state == "open" then
        if self.graph_open then         -- 그 밤 유물 · 주인공별 피해 막대그래프 (정산 위에 펼친다)
            NightSummaryView.draw(w.meter, P.detail, { time = self._time,
                title = I18n.t("meter.detail_title", { date = CalendarText.date(w.day) }) })
        end
        self._graph:draw()
        self._button:draw()
        local blink = 0.45 + 0.35 * math.sin(self._time * 4)
        Draw.text(I18n.t("dawn.hint"), P.x, P.y + P.h + 8, P.w, "center", "label", C.text_dim, blink)
    end
    LG.pop()
end

-- 정산 줄: 계절 · 간섭 배지 · 최고 무기 · 처치 보상 · 과부하 · 무피해 · 연마석 · 총합 (순차 슬라이드 등장)
function DawnSummary:_draw_rows(s, w, alpha)
    local function reveal(index)
        if self.state ~= "open" then
            return alpha, 0
        end
        local k = math.max(0, math.min(1, (self._time - index * 0.035) / 0.14))
        return alpha * k, (1 - k) * -10
    end
    local y = P.y + 96
    local season, level = w:season(), w:interference()
    if season ~= nil then                -- 사계절 계약: 제목 아래 가운데 계절 배지, 정산 줄은 그만큼 내린다
        SeasonBadge.draw(season, P.x + (P.w - SeasonBadge.width(season)) / 2, P.y + 84, 20, alpha)
        y = y + SEASON_OFFSET
    elseif level ~= nil then             -- '스승의 흔적': 그 달의 포탈 간섭 배지
        SeasonBadge.draw_interference(level, P.x + (P.w - SeasonBadge.interference_width(level)) / 2, P.y + 84, 20, alpha, nil,
            self._time)
        y = y + SEASON_OFFSET
    end
    local a0, dx0 = reveal(0)
    local best, amount = self:best_weapon()          -- 최고 무기: 작은 그림 + "+N 이름 · 피해"
    if best ~= nil then
        ItemRenderer.draw(best, P.x + 50 + dx0, y + 12, 26, { time = self._time })
        local name = (best.level > 0 and ("+" .. best.level .. " ") or "") .. I18n.item_name(best)
        Draw.label_text(name, P.x + 70 + dx0, y, P.w - 104, "left", "button", C.text, a0)
        Draw.label_text(tostring(math.floor(amount + 0.5)), P.x + 34 - dx0, y, P.w - 68, "right", "button", C.overclock, a0)
    else
        row(I18n.t("dawn.best_weapon"), "—", y, C.text_dim, nil, a0, dx0)
    end
    y = y + ROW_H
    local base = math.floor(s.kill_gold - s.overclock_gold + 0.5)
    local overclock = math.floor(s.overclock_gold + 0.5)
    local a1, dx1 = reveal(1)
    row(I18n.t("dawn.kill_gold"), string.format("+%d G", base), y, C.gold, nil, a1, dx1)
    local a2, dx2 = reveal(2)
    row(I18n.t("dawn.overclock_gold"), string.format("+%d G", overclock), y + ROW_H, C.overclock, nil, a2, dx2)
    local a3, dx3 = reveal(3)
    if self._bonus > 0 then
        row(I18n.t("dawn.flawless"), string.format("+%d G", self._bonus), y + ROW_H * 2, C.good, nil, a3, dx3)
    else
        row(I18n.t("dawn.flawless_none", { damage = math.ceil(w.night_damage or 0) }), "—", y + ROW_H * 2, C.text_dim, nil, a3, dx3)
    end
    local a4, dx4 = reveal(4)
    row(I18n.t("dawn.stones"), string.format("+%d", s.stones), y + ROW_H * 3, C.stone, nil, a4, dx4)
    Draw.set_color(UI.color.accent, 0.5 * alpha)
    LG.setLineWidth(1)
    LG.line(P.x + 30, y + ROW_H * 4 - 6, P.x + P.w - 30, y + ROW_H * 4 - 6)
    local a5, dx5 = reveal(5)
    if a5 > 0.5 then
        UiSheen.draw(P.x + 28, y + ROW_H * 4 - 3, P.w - 56, 32, { corner = 6, band = 0.24, rim = 0.16, tint = C.gold, alpha = a5 })
    end
    row(I18n.t("dawn.total"), I18n.t("dawn.total_value", { gold = base + overclock + self._bonus, stones = s.stones }),
        y + ROW_H * 4, C.gold, "value_small", a5, dx5)
end

return DawnSummary

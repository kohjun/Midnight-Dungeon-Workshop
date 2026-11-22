-- states/PortalBattleState.lua
-- '스승의 흔적' 포탈 원정 결투 화면 (RunState 위에 push — 규칙 systems/PortalCombat · PortalExpedition, 그림 ui/PortalArenaView ·
-- PortalHudView · FeedbackPortal). params: { workshop (portal 이 있는 공방), snapshot (원정 직전 저장), actions = { to_title, restart } }
--   조작: WASD / 방향키 8방향 이동 · Space 구르기 · 좌클릭 / J 공격 · 우클릭 / Shift 방어(누르고 있기) · Q / E / R 스킬 · ESC 일시정지
--         (키 · 버튼 상태는 콜백으로 받은 값만 쓴다 — 스모크 테스트가 주입한 입력도 같은 길을 탄다)
--   진행: 등장 배너(정지) → 결투(1/60초 이하 조각으로 진행 · 타격 히트스톱) → 결과 창 → [클릭 / Space]
--         승리 = dawn_candle 셔터 뒤 공방으로 (그 사이 PortalExpedition.finish 가 새벽 정산 · 다음 날 · 최종 결전이면 엔딩을 정했다) /
--         패배 = 바로 공방으로 (RunState 가 패배 배너 → 결과 화면)
--   저장: 들어오는 순간 원정 직전(영업 마감 전) 스냅숏을 저장 — 결투 중 강제 종료해도 [이어하기]가 그 낮으로 돌아간다.
--         정찰 원정을 이기면 다음 날 아침 상태로 다시 저장한다. 시스템 메뉴 [타이틀로 돌아가기]도 원정 직전으로 저장한다.

local Class = require("lib.classic")
local StateManager = require("core.StateManager")
local Input = require("core.Input")
local Viewport = require("core.Viewport")
local Audio = require("systems.Audio")
local I18n = require("systems.I18n")
local RunSave = require("systems.RunSave")
local PortalExpedition = require("systems.PortalExpedition")
local Draw = require("ui.Draw")
local Effects = require("ui.Effects")
local Lettering = require("ui.Lettering")
local PauseModal = require("ui.PauseModal")
local TransitionManager = require("ui.TransitionManager")
local SpriteBank = require("ui.SpriteBank")
local PortalArenaView = require("ui.PortalArenaView")
local PortalHudView = require("ui.PortalHudView")
local FeedbackPortal = require("ui.FeedbackPortal")
local LAYOUT = require("data.layout")
local UI = require("data.ui")

local PortalBattleState = Class:extend()

local C = UI.color
local SIZE = UI.font_size
local SUBSTEP = 1 / 60
local MAX_FRAME = 0.1
local HITSTOP_GAP = 0.12
local CONFIRM_DELAY = 0.7
local BUFFER = 0.35             -- 구르기 · 스킬 입력 버퍼: 구르는 중이나 휘두르는 중에 누른 키도 이 시간 안에 할 수 있게 되면 나간다
local TAPS = { portal_roll = "roll", portal_q = "q", portal_e = "e", portal_r = "r" }
local MOUSE = { portal_attack = true, portal_block = true }      -- 마우스 버튼이 바인딩된 동작 (data/controls.lua 의 mouse)
local CONTROLS = { "portal_up", "portal_down", "portal_left", "portal_right", "portal_attack", "portal_block",
    "portal_roll", "portal_q", "portal_e", "portal_r" }

function PortalBattleState:enter(params)
    params = params or {}
    Audio.init()
    self._workshop = params.workshop
    assert(self._workshop ~= nil and self._workshop.portal ~= nil, "PortalBattleState: no portal duel to show")
    self._combat = self._workshop.portal
    self._actions = params.actions or {}
    if params.snapshot ~= nil then
        RunSave.write(params.snapshot)          -- 강제 종료 대비: 원정 직전(영업 마감 전) 낮
    end
    self._fx = Effects()
    self._arena = PortalArenaView()
    self._hud = PortalHudView(self._combat, self._workshop)
    self._feedback = FeedbackPortal(self._fx, self._hud, self._arena, function(seconds) self:_request_hitstop(seconds) end)
    local x, y = Viewport.mouse_position()
    self._pointer = { x = x, y = y }
    self._keys, self._buttons, self._taps = {}, {}, {}
    self._time, self._hitstop, self._hitstop_gap = 0, 0, 0
    self._menu, self._result = nil, nil
    Audio.set_scene("night")
    Audio.set_intensity(self._combat.expedition.final and 2 or 1)
    Audio.play(self._combat.expedition.final and "master_toll" or "midboss_horn")
end

function PortalBattleState:exit()
    self._feedback:destroy()
    Audio.set_intensity(0)
end

-- 개발 도구(스모크 테스트)용
for name, field in pairs({ get_combat = "_combat", get_hud = "_hud", get_arena = "_arena", get_result = "_result", get_menu = "_menu" }) do
    PortalBattleState[name] = function(self) return self[field] end
end

function PortalBattleState:_request_hitstop(seconds)
    if self._hitstop_gap <= 0 then
        self._hitstop, self._hitstop_gap = math.max(self._hitstop, seconds), HITSTOP_GAP
    end
end

-- 그 동작의 키나 버튼이 눌려 있는가 (콜백으로 받은 상태)
function PortalBattleState:_down(action)
    for key in pairs(self._keys) do
        if Input.is_action(key, action) then
            return true
        end
    end
    for button in pairs(MOUSE[action] and self._buttons or {}) do
        if Input.is_mouse_action(button, action) then
            return true
        end
    end
    return false
end

function PortalBattleState:_intent()
    local function axis(minus, plus)
        return (self:_down(plus) and 1 or 0) - (self:_down(minus) and 1 or 0)
    end
    local taps = self._taps
    return {
        move_x = axis("portal_left", "portal_right"), move_y = axis("portal_up", "portal_down"),
        attack = self:_down("portal_attack") or taps.attack ~= nil, block = self:_down("portal_block"),
        roll = taps.roll ~= nil, skill = (taps.q and "q") or (taps.e and "e") or (taps.r and "r") or nil,
    }
end

-- 입력 버퍼: 실제로 나간 동작(쿨타임이 돈다)과 시간이 지난 입력은 지운다
function PortalBattleState:_spend_taps(step)
    local combat, taps = self._combat, self._taps
    taps.attack = nil
    for name, left in pairs(taps) do
        local done = (name == "roll" and combat.hero.roll_cd > 0) or (combat.skills.cooldowns[name] or 0) > 0
        taps[name] = (not done and left - step > 0) and left - step or nil
    end
end

function PortalBattleState:_step(dt)
    local remaining = math.min(dt, MAX_FRAME)
    while remaining > 1e-6 and self._combat.outcome == nil do
        local step = math.min(SUBSTEP, remaining)
        self._combat:update(step, self:_intent())
        self:_spend_taps(step)
        remaining = remaining - step
    end
end

function PortalBattleState:_settle()
    local workshop, combat = self._workshop, self._combat
    local trace = workshop.master_trace
    local rewards = PortalExpedition.finish(workshop)
    self._result = { outcome = combat.outcome, rewards = rewards, final = combat.expedition.final == true, timer = 0,
        lit = trace.final_lit or 0, time = combat.time, hp = combat.hero.hp / combat.hero.max_hp, boss = combat.expedition.boss }
    if combat.outcome == "won" and workshop.result == nil then
        RunSave.write(RunSave.snapshot(workshop))     -- 정찰 원정 승리: 다음 날 아침(또는 길드 상점) 상태로 저장
    end
    Audio.play(combat.outcome == "won" and "forge_overclock_ok" or "forge_shatter")
end

function PortalBattleState:update(dt)
    self._time = self._time + dt
    Audio.update(dt)
    self._fx:update(dt)
    self._hud:update(dt, self._pointer)
    SpriteBank.update(dt)
    if self._menu ~= nil then
        self._menu:update(dt, self._pointer.x, self._pointer.y)
        if self._menu.closed then
            self._menu = nil
        end
        return
    end
    if self._result == nil then
        self._hitstop_gap = math.max(0, self._hitstop_gap - dt)
        if self._hitstop > 0 then
            self._hitstop = math.max(0, self._hitstop - dt)
        else
            self:_step(dt)
        end
        if self._combat.outcome ~= nil then
            self:_settle()
        end
    else
        self._result.timer = self._result.timer + dt
    end
    self._arena:update(dt, self._combat)
end

function PortalBattleState:_confirm()
    local result = self._result
    if result == nil or result.timer < CONFIRM_DELAY or TransitionManager.is_active() then
        return
    end
    if result.outcome == "won" and self._workshop.result == nil then
        TransitionManager.start("dawn_candle", function() StateManager.pop() end)
    else
        StateManager.pop()
    end
end

function PortalBattleState:_draw_result()
    local result, box = self._result, LAYOUT.portal.result
    local alpha = math.min(1, result.timer * 2)
    Draw.set_color({ 0, 0, 0 }, 0.5 * alpha)
    love.graphics.rectangle("fill", 0, 0, LAYOUT.screen.w, LAYOUT.screen.h)
    Draw.panel(box.x, box.y, box.w, box.h, { 0.06, 0.04, 0.08 }, { 0.62, 0.46, 0.82 }, 10, 0.95 * alpha)
    local won = result.outcome == "won"
    local title = I18n.t(won and (result.final and "portal.result.final_won" or "portal.result.won") or "portal.result.lost")
    Lettering.draw(title, box.x, box.y + 22, box.w, "center", "headline", won and "gold" or "blood", alpha)
    local lines = { I18n.t("portal.result.time", { seconds = math.floor(result.time + 0.5), hp = math.floor(result.hp * 100 + 0.5) }) }
    local rewards = result.rewards
    if not won then
        lines[#lines + 1] = I18n.t("portal.result.lost_text")
    elseif result.final then
        lines[#lines + 1] = I18n.t(result.lit >= 4 and "portal.result.sealed" or "portal.result.unsealed", { lit = result.lit })
    else
        lines[#lines + 1] = rewards.journal and I18n.t("portal.result.journal", { index = rewards.journal }) or I18n.t("portal.result.journal_none")
        lines[#lines + 1] = I18n.t("portal.result.stones", { amount = rewards.stones or 0 })
        lines[#lines + 1] = I18n.t("portal.result.gold", { amount = rewards.gold or 0 })
    end
    for i, text in ipairs(lines) do
        Draw.text(text, box.x + 24, box.y + 92 + (i - 1) * 32, box.w - 48, "center", SIZE.body, i == 1 and C.text_dim or C.text, alpha)
    end
    if result.timer >= CONFIRM_DELAY then
        Draw.text(I18n.t("portal.result.confirm"), box.x, box.y + box.h - 40, box.w, "center", SIZE.small, C.accent,
            0.55 + 0.4 * math.sin(self._time * 4))
    end
end

function PortalBattleState:draw()
    self._fx:push_shake()
    self._arena:draw(self._combat, self._workshop, self._time)
    self._fx:draw()
    self._fx:pop_shake()
    self._hud:draw(self._time)
    self._fx:draw_flash()
    if self._result ~= nil then
        self:_draw_result()
    end
    if self._menu ~= nil then
        self._menu:draw()
    end
end

function PortalBattleState:_open_menu()
    local actions = self._actions
    self._keys, self._buttons, self._taps = {}, {}, {}
    self._menu = PauseModal.open({
        resume = function() end,
        restart = function() if actions.restart then actions.restart() end end,
        to_title = function() if actions.to_title then actions.to_title() end end,
    })
end

function PortalBattleState:keypressed(key)
    if self._menu ~= nil then
        self._menu:keypressed(key)
        return
    end
    if self._result ~= nil then
        if Input.is_action(key, "confirm") then
            self:_confirm()
        end
        return
    end
    if Input.is_action(key, "back") then
        return self:_open_menu()
    end
    self._keys[key] = true
    for _, action in ipairs(CONTROLS) do
        if TAPS[action] ~= nil and Input.is_action(key, action) then
            self._taps[TAPS[action]] = BUFFER
        end
    end
end

function PortalBattleState:keyreleased(key)
    self._keys[key] = nil
end

function PortalBattleState:mousemoved(x, y)
    self._pointer.x, self._pointer.y = x, y
end

function PortalBattleState:mousepressed(x, y, button)
    self._pointer.x, self._pointer.y = x, y
    if self._menu ~= nil then
        self._menu:mousepressed(x, y)
        return
    end
    if self._result ~= nil then
        if Input.is_mouse_action(button, "confirm") then
            self:_confirm()
        end
        return
    end
    self._buttons[button] = true
    if Input.is_mouse_action(button, "portal_attack") then
        self._taps.attack = BUFFER
    end
end

function PortalBattleState:mousereleased(x, y, button)
    self._pointer.x, self._pointer.y = x, y
    self._buttons[button] = nil
end

return PortalBattleState

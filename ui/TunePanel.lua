-- ui/TunePanel.lua
-- 개발용 --tune 패널 (tools/DevTune 이 StateManager 개발 도구 층으로 건다 — 배포 빌드에는 이 파일들이 없다).
-- 사람이 손맛 · 효과음 · UI 스킨 값을 게임을 켠 채로 바꾸고 고른다 (AI 가 반복 조정하지 않는다 — CLAUDE.md 마감 원칙).
--   F9 또는 오른쪽 위 [TUNE] = 반투명 패널 켜기 · 끄기. 탭 [손맛] [효과음] [UI] [후처리] (ui/TunePanelFeel · Sfx · Skin · PostFx)
--   패널은 화면 후처리(ui/PostFx) 바깥에서 그린다 (core/StateManager 의 개발 도구 층)
--   슬라이더를 끌면 그 값이 data 표에 바로 들어간다 (systems/TuneOverrides — 다음 재생 · 다음 타격부터 반영)
--   [현재 값 저장] = 기본값과 다른 항목만 host.save(목록) → data/tune_overrides.lua · [초기화] = 전부 기본값
-- 패널이 켜져 있으면 패널 위의 마우스 입력은 게임에 가지 않는다 (밖은 그대로 — 켠 채로 플레이하며 조절).
--   TunePanel(host) — host = { save = function(list) → 성공 여부, 경로 }

local Class = require("lib.classic")
local Audio = require("systems.Audio")
local AudioBank = require("systems.AudioBank")
local I18n = require("systems.I18n")
local TuneOverrides = require("systems.TuneOverrides")
local Draw = require("ui.Draw")
local UiSkin = require("ui.UiSkin")
local VfxSprites = require("ui.VfxSprites")
local W = require("ui.TunePanelWidgets")
local Feel = require("ui.TunePanelFeel")
local Sfx = require("ui.TunePanelSfx")
local Skin = require("ui.TunePanelSkin")
local Demos = require("ui.TunePanelDemos")
local PostFxTab = require("ui.TunePanelPostFx")
local UI = require("data.ui")
local SKIN = require("data.ui_skin")

local TunePanel = Class:extend()

local C = UI.color
local PANEL = W.rect(846, 64, 426, 646)
local TAG = W.rect(1192, 2, 84, 20)
local TABS = { "feel", "sfx", "ui", "postfx" }
local BODY = { feel = Feel, sfx = Sfx, ui = Skin, postfx = PostFxTab }
local TOGGLE_KEY = "f9"
local TOAST_TIME = 2.2
TunePanel.PANEL, TunePanel.TAG, TunePanel.TABS = PANEL, TAG, TABS

function TunePanel:new(host)
    self._host = host or {}
    self.visible, self.tab = false, "feel"
    self.px, self.py = -1, -1
    self.sound, self.slot, self.sfx_scroll, self.feel_scroll = nil, SKIN.order[1], 0, 0
    self._drag, self._toast, self._timers = nil, nil, {}
end

function TunePanel.tab_rect(i)
    return W.rect(PANEL.x + 12 + (i - 1) * 100, PANEL.y + 34, 96, 24)
end

function TunePanel.body_rect()
    return W.rect(PANEL.x + 12, PANEL.y + 68, PANEL.w - 24, PANEL.h - 68 - 48)
end

function TunePanel.save_rect()
    return W.rect(PANEL.x + 12, PANEL.y + PANEL.h - 38, 150, 28)
end

function TunePanel.reset_rect()
    return W.rect(PANEL.x + 170, PANEL.y + PANEL.h - 38, 96, 28)
end

function TunePanel.close_rect()
    return W.rect(PANEL.x + PANEL.w - 30, PANEL.y + 6, 22, 22)
end

-- 공용 동작 (탭 모듈이 부른다) ------------------------------------------------------------------------------------------
function TunePanel:toast(text)
    self._toast = { text = text, t = TOAST_TIME }
end

function TunePanel:after(delay, fn)
    self._timers[#self._timers + 1] = { t = delay, fn = fn }
end

function TunePanel:demo(id)
    self:toast(Demos.run(self, id))
end

function TunePanel:dragging(path)
    return self._drag ~= nil and self._drag.path == path
end

function TunePanel:start_drag(path, rect, spec, x, on_release)
    self._drag = { path = path, rect = rect, spec = spec, on_release = on_release }
    TuneOverrides.set(path, W.slider_value(rect, x, spec))
end

function TunePanel:open_folder(subpath)
    local ok = self._host.open_folder ~= nil and self._host.open_folder(subpath)
    self:toast(ok and I18n.t("tune.folder_opened", { path = subpath }) or subpath)
    return ok
end

function TunePanel:toggle()
    self.visible = not self.visible
    self._drag = nil
end

function TunePanel:save()
    local list = TuneOverrides.changed()
    local ok = self._host.save ~= nil and self._host.save(list)
    if ok then
        self:toast(#list > 0 and I18n.t("tune.saved", { count = #list }) or I18n.t("tune.saved_none"))
    else
        self:toast(I18n.t("tune.save_failed"))
    end
    return ok
end

-- 효과음 시안 → assets/sfx_custom/<name>.wav (host.apply_sound) · 교체 파일 지우기 (host.clear_sound), 그 뒤 Audio.reload()
function TunePanel:apply_sound(name, draft)
    local ok = self._host.apply_sound ~= nil and self._host.apply_sound(name, draft)
    if ok then
        require("systems.Audio").reload()
        self.sfx_draft = nil
    end
    self:toast(ok and I18n.t("tune.sfx.applied", { name = name, id = draft:upper() }) or I18n.t("tune.save_failed"))
    return ok
end

function TunePanel:clear_sound(name)
    local ok = self._host.clear_sound ~= nil and self._host.clear_sound(name)
    if ok then
        require("systems.Audio").reload()
    end
    self:toast(ok and I18n.t("tune.sfx.cleared", { name = name }) or I18n.t("tune.save_failed"))
    return ok
end

function TunePanel:reset()
    TuneOverrides.reset()
    self:toast(I18n.t("tune.reset_done"))
end

-- 개발 도구 층 ---------------------------------------------------------------------------------------------------------
function TunePanel:update(dt)
    for i = #self._timers, 1, -1 do
        local timer = self._timers[i]
        timer.t = timer.t - dt
        if timer.t <= 0 then
            table.remove(self._timers, i)
            timer.fn()
        end
    end
    if self._toast ~= nil then
        self._toast.t = self._toast.t - dt
        if self._toast.t <= 0 then
            self._toast = nil
        end
    end
end

local function count_found(list)
    local n = 0
    for _, item in ipairs(list) do
        n = n + (item.found and 1 or 0)
    end
    return n, #list
end

function TunePanel:draw()
    W.button(TAG, I18n.t("tune.button"), { active = self.visible, hot = W.inside(TAG, self.px, self.py) })
    if self.visible then
        W.frame(PANEL)
        Draw.text(I18n.t("tune.title"), PANEL.x + 14, PANEL.y + 8, 72, "left", W.HEAD, C.gold)
        local sk_n, sk_t = count_found(UiSkin.status())
        local vx_n, vx_t = count_found(VfxSprites.status())
        local sfx_n = #(Audio.stats().custom or {})
        local live = UiSkin.enabled() and VfxSprites.enabled() and AudioBank.custom_enabled()
        Draw.text(I18n.t("tune.status_bar", { skin = sk_n, skin_total = sk_t, vfx = vx_n, vfx_total = vx_t, sfx = sfx_n }),
            PANEL.x + 86, PANEL.y + 9, PANEL.w - 122, "right", W.SMALL, live and C.good or W.CHANGED)
        W.button(TunePanel.close_rect(), "X", { hot = W.inside(TunePanel.close_rect(), self.px, self.py) })
        for i, id in ipairs(TABS) do
            local rect = TunePanel.tab_rect(i)
            W.button(rect, I18n.t("tune.tabs." .. id), { active = self.tab == id, hot = W.inside(rect, self.px, self.py) })
        end
        BODY[self.tab].draw(self, TunePanel.body_rect())
        local changed = #TuneOverrides.changed()
        W.button(TunePanel.save_rect(), I18n.t("tune.save"), { active = changed > 0, dim = changed == 0,
            hot = W.inside(TunePanel.save_rect(), self.px, self.py) })
        W.button(TunePanel.reset_rect(), I18n.t("tune.reset"), { dim = changed == 0,
            hot = W.inside(TunePanel.reset_rect(), self.px, self.py) })
        Draw.text(changed > 0 and I18n.t("tune.changed", { count = changed }) or I18n.t("tune.auto_live"),
            PANEL.x + 270, PANEL.y + PANEL.h - 32, PANEL.w - 284, "right", W.SMALL, changed > 0 and W.CHANGED or C.good)
    end
    if self._toast ~= nil then
        local rect = W.rect(PANEL.x - 320 + (self.visible and 0 or PANEL.w), PANEL.y + PANEL.h - 38, 310, 28)
        W.frame(rect, 0.94 * math.min(1, self._toast.t / 0.3))
        Draw.text_in_rect(self._toast.text, rect, W.SMALL, C.text, math.min(1, self._toast.t / 0.3))
    end
end

function TunePanel:_press(x, y, button)
    if W.inside(TAG, x, y) then
        self:toggle()
        return true
    end
    if not self.visible or not W.inside(PANEL, x, y) then
        return false
    end
    if button ~= 1 then
        return true
    end
    if W.inside(TunePanel.close_rect(), x, y) then
        self:toggle()
    elseif W.inside(TunePanel.save_rect(), x, y) then
        self:save()
    elseif W.inside(TunePanel.reset_rect(), x, y) then
        self:reset()
    else
        for i, id in ipairs(TABS) do
            if W.inside(TunePanel.tab_rect(i), x, y) then
                self.tab, self._drag = id, nil
                return true
            end
        end
        BODY[self.tab].press(self, TunePanel.body_rect(), x, y)
    end
    return true
end

-- StateManager 개발 도구 층 입력: true 면 게임에 넘기지 않는다
function TunePanel:input(callback, a, b, c)
    if callback == "keypressed" and a == TOGGLE_KEY then
        self:toggle()
        return true
    elseif callback == "mousemoved" then
        self.px, self.py = a, b
        if self._drag ~= nil then
            TuneOverrides.set(self._drag.path, W.slider_value(self._drag.rect, a, self._drag.spec))
            return true
        end
    elseif callback == "mousepressed" then
        self.px, self.py = a, b
        self._held = self:_press(a, b, c)          -- 패널이 먹은 누르기는 떼기도 먹는다
        return self._held
    elseif callback == "mousereleased" and (self._drag ~= nil or self._held) then
        local done = self._drag and self._drag.on_release
        self._drag, self._held = nil, false
        if done ~= nil then
            done()
        end
        return true
    elseif callback == "wheelmoved" and self.visible and (self.tab == "feel" or self.tab == "sfx") and W.inside(PANEL, self.px, self.py) then
        local key = self.tab == "sfx" and "sfx_scroll" or "feel_scroll"
        local limit = (self.tab == "sfx" and Sfx or Feel).max_scroll(TunePanel.body_rect())
        self[key] = math.max(0, math.min(limit, self[key] - b * 38))
        return true
    end
    return false
end

-- StateManager.set_dev_layer 에 넘길 표
function TunePanel:layer()
    return {
        update = function(dt) self:update(dt) end,
        draw = function() self:draw() end,
        input = function(callback, ...) return self:input(callback, ...) end,
    }
end

return TunePanel

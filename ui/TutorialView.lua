-- ui/TutorialView.lua
-- 튜토리얼 화면: 스포트라이트 암막(ui/Spotlight — 설명 대상만 뚫고 나머지는 반투명 검정, 황금빛 맥동 테두리) +
-- 화면 가운데 안내 카드 — 머리줄(튜토리얼 N / 18 · 진행 막대 · 단계 제목) / 본문(의미 단위 줄바꿈, 조작 키는 황금 · 행동 목표는
-- 밝은 양피지 색 — ui/RichText 의 ^키^ · `목표` 표식) / 아랫줄([다음] · [건너뛰기], 직접 해 보는 단계는 그 안내 문구).
-- 카드는 화면 정중앙이 기본이고 강조 영역과 겹치면 가운데 위 · 아래 · 오른쪽 · 왼쪽 후보로 옮긴다 (LAYOUT.tutorial_banners).
-- 대상 클릭은 막지 않는다 (띠의 버튼만 입력을 먹는다). 단계 판정은 systems/Tutorial — 여기서는 current_step() 을 읽어 그리기만 한다.

local Class = require("lib.classic")
local Tween = require("lib.tween")
local EventBus = require("core.EventBus")
local I18n = require("systems.I18n")
local Button = require("ui.Button")
local Slots = require("ui.Slots")
local Draw = require("ui.Draw")
local Spotlight = require("ui.Spotlight")
local RichText = require("ui.RichText")
local LaneHero = require("ui.LaneHero")
local LaneRangeMarker = require("ui.LaneRangeMarker")
local DawnBar = require("ui.DawnBar")
local LAYOUT = require("data.layout")
local UI = require("data.ui")

local TutorialView = Class:extend()

local C = UI.color
local SIZE = UI.font_size
local PAD = 6                   -- 스포트라이트 여백 (대상 사각형 바깥으로)
local BODY_SIZES = { 16, 15, SIZE.small, SIZE.tiny, 12 }       -- 본문: 카드에 들어가는 가장 큰 크기
local TITLE_FONT = { role = "display", size = 22 }
local COLORS = { text = { 0.88, 0.84, 0.76 }, key = C.gold, goal = { 1.0, 0.95, 0.80 } }    -- 본문 · 조작 키 · 행동 목표
local BANNERS = LAYOUT.tutorial_banners
local NIGHT = LAYOUT.night
-- 강조 대상 → 사각형 (버튼·슬롯 외의 영역 — 표 = 고정 자리, 함수 = 그 밤의 자리를 workshop 으로 잰다)
local AREAS = {
    workbench = LAYOUT.day.workbench, storage = LAYOUT.day.storage_section, counter = LAYOUT.day.customer_card,
    tag = LAYOUT.day.appraisal_tag, furnace = LAYOUT.day.furnace_section, intel = LAYOUT.day.wave_intel,
    lever = NIGHT.lever_panel, lane = NIGHT.lane, dawn = LAYOUT.dawn_summary,
    range = function(workshop)              -- 사거리 한계선: 몬스터가 걷는 돌길 띠를 세로로 가로지르는 금빛 점선
        return { x = LaneRangeMarker.x(workshop) - 14, y = NIGHT.field.y, w = 28, h = NIGHT.field.h }
    end,
    hero = function(workshop)               -- 레인의 주인공 (발바닥 기준 위로 키만큼)
        local x, ground, height = LaneHero.anchor(workshop)
        return { x = x - 42, y = ground - height, w = 84, h = height + 6 }
    end,
    dawn_bar = function()
        local x, y, w, h = DawnBar.rect()
        return { x = x - 26, y = y - 4, w = w + 52, h = h + 22 }   -- 양 끝 달 · 해 아이콘과 아래 줄 글자까지
    end,
}

function TutorialView:new(workshop)
    self._workshop = workshop
    self._anim = { pop = 1 }
    self._tweens = Tween.Group()
    self._skip = Button({ x = 0, y = 0, w = 1, h = 1 }, function() return I18n.t("tutorial.skip") end,
        { on_click = function() workshop.tutorial:skip() end })
    -- 안내 단계(info)에서만 보이는 [다음]
    self._next = Button({ x = 0, y = 0, w = 1, h = 1 }, function() return I18n.t("tutorial.next") end, {
        style = "accent", on_click = function() workshop.tutorial:next() end,
        visible = function()
            local step = workshop.tutorial and workshop.tutorial:current_step()
            return step ~= nil and step.info == true
        end,
    })
    EventBus.subscribe("tutorial:step_changed", function()
        self._anim.pop = 1.12
        self._tweens:clear()
        self._tweens:to(self._anim, 0.35, { pop = 1 }):ease("out_back")
    end, { owner = self })
end

function TutorialView:destroy()
    EventBus.unsubscribe_owner(self)
end

function TutorialView:is_visible()
    local tutorial = self._workshop.tutorial
    return tutorial ~= nil and tutorial:is_active()
end

-- "button:<id>" | "slot:<area>" | "area:<name>" | "hud:<card>" → x, y, w, h (여백 전)
function TutorialView.target_rect(target, input, workshop)
    local kind, name = target:match("^(%w+):([%w_]+)$")
    if kind == "button" then
        local rect = input:button(name).rect
        return rect.x, rect.y, rect.w, rect.h
    elseif kind == "slot" then
        return Slots.rect(name, 1)
    elseif kind == "area" and name == "grid" then
        return Slots.grid_bounds()
    elseif kind == "area" and AREAS[name] ~= nil then
        local r = AREAS[name]
        if type(r) == "function" then
            r = r(workshop)
        end
        return r.x, r.y, r.w, r.h
    elseif kind == "hud" and LAYOUT.hud[name] ~= nil then
        local r = LAYOUT.hud[name]
        return r.x, r.y, r.w, r.h
    end
    error("TutorialView: unknown highlight target '" .. tostring(target) .. "'")
end

-- 지금 보이는 강조 대상들의 스포트라이트 사각형 (여백 포함)
function TutorialView:spot_rects(input)
    local rects, step = {}, self:_step()
    for _, target in ipairs(step and step.highlight or {}) do
        local area = target:match("^slot:(.+)$") or (target == "area:grid" and "grid") or nil
        local button = target:match("^button:(.+)$")
        if (area == nil or Slots.is_visible(area)) and (button == nil or input:button(button):is_visible()) then
            local x, y, w, h = TutorialView.target_rect(target, input, self._workshop)
            rects[#rects + 1] = { x = x - PAD, y = y - PAD, w = w + PAD * 2, h = h + PAD * 2 }
        end
    end
    return rects
end

function TutorialView:_step()
    local tutorial = self._workshop.tutorial
    return tutorial and tutorial:current_step()
end

local function overlaps(a, b)
    return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end

-- 안내 카드 자리: 스포트라이트와 겹치지 않는 첫 후보 (모두 겹치면 첫 후보 = 화면 가운데)
function TutorialView:banner_rect()
    local list = Slots.mode() == "night" and BANNERS.night or BANNERS.day
    local rects = self._input and self:spot_rects(self._input) or {}
    for _, candidate in ipairs(list) do
        local free = true
        for _, r in ipairs(rects) do
            free = free and not overlaps(candidate, r)
        end
        if free then
            return candidate
        end
    end
    return list[1]
end

-- 안내 카드 아랫줄의 [건너뛰기] · [다음] 자리 (스모크 테스트도 같은 좌표를 쓴다) — [다음]이 오른쪽 끝, [건너뛰기]는 그 왼쪽
function TutorialView:next_rect()
    local banner = self:banner_rect()
    return { x = banner.x + banner.w - BANNERS.pad - BANNERS.skip_w,
        y = banner.y + banner.h - BANNERS.footer_h + (BANNERS.footer_h - BANNERS.button_h) / 2 - 2, w = BANNERS.skip_w,
        h = BANNERS.button_h }
end

function TutorialView:skip_rect()                    -- 직접 해 보는 단계([다음] 없음)에서는 [건너뛰기]가 오른쪽 끝
    local nxt = self:next_rect()
    local shift = self._next:is_visible() and nxt.w + 10 or 0
    return { x = nxt.x - shift, y = nxt.y, w = nxt.w, h = nxt.h }
end

-- 본문 칸 폭 · 높이 (스모크 테스트가 문구 맞춤을 검사한다)
function TutorialView.body_box(banner)
    return banner.w - BANNERS.pad * 2, banner.h - BANNERS.header_h - BANNERS.footer_h - 8
end
TutorialView.BODY_SIZES = BODY_SIZES

local function place(button, rect)
    button.rect.x, button.rect.y, button.rect.w, button.rect.h = rect.x, rect.y, rect.w, rect.h
end

function TutorialView:update(dt, pointer_x, pointer_y, input)
    self._tweens:update(dt)
    self._input = input
    place(self._skip, self:skip_rect())
    place(self._next, self:next_rect())
    if self:is_visible() then
        self._skip:update(dt, pointer_x, pointer_y)
        self._next:update(dt, pointer_x, pointer_y)
    end
end

-- 건너뛰기 버튼을 눌렀으면 true (입력 소비)
function TutorialView:mousepressed(x, y)
    if not self:is_visible() then
        return false
    end
    for _, button in ipairs({ self._skip, self._next }) do
        if button:contains(x, y) then
            button:press()
            return true
        end
    end
    return false
end

function TutorialView:_draw_banner(step, tutorial)
    local banner = self:banner_rect()
    local LG = love.graphics
    LG.push()
    LG.translate(banner.x + banner.w / 2, banner.y + banner.h / 2)
    LG.scale(self._anim.pop)
    local x, y, w, h = -banner.w / 2, -banner.h / 2, banner.w, banner.h
    LG.setColor(0, 0, 0, 0.45)                           -- 그림자 + 카드 + 위쪽 황금 띠
    LG.rectangle("fill", x + 4, y + 7, w, h, 14, 14)
    Draw.panel(x, y, w, h, { 0.05, 0.04, 0.07, 0.97 }, C.accent, 14)
    Draw.set_color(C.gold, 0.85)
    LG.rectangle("fill", x + 14, y + 3, w - 28, 3, 2, 2)
    local pad, index, total = BANNERS.pad, tutorial.index, tutorial:step_count()
    local label = I18n.t("tutorial.label") .. "  " .. string.format("%d / %d", index, total)
    Draw.text(label, x + pad, y + 12, w * 0.5, "left", SIZE.small, C.accent)
    local bar_w = 150                                    -- 진행 막대
    Draw.set_color({ 0.2, 0.18, 0.22 })
    LG.rectangle("fill", x + w - pad - bar_w, y + 19, bar_w, 6, 3, 3)
    Draw.set_color(C.gold)
    LG.rectangle("fill", x + w - pad - bar_w, y + 19, bar_w * index / total, 6, 3, 3)
    local title = I18n.t("tutorial.titles." .. step.id)
    Draw.text(title, x + pad, y + 30, w - pad * 2, "left", Draw.fit_size(title, w - pad * 2, { TITLE_FONT, "item_name" }), C.gold)
    Draw.set_color(C.accent, 0.3)
    LG.setLineWidth(1)
    LG.line(x + pad, y + BANNERS.header_h + 0.5, x + w - pad, y + BANNERS.header_h + 0.5)
    local text_w, text_h = TutorialView.body_box(banner)
    local hint = tutorial:hint_text(step)                -- "\n" 의미 단위 줄바꿈 · ^키^ 황금 · `목표` 밝은 양피지 (ui/RichText)
    local size = BODY_SIZES[#BODY_SIZES]
    for _, candidate in ipairs(BODY_SIZES) do
        if RichText.height(hint, candidate, text_w, BANNERS.line_height) <= text_h then
            size = candidate
            break
        end
    end
    local body_h = RichText.height(hint, size, text_w, BANNERS.line_height)
    RichText.draw(hint, x + pad, y + BANNERS.header_h + 8 + math.max(0, (text_h - body_h) / 2), text_w, size, COLORS,
        BANNERS.line_height)
    if not self._next:is_visible() then                  -- 직접 해 보는 단계: [다음] 대신 안내 문구
        local skip = self:skip_rect()
        local room = skip.x - banner.x - pad - 10
        local act = I18n.t("tutorial.act_hint")
        Draw.text(act, x + pad, skip.y - banner.y + y + 9, room, "left", Draw.fit_size(act, room, { SIZE.small, SIZE.tiny, 12 }),
            C.text_dim)
    end
    LG.pop()
    self._skip:draw()
    self._next:draw()
end

function TutorialView:draw(input, time)
    if not self:is_visible() then
        return
    end
    local tutorial = self._workshop.tutorial
    local step = tutorial:current_step()
    self._input = input
    Spotlight.draw(self:spot_rects(input), time, step.dim == false and 0 or Spotlight.DIM)
    self:_draw_banner(step, tutorial)
end

return TutorialView

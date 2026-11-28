-- ui/ToastStack.lua
-- 화면 가운데 알림 배너 (ui/Hud 의 토스트 목록을 그린다 — 수락 · 획득 · 납품 · 경고 같은 상호작용 결과와 알림).
--   게임 결의 배너: 굵은 먹선 + 어두운 철판(위 밝고 아래 어두운 그라데이션) + 위아래 황동 이중선 · 리벳, 오른쪽 끝은 리본처럼
--   제비꼬리 홈, 왼쪽 끝에는 종류별 메달(황동 테 + 안쪽 색 원판 — 좋음 = 초록 · 체크 / 경고 = 호박 · ! / 나쁨 = 핏빛 · ! /
--   정보 = 강철 푸른빛 · i)이 걸친다. 아랫단에 종류 색 띠. 큰 글자(20px → 칸에 맞게 16px 까지) 한 줄.
--   새로 뜰 때 톡 튀며 커지고(pop) 빛줄기가 왼쪽에서 오른쪽으로 한 번 훑는다, 사라질 때 흐려지며 살짝 떠오른다. 가장 새 알림이 맨 위.
--   자리: 화면 가로 가운데, 위쪽 가운데(TOP — 밤 레인 몬스터 길 위) — 모달 · 길드 창 위에도 보인다.
--   avoid(튜토리얼 안내 카드)와 겹치면 그 위로, 위에 자리가 없으면 아래로 옮긴다. 입력은 받지 않는다.

local Draw = require("ui.Draw")
local HudSymbols = require("ui.HudSymbols")
local UiSheen = require("ui.UiSheen")
local UI = require("data.ui")

local ToastStack = {}

local LG = love.graphics
local C = UI.color
local CENTER_X, TOP = 640, 196
local HEIGHT, GAP = 50, 10
local MEDAL = 26                 -- 메달 반지름 (배너 왼쪽 끝에 걸친다)
local NOTCH = 14                 -- 오른쪽 제비꼬리 홈 깊이
local TEXT_LEFT = MEDAL * 2 + 6  -- 글자 시작 (배너 왼쪽 끝에서)
local PAD_RIGHT = NOTCH + 18
local MAX_W = 820
local SIZES = { { role = "ui", size = 20 }, { role = "ui", size = 18 }, { role = "ui", size = 16 } }
local INK = { 0.04, 0.03, 0.025 }
local BRASS, BRASS_DARK = { 0.86, 0.68, 0.36 }, { 0.46, 0.32, 0.14 }
local IRON_TOP, IRON_BOTTOM = { 0.16, 0.13, 0.12 }, { 0.07, 0.055, 0.05 }
-- 종류별: 메달 원판 · 띠 색 · 글자 색 · 표식
local KINDS = {
    good = { disc = { 0.20, 0.46, 0.22 }, band = C.good, text = { 0.80, 0.96, 0.72 }, glyph = "check" },
    warn = { disc = { 0.78, 0.50, 0.12 }, band = C.accent, text = { 1.0, 0.86, 0.52 }, glyph = "!" },
    bad = { disc = { 0.62, 0.14, 0.12 }, band = C.danger, text = { 1.0, 0.70, 0.64 }, glyph = "!" },
    info = { disc = { 0.24, 0.36, 0.50 }, band = { 0.56, 0.70, 0.86 }, text = C.text, glyph = "i" },
}
local POP = 0.18                 -- 등장 톡 튀기 (초)
local SHINE = 0.55               -- 등장 빛줄기 (초)
local FADE = 0.4                 -- 사라지기 (초)

local function overlaps(a, y, h)
    return a ~= nil and y < a.y + a.h and a.y < y + h
end

-- 쌓인 알림의 맨 위 y (튜토리얼 카드를 피한다)
function ToastStack.top(count, avoid)
    local total = count * HEIGHT + math.max(0, count - 1) * GAP
    if not overlaps(avoid, TOP, total) then
        return TOP
    end
    local above = avoid.y - total - 12
    return above >= 66 and above or avoid.y + avoid.h + 12
end

-- 배너 윤곽 (원점 = 배너 가운데): 왼쪽은 메달이 덮는 곧은 끝 · 오른쪽은 제비꼬리 홈
local function outline(w, h, inset)
    local x0, x1, y0, y1 = -w / 2 + inset, w / 2 - inset, -h / 2 + inset, h / 2 - inset
    return { x0, y0, x1, y0, x1 - NOTCH + inset * 0.6, 0, x1, y1, x0, y1 }
end

local function fill_shape(points)
    local ok, triangles = pcall(love.math.triangulate, points)
    if not ok then
        LG.polygon("fill", points)
        return
    end
    for _, tri in ipairs(triangles) do
        LG.polygon("fill", tri)
    end
end

local function banner(w, h, kind, alpha, age)
    LG.setColor(0, 0, 0, 0.45 * alpha)                         -- 그림자
    LG.push()
    LG.translate(3, 5)
    fill_shape(outline(w, h, 0))
    LG.pop()
    Draw.set_color(INK, alpha)                                 -- 먹선
    fill_shape(outline(w + 6, h + 6, 0))
    local strips = 6                                            -- 철판: 위 밝고 아래 어둡게 (가로 띠 — 제비꼬리 앞까지)
    for i = 0, strips - 1 do
        local t = i / (strips - 1)
        Draw.set_color({ IRON_TOP[1] + (IRON_BOTTOM[1] - IRON_TOP[1]) * t, IRON_TOP[2] + (IRON_BOTTOM[2] - IRON_TOP[2]) * t,
            IRON_TOP[3] + (IRON_BOTTOM[3] - IRON_TOP[3]) * t }, alpha)
        LG.rectangle("fill", -w / 2, -h / 2 + h * i / strips, w - NOTCH, h / strips + 1)
    end
    -- 제비꼬리 쪽 철판 (홈 모양 그대로)
    Draw.set_color(IRON_BOTTOM, alpha)
    fill_shape({ w / 2 - NOTCH - 1, -h / 2, w / 2, -h / 2, w / 2 - NOTCH, 0, w / 2, h / 2, w / 2 - NOTCH - 1, h / 2 })
    Draw.set_color(KINDS[kind].band, 0.5 * alpha)               -- 아랫단 종류 색 띠
    LG.rectangle("fill", -w / 2, h / 2 - 6, w - NOTCH - 2, 3)
    Draw.set_color(BRASS, 0.8 * alpha)                         -- 황동 이중선 (위 · 아래)
    LG.setLineWidth(1.5)
    LG.line(-w / 2 + 4, -h / 2 + 4.5, w / 2 - 6, -h / 2 + 4.5)
    Draw.set_color(BRASS_DARK, 0.9 * alpha)
    LG.line(-w / 2 + 4, h / 2 - 2.5, w / 2 - 6, h / 2 - 2.5)
    Draw.set_color({ 1, 1, 1 }, 0.06 * alpha)                   -- 윗면 반사
    LG.rectangle("fill", -w / 2 + 2, -h / 2 + 6, w - NOTCH - 4, h * 0.3)
    for _, rx in ipairs({ w / 2 - NOTCH - 12 }) do              -- 오른쪽 리벳
        for _, ry in ipairs({ -h / 2 + 11, h / 2 - 11 }) do
            Draw.set_color(INK, alpha)
            LG.circle("fill", rx, ry, 3.4, 10)
            Draw.set_color(BRASS, alpha)
            LG.circle("fill", rx - 0.4, ry - 0.4, 2.3, 10)
        end
    end
    if age < SHINE then                                         -- 등장 빛줄기: 왼쪽 → 오른쪽 (셰이더 우선, 폴백 폴리곤)
        local t = age / SHINE
        local used = UiSheen.draw(-w / 2, -h / 2, w - NOTCH + 4, h, {
            corner = 4, sweep = -0.25 + t * 1.55, band = 0.36 * (1 - t * 0.55), rim = 0.22 * (1 - t),
            tint = KINDS[kind].band, alpha = alpha,
        })
        if not used then
            local sx = -w / 2 + (w - NOTCH) * t
            LG.setBlendMode("add")
            Draw.set_color({ 1, 0.92, 0.7 }, 0.22 * (1 - t) * alpha)
            local half = h / 2 - 4
            LG.polygon("fill", sx - 18, half, sx - 2, -half, sx + 16, -half, sx, half)
            LG.setBlendMode("alpha")
        end
    end
end

-- 왼쪽 끝 메달: 황동 테 + 종류 색 원판 + 표식
local function medal(kind, cx, alpha, age)
    local spec = KINDS[kind]
    if age < SHINE then
        Draw.glow(cx, 0, MEDAL * 1.8, spec.band, 0.42 * (1 - age / SHINE) * alpha)
    end
    LG.setColor(0, 0, 0, 0.4 * alpha)
    LG.circle("fill", cx + 2, 4, MEDAL + 3, 32)
    Draw.set_color(INK, alpha)
    LG.circle("fill", cx, 0, MEDAL + 3, 32)
    Draw.set_color(BRASS_DARK, alpha)
    LG.circle("fill", cx, 0, MEDAL, 32)
    Draw.set_color(BRASS, alpha)
    LG.circle("fill", cx - 1, -1, MEDAL - 2, 32)
    Draw.set_color(INK, alpha)
    LG.circle("fill", cx, 0, MEDAL - 6, 32)
    Draw.set_color(spec.disc, alpha)
    LG.circle("fill", cx, 0, MEDAL - 8, 32)
    Draw.set_color({ 1, 1, 1 }, 0.16 * alpha)                    -- 원판 윗면 반사
    LG.arc("fill", cx, 0, MEDAL - 9, math.pi * 1.1, math.pi * 1.9, 16)
    for i = 0, 7 do                                              -- 테두리 장식 점
        local a = i * math.pi / 4 + math.pi / 8
        Draw.set_color(BRASS_DARK, alpha)
        LG.circle("fill", cx + math.cos(a) * (MEDAL - 3), math.sin(a) * (MEDAL - 3), 1.3, 6)
    end
    if spec.glyph == "check" then
        HudSymbols.draw("check", cx, 0, MEDAL)
    else
        local spec_text = { role = "display", size = 24 }
        local font = Draw.font(spec_text)
        Draw.text(spec.glyph, cx - MEDAL, -font:getHeight() / 2, MEDAL * 2, "center", spec_text, { 1, 0.95, 0.85 }, alpha)
    end
end

local function text_spec(text)
    for _, candidate in ipairs(SIZES) do
        if Draw.font(candidate):getWidth(text) + TEXT_LEFT + PAD_RIGHT <= MAX_W then
            return candidate
        end
    end
    return SIZES[#SIZES]
end

function ToastStack.draw(toasts, avoid)
    if #toasts == 0 then
        return
    end
    local y = ToastStack.top(#toasts, avoid)
    for _, toast in ipairs(toasts) do
        local age = toast.age or POP
        local kind = KINDS[toast.kind] and toast.kind or "info"
        local alpha = math.min(1, toast.life / FADE) * math.min(1, age / 0.08)
        local scale = age < POP * 1.6 and (1 + 0.16 * math.exp(-age * 13) * math.cos(age * 24)) or 1
        local spec = text_spec(toast.text)
        local font = Draw.font(spec)
        local w = math.min(MAX_W, font:getWidth(toast.text) + TEXT_LEFT + PAD_RIGHT)
        local lift = (1 - math.min(1, toast.life / FADE)) * 10
        LG.push()
        LG.translate(CENTER_X + MEDAL / 2, y + HEIGHT / 2 - lift)
        LG.scale(scale)
        banner(w, HEIGHT, kind, alpha, age)
        medal(kind, -w / 2 + 2, alpha, age)
        Draw.label_text(toast.text, -w / 2 + TEXT_LEFT, -font:getHeight() / 2, w - TEXT_LEFT - PAD_RIGHT, "left", spec,
            KINDS[kind].text, alpha)
        LG.pop()
        y = y + HEIGHT + GAP
    end
end

return ToastStack

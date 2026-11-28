-- ui/ContractVellum.lua
-- 난이도 계약서 조항 카드의 '계약 증서' 그림 도구 (ui/ContractCards 가 쓴다, 규칙 없음).
--   paper      : 먹선 테두리 + 아래로 짙어지는 양피지(벨럼) + 그을린 가장자리 + 안쪽 이중 먹줄 + 모서리 마름모
--                (kind: nil = 벨럼 · "locked" = 잿빛 종이 · "burnt" = 봉인 카드의 그을린 증서 — 호버 테두리가 핏빛)
--   tier_seal  : 왼쪽 위 단계 밀랍 인장 (단계 색 밀랍 · 울퉁불퉁한 가장자리 · 단계 숫자)
--   rule       : 가운데 마름모가 박힌 먹줄 (이름 아래 · 바닥 줄 위)
--   stamp      : 붉은 잉크로 비스듬히 찍힌 도장 (클리어)
--   key_tag    : 황동 단축키 꼬리표 (F1 …)
--   chains     : 잠긴 계약 — 카드를 가로지르는 쇠사슬 두 줄 + 가운데 자물쇠
--   plaque     : 계약서 아래 버튼판 ([뒤로] · [튜토리얼 다시 보기]) — 호두나무 판 · 황동 테 · 리벳 (ui/Button 은 hidden 으로 두고
--                판 그림 · 호버 · 눌림만 여기서). 토글이면 왼쪽에 밀랍 체크 인장 (켜짐 = 붉은 밀랍 + 체크)

local Draw = require("ui.Draw")
local UiSkin = require("ui.UiSkin")
local Icons = require("ui.Icons")
local HudSymbols = require("ui.HudSymbols")
local ButtonDecor = require("ui.ButtonDecor")
local UI = require("data.ui")

local ContractVellum = {}

local LG = love.graphics
local C = UI.color
ContractVellum.INK = { 0.18, 0.11, 0.06 }               -- 조항 글자 · 먹줄
ContractVellum.INK_SOFT = { 0.36, 0.25, 0.15 }          -- 바닥 줄 · 흐린 글자
ContractVellum.RED_INK = { 0.66, 0.12, 0.10 }
local INK, INK_SOFT = ContractVellum.INK, ContractVellum.INK_SOFT
local PAPER = { top = { 0.97, 0.92, 0.79 }, bottom = { 0.86, 0.77, 0.60 } }
local PAPER_LOCKED = { top = { 0.72, 0.69, 0.64 }, bottom = { 0.58, 0.55, 0.50 } }
local PAPER_BURNT = { top = { 0.26, 0.18, 0.12 }, bottom = { 0.12, 0.08, 0.06 } }      -- 봉인 카드: 그을린 증서
local BURN = { 0.42, 0.24, 0.10 }
local BRASS, BRASS_DARK = { 0.88, 0.70, 0.38 }, { 0.48, 0.33, 0.14 }
local WOOD_TOP, WOOD_BOTTOM = { 0.36, 0.22, 0.12 }, { 0.20, 0.12, 0.07 }
local CORNER = 9

local function mix(a, b, t)
    return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t }
end
ContractVellum.mix = mix

-- 단계 색을 밝은 양피지 위에서 읽히게 먹 쪽으로 어둡게
function ContractVellum.ink_tone(color)
    return mix(color, INK, 0.45)
end

-- 세로 그라데이션 둥근 사각형 (띠를 겹친다)
local function gradient(x, y, w, h, top, bottom, alpha, radius)
    local strips = 8
    for i = 0, strips - 1 do
        Draw.set_color(mix(top, bottom, i / (strips - 1)), alpha)
        local sy = y + h * i / strips
        local r = (i == 0 or i == strips - 1) and radius or 0
        LG.rectangle("fill", x, sy, w, h / strips + 1, r, r)
    end
end

function ContractVellum.paper(x, y, w, h, kind, hover, alpha)
    alpha = alpha or 1
    local burnt = kind == "burnt"
    local glow = burnt and C.danger or C.gold
    LG.setColor(0, 0, 0, 0.35 * alpha)                                  -- 그림자
    LG.rectangle("fill", x + 4, y + 7, w, h, CORNER, CORNER)
    if hover > 0.01 then                                                -- 호버: 촛불빛 금빛 번짐
        LG.setBlendMode("add")
        for i = 1, 3 do
            Draw.set_color(glow, 0.10 * hover)
            LG.rectangle("fill", x - i * 3, y - i * 3, w + i * 6, h + i * 6, CORNER + i * 3, CORNER + i * 3)
        end
        LG.setBlendMode("alpha")
    end
    if kind == nil and UiSkin.draw("parchment_card", x - 2.5, y - 2.5, w + 5, h + 5, { alpha = alpha }) then    -- assets/ui 스킨
        if hover > 0.01 then
            Draw.set_color(glow, hover)
            LG.setLineWidth(2.5)
            LG.rectangle("line", x - 1, y - 1, w + 2, h + 2, CORNER + 1, CORNER + 1)
        end
        return
    end
    Draw.set_color(INK, alpha)                                          -- 먹선 테두리
    LG.rectangle("fill", x - 2.5, y - 2.5, w + 5, h + 5, CORNER + 2, CORNER + 2)
    local paper = burnt and PAPER_BURNT or (kind and PAPER_LOCKED or PAPER)
    gradient(x, y, w, h, paper.top, paper.bottom, alpha, CORNER)
    LG.setLineWidth(1)                                                  -- 그을린 가장자리
    for i = 1, 6 do
        Draw.set_color(burnt and { 0, 0, 0 } or BURN, (burnt and 0.5 or 0.22) * (1 - i / 7) * alpha)
        LG.rectangle("line", x + i - 0.5, y + i - 0.5, w - i * 2 + 1, h - i * 2 + 1, CORNER, CORNER)
    end
    local rule = burnt and { 0.55, 0.36, 0.22 } or INK_SOFT
    Draw.set_color(rule, 0.55 * alpha)                                  -- 안쪽 이중 먹줄
    LG.rectangle("line", x + 8.5, y + 8.5, w - 17, h - 17, 4, 4)
    Draw.set_color(rule, 0.3 * alpha)
    LG.rectangle("line", x + 11.5, y + 11.5, w - 23, h - 23, 3, 3)
    for _, corner in ipairs({ { x + 9, y + 9 }, { x + w - 9, y + 9 }, { x + 9, y + h - 9 }, { x + w - 9, y + h - 9 } }) do
        Draw.set_color(burnt and rule or INK, 0.75 * alpha)
        local cx, cy = corner[1], corner[2]
        LG.polygon("fill", cx, cy - 4, cx + 4, cy, cx, cy + 4, cx - 4, cy)
    end
    if hover > 0.01 then                                                -- 호버: 금빛(봉인 = 핏빛) 테두리
        Draw.set_color(glow, hover)
        LG.setLineWidth(2.5)
        LG.rectangle("line", x - 1, y - 1, w + 2, h + 2, CORNER + 1, CORNER + 1)
    end
end

-- 왼쪽 위 단계 밀랍 인장: 단계 색 밀랍 · 울퉁불퉁한 가장자리 · 눌린 안쪽 고리 · 숫자
function ContractVellum.tier_seal(cx, cy, r, color, index, alpha)
    alpha = alpha or 1
    local wax = mix(color, { 0.25, 0.05, 0.04 }, 0.35)
    local points = {}
    for i = 0, 23 do
        local a = i / 24 * math.pi * 2
        local rr = r + math.sin(a * 7 + index) * 1.6 + math.sin(a * 3) * 0.8
        points[#points + 1] = cx + math.cos(a) * rr
        points[#points + 1] = cy + math.sin(a) * rr
    end
    LG.setColor(0, 0, 0, 0.3 * alpha)
    LG.circle("fill", cx + 1.5, cy + 2.5, r + 1, 24)
    Draw.set_color(INK, alpha)
    LG.setLineWidth(2.5)
    LG.polygon("line", points)
    Draw.set_color(wax, alpha)
    LG.polygon("fill", points)
    Draw.set_color(mix(wax, { 0, 0, 0 }, 0.3), alpha)                    -- 눌린 안쪽
    LG.circle("fill", cx, cy, r * 0.7, 24)
    Draw.set_color(mix(wax, { 1, 1, 1 }, 0.35), 0.8 * alpha)
    LG.setLineWidth(1.5)
    LG.arc("line", "open", cx, cy, r * 0.72, math.pi * 0.15, math.pi * 0.85, 12)
    Draw.set_color({ 1, 1, 1 }, 0.28 * alpha)                           -- 밀랍 반사
    LG.arc("fill", cx - r * 0.25, cy - r * 0.3, r * 0.45, math.pi * 1.1, math.pi * 1.7, 10)
    local spec = { role = "display", size = math.floor(r * 1.15) }
    local font = Draw.font(spec)
    Draw.text(tostring(index), cx - r, cy - font:getHeight() / 2 - 1, r * 2, "center", spec, { 1, 0.93, 0.80 }, alpha)
end

-- 가운데 마름모가 박힌 먹줄
function ContractVellum.rule(x, y, w, alpha)
    Draw.set_color(INK_SOFT, 0.6 * (alpha or 1))
    LG.setLineWidth(1)
    local mid = x + w / 2
    LG.line(x, y + 0.5, mid - 8, y + 0.5)
    LG.line(mid + 8, y + 0.5, x + w, y + 0.5)
    LG.polygon("fill", mid, y - 3.5, mid + 4, y + 0.5, mid, y + 4.5, mid - 4, y + 0.5)
end

-- 붉은 잉크 도장 (오른쪽 위에 비스듬히): text 를 이중 테두리 안에
function ContractVellum.stamp(text, cx, cy, alpha)
    alpha = alpha or 1
    local spec = { role = "display", size = 18 }
    local font = Draw.font(spec)
    local w, h = font:getWidth(text) + 18, font:getHeight() + 6
    LG.push()
    LG.translate(cx, cy)
    LG.rotate(-0.16)
    Draw.set_color(ContractVellum.RED_INK, 0.85 * alpha)
    LG.setLineWidth(2)
    LG.rectangle("line", -w / 2, -h / 2, w, h, 3, 3)
    LG.setLineWidth(1)
    LG.rectangle("line", -w / 2 + 3, -h / 2 + 3, w - 6, h - 6, 2, 2)
    Draw.text(text, -w / 2, -font:getHeight() / 2, w, "center", spec, ContractVellum.RED_INK, 0.9 * alpha)
    LG.pop()
end

-- 황동 단축키 꼬리표 (오른쪽 끝 정렬) — 너비를 돌려준다
function ContractVellum.key_tag(text, right, cy, alpha)
    alpha = alpha or 1
    local spec = "label"
    local font = Draw.font(spec)
    local w, h = font:getWidth(text) + 14, font:getHeight() + 4
    local x, y = right - w, cy - h / 2
    Draw.set_color(INK, alpha)
    LG.rectangle("fill", x - 1.5, y - 1.5, w + 3, h + 3, 5, 5)
    Draw.set_color(BRASS, alpha)
    LG.rectangle("fill", x, y, w, h, 4, 4)
    Draw.set_color(BRASS_DARK, alpha)
    LG.rectangle("fill", x, y + h * 0.55, w, h * 0.45, 0, 0)
    Draw.set_color({ 1, 1, 1 }, 0.25 * alpha)
    LG.rectangle("fill", x + 2, y + 2, w - 4, 2, 1, 1)
    Draw.text(text, x, y + 2, w, "center", spec, INK, alpha)
    return w
end

-- 잠긴 계약: 쇠사슬 두 줄(대각선) + 가운데 자물쇠
function ContractVellum.chains(x, y, w, h, alpha)
    alpha = alpha or 1
    for _, line in ipairs({ { x + 10, y + 30, x + w - 10, y + h - 30 }, { x + 10, y + h - 30, x + w - 10, y + 30 } }) do
        local x1, y1, x2, y2 = line[1], line[2], line[3], line[4]
        local len = math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
        local angle = math.atan2(y2 - y1, x2 - x1)
        local links = math.floor(len / 14)
        for i = 0, links do
            local t = i / links
            LG.push()
            LG.translate(x1 + (x2 - x1) * t, y1 + (y2 - y1) * t)
            LG.rotate(angle)
            Draw.set_color(INK, 0.85 * alpha)
            LG.setLineWidth(i % 2 == 0 and 4.5 or 3)
            LG.ellipse("line", 0, 0, 8.5, i % 2 == 0 and 4.5 or 1.6, 12)
            Draw.set_color({ 0.55, 0.55, 0.58 }, 0.9 * alpha)
            LG.setLineWidth(i % 2 == 0 and 2 or 1.2)
            LG.ellipse("line", 0, 0, 8.5, i % 2 == 0 and 4.5 or 1.6, 12)
            LG.pop()
        end
    end
end

-- 계약서 아래 버튼판: button = ui/Button (hidden), opts = { icon, toggle = bool|nil, key = "Esc" }
function ContractVellum.plaque(button, label, opts)
    local r, anim = button.rect, button._anim
    local on = opts.toggle == true
    LG.push()
    LG.translate(r.x + r.w / 2, r.y + r.h / 2 + anim.press * 1.5 - 2 * anim.hover)
    LG.scale(button:scale())
    local x, y, w, h = -r.w / 2, -r.h / 2, r.w, r.h
    LG.setColor(0, 0, 0, 0.4)
    LG.rectangle("fill", x + 3, y + 5, w, h, 8, 8)
    Draw.set_color(INK)
    LG.rectangle("fill", x - 2.5, y - 2.5, w + 5, h + 5, 10, 10)
    gradient(x, y, w, h, WOOD_TOP, WOOD_BOTTOM, 1, 8)
    Draw.set_color({ 0, 0, 0 }, 0.18)                                   -- 나뭇결
    LG.setLineWidth(1)
    for i = 1, 3 do
        local gy = y + h * i / 4
        LG.line(x + 14, gy + math.sin(i) * 2, x + w - 14, gy - math.sin(i) * 2)
    end
    Draw.set_color(on and C.gold or BRASS, on and 0.95 or 0.75)         -- 황동 테
    LG.setLineWidth(on and 2.5 or 1.5)
    LG.rectangle("line", x + 3.5, y + 3.5, w - 7, h - 7, 6, 6)
    for _, rx in ipairs({ x + 10, x + w - 10 }) do                       -- 리벳
        Draw.set_color(INK)
        LG.circle("fill", rx, 0, 3.2, 10)
        Draw.set_color(BRASS)
        LG.circle("fill", rx - 0.4, -0.4, 2.2, 10)
    end
    local text_color = { 1, 0.93, 0.78 }
    local left = x + 24
    if opts.toggle ~= nil then                                          -- 밀랍 체크 인장 (켜짐 = 붉은 밀랍 + 체크)
        local cx = left + 10
        Draw.set_color(INK)
        LG.circle("fill", cx, 0, 12, 20)
        Draw.set_color(on and { 0.70, 0.14, 0.11 } or { 0.86, 0.78, 0.62 })
        LG.circle("fill", cx, 0, 10, 20)
        if on then
            HudSymbols.draw("check", cx, 0, 15)
        end
        left = cx + 18
    elseif opts.icon ~= nil then
        Icons.draw(opts.icon, left + 8, 0, 17, text_color, 1)
        left = left + 24
    end
    local key_w = opts.key and ButtonDecor.hint_width(opts.key) + 14 or 0
    local room = x + w - 12 - key_w - left
    local spec = Draw.fit_size(label, room, { "button", "button_small", 12 })     -- 영문처럼 긴 라벨도 한 줄로
    Draw.text(label, left, -Draw.font(spec):getHeight() / 2, room, "left", spec, on and C.gold or text_color)   -- 그림자 없이
    if anim.hover > 0.01 then
        Draw.set_color(C.gold, anim.hover)
        LG.setLineWidth(2.5)
        LG.rectangle("line", x - 3, y - 3, w + 6, h + 6, 10, 10)
    end
    if opts.key ~= nil then
        ButtonDecor.key_hint(opts.key, r, true, true)
    end
    LG.pop()
end

return ContractVellum

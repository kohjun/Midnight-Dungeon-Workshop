-- ui/OutlineShader.lua
-- 몬스터 등급 윤곽선 (밤 레인 ui/LaneView · 포탈 결투장 ui/PortalFigures). 규칙 계산 없음.
--   일반         : 윤곽선 없음 (원화의 검은 먹선 그대로)
--   "mid"        : 중간급 3역할 — 진홍-주황 2px (#E86A2C)
--   "boss"       : 월말 대보스 · 중간 보스 · 포탈 보스(수문장 · 스승) — 심연 자홍 2~3px (#D23CFF), 부드럽게 맥동
-- 셰이더: 그림의 불투명한 부분을 윤곽선 색 한 가지로 칠하는 실루엣 셰이더(uniform tint — 도형 폴백처럼 그리는 쪽이 색을 바꿔도
-- 윤곽선 색은 그대로)로 8방향으로 width 만큼 비켜 그린 뒤, 그 위에 원래 그림을 그린다 (메시 변형 · 뒤집기 · 포즈와 그대로 겹친다).
-- 셰이더를 만들 수 없으면 오프셋 폴백: 같은 8방향에 그림을 윤곽선 색으로 곱해 그린다 (덜 선명하지만 등급은 구분된다).

local Draw = require("ui.Draw")

local OutlineShader = {}

local LG = love.graphics
local SOURCE = [[
    extern vec4 tint;
    vec4 effect(vec4 color, Image tex, vec2 uv, vec2 screen)
    {
        number alpha = Texel(tex, uv).a;
        if (alpha < 0.35) { discard; }
        return tint;
    }
]]
local DIRECTIONS = 8
local STYLES = {
    mid = { color = { 0.91, 0.42, 0.17 }, width = 2, alpha = 0.95, pulse = 0 },          -- #E86A2C
    boss = { color = { 0.82, 0.24, 1.0 }, width = 2.5, alpha = 0.9, pulse = 0.5 },        -- #D23CFF
}

local _shader, _failed = nil, false

local function shader()
    if _shader == nil and not _failed then
        local ok, result = pcall(LG.newShader, SOURCE)
        if ok then
            _shader = result
        else
            _failed = true
            print("[OutlineShader] outline shader unavailable - offset fallback: " .. tostring(result))
        end
    end
    return _shader
end

-- 테스트용: 셰이더를 쓸 수 있는가
function OutlineShader.available()
    return shader() ~= nil
end

-- 등급의 윤곽선 { color, width(px), alpha } (등급이 없으면 nil). time: 보스 맥동
function OutlineShader.style(rank, time)
    local style = STYLES[rank]
    if style == nil then
        return nil
    end
    local wave = math.sin((time or 0) * 3.2)
    return { color = style.color, width = style.width + style.pulse * wave, alpha = style.alpha * (1 - 0.18 * style.pulse * (1 - wave)) }
end

-- paint() 를 지금 변환 그대로 8방향으로 unit 만큼 비켜 윤곽선 색으로 그린다 (unit = 변환 안 좌표 단위의 윤곽선 두께)
function OutlineShader.around(paint, unit, style)
    local effect = shader()
    local r, g, b = style.color[1], style.color[2], style.color[3]
    if effect ~= nil then
        effect:send("tint", { r, g, b, style.alpha })
        LG.setShader(effect)
        LG.setColor(1, 1, 1, 1)
    else
        Draw.set_color(style.color, style.alpha)
    end
    for i = 1, DIRECTIONS do
        local angle = (i - 1) / DIRECTIONS * math.pi * 2
        LG.push()
        LG.translate(math.cos(angle) * unit, math.sin(angle) * unit)
        paint()
        LG.pop()
    end
    LG.setShader()
end

return OutlineShader

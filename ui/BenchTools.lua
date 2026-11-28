-- ui/BenchTools.lua
-- 작업대 위 도구 연출: UV 렌즈(버튼 홀드 중 스텐실 투시 / 홀드 전 꺼진 테두리), 세척 브러시 커서. 규칙 계산 없음.

local I18n = require("systems.I18n")
local Draw = require("ui.Draw")
local Slots = require("ui.Slots")
local ItemRenderer = require("ui.ItemRenderer")
local ParticleBrushes = require("ui.ParticleBrushes")
local LAYOUT = require("data.layout")
local UI = require("data.ui")

local BenchTools = {}

local C = UI.color
local LG = love.graphics
local _lens_open = 0

-- UV 모드지만 버튼을 누르지 않은 상태: 꺼진 렌즈 테두리와 "누른 채 스캔" 안내만 보인다 (투시·배터리 소모 없음)
local function draw_idle_lens(workshop, input, time)
    _lens_open = math.max(0, _lens_open - math.min(0.05, love.timer.getDelta()) * 7)
    local px, py = input.pointer.x, input.pointer.y
    local radius = workshop.appraisal:lens_radius()
    local pulse = 0.34 + 0.14 * math.sin(time * 3.5)
    Draw.set_color(C.uv, pulse)
    LG.setLineWidth(1.5)
    LG.circle("line", px, py, radius, 48)
    for i = 0, 3 do
        local a = time * 0.7 + i * math.pi / 2
        LG.arc("line", "open", px, py, radius + 4, a, a + 0.45, 10)
    end
    Draw.set_color(C.uv, 0.55)
    LG.circle("fill", px, py, 3, 10)
    Draw.shadow_text(I18n.t("bench.lens_hold"), px - 70, py + radius + 6, 140, "center", "label", C.uv, 0.9)
end

-- 켜진 렌즈: 원형 스텐실 안에서만 유물의 진짜 등급·결함이 비친다 (확장 탄성 + UV 스캔 띠 + 룬 글린트)
local function draw_uv_lens(workshop, item, input, time)
    _lens_open = math.min(1, _lens_open + math.min(0.05, love.timer.getDelta()) * 9)
    local px, py = input.pointer.x, input.pointer.y
    local full_r = workshop.appraisal:lens_radius()
    local bloom = 0.72 + 0.28 * (1 - (1 - _lens_open) ^ 3 + 0.1 * math.sin(_lens_open * math.pi))
    local radius = full_r * bloom
    local slot = LAYOUT.day.bench_slot
    local cx, cy = Slots.center("bench", 1)

    LG.stencil(function()
        LG.circle("fill", px, py, radius, 48)
    end, "replace", 1)
    LG.setStencilTest("greater", 0)
    Draw.set_color(C.uv_tint, 0.93)
    LG.rectangle("fill", slot.x - full_r, slot.y - full_r, slot.w + full_r * 2, slot.h + full_r * 2)
    if item ~= nil then
        ItemRenderer.draw_xray(item, cx, cy, slot.item_size, time)
    end
    -- 렌즈 내부를 위→아래로 훑는 UV 스캔 파동선
    local scan_y = py - radius + ((time * 1.15) % 1) * radius * 2
    LG.setBlendMode("add")
    Draw.set_color(C.uv, 0.22)
    LG.rectangle("fill", px - radius, scan_y - 7, radius * 2, 14)
    Draw.set_color({ 0.92, 0.84, 1.0 }, 0.45)
    LG.setLineWidth(1.5)
    LG.line(px - radius, scan_y, px + radius, scan_y)
    LG.setBlendMode("alpha")
    LG.setStencilTest()

    local pulse = 0.65 + 0.35 * math.sin(time * 5.5)
    Draw.glow(px, py, radius * 1.28, C.uv, 0.22 * pulse)
    LG.setBlendMode("add")
    Draw.set_color(C.uv, 0.28 * pulse)
    LG.setLineWidth(9)
    LG.circle("line", px, py, radius + 2, 48)
    for i = 0, 3 do                                         -- 회전하는 외곽 아케인 호
        local a = time * 1.6 + i * math.pi / 2
        Draw.set_color({ 0.88, 0.72, 1.0 }, 0.75 * pulse)
        LG.setLineWidth(2)
        LG.arc("line", "open", px, py, radius + 6, a, a + 0.55, 12)
    end
    local shard = ParticleBrushes.get("shard")
    if shard ~= nil then
        local half = ParticleBrushes.size() / 2
        for i = 1, 3 do
            local a = -time * 2.1 + i * 2.09
            local gx, gy = px + math.cos(a) * (radius + 3), py + math.sin(a) * (radius + 3)
            Draw.set_color({ 0.92, 0.80, 1.0 }, 0.8 * pulse)
            local s = (6 + 2 * math.sin(time * 6 + i)) / half
            LG.draw(shard, gx, gy, time * 3 + i, s, s, half, half)
        end
    end
    LG.setBlendMode("alpha")
    Draw.set_color(C.uv, pulse)
    LG.setLineWidth(3)
    LG.circle("line", px, py, radius, 48)
    Draw.set_color(C.uv, 0.5)
    LG.setLineWidth(1)
    LG.line(px - radius, py, px - radius + 10, py)
    LG.line(px + radius - 10, py, px + radius, py)
    LG.line(px, py - radius, px, py - radius + 10)
    LG.line(px, py + radius - 10, px, py + radius)
end

function BenchTools.draw_lens(workshop, item, input, time)
    if input.tool ~= "uv" or not workshop:is_day() then
        _lens_open = 0
        return
    end
    if workshop.appraisal.lens_on then
        draw_uv_lens(workshop, item, input, time)
    elseif Slots.at(input.pointer.x, input.pointer.y) == "bench" then
        draw_idle_lens(workshop, input, time)
    end
end

function BenchTools.draw_brush(input, time)
    local px, py = input.pointer.x, input.pointer.y
    local down = input.pointer.down
    local wiggle = down and math.sin(time * 42) * 0.28 or math.sin(time * 3) * 0.04
    local squash = down and (0.92 + 0.06 * math.cos(time * 42)) or 1
    if down then                                            -- 문지르는 동안 맑은 거품·물빛 반짝임
        local shard = ParticleBrushes.get("shard")
        local half = ParticleBrushes.size() / 2
        Draw.glow(px, py + 4, 22, { 0.65, 0.90, 1.0 }, 0.24)
        if shard ~= nil then
            LG.setBlendMode("add")
            for i = 1, 3 do
                local a = time * 6 + i * 2.1
                local gx, gy = px + math.cos(a) * 14, py + math.sin(a) * 10
                Draw.set_color({ 0.85, 0.96, 1.0 }, 0.72 * (0.5 + 0.5 * math.sin(time * 12 + i)))
                local s = 5.5 / half
                LG.draw(shard, gx, gy, a, s, s, half, half)
            end
            LG.setBlendMode("alpha")
        end
    end
    LG.push()
    LG.translate(px, py)
    LG.rotate(-0.6 + wiggle)
    LG.scale(1 / squash, squash)
    Draw.set_color({ 0, 0, 0 }, 0.35)
    LG.rectangle("fill", -2, -38, 8, 50, 3, 3)
    Draw.set_color({ 0.55, 0.35, 0.2 })
    LG.rectangle("fill", -4, -42, 8, 30, 3, 3)
    Draw.set_color({ 0.75, 0.75, 0.8 })
    LG.rectangle("fill", -7, -14, 14, 6)
    Draw.set_color({ 0.95, 0.88, 0.6 })
    LG.rectangle("fill", -8, -8, 16, 12, 2, 2)
    LG.pop()
end

return BenchTools

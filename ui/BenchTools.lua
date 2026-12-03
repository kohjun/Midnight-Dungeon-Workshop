-- ui/BenchTools.lua
-- 작업대 위 도구 연출: UV 렌즈(버튼 홀드 중 스텐실 투시 / 홀드 전 흐린 테두리 — 그림 ui/UvLens), 세척 브러시 커서. 규칙 계산 없음.

local I18n = require("systems.I18n")
local Draw = require("ui.Draw")
local Slots = require("ui.Slots")
local UvLens = require("ui.UvLens")
local ParticleBrushes = require("ui.ParticleBrushes")
local UiArt = require("ui.UiArt")
local ART = require("data.art")
local LAYOUT = require("data.layout")
local UI = require("data.ui")

local BenchTools = {}

local C = UI.color
local LG = love.graphics
local _lens_open = 0

-- UV 모드지만 버튼을 누르지 않은 상태: 흐린 돋보기와 "누른 채 스캔" 안내만 보인다 (투시·배터리 소모 없음)
local function draw_idle_lens(workshop, input, time)
    _lens_open = math.max(0, _lens_open - math.min(0.05, love.timer.getDelta()) * 7)
    local px, py = input.pointer.x, input.pointer.y
    local radius = workshop.appraisal:lens_radius()
    UvLens.draw_frame(px, py, radius, 0.55)
    Draw.shadow_text(I18n.t("bench.lens_hold"), px - 70, py + radius + 10, 140, "center", "label", C.text_dim, 0.9)
end

-- 켜진 렌즈 (패치 F — ui/UvLens): 원형 스텐실 안에서만 유물의 진짜 등급·결함이 어두운 남보라 위로 비치고 (형광 글로우 없음),
-- 테두리는 그려 넣은 PNG 또는 먹선 · 황동 돋보기. 열릴 때 살짝 탄성 있게 커진다
local function draw_uv_lens(workshop, item, input, time)
    _lens_open = math.min(1, _lens_open + math.min(0.05, love.timer.getDelta()) * 9)
    local px, py = input.pointer.x, input.pointer.y
    local full_r = workshop.appraisal:lens_radius()
    local bloom = 0.72 + 0.28 * (1 - (1 - _lens_open) ^ 3 + 0.1 * math.sin(_lens_open * math.pi))
    local radius = full_r * bloom
    local slot = LAYOUT.day.bench_slot
    local cx, cy = Slots.center("bench", 1)
    UvLens.draw_inside(item, px, py, radius, { x = slot.x - full_r, y = slot.y - full_r, w = slot.w + full_r * 2, h = slot.h + full_r * 2 },
        { x = cx, y = cy, size = slot.item_size }, time)
    UvLens.draw_frame(px, py, radius, 1)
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
    local spec = ART.brush_cursor                           -- 원화 붓: 털 끝(hot)이 포인터에 닿는다 (없으면 코드 붓)
    if UiArt.draw("brush_cursor", px, py, spec.size, { rotation = spec.tilt + wiggle, ox = spec.hot_x, oy = spec.hot_y,
            sx = 1 / squash, sy = squash }) then
        return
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

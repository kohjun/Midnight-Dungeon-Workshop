-- ui/FurnaceView.lua
-- 작업대 아래 용광로 구역 (ui/WorkbenchView 가 부른다, 좌표 LAYOUT.day.furnace_*). 규칙 계산 없음 — systems/Forge 에 묻는다.
--   왼쪽 용광로 칸: 열기 · 바닥 모루(ui_anvil, 원화가 없으면 코드 모루) · 유물은 모루 윗면(작업면)에 얹힌다 — 접지 그림자 ·
--                  화로 반사광 · 강화 중이면 박자 맞춰 두드리는 망치와 불티 (모루 위치 · 작업면 비율은 data/art.lua 의 anvil)
--   오른쪽 안내판(간결 · 심볼 위주): 큰 "+4 → +5"(다음 등급 색) · 지금 내구도 % · [금화] 비용 [숫돌] 연마석(보유 n) 칩 ·
--                  결과 확률 막대(성공 초록 · 유지 회색 · 하락 호박 · 파괴 붉은색)와 수치 · [체크] "성공 = 내구도 100%"
--   빈 용광로: "유물을 모루에 올려 강화하세요" + +1~+10 성공률 미니 막대그래프(막대 높이 = 성공률, 색 = 실패하면 어떻게 되나) ·
--             색 범례(안전 · 유지 · -1 · 파괴 위험) · [체크] "성공 = 내구도 100%" · +10: 불멸 안내 · 강화 중: 진행 막대

local I18n = require("systems.I18n")
local Draw = require("ui.Draw")
local Frame = require("ui.Frame")
local Slots = require("ui.Slots")
local ItemRenderer = require("ui.ItemRenderer")
local ItemStatus = require("ui.ItemStatus")
local ForgeTier = require("ui.ForgeTier")
local SpriteBank = require("ui.SpriteBank")
local WorkbenchFlow = require("ui.WorkbenchFlow")
local HudSymbols = require("ui.HudSymbols")
local FORGE = require("data.forge")
local ART = require("data.art")
local LAYOUT = require("data.layout")
local UI = require("data.ui")

local FurnaceView = {}

local C = UI.color
local SIZE = UI.font_size
local FIT_LINE = { SIZE.small, SIZE.tiny, 12, 11 }     -- 안내판 한 줄 맞춤 (좁은 칸의 마지막 단계만 11~12px)
local LG = love.graphics
local DAY = LAYOUT.day
local INK = { 0.03, 0.02, 0.02 }
local FURNACE_FILL = { 0.13, 0.06, 0.05, 0.95 }
local ODDS_ORDER = { "success", "keep", "down", "destroy" }
FurnaceView.ODDS_COLORS = { success = C.good, keep = { 0.66, 0.66, 0.70 }, down = { 0.96, 0.66, 0.28 }, destroy = C.danger }
local ODDS = FurnaceView.ODDS_COLORS

local function percent(ratio)
    return math.floor(ratio * 100 + 0.5)
end

local function slot_frame(input)
    local x, y, w, h = Slots.rect("furnace", 1)
    Frame.inset(x, y, w, h, 10, { 0.16, 0.08, 0.06 })
    if input:is_drop_candidate("furnace", 1) then
        local target = input:drop_target() == "furnace"
        Draw.set_color(target and C.slot_hover or C.good, target and 1 or 0.35 + 0.2 * math.sin(input.time * 6))
        LG.setLineWidth(target and 3 or 2)
        LG.rectangle("line", x - 2, y - 2, w + 4, h + 4, 12, 12)
    elseif input:hovered_slot() == "furnace" and input:hovered_item() ~= nil then
        Draw.set_color(C.accent, 0.5)
        LG.setLineWidth(2)
        LG.rectangle("line", x - 1, y - 1, w + 2, h + 2, 11, 11)
    end
end

local IRON, IRON_TOP = { 0.27, 0.28, 0.33 }, { 0.52, 0.54, 0.60 }

-- 용광로 칸 바닥 모루의 자리: 왼쪽 x · 위 y · 폭 · 높이 · 작업면 가운데 x · 작업면 위끝 y · 작업면 폭 (원화가 있든 없든 같은 비율)
-- 작업면(오른쪽으로 치우친 윗면)의 가운데가 칸 정중앙에 오도록 모루를 왼쪽으로 옮긴다 — 유물이 용광로 정중앙 위에 선다.
-- 왼쪽 뿔이 칸 밖으로 나가지 않을 만큼만 모루 폭을 줄인다.
function FurnaceView.anvil_box(x, y, w, h)
    local spec = ART.anvil
    local aw = math.min(w * spec.width, (w / 2 - 2) / spec.face_cx)
    local ah = aw * spec.aspect
    local ax, top = x + w / 2 - aw * spec.face_cx, y + h - spec.bottom - ah
    return ax, top, aw, ah, x + w / 2, top + ah * spec.face_top, aw * spec.face_w
end

-- 원화가 없을 때: 같은 비율의 코드 모루 (왼쪽 뿔 · 오른쪽 작업면 · 허리 · 받침)
local function code_anvil(ax, top, aw, ah)
    local face = { ax + aw * 0.36, top + ah * 0.06, ax + aw * 0.97, top + ah * 0.06, ax + aw * 0.97, top + ah * 0.22,
        ax + aw * 0.36, top + ah * 0.22 }
    local horn = { ax + aw * 0.02, top + ah * 0.2, ax + aw * 0.36, top + ah * 0.08, ax + aw * 0.36, top + ah * 0.4 }
    local waist = { ax + aw * 0.4, top + ah * 0.22, ax + aw * 0.9, top + ah * 0.22, ax + aw * 0.7, top + ah * 0.78,
        ax + aw * 0.45, top + ah * 0.78 }
    local base = { ax + aw * 0.3, top + ah * 0.78, ax + aw * 0.77, top + ah * 0.78, ax + aw * 0.77, top + ah * 0.94,
        ax + aw * 0.3, top + ah * 0.94 }
    Draw.set_color(INK)
    LG.setLineWidth(4)
    LG.setLineJoin("bevel")
    for _, shape in ipairs({ face, horn, waist, base }) do
        LG.polygon("line", shape)
    end
    Draw.set_color(IRON)
    for _, shape in ipairs({ horn, waist, base, face }) do
        LG.polygon("fill", shape)
    end
    Draw.set_color(IRON_TOP)
    LG.rectangle("fill", ax + aw * 0.36, top + ah * 0.06, aw * 0.61, ah * 0.06)
end

-- 용광로 칸 바닥 모루 (원화 → 코드 모루)
local function draw_anvil(x, y, w, h)
    local ax, top, aw, ah = FurnaceView.anvil_box(x, y, w, h)
    LG.setColor(0, 0, 0, 0.45)
    LG.ellipse("fill", ax + aw * 0.53, top + ah, aw * 0.36, 4, 24)
    local anvil = SpriteBank.image("ui_anvil")
    if anvil == nil then
        code_anvil(ax, top, aw, ah)
        return
    end
    LG.setColor(1, 1, 1, 1)
    LG.draw(anvil, ax, top, 0, aw / anvil:getWidth(), ah / anvil:getHeight())
end

-- 작업면 위 접지 그림자 + 화로 반사광 (heat 0~1)
local function draw_seat(fx, fy, fw, size, heat)
    LG.setBlendMode("add")
    Draw.set_color(C.furnace, 0.18 + 0.4 * heat)
    LG.ellipse("fill", fx, fy + 1, fw * 0.55, 5, 24)
    LG.setBlendMode("alpha")
    LG.setColor(0, 0, 0, 0.55)
    LG.ellipse("fill", fx, fy + 0.5, size * 0.3, 2.5, 20)
    LG.setColor(0, 0, 0, 0.25)
    LG.ellipse("fill", fx, fy + 1, size * 0.42, 4, 20)
end

-- 강화 중: 망치가 박자에 맞춰 작업면 위 유물을 두드리고 불티가 튄다 (망치 원화가 없으면 생략)
local function draw_hammer(x, y, w, fx, fy, progress, time)
    local spec = ART.anvil
    local hammer = SpriteBank.image("cursor_hammer")
    if progress == nil or hammer == nil then
        return
    end
    local top = fy
    local beat = (time * spec.beat) % 1                     -- 들어 올렸다(0) → 내려찍음(0.55) → 다시 들어 올림
    local down = beat < 0.55 and beat / 0.55 or 1 - (beat - 0.55) / 0.45
    local hs = spec.hammer_size / hammer:getWidth()
    LG.push()
    LG.translate(x + w - 4, y + 18)
    LG.rotate(-0.9 + down * 0.75)
    LG.setColor(1, 1, 1, 1)
    LG.draw(hammer, -0.92 * hammer:getWidth() * hs, -0.92 * hammer:getHeight() * hs, 0, hs, hs)
    LG.pop()
    if beat > 0.5 and beat < 0.62 then                      -- 내려찍는 순간 금빛·백색 불티
        for i = 1, 4 do
            local a = -math.pi / 2 + (i - 2.5) * 0.5
            Draw.set_color(i % 2 == 0 and C.gold or { 1, 1, 1 }, 1 - (beat - 0.5) * 8)
            LG.circle("fill", fx + math.cos(a) * 18, top + math.sin(a) * 14, 1.8, 6)
        end
    end
end

-- 결과 확률 막대: 성공 · 유지 · 하락 · 파괴 비율대로 칸을 나눈다
function FurnaceView.draw_odds(odds, x, y, w, h)
    Draw.set_color(INK)
    LG.rectangle("fill", x - 1, y - 1, w + 2, h + 2, 3, 3)
    local cx = x
    for _, key in ipairs(ODDS_ORDER) do
        local part = odds[key] * w
        if part > 0.5 then
            Draw.set_color(ODDS[key])
            LG.rectangle("fill", cx, y, part, h)
            cx = cx + part
        end
    end
end

-- 확률 수치 한 줄: 성공 · (유지 또는 하락) · 파괴 — 0% 인 칸은 흐리게
local function draw_odds_labels(odds, x, y, w)
    local parts = { { "success", odds.success } }
    if odds.keep > 0 or odds.down <= 0 then
        parts[#parts + 1] = { "keep", odds.keep }
    end
    if odds.down > 0 then
        parts[#parts + 1] = { "down", odds.down }
    end
    parts[#parts + 1] = { "destroy", odds.destroy }
    local cell = w / #parts
    for i, part in ipairs(parts) do
        local text = I18n.t("bench.forge_odds_" .. part[1], { pct = percent(part[2]) })
        Draw.label_text(text, x + (i - 1) * cell, y, cell, "left", Draw.fit_size(text, cell - 4, { SIZE.small, SIZE.tiny }),
            ODDS[part[1]], part[2] > 0 and 1 or 0.45)
    end
end

-- [심볼] 숫자 칩 (가격표 바탕) — 끝 x 를 돌려준다
local function chip(symbol, text, x, y, color)
    local font = Draw.font({ role = "ui", size = 17 })
    WorkbenchFlow.price_tag(text, SIZE.small, x + 18, y, color)
    HudSymbols.draw(symbol, x + 8, y + 10, 18)
    Draw.label_text(text, x + 20, y + 1, font:getWidth(text) + 4, "left", { role = "ui", size = 17 }, color)
    return x + 34 + font:getWidth(text)
end

-- [체크] 성공 = 내구도 100%
local function reset_line(x, y, w, color)
    HudSymbols.draw("check", x + 7, y + 8, 14)
    local text = I18n.t("bench.forge_reset")
    Draw.label_text(text, x + 18, y, w - 18, "left", Draw.fit_size(text, w - 18, FIT_LINE), color)
end

local function draw_item_panel(workshop, forge, item, info)
    local state = item:durability_state()
    Draw.label_text(I18n.t("bench.forge_durability", { pct = math.floor(item.durability + 0.5) }), info.x, info.y + 3, info.w,
        "right", "label", ItemStatus.gauge_color(item))
    local odds = forge:odds(item)
    if odds == nil then                                     -- +10 불멸 각인
        Draw.label_text(I18n.t("bench.forge_immortal"), info.x, info.y + 34, info.w, "left",
            Draw.fit_size(I18n.t("bench.forge_immortal"), info.w, { { role = "ui", size = 22 }, "button", SIZE.small }), C.gold)
        Draw.label_text(I18n.t("bench.forge_immortal_note"), info.x, info.y + 66, info.w, "left", SIZE.small, C.text_dim)
        return
    end
    local tier = ForgeTier.of(item.level + 1)
    local step = I18n.t("bench.forge_step", { from = item.level, to = item.level + 1 })
    Draw.label_text(step, info.x, info.y + 24, 120, "left", { role = "ui", size = 24 }, tier and tier.color or C.text)
    local gold, stones = forge:cost(item)
    local x = chip("coin", tostring(gold), info.x + 110, info.y + 30, workshop.gold < gold and C.danger or C.gold)
    if stones > 0 then
        x = chip("whetstone", tostring(stones), x + 2, info.y + 30, workshop.tempering_stones < stones and C.danger or C.stone)
        Draw.label_text(I18n.t("bench.forge_have", { have = workshop.tempering_stones }), x - 4, info.y + 33, info.x + info.w - x + 4,
            "left", "label", C.text_dim)
    end
    FurnaceView.draw_odds(odds, info.x, info.y + 62, info.w, 12)
    draw_odds_labels(odds, info.x, info.y + 80, info.w)
    reset_line(info.x, info.y + 106, info.w, state == "broken" and C.danger or C.link_boost)
end

-- 실패하면 어떻게 되나: 없음(안전) · 유지 · 하락 · 파괴 위험
local function fail_kind(spec)
    return spec.fail == nil and "success" or (spec.fail == "risk" and "destroy" or spec.fail)
end

local function draw_empty_panel(forge, info)
    local hint = I18n.t("bench.furnace_drop")
    Draw.label_text(hint, info.x, info.y + 26, info.w, "left", Draw.fit_size(hint, info.w, FIT_LINE), C.text_dim)
    local chances, n = forge:chances(), #FORGE.levels
    local top, bottom = info.y + 48, info.y + 84               -- 미니 막대그래프: 높이 = 성공률, 색 = 실패 결과
    local cell = info.w / n
    for i, spec in ipairs(FORGE.levels) do
        local x, h = info.x + (i - 1) * cell, (bottom - top) * chances[i]
        Draw.set_color(INK)
        LG.rectangle("fill", x + 2, top - 1, cell - 4, bottom - top + 2, 2, 2)
        Draw.set_color(ODDS[fail_kind(spec)])
        LG.rectangle("fill", x + 3, bottom - h, cell - 6, h, 2, 2)
        Draw.text("+" .. i, x, bottom + 1, cell, "center", 11, C.text_dim)
    end
    local x = info.x                                         -- 색 범례
    for _, key in ipairs(ODDS_ORDER) do
        local text = I18n.t("bench.furnace_legend_" .. key)
        Draw.set_color(ODDS[key])
        LG.rectangle("fill", x, info.y + 100, 9, 9, 2, 2)
        Draw.label_text(text, x + 12, info.y + 97, 70, "left", SIZE.tiny, C.text)
        x = x + 18 + Draw.font(SIZE.tiny):getWidth(text)
    end
    reset_line(info.x, info.y + 116, info.w, C.link_boost)
end

function FurnaceView.draw(workshop, input, time, ambient)
    local section = DAY.furnace_section
    local forge = workshop.forge
    local progress = forge:progress()
    Frame.inset(section.x, section.y, section.w, section.h, 10, FURNACE_FILL)
    local x, y, w, h = Slots.rect("furnace", 1)
    local heat = 0.25 + 0.08 * math.sin(time * 3) + (progress or 0) * 0.6
    local shake = progress and math.sin(time * 70) * 4 * progress or 0
    LG.push()
    LG.translate(shake, 0)
    slot_frame(input)
    LG.setBlendMode("add")
    Draw.set_color(C.furnace, heat * 0.8)
    LG.rectangle("fill", x + 8, y + h * 0.58, w - 16, h * 0.36, 8, 8)
    Draw.set_color(C.furnace, heat * 0.35)
    LG.circle("fill", x + w / 2, y + h * 0.72, w * 0.5, 32)
    LG.setBlendMode("alpha")
    draw_anvil(x, y, w, h)
    local _, _, _, _, fx, fy, fw = FurnaceView.anvil_box(x, y, w, h)
    local size = DAY.furnace_slot.item_size                    -- 칸 정중앙(작업면 가운데) 위에 세운다
    local item = forge:furnace_item()
    if item ~= nil and not input:is_dragging(item) then
        draw_seat(fx, fy, fw, size, heat)
        ItemRenderer.draw(item, fx, fy - size * ART.anvil.rest + (ambient and ambient:hop(item) or 0), size, { time = time })
    end
    draw_hammer(x, y, w, fx, fy, progress, time)
    LG.pop()

    local info = DAY.furnace_info
    Draw.text(I18n.t("bench.furnace"), info.x, info.y, info.w, "left", "item_name", C.furnace)
    if progress ~= nil then
        Draw.label_text(I18n.t("bench.forging"), info.x, info.y + 30, info.w, "left", "button", C.accent)
        Draw.bar(info.x, info.y + 112, info.w, 10, progress, C.furnace)
    elseif item == nil then
        draw_empty_panel(forge, info)
    else
        draw_item_panel(workshop, forge, item, info)
    end
end

return FurnaceView

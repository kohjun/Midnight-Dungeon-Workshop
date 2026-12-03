-- ui/TunePanelSfx.lua
-- --tune [효과음] 탭 (개발 도구 — 배포 빌드에서 빠진다): 효과음 · 루프 44개를 지터 분류별로 나열(휠 스크롤).
-- 줄을 누르면 고르고 지금 설정으로 한 번 재생(Audio.preview). 아래에 고른 소리의 볼륨 · 지터 배율 슬라이더(분류에 지터가 있을 때만),
-- 맨 위 [오디오 파일 다시 읽기] = Audio.reload() — assets/sfx_custom/<이름>.ogg|wav 교체 파일을 재시작 없이 듣는다.
-- 고른 소리의 시안 줄: [현재] = 지금 읽힌 소리 · [A] [B] = tools/sfx_drafts/<id>/<이름>.wav (tools/generate_sfx_drafts.py) ·
-- [C]~[F] = ElevenLabs 후보 (tools/process_eleven_sfx.py — C 가 지금 sfx_custom 에 깔린 것) 를
-- 그 소리의 볼륨 · 지터로 들어 보고, [이 소리에 적용] = host.apply_sound 가 assets/sfx_custom/ 로 복사 · [기본으로] = 교체 파일 삭제.

local I18n = require("systems.I18n")
local Audio = require("systems.Audio")
local AudioBank = require("systems.AudioBank")
local AudioJitter = require("systems.AudioJitter")
local TuneOverrides = require("systems.TuneOverrides")
local Viewport = require("core.Viewport")
local Draw = require("ui.Draw")
local W = require("ui.TunePanelWidgets")
local AUDIO = require("data.audio")
local SCHEMA = require("data.tune_schema")
local UI = require("data.ui")

local Sfx = {}

local LG = love.graphics
local C = UI.color
local LINE_H = 19
local DETAIL_H = 112
local DRAFT_ROOT = "tools/sfx_drafts"

-- 시안 폴더 id 목록 (정렬)
function Sfx.drafts()
    local list = {}
    for _, name in ipairs(love.filesystem.getDirectoryItems(DRAFT_ROOT)) do
        if love.filesystem.getInfo(DRAFT_ROOT .. "/" .. name, "directory") ~= nil then
            list[#list + 1] = name
        end
    end
    table.sort(list)
    return list
end

function Sfx.draft_path(draft, name)
    return DRAFT_ROOT .. "/" .. draft .. "/" .. name .. ".wav"
end

-- 분류 순서대로 { kind = "category" | "sound", id, table("sfx" | "loops") }
local function entries()
    local by_category = {}
    for _, kind in ipairs({ "sfx", "loops" }) do
        for name, spec in pairs(AUDIO[kind]) do
            local category = spec.category or "ui"
            by_category[category] = by_category[category] or {}
            table.insert(by_category[category], { kind = "sound", id = name, table = kind, spec = spec })
        end
    end
    local list = {}
    for _, category in ipairs(AUDIO.category_order) do
        local sounds = by_category[category]
        if sounds ~= nil then
            table.sort(sounds, function(a, b) return a.id < b.id end)
            list[#list + 1] = { kind = "category", id = category }
            for _, sound in ipairs(sounds) do
                list[#list + 1] = sound
            end
        end
    end
    return list
end
Sfx.entries = entries

local function areas(area)
    local w1, w2 = 166, 134
    local reload = W.rect(area.x, area.y, w1, 24)
    local mode = W.rect(area.x + w1 + 6, area.y, w2, 24)
    local folder = W.rect(area.x + w1 + w2 + 12, area.y, area.w - w1 - w2 - 12, 24)
    local list = W.rect(area.x, area.y + 30, area.w, area.h - 30 - DETAIL_H - 6)
    local detail = W.rect(area.x, area.y + area.h - DETAIL_H, area.w, DETAIL_H)
    return reload, mode, folder, list, detail
end

local function jitter_text(category)
    local spec = AUDIO.categories[category]
    if spec == nil or spec.jitter == false then
        return I18n.t("tune.sfx.no_jitter")
    end
    return string.format("%.2f~%.2f | %.2f~%.2f", spec.pitch[1], spec.pitch[2], spec.volume[1], spec.volume[2])
end

local function as_set(list)
    local set = {}
    for _, name in ipairs(list or {}) do
        set[name] = true
    end
    return set
end

function Sfx.max_scroll(area)
    local _, _, _, list = areas(area)
    return math.max(0, #entries() * LINE_H - list.h)
end

local function draw_list(panel, list)
    local stats = Audio.stats()
    local custom, missing = as_set(stats.custom), as_set(stats.missing)
    Draw.set_color(W.BG, 0.6)
    LG.rectangle("fill", list.x, list.y, list.w, list.h, 4, 4)
    Viewport.set_scissor(list.x, list.y, list.w, list.h)
    for i, entry in ipairs(entries()) do
        local y = list.y + (i - 1) * LINE_H - panel.sfx_scroll
        if y > list.y - LINE_H and y < list.y + list.h then
            if entry.kind == "category" then
                Draw.text(I18n.t("tune.categories." .. entry.id), list.x + 6, y + 2, 140, "left", W.LABEL, C.gold)
                Draw.text(jitter_text(entry.id), list.x + 150, y + 2, list.w - 156, "right", W.SMALL, C.text_dim)
            else
                local row = W.rect(list.x, y, list.w, LINE_H)
                local hot = W.inside(row, panel.px, panel.py) and W.inside(list, panel.px, panel.py)
                if panel.sound == entry.id then
                    Draw.set_color(C.gold, 0.22)
                    LG.rectangle("fill", row.x, row.y, row.w, row.h)
                elseif hot then
                    Draw.set_color(C.text, 0.08)
                    LG.rectangle("fill", row.x, row.y, row.w, row.h)
                end
                local tag = custom[entry.id] and I18n.t("tune.sfx.custom")
                    or (missing[entry.id] and I18n.t("tune.sfx.missing") or I18n.t("tune.sfx.builtin"))
                local prefix = (panel.sound == entry.id or hot) and "▶ " or "  "
                Draw.text(prefix .. entry.id, list.x + 8, y + 2, list.w - 140, "left", W.SMALL,
                    missing[entry.id] and C.text_disabled or C.text)
                Draw.text(tag, list.x + list.w - 146, y + 2, 82, "right", W.SMALL,
                    custom[entry.id] and C.good or C.text_disabled)
                Draw.text(W.format(entry.spec.volume, 0.01), list.x + list.w - 60, y + 2, 54, "right", W.SMALL, C.text_dim)
            end
        end
    end
    Viewport.set_scissor()
end

local function selected(panel)
    for _, entry in ipairs(entries()) do
        if entry.kind == "sound" and entry.id == panel.sound then
            return entry
        end
    end
    return nil
end

-- 시안 줄: [현재] [A] [B] … · [이 소리에 적용] · [기본으로] — 시안 폴더가 많으면(A · B 가공 시안 + C~F ElevenLabs 후보)
-- 칸 폭을 줄여 [이 소리에 적용] 왼쪽에 다 들어가게 한다
local function draft_buttons(detail, entry)
    local buttons = { { id = nil, rect = W.rect(detail.x, detail.y + 22, 58, 24), label = I18n.t("tune.sfx.current") } }
    if entry.table == "sfx" then
        local drafts = Sfx.drafts()
        local step = math.min(40, math.floor((detail.w - 202 - 4 - 62) / math.max(1, #drafts)))
        for i, id in ipairs(drafts) do
            if love.filesystem.getInfo(Sfx.draft_path(id, entry.id)) ~= nil then
                buttons[#buttons + 1] = { id = id, rect = W.rect(detail.x + 62 + (i - 1) * step, detail.y + 22, step - 4, 24),
                    label = id:upper() }
            end
        end
    end
    local apply = W.rect(detail.x + detail.w - 202, detail.y + 22, 110, 24)
    local clear = W.rect(detail.x + detail.w - 88, detail.y + 22, 88, 24)
    return buttons, apply, clear
end

local function detail_rows(detail, entry)
    local rows = { { path = "audio." .. entry.table .. "." .. entry.id .. ".volume", label = "tune.sfx.volume", spec = SCHEMA.sfx.volume } }
    if entry.table == "sfx" and AudioJitter.range({ category = entry.spec.category }) ~= nil then
        rows[2] = { path = "audio.sfx." .. entry.id .. ".jitter", label = "tune.sfx.jitter", spec = SCHEMA.sfx.jitter, fallback = 1 }
    end
    for i, row in ipairs(rows) do
        row.rect = W.rect(detail.x, detail.y + 52 + (i - 1) * W.ROW, detail.w, W.ROW)
    end
    return rows
end

function Sfx.draw(panel, area)
    local reload, mode, folder, list, detail = areas(area)
    local custom_on = AudioBank.custom_enabled()
    W.button(reload, I18n.t("tune.sfx.reload"), { hot = W.inside(reload, panel.px, panel.py) })
    W.button(mode, I18n.t(custom_on and "tune.sfx.mode_custom" or "tune.sfx.mode_default"),
        { ok = custom_on, hot = W.inside(mode, panel.px, panel.py) })
    W.button(folder, I18n.t("tune.open_folder"), { hot = W.inside(folder, panel.px, panel.py) })
    draw_list(panel, list)
    local entry = selected(panel)
    if entry == nil then
        Draw.set_color(W.BG, 0.6)
        LG.rectangle("fill", detail.x, detail.y, detail.w, detail.h, 4, 4)
        Draw.text(I18n.t("tune.sfx.pick_hint"), detail.x + 10, detail.y + 38, detail.w - 20, "center", W.LABEL, C.gold)
        Draw.text(I18n.t("tune.sfx.folder_hint"), detail.x + 10, detail.y + 64, detail.w - 20, "center", W.SMALL, C.text_dim)
        return
    end
    local path, custom = AudioBank.path(entry.id, entry.spec)
    local short = path:match("[^/]+$") or path
    local status_line = panel.sfx_draft ~= nil
        and I18n.t("tune.sfx.draft_ready", { id = panel.sfx_draft:upper() })
        or I18n.t(custom and "tune.sfx.active_custom" or "tune.sfx.active_default", { name = entry.id, file = short })
    Draw.text(status_line, detail.x, detail.y + 2, detail.w, "left", W.SMALL,
        panel.sfx_draft ~= nil and W.CHANGED or (custom and C.good or C.text_dim))
    local buttons, apply, clear = draft_buttons(detail, entry)
    for _, button in ipairs(buttons) do
        W.button(button.rect, button.label, { active = button.id == panel.sfx_draft, hot = W.inside(button.rect, panel.px, panel.py) })
    end
    W.button(apply, I18n.t("tune.sfx.apply"), { active = panel.sfx_draft ~= nil, dim = panel.sfx_draft == nil,
        hot = panel.sfx_draft ~= nil and W.inside(apply, panel.px, panel.py) })
    W.button(clear, I18n.t("tune.sfx.clear"), { dim = not custom, hot = custom and W.inside(clear, panel.px, panel.py) })
    for _, row in ipairs(detail_rows(detail, entry)) do
        local value = TuneOverrides.get(row.path)
        local default = TuneOverrides.default(row.path)
        W.slider(row.rect, I18n.t(row.label), value == nil and row.fallback or value, default == nil and row.fallback or default,
            row.spec, panel:dragging(row.path) or W.inside(row.rect, panel.px, panel.py))
    end
end

function Sfx.press(panel, area, x, y)
    local reload, mode, folder, list, detail = areas(area)
    if W.inside(reload, x, y) then
        local stats = Audio.reload()
        panel:toast(I18n.t("tune.sfx.reloaded", { custom = #stats.custom }))
        return true
    elseif W.inside(mode, x, y) then
        local next_on = not AudioBank.custom_enabled()
        AudioBank.set_custom_enabled(next_on)
        local stats = Audio.reload()
        panel:toast(I18n.t(next_on and "tune.sfx.toggled_on" or "tune.sfx.toggled_off", { custom = #stats.custom }))
        return true
    elseif W.inside(folder, x, y) then
        panel:open_folder(AUDIO.custom.dir)
        return true
    end
    if W.inside(list, x, y) then
        local index = math.floor((y - list.y + panel.sfx_scroll) / LINE_H) + 1
        local entry = entries()[index]
        if entry ~= nil and entry.kind == "sound" then
            panel.sound, panel.sfx_draft = entry.id, nil
            Audio.preview(entry.id)
        end
        return true
    end
    local entry = selected(panel)
    if entry ~= nil then
        local buttons, apply, clear = draft_buttons(detail, entry)
        for _, button in ipairs(buttons) do
            if W.inside(button.rect, x, y) then
                panel.sfx_draft = button.id
                if button.id == nil then
                    Audio.preview(entry.id)
                else
                    Audio.preview_file(entry.id, Sfx.draft_path(button.id, entry.id))
                end
                return true
            end
        end
        if W.inside(apply, x, y) and panel.sfx_draft ~= nil then
            panel:apply_sound(entry.id, panel.sfx_draft)
            return true
        elseif W.inside(clear, x, y) then
            panel:clear_sound(entry.id)
            return true
        end
        for _, row in ipairs(detail_rows(detail, entry)) do
            if W.inside(row.rect, x, y) then
                panel:start_drag(row.path, row.rect, row.spec, x, function()
                    Audio.preview(entry.id)
                end)
                return true
            end
        end
    end
    return W.inside(area, x, y)
end

return Sfx

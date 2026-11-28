-- ui/TunePanelPostFx.lua
-- --tune [후처리] 탭 (개발 도구 — 배포 빌드에서 빠진다): 마스터 ON/OFF · 효과 4종(비네트 · 색보정 · 글로우 · 패링 색수차)마다
-- 머리줄 + ON/OFF 버튼 · 슬라이더(data/tune_schema.lua 의 post_fx), 아래 [패링 색수차 테스트] · [기본값 복원].
-- 값은 data/post_fx.lua 표에 바로 들어가고(systems/TuneOverrides — 다음 프레임부터 ui/PostFx 가 셰이더에 보낸다),
-- [현재 값 저장]이 다른 탭과 함께 data/tune_overrides.lua 에 남긴다. 이 패널 자체는 후처리 바깥에서 그린다.

local I18n = require("systems.I18n")
local TuneOverrides = require("systems.TuneOverrides")
local SysPostFx = require("systems.PostFx")
local PostFx = require("ui.PostFx")
local Draw = require("ui.Draw")
local W = require("ui.TunePanelWidgets")
local SCHEMA = require("data.tune_schema").post_fx
local UI = require("data.ui")

local TunePostFx = {}

local C = UI.color
local TOGGLE_W = 62
local GAP = 4

-- 화면 줄 목록: 마스터 · 그룹 머리(토글) · 슬라이더 · 아래 버튼 두 개
function TunePostFx.rows(area)
    local rows, y = {}, area.y + W.ROW
    rows[1] = { kind = "master", rect = W.rect(area.x, y, area.w, W.ROW), toggle = W.rect(area.x + area.w - TOGGLE_W, y, TOGGLE_W, W.ROW - 3) }
    y = y + W.ROW + GAP
    for _, group in ipairs(SCHEMA.groups) do
        rows[#rows + 1] = { kind = "group", group = group, rect = W.rect(area.x, y, area.w, W.ROW),
            toggle = W.rect(area.x + area.w - TOGGLE_W, y, TOGGLE_W, W.ROW - 3) }
        y = y + W.ROW
        for _, item in ipairs(group.items) do
            rows[#rows + 1] = { kind = "item", item = item, rect = W.rect(area.x, y, area.w, W.ROW) }
            y = y + W.ROW
        end
        y = y + GAP
    end
    local half = (area.w - 8) / 2
    rows[#rows + 1] = { kind = "test", rect = W.rect(area.x, y + 4, half, 26) }
    rows[#rows + 1] = { kind = "defaults", rect = W.rect(area.x + half + 8, y + 4, half, 26) }
    return rows
end

-- 이 탭이 다루는 모든 경로 (기본값 복원)
function TunePostFx.paths()
    local list = { SCHEMA.master }
    for _, group in ipairs(SCHEMA.groups) do
        list[#list + 1] = group.toggle
        for _, item in ipairs(group.items) do
            list[#list + 1] = item.path
        end
    end
    return list
end

local function toggle_button(panel, rect, path)
    local on = TuneOverrides.get(path) == true
    local changed = TuneOverrides.default(path) ~= on
    W.button(rect, I18n.t(on and "tune.postfx.on" or "tune.postfx.off"), { ok = on, dim = not on and not changed,
        active = changed and not on, hot = W.inside(rect, panel.px, panel.py) })
end

local function status_line(area)
    local status = PostFx.status()
    local state = not SysPostFx.active() and "off" or (status.failed and "fallback" or "ready")
    local text = I18n.t("tune.postfx.status", { state = I18n.t("tune.postfx.states." .. state), w = status.w or 0, h = status.h or 0,
        chroma = string.format("%.1f", SysPostFx.chroma_radius()) })
    Draw.text(text, area.x, area.y + 3, area.w, "left", W.SMALL, state == "ready" and C.good or W.CHANGED)
end

function TunePostFx.draw(panel, area)
    status_line(area)
    for _, row in ipairs(TunePostFx.rows(area)) do
        if row.kind == "master" then
            W.heading(row.rect.x, row.rect.y, row.rect.w - TOGGLE_W - 8, I18n.t("tune.postfx.master"))
            toggle_button(panel, row.toggle, SCHEMA.master)
        elseif row.kind == "group" then
            W.heading(row.rect.x, row.rect.y, row.rect.w - TOGGLE_W - 8, I18n.t("tune.postfx.groups." .. row.group.id))
            toggle_button(panel, row.toggle, row.group.toggle)
        elseif row.kind == "item" then
            local item = row.item
            local hot = panel:dragging(item.path) or W.inside(row.rect, panel.px, panel.py)
            W.slider(row.rect, I18n.t("tune.postfx.items." .. item.label), TuneOverrides.get(item.path),
                TuneOverrides.default(item.path), item, hot)
        else
            local key = row.kind == "test" and "tune.postfx.test" or "tune.postfx.defaults"
            W.button(row.rect, I18n.t(key), { active = row.kind == "test", hot = W.inside(row.rect, panel.px, panel.py) })
        end
    end
end

function TunePostFx.press(panel, area, x, y)
    for _, row in ipairs(TunePostFx.rows(area)) do
        local path = row.kind == "master" and SCHEMA.master or (row.kind == "group" and row.group.toggle or nil)
        if path ~= nil and W.inside(row.toggle, x, y) then
            TuneOverrides.set(path, TuneOverrides.get(path) ~= true)
            return true
        elseif row.kind == "item" and W.inside(row.rect, x, y) then
            panel:start_drag(row.item.path, row.rect, row.item, x)
            return true
        elseif row.kind == "test" and W.inside(row.rect, x, y) then
            local fired = SysPostFx.trigger_chroma()
            panel:toast(fired and I18n.t("tune.postfx.fired", { radius = string.format("%.1f", SysPostFx.chroma_radius()) })
                or I18n.t("tune.postfx.need_on"))
            return true
        elseif row.kind == "defaults" and W.inside(row.rect, x, y) then
            for _, each in ipairs(TunePostFx.paths()) do
                TuneOverrides.reset(each)
            end
            SysPostFx.clear()
            PostFx.rebuild()
            panel:toast(I18n.t("tune.postfx.restored"))
            return true
        end
    end
    return false
end

return TunePostFx

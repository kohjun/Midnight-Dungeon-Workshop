-- tools/SmokePostFxTune.lua
-- SmokePostFx 의 뒤쪽 절반: --tune 오버라이드 왕복 · [후처리] 탭 · 가독성 견본 화면.
--   ① 스키마(data/tune_schema.lua 의 post_fx): 토글 경로는 true / false, 슬라이더 경로는 숫자이고 기본값이 범위 안
--   ② set(비네트 농도 · 색보정 G · 글로우 OFF) → data/post_fx.lua 표에 바로 → changed() 3개 → serialize 가 순수 Lua 표 → reset = 기본값 →
--      apply(저장한 표) = 부팅 때처럼 다시 덮어쓰기 → 그리면 글로우 패스가 꺼져 있다
--   ③ [후처리] 탭: 탭 열기 · 마스터 토글 · 비네트 토글 · 농도 슬라이더 끌기 · [패링 색수차 테스트] = 임펄스 + 알림 · [기본값 복원] = 전부 기본값
--   (--shots: smoke_postfx_off.png / smoke_postfx_on.png — 낮 공방 + 손님 이력 장부 + 유물 툴팁, smoke_tune_postfx.png — 후처리 위의 패널)

local SmokePostFxTune = {}

local function check(condition, message)
    if not condition then
        error("SmokePostFxTune: " .. message, 2)
    end
end

local POST = require("data.post_fx")
local SCHEMA = require("data.tune_schema").post_fx
local PostFx, SysPostFx = require("ui.PostFx"), require("systems.PostFx")
local TuneOverrides = require("systems.TuneOverrides")
local K = require("tools.SmokeTraceBattle").kit

local function post_fx_changes()
    local list = {}
    for _, entry in ipairs(TuneOverrides.changed()) do
        if entry.path:sub(1, 8) == "post_fx." then
            list[#list + 1] = entry
        end
    end
    return list
end

local function check_schema()
    check(type(TuneOverrides.get(SCHEMA.master)) == "boolean", "the master path is a boolean")
    for _, group in ipairs(SCHEMA.groups) do
        check(type(TuneOverrides.get(group.toggle)) == "boolean" and POST[group.id] ~= nil, group.id .. " has an ON/OFF path")
        for _, item in ipairs(group.items) do
            local value = TuneOverrides.get(item.path)
            check(type(value) == "number" and value >= item.min and value <= item.max, item.path .. " resolves inside its slider")
        end
    end
end

local function check_round_trip()
    local opacity, green = POST.vignette.opacity, POST.colorgradesimple.factors[2]
    check(TuneOverrides.set("post_fx.vignette.opacity", 0.33) and TuneOverrides.set("post_fx.colorgradesimple.factors.2", 0.9)
        and TuneOverrides.set("post_fx.glow.enabled", false), "post fx values are settable")
    check(POST.vignette.opacity == 0.33 and POST.colorgradesimple.factors[2] == 0.9 and POST.glow.enabled == false,
        "the data table takes them live")
    local list = post_fx_changes()
    check(#list == 3, "changed() lists the three post fx values")
    local saved = assert(load(TuneOverrides.serialize(list)))()
    check(saved["post_fx.vignette.opacity"] == 0.33 and saved["post_fx.colorgradesimple.factors.2"] == 0.9
        and saved["post_fx.glow.enabled"] == false, "serialize writes them as a pure Lua table")
    for _, entry in ipairs(list) do
        TuneOverrides.reset(entry.path)
    end
    check(POST.vignette.opacity == opacity and POST.colorgradesimple.factors[2] == green and POST.glow.enabled == true,
        "reset restores the post fx defaults")
    local count = TuneOverrides.apply(saved)
    check(count == 3 and POST.vignette.opacity == 0.33 and POST.glow.enabled == false, "apply puts the saved values back (boot)")
    K.render(nil, false, function() PostFx.draw(function() love.graphics.clear(0.5, 0.5, 0.5, 1) end) end)
    check(PostFx.status().enabled.glow == false and PostFx.status().enabled.vignette, "the chain follows the restored values")
    for path in pairs(saved) do
        TuneOverrides.reset(path)
    end
    check(#post_fx_changes() == 0, "back to the defaults")
end

-- 낮 공방 + 손님 이력 장부 + 작업대 유물 툴팁 (글자 가독성 견본)
local function day_scene()
    local w = require("systems.Workshop")({ difficulty = "broker" })
    w.appraisal:summon_customer()
    require("ui.Slots").set_mode_provider(function() return "day" end)
    local input, hud = require("ui.WorkshopInput")(w), require("ui.Hud")()
    input:update(0.1)
    local modal = require("ui.CustomerHistoryModal").open(w)
    modal:update(0.3, 0, 0)
    local item = w.appraisal:bench_item()
    return function()
        require("ui.Draw").clear(require("data.ui").color.background)
        require("ui.DayLayoutView").draw(w, input, 1.0)
        hud:draw(w, 1.0)
        modal:draw()
        if item ~= nil then
            require("ui.Tooltip").draw(item, nil, 955, 250, w)
        end
    end, function()
        input:destroy()
        w:destroy()
        require("ui.Slots").set_mode_provider(nil)
    end
end

local function click(StateManager, x, y)
    StateManager.dispatch("mousemoved", x, y, 0, 0, false)
    local consumed = StateManager.dev_layer().input("mousepressed", x, y, 1)
    StateManager.dispatch("mousereleased", x, y, 1, false, 1)
    return consumed
end

local function drag(StateManager, rect, from, to)
    local _, track = require("ui.TunePanelWidgets").slider_parts(rect)
    local y = rect.y + rect.h / 2
    StateManager.dispatch("mousemoved", track.x + track.w * from, y, 0, 0, false)
    StateManager.dispatch("mousepressed", track.x + track.w * from, y, 1, false, 1)
    StateManager.dispatch("mousemoved", track.x + track.w * to, y, 0, 0, false)
    StateManager.dispatch("mousereleased", track.x + track.w * to, y, 1, false, 1)
end

local function find(rows, kind, key)
    for _, row in ipairs(rows) do
        if row.kind == kind and (key == nil or (row.group and row.group.id == key) or (row.item and row.item.path == key)) then
            return row
        end
    end
end

local function check_tab(shots, draw_scene)
    local StateManager, I18n = require("core.StateManager"), require("systems.I18n")
    local TunePanel, Tab = require("ui.TunePanel"), require("ui.TunePanelPostFx")
    local panel = require("tools.DevTune").panel(love.filesystem.getSaveDirectory() .. "/smoke_postfx_overrides.lua")
    StateManager.set_dev_layer(panel:layer())
    panel:toggle()
    local tab = TunePanel.tab_rect(4)
    click(StateManager, tab.x + 10, tab.y + 10)
    check(panel.tab == "postfx", "the [Post FX] tab opens")
    local rows = Tab.rows(TunePanel.body_rect())
    local master, vignette = find(rows, "master"), find(rows, "group", "vignette")
    click(StateManager, master.toggle.x + 8, master.toggle.y + 6)
    check(POST.enabled == false and not SysPostFx.active(), "the master toggle switches post fx off")
    click(StateManager, master.toggle.x + 8, master.toggle.y + 6)
    check(POST.enabled == true, "and back on")
    click(StateManager, vignette.toggle.x + 8, vignette.toggle.y + 6)
    check(POST.vignette.enabled == false, "an effect toggle switches that pass off")
    click(StateManager, vignette.toggle.x + 8, vignette.toggle.y + 6)
    drag(StateManager, find(rows, "item", "post_fx.vignette.opacity").rect, 0.1, 0.6)
    check(POST.vignette.enabled == true and math.abs(POST.vignette.opacity - 0.48) < 0.011, "dragging the opacity slider writes it live")
    local test = find(rows, "test").rect
    click(StateManager, test.x + 10, test.y + 8)
    check(SysPostFx.chroma_active() and panel._toast ~= nil and panel._toast.text:find("px", 1, true) ~= nil,
        "[Test parry chroma] fires the impulse and says its radius")
    K.render("smoke_tune_postfx.png", shots, function() PostFx.draw(draw_scene); panel:draw() end)
    local defaults = find(rows, "defaults").rect
    click(StateManager, defaults.x + 10, defaults.y + 8)
    check(#post_fx_changes() == 0 and not SysPostFx.chroma_active() and PostFx.status().ready
        and panel._toast.text == I18n.t("tune.postfx.restored"), "[Restore defaults] resets every post fx value")
    StateManager.set_dev_layer(nil)
    love.filesystem.remove("smoke_postfx_overrides.lua")
end

function SmokePostFxTune.run(shots)
    check_schema()
    check_round_trip()
    local draw_scene, close = day_scene()
    local ok, err = pcall(function()
        TuneOverrides.set("post_fx.enabled", false)
        K.render("smoke_postfx_off.png", shots, function() PostFx.draw(draw_scene) end)
        TuneOverrides.reset("post_fx.enabled")
        K.render("smoke_postfx_on.png", shots, function() PostFx.draw(draw_scene) end)
        check(PostFx.status().ready and not PostFx.status().failed, "the day workshop draws through the chain")
        check_tab(shots, draw_scene)
    end)
    close()
    if not ok then
        error(err, 0)
    end
end

return SmokePostFxTune

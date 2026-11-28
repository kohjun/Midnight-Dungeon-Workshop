-- tools/SmokePolishPanel.lua
-- --tune 개발 도구 검사 (SmokeTest 가 SmokePolishTools 다음에 실행):
--   ① 인자: --tune · --portal master --tune · --tune --portal warden (둘 다 잡히고 DevPortal 은 --tune 앞에서 멈춘다)
--   ② 세이브: keep_saves_in_memory 가 지금 값을 그대로 이어 쓰고, 그 뒤 진행도 · 메타 · 런 저장 · 설정을 바꿔도 세이브 폴더의 실제 파일
--      (progress.txt · save_meta.lua · save_run.lua · save_settings.lua)이 1바이트도 바뀌지 않는다
--   ③ 오버라이드: 스키마의 모든 경로가 숫자로 풀리고 기본값이 슬라이더 범위 안 · apply(map) = 적용 수 / 모르는 경로 건너뜀 ·
--      문자열 거부 · 초기화 = 기본값 · 용광로 타격(ui/ForgeStrike)이 바뀐 흔들림 값을 바로 쓴다
--   ④ 패널: StateManager 개발 도구 층으로 F9 · [TUNE] 토글 · 패널 밖 클릭은 게임으로 · 세 탭 렌더 · 손맛 슬라이더 끌기 = data 표 실시간 ·
--      효과음 줄 클릭 = 고르고 재생 · 볼륨 슬라이더 · UI 탭 슬롯 고르기 · 여백 슬라이더 · 이미지/코드 토글 · [현재 값 저장] = 바뀐 항목만
--      (임시 경로 — 프로젝트 data/tune_overrides.lua 는 그대로) · [초기화] · 데모 버튼은 맞는 화면이 아니면 안내만
--   (--shots: smoke_tune_feel.png · smoke_tune_sfx.png · smoke_tune_ui.png — 낮 공방 위의 패널)

local SmokePolishPanel = {}

local function check(condition, message)
    if not condition then
        error("SmokePolishPanel: " .. message, 2)
    end
end

local SAVE_FILES = { "progress.txt", "save_meta.lua", "save_run.lua", "save_settings.lua" }
local TEMP_OVERRIDES = "smoke_tune_overrides.lua"

local function check_args()
    local DevTune, DevPortal = require("tools.DevTune"), require("tools.DevPortal")
    check(DevTune.parse({ "--tune" }) and not DevTune.parse({ "--portal", "master" }), "--tune is detected on its own")
    local combo = { "--portal", "master", "--tune" }
    check(DevTune.parse(combo) and DevPortal.parse(combo).boss == "master", "--portal master --tune keeps both")
    local swapped = { "--tune", "--portal", "warden", "lit=2" }
    local options = DevPortal.parse(swapped)
    check(DevTune.parse(swapped) and options.boss == "warden" and options.lit == 2, "--tune --portal warden lit=2 keeps both")
end

local function snapshot()
    local bytes = {}
    for _, name in ipairs(SAVE_FILES) do
        bytes[name] = love.filesystem.getInfo(name) ~= nil and love.filesystem.read(name) or false
    end
    return bytes
end

local function check_saves()
    local Settings, Progress, RunSave = require("systems.Settings"), require("systems.Progress"), require("systems.RunSave")
    local before = snapshot()
    Settings.set("sfx_volume", 41)
    require("tools.DevTune").keep_saves_in_memory()
    check(Settings.get("sfx_volume") == 41 and Settings.get("mute") == true, "memory-only keeps the values that were loaded")
    Settings.set("sfx_volume", 63)
    Progress.mark_tutorial_done()
    require("systems.MetaProgression").record_ending("relocation")
    RunSave.write({ version = RunSave.VERSION, tune = true })
    local after = snapshot()
    for _, name in ipairs(SAVE_FILES) do
        check(before[name] == after[name], "the real " .. name .. " is untouched")
    end
    Settings.set("sfx_volume", require("data.settings").options.sfx_volume.default)
    RunSave.clear()
end

local function check_overrides()
    local TuneOverrides, SCHEMA, FORGE, HERO = require("systems.TuneOverrides"), require("data.tune_schema"),
        require("data.forge"), require("data.hero")
    for _, group in ipairs(SCHEMA.feel) do
        for _, item in ipairs(group.items) do
            local value = TuneOverrides.get(item.path)
            check(type(value) == "number" and value >= item.min and value <= item.max, item.path .. " resolves inside its slider")
        end
    end
    local count, skipped = TuneOverrides.apply({ ["hero.lane.speed"] = 260, ["nowhere.at.all"] = 1, ["forge.strike"] = 3 })
    check(count == 1 and #skipped == 2 and HERO.lane.speed == 260, "apply sets known numbers and skips the rest")
    check(not TuneOverrides.set("hero.lane.speed", "fast") and HERO.lane.speed == 260, "only numbers and booleans")
    TuneOverrides.set("forge.strike.shake", 0.9)
    local shakes = {}
    local fx = { shake = function(_, v) shakes[#shakes + 1] = v end, burst = function() end, ring = function() end, flash = function() end }
    local strike = require("ui.ForgeStrike")(fx)
    strike:_impact({ success = true, x = 0, y = 0 })
    strike:destroy()
    check(shakes[1] == 0.9, "the forge strike reads the tuned shake live")
    check(#TuneOverrides.changed() == 2, "changed() lists the moved values")
    local text = TuneOverrides.serialize(TuneOverrides.changed())
    local parsed = assert(load(text))()
    check(parsed["forge.strike.shake"] == 0.9 and parsed["hero.lane.speed"] == 260, "serialize writes a pure Lua table")
    TuneOverrides.reset()
    check(HERO.lane.speed == 230 and FORGE.strike.shake == 0.28 and #TuneOverrides.changed() == 0, "reset restores the defaults")
end

-- 낮 공방 위에 패널
local function day_scene()
    local w = require("systems.Workshop")({ difficulty = "broker" })
    w.appraisal:summon_customer()
    require("ui.Slots").set_mode_provider(function() return "day" end)
    local input, hud = require("ui.WorkshopInput")(w), require("ui.Hud")()
    input:update(0.1)
    return function()
        require("ui.DayLayoutView").draw(w, input, 1.0)
        hud:draw(w, 1.0)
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
    local W = require("ui.TunePanelWidgets")
    local _, track = W.slider_parts(rect)
    local y = rect.y + rect.h / 2
    StateManager.dispatch("mousemoved", track.x + track.w * from, y, 0, 0, false)
    StateManager.dispatch("mousepressed", track.x + track.w * from, y, 1, false, 1)
    StateManager.dispatch("mousemoved", track.x + track.w * to, y, 0, 0, false)
    StateManager.dispatch("mousereleased", track.x + track.w * to, y, 1, false, 1)
end

local function check_panel(shots)
    local StateManager, TuneOverrides, I18n = require("core.StateManager"), require("systems.TuneOverrides"), require("systems.I18n")
    local TunePanel, Feel, Sfx = require("ui.TunePanel"), require("ui.TunePanelFeel"), require("ui.TunePanelSfx")
    local FORGE, AUDIO, SKIN = require("data.forge"), require("data.audio"), require("data.ui_skin")
    local K = require("tools.SmokeTraceBattle").kit
    local temp = love.filesystem.getSaveDirectory() .. "/" .. TEMP_OVERRIDES
    local project_overrides = love.filesystem.read("data/tune_overrides.lua")
    local panel = require("tools.DevTune").panel(temp)
    StateManager.set_dev_layer(panel:layer())
    StateManager.dispatch("keypressed", "f9", "f9", false)
    check(panel.visible, "F9 opens the panel")
    check(not click(StateManager, 300, 400), "clicks outside the panel reach the game")
    check(click(StateManager, TunePanel.TAG.x + 10, TunePanel.TAG.y + 8) and not panel.visible, "[TUNE] closes it")
    click(StateManager, TunePanel.TAG.x + 10, TunePanel.TAG.y + 8)
    check(panel.visible, "[TUNE] opens it again")
    local scene, close = day_scene()
    local body = TunePanel.body_rect()
    local rows = Feel.rows(body)
    local shake = nil
    for _, row in ipairs(rows) do
        if row.kind == "item" and row.item.path == "forge.strike.shake" then
            shake = row
        end
    end
    drag(StateManager, shake.rect, 0.1, 1.0)
    check(FORGE.strike.shake == 1.5, "dragging a feel slider writes the data table live")
    click(StateManager, rows[1].test.x + 5, rows[1].test.y + 5)
    check(panel._toast ~= nil and panel._toast.text == I18n.t("tune.demo.need_day"), "a demo outside its screen only says where it works")
    K.render("smoke_tune_feel.png", shots, function() scene() panel:draw() end)

    click(StateManager, TunePanel.tab_rect(2).x + 10, TunePanel.tab_rect(2).y + 10)
    check(panel.tab == "sfx", "the SFX tab opens")
    local index = nil
    for i, entry in ipairs(Sfx.entries()) do
        if entry.id == "forge_strike" then
            index = i
        end
    end
    local played = require("systems.Audio").stats().played.forge_strike or 0
    panel.sfx_scroll = math.max(0, (index - 1) * 19 - 100)                  -- 목록을 내려 그 줄을 보이게 (소리가 늘어도)
    click(StateManager, body.x + 40, body.y + 30 + (index - 1) * 19 - panel.sfx_scroll + 8)
    check(panel.sound == "forge_strike", "clicking a sound row selects it")
    check(love.audio == nil or #require("systems.Audio").stats().missing > 0
        or (require("systems.Audio").stats().played.forge_strike or 0) > played, "clicking a sound row plays it")
    drag(StateManager, { x = body.x, y = body.y + body.h - 112 + 52, w = body.w, h = 23 }, 0.5, 0)
    check(AUDIO.sfx.forge_strike.volume == 0, "the volume slider writes the sound's volume")
    click(StateManager, body.x + 166 + 20, body.y + 8)
    check(not require("systems.AudioBank").custom_enabled(), "the custom SFX toggle switches custom sounds off")
    click(StateManager, body.x + 166 + 20, body.y + 8)
    check(require("systems.AudioBank").custom_enabled(), "the custom SFX toggle switches custom sounds back on")
    K.render("smoke_tune_sfx.png", shots, function() scene() panel:draw() end)

    click(StateManager, TunePanel.tab_rect(3).x + 10, TunePanel.tab_rect(3).y + 10)
    local Skin = require("ui.TunePanelSkin")
    click(StateManager, body.x + 40, body.y + Skin.LIST_TOP + Skin.LINE_H + 8)
    check(panel.tab == "ui" and panel.slot == "tooltip_frame", "the UI tab selects skin slots")
    local slots = #require("data.ui_skin").order
    drag(StateManager, { x = body.x, y = body.y + Skin.LIST_TOP + Skin.LINE_H * slots + 8, w = body.w, h = 23 }, 0.2, 0.5)
    check(SKIN.slots.tooltip_frame.left == 48, "the inset slider writes the slot inset")
    local half = (body.w - 8) / 2
    click(StateManager, body.x + half + 20, body.y + 8)
    check(not require("ui.UiSkin").enabled(), "the image / code toggle switches the skin off")
    click(StateManager, body.x + half + 20, body.y + 8)
    check(require("ui.UiSkin").enabled(), "the toggle switches the skin back on")
    local vfx_y = body.y + Skin.LIST_TOP + Skin.LINE_H * slots + 8 + 23 * 5 + 14
    click(StateManager, body.x + 20, vfx_y)
    check(not require("ui.VfxSprites").enabled(), "the VFX toggle switches 2D VFX off")
    click(StateManager, body.x + 20, vfx_y)
    check(require("ui.VfxSprites").enabled(), "the VFX toggle switches 2D VFX back on")
    K.render("smoke_tune_ui.png", shots, function() scene() panel:draw() end)

    check(#TuneOverrides.changed() == 3, "three values moved")
    click(StateManager, TunePanel.save_rect().x + 10, TunePanel.save_rect().y + 10)
    local saved = assert(load(love.filesystem.read(TEMP_OVERRIDES)))()
    check(saved["forge.strike.shake"] == 1.5 and saved["audio.sfx.forge_strike.volume"] == 0
        and saved["ui_skin.slots.tooltip_frame.left"] == 48, "[Save values] writes only the moved values")
    check(love.filesystem.read("data/tune_overrides.lua") == project_overrides, "the project data/tune_overrides.lua is not touched")
    click(StateManager, TunePanel.reset_rect().x + 10, TunePanel.reset_rect().y + 10)
    check(#TuneOverrides.changed() == 0 and FORGE.strike.shake == 0.28 and AUDIO.sfx.forge_strike.volume == 0.9,
        "[Reset] restores every default")
    close()
    StateManager.set_dev_layer(nil)
    love.filesystem.remove(TEMP_OVERRIDES)
end

function SmokePolishPanel.run(log, shots)
    check_args()
    check_saves()
    check_overrides()
    local ok, err = pcall(check_panel, shots)
    require("core.StateManager").set_dev_layer(nil)
    require("systems.TuneOverrides").reset()
    require("ui.UiSkin").set_enabled(true)
    require("ui.VfxSprites").set_enabled(true)
    require("systems.AudioBank").set_custom_enabled(true)
    love.filesystem.remove(TEMP_OVERRIDES)
    if not ok then
        error(err, 0)
    end
    log("tune panel ok (--tune / --portal master --tune args, memory-only saves leave the real files byte-identical, overrides "
        .. "apply/skip/reset and reach the forge strike live, F9/[TUNE] toggle, feel/SFX/UI tabs drive data tables, save writes "
        .. "only moved values, reset restores)")
end

return SmokePolishPanel

-- tools/SmokePolishTools.lua
-- 마감 기반 도구 검사 (SmokeTest 가 SmokeLocaleAudit 다음에 실행 — --tune 패널은 tools/SmokePolishPanel):
--   ① 9-슬라이스 스킨: 빈 스킨 폴더면 UiSkin 이 그리지 않고(false) 공용 그림(패널 · 칸 · 버튼 · 바 · 툴팁)이 스킨을 꺼도 켜도
--      1px 도 다르지 않다 · 임시 PNG(세이브 폴더의 smoke_skin/panel_frame.png · bar_frame.png — UiSkin.set_dir 로 그 폴더만 읽어
--      프로젝트 assets/ui 에 고른 스킨이 있어도 같은 검사)를 넣고 다시 읽으면 모서리는 그대로 ·
--      가운데만 늘어난 9-슬라이스로 Frame.panel · Draw.bar 가 이미지를 쓴다 · 아주 작은 칸에서도 칸 밖으로 안 나간다 ·
--      파일을 지우고 다시 읽으면 처음 그림과 똑같다
--   ② 효과음 지터: 분류 범위(타격 0.94~1.06 · 0.93~1.00) 안 · 팡파르 · 종 · 루프 · jitter 0 은 늘 1 · 배율 2 는 두 배 폭 ·
--      2000번 굴려도 core/RNG 상태가 그대로 · Audio.play 도 게임 난수를 쓰지 않는다
--   ③ 교체 소리: 세이브 폴더의 assets/sfx_custom/ui_click.wav 가 기본 파일보다 먼저 · Audio.reload() 뒤 교체 목록 · 지우고 다시 읽으면 원래대로
--   (--shots: smoke_ui_skin.png — 임시 스킨 견본)

local SmokePolishTools = {}

local function check(condition, message)
    if not condition then
        error("SmokePolishTools: " .. message, 2)
    end
end

local function kit()
    return require("tools.SmokeTraceBattle").kit
end

local SKIN_DIR = "smoke_skin"
local SKIN_FILES = { SKIN_DIR .. "/panel_frame.png", SKIN_DIR .. "/bar_frame.png" }
local CUSTOM_DIR = "smoke_sfx_custom"
local CUSTOM_SOUND = CUSTOM_DIR .. "/ui_click.wav"

local function remove_temp()
    for _, path in ipairs(SKIN_FILES) do
        love.filesystem.remove(path)
    end
    love.filesystem.remove(CUSTOM_SOUND)
    for _, dir in ipairs({ SKIN_DIR, CUSTOM_DIR }) do
        love.filesystem.remove(dir)             -- 세이브 폴더의 빈 폴더만 지워진다 (프로젝트 폴더는 건드릴 수 없다)
    end
end

-- 공용 그림 견본: 패널 · 오목한 칸 · 버튼 · 진행 바 · 툴팁 구분선
local function sample()
    local Frame, Draw, TooltipBox = require("ui.Frame"), require("ui.Draw"), require("ui.TooltipBox")
    local Button = require("ui.Button")
    Frame.panel(60, 60, 360, 200, { title = "Panel" })
    Frame.inset(480, 80, 90, 90, 6)
    Draw.bar(480, 200, 300, 14, 0.6, { 1, 0.8, 0.3 })
    TooltipBox.divider(60, 300, 360, { 1, 1, 1 }, 1)
    local button = Button({ x = 620, y = 80, w = 200, h = 44 }, "Button")
    button:draw()
end

-- 48x48: 모서리 12px 빨강 · 위아래 변 초록 · 좌우 변 노랑 · 가운데 파랑
local function write_skin(path)
    local data = love.image.newImageData(48, 48)
    data:mapPixel(function(x, y)
        local edge_x, edge_y = x < 12 or x >= 36, y < 12 or y >= 36
        if edge_x and edge_y then
            return 1, 0, 0, 1
        elseif edge_y then
            return 0, 1, 0, 1
        elseif edge_x then
            return 1, 1, 0, 1
        end
        return 0, 0, 1, 1
    end)
    data:encode("png", path)
end

local function pixel(data, x, y)
    local r, g, b = data:getPixel(x, y)
    return r, g, b
end

local function is(data, x, y, want)
    local r, g, b = pixel(data, x, y)
    return math.abs(r - want[1]) < 0.15 and math.abs(g - want[2]) < 0.15 and math.abs(b - want[3]) < 0.15
end

local function check_skin(shots)
    local UiSkin, NineSlice, TuneOverrides = require("ui.UiSkin"), require("ui.NineSlice"), require("systems.TuneOverrides")
    UiSkin.set_dir(SKIN_DIR)                        -- 아직 없는 폴더 = 빈 스킨
    for _, status in ipairs(UiSkin.status()) do
        check(not status.found and UiSkin.has(status.slot) == nil, "the skin folder is empty here, so " .. status.slot .. " is not found")
    end
    check(not UiSkin.draw("panel_frame", 0, 0, 10, 10) and not UiSkin.bar(0, 0, 10, 4, 0.5, { 1, 1, 1 }),
        "without images the skin draws nothing and callers keep their code drawing")
    local base = kit().render(nil, false, sample):getString()
    UiSkin.set_enabled(false)
    check(kit().render(nil, false, sample):getString() == base, "an empty skin folder draws exactly the code fallback")
    UiSkin.set_enabled(true)

    love.filesystem.createDirectory(SKIN_DIR)
    for _, path in ipairs(SKIN_FILES) do
        write_skin(path)
    end
    for _, side in ipairs({ "left", "right", "top", "bottom" }) do
        TuneOverrides.set("ui_skin.slots.panel_frame." .. side, 12)
    end
    TuneOverrides.set("ui_skin.slots.panel_frame.scale", 1)
    TuneOverrides.set("ui_skin.slots.bar_frame.left", 12)
    TuneOverrides.set("ui_skin.slots.bar_frame.right", 12)
    TuneOverrides.set("ui_skin.slots.bar_frame.scale", 1)
    UiSkin.reload()
    check(UiSkin.has("panel_frame") ~= nil and UiSkin.has("bar_frame") ~= nil and UiSkin.has("btn_normal") == nil,
        "a reload picks up the new slot images only")
    local data = kit().render("smoke_ui_skin.png", shots, function()
        require("ui.Draw").clear({ 0, 0, 0 })
        sample()
        love.graphics.setColor(1, 1, 1, 1)
        NineSlice.draw(UiSkin.has("panel_frame"), 900, 400, 10, 10, { left = 12, right = 12, top = 12, bottom = 12 }, 1)
    end)
    -- Frame.panel(60, 60, 360, 200) → 스킨 칸 (57, 57, 366, 206): 모서리 12px 그대로 · 변은 늘이고 · 가운데는 양쪽으로
    check(is(data, 62, 62, { 1, 0, 0 }) and is(data, 417, 257, { 1, 0, 0 }), "nine-slice corners stay unscaled")
    check(is(data, 110, 62, { 0, 1, 0 }) and is(data, 240, 256, { 0, 1, 0 }) and is(data, 62, 160, { 1, 1, 0 })
        and is(data, 240, 160, { 0, 0, 1 }),
        "edges stretch along one axis and the centre fills the rest")
    check(not is(data, 74, 74, { 1, 0, 0 }), "the corner is exactly the 12px inset, not scaled up")
    check(is(data, 777, 206, { 1, 0, 0 }) or is(data, 777, 206, { 1, 1, 0 }), "Draw.bar uses bar_frame when it exists")
    check(is(data, 903, 403, { 1, 0, 0 }) and is(data, 908, 408, { 1, 0, 0 }) and select(1, pixel(data, 912, 412)) < 0.1,
        "a 10px target shrinks the corners and stays inside its box")
    remove_temp()
    TuneOverrides.reset()
    UiSkin.reload()
    check(kit().render(nil, false, sample):getString() == base, "removing the images restores the code drawing exactly")
    UiSkin.set_dir(nil)
end

-- 16비트 모노 PCM WAV (짧은 사인파)
local function wav_bytes(samples)
    local function u16(n)
        return string.char(n % 256, math.floor(n / 256) % 256)
    end
    local function u32(n)
        return u16(n % 65536) .. u16(math.floor(n / 65536))
    end
    local body = {}
    for i = 1, samples do
        body[i] = u16(math.floor(math.sin(i * 0.25) * 6000) % 65536)
    end
    local pcm = table.concat(body)
    return "RIFF" .. u32(36 + #pcm) .. "WAVE" .. "fmt " .. u32(16) .. u16(1) .. u16(1) .. u32(22050) .. u32(44100) .. u16(2) .. u16(16)
        .. "data" .. u32(#pcm) .. pcm
end

local function same(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then
        return a == b
    end
    for k, v in pairs(a) do
        if not same(v, b[k]) then
            return false
        end
    end
    for k in pairs(b) do
        if a[k] == nil then
            return false
        end
    end
    return true
end

local function check_jitter()
    local AudioJitter, Audio, RNG, AUDIO = require("systems.AudioJitter"), require("systems.Audio"), require("core.RNG"), require("data.audio")
    local impact = AudioJitter.range({ category = "impact" })
    check(impact.pitch[1] == 0.94 and impact.pitch[2] == 1.06 and impact.volume[1] == 0.93 and impact.volume[2] == 1.0,
        "impact / hammer / parry / coin / ui jitter 0.94~1.06 pitch and 0.93~1.00 volume")
    for _, category in ipairs({ "fanfare", "bell", "voice", "loop" }) do
        check(AudioJitter.range({ category = category }) == nil and select(1, AudioJitter.roll({ category = category })) == 1,
            category .. " never jitters")
    end
    check(AudioJitter.range({ category = "impact", jitter = 0 }) == nil, "jitter 0 switches a sound off")
    local wide = AudioJitter.range({ category = "impact", jitter = 2 })
    check(math.abs(wide.pitch[1] - 0.88) < 1e-9 and math.abs(wide.pitch[2] - 1.12) < 1e-9, "jitter 2 doubles the range")
    for name, spec in pairs(AUDIO.sfx) do
        check(AUDIO.categories[spec.category] ~= nil, name .. " has a known jitter category")
    end
    local before = RNG.get_state()
    local low, high, vlow, vhigh = math.huge, -math.huge, math.huge, -math.huge
    for _ = 1, 2000 do
        local pitch, volume = AudioJitter.roll({ category = "impact" })
        low, high, vlow, vhigh = math.min(low, pitch), math.max(high, pitch), math.min(vlow, volume), math.max(vhigh, volume)
    end
    for _ = 1, 50 do
        Audio.preview("monster_hit")
        Audio.play("coin_buy")
    end
    check(low >= 0.94 and high <= 1.06 and vlow >= 0.93 and vhigh <= 1.0, "rolls stay inside the category range")
    check(low < 0.95 and high > 1.05 and vlow < 0.94, "rolls cover the range")
    check(same(before, RNG.get_state()), "audio jitter never touches the game RNG streams")
    AudioJitter.seed(42)
    local a = { AudioJitter.roll({ category = "coin" }) }
    RNG.set_seed(7)
    AudioJitter.seed(42)
    local b = { AudioJitter.roll({ category = "coin" }) }
    check(a[1] == b[1] and a[2] == b[2], "the jitter generator is its own stream (game seeds do not move it)")
    RNG.set_state(before)
end

local function check_custom(missing_assets)
    local Audio, AudioBank, AUDIO = require("systems.Audio"), require("systems.AudioBank"), require("data.audio")
    AudioBank.set_custom_dir(CUSTOM_DIR)
    local base_stats = Audio.reload()
    local loaded, bgm = base_stats.loaded, Audio.is_bgm_playing()
    love.filesystem.createDirectory(CUSTOM_DIR)
    love.filesystem.write(CUSTOM_SOUND, wav_bytes(2000))
    local path, custom = AudioBank.path("ui_click", AUDIO.sfx.ui_click)
    check(custom and path == CUSTOM_SOUND, "sfx_custom/<name>.wav wins over the default file")
    local stats = Audio.reload()
    if love.audio ~= nil then
        check(#stats.custom == 1 and stats.custom[1] == "ui_click", "Audio.reload lists the replacement")
        check(stats.loaded == (missing_assets and 1 or loaded), "reload keeps every other sound")
        check(Audio.preview("ui_click"), "the replacement plays")
        check(Audio.is_bgm_playing() == bgm, "reloading keeps the scene music going")
    end
    remove_temp()
    stats = Audio.reload()
    check(#stats.custom == 0 and stats.loaded == loaded, "deleting the replacement and reloading restores the default set")
    AudioBank.set_custom_dir(nil)
    Audio.reload()
    return #stats.missing
end

function SmokePolishTools.run(log, shots, missing_assets)
    local ok, err = pcall(function()
        check_skin(shots)
        check_jitter()
        check_custom(missing_assets)
    end)
    remove_temp()
    require("ui.UiSkin").set_dir(nil)
    require("systems.AudioBank").set_custom_dir(nil)
    require("systems.Audio").reload()
    require("systems.TuneOverrides").reset()
    if not ok then
        error(err, 0)
    end
    log("polish tools ok (9-slice skin: empty folder = identical code drawing, temp PNGs stretch edges/centre with fixed corners "
        .. "and shrink in tiny boxes; SFX jitter per category inside 0.94~1.06 / 0.93~1.00, none for fanfare/bell/loop, game RNG "
        .. "untouched; sfx_custom replacement loads first and Audio.reload restores)")
end

return SmokePolishTools

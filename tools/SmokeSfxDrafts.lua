-- tools/SmokeSfxDrafts.lua
-- 효과음 시안 검사 (tools/generate_sfx_drafts.py 가 만든 tools/sfx_drafts/<a|b> — SmokeTest 가 SmokeNightFeedback 다음에 실행):
--   ① 기본 파일(assets/sfx/)이 있는 단발 효과음(루프 제외)마다 시안 A · B 가 있고 소리로 읽힌다(길이 > 0) ·
--      새 효과음 chain_burst 가 목록 · 이벤트에 있다
--   ② --tune 효과음 탭: 소리 줄 → [A] = 시안 미리 듣기 · [이 소리에 적용] = 세이브 폴더의 assets/sfx_custom 으로 복사 →
--      Audio.reload 가 그 교체 파일을 먼저 읽는다 · [기본으로] = 지우고 다시 기본 소리. 프로젝트 assets/sfx_custom 은 건드리지 않는다
--   시안 폴더가 없으면(생성 전) 건너뛴다. --missing-assets 면 소리 장치 검사만 건너뛴다.

local SmokeSfxDrafts = {}

local function check(condition, message)
    if not condition then
        error("SmokeSfxDrafts: " .. message, 2)
    end
end

local CUSTOM = "smoke_sfx_drafts_custom"
local PROJECT_CUSTOM = "assets/sfx_custom"

local function check_files(missing_assets)
    local AUDIO, Sfx = require("data.audio"), require("ui.TunePanelSfx")
    check(AUDIO.sfx.chain_burst ~= nil and AUDIO.events["ui:chain_burst"] == "chain_burst", "chain_burst is wired to the burst event")
    local count = 0
    for name, spec in pairs(AUDIO.sfx) do
        -- 시안은 생성된 기본 소리(assets/sfx/)를 가공한 것 — 팩 원본만 있는 소리(assets/sfx_custom/ — 무기 종류별 발사음 등)는 없다
        local drafts = spec.file:find("^assets/sfx/") and { "a", "b" } or {}
        for _, draft in ipairs(drafts) do
            local path = Sfx.draft_path(draft, name)
            check(love.filesystem.getInfo(path) ~= nil, "draft " .. draft .. " exists for " .. name)
            if love.audio ~= nil and not missing_assets then
                local source = love.audio.newSource(path, "static")
                check(source:getDuration() > 0, "draft " .. draft .. " of " .. name .. " has sound")
                source:release()
            end
            count = count + 1
        end
        check(spec.category ~= nil, name .. " has a jitter category")
    end
    return count
end

local function remove_custom()
    for _, name in ipairs(love.filesystem.getDirectoryItems(CUSTOM)) do
        love.filesystem.remove(CUSTOM .. "/" .. name)
    end
    love.filesystem.remove(CUSTOM)
end

local function check_panel()
    local StateManager, Audio, AudioBank, AUDIO = require("core.StateManager"), require("systems.Audio"),
        require("systems.AudioBank"), require("data.audio")
    local TunePanel, Sfx = require("ui.TunePanel"), require("ui.TunePanelSfx")
    local project = love.filesystem.getRealDirectory(PROJECT_CUSTOM .. "/README.md")
    AudioBank.set_custom_dir(CUSTOM)
    love.filesystem.createDirectory(CUSTOM)
    local panel = require("tools.DevTune").panel(nil, love.filesystem.getSaveDirectory() .. "/" .. CUSTOM)
    panel.visible, panel.tab = true, "sfx"
    local body = TunePanel.body_rect()
    local index = nil
    for i, entry in ipairs(Sfx.entries()) do
        if entry.id == "coin_buy" then
            index = i
        end
    end
    local function click(x, y)
        panel:input("mousemoved", x, y, 0, 0)
        panel:input("mousepressed", x, y, 1)
        panel:input("mousereleased", x, y, 1)
    end
    panel.sfx_scroll = math.max(0, (index - 1) * 19 - 100)              -- 목록을 내려 그 줄을 보이게
    click(body.x + 40, body.y + 30 + (index - 1) * 19 - panel.sfx_scroll + 8)
    check(panel.sound == "coin_buy", "a sound row is selected")
    local detail_y = body.y + body.h - 112
    click(body.x + 62 + 10, detail_y + 22 + 10)
    check(panel.sfx_draft == "a", "[A] picks draft A")
    check(love.audio == nil or Audio.preview_file("coin_buy", Sfx.draft_path("a", "coin_buy")) or #Audio.stats().missing > 0,
        "draft A previews with the sound's volume and jitter")
    click(body.x + body.w - 202 + 10, detail_y + 22 + 10)
    local path, custom = AudioBank.path("coin_buy", AUDIO.sfx.coin_buy)
    check(custom and path == CUSTOM .. "/coin_buy.wav", "[Apply to sound] copies the draft into sfx_custom")
    check(love.filesystem.getRealDirectory(path) == love.filesystem.getSaveDirectory(),
        "the copy lands in the save folder, not the project")
    if love.audio ~= nil then
        local listed = false
        for _, name in ipairs(Audio.stats().custom) do
            listed = listed or name == "coin_buy"
        end
        check(listed, "the reload loads the replacement first")
    end
    click(body.x + body.w - 88 + 10, detail_y + 22 + 10)
    check(not select(2, AudioBank.path("coin_buy", AUDIO.sfx.coin_buy)), "[Default] removes the replacement")
    check(love.filesystem.getRealDirectory(PROJECT_CUSTOM .. "/README.md") == project, "the project sfx_custom folder is untouched")
    StateManager.set_dev_layer(nil)
end

function SmokeSfxDrafts.run(log, shots, missing_assets)
    if #require("ui.TunePanelSfx").drafts() == 0 then
        log("sfx drafts skipped (no tools/sfx_drafts — run python tools/generate_sfx_drafts.py)")
        return
    end
    local count = check_files(missing_assets)
    local ok, err = pcall(check_panel)
    remove_custom()
    require("systems.AudioBank").set_custom_dir(nil)
    require("systems.Audio").reload()
    if not ok then
        error(err, 0)
    end
    log("sfx drafts ok (%d draft files A/B for every one-shot sound, chain_burst wired; tune SFX tab previews a draft, applies it "
        .. "into sfx_custom and back to default)", count)
end

return SmokeSfxDrafts

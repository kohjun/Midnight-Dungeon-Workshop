-- tools/DevTune.lua
-- 개발용 실행 옵션 --tune: 사람이 게임을 켠 채로 손맛 · 효과음 · UI 스킨 값을 고르는 패널 (ui/TunePanel)을 띄운다.
-- tools/SmokeTest 의 실행 훅이 부른다 — 게임 코드에서 require 금지, 배포 빌드에는 tools/ · ui/TunePanel* 가 없다.
--   love . --tune                         : 타이틀부터 평소처럼 플레이 + F9 / 오른쪽 위 [TUNE] 패널
--   love . --portal master --tune         : 포탈 결투 바로 열기(tools/DevPortal)와 함께 (순서는 상관없다)
-- 진행도 · 메타 · 런 저장 · 환경 설정은 지금 디스크 값을 한 번 읽어 메모리로만 쓴다 — 실제 세이브 파일은 절대 바뀌지 않는다.
-- [현재 값 저장]은 기본값과 다른 항목만 프로젝트의 data/tune_overrides.lua 에 쓴다(부팅 때 systems/TuneOverrides 가 덮어쓴다).

local TuneOverrides = require("systems.TuneOverrides")

local DevTune = {}

local FLAG = "--tune"
local OVERRIDES_FILE = "data/tune_overrides.lua"

function DevTune.parse(raw_args)
    for _, value in ipairs(raw_args or {}) do
        if value == FLAG then
            return true
        end
    end
    return false
end

-- 프로젝트 폴더의 data/tune_overrides.lua 절대 경로 (퓨즈 빌드 · .love 묶음이면 nil — 쓸 곳이 없다)
function DevTune.overrides_path()
    if love.filesystem.isFused() then
        return nil
    end
    local source = love.filesystem.getSource()
    local info = source and love.filesystem.getInfo(OVERRIDES_FILE)
    if source == nil or info == nil or source:lower():match("%.love$") then
        return nil
    end
    return source .. "/" .. OVERRIDES_FILE
end

-- 바뀐 항목 목록을 path(생략하면 프로젝트의 data/tune_overrides.lua)에 쓴다. 반환: 성공 여부, 경로
function DevTune.write(list, path)
    path = path or DevTune.overrides_path()
    if path == nil then
        return false, nil
    end
    local file = io.open(path, "wb")
    if file == nil then
        print("[DEV] tune: cannot write " .. tostring(path))
        return false, path
    end
    file:write(TuneOverrides.serialize(list))
    file:close()
    print(string.format("[DEV] tune: saved %d value(s) to %s", #list, path))
    return true, path
end

-- 실제 세이브를 한 번 읽어 메모리로만 (진행도 · 메타 · 런 저장 · 환경 설정)
function DevTune.keep_saves_in_memory()
    require("systems.Progress").use_memory_only(true)
    require("systems.MetaProgression").use_memory_only(true)
    require("systems.RunSave").use_memory_only(true)
    require("systems.Settings").use_memory_only(true)
end

-- 효과음 시안 tools/sfx_drafts/<draft>/<name>.wav → 프로젝트의 assets/sfx_custom/<name>.wav (target 폴더를 주면 그곳). 성공 여부
function DevTune.apply_sound(name, draft, target)
    local source = love.filesystem.getSource()
    target = target or (not love.filesystem.isFused() and source and (source .. "/assets/sfx_custom")) or nil
    local path = "tools/sfx_drafts/" .. tostring(draft) .. "/" .. tostring(name) .. ".wav"
    if target == nil or love.filesystem.getInfo(path) == nil then
        return false
    end
    -- 기존 .ogg 교체 파일이 남아 있으면 AudioBank 가 .ogg 를 먼저 읽으므로 먼저 지운다
    os.remove(target .. "/" .. name .. ".ogg")
    local file = io.open(target .. "/" .. name .. ".wav", "wb")
    if file == nil then
        print("[DEV] tune: cannot write " .. target .. "/" .. name .. ".wav")
        return false
    end
    file:write(love.filesystem.read(path))
    file:close()
    print(string.format("[DEV] tune: sound %s <- draft %s", name, tostring(draft)))
    return true
end

-- 프로젝트 하위 에셋 폴더를 탐색기에서 연다 (assets/ui · assets/sfx_custom 등)
function DevTune.open_folder(subpath)
    if love.filesystem.isFused() then
        return false
    end
    local source = love.filesystem.getSource()
    if source == nil then
        return false
    end
    local full = (source .. "/" .. subpath):gsub("\\", "/")
    return love.system.openURL("file:///" .. full)
end

-- 그 소리의 교체 파일(.wav · .ogg)을 지운다 — 기본 소리로. 하나라도 지웠으면 true
function DevTune.clear_sound(name, target)
    local source = love.filesystem.getSource()
    target = target or (not love.filesystem.isFused() and source and (source .. "/assets/sfx_custom")) or nil
    if target == nil then
        return false
    end
    local AUDIO = require("data.audio")
    local spec = AUDIO.sfx[name] or AUDIO.loops[name] or {}
    local removed = false
    for _, ext in ipairs({ "wav", "ogg" }) do
        -- 팩 원본만 있는 소리(기본 파일 자체가 assets/sfx_custom 에 있다 — 무기 발사음 등)는 지우지 않는다
        if spec.file ~= AUDIO.custom.dir .. "/" .. name .. "." .. ext then
            removed = os.remove(target .. "/" .. name .. "." .. ext) ~= nil or removed
        end
    end
    return removed
end

-- 패널 (save_path · sound_target 을 주면 그곳에 — 스모크 테스트가 프로젝트 파일 대신 임시 경로를 쓴다)
function DevTune.panel(save_path, sound_target)
    local TunePanel = require("ui.TunePanel")
    return TunePanel({
        save = function(list) return (DevTune.write(list, save_path)) end,
        apply_sound = function(name, draft) return DevTune.apply_sound(name, draft, sound_target) end,
        clear_sound = function(name) return DevTune.clear_sound(name, sound_target) end,
        open_folder = function(subpath) return DevTune.open_folder(subpath) end,
    })
end

function DevTune.install_if_requested(raw_args)
    if not DevTune.parse(raw_args) then
        return false
    end
    DevTune.keep_saves_in_memory()
    local StateManager = require("core.StateManager")
    local default_run = love.run
    love.run = function()
        local frame = default_run()                 -- 내부에서 love.load → TitleState
        DevTune.active = DevTune.panel()
        DevTune.active.visible = true               -- --tune 으로 켰으면 패널을 바로 열어 준다 (F9 / X 로 접기)
        StateManager.set_dev_layer(DevTune.active:layer())
        print("[DEV] tune: F9 or [TUNE] top-right - saves stay in memory, [Save values] writes " .. OVERRIDES_FILE)
        return frame
    end
    return true
end

return DevTune

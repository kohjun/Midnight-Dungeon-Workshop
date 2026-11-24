-- systems/SteamBridge.lua
-- 스팀 도전과제 어댑터 (얇은 계층 — 게임 규칙은 systems/Achievements, 기록은 systems/MetaProgression 의 save_meta.lua).
-- Steamworks SDK 의 Lua 바인딩(luasteam — 배포 폴더의 실행 파일 옆에 steam_api64.dll 과 luasteam.dll 을 두면 require("luasteam")
-- 로 잡힌다)이 있고 스팀이 켜져 있을 때만 스팀에 기록한다. 없으면(개발 실행 · SDK 를 넣지 않은 빌드 · 스팀 밖 실행) 아무 일도
-- 하지 않는다 — 로컬 기록과 리본 알림(ui/FeedbackEconomy)은 SDK 와 상관없이 언제나 동작한다. 호출은 모두 pcall 로 감싼다.
--   init(api?)  : 한 번 (states/TitleState) — 바인딩을 찾고(api 를 주면 그것 — 스모크 테스트의 가짜 바인딩), Steam.init,
--                 "meta:achievement_unlocked" 구독, 프로필 동기화(Achievements.sync_profile — 도전과제 전의 프로필이 이미 이룬 것),
--                 로컬에 달성한 도전과제를 모두 스팀에 다시 기록(setAchievement 는 같은 것을 여러 번 해도 안전) → storeStats.
--                 매 프레임 runCallbacks · 종료 때 shutdown 은 core/StateManager 의 배경 서비스로 등록한다.
--   available() : 스팀에 연결되었는가 · sent(id) : 이번 실행에서 스팀에 보낸 도전과제인가 · stores() : storeStats 호출 수
--   reset()     : 테스트용 — 처음 상태로 (구독 해제)

local EventBus = require("core.EventBus")
local StateManager = require("core.StateManager")
local MetaProgression = require("systems.MetaProgression")
local Achievements = require("systems.Achievements")
local ACHIEVEMENTS = require("data.achievements")

local SteamBridge = {}

local _api, _ready, _initialized = nil, false, false
local _sent, _dirty, _stores = {}, false, 0

local function load_binding()
    local ok, api = pcall(require, "luasteam")
    return (ok and type(api) == "table") and api or nil
end

local function connect(api)
    if api == nil or type(api.init) ~= "function" or type(api.userStats) ~= "table" then
        return false
    end
    local ok, started = pcall(api.init)
    return ok and started ~= false
end

-- 도전과제 하나를 스팀에 (연결되지 않았으면 false)
local function push(id)
    local spec = ACHIEVEMENTS.list[id]
    if not _ready or spec == nil or spec.steam == nil then
        return false
    end
    local ok, done = pcall(_api.userStats.setAchievement, spec.steam)
    if ok and done ~= false then
        _sent[id], _dirty = true, true
        return true
    end
    return false
end

local function store()
    if _ready and _dirty then
        _dirty = false
        _stores = _stores + 1
        pcall(_api.userStats.storeStats)
    end
end

local SERVICE = {
    update = function()
        if _ready and type(_api.runCallbacks) == "function" then
            pcall(_api.runCallbacks)
        end
    end,
    quit = function()
        store()
        if _ready and type(_api.shutdown) == "function" then
            pcall(_api.shutdown)
        end
    end,
}

function SteamBridge.init(api)
    if _initialized then
        return _ready
    end
    _initialized = true
    _api = api or load_binding()
    _ready = connect(_api)
    print("[Steam] " .. (_ready and "connected - achievements go to Steam" or "not available - local achievements only"))
    EventBus.subscribe("meta:achievement_unlocked", function(p)
        push(p.id)
        store()
    end, { owner = SteamBridge, priority = -100 })
    Achievements.sync_profile()
    for _, id in ipairs(ACHIEVEMENTS.order) do
        if MetaProgression.has_achievement(id) then
            push(id)
        end
    end
    store()
    StateManager.add_service(SERVICE)
    return _ready
end

function SteamBridge.available()
    return _ready
end

function SteamBridge.sent(id)
    return _sent[id] == true
end

function SteamBridge.stores()
    return _stores
end

function SteamBridge.reset()
    EventBus.unsubscribe_owner(SteamBridge)
    _api, _ready, _initialized = nil, false, false
    _sent, _dirty, _stores = {}, false, 0
end

return SteamBridge

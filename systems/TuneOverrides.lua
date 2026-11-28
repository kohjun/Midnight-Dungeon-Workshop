-- systems/TuneOverrides.lua
-- 사람이 고른 손맛 값(data/tune_overrides.lua)을 data 표에 덮어쓴다 — 부팅 때 main.lua 가 한 번, --tune 패널이 실시간으로.
-- 경로 "forge.strike.shake" = require("data.forge").strike.shake (숫자 조각은 배열 인덱스). 값은 숫자 또는 true / false 만.
-- 처음 바꾸는 순간의 기본값을 기억해 두어 초기화 · "바뀐 항목만" 저장이 된다. data 파일 자체는 건드리지 않는다(저장은 tools/DevTune).
--   TuneOverrides.apply(map)        : 경로 → 값 표를 덮어쓴다 (생략하면 data/tune_overrides.lua) — 반환: 적용한 수, 건너뛴 경로 목록
--   TuneOverrides.get(path) · set(path, value) → 성공 여부 · default(path) = 기본값
--   TuneOverrides.reset(path?)      : 그 경로(없으면 전부)를 기본값으로
--   TuneOverrides.changed()         : { { path, value, default }, ... } 기본값과 다른 항목 (경로 순)
--   TuneOverrides.serialize(list)   : changed() 목록 → data/tune_overrides.lua 내용 (Lua 표 소스)

local TuneOverrides = {}

local DATA_PREFIX = "data."
local NIL = {}              -- 기본값이 nil 이었음 (선택 필드 — 소리별 jitter)
local _defaults = {}        -- path -> 처음 바꾸기 전 값

local function split(path)
    local parts = {}
    for part in tostring(path):gmatch("[^%.]+") do
        parts[#parts + 1] = tonumber(part) or part
    end
    return parts
end

-- 경로 → 담고 있는 표, 마지막 키 (없는 모듈 · 표가 아닌 중간 값이면 nil)
local function resolve(path)
    local parts = split(path)
    if #parts < 2 or type(parts[1]) ~= "string" or love.filesystem.getInfo("data/" .. parts[1] .. ".lua") == nil then
        return nil
    end
    local node = require(DATA_PREFIX .. parts[1])     -- data 모듈만 (경로 첫 조각)
    for i = 2, #parts - 1 do
        node = type(node) == "table" and node[parts[i]] or nil
    end
    if type(node) ~= "table" then
        return nil
    end
    return node, parts[#parts]
end
TuneOverrides.resolve = resolve

local function settable(current, value)
    local kind = type(value)
    return (kind == "number" or kind == "boolean") and (current == nil or type(current) == kind)
end

function TuneOverrides.get(path)
    local node, key = resolve(path)
    if node == nil then
        return nil
    end
    return node[key]
end

function TuneOverrides.default(path)
    local saved = _defaults[path]
    if saved == nil then
        return TuneOverrides.get(path)
    end
    return saved ~= NIL and saved or nil
end

function TuneOverrides.set(path, value)
    local node, key = resolve(path)
    if node == nil or not settable(node[key], value) then
        return false
    end
    if _defaults[path] == nil then
        local current = node[key]
        _defaults[path] = current == nil and NIL or current
    end
    node[key] = value
    return true
end

local function restore(path)
    local node, key = resolve(path)
    if node ~= nil then
        node[key] = TuneOverrides.default(path)
    end
    _defaults[path] = nil
end

function TuneOverrides.reset(path)
    if path ~= nil then
        if _defaults[path] ~= nil then
            restore(path)
        end
        return
    end
    local paths = {}
    for each in pairs(_defaults) do
        paths[#paths + 1] = each
    end
    table.sort(paths)
    for _, each in ipairs(paths) do
        restore(each)
    end
end

function TuneOverrides.changed()
    local list = {}
    for path in pairs(_defaults) do
        local value, default = TuneOverrides.get(path), TuneOverrides.default(path)
        if value ~= default then
            list[#list + 1] = { path = path, value = value, default = default }
        end
    end
    table.sort(list, function(a, b) return a.path < b.path end)
    return list
end

function TuneOverrides.apply(map)
    if map == nil then
        local ok, loaded = pcall(require, "data.tune_overrides")
        map = ok and type(loaded) == "table" and loaded or {}
    end
    local paths, skipped, count = {}, {}, 0
    for path in pairs(map) do
        paths[#paths + 1] = path
    end
    table.sort(paths)
    for _, path in ipairs(paths) do
        if TuneOverrides.set(path, map[path]) then
            count = count + 1
        else
            skipped[#skipped + 1] = path
            print("[Tune] skipped override " .. tostring(path))
        end
    end
    return count, skipped
end

local function literal(value)
    if type(value) == "number" then
        local text = string.format("%.6g", value)
        return text
    end
    return tostring(value)
end

function TuneOverrides.serialize(list)
    local lines = {
        "-- data/tune_overrides.lua",
        "-- 사람이 --tune 으로 고른 손맛, 효과음, UI 스킨, 화면 후처리 값 (tools/DevTune 의 [현재 값 저장]이 기본값과 다른 항목만 다시 쓴다). 로직 없음.",
        "-- 키 = \"data 모듈 이름.필드.필드\" 경로, 값 = 숫자 또는 true / false. systems/TuneOverrides 가 부팅 때(main.lua) data 표에 덮어쓴다.",
        "-- 비워 두면 모든 값이 data/ 의 기본값 그대로다. 배포 빌드에 함께 들어간다 (tools/build_windows.ps1).",
        "",
    }
    if #list == 0 then
        lines[#lines + 1] = "return {}"
    else
        lines[#lines + 1] = "return {"
        for _, entry in ipairs(list) do
            lines[#lines + 1] = string.format("    [%q] = %s,", entry.path, literal(entry.value))
        end
        lines[#lines + 1] = "}"
    end
    return table.concat(lines, "\n") .. "\n"
end

return TuneOverrides

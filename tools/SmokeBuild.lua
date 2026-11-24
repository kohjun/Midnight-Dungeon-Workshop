-- tools/SmokeBuild.lua
-- 배포 빌드 검사:
--   (a) data/version.lua 의 version 이 유의적 버전(semver "주.부.수") 문자열인지, build 가 문자열인지
--   (b) Windows 이고 에셋이 있을 때(--missing-assets 아님) tools/build_windows.ps1 -DryRun 을 프로젝트 소스 폴더에서 돌려
--       포함 목록 검증(require 대상 · 셰이더 · 글꼴 · 라이선스 · 코드에 적힌 에셋 경로)이 "[BUILD] MANIFEST OK" 로 끝나는지.
--       -DryRun 은 파일을 쓰지 않는다. 그 밖의 환경(다른 OS · 퓨즈 빌드 · 에셋 없음)은 로그만 남기고 건너뛴다.

local SmokeBuild = {}

local SCRIPT = "tools/build_windows.ps1"
local OK_MARKER = "[BUILD] MANIFEST OK"
local FAIL_MARKER = "[BUILD] MANIFEST FAIL"
local TAIL_LINES = 12

local function is_semver(text)
    if type(text) ~= "string" then
        return false
    end
    local core, rest = text:match("^(%d+%.%d+%.%d+)(.*)$")
    if core == nil then
        return false
    end
    -- 선택: -프리릴리스 · +빌드 메타데이터 (영숫자 · 점 · 하이픈)
    return rest == "" or rest:match("^[-+][%w%.%-+]+$") ~= nil
end

local function check_version(log)
    local VERSION = require("data.version")
    assert(type(VERSION) == "table", "SmokeBuild: data/version.lua must return a table")
    assert(is_semver(VERSION.version), "SmokeBuild: data/version.lua version is not semver: " .. tostring(VERSION.version))
    assert(type(VERSION.build) == "string" and VERSION.build ~= "", "SmokeBuild: data/version.lua build must be a non-empty string")
    log("build: version %s (%s)", VERSION.version, VERSION.build)
end

local function last_lines(text, count)
    local lines = {}
    for line in (text .. "\n"):gmatch("(.-)\r?\n") do
        if line ~= "" then
            lines[#lines + 1] = line
        end
    end
    local first = math.max(1, #lines - count + 1)
    return table.concat(lines, "\n", first, #lines)
end

local function check_manifest(log)
    local source = love.filesystem.getSource()
    local script = source .. "/" .. SCRIPT
    local probe = io.open(script, "r")
    if probe == nil then
        log("build: %s not found next to the source - manifest check skipped", SCRIPT)
        return
    end
    probe:close()
    local command = string.format('powershell -NoProfile -ExecutionPolicy Bypass -File "%s" -DryRun 2>&1', script)
    local handle = io.popen(command, "r")
    assert(handle ~= nil, "SmokeBuild: could not start powershell")
    local output = handle:read("*a") or ""
    handle:close()
    if output:find(FAIL_MARKER, 1, true) ~= nil or output:find(OK_MARKER, 1, true) == nil then
        error("SmokeBuild: build manifest check failed (" .. SCRIPT .. " -DryRun):\n" .. last_lines(output, TAIL_LINES))
    end
    local summary = output:match("%[BUILD%] MANIFEST OK %(([^)]*)%)") or "?"
    log("build: %s -DryRun manifest OK (%s)", SCRIPT, summary)
end

function SmokeBuild.run(log, _shots, missing_assets)
    check_version(log)
    if love.system.getOS() ~= "Windows" then
        log("build: not Windows - manifest check skipped")
        return
    end
    if missing_assets then
        log("build: --missing-assets - manifest check skipped (assets/ is moved away)")
        return
    end
    if love.filesystem.isFused() then
        log("build: fused build - manifest check skipped")
        return
    end
    check_manifest(log)
end

return SmokeBuild

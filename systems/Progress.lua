-- systems/Progress.lua
-- 영구 진행도: 클리어한 난이도(해금 판정 — 1~3단계 중 하나 클리어 → 악몽, 악몽 클리어 → 5단계 스승의 흔적 · 스승의 기록 해금은
-- systems/MasterLore 가 이 클리어 기록으로 계산하고, 읽은 기록 lore_seen 만 여기 남는다), 튜토리얼 완료 여부,
-- 계약서에 서명한 이름, 진엔딩 훈장(data/endings.lua 의 medal 엔딩을 본 기록), 포탈 결투 보스별 최고 스타일 등급(portal_style —
-- 스팀 도전과제 연동 기반, states/PortalBattleState 가 승리 때 기록), 심연 무한 모드 최고 도달 일수(best_endless_day · 그 계약
-- best_endless_contract — systems/EndlessMode.finish 가 기록). 세이브 디렉토리의 progress.txt 에 저장한다
-- (key=value 줄 — 모르는 키는 건너뛰므로 예전 파일 · 예전 버전과 서로 호환된다).
-- 장막에 가려진 계약(veiled, 5단계)은 해금 전까지 '???' 봉인 카드로 보인다 (ui/ContractCards).
-- 스모크 테스트는 use_memory_only() 로 실제 세이브를 건드리지 않는다.

local Text = require("lib.text")
local Edition = require("systems.Edition")
local DIFFICULTIES = require("data.difficulties")
local ENDINGS = require("data.endings")
local STORY = require("data.story")
local PORTAL = require("data.portal_combat")
local MASTER_LORE = require("data.master_lore")

local Progress = {}

local FILE = "progress.txt"

local _data = nil
local _persist = true

local function defaults()
    return { cleared = {}, tutorial_done = false, player_name = nil, medals = {}, portal_style = {}, best_endless_day = 0,
        best_endless_contract = nil, lore_seen = {}, story = {} }
end

local function load()
    if _data ~= nil then
        return _data
    end
    _data = defaults()
    if _persist and love.filesystem.getInfo(FILE) ~= nil then
        Progress.import(love.filesystem.read(FILE) or "")
    end
    return _data
end

-- progress.txt 내용 → 진행도 (모르는 키는 건너뛴다)
function Progress.import(text)
    _data = defaults()
    local has_story = false
    for line in tostring(text):gmatch("[^\r\n]+") do
        local key, value = line:match("^([%w_]+)=(.*)$")
        if key == "tutorial_done" then
            _data.tutorial_done = value == "1"
        elseif key == "player_name" and value ~= "" then
            _data.player_name = Text.sanitize_name(value, STORY.contract.name_max_chars)
        elseif key == "cleared" or key == "medals" or key == "lore_seen" or key == "story" then
            if key == "story" then has_story = true end
            for id in value:gmatch("[%w_]+") do
                _data[key][id] = true
            end
        elseif key == "portal_style" then                        -- warden:S,master:A
            for boss, rank in value:gmatch("([%w_]+):(%u)") do
                _data.portal_style[boss] = rank
            end
        elseif key == "best_endless_day" then
            _data.best_endless_day = math.max(0, math.floor(tonumber(value) or 0))
        elseif key == "best_endless_contract" and DIFFICULTIES.modes[value] ~= nil then
            _data.best_endless_contract = value
        end
    end
    if not has_story and _data.lore_seen.beyond_gate then _data.story.legacy_gate = true end
    return _data
end

-- 진행도 → progress.txt 내용 (정해진 순서 — 같은 진행도면 같은 글자)
function Progress.export()
    local data, cleared, medals, styles, seen = load(), {}, {}, {}, {}
    for _, id in ipairs(DIFFICULTIES.order) do
        if data.cleared[id] then
            cleared[#cleared + 1] = id
        end
    end
    for _, id in ipairs(MASTER_LORE.order) do
        if data.lore_seen[id] then
            seen[#seen + 1] = id
        end
    end
    for _, id in ipairs(ENDINGS.order) do
        if data.medals[id] then
            medals[#medals + 1] = id
        end
    end
    for _, expedition in ipairs(PORTAL.expeditions) do
        local rank = data.portal_style[expedition.boss]
        if rank ~= nil then
            styles[#styles + 1] = expedition.boss .. ":" .. rank
        end
    end
    local flags = {}
    for key in pairs(data.story) do flags[#flags + 1] = key end
    table.sort(flags)
    return string.format("tutorial_done=%s\ncleared=%s\nplayer_name=%s\nmedals=%s\nportal_style=%s\nbest_endless_day=%d\n"
        .. "best_endless_contract=%s\nlore_seen=%s\nstory=%s\n", data.tutorial_done and "1" or "0", table.concat(cleared, ","),
        data.player_name or "", table.concat(medals, ","), table.concat(styles, ","), data.best_endless_day or 0,
        data.best_endless_contract or "", table.concat(seen, ","), table.concat(flags, ","))
end

local function save()
    if not _persist then
        return
    end
    local ok, err = love.filesystem.write(FILE, Progress.export())
    if not ok then
        print("[Progress] failed to save: " .. tostring(err))
    end
end

-- 테스트용: 디스크를 읽지도 쓰지도 않는다
-- keep = true 면 지금 디스크 진행도를 한 번 읽어 메모리로 옮긴 뒤 다시는 쓰지 않는다 (--tune 개발 실행 — 실제 세이브는 그대로)
function Progress.use_memory_only(keep)
    local data = keep and load() or defaults()
    _persist = false
    _data = data
end

function Progress.is_cleared(id)
    return load().cleared[id] == true
end

function Progress.storyFlag(key)
    return load().story[key] == true
end

function Progress.addStoryFlags(keys)
    local flags, changed = load().story, false
    for _, key in ipairs(keys) do
        if not flags[key] then flags[key], changed = true, true end
    end
    if changed then save() end
    return changed
end

-- 스승의 기록(data/master_lore.lua)을 읽었는지 · 읽음 표시 (새 기록 배지 — systems/MasterLore)
function Progress.lore_seen(id)
    return load().lore_seen[id] == true
end

function Progress.mark_lore_seen(id)
    if MASTER_LORE.entries[id] ~= nil and not load().lore_seen[id] then
        _data.lore_seen[id] = true
        save()
    end
end

-- 해금 조건 난이도 id 목록 (unlock_after 는 id 하나 또는 목록 — 목록이면 하나만 클리어해도 해금)
function Progress.unlock_requirements(id)
    local mode = DIFFICULTIES.modes[id]
    assert(mode ~= nil, "Progress: unknown difficulty '" .. tostring(id) .. "'")
    local requirement = mode.unlock_after
    if requirement == nil then
        return {}
    end
    return type(requirement) == "table" and requirement or { requirement }
end

function Progress.is_unlocked(id)
    if not Edition.allows(id) then          -- 체험판: 데모 계약 밖은 본편 전용 (systems/Edition)
        return false
    end
    local requirements = Progress.unlock_requirements(id)
    if #requirements == 0 then
        return true
    end
    for _, required in ipairs(requirements) do
        if Progress.is_cleared(required) then
            return true
        end
    end
    return false
end

-- 장막에 가려진 계약이 아직 잠겨 있다 (그을린 '???' 봉인 카드로 보인다 — 5단계 스승의 흔적, 악몽 클리어 전)
function Progress.is_veiled(id)
    local mode = DIFFICULTIES.modes[id]
    return mode ~= nil and mode.veiled == true and not Progress.is_unlocked(id)
end

-- 클리어 기록. 이번에 새로 해금된 난이도 id 목록을 반환한다
function Progress.mark_cleared(id)
    local locked_before = {}
    for _, other in ipairs(DIFFICULTIES.order) do
        locked_before[other] = not Progress.is_unlocked(other)
    end
    load().cleared[id] = true
    save()
    local unlocked = {}
    for _, other in ipairs(DIFFICULTIES.order) do
        if locked_before[other] and Progress.is_unlocked(other) then
            unlocked[#unlocked + 1] = other
        end
    end
    return unlocked
end

-- 저장된 이름 (서명한 적 없으면 nil)
function Progress.player_name()
    return load().player_name
end

-- 이름 저장. 정리 후 빈 문자열이면 저장하지 않고 nil 반환
function Progress.set_player_name(name)
    local cleaned = Text.sanitize_name(name or "", STORY.contract.name_max_chars)
    if cleaned == "" then
        return nil
    end
    load().player_name = cleaned
    save()
    return cleaned
end

-- 진엔딩 훈장 (data/endings.lua 의 medal 엔딩 id)
function Progress.has_medal(id)
    return load().medals[id] == true
end

-- 본 엔딩 기록: 훈장이 걸린 엔딩이면 영구 기록한다. 이번에 처음 받은 훈장이면 true
function Progress.record_ending(id)
    local spec = id and ENDINGS.list[id]
    if spec == nil or not spec.medal or load().medals[id] then
        return false
    end
    _data.medals[id] = true
    save()
    return true
end

-- 포탈 결투 보스별 최고 스타일 등급 ("S" … "D", 없으면 nil)
function Progress.best_style(boss)
    return load().portal_style[boss]
end

-- 승리한 결투의 등급을 기록한다 (더 높을 때만). 이번에 최고 기록을 갱신했으면 true
function Progress.record_style(boss, rank)
    local ranks, data = PORTAL.style.ranks, load()
    local function order(value)
        for i, r in ipairs(ranks) do
            if r == value then
                return i
            end
        end
        return 0
    end
    if order(rank) == 0 or order(rank) <= order(data.portal_style[boss]) then
        return false
    end
    data.portal_style[boss] = rank
    save()
    return true
end

-- 심연 무한 모드 최고 도달 일수 (없으면 0) · 그 기록을 세운 계약 id
function Progress.best_endless_day()
    local data = load()
    return data.best_endless_day or 0, data.best_endless_contract
end

-- 무한 모드가 끝난 일차를 기록한다 (더 높을 때만). 이번에 최고 기록을 갱신했으면 true
function Progress.record_endless(day, contract)
    local data = load()
    if (day or 0) <= (data.best_endless_day or 0) then
        return false
    end
    data.best_endless_day, data.best_endless_contract = day, contract
    save()
    return true
end

function Progress.tutorial_done()
    return load().tutorial_done
end

function Progress.mark_tutorial_done()
    if not load().tutorial_done then
        _data.tutorial_done = true
        save()
    end
end

return Progress

-- ui/PortraitAnim.lua
-- 초상(길드 접수원 엘리나 · 손님 모험가)의 대기 생동감 — 규칙 없음 (규격 data/idle_anim.lua, 그림 규격 _research/idle_anim_spec.md).
--   ① 대기 격자 시트가 assets/anim 에 있으면 그 시트를 돌린다 (ui/SheetAtlas — 칸 바닥 가운데가 카운터 경계선에 고정):
--        PortraitAnim.clerk_sheet(pose) → 시트 id | nil ("idle" = elina_idle · 그 밖 = elina_<pose>_idle, 없으면 elina_idle)
--        PortraitAnim.guest_sheet(id)   → 시트 id | nil (guest_<id>_idle)
--        PortraitAnim.draw_sheet(sheet_id, x, bottom, size, time, opts) → 그렸으면 true (opts = { flip, alpha, key })
--   ② 시트가 없으면 호출 측이 정지 원화를 ui/IdleSwayShader 로 그리고, 그 위에 눈 깜빡임 패치를 겹친다:
--        PortraitAnim.blinking(key, time) → 지금 눈을 감았는가 (systems/BlinkTimer — 개체마다 따로, time 의 흐름으로 돌린다)
--        PortraitAnim.blink_image(name)   → blink_dir/<name>_blink.png | nil
--        PortraitAnim.draw_blink(name, key, time, paint) → 감은 순간이고 패치가 있으면 paint(image) 를 부르고 true
--   PortraitAnim.status() → { sheets, total, blinks } · reload() · set_blink_dir(dir)
-- 파일이 없거나 깨졌으면(--missing-assets 포함) 조용히 false — 호출 측의 예전 그림 그대로.

local RNG = require("core.RNG")
local SheetAnimPlayer = require("systems.SheetAnimPlayer")
local BlinkTimer = require("systems.BlinkTimer")
local SheetAtlas = require("ui.SheetAtlas")
local IDLE = require("data.idle_anim")

local PortraitAnim = {}

local LG = love.graphics
local MAX_STEP = 0.25                                   -- 창이 닫혀 있던 동안은 몰아서 돌리지 않는다
local NO_OPTS = {}

local _blink_dir = nil
local _patches = {}                                     -- name -> Image | false
local _timers = setmetatable({}, { __mode = "k" })      -- key -> { timer, at }
local _offsets = setmetatable({}, { __mode = "k" })     -- key -> 시트 시작 프레임 어긋남(초)

function PortraitAnim.clerk_sheet(pose)
    local id = (pose == nil or pose == "idle") and "elina_idle" or ("elina_" .. pose .. "_idle")
    if SheetAtlas.has(id) then
        return id
    end
    return SheetAtlas.has("elina_idle") and "elina_idle" or nil
end

function PortraitAnim.guest_sheet(id)
    local sheet = "guest_" .. tostring(id) .. "_idle"
    return SheetAtlas.has(sheet) and sheet or nil
end

-- 지금 프레임 (1부터): 개체마다 시작이 어긋난다 (같은 시트를 쓰는 둘이 똑같이 움직이지 않게)
function PortraitAnim.frame(sheet_id, time, key)
    local spec = SheetAnimPlayer.spec(sheet_id)
    if spec == nil then
        return 1
    end
    local offset = 0
    if key ~= nil then
        offset = _offsets[key]
        if offset == nil then
            offset = RNG.stream("fx"):float(0, 4)
            _offsets[key] = offset
        end
    end
    local count = SheetAnimPlayer.frame_count(spec)
    return math.floor(((time or 0) + offset) * (spec.fps or 8)) % count + 1
end

-- (x, bottom) = 칸 바닥 가운데가 놓일 자리, size = 칸 긴 변이 그려질 크기(px)
function PortraitAnim.draw_sheet(sheet_id, x, bottom, size, time, opts)
    if sheet_id == nil then
        return false
    end
    opts = opts or NO_OPTS
    return SheetAtlas.draw(sheet_id, PortraitAnim.frame(sheet_id, time, opts.key), x, bottom,
        { size = size, flip = opts.flip, alpha = opts.alpha })
end

function PortraitAnim.blinking(key, time)
    if not IDLE.blink.enabled then
        return false
    end
    local entry = _timers[key]
    if entry == nil then
        entry = { timer = BlinkTimer(), at = time }
        _timers[key] = entry
    end
    local dt = math.max(0, math.min(MAX_STEP, time - entry.at))
    entry.at = time
    return entry.timer:update(dt)
end

-- 시험용: 그 개체의 타이머
function PortraitAnim.timer(key)
    return _timers[key] and _timers[key].timer or nil
end

function PortraitAnim.blink_image(name)
    local entry = _patches[name]
    if entry == nil then
        entry = false
        local path = (_blink_dir or IDLE.blink_dir) .. "/" .. tostring(name) .. "_blink.png"
        if love.filesystem.getInfo(path, "file") ~= nil then
            local ok, image = pcall(LG.newImage, path)
            if ok then
                image:setFilter("linear", "linear")
                entry = image
            else
                print("[PortraitAnim] blink patch rejected: " .. path)
            end
        end
        _patches[name] = entry
    end
    return entry or nil
end

function PortraitAnim.draw_blink(name, key, time, paint)
    local closed = PortraitAnim.blinking(key, time)
    local image = PortraitAnim.blink_image(name)
    if not closed or image == nil then
        return false
    end
    paint(image)
    return true
end

function PortraitAnim.status()
    local found, blinks = 0, 0
    for _, id in ipairs(IDLE.order) do
        found = found + (SheetAtlas.has(id) and 1 or 0)
    end
    for _, entry in pairs(_patches) do
        blinks = blinks + (entry and 1 or 0)
    end
    return { sheets = found, total = #IDLE.order, blinks = blinks }
end

function PortraitAnim.reload()
    _patches = {}
end

function PortraitAnim.set_blink_dir(dir)
    _blink_dir = dir
    _patches = {}
end

return PortraitAnim

-- ui/IdleSwayShader.lua
-- 정지 원화의 부분 흔들림 (shaders/idle_sway.glsl — 수치 data/idle_anim.lua 의 sway). 시트가 없는 주인공 · 몬스터 · 엘리나 ·
-- 손님 원화의 머리카락 · 망토 · 옷자락만 바람에 흔든다 (그림 전체를 늘이지 않는다 · 얼굴 · 발은 고정).
--   IdleSwayShader.begin(name, key, time, kind, focus) → 셰이더를 걸었으면 true (꺼짐 · 셰이더 실패면 false — 그냥 그리면 된다)
--       name  = 원화 이름 (마스크 masks_dir/<name>_mask.png 를 찾는다 — 없으면 kind 의 기본 보호 규칙)
--       key   = 개체 (몬스터 표 · 문자열 …) — 개체마다 위상 · 주기가 달라 여럿이 똑같이 흔들리지 않는다
--       kind  = "hero" | "monster" | "elina" | "guest" · focus = 보이는 영역 { x, y, w, h } (그림 안 0~1, 생략 = 전체)
--   IdleSwayShader.finish() — begin 이 true 였을 때만
--   IdleSwayShader.active() · has_mask(name) · status() → { state("ready" | "off" | "failed"), masks }
--   IdleSwayShader.reload() · set_dirs(masks_dir) · force_failure(on) (시험용)
-- 셰이더를 못 만들면 콘솔에 한 줄 남기고 흔들림만 끈다 — 크래시 없음.

local RNG = require("core.RNG")
local IDLE = require("data.idle_anim")

local IdleSwayShader = {}

local LG = love.graphics
local PATH = "shaders/idle_sway.glsl"
local FULL = { x = 0, y = 0, w = 1, h = 1 }
local TWO_PI = math.pi * 2

local _shader, _tried, _forced = nil, false, false
local _blank = nil
local _masks = {}                                       -- name -> Image | false
local _masks_dir = nil
local _seeds = setmetatable({}, { __mode = "k" })       -- key -> { phase, rate }

local function shader()
    if _forced then
        return nil
    end
    if not _tried then
        _tried = true
        local code = love.filesystem.read(PATH)
        local ok, made = pcall(LG.newShader, code or "")
        if ok then
            _shader = made
            _blank = LG.newImage(love.image.newImageData(1, 1))
        else
            print("[IdleSwayShader] disabled - " .. tostring(made))
        end
    end
    return _shader
end

local function mask(name)
    local entry = _masks[name]
    if entry == nil then
        entry = false
        local path = (_masks_dir or IDLE.masks_dir) .. "/" .. tostring(name) .. "_mask.png"
        if love.filesystem.getInfo(path, "file") ~= nil then
            local ok, image = pcall(LG.newImage, path)
            if ok then
                image:setFilter("linear", "linear")
                entry = image
            else
                print("[IdleSwayShader] mask rejected: " .. path)
            end
        end
        _masks[name] = entry
    end
    return entry or nil
end

local function seed(key)
    local entry = _seeds[key]
    if entry == nil then
        local rng = RNG.stream("fx")
        local spread = IDLE.sway.rate_spread
        entry = { phase = rng:float(0, TWO_PI), rate = 1 + rng:float(-spread, spread) }
        _seeds[key] = entry
    end
    return entry
end

function IdleSwayShader.active()
    return IDLE.sway.enabled == true and shader() ~= nil
end

function IdleSwayShader.has_mask(name)
    return mask(name) ~= nil
end

function IdleSwayShader.begin(name, key, time, kind, focus)
    if not IdleSwayShader.active() then
        return false
    end
    local sway, effect = IDLE.sway, shader()
    local rule = sway.kinds[kind] or sway.kinds.monster
    local own = seed(key or name or kind)
    local image = name ~= nil and mask(name) or nil
    focus = focus or FULL
    effect:send("mask", image or _blank)
    effect:send("use_mask", image ~= nil and 1 or 0)
    effect:send("time", ((time or 0) * sway.speed * own.rate + own.phase) % (TWO_PI * 1000))
    effect:send("amount", sway.amplitude * sway.strength * (rule.gain or 1))
    effect:send("focus", { focus.x, focus.y, focus.w, focus.h })
    effect:send("face", rule.face)
    effect:send("face_r", rule.face_r)
    effect:send("edge", rule.edge)
    effect:send("top", rule.top)
    effect:send("ground", rule.ground)
    LG.setShader(effect)
    return true
end

function IdleSwayShader.finish()
    LG.setShader()
end

function IdleSwayShader.status()
    local count = 0
    for _, entry in pairs(_masks) do
        count = count + (entry and 1 or 0)
    end
    local state = not IDLE.sway.enabled and "off" or (shader() ~= nil and "ready" or "failed")
    return { state = state, masks = count }
end

function IdleSwayShader.reload()
    _masks = {}
end

function IdleSwayShader.set_dirs(masks_dir)
    _masks_dir = masks_dir
    _masks = {}
end

function IdleSwayShader.force_failure(on)
    _forced = on and true or false
end

return IdleSwayShader

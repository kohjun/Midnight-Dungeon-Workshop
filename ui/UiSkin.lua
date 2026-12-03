-- ui/UiSkin.lua
-- 공용 9-슬라이스 스킨 레이어 (슬롯 규격 data/ui_skin.lua, 렌더러 ui/NineSlice). assets/ui/ 에 슬롯 PNG 가 있으면 그 이미지로 그리고
-- true 를 돌려준다 — 없거나 꺼져 있으면 false 를 돌려주고, 부른 쪽이 원래 코드 그림을 그대로 그린다(--missing-assets · 빈 assets/ui = 지금 화면).
--   UiSkin.draw(slot, x, y, w, h, opts)      : 9-슬라이스 한 장 (opts.color · opts.alpha — 색을 곱한다)
--   UiSkin.button(state, x, y, w, h, alpha, tint) : 4상태 버튼 (normal · hover · pressed · disabled — 없는 상태는 btn_normal),
--                                            tint = 버튼 스타일 색 (밝은 무채색 그림에 곱한다)
--   UiSkin.bar(x, y, w, h, ratio, color)     : 진행 바 (bar_frame 필수 · bar_fill 은 있으면 색을 곱해 비율만큼 ·
--                                            높이가 gauge_frame.min_height 이상이면 원화 게이지 틀을 바깥으로 두른다)
--   UiSkin.tab(active, x, y, w, h, brightness) : 탭 리본 (tab_active · tab_inactive)
--   UiSkin.divider(x, y, w, color, alpha)    : 가로 구분선 (높이는 원본 그대로, 가운데 정렬)
--   UiSkin.has(slot) · status() · reload() · set_enabled(on) · enabled() — --tune 의 UI 탭 (인식 상태 · 다시 읽기 · 이미지/코드 토글)
--   UiSkin.set_dir(dir) · dir() — 다른 폴더를 잠깐 대신 읽는다 (스모크 테스트의 임시 스킨 — nil = data/ui_skin.lua 의 dir)
-- 처음 쓸 때 한 번 탐지하고, reload() 가 이미지 · 쿼드 캐시를 다시 만든다. 그리기 외 규칙 없음.

local NineSlice = require("ui.NineSlice")
local SKIN = require("data.ui_skin")
local THEME = require("data.ui_theme")

local UiSkin = {}

local LG = love.graphics
local _images = nil           -- slot -> Image | false
local _enabled = true
local _dir = nil              -- 시안 미리보기 폴더 (nil = SKIN.dir)

local function path_of(slot)
    local spec, dir = SKIN.slots[slot], _dir or SKIN.dir
    local path = dir .. "/" .. spec.file
    if spec.alt ~= nil and love.filesystem.getInfo(path) == nil then
        return dir .. "/" .. spec.alt     -- 예전 슬롯 이름 (임시 스킨 폴더)
    end
    return path
end

local function load()
    _images = {}
    for _, slot in ipairs(SKIN.order) do
        local path, image = path_of(slot), false
        if love.filesystem.getInfo(path) ~= nil then
            local ok, result = pcall(LG.newImage, path)
            if ok then
                result:setFilter("linear", "linear")
                image = result
            else
                print("[UiSkin] failed to load " .. path .. ": " .. tostring(result))
            end
        end
        _images[slot] = image
    end
end

-- 그 슬롯의 이미지 (없거나 꺼져 있으면 nil)
function UiSkin.has(slot)
    if not _enabled then
        return nil
    end
    if _images == nil then
        load()
    end
    return _images[slot] or nil
end

function UiSkin.draw(slot, x, y, w, h, opts)
    local image = UiSkin.has(slot)
    if image == nil then
        return false
    end
    local spec = SKIN.slots[slot]
    local color = opts and opts.color or { 1, 1, 1 }
    LG.setColor(color[1], color[2], color[3], (color[4] or 1) * (opts and opts.alpha or 1))
    local scale = spec.scale
    if spec.fit == "height" then
        scale = h / image:getHeight()
    elseif spec.fit == "contain" then
        scale = math.min(scale, h / image:getHeight(), w / image:getWidth())
    end
    NineSlice.draw(image, x, y, w, h, spec, scale)
    return true
end

function UiSkin.button(state, x, y, w, h, alpha, tint)
    local slot = "btn_" .. state
    if UiSkin.has(slot) == nil then
        slot = "btn_normal"
    end
    return UiSkin.draw(slot, x, y, w, h, { alpha = alpha, color = tint })
end

-- 굵은 바: 원화 게이지 틀의 구멍이 (x, y, w, h)에 오게 틀을 바깥으로 두른다
-- 게이지 바닥 (틀이 있고 높이가 min_height 이상일 때만 true) → 채움을 그린 뒤 gauge_frame 으로 덮는다 (ui/DawnBar 도 쓴다)
function UiSkin.gauge_track(x, y, w, h)
    if UiSkin.has("gauge_frame") == nil or h < SKIN.slots.gauge_frame.min_height then
        return false
    end
    LG.setColor(THEME.bg_void[1], THEME.bg_void[2], THEME.bg_void[3], 0.92)
    LG.rectangle("fill", x - 1, y - 1, w + 2, h + 2)
    return true
end

function UiSkin.gauge_frame(x, y, w, h)
    local image, spec = UiSkin.has("gauge_frame"), SKIN.slots.gauge_frame
    local hole, iw, ih = spec.hole, image:getDimensions()
    local k = h / (hole.bottom - hole.top)
    LG.setColor(1, 1, 1, 1)
    NineSlice.draw(image, x - hole.left * k, y - hole.top * k, w + (hole.left + iw - hole.right) * k, ih * k, spec, k)
end

local function gauge(x, y, w, h, ratio, color)
    if not UiSkin.gauge_track(x, y, w, h) then
        return false
    end
    if ratio > 0 and not UiSkin.draw("bar_fill", x, y, w * ratio, h, { color = color }) then
        LG.setColor(color[1], color[2], color[3], color[4] or 1)
        LG.rectangle("fill", x, y, w * ratio, h)
    end
    UiSkin.gauge_frame(x, y, w, h)
    return true
end

function UiSkin.bar(x, y, w, h, ratio, color)
    if UiSkin.has("bar_frame") == nil then
        return false
    end
    ratio = math.max(0, math.min(1, ratio or 0))
    if gauge(x, y, w, h, ratio, color) then
        return true
    end
    UiSkin.draw("bar_frame", x, y, w, h)
    if ratio > 0 then
        if not UiSkin.draw("bar_fill", x, y, w * ratio, h, { color = color }) then
            LG.setColor(color[1], color[2], color[3], color[4] or 1)
            LG.rectangle("fill", x, y, w * ratio, h, h / 2, h / 2)
        end
    end
    return true
end

-- 탭 리본 (활성 · 비활성 — brightness 로 호버를 밝힌다)
function UiSkin.tab(active, x, y, w, h, brightness)
    local k = brightness or 1
    return UiSkin.draw(active and "tab_active" or "tab_inactive", x, y, w, h, { color = { k, k, k } })
end

function UiSkin.divider(x, y, w, color, alpha)
    local image = UiSkin.has("divider")
    if image == nil then
        return false
    end
    local h = image:getHeight() * SKIN.slots.divider.scale
    return UiSkin.draw("divider", x, y - h / 2, w, h, { color = color, alpha = alpha })
end

-- 슬롯마다 { slot, path, found, width, height, left, right, top, bottom } (--tune 의 UI 탭)
function UiSkin.status()
    if _images == nil then
        load()
    end
    local list = {}
    for _, slot in ipairs(SKIN.order) do
        local spec, image = SKIN.slots[slot], _images[slot]
        list[#list + 1] = { slot = slot, path = path_of(slot), found = image ~= false,
            width = image and image:getWidth() or 0, height = image and image:getHeight() or 0,
            left = spec.left, right = spec.right, top = spec.top, bottom = spec.bottom }
    end
    return list
end

function UiSkin.reload()
    NineSlice.clear()
    load()
end

function UiSkin.set_dir(dir)
    _dir = dir
    UiSkin.reload()
end

function UiSkin.dir()
    return _dir or SKIN.dir
end

function UiSkin.set_enabled(on)
    _enabled = on and true or false
end

function UiSkin.enabled()
    return _enabled
end

return UiSkin

-- ui/UiArt.lua
-- HUD · 도구 원화의 받을 자리 (규격 data/ui_art.lua). 그 PNG 가 있으면 그리고 true, 없거나 깨졌거나 꺼져 있으면 false —
-- 부른 쪽이 지금의 코드 그림을 그대로 그린다 (--missing-assets · 빈 폴더 = 예전 화면).
--   UiArt.image(id)                              : 이미지 (없으면 nil)
--   UiArt.draw(id, cx, cy, size, opts)           : 한 장 그림을 긴 변 = size 로 (opts.alpha · color · rotation · ox · oy(0~1 기준점) · sx · sy)
--   UiArt.fill(id, x, y, w, h, opts)             : 한 장 그림을 칸 안에 비율 유지로 (가운데)
--   UiArt.nine(id, x, y, w, h, opts)             : 9-슬라이스 (items[id].nine)
--   UiArt.fit(id) · has(id) · status() · reload() · set_dir(dir) · set_enabled(on)
-- 처음 쓸 때 한 번 찾고 reload() 가 다시 읽는다. 그리기 외 규칙 없음.

local NineSlice = require("ui.NineSlice")
local ART = require("data.ui_art")

local UiArt = {}

local LG = love.graphics
local _images = nil           -- id -> Image | false
local _enabled = true
local _dir = nil

local function path_of(id)
    return (_dir or ART.dir) .. "/" .. ART.items[id].file
end

local function load()
    _images = {}
    for _, id in ipairs(ART.order) do
        local path, image = path_of(id), false
        if love.filesystem.getInfo(path) ~= nil then
            local ok, result = pcall(LG.newImage, path, { mipmaps = true })
            if ok then
                result:setFilter("linear", "linear")
                image = result
            else
                print("[UiArt] failed to load " .. path .. ": " .. tostring(result))
            end
        end
        _images[id] = image
    end
end

function UiArt.image(id)
    if not _enabled then
        return nil
    end
    if _images == nil then
        load()
    end
    return _images[id] or nil
end

function UiArt.has(id)
    return UiArt.image(id) ~= nil
end

function UiArt.fit(id)
    return ART.items[id].fit or 1
end

local function tint(opts)
    local c = opts and opts.color
    LG.setColor(c and c[1] or 1, c and c[2] or 1, c and c[3] or 1, opts and opts.alpha or 1)
end

function UiArt.draw(id, cx, cy, size, opts)
    local image = UiArt.image(id)
    if image == nil then
        return false
    end
    local iw, ih = image:getDimensions()
    local k = size / math.max(iw, ih)
    tint(opts)
    LG.draw(image, cx, cy, opts and opts.rotation or 0, k * (opts and opts.sx or 1), k * (opts and opts.sy or 1),
        iw * (opts and opts.ox or 0.5), ih * (opts and opts.oy or 0.5))
    return true
end

function UiArt.fill(id, x, y, w, h, opts)
    local image = UiArt.image(id)
    if image == nil then
        return false
    end
    local iw, ih = image:getDimensions()
    local k = math.min(w / iw, h / ih)
    tint(opts)
    LG.draw(image, x + w / 2, y + h / 2, 0, k, k, iw / 2, ih / 2)
    return true
end

function UiArt.nine(id, x, y, w, h, opts)
    local image, spec = UiArt.image(id), ART.items[id].nine
    if image == nil or spec == nil then
        return false
    end
    tint(opts)
    NineSlice.draw(image, x, y, w, h, spec, math.min(spec.scale, h / image:getHeight(), w / image:getWidth()))
    return true
end

-- 항목마다 { id, path, found, width, height }
function UiArt.status()
    if _images == nil then
        load()
    end
    local list = {}
    for _, id in ipairs(ART.order) do
        local image = _images[id]
        list[#list + 1] = { id = id, path = path_of(id), found = image ~= false,
            width = image and image:getWidth() or 0, height = image and image:getHeight() or 0 }
    end
    return list
end

function UiArt.reload()
    NineSlice.clear()
    load()
end

function UiArt.set_dir(dir)
    _dir = dir
    UiArt.reload()
end

function UiArt.set_enabled(on)
    _enabled = on and true or false
end

return UiArt

-- ui/VfxSprites.lua
-- 2D 전투 VFX 스프라이트 시트 로더 · 렌더러 (규격 data/vfx_sprites.lua, 상태 systems/VfxPlayer).
-- assets/vfx/<id>.png 가 있으면 가로 1줄 시트를 쿼드로 잘라 재생하고, 파일이 없거나 꺼져 있으면(--missing-assets 포함)
-- play() 가 false 를 돌려주어 호출 측이 기존 코드 드로잉 이펙트로 자동 폴백한다.
--   VfxSprites.has(id) · play(player, id, x, y, opts) · draw(player)
--   VfxSprites.status() · reload() · set_enabled(on) · enabled() · set_dir(dir) · dir()

local VFX = require("data.vfx_sprites")
local INK = require("data.ink_vfx")

local VfxSprites = {}

local LG = love.graphics
local _sheets = nil             -- id -> { image, quads } | false
local _enabled = true
local _dir = nil

local function path_of(id)
    return (_dir or VFX.dir) .. "/" .. VFX.effects[id].file
end

local function build_quads(image, spec)
    local iw, ih = image:getDimensions()
    local quads = {}
    for i = 0, spec.frames - 1 do
        quads[i + 1] = LG.newQuad(i * spec.frame_w, 0, spec.frame_w, spec.frame_h, iw, ih)
    end
    return quads
end

local function load()
    _sheets = {}
    for _, id in ipairs(VFX.order) do
        local spec = VFX.effects[id]
        local path, entry = path_of(id), false
        if love.filesystem.getInfo(path) ~= nil then
            local ok, image = pcall(LG.newImage, path)
            if ok then
                image:setFilter("linear", "linear")
                entry = { image = image, quads = build_quads(image, spec) }
            else
                print("[VfxSprites] failed to load " .. path .. ": " .. tostring(image))
            end
        end
        _sheets[id] = entry
    end
end

-- 패치 F: 뿌연 원형 점 시트(soft = true — Kenney Particle Pack)는 data/ink_vfx.lua 의 replace_soft_sheets 가 켜져 있으면 재생하지 않는다
-- (호출 측이 먹선 파편 폴백으로 그린다 — 파일은 그대로 두고 false 로 되돌릴 수 있다)
function VfxSprites.replaced(id)
    local spec = VFX.effects[id]
    return spec ~= nil and spec.soft == true and INK.replace_soft_sheets == true
end

function VfxSprites.has(id)
    if not _enabled or VFX.effects[id] == nil or VfxSprites.replaced(id) then
        return nil
    end
    if _sheets == nil then
        load()
    end
    return _sheets[id] or nil
end

-- 시트가 있을 때만 player 에 인스턴스를 추가하고 true 를 돌려준다 (없으면 false → 코드 폴백)
function VfxSprites.play(player, id, x, y, opts)
    if player == nil or VfxSprites.has(id) == nil then
        return false
    end
    return player:spawn(id, x, y, opts) ~= nil
end

function VfxSprites.draw(player)
    if not _enabled or player == nil or player:count() == 0 then
        return
    end
    for _, item in ipairs(player:instances()) do
        local sheet = VfxSprites.has(item.id)
        if sheet ~= nil then
            local spec = VFX.effects[item.id]
            local quad = sheet.quads[item.frame]
            if quad ~= nil then
                local sx = spec.scale * item.scale * item.flip_x
                local sy = spec.scale * item.scale
                local tint = item.tint
                LG.setBlendMode(spec.blend == "add" and "add" or "alpha")
                if tint ~= nil then
                    LG.setColor(tint[1], tint[2], tint[3], (tint[4] or 1) * item.alpha)
                else
                    LG.setColor(1, 1, 1, item.alpha)
                end
                LG.draw(sheet.image, quad, item.x, item.y, item.angle, sx, sy, spec.frame_w * spec.ox, spec.frame_h * spec.oy)
            end
        end
    end
    LG.setBlendMode("alpha")
    LG.setColor(1, 1, 1, 1)
end

function VfxSprites.status()
    if _sheets == nil then
        load()
    end
    local list = {}
    for _, id in ipairs(VFX.order) do
        local entry, spec = _sheets[id], VFX.effects[id]
        list[#list + 1] = {
            id = id,
            path = path_of(id),
            found = entry ~= false,
            replaced = VfxSprites.replaced(id),
            width = entry and entry.image:getWidth() or 0,
            height = entry and entry.image:getHeight() or 0,
            frames = spec.frames,
            blend = spec.blend,
        }
    end
    return list
end

function VfxSprites.reload()
    load()
end

function VfxSprites.set_dir(dir)
    _dir = dir
    VfxSprites.reload()
end

function VfxSprites.dir()
    return _dir or VFX.dir
end

function VfxSprites.set_enabled(on)
    _enabled = on and true or false
end

function VfxSprites.enabled()
    return _enabled
end

return VfxSprites

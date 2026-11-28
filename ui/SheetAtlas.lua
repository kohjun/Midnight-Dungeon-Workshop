-- ui/SheetAtlas.lua
-- 2D 격자 스프라이트 시트 로더 · 쿼드 캐시 · 렌더러 (규격 data/battle_anim.lua, 재생 상태 systems/SheetAnimPlayer, 그림 규격
-- _research/battle_anim_spec.md). 시트는 처음 물을 때 한 번 읽는다(pcall · 밉맵 + 선형 필터) — 너비가 max_width 를 넘거나
-- 칸 크기가 정수가 아니거나 규격의 frame_w · frame_h 와 다르면 콘솔에 한 줄 남기고 없는 것으로 친다. 파일이 없거나 깨졌거나
-- 꺼져 있으면(--missing-assets 포함) draw 가 false 를 돌려주어 호출 측이 지금의 코드 모션으로 그린다 — 크래시 없음.
--   SheetAtlas.has(id) → bool · draw(id, frame, x, y, opts) → bool · draw_player(player, x, y, opts) → bool
--     (x, y) = 발 중심(땅선). opts = { size(코드 몸체 긴 변 px), scale, flip, sx, sy(찌그러짐), rotation, color { r, g, b, a }, alpha }
--     — 색을 주지 않으면 지금 색(· 셰이더)을 그대로 쓰고 alpha 만 곱한다, 그린 뒤 색은 되돌린다
--   SheetAtlas.frame_size(id) → w, h | nil · quad_count(id) · reason(id) ("ok" | "missing" | "broken" | "too_wide" | "grid" | "cell"
--     | "unknown" | "disabled") · path(id) · status() (data order 순서 목록)
--   SheetAtlas.reload() · set_dir(dir) · dir() · set_enabled(on) · enabled()

local BATTLE = require("data.battle_anim")
local SheetAnimPlayer = require("systems.SheetAnimPlayer")

local SheetAtlas = {}

local LG = love.graphics
local NO_OPTS = {}
local _cache = {}       -- id -> 시트 표 | false
local _reasons = {}     -- id -> 없는 까닭
local _enabled = true
local _dir = nil

function SheetAtlas.path(id)
    local spec = SheetAnimPlayer.spec(id)
    if spec == nil then
        return nil
    end
    return (_dir or BATTLE.dir) .. "/" .. (spec.file or (id .. ".png"))
end

local function reject(id, path, reason, detail)
    _reasons[id] = reason
    print(string.format("[SheetAtlas] %s rejected (%s): %s", tostring(path), reason, tostring(detail)))
    return false
end

-- 격자 검사: 맞으면 nil, 아니면 까닭 · 설명
local function grid_problem(spec, w, h)
    local cols, rows = math.floor(spec.cols or 0), math.floor(spec.rows or 0)
    if cols < 1 or rows < 1 then
        return "grid", string.format("cols x rows %s x %s is not a grid", tostring(spec.cols), tostring(spec.rows))
    end
    if w > (BATTLE.max_width or 4096) then
        return "too_wide", string.format("%dx%d is wider than %d px", w, h, BATTLE.max_width or 4096)
    end
    if w % cols ~= 0 or h % rows ~= 0 then
        return "grid", string.format("%dx%d does not split into %dx%d whole cells", w, h, cols, rows)
    end
    local cw, ch = w / cols, h / rows
    if (spec.frame_w and cw ~= spec.frame_w) or (spec.frame_h and ch ~= spec.frame_h) then
        return "cell", string.format("%dx%d gives %dx%d cells, spec expects %sx%s (sheet %dx%d) - fix the PNG or frame_w/frame_h",
            w, h, cw, ch, tostring(spec.frame_w), tostring(spec.frame_h),
            cols * (spec.frame_w or cw), rows * (spec.frame_h or ch))
    end
    return nil
end

local function new_image(data)
    local ok, image = pcall(LG.newImage, data, { mipmaps = true })
    if not ok then
        ok, image = pcall(LG.newImage, data)
    end
    if not ok then
        return nil, image
    end
    image:setFilter("linear", "linear")
    pcall(image.setMipmapFilter, image, "linear")
    return image
end

local function load(id)
    local spec = SheetAnimPlayer.spec(id)
    if spec == nil then
        _reasons[id] = "unknown"
        return false
    end
    local path = SheetAtlas.path(id)
    if love.filesystem.getInfo(path, "file") == nil then
        _reasons[id] = "missing"
        return false
    end
    local ok, data = pcall(love.image.newImageData, path)
    if not ok then
        return reject(id, path, "broken", data)
    end
    local w, h = data:getDimensions()
    local reason, detail = grid_problem(spec, w, h)
    if reason ~= nil then
        data:release()
        return reject(id, path, reason, detail)
    end
    local image, err = new_image(data)
    data:release()
    if image == nil then
        return reject(id, path, "broken", err)
    end
    local cols, rows = math.floor(spec.cols), math.floor(spec.rows)
    local cw, ch = w / cols, h / rows
    local quads = {}
    for row = 0, rows - 1 do                      -- 칸 순서: 왼쪽 위 1 → 오른쪽 → 다음 줄
        for col = 0, cols - 1 do
            quads[#quads + 1] = LG.newQuad(col * cw, row * ch, cw, ch, w, h)
        end
    end
    _reasons[id] = "ok"
    return { image = image, quads = quads, spec = spec, width = w, height = h, cols = cols, rows = rows, frame_w = cw, frame_h = ch }
end

local function sheet(id)
    if not _enabled or id == nil then
        return nil
    end
    local entry = _cache[id]
    if entry == nil then
        entry = load(id)
        _cache[id] = entry
    end
    return entry or nil
end

function SheetAtlas.has(id)
    return sheet(id) ~= nil
end

function SheetAtlas.draw(id, frame, x, y, opts)
    local entry = sheet(id)
    if entry == nil then
        return false
    end
    opts = opts or NO_OPTS
    local spec = entry.spec
    local n = math.min(SheetAnimPlayer.frame_count(spec), #entry.quads)
    local quad = entry.quads[math.max(1, math.min(n, math.floor(frame or 1)))]
    local fw, fh = entry.frame_w, entry.frame_h
    local base = (spec.scale or 1) * (opts.scale or 1)
    if opts.size ~= nil then
        base = base * opts.size / math.max(fw, fh)
    end
    local mirror = (spec.flip == true) ~= (opts.flip == true)
    local anchor = spec.anchor or NO_OPTS
    local ox = (anchor.x or 0.5) * fw
    local oy = spec.baseline or (anchor.y or 1) * fh
    local r, g, b, a = LG.getColor()
    local color, alpha = opts.color, opts.alpha or 1
    if color ~= nil then
        LG.setColor(color[1], color[2], color[3], (color[4] or 1) * alpha)
    elseif alpha ~= 1 then
        LG.setColor(r, g, b, a * alpha)
    end
    LG.draw(entry.image, quad, x, y, opts.rotation or 0, base * (opts.sx or 1) * (mirror and -1 or 1), base * (opts.sy or 1), ox, oy)
    LG.setColor(r, g, b, a)
    return true
end

-- systems/SheetAnimPlayer 인스턴스의 지금 프레임 (id 로 만든 플레이어만)
function SheetAtlas.draw_player(player, x, y, opts)
    if player == nil or player.id == nil then
        return false
    end
    return SheetAtlas.draw(player.id, player.frame, x, y, opts)
end

function SheetAtlas.frame_size(id)
    local entry = sheet(id)
    if entry == nil then
        return nil
    end
    return entry.frame_w, entry.frame_h
end

function SheetAtlas.quad_count(id)
    local entry = sheet(id)
    return entry and #entry.quads or 0
end

function SheetAtlas.reason(id)
    if not _enabled then
        return "disabled"
    end
    sheet(id)
    return _reasons[id] or "unknown"
end

function SheetAtlas.status()
    local list = {}
    for _, id in ipairs(BATTLE.order) do
        local entry = sheet(id)
        list[#list + 1] = {
            id = id, path = SheetAtlas.path(id), found = entry ~= nil, reason = SheetAtlas.reason(id),
            width = entry and entry.width or 0, height = entry and entry.height or 0,
        }
    end
    return list
end

function SheetAtlas.reload()
    for _, entry in pairs(_cache) do
        if entry then
            pcall(entry.image.release, entry.image)
        end
    end
    _cache, _reasons = {}, {}
    SheetAnimPlayer.clear_specs()
end

function SheetAtlas.set_dir(dir)
    _dir = dir
    SheetAtlas.reload()
end

function SheetAtlas.dir()
    return _dir or BATTLE.dir
end

function SheetAtlas.set_enabled(on)
    _enabled = on and true or false
end

function SheetAtlas.enabled()
    return _enabled
end

return SheetAtlas

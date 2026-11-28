-- systems/VfxPlayer.lua
-- 2D 전투 VFX 재생 인스턴스 상태 관리 (규격 data/vfx_sprites.lua). 그리기 금지 — love.graphics 를 쓰지 않는다.
-- 실제 시트 로드와 그리기는 ui/VfxSprites 가 맡는다.
--   spawn(id, x, y, opts) : 재생 인스턴스 추가 (opts: scale · angle · flip_x · tint · alpha · speed). 알 수 없는 id 는 nil
--   update(dt)            : 시간 진행, 끝난 인스턴스 제거
--   instances() · count() · clear()

local Class = require("lib.classic")
local VFX = require("data.vfx_sprites")

local VfxPlayer = Class:extend()

local MAX_INSTANCES = 96

function VfxPlayer:new()
    self._list = {}
end

function VfxPlayer:spawn(id, x, y, opts)
    local spec = VFX.effects[id]
    if spec == nil then
        return nil
    end
    if #self._list >= MAX_INSTANCES then
        table.remove(self._list, 1)
    end
    opts = opts or {}
    local speed = opts.speed or 1
    local duration = spec.frames / math.max(1, spec.fps * speed)
    local item = {
        id = id,
        x = x,
        y = y,
        t = 0,
        duration = duration,
        frame = 1,
        scale = opts.scale or 1,
        angle = opts.angle or 0,
        flip_x = opts.flip_x and -1 or 1,
        tint = opts.tint,
        alpha = opts.alpha or 1,
    }
    self._list[#self._list + 1] = item
    return item
end

function VfxPlayer:update(dt)
    for i = #self._list, 1, -1 do
        local item = self._list[i]
        item.t = item.t + dt
        if item.t >= item.duration then
            table.remove(self._list, i)
        else
            local spec = VFX.effects[item.id]
            item.frame = math.min(spec.frames, math.floor(item.t / item.duration * spec.frames) + 1)
        end
    end
end

function VfxPlayer:instances()
    return self._list
end

function VfxPlayer:count()
    return #self._list
end

function VfxPlayer:clear()
    self._list = {}
end

return VfxPlayer

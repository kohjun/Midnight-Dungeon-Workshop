-- systems/SheetAnimPlayer.lua
-- 2D 격자 스프라이트 시트 애니메이션의 재생 상태 (규격 data/battle_anim.lua + 대기 시트 data/idle_anim.lua, 그리기 ui/SheetAtlas). 그리기 금지 — love.graphics 를 쓰지 않는다.
-- 난수 없음 · 결정론: 같은 dt 열이면 언제나 같은 프레임 · 같은 이벤트.
--   SheetAnimPlayer.spec(id)          : defaults 로 빈 칸을 채운 규격 (읽을 때마다 data 값을 읽는 보기 — --tune 으로 바꿔도 바로 보인다) | nil
--   SheetAnimPlayer.resolve(raw)      : id 없는 규격 표를 같은 방식으로 감싼다
--   SheetAnimPlayer.define(id, raw)   : 시험 · 개발용 규격 추가 (raw = nil 이면 지움) — data 의 같은 id 보다 먼저
--   SheetAnimPlayer.frame_count(spec) : 실제 프레임 수 (1 ~ cols x rows)
--   SheetAnimPlayer.clear_specs()     : 감싼 규격 캐시 비우기 (ui/SheetAtlas.reload 가 부른다)
-- 인스턴스 SheetAnimPlayer(spec_or_id, opts)  — opts = { speed = 1 } · 알 수 없는 id 면 defaults 규격(30프레임 반복)으로 돈다
--   필드: id · spec · time(이번 바퀴 안 초) · frame(1부터) · done(한 번 재생이 끝남) · speed
--   update(dt) → frame · frame_index() · progress() 0~1 · duration() 초 · restart() · seek(seconds) · set_speed(k)
--   switch(spec_or_id) → 다른 애니메이션이면 갈아 끼우고 처음부터 (true) · 같으면 그대로 (false)
--   consume_events() → 지난 호출 뒤 들어선 프레임의 이벤트 이름 배열 — dt 가 여러 프레임을 건너뛰어도 각 프레임 이벤트는 한 번,
--                      한 번에 최대 한 바퀴분(반복 애니메이션에서 dt 가 몇 바퀴를 넘어도 같은 이벤트는 한 번). 없으면 비어 있는 공용 표
--                      (읽기 전용 — 고치지 않는다)

local Class = require("lib.classic")
local BATTLE = require("data.battle_anim")
local IDLE = require("data.idle_anim")

local SheetAnimPlayer = Class:extend()

local DEFAULT_FPS = 30
local EMPTY = {}
local _extra = {}        -- define() 으로 넣은 규격 (id -> raw)
local _views = {}        -- id -> 감싼 규격

-- raw 에 없는 값은 (대기 시트면 그 kind 의 값 →) defaults 에서 (false 도 값이다 — loop = false · flip = false ·
-- 대기 시트의 frame_w = false "칸 크기 자유")
local function wrap(raw)
    return setmetatable({}, {
        __index = function(_, key)
            local value = raw[key]
            local kind = value == nil and raw.kind ~= nil and IDLE.kinds[raw.kind] or nil
            if kind ~= nil then
                value = kind[key]
            end
            if value == nil then
                value = BATTLE.defaults[key]
            end
            return value
        end,
    })
end

function SheetAnimPlayer.resolve(raw)
    return wrap(raw or EMPTY)
end

function SheetAnimPlayer.spec(id)
    local view = _views[id]
    if view == nil then
        local raw = _extra[id] or BATTLE.sheets[id] or IDLE.sheets[id]
        if raw == nil then
            return nil
        end
        view = wrap(raw)
        _views[id] = view
    end
    return view
end

function SheetAnimPlayer.define(id, raw)
    _extra[id] = raw
    _views[id] = nil
end

function SheetAnimPlayer.clear_specs()
    _views = {}
end

function SheetAnimPlayer.frame_count(spec)
    local cells = math.max(1, math.floor(spec.cols or 1) * math.floor(spec.rows or 1))
    return math.max(1, math.min(math.floor(spec.frame_count or cells), cells))
end

local function fps_of(spec)
    local fps = spec.fps or DEFAULT_FPS
    return fps > 0 and fps or DEFAULT_FPS
end

local function lookup(spec_or_id)
    if type(spec_or_id) == "string" then
        return spec_or_id, SheetAnimPlayer.spec(spec_or_id) or wrap(EMPTY)
    end
    return nil, spec_or_id or wrap(EMPTY)
end

function SheetAnimPlayer:new(spec_or_id, opts)
    self.id, self.spec = lookup(spec_or_id)
    self.speed = math.max(0, (opts and opts.speed) or 1)
    self:restart()
end

-- _pos = 지금까지 진행한 프레임 수 (실수, 반복이면 한 바퀴 안으로 접는다) · _reported = 이벤트를 알린 마지막 프레임 (0부터)
function SheetAnimPlayer:_sync()
    local n = SheetAnimPlayer.frame_count(self.spec)
    local whole = math.floor(self._pos)
    if self.spec.loop then
        self.frame = whole % n + 1
    else
        self.frame = math.min(whole, n - 1) + 1
    end
    self.time = self._pos / fps_of(self.spec)
end

function SheetAnimPlayer:restart()
    self._pos = 0
    self._reported = -1
    self.done = false
    self:_sync()
end

function SheetAnimPlayer:update(dt)
    if self.done or dt == nil or dt <= 0 then
        return self.frame
    end
    local n = SheetAnimPlayer.frame_count(self.spec)
    self._pos = self._pos + dt * fps_of(self.spec) * self.speed
    if self.spec.loop then
        if self._pos >= n then
            local laps = math.floor(self._pos / n)
            self._pos = self._pos - laps * n
            self._reported = self._reported - laps * n
        end
    elseif self._pos >= n then
        self._pos = n
        self.done = true
    end
    self:_sync()
    return self.frame
end

function SheetAnimPlayer:consume_events()
    local spec = self.spec
    local n = SheetAnimPlayer.frame_count(spec)
    local current = math.floor(self._pos)
    if not spec.loop then
        current = math.min(current, n - 1)
    end
    local from = math.max(self._reported + 1, current - n + 1)
    self._reported = current
    local events = spec.events
    if events == nil or from > current then
        return EMPTY
    end
    local out = nil
    for step = from, current do
        local event = events[step % n + 1]
        if event ~= nil then
            out = out or {}
            if type(event) == "table" then
                for _, name in ipairs(event) do
                    out[#out + 1] = name
                end
            else
                out[#out + 1] = event
            end
        end
    end
    return out or EMPTY
end

-- seconds 위치로 건너뛴다 (건너뛴 프레임의 이벤트는 알리지 않는다)
function SheetAnimPlayer:seek(seconds)
    local n = SheetAnimPlayer.frame_count(self.spec)
    local pos = math.max(0, (seconds or 0) * fps_of(self.spec))
    self.done = false
    if self.spec.loop then
        pos = pos - math.floor(pos / n) * n
    elseif pos >= n then
        pos = n
        self.done = true
    end
    self._pos = pos
    self._reported = math.min(math.floor(pos), n - 1)
    self:_sync()
end

function SheetAnimPlayer:switch(spec_or_id)
    local id, spec = lookup(spec_or_id)
    if (id ~= nil and id == self.id) or (id == nil and spec == self.spec) then
        return false
    end
    self.id, self.spec = id, spec
    self:restart()
    return true
end

function SheetAnimPlayer:set_speed(k)
    self.speed = math.max(0, k or 1)
end

function SheetAnimPlayer:frame_index()
    return self.frame
end

function SheetAnimPlayer:progress()
    return math.min(1, self._pos / SheetAnimPlayer.frame_count(self.spec))
end

function SheetAnimPlayer:duration()
    return SheetAnimPlayer.frame_count(self.spec) / fps_of(self.spec)
end

return SheetAnimPlayer

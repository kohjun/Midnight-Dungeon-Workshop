-- ui/PostFx.lua
-- 화면 후처리 래퍼 (셰이더 체인 lib/moonshine — 원본 그대로 · 규칙 · 상태 systems/PostFx · 수치 data/post_fx.lua).
--   install() : core/StateManager 의 후처리 훅(set_post_process)과 배경 서비스(임펄스 감쇠)에 건다 — main.lua 가 한 번 부른다.
--   draw(render) : 게임 화면(render — 상태 스택 · 화면 전환)을 스텐실이 있는 장면 캔버스에 그린 뒤 체인
--               (glow → chromasep → colorgradesimple → vignette)을 지나 화면에 낸다. --tune 패널 · 커서는 이 밖에서 그린다.
--   마스터 OFF · 켜진 효과 없음 · 셰이더/캔버스를 못 만든 환경 · 체인 실행 오류면 render 를 그대로 부른다 (모두 pcall — 크래시 없음).
--   resize(w, h) : 새 크기로 체인을 다시 만든다 (moonshine 의 glow 는 만들 때의 크기로 자기 캔버스를 고정해 chain.resize 만으로는
--               어긋난다 — 그래서 chain.resize 대신 다시 만든다). 같은 크기면 그대로.
--   효과가 꺼졌거나 색수차 반경이 min_radius 이하면 chain.disable(이름) — 평소 그 패스 비용은 0. 셰이더 값은 바뀐 것만 보낸다.
--   status() = { ready, failed, error, w, h, enabled = { [효과] = true } } (스모크 · --tune 패널), force_failure(on) = 스모크용 실패 흉내.

local SysPostFx = require("systems.PostFx")
local POST = require("data.post_fx")

local PostFx = {}

local LG = love.graphics
local _chain, _scene, _w, _h = nil, nil, nil, nil
local _failed, _error, _forced = false, nil, false
local _sent, _on = {}, {}
local _installed = false

local function same(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then
        return a == b
    end
    for i = 1, math.max(#a, #b) do
        if a[i] ~= b[i] then
            return false
        end
    end
    return true
end

local function copy(value)
    if type(value) ~= "table" then
        return value
    end
    local out = {}
    for i, v in ipairs(value) do
        out[i] = v
    end
    return out
end

local function build(w, h)
    _chain, _scene, _sent, _on = nil, nil, {}, {}
    _w, _h = w, h
    local ok, err = pcall(function()
        assert(not _forced, "forced failure (smoke test)")
        local moonshine = require("lib.moonshine")
        local chain = moonshine.chain(w, h, moonshine.effects[POST.order[1]])
        for i = 2, #POST.order do
            chain = chain.chain(moonshine.effects[POST.order[i]])
        end
        _scene = LG.newCanvas(w, h)
        _chain = chain
    end)
    _failed, _error = not ok, (not ok) and tostring(err) or nil
    if not ok then
        _chain, _scene = nil, nil
        print("[PostFx] disabled - " .. tostring(err))
    end
    return ok
end

local function send(effect, key, value)
    local id = effect .. "." .. key
    if _sent[id] ~= nil and same(_sent[id], value) then
        return
    end
    _chain[effect][key] = value
    _sent[id] = copy(value)
end

-- 이번 프레임의 셰이더 값 · 켜진 패스 (켜진 패스가 하나라도 있으면 true)
local function sync()
    local any = false
    for _, name in ipairs(POST.order) do
        local on = SysPostFx.effect_on(name)
        if name == "chromasep" then
            on = SysPostFx.chroma_active()
        end
        if on ~= _on[name] then
            if on then _chain.enable(name) else _chain.disable(name) end
            _on[name] = on
        end
        any = any or on
    end
    if _on.glow then
        send("glow", "strength", math.max(0, math.floor(POST.glow.strength + 0.5)))
        send("glow", "min_luma", POST.glow.min_luma)
    end
    if _on.chromasep then
        send("chromasep", "radius", SysPostFx.chroma_radius())
        send("chromasep", "angle", POST.chromasep.angle)
    end
    if _on.colorgradesimple then
        send("colorgradesimple", "factors", POST.colorgradesimple.factors)
    end
    if _on.vignette then
        local v = POST.vignette
        send("vignette", "radius", v.radius)
        send("vignette", "softness", v.softness)
        send("vignette", "opacity", v.opacity)
        send("vignette", "color", v.color)
    end
    return any
end

local function run(render)
    if not sync() then
        render()
        return
    end
    LG.push("all")
    LG.setCanvas({ _scene, stencil = true })
    LG.clear(0, 0, 0, 1)
    render()
    LG.pop()
    LG.push("all")
    LG.origin()
    -- moonshine 의 glow 는 "add" 혼합으로 합쳐 결과 알파가 0 이 된다 — 그대로 내면 그리던 대상의 기존 색이 더해져 비친다.
    -- 게임 화면을 통째로 그리는 자리라 대상을 먼저 불투명 검정으로 비운다 (love.run 이 백버퍼를 비우는 것과 같은 상태)
    LG.clear(0, 0, 0, 1)
    LG.setColor(1, 1, 1, 1)
    _chain.draw(function()
        LG.setBlendMode("alpha", "premultiplied")
        LG.draw(_scene, 0, 0)
    end)
    LG.pop()
end

function PostFx.draw(render)
    if not SysPostFx.active() then
        render()
        return
    end
    if _chain == nil and not _failed then
        build(LG.getDimensions())
    end
    if _chain == nil then
        render()
        return
    end
    local depth = LG.getStackDepth()
    local ok, err = pcall(run, render)
    if not ok then                                   -- 체인 실행 오류: 이후로는 끄고 이번 프레임은 원본으로
        _failed, _error, _chain, _scene = true, tostring(err), nil, nil
        print("[PostFx] disabled at draw - " .. tostring(err))
        while LG.getStackDepth() > depth do
            LG.pop()
        end
        LG.setCanvas()
        LG.setShader()
        render()
    end
end

function PostFx.resize(w, h)
    if w == nil or h == nil or w <= 0 or h <= 0 then
        return false
    end
    if _failed or (_chain ~= nil and w == _w and h == _h) then
        return _chain ~= nil
    end
    if _chain == nil and _w == nil then              -- 아직 한 번도 그리지 않았다: 첫 draw 가 이 크기로 만든다
        return false
    end
    return build(w, h)
end

-- 다시 만들기 (실패 기록 지움 — --tune [기본값 복원] · 스모크)
function PostFx.rebuild()
    _failed, _error = false, nil
    return build(LG.getDimensions())
end

function PostFx.force_failure(on)
    _forced = on == true
    return PostFx.rebuild()
end

function PostFx.status()
    local enabled = {}
    for name, on in pairs(_on) do
        enabled[name] = on
    end
    return { ready = _chain ~= nil, failed = _failed, error = _error, w = _w, h = _h, enabled = enabled }
end

function PostFx.install()
    if _installed then
        return
    end
    _installed = true
    SysPostFx.subscribe()
    local StateManager = require("core.StateManager")
    StateManager.set_post_process({ draw = PostFx.draw, resize = PostFx.resize })
    StateManager.add_service({ update = SysPostFx.update, quit = function() end })
end

return PostFx

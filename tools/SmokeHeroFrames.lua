-- 납품된 주인공 시트의 프레임, 발 기준, 발광 위치 및 실제 타격 이벤트를 확인한다.
local HeroFrames = {}
local Atlas = require("ui.SheetAtlas")
local Bodies = require("ui.SheetBodies")
local Player = require("systems.SheetAnimPlayer")
local sockets = require("data.hero_sockets")

local function check_clip(id)
    local spec = Player.spec(id)
    assert(Atlas.has(id) and Atlas.quad_count(id) == 30, id .. " should contain all 30 frames")
    local data = love.image.newImageData(Atlas.path(id))
    local w,h = spec.frame_w, spec.frame_h
    local previous
    for n=1,30 do
        local x,y = (n-1)%spec.cols*w, math.floor((n-1)/spec.cols)*h
        local pixels, bottom, signature = 0, 0, 0
        for j=0,h-1,2 do
            for i=0,w-1,2 do
                local red, _, _, alpha = data:getPixel(x+i,y+j)
                if alpha > 0.4 then
                    pixels, bottom = pixels+1, j
                    signature = signature + red*(1+i+j*w)
                end
            end
        end
        assert(pixels > 400 and bottom > spec.baseline - 16, id .. " missing body or feet at "..n)
        assert(signature ~= previous, id .. " repeated frame "..n)
        previous = signature
        local point = assert(sockets[id][n])
        for i=1,3,2 do
            local u = math.floor(w*spec.anchor.x + point[i]*h/spec.scale)
            local v = math.floor(spec.baseline + point[i+1]*h/spec.scale)
            local _,_,_,alpha = data:getPixel(x+u,y+v)
            assert(alpha > 0.1, id .. " glow outside the sprite at "..n)
        end
    end
    data:release()
end

function HeroFrames.run(log, _, missing)
    if missing then return end
    for _,id in ipairs({"hero_idle","hero_walk","hero_run","hero_attack","hero_block"}) do check_clip(id) end
    local state, motion = {}, { speed=60, stride=0 }
    local function advance()
        Bodies.update_hero(state, 1/30, "idle", motion)
        return state.player
    end
    assert(advance().id == "hero_walk")
    motion.stride = 0.52
    local first = advance().frame
    motion.speed = 270
    assert(advance().id == "hero_run" and state.player.frame == first and first > 1)
    motion.phase, motion.windup = "windup", 1
    assert(advance().frame == 12)
    motion.phase, motion.timer = "strike", 0
    assert(advance().frame == 13 and state.player.spec.events[13] == "hit")
    motion.phase, motion.timer = "recover", require("data.animations").hero.motion.recover
    assert(advance().frame == 30)
    log("hero sheets ok (150 frames, equipment glow, foot phase, contact on 13, recovery)")
end
return HeroFrames

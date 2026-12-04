-- 게임 원화로 밤 주인공의 6×5 애니메이션과 장비의 발광 좌표를 함께 출력한다.
-- 프로젝트 루트에서 lovec . --smoke-test --only HeroFrames (개발용, 기존 출력 덮어쓰기).
local LG = love.graphics
local Rig = require("ui.HeroRig")
local Frames = {}
local function track(keys, t)
    for i = 2, #keys do
        local a, b = keys[i-1], keys[i]
        if t <= b[1] then
            local u, out = (t-a[1]) / (b[1]-a[1]), {}
            for j = 2, #a do out[j-1] = a[j] + (b[j]-a[j])*u end
            return out
        end
    end
    error("frame outside key track")
end

-- 접지, 뒤꿈치가 떨어지는 순간, 무릎을 접는 순간, 다음 접지를 각각 지정한다.
-- 프레임 / 발 중심 x / 발 높이 / 무릎 전진량 / 발목 각도
local WALK = {
    {0,105,0,0,0}, {7,7,0,12,0}, {14,-91,0,4,0}, {15,-105,2,5,0.04},
    {18,-124,24,18,0.37}, {21,-82,45,50,0.37}, {24,7,50,58,0.08},
    {27,86,25,35,-0.16}, {29,108,9,10,-0.10}, {30,105,0,0,0},
}
local RUN = {
    {0,119,0,5,0}, {4,41,0,34,0}, {9,-57,0,13,0}, {12,-116,3,0,0.06},
    {15,-166,44,20,0.44}, {18,-143,104,53,0.74}, {21,-77,120,88,0.51},
    {24,34,88,92,0.12}, {27,122,41,37,-0.15}, {29,135,14,15,-0.12}, {30,119,0,5,0},
}
-- 프레임 / 앞팔 세 축 / 체중 이동(키 기준) / 몸 기울기 / 몸 높이 / 앞치마 / 흉곽 회전
local ATTACK = {
    {1,0,0,0,0,0,1,0,0},
    {3,-0.10,-0.21,-0.03,-0.018,-0.025,0.966,0.035,-0.025},
    {5,-0.46,-1.14,-0.55,-0.049,-0.071,0.954,0.064,-0.062},
    {7,-0.78,-2.02,-1.43,-0.064,-0.10,0.976,0.08,-0.066},
    {8,-0.92,-2.32,-2.03,-0.066,-0.113,0.995,0.065,-0.042},
    {9,-1.12,-2.39,-2.26,-0.05,-0.072,1.012,0.037,-0.016},
    {10,-1.37,-2.05,-1.91,-0.022,0.008,1.018,-0.018,0.025},
    {11,-1.42,-1.49,-1.13,0.033,0.073,1.015,-0.08,0.044},
    {12,-1.30,-0.90,-0.29,0.085,0.12,0.988,-0.128,0.075},
    {13,-1.08,-0.36,0.53,0.121,0.16,0.94,-0.178,0.09},
    {15,-1.02,-0.29,0.59,0.124,0.17,0.926,-0.15,0.093},
    {17,-0.99,-0.25,0.66,0.115,0.138,0.916,-0.06,0.088},
    {19,-0.9,-0.19,0.65,0.081,0.092,0.927,0.018,0.066},
    {22,-0.61,-0.16,0.45,0.033,0.027,0.972,0.085,0.015},
    {25,-0.25,-0.13,0.1,-0.006,-0.015,1.004,0.05,-0.02},
    {27,-0.06,-0.11,-0.045,-0.009,-0.012,1.006,-0.01,-0.009},
    {30,0,0,0,0,0,1,0,0},
}
local function pose(id, frame, h)
    local m = { stride = 0, go = 0, contact = 0, windup = 0, hop = 0, tilt = 0, dx = 0, sx = 1, sy = 1 }
    local a = (frame - 1) / 30 * math.pi * 2
    if id == "hero_attack" then
        local k = track(ATTACK, frame)
        m.arm, m.dx, m.tilt, m.sy, m.coat, m.twist = k, k[4]*h, k[5], k[6], k[7], k[8]
    elseif id == "hero_idle" then
        m.breath, m.twist = -7*math.sin(a), 0.016*math.sin(a-0.4)
        m.coat = 0.022*math.sin(a-1.1)
        m.arm = { -0.036*math.sin(a), -0.045*math.sin(a-0.6), -0.055*math.sin(a-1.1) }
    else
        local run = id == "hero_run"
        local path = run and RUN or WALK
        m.feet = { track(path, (frame+14)%30), track(path, frame-1) }
        m.running, m.go, m.stride = run, 1, a/math.pi
        local step = math.cos(2*a-(run and 1.37 or 0.45))
        m.hop = -h * (run and 0.041 or 0.019) * (1-step)
        m.tilt = (run and 0.12 or 0.035) + 0.018*step
        m.sy = 1-0.015*(1+step)
        m.coat = (run and -0.12 or -0.03) + 0.095*math.cos(a-0.78)
        m.twist = 0.052*math.cos(a)
        local arm = (run and 0.43 or 0.24)*math.cos(a-0.22)
        m.arm = { -arm, -arm*0.62-(run and 0.49 or 0.14), -0.18*math.cos(a-0.91) }
    end
    return m
end

-- 방어 원화는 두 발을 고정하고 가드 충격이 손목→어깨→허리 순서로 전해진다.
local GUARD = { {1,0.04,0}, {4,0.065,0.012}, {6,-0.02,0.036}, {9,-0.088,0.072},
    {13,-0.061,0.055}, {17,-0.019,0.028}, {22,0.018,0.005}, {26,0.012,0.001}, {30,0,0} }
local function guard(image, n, h)
    local function xy(u,v)
        local k = track(GUARD, math.max(1,n-3*v))
        local w = math.min(1,(1-v)*1.65)
        return (u-0.5)*image:getWidth()*h/(image:getHeight()-16)+h*k[1]*w,
            (v*image:getHeight()-image:getHeight()+8)*h/(image:getHeight()-16)+h*k[2]*w
    end
    local verts = {}
    for j=0,23 do
        for i=0,15 do
            for _,p in ipairs({{0,0},{1,0},{0,1},{1,0},{1,1},{0,1}}) do
                local u,v = (i+p[1])/16,(j+p[2])/24
                local x,y = xy(u,v)
                verts[#verts+1] = {x,y,u,v}
            end
        end
    end
    local mesh = LG.newMesh(verts,"triangles","static")
    mesh:setTexture(image)
    LG.draw(mesh)
    mesh:release()
    local hx,hy = xy(0.63,0.065)
    return hx,hy,xy(0.4,0.2)
end

local function body(id, image, frame, h)
    if id == "hero_block" then return guard(image, frame, h) end
    local m = pose(id, frame, h)
    LG.push()
    LG.translate(0, m.hop)
    LG.rotate(m.tilt)
    LG.scale(m.sx, m.sy)
    local hx,hy = Rig.draw(image,m.dx,0,h,m,0,1)
    LG.pop()
    local function world(x,y)
        local c,s = math.cos(m.tilt),math.sin(m.tilt)
        return x*c-y*m.sy*s, m.hop+x*s+y*m.sy*c
    end
    local x,y = world(hx,hy)
    local twist = m.twist or 0
    return x,y,world(m.dx+(144+94*twist)*h/585,(-421+(m.breath or 0)+154*twist)*h/585)
end

local function save(name, bytes)
    local f = assert(io.open(love.filesystem.getSource() .. "/" .. name, "wb"))
    assert(f:write(bytes))
    assert(f:close())
end

function Frames.run(log)
    local lines = { "-- tools/HeroFrames.lua 출력. 발 중심 기준으로 키에 대한 망치와 건틀릿의 상대 좌표.", "return {" }
    for _, id in ipairs({"hero_idle","hero_walk","hero_run","hero_attack","hero_block"}) do
        local s = require("systems.SheetAnimPlayer").spec(id)
        local w,h = s.frame_w,s.frame_h
        local canvas = LG.newCanvas(w*s.cols,h*s.rows,{msaa=4})
        local raw = LG.newImage("assets/sprites/protagonist_" .. (id=="hero_block" and "block" or "idle") .. ".png",{mipmaps=true})
        raw:setMipmapFilter("linear")
        LG.push("all")
        LG.origin()
        LG.setCanvas(canvas)
        LG.clear(0,0,0,0)
        lines[#lines+1] = "    "..id.." = {"
        for n=1,s.frame_count do
            local x,y = (n-1)%s.cols*w,math.floor((n-1)/s.cols)*h
            LG.push()
            LG.translate(x+w*s.anchor.x,y+s.baseline)
            LG.setColor(1,1,1,1)
            local size = h/s.scale
            local hx,hy,gx,gy = body(id,raw,n,size)
            lines[#lines+1] = ("        { %.4f, %.4f, %.4f, %.4f },"):format(hx/size,hy/size,gx/size,gy/size)
            LG.pop()
        end
        lines[#lines+1] = "    },"
        LG.pop()
        local data = canvas:newImageData()
        data:mapPixel(function(x,y,r,g,b,a)
            if a == 0 then return 0,0,0,0 end
            assert((x%w>0 and y%h>0 and x%w<w-1 and y%h<h-1) or a<0.025, id.." clipped at "..x..","..y)
            return r/a,g/a,b/a,a
        end)
        save("assets/anim/"..s.file,data:encode("png"):getString())
        data:release()
        canvas:release()
        raw:release()
        log(id.." 30 frames")
    end
    save("data/hero_sockets.lua",table.concat(lines,"\n").."\n}\n")
end
return Frames

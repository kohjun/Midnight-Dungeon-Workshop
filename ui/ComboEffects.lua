-- 조합 효과는 발동 위치에 남는다. 불길만 전이된 마물을 따라간다.
local Class = require("lib.classic")
local ComboEffects = Class:extend()
ComboEffects.colors = {
    plasma = { 0.88, 0.56, 1.0 }, shatter = { 0.42, 0.86, 1.0 }, hellfire = { 1.0, 0.37, 0.16 },
    harvest = { 1.0, 0.81, 0.30 }, twin = { 0.32, 1.0, 0.78 },
}

local life = { plasma = 0.55, shatter = 0.62, hellfire = 0.76, harvest = 0.88, twin = 0.54 }
local render = {}
local LG = love and love.graphics
local Draw, LaneDepth, Settings
local pi, tau = math.pi, math.pi * 2
local colors = ComboEffects.colors

function ComboEffects:new()
    Draw, LaneDepth, Settings = require("ui.Draw"), require("ui.LaneDepth"), require("systems.Settings")
    self:reset()
end

function ComboEffects:reset()
    self.active = {}
end

function ComboEffects:cast(p)
    if not life[p.id] then return end
    local events, targets = self.active, p.targets or {}
    if #events >= 12 then table.remove(events, 1) end
    local y = p.y
    if p.id ~= "hellfire" and targets[1] then y = y + LaneDepth.offset(targets[1]) end
    local e = { id = p.id, x = p.x, y = y, t = 0, targets = {}, seed = ((p.a or 1) * 3 + (p.b or 2)) % 11 }
    if p.id == "hellfire" or p.id == "plasma" then
        for i = p.id == "hellfire" and 1 or 2, #targets do
            local m = targets[i]
            e.targets[#e.targets + 1] = { x = m.x - p.x, y = m.y + LaneDepth.offset(m) - y, unit = m }
        end
    end
    events[#events + 1] = e
end

function ComboEffects:update(dt)
    -- AttackEffects 는 전투 서브스텝으로 호출된다. 배속을 올려도 조합은 눈으로 읽을 시간을 준다.
    local elapsed = dt / Settings.get("night_speed")
    for i = #self.active, 1, -1 do
        local e = self.active[i]
        e.t = e.t + elapsed / life[e.id]
        if e.t >= 1 then table.remove(self.active, i) end
    end
end

local white, rose, violet = { 1, 0.98, 0.86 }, { 1, 0.35, 0.59 }, { 0.54, 0.25, 0.92 }
local ice_edge, bronze = { 0.13, 0.46, 0.84 }, { 0.66, 0.31, 0.06 }
local function line(c, alpha, width, ...)
    Draw.set_color(c, alpha)
    LG.setLineWidth(width)
    LG.line(...)
end

local function flare(x, y, size, color, alpha)
    Draw.set_color(color, alpha)
    LG.polygon("fill", x, y - size, x - 1.6, y, x, y + size, x + 1.6, y)
    LG.polygon("fill", x - size * 0.68, y, x, y - 1.6, x + size * 0.68, y, x, y + 1.6)
end

local function bolt(x, y, bend, a)
    local k = bend / math.max(1, math.sqrt(x * x + y * y))
    local u, v = -y * k, x * k
    local function trace(c, width, alpha)
        line(c, alpha, width, 0, 0, x * 0.33 + u, y * 0.33 + v, x * 0.42 - u, y * 0.42 - v,
            x * 0.74 + u * 0.65, y * 0.74 + v * 0.65, x, y)
    end
    trace(violet, 5, a * 0.84)
    trace(white, 1.6, a)
end

-- 1. 고온 핵에서 자주색 가지가 갈라진 뒤, 호가 벌어지며 소멸한다.
function render.plasma(e, t, a, power)
    local pulse = 1 - (1 - t) ^ 4
    local r = 12 + pulse * 65
    Draw.glow(0, 0, r * 1.4, rose, a * (0.38 + power * 0.29))
    Draw.glow(0, 0, (1 - t) * 52, colors.harvest, a * 0.86)
    for i = 1, 5 do
        local angle = i * tau / 5 + t * 0.5 + e.seed
        local radius = r * (0.82 + 0.16 * math.sin(i * 5))
        LG.setLineWidth(1.2 + 3 * (1 - t))
        Draw.set_color(i % 2 == 0 and colors.plasma or rose, a)
        LG.arc("line", "open", 0, 0, radius, angle - 0.38, angle + 0.41, 14)
        local x, y = math.cos(angle) * radius, math.sin(angle) * radius
        if i <= 3 + power * 2 then bolt(x, y, 6 + math.sin(i + t * 12) * 3, a * (1 - t)) end
        flare(x, y, 9 * a, white, a)
    end
    for _, p in ipairs(e.targets) do
        bolt(p.x, p.y, -7, a)
        Draw.glow(p.x, p.y, 20, colors.plasma, a * 0.65)
    end
end

-- 2. 서리 핵이 쪼개지며 면마다 다른 빛을 받는 파편이 중력에 끌려간다.
function render.shatter(e, t, a, power)
    local spread = 1 - (1 - t) ^ 3
    Draw.glow(0, 0, 56, colors.shatter, a * 0.48)
    for i = 1, 10 do
        local angle = i * tau / 10 + e.seed * 0.43
        local reach = (i % 2 == 0 and 66 or 46) * spread
        local x = math.cos(angle) * reach
        local y = math.sin(angle) * reach - 64 * t + 94 * t * t
        if t < 0.46 then line(colors.shatter, a * (1 - t / 0.46), 1.8, x * 0.26, y * 0.26, x, y) end
        LG.push()
        LG.translate(x, y)
        LG.rotate(angle + (i % 2 == 0 and 1 or -1) * t * (1.5 + power))
        local l = (i % 2 == 0 and 17 or 11) * (1 - t * 0.45)
        Draw.set_color(ice_edge, a)
        LG.polygon("fill", -l * 0.78, 0, 1, 5, l, -1, 1, -5)
        Draw.set_color(colors.shatter, a)
        LG.polygon("fill", -l * 0.78, 0, 1, -5, l, -1)
        line(white, a, 1.5, 1, -5, l, -1, 0, 0)
        LG.pop()
    end
end

local function flame(x, y, r, a, phase)
    local wave = math.sin(phase) * r * 0.6
    Draw.glow(x, y, r * 2.9, colors.hellfire, a * 0.7)
    Draw.set_color(colors.hellfire, a)
    LG.circle("fill", x, y, r, 14)
    LG.polygon("fill", x - r, y, x + wave, y - r * 2.4, x + r, y)
    LG.polygon("fill", x - 0.85 * r, y, x - 1.23 * r, y - r * 1.46, x, y - r * 0.5)
    LG.polygon("fill", x + 0.85 * r, y, x + 1.16 * r, y - r * 1.16, x, y - r * 0.5)
    Draw.set_color(colors.harvest, a)
    LG.circle("fill", x, y, r * 0.59, 12)
    LG.polygon("fill", x - r * 0.59, y, x - wave * 0.5, y - r * 1.26, x + r * 0.59, y)
end

-- 3. 피격 위치에서 각각 솟은 불씨가 전이된 대상에게 서로 다른 높이의 곡선으로 날아간다.
function render.hellfire(e, t, a, power)
    if t < 0.46 then flame(0, -24 * t, 14 * (1 - t), 1 - t / 0.46, t * 16) end
    for i, p in ipairs(e.targets) do
        local unit = p.unit
        if not unit.dead then p.x, p.y = unit.x - e.x, unit.y + LaneDepth.offset(unit) - e.y end
        local progress = math.min(1.45, t * 2.25 - i * 0.055)
        local height = 23 + i * 12
        for j = 8, 0, -1 do
            local k = progress - j * 0.052
            if k >= 0 and k <= 1 then
                local x, y = p.x * k, p.y * k - 4 * height * k * (1 - k)
                if j == 0 then
                    flame(x, y, 8, a, t * 18 + i)
                else
                    Draw.set_color(j < 3 and colors.harvest or colors.hellfire, a * (1 - j * 0.09))
                    LG.circle("fill", x, y, 8 - j * 0.79, 10)
                end
            end
        end
        if progress >= 1 then
            flame(p.x, p.y - (t - 0.46) * 34, 8 + 5 * a, a, i + t * 20)
            if power > 0 then flare(p.x + 13, p.y - t * 38, 5, colors.harvest, a) end
        end
    end
end

-- 4. 보랏빛 초승달을 빠져나온 금화는 솟았다가 각각 다른 속도로 돌아간다.
function render.harvest(e, t, a, power)
    Draw.glow(0, -9, 58, violet, a * 0.55)
    for i = 1, 2 do
        local angle = i * pi + t * 2.7
        Draw.set_color(i == 1 and violet or colors.plasma, a)
        LG.setLineWidth(4 - i)
        LG.arc("line", "open", 0, -9, 26 + t * 11, angle, angle + 2.42, 28)
    end
    for i = -2, 2 do
        local x = i * (5 + 21 * (1 - (1 - t) ^ 3))
        local y = -13 - (105 - 14 * math.abs(i)) * math.sin(t * 2.25) + 28 * t * t
        local w = 2 + 5 * math.abs(math.cos(t * 11 + i))
        Draw.set_color(bronze, a)
        LG.ellipse("fill", x, y + 2, w + 1, 9, 18)
        Draw.set_color(colors.harvest, a)
        LG.ellipse("fill", x, y, w, 8, 18)
        line(white, a, 1.3, x - w * 0.32, y - 4, x - w * 0.32, y + 3)
        if i % 2 == 0 or power > 0 then flare(x + 6, y - 7, 5, white, a) end
    end
end

-- 5. 한 쌍의 궤적이 반대쪽에서 같은 표적을 가른다. 끝단을 향해 폭이 점차 좁아진다.
function render.twin(e, t, a)
    local head = math.min(1, 0.22 + t * 3.7)
    local tail = math.max(0, (t - 0.24) / 0.8)
    for sign = -1, 1, 2 do
        local color = sign == 1 and colors.twin or rose
        local last_x, last_y
        for i = 0, 20 do
            local k = tail + (head - tail) * i / 20
            if k >= 0 and k <= 1 then
                local x = (k - 0.5) * 154
                local y = sign * (k - 0.5) * (70 + 56 * math.sin(pi * k) + t * 25)
                if last_x then
                    local width = math.sin(pi * i / 21) * 9 * (1 - t * 0.58) + 0.6
                    line(color, a * 0.86, width * 1.24, last_x, last_y, x, y)
                    line(white, a, width * 0.31, last_x, last_y, x, y)
                end
                last_x, last_y = x, y
            end
        end
        if last_x then
            Draw.glow(last_x, last_y, 21, color, a * 0.67)
            flare(last_x, last_y, 10 * a, color, a)
        end
    end
    if head >= 0.5 then flare(0, 0, 23 * a, white, a) end
end

function ComboEffects:draw()
    if #self.active == 0 then return end
    local intensity = Settings.get("shake")
    LG.push("all")
    LG.setLineJoin("bevel")
    for _, e in ipairs(self.active) do
        LG.push()
        LG.translate(e.x, e.y)
        render[e.id](e, e.t, math.min(1, (1 - e.t) * 2.4), intensity)
        LG.pop()
    end
    LG.pop()
end

return ComboEffects

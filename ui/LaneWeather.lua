-- 레인 배경 전용 날씨. 날짜와 화면 시간으로만 계산해 전투 난수나 저장 데이터에 영향을 주지 않는다.
-- 모든 입자는 배우 · 사거리 표식 · 상태 아이콘 뒤에서 그린다.
local Calendar = require("systems.Calendar")
local ParticleBrushes = require("ui.ParticleBrushes")
local N = require("data.layout").night
local LG = love.graphics
local lane, field = N.lane, N.field
local LaneWeather = {}
local cycle = { "fireflies", "rain", "fog", "fireflies", "rain", "fog", "snow" }

function LaneWeather.kind(day, rules)
    local season = Calendar.season(rules, day)
    if season == "winter" then return "snow" end
    if season == "autumn" then return day % 3 == 0 and "rain" or "fog" end
    if season == "summer" then return day % 3 == 0 and "rain" or "fireflies" end
    if season == "spring" then return cycle[(day - 1) % 6 + 1] end
    return cycle[(day - 1) % #cycle + 1]
end

local function mist(t, dense)
    local image = ParticleBrushes.get("smoke")
    if not image then return end
    local half = ParticleBrushes.size() / 2
    LG.setColor(0.55, 0.66, 0.86, dense and 0.22 or 0.082)
    for i = 1, 10 do
        local x = lane.x - 220 + (i * 367 - t * (9 + i % 4 * 4)) % (lane.w + 440)
        local y = field.y - 62 + (i * 77) % 104 + 9 * math.sin(t * 0.44 + i)
        LG.draw(image, x, y, 0, 218 / half, (36 + i % 3 * 14) / half, half, half)
    end
end

-- 같은 물방울이 돌길에 닿은 위치에서만 원을 그린다.
local function rain(t)
    LG.setLineWidth(1)
    for i = 1, 100 do
        local ground = field.y + (i * 113) % (field.h + 70)
        local fall = ground - lane.y
        local age = t * (0.85 + (i % 9) * 0.048) + i * 0.618
        local phase = age % 1
        local x = lane.x - 68 + (i * 233 + math.floor(age) * 347) % (lane.w + 68)
        if phase < 0.82 then
            local remaining = fall * (1 - phase / 0.82)
            local y, px = ground - remaining, x + remaining * 0.16
            local length = 7 + i % 11
            LG.setColor(0.64, 0.79, 1, 0.13 + (i % 4) * 0.047)
            LG.line(px, y, px + length * 0.16, y - length)
        else
            local progress = (phase - 0.82) / 0.18
            LG.setColor(0.67, 0.83, 1, 0.31 * (1 - progress))
            LG.ellipse("line", x, ground, 2 + 7 * progress, 1 + 1.6 * progress, 12)
        end
    end
end

local function snow(t)
    for i = 1, 76 do
        local phase = (i * 0.618 + t * (0.074 + (i % 5) * 0.014)) % 1
        local x = lane.x - 15 + (i * 197 - t * 14 + 12 * math.sin(t + i)) % (lane.w + 30)
        local y = lane.y + phase * (field.y - lane.y + (i * 83) % (field.h + 100))
        LG.setColor(0.79, 0.89, 1, math.min(1, (1 - phase) * 6) * (0.25 + i % 4 * 0.1))
        LG.circle("fill", x, y, 0.85 + i % 4 * 0.35, 7)
    end
end

local function fireflies(t)
    local glow = ParticleBrushes.get("glow")
    local half = ParticleBrushes.size() / 2
    for i = 1, 18 do
        local x = lane.x + (i * 271) % lane.w + math.sin(t * 0.7 + i) * 23
        local y = field.y - 125 + (i * 71) % 185 + math.sin(t * 1.14 + 2 * i) * 13
        local light = (0.5 + 0.5 * math.sin(t * 1.9 + 7 * i)) ^ 2
        LG.setColor(0.81, 0.95, 0.49, light * 0.52)
        if glow then LG.draw(glow, x, y, 0, 13 / half, 13 / half, half, half) end
        LG.setColor(1, 1, 0.71, light * 0.92)
        LG.circle("fill", x, y, 1.2, 6)
    end
end

function LaneWeather.draw(workshop, time)
    local day = workshop.day or 1
    local kind = LaneWeather.kind(day, workshop.rules)
    local t = time + day * 7.13
    LG.push("all")
    mist(t, kind == "fog")
    if kind == "rain" then rain(t)
    elseif kind == "snow" then snow(t)
    elseif kind == "fireflies" then fireflies(t) end
    LG.pop()
end

return LaneWeather

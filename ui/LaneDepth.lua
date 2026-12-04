-- 밤 전투의 화면 좌표. 원본 좌표와 몬스터 배열은 전투 판정 · 표적 우선순위에 그대로 쓰인다.
local ThreatLook = require("ui.ThreatLook")
local NIGHT = require("data.layout").night

local LaneDepth = {}
local shifts = setmetatable({}, { __mode = "k" })
local crowded, actors = {}, {}

function LaneDepth.offset(monster)
    return shifts[monster] or 0
end

local function radius(monster)
    return monster.radius * NIGHT.sprite_scale * ThreatLook.scale(monster)
end

function LaneDepth.feet(monster)
    return monster.y + LaneDepth.offset(monster) + radius(monster) * 0.95
end

-- 진열장에서 날아오는 동안은 기존 궤도, 표적에 접근하면 화면에 보이는 몸 쪽으로 맞춘다.
function LaneDepth.shot_y(shot)
    local target = shot.target
    if not target then return shot.y end
    local distance = math.abs(target.x - shot.x) + math.abs(target.y - shot.y)
    return shot.y + LaneDepth.offset(target) * math.max(0, 1 - distance / 150)
end

local function farther(a, b)
    if a.feet == b.feet then return a.index < b.index end
    return a.feet < b.feet
end

local function row(list, index, feet)
    local entry = list[index]
    if not entry then
        entry = {}
        list[index] = entry
    end
    entry.index, entry.feet = index, feet
    return entry
end

local function sort(list, size)
    for i = #list, size + 1, -1 do list[i] = nil end
    table.sort(list, farther)
end

-- 같은 지점을 지나는 마물만 앞뒤로 조금 벌린다. 원래 발 위치로 순서를 정해 서로 추월할 때 떨리지 않는다.
-- 여럿이 겹쳐도 중심은 원래 피격 범위 안에 둔다. 군주와 포격술사는 고정하고 주변 마물만 비킨다.
function LaneDepth.update(monsters, dt)
    local max_radius = 0
    for i, monster in ipairs(monsters) do
        local r = radius(monster)
        local entry = row(crowded, i, monster.y + r * 0.95)
        entry.x, entry.r, entry.shift = monster.x, r, 0
        max_radius = math.max(max_radius, r)
    end
    sort(crowded, #monsters)
    local blend = 1 - math.exp(-12 * dt)
    for i, a in ipairs(crowded) do
        for j = i + 1, #crowded do
            local b = crowded[j]
            local gap = b.feet - a.feet
            if gap > a.r + max_radius then break end
            local width = a.r + b.r
            local overlap = width - math.abs(a.x - b.x)
            if overlap > 0 and gap < width * 0.76 then
                local push = (width * 0.76 - gap) * 0.5 * overlap / width
                a.shift, b.shift = a.shift - push, b.shift + push
            end
        end
        local monster = monsters[a.index]
        local limit = math.min(15, a.r * 0.62)
        if monster:is_boss() or monster:is_midboss() or monster.spec.role == "artillery" then limit = 0 end
        local shift = math.max(-limit, math.min(limit, a.shift))
        local old = LaneDepth.offset(monster)
        shifts[monster] = old + (shift - old) * blend
    end
end

-- 발자국 기준으로만 정렬한다. 뛰어오르거나 피격되어도 앞뒤 관계는 바뀌지 않는다.
-- 아래 목록은 한 프레임 동안만 사용하며 전투 개체를 보관하지 않는다.
function LaneDepth.order(monsters, ghosts, hero)
    local size = #monsters
    for i, monster in ipairs(monsters) do
        local entry = row(actors, i, LaneDepth.feet(monster))
        entry.radius = radius(monster)
    end
    for i, ghost in ipairs(ghosts) do
        local r = radius(ghost.monster)
        local entry = row(actors, size + i, ghost.y + LaneDepth.offset(ghost.monster) + r * 0.95)
        entry.radius = r
    end
    size = size + #ghosts
    if hero then
        local x, y, height = hero:feet()
        size = size + 1
        local entry = row(actors, size, y)
        entry.x, entry.height = x, height
    end
    sort(actors, size)
    return actors
end

return LaneDepth

-- ui/BuffIcons.lua
-- 몬스터 버프 그림 (패치 E — 상태는 systems/MonsterBuffs 가 엔티티에 남긴 값을 읽기만 한다, 수치 data/monster_buffs.lua).
--   icons(entity, cx, bottom, time)   : 체력 막대 바로 위에 활성 버프 아이콘을 가로 가운데 정렬 (17px · 간격 4px · 최대 4개),
--                                       아이콘 아래 남은 지속시간 게이지. assets/ui/buffs/<id>.png 가 있으면 그 그림, 없으면 벡터 심볼
--                                       (ui/ShopIcons 와 같은 방식 — image(id) · source(id) · reload())
--   auras(entity, x, y, r, time)      : 몸 둘레 — 1회 방어막 = 청록 보호막 테두리 · 공격 2배 = 붉은 기운 · 방어 2배 / 자기 강화 = 단단한 방패 테두리
--   telegraph(entity, x, top, time)   : 시전 예고(0.6초) 동안 머리 위 시전 링이 차오른다
--   links(entity, time)               : 시전 순간부터 LINK 초 동안 시전자 → 대상 마물로 이어지는 빛줄기 (자신에게 건 버프는 고리)
--   symbol(id, cx, cy, size, time)    : 벡터 심볼 하나 (도감 · 툴팁 · --tune 미리보기)

local Draw = require("ui.Draw")
local MonsterBuffs = require("systems.MonsterBuffs")
local BUFFS = require("data.monster_buffs")

local BuffIcons = {}

local LG = love.graphics
local SIZE, GAP, MAX = 17, 4, 4
local LINK = 0.38
local INK = { 0.04, 0.03, 0.04 }
local WHITE = { 1, 1, 1 }
local _images = {}

function BuffIcons.color(id)
    local buff = BUFFS.buffs[id]
    return buff and buff.color or WHITE
end

function BuffIcons.path(id)
    return BUFFS.icon_dir .. "/" .. id .. ".png"
end

-- 사람이 그려 넣은 아이콘 (없거나 못 읽으면 nil — 한 번만 찾는다)
function BuffIcons.image(id)
    local image = _images[id]
    if image == nil then
        image = false
        local path = BuffIcons.path(id)
        if love.filesystem.getInfo(path, "file") ~= nil then
            local ok, loaded = pcall(LG.newImage, path, { mipmaps = true })
            if ok then
                loaded:setFilter("linear", "linear")
                image = loaded
            else
                print("[BuffIcons] failed to load " .. path .. ": " .. tostring(loaded))
            end
        end
        _images[id] = image
    end
    return image or nil
end

function BuffIcons.source(id)
    return BuffIcons.image(id) ~= nil and "image" or "vector"
end

function BuffIcons.reload()
    _images = {}
end

local SYMBOLS = {}

-- 1회 방어막: 둥근 방패 + 안쪽 고리
function SYMBOLS.shield_1hit(s, color)
    Draw.set_color(color)
    LG.circle("fill", 0, 0, s * 0.62, 18)
    Draw.set_color(INK)
    LG.setLineWidth(math.max(1, s * 0.14))
    LG.circle("line", 0, 0, s * 0.36, 16)
    Draw.set_color(WHITE, 0.85)
    LG.circle("fill", -s * 0.18, -s * 0.2, s * 0.12, 8)
end

-- 공격 2배: 위로 솟은 송곳니 두 개
function SYMBOLS.atk_x2(s, color)
    Draw.set_color(color)
    LG.polygon("fill", -s * 0.62, -s * 0.5, -s * 0.06, -s * 0.5, -s * 0.34, s * 0.66)
    LG.polygon("fill", s * 0.06, -s * 0.5, s * 0.62, -s * 0.5, s * 0.34, s * 0.66)
    Draw.set_color(WHITE, 0.8)
    LG.rectangle("fill", -s * 0.62, -s * 0.62, s * 1.24, s * 0.16)
end

-- 방어 2배: 각진 방패 + 가로 띠
function SYMBOLS.def_x2(s, color)
    Draw.set_color(color)
    LG.polygon("fill", -s * 0.56, -s * 0.6, s * 0.56, -s * 0.6, s * 0.5, s * 0.1, 0, s * 0.68, -s * 0.5, s * 0.1)
    Draw.set_color(INK)
    LG.rectangle("fill", -s * 0.42, -s * 0.12, s * 0.84, s * 0.16)
end

-- 자기 강화: 육각 성채 + 가운데 점
function SYMBOLS.self_fortify(s, color)
    local points = {}
    for i = 0, 5 do
        local a = i * math.pi / 3 + math.pi / 6
        points[#points + 1], points[#points + 2] = math.cos(a) * s * 0.64, math.sin(a) * s * 0.64
    end
    Draw.set_color(color)
    LG.polygon("fill", points)
    Draw.set_color(INK)
    LG.circle("fill", 0, 0, s * 0.22, 10)
end

function BuffIcons.symbol(id, cx, cy, size, time)
    LG.push("all")
    LG.translate(cx, cy)
    local image = BuffIcons.image(id)
    if image ~= nil then
        local w, h = image:getDimensions()
        LG.setColor(1, 1, 1, 1)
        LG.draw(image, 0, 0, 0, size / math.max(w, h), size / math.max(w, h), w / 2, h / 2)
    else
        local s = size / 2
        Draw.set_color(INK, 0.9)
        LG.circle("fill", 0, 0, s * 1.02, 20)
        local symbol = SYMBOLS[id]
        if symbol ~= nil then
            symbol(s * 0.86, BuffIcons.color(id))
        end
    end
    LG.pop()
end

-- 체력 막대 위(bottom = 아이콘 줄 아래 끝)에 활성 버프 아이콘 줄. 그린 줄의 위 끝 y 를 돌려준다 (없으면 bottom)
function BuffIcons.icons(entity, cx, bottom, time)
    local list = MonsterBuffs.active_list(entity)
    local count = math.min(MAX, #list)
    if count == 0 then
        return bottom
    end
    local total = count * SIZE + (count - 1) * GAP
    local x0, y = cx - total / 2, bottom - SIZE - 4
    for i = 1, count do
        local buff = list[i]
        local x = x0 + (i - 1) * (SIZE + GAP)
        BuffIcons.symbol(buff.id, x + SIZE / 2, y + SIZE / 2, SIZE, time)
        Draw.set_color(INK, 0.85)                                -- 남은 지속시간 게이지
        LG.rectangle("fill", x, y + SIZE + 1, SIZE, 3)
        Draw.set_color(BuffIcons.color(buff.id))
        LG.rectangle("fill", x, y + SIZE + 1, SIZE * math.max(0, buff.time / buff.max), 3)
    end
    return y
end

function BuffIcons.auras(entity, x, y, r, time)
    if entity.buffs == nil then
        return
    end
    local pulse = 0.5 + 0.5 * math.sin(time * 6)
    if MonsterBuffs.has(entity, "atk_x2") then                  -- 붉은 기운
        Draw.glow(x, y, r * 1.5, BuffIcons.color("atk_x2"), 0.34 + 0.16 * pulse)
    end
    if MonsterBuffs.has(entity, "shield_1hit") then             -- 청록 보호막 테두리
        local color = BuffIcons.color("shield_1hit")
        Draw.set_color(color, 0.12 + 0.06 * pulse)
        LG.circle("fill", x, y, r * 1.3, 28)
        Draw.set_color(color, 0.55 + 0.3 * pulse)
        LG.setLineWidth(2.5)
        LG.circle("line", x, y, r * 1.3, 28)
    end
    for _, id in ipairs({ "def_x2", "self_fortify" }) do        -- 단단한 방패 테두리 (각진 팔각)
        if MonsterBuffs.has(entity, id) then
            local points, rr = {}, r * (id == "def_x2" and 1.18 or 1.08)
            for i = 0, 7 do
                local a = i * math.pi / 4 + math.pi / 8
                points[#points + 1], points[#points + 2] = x + math.cos(a) * rr, y + math.sin(a) * rr
            end
            Draw.set_color(INK, 0.6)
            LG.setLineWidth(5)
            LG.polygon("line", points)
            Draw.set_color(BuffIcons.color(id), 0.75)
            LG.setLineWidth(2.5)
            LG.polygon("line", points)
        end
    end
    LG.setLineWidth(1)
end

-- 시전 예고 링 (top = 머리 위 기준 y)
function BuffIcons.telegraph(entity, x, top, time)
    local progress = MonsterBuffs.telegraph_progress(entity)
    if progress == nil then
        return
    end
    local color = BuffIcons.color(BUFFS.skills[entity.skill.id].buff)
    local r = 13
    Draw.set_color(INK, 0.8)
    LG.setLineWidth(5)
    LG.circle("line", x, top - r, r, 24)
    Draw.set_color(color, 0.35 + 0.25 * math.sin(time * 18))
    LG.circle("fill", x, top - r, r * 0.55, 18)
    Draw.set_color(color)
    LG.setLineWidth(3)
    LG.arc("line", "open", x, top - r, r, -math.pi / 2, -math.pi / 2 + progress * math.pi * 2, 24)
    LG.setLineWidth(1)
end

-- 시전 순간의 빛줄기: 시전자 → 대상 (살아 있는 대상만, 자신이면 고리)
function BuffIcons.links(entity, time)
    local state = entity.skill
    if state == nil or state.last_targets == nil or (state.since or math.huge) > LINK then
        return
    end
    local k = 1 - state.since / LINK
    local color = BuffIcons.color(BUFFS.skills[state.id].buff)
    LG.setBlendMode("add")
    for _, target in ipairs(state.last_targets) do
        if target == entity then
            Draw.set_color(color, 0.8 * k)
            LG.setLineWidth(3)
            LG.circle("line", entity.x, entity.y, 30 + 40 * (1 - k), 28)
        elseif not target.dead then
            Draw.set_color(color, 0.35 * k)
            LG.setLineWidth(7)
            LG.line(entity.x, entity.y, target.x, target.y)
            Draw.set_color(WHITE, 0.7 * k)
            LG.setLineWidth(2)
            LG.line(entity.x, entity.y, target.x, target.y)
        end
    end
    LG.setBlendMode("alpha")
    LG.setLineWidth(1)
end

return BuffIcons

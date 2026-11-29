-- ui/BuffIcons.lua
-- 몬스터 버프 그림 (패치 E — 상태는 systems/MonsterBuffs 가 엔티티에 남긴 값을 읽기만 한다, 수치 data/monster_buffs.lua).
--   icons(entity, cx, bottom, time)   : 체력 막대 바로 위에 활성 버프 아이콘을 가로 가운데 정렬 (크기 · 간격 · 최대 수 =
--                                       data/monster_buffs.lua 의 icons — 그릴 때마다 읽는다, --tune 슬라이더),
--                                       아이콘 아래 남은 지속시간 게이지. assets/ui/buffs/<id>.png 가 있으면 그 그림, 없으면 벡터 심볼
--                                       (ui/ShopIcons 와 같은 방식 — image(id) · source(id) · reload())
--   symbol(id, cx, cy, size, time)    : 아이콘 하나 — 그림이 없으면 먹색 인장 바탕 + 2색 고대비 심볼 (도감 · 툴팁 · --tune)
--   패치 F: 몸 오라(auras) · 시전 예고(telegraph_ground · telegraph) · 버프 연결(links)은 거친 먹선 그림 ui/InkBuffs 가 그린다
--           (발밑 결계 문양 · 빨려 드는 파편 · 포물선 먹선 리본 · 깨진 호 · 먹선 불꽃 · 철제 꺾쇠 — 원 · 직선 레이저 · 글로우 없음)

local Draw = require("ui.Draw")
local MonsterBuffs = require("systems.MonsterBuffs")
local InkBuffs = require("ui.InkBuffs")
local InkTextures = require("ui.InkTextures")
local BUFFS = require("data.monster_buffs")
local INK_VFX = require("data.ink_vfx")

local BuffIcons = {}

local LG = love.graphics
local INK = INK_VFX.palette.ink
local BONE = INK_VFX.palette.bone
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
                pcall(loaded.setMipmapFilter, loaded, "linear")      -- 128px 원화를 아이콘 크기로: 밉맵 사이도 섞어 잔 해칭이 지글거리지 않게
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

-- 벡터 폴백 (패치 F): 먹색 인장 바탕(둥근 인장 = 방어막 · 공격 / 방패 인장 = 방어 · 자기 강화) + 바랜 종이 테 +
-- 2색 고대비 심볼 (먹선 색 · 바랜 종이) — 빛번짐 · 광택 점 없음
local SEAL = {}
for i = 0, 13 do                                                  -- 손으로 찍은 듯 살짝 들쭉날쭉한 둥근 인장
    local a = i * math.pi / 7
    local rr = 0.98 + 0.05 * math.sin(i * 2.3)
    SEAL[#SEAL + 1], SEAL[#SEAL + 2] = math.cos(a) * rr, math.sin(a) * rr
end
local HEATER = { -0.86, -0.82, 0.86, -0.82, 0.8, 0.12, 0, 0.98, -0.8, 0.12 }
local ROUND = { shield_1hit = true, atk_x2 = true, hp_up = true }

local function scaled(points, s)
    local out = {}
    for i, v in ipairs(points) do out[i] = v * s end
    return out
end

local SYMBOLS = {}

function SYMBOLS.shield_1hit(s, color)                            -- 깨진 둥근 방패: 두 조각 사이 금
    Draw.set_color(color)
    LG.polygon("fill", -s * 0.5, -s * 0.46, -s * 0.06, -s * 0.52, -s * 0.12, s * 0.58, -s * 0.46, s * 0.2)
    LG.polygon("fill", s * 0.06, -s * 0.52, s * 0.5, -s * 0.46, s * 0.46, s * 0.2, s * 0.04, s * 0.58)
    Draw.set_color(BONE)
    LG.polygon("fill", -s * 0.04, -s * 0.5, s * 0.06, -s * 0.5, s * 0.02, s * 0.56)
end

function SYMBOLS.atk_x2(s, color)                                 -- 위로 솟은 송곳니 두 개 + 종이 띠
    Draw.set_color(color)
    LG.polygon("fill", -s * 0.58, s * 0.5, -s * 0.04, s * 0.5, -s * 0.3, -s * 0.66)
    LG.polygon("fill", s * 0.04, s * 0.5, s * 0.58, s * 0.5, s * 0.3, -s * 0.66)
    Draw.set_color(BONE)
    LG.rectangle("fill", -s * 0.58, s * 0.44, s * 1.16, s * 0.14)
end

function SYMBOLS.hp_up(s, color)                                  -- 심장 (원 두 개 + 아래 꼭지) + 종이 십자
    Draw.set_color(color)
    LG.circle("fill", -s * 0.27, -s * 0.2, s * 0.31)
    LG.circle("fill", s * 0.27, -s * 0.2, s * 0.31)
    LG.polygon("fill", -s * 0.56, -s * 0.1, s * 0.56, -s * 0.1, 0, s * 0.62)
    Draw.set_color(BONE)
    LG.rectangle("fill", -s * 0.07, -s * 0.36, s * 0.14, s * 0.5)
    LG.rectangle("fill", -s * 0.25, -s * 0.18, s * 0.5, s * 0.14)
end

function SYMBOLS.def_x2(s, color)                                 -- 겹친 두 방패 띠
    Draw.set_color(color)
    LG.rectangle("fill", -s * 0.46, -s * 0.42, s * 0.92, s * 0.26)
    LG.rectangle("fill", -s * 0.46, s * 0.0, s * 0.92, s * 0.26)
    Draw.set_color(BONE)
    LG.rectangle("fill", -s * 0.06, -s * 0.5, s * 0.12, s * 0.9)
end

function SYMBOLS.self_fortify(s, color)                           -- 성채 톱니 + 종이 문
    Draw.set_color(color)
    LG.polygon("fill", -s * 0.5, -s * 0.18, s * 0.5, -s * 0.18, s * 0.5, s * 0.5, -s * 0.5, s * 0.5)
    for i = -1, 1 do
        LG.rectangle("fill", i * s * 0.36 - s * 0.12, -s * 0.5, s * 0.24, s * 0.34)
    end
    Draw.set_color(BONE)
    LG.rectangle("fill", -s * 0.12, s * 0.12, s * 0.24, s * 0.38)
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
        local base = scaled(ROUND[id] and SEAL or HEATER, s * 1.02)
        Draw.set_color(INK)
        LG.polygon("fill", base)
        Draw.set_color(BONE, 0.85)
        LG.setLineWidth(math.max(1, s * 0.1))
        LG.polygon("line", scaled(ROUND[id] and SEAL or HEATER, s * 0.84))
        local symbol = SYMBOLS[id]
        if symbol ~= nil then
            local r, g, b = InkTextures.tone(BuffIcons.color(id))
            symbol(s * 0.78, { r, g, b })
        end
    end
    LG.pop()
end

-- 체력 막대 위(bottom = 아이콘 줄 아래 끝)에 활성 버프 아이콘 줄. 그린 줄의 위 끝 y 를 돌려준다 (없으면 bottom)
function BuffIcons.icons(entity, cx, bottom, time)
    local list = MonsterBuffs.active_list(entity)
    local SIZE, GAP = BUFFS.icons.size, BUFFS.icons.gap           -- 그릴 때마다 읽는다 (--tune 슬라이더가 data 표를 바꾼다)
    local count = math.min(BUFFS.icons.max, #list)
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

-- 몸 오라 · 시전 예고 · 버프 연결은 먹선 그림 (ui/InkBuffs)
BuffIcons.auras = InkBuffs.auras                         -- (entity, x, y, r, time)
BuffIcons.telegraph_ground = InkBuffs.telegraph_ground   -- (entity, x, feet_y, r, time) — 몸보다 먼저 (바닥)
BuffIcons.telegraph = InkBuffs.telegraph                 -- (entity, x, y, r, time) — 몸 위 (빨려 드는 파편)
BuffIcons.links = InkBuffs.links                         -- (entity, time, r)

return BuffIcons

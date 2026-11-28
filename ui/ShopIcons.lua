-- ui/ShopIcons.lua
-- 길드 상점 품목 전용 벡터 아이콘 (ui/GuildShopTab 이 쓴다) — 굵은 먹 외곽선 + 금속 · 유리 · 돌 음영 + 은은한 빛. 규칙 계산 없음.
--   ShopIcons.draw(id, cx, cy, size, time) — id = data/shop.lua 의 day_offers (uv_pack · water_barrel · repair_kit · tempering_stone)
--   모르는 id 는 금화 심볼(ui/HudSymbols)로 그린다.
-- 사람이 그려 넣은 그림(data/art.lua 의 shop_icons — assets/ui/shop/<id>.png)이 있으면 벡터 아이콘 대신 그 그림을 같은 자리 ·
-- 같은 크기 상자에 비율을 지켜 그린다 (파일이 없거나 못 읽으면 아래 벡터 아이콘 그대로 — --missing-assets 도 같다).
--   ShopIcons.image(id) · source(id)("image" | "vector") · path(id) · reload() — 한 번만 읽고 캐시, reload() 가 다시 찾는다

local Draw = require("ui.Draw")
local HudSymbols = require("ui.HudSymbols")
local ART = require("data.art")

local ShopIcons = {}

local LG = love.graphics
local _images = {}          -- id -> Image | false (없음 · 못 읽음)
local INK = { 0.04, 0.03, 0.03 }
local BRASS, BRASS_DARK = { 0.88, 0.68, 0.32 }, { 0.52, 0.36, 0.14 }
local WHITE = { 1, 1, 1 }

local function glow(x, y, r, color, alpha)
    LG.setBlendMode("add")
    Draw.set_color(color, alpha)
    LG.circle("fill", x, y, r, 28)
    Draw.set_color(color, alpha * 0.6)
    LG.circle("fill", x, y, r * 0.6, 24)
    LG.setBlendMode("alpha")
end

local ICONS = {}

-- 고농축 UV 배터리 팩: 황동 마개 두 개 사이 유리 원통 · 보라 발광 심 · 구리 코일 감김 · 번개 표식
function ICONS.uv_pack(s, time)
    local pulse = 0.75 + 0.25 * math.sin((time or 0) * 3.2)
    glow(0, 0, s * 0.95, { 0.62, 0.30, 1.0 }, 0.16 * pulse)
    Draw.set_color(INK)
    LG.rectangle("fill", -s * 0.5, -s * 0.84, s * 1.0, s * 1.68, s * 0.14, s * 0.14)
    Draw.set_color({ 0.20, 0.12, 0.30 })
    LG.rectangle("fill", -s * 0.4, -s * 0.66, s * 0.8, s * 1.32, s * 0.08, s * 0.08)
    Draw.set_color({ 0.58 * pulse, 0.30, 0.95 * pulse })
    LG.rectangle("fill", -s * 0.16, -s * 0.6, s * 0.32, s * 1.2, s * 0.08, s * 0.08)
    Draw.set_color({ 0.72, 0.40, 0.18 })                       -- 구리 코일
    LG.setLineWidth(math.max(1.5, s * 0.08))
    for i = 0, 5 do
        local y = -s * 0.46 + i * s * 0.18
        LG.line(-s * 0.4, y, s * 0.4, y + s * 0.08)
    end
    for _, y in ipairs({ -s * 0.84, s * 0.62 }) do              -- 황동 마개
        Draw.set_color(INK)
        LG.rectangle("fill", -s * 0.58, y - s * 0.04, s * 1.16, s * 0.3, s * 0.06, s * 0.06)
        Draw.set_color(BRASS)
        LG.rectangle("fill", -s * 0.52, y, s * 1.04, s * 0.22, s * 0.05, s * 0.05)
        Draw.set_color(WHITE, 0.4)
        LG.rectangle("fill", -s * 0.48, y + s * 0.02, s * 0.96, s * 0.05)
    end
    Draw.set_color(INK)
    LG.rectangle("fill", -s * 0.14, -s * 1.0, s * 0.28, s * 0.18, s * 0.04, s * 0.04)
    Draw.set_color(BRASS_DARK)
    LG.rectangle("fill", -s * 0.1, -s * 0.98, s * 0.2, s * 0.12)
    Draw.set_color({ 1, 0.92, 0.55 })                           -- 번개 표식
    LG.polygon("fill", s * 0.06, -s * 0.32, -s * 0.12, s * 0.02, s * 0.02, s * 0.02, -s * 0.06, s * 0.3, s * 0.14, -s * 0.06,
        0, -s * 0.06)
end

-- 축복받은 정화수 병: 둥근 유리 병 · 푸른 성수 · 코르크 마개 · 성스러운 별 문양 꼬리표 · 반사광
function ICONS.water_barrel(s, time)
    local pulse = 0.8 + 0.2 * math.sin((time or 0) * 2.4)
    glow(0, s * 0.2, s * 0.9, { 0.35, 0.75, 1.0 }, 0.14 * pulse)
    Draw.set_color(INK)
    LG.circle("fill", 0, s * 0.28, s * 0.7, 28)
    LG.rectangle("fill", -s * 0.24, -s * 0.72, s * 0.48, s * 0.7)
    Draw.set_color({ 0.70, 0.84, 0.92 }, 0.55)                  -- 유리
    LG.circle("fill", 0, s * 0.28, s * 0.6, 28)
    LG.rectangle("fill", -s * 0.16, -s * 0.62, s * 0.32, s * 0.62)
    Draw.set_color({ 0.16, 0.48, 0.86 })                        -- 성수
    LG.arc("fill", "pie", 0, s * 0.28, s * 0.58, -0.25, math.pi + 0.25, 24)
    Draw.set_color({ 0.48, 0.82, 1.0 }, pulse)
    LG.ellipse("fill", 0, s * 0.16, s * 0.56, s * 0.1, 24)
    Draw.set_color({ 0.58, 0.40, 0.24 })                        -- 코르크
    LG.rectangle("fill", -s * 0.2, -s * 0.92, s * 0.4, s * 0.24, s * 0.05, s * 0.05)
    Draw.set_color(INK)
    LG.setLineWidth(1.5)
    LG.rectangle("line", -s * 0.2, -s * 0.92, s * 0.4, s * 0.24, s * 0.05, s * 0.05)
    Draw.set_color({ 0.92, 0.84, 0.64 })                        -- 꼬리표 + 별 문양
    LG.rectangle("fill", -s * 0.3, s * 0.3, s * 0.6, s * 0.36, s * 0.05, s * 0.05)
    Draw.set_color({ 0.70, 0.52, 0.18 })
    local pts = {}
    for i = 0, 9 do
        local a = -math.pi / 2 + i * math.pi / 5
        local r = i % 2 == 0 and s * 0.14 or s * 0.06
        pts[#pts + 1], pts[#pts + 2] = math.cos(a) * r, s * 0.48 + math.sin(a) * r
    end
    for _, triangle in ipairs(love.math.triangulate(pts)) do
        LG.polygon("fill", triangle)
    end
    Draw.set_color(WHITE, 0.75)
    LG.ellipse("fill", -s * 0.32, s * 0.06, s * 0.08, s * 0.2, 10)
end

-- 방벽 보강재: 쇠띠로 묶은 결계석 블록 세 개 + 리벳 + 푸른 결계 룬
function ICONS.repair_kit(s, time)
    local pulse = 0.75 + 0.25 * math.sin((time or 0) * 2)
    local blocks = { { -s * 0.86, s * 0.1, s * 0.84, s * 0.62 }, { s * 0.02, s * 0.1, s * 0.84, s * 0.62 },
        { -s * 0.44, -s * 0.56, s * 0.88, s * 0.62 } }
    for _, b in ipairs(blocks) do
        Draw.set_color(INK)
        LG.rectangle("fill", b[1] - 2, b[2] - 2, b[3] + 4, b[4] + 4, 3, 3)
        Draw.set_color({ 0.46, 0.44, 0.48 })
        LG.rectangle("fill", b[1], b[2], b[3], b[4], 2, 2)
        Draw.set_color({ 0.62, 0.60, 0.64 })
        LG.rectangle("fill", b[1], b[2], b[3], b[4] * 0.3, 2, 2)
    end
    Draw.set_color(INK)                                         -- 쇠띠
    LG.rectangle("fill", -s * 0.94, -s * 0.12, s * 1.88, s * 0.2)
    Draw.set_color({ 0.30, 0.30, 0.34 })
    LG.rectangle("fill", -s * 0.9, -s * 0.09, s * 1.8, s * 0.14)
    Draw.set_color(BRASS)
    for _, x in ipairs({ -0.72, -0.24, 0.24, 0.72 }) do
        LG.circle("fill", x * s, -s * 0.02, s * 0.06, 8)
    end
    glow(0, -s * 0.25, s * 0.4, { 0.45, 0.85, 1.0 }, 0.22 * pulse)
    Draw.set_color({ 0.55, 0.90, 1.0 }, pulse)
    LG.setLineWidth(math.max(1.5, s * 0.08))
    LG.line(0, -s * 0.5, 0, -s * 0.18)
    LG.line(-s * 0.16, -s * 0.42, 0, -s * 0.3, s * 0.16, -s * 0.42)
end

-- 연마 숫돌: 큰 숫돌 덩이(HudSymbols 의 whetstone) + 물방울 두 개 + 반짝임
function ICONS.tempering_stone(s, time)
    glow(0, 0, s * 0.8, { 0.75, 0.85, 1.0 }, 0.1)
    HudSymbols.draw("whetstone", 0, s * 0.1, s * 2, time)
    Draw.set_color({ 0.45, 0.78, 1.0 })
    for _, p in ipairs({ { -0.62, -0.5 }, { -0.38, -0.72 } }) do
        LG.circle("fill", p[1] * s, p[2] * s, s * 0.08, 10)
        LG.polygon("fill", p[1] * s - s * 0.07, p[2] * s - s * 0.02, p[1] * s + s * 0.07, p[2] * s - s * 0.02, p[1] * s,
            p[2] * s - s * 0.18)
    end
end

-- 그 품목 그림의 경로 (shop_icons.dir + <id>.png)
function ShopIcons.path(id)
    return ART.shop_icons.dir .. id .. ".png"
end

-- 사람이 그려 넣은 그림 (없거나 읽지 못하면 nil — 한 번만 시도하고, reload() 뒤에 다시 찾는다)
function ShopIcons.image(id)
    if type(id) ~= "string" or ART.shop_icons == nil then
        return nil
    end
    local image = _images[id]
    if image == nil then
        image = false
        local path = ShopIcons.path(id)
        if love.filesystem.getInfo(path, "file") ~= nil then
            local ok, loaded = pcall(LG.newImage, path, { mipmaps = true })
            if ok then
                loaded:setFilter("linear", "linear")
                pcall(loaded.setMipmapFilter, loaded, "linear")      -- 2048px 원화를 90px 칸에 줄여도 계단 · 반짝임 없이
                image = loaded
            else
                print("[ShopIcons] failed to load " .. path .. ": " .. tostring(loaded))
            end
        end
        _images[id] = image
    end
    return image or nil
end

-- 지금 그리는 경로: "image"(그려 넣은 PNG) · "vector"(코드 아이콘)
function ShopIcons.source(id)
    return ShopIcons.image(id) ~= nil and "image" or "vector"
end

function ShopIcons.reload()
    _images = {}
end

-- 원점 중심 size 상자 안에 비율을 지켜 (긴 변 = size × fit)
local function draw_image(image, size)
    local w, h = image:getDimensions()
    local scale = size * (ART.shop_icons.fit or 1) / math.max(w, h)
    LG.setColor(1, 1, 1, 1)
    LG.draw(image, 0, 0, 0, scale, scale, w / 2, h / 2)
end

function ShopIcons.draw(id, cx, cy, size, time)
    LG.push("all")
    LG.translate(cx, cy)
    local icon, image = ICONS[id], ShopIcons.image(id)
    if image ~= nil then
        draw_image(image, size)
    elseif icon ~= nil then
        icon(size / 2, time)
    else
        HudSymbols.draw("coin", 0, 0, size, time)
    end
    LG.pop()
end

return ShopIcons

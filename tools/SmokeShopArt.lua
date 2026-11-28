-- tools/SmokeShopArt.lua
-- 길드 상점 품목 그림 훅 검사 (SmokeTest 가 SmokeGuildOverhaul 다음에 실행 — 규격 _research/guild_shop_art_spec.md,
-- 그리기 ui/ShopIcons · ui/GuildShopTab, 경로 data/art.lua 의 shop_icons):
--   ① 그림 없이: 프로젝트에 PNG 가 없는 품목(--missing-assets 면 전부)은 벡터 아이콘 경로 · 선반 칸 · 안내판 메달에 시험 색이 없다
--   ② 세이브 폴더의 같은 경로(assets/ui/shop/<id>.png — 세이브 폴더가 게임 소스보다 먼저 읽힌다)에 임시 PNG(64x32 자홍)를 쓰고
--      reload() → 그 품목만 그림 경로 · 상점 탭을 오프스크린으로 그리면 선반 칸 아이콘과 안내판 메달 가운데가 자홍 ·
--      가로로 긴 그림이라 좌우만 차고 위아래는 빈다(비율 유지 · 아이콘 상자 안) · 다른 품목은 그대로
--   ③ 깨진 PNG(글자만 든 파일)는 크래시 없이 벡터 아이콘 · ④ 임시 파일을 지우고(실패해도) reload() → 처음과 같은 경로
--   (--shots: smoke_shop_art.png)

local SmokeShopArt = {}

local IMAGE_ID, BROKEN_ID = "uv_pack", "repair_kit"
local IMAGE_W, IMAGE_H = 64, 32
local SHELF_ICON, SHELF_Y, PICK_LIFT = 78, 76, -6         -- ui/GuildShopTab 의 선반 칸 아이콘 크기 · 높이 · 막 고른 칸의 들림
local MEDAL_ICON, MEDAL_X, MEDAL_Y = 92, 92, 92           -- 안내판 메달 아이콘 크기 · 안내판 기준 중심

local function check(condition, message)
    if not condition then
        error("SmokeShopArt: " .. message, 2)
    end
end

local function kit()
    return require("tools.SmokeTraceBattle").kit
end

local function magenta(r, g, b)
    return r > 0.8 and g < 0.25 and b > 0.8
end

local function remove_temp()
    local ShopIcons = require("ui.ShopIcons")
    for _, id in ipairs({ IMAGE_ID, BROKEN_ID }) do
        love.filesystem.remove(ShopIcons.path(id))          -- 세이브 폴더의 파일만 지워진다 (프로젝트 원본은 건드릴 수 없다)
    end
    local dir = require("data.art").shop_icons.dir:gsub("/+$", "")
    while dir ~= "" do                                      -- 비어 있는 세이브 폴더만 지워진다
        love.filesystem.remove(dir)
        dir = dir:match("^(.*)/[^/]*$") or ""
    end
    ShopIcons.reload()
end

local function index_of(id)
    for i, offer in ipairs(require("data.shop").day_offers) do
        if offer == id then
            return i
        end
    end
    error("SmokeShopArt: " .. id .. " is not a day offer")
end

-- 품목마다 지금 경로 ("image" | "vector")
local function sources()
    local ShopIcons, list = require("ui.ShopIcons"), {}
    for _, id in ipairs(require("data.shop").day_offers) do
        list[id] = ShopIcons.source(id)
    end
    return list
end

-- 상점 탭을 연 길드 창 (열리는 연출을 끝내고 IMAGE_ID 칸을 고른다)
local function shop_view(w)
    local view = require("ui.GuildModalView").open(w, "shop")
    view:update(0.5, 0, 0)
    view:tab_view():select(index_of(IMAGE_ID))
    check(view.tab == "shop" and view:tab_view().selected == IMAGE_ID, "the shop tab opens with the test item picked")
    return view
end

-- 선반 칸 아이콘 · 안내판 메달 아이콘의 중심
local function centres()
    local r, ct = require("ui.GuildShopTab").slot_rect(index_of(IMAGE_ID)), require("data.layout").guild.shop_counter
    return { x = r.x + r.w / 2, y = r.y + SHELF_Y + PICK_LIFT, size = SHELF_ICON },
        { x = ct.x + MEDAL_X, y = ct.y + MEDAL_Y, size = MEDAL_ICON }
end

local function at(data, x, y)
    return kit().any_pixel(data, x, y, 2, magenta)
end

-- ① 그림 없이: 파일이 없는 품목은 벡터 아이콘
local function check_without(missing_assets)
    local ShopIcons = require("ui.ShopIcons")
    local base, images = sources(), 0
    for id, source in pairs(base) do
        local on_disk = love.filesystem.getInfo(ShopIcons.path(id), "file") ~= nil
        check(on_disk or source == "vector", id .. " has no PNG, so it uses the vector icon")
        check(not missing_assets or source == "vector", id .. " uses the vector icon with --missing-assets")
        images = images + (source == "image" and 1 or 0)
    end
    local w = require("systems.Workshop")({ difficulty = "broker" })
    local view = shop_view(w)
    local data = kit().render(nil, false, function() view:draw() end)
    w:destroy()
    if base[IMAGE_ID] == "vector" then
        local shelf, medal = centres()
        check(not at(data, shelf.x, shelf.y) and not at(data, medal.x, medal.y), "the vector icons carry no test colour")
    end
    return base, images
end

-- 64x32 불투명 자홍 (가로로 긴 그림 — 비율 유지 검사)
local function write_image(path)
    local data = love.image.newImageData(IMAGE_W, IMAGE_H)
    data:mapPixel(function()
        return 1, 0, 1, 1
    end)
    data:encode("png", path)
end

-- 아이콘 상자(size) 안에 비율을 지켜: 좌우 끝 근처는 자홍 · 위아래(높이의 절반 + 여유)는 비어 있다
local function check_fit(data, spot, what)
    local half_w, half_h = spot.size / 2, spot.size * IMAGE_H / IMAGE_W / 2
    check(at(data, spot.x, spot.y), what .. " draws the PNG at the icon centre")
    check(at(data, spot.x - half_w + 4, spot.y) and at(data, spot.x + half_w - 4, spot.y), what .. " fills the icon box width")
    check(not at(data, spot.x - half_w - 5, spot.y) and not at(data, spot.x + half_w + 5, spot.y), what .. " stays inside the icon box")
    check(not at(data, spot.x, spot.y - half_h - 6) and not at(data, spot.x, spot.y + half_h + 6),
        what .. " keeps the aspect ratio (a wide image leaves the top and bottom empty)")
end

-- ② 임시 PNG → 그 품목만 그림 경로 · 선반 칸 · 안내판 메달 픽셀
local function check_with_image(base, shots)
    local ShopIcons, ART = require("ui.ShopIcons"), require("data.art")
    love.filesystem.createDirectory((ART.shop_icons.dir:gsub("/+$", "")))
    write_image(ShopIcons.path(IMAGE_ID))
    check(ShopIcons.source(IMAGE_ID) == base[IMAGE_ID], "the image cache holds until reload()")
    ShopIcons.reload()
    local now = sources()
    check(now[IMAGE_ID] == "image" and ShopIcons.image(IMAGE_ID):getWidth() == IMAGE_W, "reload() picks up the dropped PNG")
    for id, source in pairs(base) do
        check(id == IMAGE_ID or now[id] == source, id .. " keeps its own path")
    end
    local w = require("systems.Workshop")({ difficulty = "broker" })
    local view = shop_view(w)
    local data = kit().render("smoke_shop_art.png", shots, function() view:draw() end)
    w:destroy()
    local shelf, medal = centres()
    check_fit(data, shelf, "the shelf slot icon")
    check_fit(data, medal, "the counter medallion")
end

-- ③ 깨진 파일: 크래시 없이 벡터 (그림을 그려도 멀쩡하다)
local function check_broken()
    local ShopIcons = require("ui.ShopIcons")
    love.filesystem.write(ShopIcons.path(BROKEN_ID), "not a png")
    ShopIcons.reload()
    check(ShopIcons.image(BROKEN_ID) == nil and ShopIcons.source(BROKEN_ID) == "vector", "a broken PNG falls back to the vector icon")
    check(ShopIcons.source(IMAGE_ID) == "image", "a broken file does not affect the other items")
    local w = require("systems.Workshop")({ difficulty = "broker" })
    local view = shop_view(w)
    view:tab_view():select(index_of(BROKEN_ID))
    kit().render(nil, false, function() view:draw() end)
    w:destroy()
end

function SmokeShopArt.run(log, shots, missing_assets)
    remove_temp()                                           -- 이전 실행이 강제 종료되어 남은 임시 파일까지
    local base, images
    local ok, err = pcall(function()
        base, images = check_without(missing_assets)
        check_with_image(base, shots)
        check_broken()
    end)
    remove_temp()
    if not ok then
        error(err, 0)
    end
    for id, source in pairs(sources()) do
        check(source == base[id], id .. " returns to its first path once the temp files are gone")
    end
    log("shop art ok (%d/%d items use a dropped PNG; without one the vector icon draws; a temp PNG in the save dir is picked up "
        .. "after reload and fills the shelf slot icon and counter medallion aspect-correct inside the icon box; a broken file "
        .. "falls back; temp files removed)", images, #require("data.shop").day_offers)
end

return SmokeShopArt

-- tools/SmokeInkVfx.lua
-- 패치 F 먹선 VFX 검사 (SmokeTest 가 SmokeVfx 다음에 실행 — data/ink_vfx.lua · ui/InkTextures · InkShapes · InkFx · InkRecipes ·
-- InkBuffs · UvLens · CursorFx):
--   ① InkTextures 6종 폴백 생성(단단한 경계 — 반투명 가장자리가 불투명 몫보다 작다 · 파편은 길쭉한 각진 모양) · 세이브 폴더 임시 PNG
--      오버라이드는 reload() 뒤에만 · 깨진 PNG = 폴백 · 꺼짐 = 다각형 폴백 · 임시 파일 정리
--   ② UV 돋보기 임시 PNG: 렌즈 유리 가운데가 포인터에 정확히 · 유리 반지름 = 스캔 반경 · 깨진 파일 / 파일 없음 = 코드 돋보기
--   ③ 주인공 타격 · 방어막 파괴 · 커서 클릭 · 시전 결계 문양 · 스킬 시전 예고 · 곡선 먹선 리본 · 버프 오라: 생성 → 갱신 → 수명 끝까지
--      크래시 없음 · 개수가 0 으로 돌아온다
--   ④ 오프스크린 견본(--shots: smoke_ink_vfx.png) — tools/SmokeInkVfxShowcase: 형광 하얀 번짐 0 · 패널마다 먹선 · 직선 레이저 없음

local SmokeInkVfx = {}

local TEMP_SHARD, TEMP_BROKEN = "ink_shard", "ink_blot"

local function check(condition, message)
    if not condition then
        error("SmokeInkVfx: " .. message, 2)
    end
end

local function remove_dir_chain(dir)
    while dir ~= "" do                                      -- 비어 있는 세이브 폴더만 지워진다
        love.filesystem.remove(dir)
        dir = dir:match("^(.*)/[^/]*$") or ""
    end
end

local function remove_temp()
    local InkTextures, UvLens, INK = require("ui.InkTextures"), require("ui.UvLens"), require("data.ink_vfx")
    for _, id in ipairs({ TEMP_SHARD, TEMP_BROKEN }) do
        love.filesystem.remove(InkTextures.path(id))
    end
    love.filesystem.remove(UvLens.path())
    remove_dir_chain(INK.dir)
    remove_dir_chain((UvLens.path():match("^(.*)/[^/]*$")))
    InkTextures.reload()
    UvLens.reload()
end

-- ① 폴백 텍스처: 단단한 경계 · 각진 파편
local function check_shapes(missing_assets)
    local InkShapes, InkTextures, INK = require("ui.InkShapes"), require("ui.InkTextures"), require("data.ink_vfx")
    check(#INK.order == 6, "six ink texture slots")
    for _, id in ipairs(INK.order) do
        local source = InkTextures.source(id)
        local on_disk = love.filesystem.getInfo(InkTextures.path(id), "file") ~= nil
        check(source == (on_disk and "image" or "generated"), id .. " uses " .. (on_disk and "its PNG" or "the generated fallback"))
        check(not missing_assets or source == "generated", id .. " is generated with --missing-assets")
        local size = INK.textures[id].size
        local data = InkShapes.build(id, size)
        check(data ~= nil and data:getWidth() == size, id .. " fallback ImageData builds")
        local opaque, soft = 0, 0
        local min_x, max_x, min_y, max_y = size, 0, size, 0
        for y = 0, size - 1 do
            for x = 0, size - 1 do
                local _, _, _, a = data:getPixel(x, y)
                if a >= 0.95 then
                    opaque = opaque + 1
                    min_x, max_x, min_y, max_y = math.min(min_x, x), math.max(max_x, x), math.min(min_y, y), math.max(max_y, y)
                elseif a > 0.05 then
                    soft = soft + 1
                end
            end
        end
        check(opaque > size * 2 and soft < opaque * 0.6, string.format("%s has hard edges (opaque %d, soft %d)", id, opaque, soft))
        if id == "ink_shard" then
            check(max_x - min_x > (max_y - min_y) * 1.4, "ink_shard is a long angular sliver, not a round dot")
        end
    end
end

-- ① 임시 PNG 오버라이드 · 깨진 파일 · 꺼짐
local function check_override()
    local InkTextures, INK = require("ui.InkTextures"), require("data.ink_vfx")
    love.filesystem.createDirectory(INK.dir)
    local data = love.image.newImageData(40, 20)
    data:mapPixel(function() return 1, 1, 1, 1 end)
    data:encode("png", InkTextures.path(TEMP_SHARD))
    love.filesystem.write(InkTextures.path(TEMP_BROKEN), "not a png")
    check(InkTextures.source(TEMP_SHARD) == "generated", "the texture cache holds until reload()")
    InkTextures.reload()
    check(InkTextures.source(TEMP_SHARD) == "image" and InkTextures.get(TEMP_SHARD):getWidth() == 40, "reload() picks up a dropped PNG")
    check(InkTextures.source(TEMP_BROKEN) == "generated" and InkTextures.get(TEMP_BROKEN) ~= nil, "a broken PNG falls back to the generated texture")
    InkTextures.set_enabled(false)
    local canvas = love.graphics.newCanvas(64, 64)
    love.graphics.push("all")
    love.graphics.setCanvas(canvas)
    check(InkTextures.draw("ink_shard", 32, 32, 0, 30, 15, { 1, 0.5, 0.2 }, 1) == false, "disabled textures draw the polygon fallback")
    love.graphics.setCanvas()
    love.graphics.pop()
    InkTextures.set_enabled(true)
end

-- ② UV 돋보기: 임시 PNG 의 렌즈 유리 가운데 = 포인터 · 깨진 파일 · 파일 없음 = 코드 돋보기
local function check_uv_lens()
    local UvLens, ART = require("ui.UvLens"), require("data.art")
    remove_temp()
    check(UvLens.source() == (love.filesystem.getInfo(UvLens.path(), "file") and "image" or "vector"), "the lens starts on its own path")
    love.filesystem.createDirectory((UvLens.path():match("^(.*)/[^/]*$")))
    local data = love.image.newImageData(200, 200)
    data:mapPixel(function(x, y) return 0.7, 0.55, 0.3, (math.abs(x - 100) < 20 and math.abs(y - 100) < 20) and 0 or 1 end)
    data:encode("png", UvLens.path())
    UvLens.reload()
    check(UvLens.source() == "image", "a dropped uv_lens.png replaces the code frame")
    local px, py, radius = 412.5, 287.25, 52
    local x, y, scale, gx, gy = UvLens.placement(px, py, radius)
    check(math.abs(gx - px) < 1e-6 and math.abs(gy - py) < 1e-6, "the lens glass centre sits exactly on the scan pointer")
    local L = ART.uv_lens                                  -- 유리 원은 그림 가운데가 아니다 (사람 원화 — 손잡이 쪽으로 치우친다)
    check(math.abs(scale - radius / (L.glass_radius_ratio * 200)) < 1e-9 and math.abs(x - (px - L.glass_cx * 200 * scale)) < 1e-6
        and math.abs(y - (py - L.glass_cy * 200 * scale)) < 1e-6, "the glass radius matches the scan radius")
    love.filesystem.write(UvLens.path(), "not a png")
    UvLens.reload()
    check(UvLens.source() == "vector", "a broken uv_lens.png falls back to the ink and brass code lens")
    remove_temp()
    check(UvLens.source() == "vector" or love.filesystem.getInfo(UvLens.path(), "file") ~= nil, "no file = code lens")
end

-- ③ 생성 → 갱신 → 수명 끝 (크래시 없음)
local function check_lifecycle()
    local Effects, CursorFx, CURSORS = require("ui.Effects"), require("ui.CursorFx"), require("data.cursors")
    local fx = Effects()
    fx:ink_fx("hero_strike", 300, 300, { size = 40, facing = 1, color = { 1, 0.5, 0.2 } })
    fx:ink_fx("hero_strike", 360, 300, { size = 40, facing = -1, color = { 0.6, 0.4, 1 }, crit = true })
    fx:ink_fx("shield_break", 420, 300, { size = 30, color = { 0.36, 0.92, 0.86 } })
    fx:ink_fx("sigil_burst", 480, 300, { size = 60 })
    local first = fx:ink_count()
    check(first >= 3 + 2 * 5 and fx.ink:stamp_count() >= 5, "ink strikes spawn arcs, stamps and shards")
    for _ = 1, 60 do fx:update(1 / 30) end
    check(fx:ink_count() == 0, "ink effects expire cleanly")
    local ok, err = pcall(function() fx:ink_fx("laser", 0, 0) end)
    check(not ok and tostring(err):find("unknown ink recipe", 1, true), "unknown ink recipes are rejected")
    CursorFx.clear()
    CursorFx.spawn_click(200, 200, "default", CURSORS.hammer.ripple, true)
    CursorFx.spawn_click(260, 200, "appraise", CURSORS.states.appraise.ripple, false)
    check(CursorFx.ripple_count() == 2 and CursorFx.particle_count() >= 2 * 5, "a click = one brush arc + metal shards + dust")
    CursorFx.update(0.3)
    check(CursorFx.ripple_count() == 0 and CursorFx.particle_count() == 0, "click ink is gone within 0.3 s")
end

function SmokeInkVfx.run(log, shots, missing_assets)
    remove_temp()                                           -- 이전 실행이 강제 종료되어 남은 임시 파일까지
    local ok, err = pcall(function()
        check_shapes(missing_assets)
        check_override()
        check_uv_lens()
        check_lifecycle()
        require("tools.SmokeInkVfxShowcase").run(check, shots)
    end)
    remove_temp()
    require("ui.InkTextures").set_enabled(true)
    require("ui.CursorFx").clear()
    if not ok then
        error(err, 0)
    end
    log("ink vfx ok (6 hard-edged ink textures, PNG override after reload, broken PNG + disabled fallbacks; UV lens PNG glass centre on "
        .. "the pointer, code lens fallback; ink strike/shield/click/sigil lifecycles; showcase: no blown-out glow, ink in every "
        .. "panel, curved ribbons with no straight laser)")
end

return SmokeInkVfx

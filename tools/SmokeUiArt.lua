-- tools/SmokeUiArt.lua
-- HUD · 도구 원화의 받을 자리 (ui/UiArt · data/ui_art.lua) 검사:
--   빈 폴더 = 모든 그리기가 false (코드 폴백) · 세이브 폴더의 임시 PNG 로 8항목 인식 · 9-슬라이스 칩 틀 · 자물쇠 · 도구 아이콘 ·
--   브러시 커서의 닿는 점이 포인터에 오는지 · 레버는 2장이 다 있어야 · 깨진 PNG = 폴백 · 임시 파일 정리.

local SmokeUiArt = {}

local DIR = "smoke_ui_art"

local function check(ok, message)
    if not ok then
        error("SmokeUiArt: " .. message, 2)
    end
end

local function solid(w, h, r, g, b)
    local data = love.image.newImageData(w, h)
    data:mapPixel(function() return r, g, b, 1 end)
    return data
end

local function write(path, data)
    local folder = path:match("^(.*)/[^/]+$")
    love.filesystem.createDirectory(folder)
    check(love.filesystem.write(path, data:encode("png")), "could not write " .. path)
end

local function render(fn)
    local LG = love.graphics
    local canvas = LG.newCanvas(240, 160)
    LG.push("all")
    LG.setCanvas(canvas)
    LG.origin()
    LG.clear(0, 0, 0, 1)
    fn()
    LG.pop()
    return canvas:newImageData()
end

local function near(data, x, y, r, g, b)
    local pr, pg, pb = data:getPixel(x, y)
    return math.abs(pr - r) < 0.08 and math.abs(pg - g) < 0.08 and math.abs(pb - b) < 0.08
end

local function cleanup(files)
    for _, path in ipairs(files) do
        love.filesystem.remove(path)
    end
    for _, folder in ipairs({ DIR .. "/hud", DIR .. "/tools", DIR }) do
        love.filesystem.remove(folder)
    end
end

local function run_checks(files)
    local UiArt = require("ui.UiArt")
    local UI_ART = require("data.ui_art")
    local ART = require("data.art")
    love.filesystem.createDirectory(DIR)
    UiArt.set_dir(DIR)
    for _, id in ipairs(UI_ART.order) do
        check(not UiArt.has(id), id .. " should be missing in an empty folder")
    end
    check(not UiArt.nine("hud_chip", 0, 0, 80, 40) and not UiArt.draw("grid_lock", 10, 10, 20)
        and not UiArt.fill("lever_on", 0, 0, 40, 40), "missing art must return false (code fallback)")

    for _, id in ipairs(UI_ART.order) do
        local path = DIR .. "/" .. UI_ART.items[id].file
        files[#files + 1] = path
        if id == "brush_cursor" then                 -- 붉은 바탕 + 닿는 점 둘레만 초록
            local data = solid(64, 128, 1, 0, 0)
            local hx, hy = math.floor(64 * ART.brush_cursor.hot_x), math.floor(128 * ART.brush_cursor.hot_y)
            for y = math.max(0, hy - 8), math.min(127, hy + 8) do
                for x = math.max(0, hx - 8), math.min(63, hx + 8) do
                    data:setPixel(x, y, 0, 1, 0, 1)
                end
            end
            write(path, data)
        elseif id == "lever_on" then
            write(path, solid(130, 136, 1, 0.2, 0.1))
        else
            write(path, solid(128, 96, 0.2, 0.4, 0.8))
        end
    end
    UiArt.reload()
    local found = 0
    for _, entry in ipairs(UiArt.status()) do
        found = found + (entry.found and 1 or 0)
    end
    check(found == #UI_ART.order, "all " .. #UI_ART.order .. " art hooks should be recognised, got " .. found)

    local data = render(function()
        check(UiArt.nine("hud_chip", 20, 20, 120, 44), "the chip frame should draw")
        check(UiArt.draw("grid_lock", 200, 40, 30), "the lock should draw")
    end)
    check(near(data, 80, 42, 0.2, 0.4, 0.8), "the chip frame fills its rect")
    check(near(data, 4, 4, 0, 0, 0), "nothing draws outside the chip rect")
    check(near(data, 200, 40, 0.2, 0.4, 0.8), "the lock draws at its centre")

    local spec = ART.brush_cursor
    data = render(function()
        check(UiArt.draw("brush_cursor", 120, 110, spec.size, { rotation = spec.tilt, ox = spec.hot_x, oy = spec.hot_y }),
            "the brush cursor should draw")
    end)
    check(near(data, 120, 109, 0, 1, 0) or near(data, 120, 110, 0, 1, 0), "the brush hot spot lands on the pointer")

    data = render(function()
        check(UiArt.fill("lever_on", 40, 10, 130, 136), "the ON lever should draw")
    end)
    check(near(data, 105, 78, 1, 0.2, 0.1), "the lever art fills the button rect")

    local ButtonDecor = require("ui.ButtonDecor")
    data = render(function() ButtonDecor.tile_icon("uv", 60, 60, 34, { 1, 1, 1 }, 1) end)
    check(near(data, 60, 60, 0.2, 0.4, 0.8), "the UV tool tile uses the dropped icon")

    love.filesystem.remove(DIR .. "/" .. UI_ART.items.lever_on.file)
    UiArt.reload()
    check(UiArt.has("lever_off") and not UiArt.has("lever_on"), "the lever needs both images (one missing = code lever)")
    love.filesystem.write(DIR .. "/" .. UI_ART.items.grid_lock.file, "not a png")
    UiArt.reload()
    check(not UiArt.has("grid_lock"), "a broken PNG falls back to the code icon")
    UiArt.set_enabled(false)
    check(not UiArt.has("hud_chip"), "disabled art returns nothing")
    UiArt.set_enabled(true)
end

function SmokeUiArt.run(log)
    local UiArt = require("ui.UiArt")
    local files = {}
    local ok, err = pcall(run_checks, files)
    cleanup(files)
    UiArt.set_dir(nil)
    if not ok then
        error(err, 0)
    end
    log("ui art ok (8 hooks: empty folder = code fallback, temp PNGs recognised, chip frame 9-slice, lock, tool tile icon, "
        .. "brush hot spot on the pointer, lever needs both images, broken PNG falls back; temp files removed)")
end

return SmokeUiArt

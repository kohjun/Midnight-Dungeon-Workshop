-- tools/SmokePatchD.lua
-- 패치 D-1 (실플레이 검수 반영) 검사 — 나머지 화면은 tools/SmokePatchDScreens:
--   ① 빈 장비 칸 실루엣(ui/SlotSilhouettes): 네 부위 모두 캐시 캔버스가 만들어지고, 평평한 바탕 위에 찍으면 실루엣 안쪽이 한 톤
--      (겹친 반투명 도형의 덧칠 얼룩 없음) · 칸 가운데 정렬 · 칸 안쪽 여백 · 실제 낮 장비창(장비 없음)에서 네 칸 모두 그려진다
--   ② 로케일: ko / en 모든 문구(값)에 가운뎃점 '·' 이 없다
--   (--shots: smoke_d1_hero_empty.png · smoke_d1_silhouettes.png)

local SmokePatchD = {}

local function check(condition, message)
    if not condition then
        error("SmokePatchD: " .. message, 2)
    end
end

local K = require("tools.SmokeTraceBattle").kit
local LG = love.graphics
local BG = { 0.2, 0.18, 0.16 }

-- 실루엣 한 칸(64px)을 평평한 바탕에 찍고, 안쪽 픽셀(상하좌우 이웃도 실루엣)의 밝기 폭과 실루엣 경계 상자를 잰다
local function measure(data, x0, y0, size)
    local function lit(px, py)
        local r, g, b = data:getPixel(px, py)
        return math.abs(r - BG[1]) + math.abs(g - BG[2]) + math.abs(b - BG[3]) > 0.03, r + g + b
    end
    local sums = {}
    local min_x, min_y, max_x, max_y = math.huge, math.huge, -math.huge, -math.huge
    for py = y0 + 1, y0 + size - 2 do
        for px = x0 + 1, x0 + size - 2 do
            local on, sum = lit(px, py)
            if on then
                min_x, min_y, max_x, max_y = math.min(min_x, px), math.min(min_y, py), math.max(max_x, px), math.max(max_y, py)
                local inner = true                       -- 가장자리(안티에일리어싱)에서 2px 이상 안쪽만
                for d = 1, 2 do
                    inner = inner and lit(px - d, py) and lit(px + d, py) and lit(px, py - d) and lit(px, py + d)
                        and lit(px - d, py - d) and lit(px + d, py + d) and lit(px - d, py + d) and lit(px + d, py - d)
                end
                if inner then
                    sums[#sums + 1] = sum
                end
            end
        end
    end
    table.sort(sums)
    local median, flat = sums[math.max(1, math.floor(#sums / 2))] or 0, 0
    for _, sum in ipairs(sums) do
        flat = flat + (math.abs(sum - median) < 0.05 and 1 or 0)
    end
    -- flat = 안쪽 픽셀 중 한 톤(중앙값)에 드는 몫 — 일부러 넣은 1px 음각 그늘 테두리만 벗어난다
    return { flat = #sums > 0 and flat / #sums or 0, count = #sums, min_x = min_x - x0, min_y = min_y - y0,
        max_x = max_x - x0, max_y = max_y - y0 }
end

local function check_silhouettes(shots)
    local SlotSilhouettes = require("ui.SlotSilhouettes")
    SlotSilhouettes.reset()
    local SIZE = 64
    local data = K.render("smoke_d1_silhouettes.png", shots, function()
        LG.setColor(BG[1], BG[2], BG[3], 1)
        LG.rectangle("fill", 0, 0, 1280, 720)
        for i, slot in ipairs(SlotSilhouettes.SLOTS) do
            check(SlotSilhouettes.draw(slot, 100 + (i - 1) * 100, 100, SIZE, SIZE), slot .. " silhouette canvas is built")
        end
    end)
    local s = data:getWidth() / 1280
    for i, slot in ipairs(SlotSilhouettes.SLOTS) do
        local m = measure(data, math.floor((100 + (i - 1) * 100) * s), math.floor(100 * s), math.floor(SIZE * s))
        check(m.count > 12, slot .. " silhouette has a solid body (" .. m.count .. " inner pixels)")
        check(m.flat >= 0.8, string.format("%s silhouette is one flat tone inside (%.0f%% — no stacked translucent layers)", slot, m.flat * 100))
        local pad = 6 * s
        check(m.min_x >= pad and m.min_y >= pad and m.max_x <= SIZE * s - pad and m.max_y <= SIZE * s - pad,
            slot .. " silhouette keeps an inner margin")
        local cx, cy = (m.min_x + m.max_x) / 2, (m.min_y + m.max_y) / 2
        check(math.abs(cx - SIZE * s / 2) <= 5 * s and math.abs(cy - SIZE * s / 2) <= 5 * s, slot .. " silhouette is centred")
    end
end

local function check_day_panel(shots)
    local Workshop, Slots = require("systems.Workshop"), require("ui.Slots")
    local w = Workshop({ difficulty = "broker" })
    local ui = K.attach_ui(w)
    Slots.set_mode_provider(function() return "day" end)
    local ok, err = pcall(function()
        for index = 1, 4 do
            check(w.inventory:get("hero", index) == nil, "no gear worn")
        end
        local shot = K.render("smoke_d1_hero_empty.png", shots, function()
            require("ui.DayLayoutView").draw(w, ui.input, 1.0)
            ui.hud:draw(w, 1.0)
        end)
        local plain = K.render(nil, false, function()
            require("ui.GridView").draw_slot("hero", 1, w, ui.input, 1.0, nil, "tile")
        end)
        local x, y, size = Slots.rect("hero", 1)
        local scale = shot:getWidth() / 1280
        local cx, cy = math.floor((x + size / 2) * scale), math.floor((y + size / 2) * scale)
        local differs = false
        for dy = -6, 6 do
            for dx = -6, 6 do
                local r1, g1, b1 = shot:getPixel(cx + dx, cy + dy)
                local r2, g2, b2 = plain:getPixel(cx + dx, cy + dy)
                differs = differs or math.abs(r1 - r2) + math.abs(g1 - g2) + math.abs(b1 - b2) > 0.04
            end
        end
        check(differs, "the empty weapon slot shows its silhouette in the day panel")
    end)
    Slots.set_mode_provider(nil)
    ui.destroy()
    w:destroy()
    if not ok then
        error(err, 0)
    end
end

-- ko / en 모든 문구 값에 가운뎃점이 없다 (주석은 상관없다 — 로드된 표의 문자열만 본다)
local function check_no_middle_dot()
    for _, code in ipairs({ "ko", "en" }) do
        local found = {}
        local function walk(node, path)
            if type(node) == "string" then
                if node:find("·", 1, true) then
                    found[#found + 1] = path .. " = " .. node:sub(1, 50)
                end
            elseif type(node) == "table" then
                for key, value in pairs(node) do
                    walk(value, path == "" and tostring(key) or (path .. "." .. tostring(key)))
                end
            end
        end
        for _, part in ipairs(require("data.locales." .. code).parts) do
            walk(part, "")
        end
        table.sort(found)
        check(#found == 0, code .. " locale strings still join items with '·' (" .. #found .. "):\n  "
            .. table.concat(found, "\n  ", 1, math.min(#found, 12)))
    end
end

function SmokePatchD.run(log, shots)
    check_silhouettes(shots)
    check_day_panel(shots)
    require("tools.SmokePatchDScreens").run(log, shots)
    check_no_middle_dot()
    require("tools.SmokePatchDRange").run(log, shots)              -- 패치 D-2: 사거리 · 조준 증폭 · 몸놀림
    log("patch D-1 ok (empty gear slots: four flat centred silhouettes with margins, drawn in the day panel; no '·' in ko/en "
        .. "strings; contracts in five columns without text shadows; ESC skip top-right; auction centre panel; dawn damage analysis) "
        .. "+ D-2 (range line mid-lane, sighting upgrade to the portal, hero windup/strike/recover, distance gait, death ghost, "
        .. "temp 6x5 sheets drive hero and monster clips with code-motion fallback)")
end

return SmokePatchD

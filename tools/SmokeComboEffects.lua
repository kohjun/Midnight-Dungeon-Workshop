-- 조합 다섯 가지의 실제 렌더링, 배속 보정, 수명, 구독 해제. --shots 로 시간대별 비교 시트를 남긴다.
local SmokeComboEffects = {}
local LG = love.graphics
local RULES = require("data.relic_combos")
local Settings = require("systems.Settings")
local ComboEffects = require("ui.ComboEffects")
local EventBus = require("core.EventBus")
local Draw = require("ui.Draw")

local function sample(id, x, y)
    local near = { { x = x - 73, y = y + 21 }, { x = x + 77, y = y - 18 } }
    local m = { x = x, y = y, dead = id == "harvest" }
    local targets = id == "hellfire" and near or (id == "plasma" and { m, near[1], near[2] } or { m })
    return { id = id, a = 2, b = 7, x = x, y = y, targets = targets }
end

local function capture(canvas, effects)
    LG.setCanvas(canvas)
    LG.clear(0, 0, 0, 0)
    LG.setLineWidth(3)
    effects:draw()
    assert(LG.getLineWidth() == 3, "combo effects leaked graphics state")
    LG.setCanvas()
    local frame, filled = canvas:newImageData(), 0
    for y = 0, 219, 3 do
        for x = 0, 239, 3 do
            local _, _, _, a = frame:getPixel(x, y)
            if a > 0.12 then filled = filled + 1 end
        end
    end
    return filled, frame:getString()
end

local function check_effects()
    local shots = require("ui.AttackEffects")(require("ui.Effects")())
    local canvas = LG.newCanvas(240, 220, { dpiscale = 1 })
    local seen = {}
    for _, id in ipairs(RULES.order) do
        local effects = shots._combos
        Settings.set("night_speed", 1)
        Settings.set("shake", 1)
        local event = sample(id, 120, 120)
        EventBus.emit("combat:relic_combo", event)
        assert(#effects.active == 1 and effects.active[1].id == id, id .. " did not reach AttackEffects")
        effects:update(0.12)
        local count, start = capture(canvas, effects)
        assert(count > 12 and not seen[start], id .. " absent or duplicated")
        seen[start] = true
        effects:reset()
        Settings.set("night_speed", 2)
        effects:cast(event)
        effects:update(0.24)
        local _, fast = capture(canvas, effects)
        assert(start == fast, id .. " changes at double speed")
        Settings.set("shake", 0)
        effects:update(0.28)
        local later, frame = capture(canvas, effects)
        assert(later > 8 and frame ~= start, id .. " frozen or invisible with shake off")
        effects:update(2)
        assert(#effects.active == 0 and capture(canvas, effects) == 0, id .. " did not expire")
    end
    local event = sample("hellfire", 120, 120)
    for _ = 1, 24 do shots._combos:cast(event) end
    assert(#shots._combos.active == 12, "combo queue is unbounded")
    shots._combos:reset()
    shots:destroy()
    EventBus.emit("combat:relic_combo", event)
    assert(#shots._combos.active == 0, "combo listener survived destroy")
end

local function sprite(id, x, y, size, alpha)
    local image = require("ui.SpriteBank").image(id)
    if not image then return end
    local w, h = image:getDimensions()
    local s = size / math.max(w, h)
    LG.setColor(1, 1, 1, alpha)
    LG.draw(image, x, y, 0, s, s, w / 2, h / 2)
end

local function star_row(x, y)
    Draw.set_color(ComboEffects.colors.harvest)
    for j = -2, 2 do
        local cx = x + j * 9
        for k = 0, 4 do
            local angle = k * math.pi * 0.4 - math.pi * 0.5
            LG.polygon("fill", cx + 4.6 * math.cos(angle), y + 4.6 * math.sin(angle),
                cx + 2.1 * math.cos(angle - 1.26), y + 2.1 * math.sin(angle - 1.26),
                cx + 2.1 * math.cos(angle + 1.26), y + 2.1 * math.sin(angle + 1.26))
        end
    end
end

local function preview()
    local I18n = require("systems.I18n")
    local lane = require("data.layout").night.lane
    local scenery = require("ui.LaneScenery")
    local canvas = LG.newCanvas(1320, 734, { dpiscale = 1 })
    LG.setCanvas(canvas)
    LG.clear(0.046, 0.038, 0.070, 1)
    for i, id in ipairs(RULES.order) do
        local x = (i - 0.5) * 260 + 10
        local c = ComboEffects.colors[id]
        Draw.text(I18n.t("combo." .. id .. ".name"), x - 124, 13, 248, "center", "card_title", c)
        local examples = RULES[id].examples
        sprite(examples[1], x - 32, 72, 44, 1)
        sprite(examples[2], x + 32, 72, 44, 1)
        if id == "twin" then
            star_row(x - 32, 96)
            star_row(x + 32, 96)
        end
        Draw.text("+", x - 16, 59, 32, "center", "value", c)
        for j, progress in ipairs({ 0.12, 0.36, 0.68 }) do
            local y = 220 + (j - 1) * 207
            LG.setScissor(x - 127, y - 116, 254, 201)
            LG.push()
            LG.translate(x - 835, y - 414)
            scenery.draw_background(lane)
            LG.pop()
            LG.setColor(0.035, 0.025, 0.08, 0.37)
            LG.rectangle("fill", x - 127, y - 116, 254, 201)
            local e = sample(id, x, y)
            if id == "hellfire" or id == "plasma" then
                sprite("slime", x - 73, y + 21, 51, 0.94)
                sprite("slime", x + 77, y - 18, 51, 0.94)
            end
            local kill = id == "hellfire" or id == "harvest"
            sprite("goblin", x, y, 76, kill and (1 - progress) ^ 3 or 0.9)
            local effects = ComboEffects()
            effects:cast(e)
            effects.active[1].t = progress
            effects:draw()
            LG.setScissor()
        end
    end
    LG.setCanvas()
    canvas:newImageData():encode("png", "smoke_combo_effects.png")
end

function SmokeComboEffects.run(log, shots)
    local speed, shake = Settings.get("night_speed"), Settings.get("shake")
    LG.push("all")
    LG.origin()
    LG.setScissor()
    check_effects()
    Settings.set("night_speed", speed)
    Settings.set("shake", shake)
    if shots then preview() end
    LG.pop()
    log("combo effects ok (5 distinct animated attacks, pixel checks, speed, shake, expiry, crowd cap, unsubscribe)")
end

return SmokeComboEffects

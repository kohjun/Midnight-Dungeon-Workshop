-- tools/SmokeIdleShots.lua
-- 대기 생동감 육안 검수용 스크린샷 (tools/SmokeIdleAnim 이 --shots 일 때 부른다):
--   smoke_idle_day.png   : 낮 카운터 — 손님 초상(부분 흔들림) 두 시각을 위아래로
--   smoke_idle_clerk.png : 길드 카운터의 엘리나 — 두 시각을 나란히
--   smoke_idle_night.png : 밤 레인 — 주인공과 선 몬스터들
-- 얼굴이 찌그러지지 않았는지 · 발과 카운터 선이 그대로인지 눈으로 본다.

local SmokeIdleShots = {}

local LAYOUT = require("data.layout")

local function place(combat, id, x, y)
    local monster = require("entities.Monster")(id, x, y, 1, 0, 1, LAYOUT.night.field_scale)
    monster.speed = 0
    combat.monsters[#combat.monsters + 1] = monster
    return monster
end

function SmokeIdleShots.run(shots)
    local K, Slots = require("tools.SmokeTraceBattle").kit, require("ui.Slots")
    local Workshop = require("systems.Workshop")

    Slots.set_mode_provider(function() return "day" end)
    local w = Workshop({ difficulty = "broker", starter = true })
    local ui = K.attach_ui(w)
    if w.appraisal:bench_item() == nil then
        w.appraisal:summon_customer()
    end
    local card = LAYOUT.day.customer_card
    local item = w.appraisal:bench_item()
    K.render("smoke_idle_day.png", shots, function()
        require("ui.RoomBackdrop").draw("day")
        require("ui.DayLayoutView").draw(w, ui.input, 30)
        ui.hud:draw(w, 30)
        if item ~= nil and item.adventurer ~= nil then           -- 같은 손님의 다른 시각 (크게 — 아래쪽)
            local Portrait = require("ui.AdventurerPortrait")
            for i = 0, 3 do
                Portrait.draw({ x = 60 + i * 150, y = 250, w = 140, h = 220, guest_x = 130 + i * 150, guest_r = 68 }, item, 40 + i * 0.6)
            end
        end
    end)
    ui.destroy()

    local rect = LAYOUT.guild.counter
    local clerk = require("ui.GuildClerkView")(w)
    K.render("smoke_idle_clerk.png", shots, function()
        for i = 0, 2 do
            clerk._time = 12 + i * 0.9
            clerk:draw({ x = 40 + i * 410, y = rect.y, w = rect.w, h = rect.h })
        end
    end)
    w:destroy()

    Slots.set_mode_provider(function() return "night" end)
    w = Workshop({ difficulty = "broker", starter = true })
    w.max_hp, w.hp = 100000, 100000
    if w:start_night() then
        ui = K.attach_ui(w)
        ui.step(1.2)
        w.combat.monsters = {}
        local y = LAYOUT.night.field.y + LAYOUT.night.field.h * 0.55
        place(w.combat, "goblin", 760, y)
        place(w.combat, "skeleton", 860, y - 40)
        place(w.combat, "shadow_assassin", 950, y + 30)
        place(w.combat, "abyss_necromancer", 1070, y - 20)
        ui.motion:update(K.DT, w.combat)
        K.render("smoke_idle_night.png", shots, function()
            require("ui.NightLayoutView").draw(w, ui.input, 4.0, { attacks = ui.attacks, motion = ui.motion })
        end)
        ui.destroy()
    end
    w:destroy()
    Slots.set_mode_provider(nil)
end

return SmokeIdleShots

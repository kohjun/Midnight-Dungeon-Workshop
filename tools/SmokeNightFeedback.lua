-- tools/SmokeNightFeedback.lua
-- 밤 숫자 피드백 · 시너지 가독성 검사 (SmokeTest 가 SmokeDemo 다음에 실행):
--   ① 연쇄 카운터(ui/ChainCounter): window 초 안 처치가 show 마리 미만이면 숨김 · show 부터 "연쇄 ×N" · burst 에 처음 닿으면
--      ui:chain_burst 한 번 · window 가 지나면 새로 센다 · life 초 뒤 사라짐 · 새 밤에 초기화 · 시안 1 / 2 렌더
--   ② 새벽 정산(ui/DawnSummary): 실제 밤 하나를 치른 뒤 총 피해 > 0 · 연쇄 최고 ≥ 1 · 최고 무기 = 진열장 무기 · 정산창 렌더
--   ③ 시너지 숫자(ui/SynergyChips): 증폭기 옆 무기 칸의 실효 배율 > 1 · 연결이 없는 칸은 숫자 없음 · 진열장 렌더
--   (--shots: smoke_chain_styles.png · smoke_dawn_summary.png · smoke_synergy_chips.png)

local SmokeNightFeedback = {}

local function check(condition, message)
    if not condition then
        error("SmokeNightFeedback: " .. message, 2)
    end
end

local function check_chain(shots)
    local ChainCounter, EventBus, UI, K = require("ui.ChainCounter"), require("core.EventBus"), require("data.ui"),
        require("tools.SmokeTraceBattle").kit
    local CHAIN = UI.chain
    local fx = require("ui.Effects")()
    local counter = ChainCounter(fx)
    local bursts = 0
    EventBus.subscribe("ui:chain_burst", function() bursts = bursts + 1 end, { owner = counter })
    local function kill(t)
        counter:_on_kill({ combat = { elapsed = t } })
    end
    for i = 1, CHAIN.show - 1 do
        kill(i * 0.05)
    end
    check(counter.count == 0, "fewer than show kills stay hidden")
    kill(CHAIN.show * 0.05)
    check(counter.count == CHAIN.show and counter.timer > 0, "show kills put up the chain")
    for i = CHAIN.show + 1, CHAIN.burst + 3 do
        kill(i * 0.05)
    end
    check(bursts == 1 and counter.best == CHAIN.burst + 3, "the burst fires once per chain")
    kill(10)
    check(#counter._kills == 1 and counter.count == CHAIN.burst + 3, "an old window starts a fresh count")
    counter:update(CHAIN.life + 0.1)
    check(counter.count == 0 and counter.timer == 0, "the chain fades after life seconds without kills")
    for style = 1, 2 do
        CHAIN.style = style
        counter.count, counter.timer, counter.pop = 12, 1, 0
        local data = K.render(style == 2 and "smoke_chain_styles.png" or nil, shots, function()
            require("ui.Draw").clear({ 0.04, 0.04, 0.06 })
            counter:draw()
        end)
        local ax, ay = ChainCounter.anchor()
        check(K.any_pixel(data, ax, ay, 30, function(r, g) return r > 0.5 and g > 0.2 end), "chain draft " .. style .. " draws")
    end
    CHAIN.style = 1
    EventBus.emit("phase:night_started", { workshop = nil, day = 1 })
    check(counter.count == 0 and counter.best == 0, "a new night resets the chain")
    counter:destroy()
end

local function check_dawn(shots)
    local K, Workshop, DawnSummary = require("tools.SmokeTraceBattle").kit, require("systems.Workshop"), require("ui.DawnSummary")
    local w = Workshop({ difficulty = "broker", starter = true })
    w.max_hp, w.hp, w.day = 100000, 100000, 9
    local dawn = DawnSummary(w, require("ui.Hud")())
    require("ui.Slots").set_mode_provider(function() return "night" end)
    check(w:start_night(), "the night should start")
    for _ = 1, 60 * 30 do
        w:update(1 / 60)
        if w.phase ~= "night" then
            break
        end
    end
    local stats = dawn:stats()
    local best, amount = dawn:best_weapon()
    check(stats.damage > 0 and stats.chain >= 1, "the night tallies damage and the best chain")
    check(best ~= nil and best:is_weapon() and amount > 0, "the top weapon is a showcase weapon")
    dawn:_open()
    K.render("smoke_dawn_summary.png", shots, function() dawn:draw() end)
    dawn:destroy()
    require("ui.Slots").set_mode_provider(nil)
    w:destroy()
end

local function check_chips(shots)
    local K, Workshop, ItemFactory = require("tools.SmokeTraceBattle").kit, require("systems.Workshop"), require("systems.ItemFactory")
    local SynergyChips, GridView = require("ui.SynergyChips"), require("ui.GridView")
    local w = Workshop({ difficulty = "broker" })
    for index = 1, w.inventory:size("grid") do
        local old = w.inventory:get("grid", index)
        if old ~= nil then
            w.inventory:remove(old)
        end
    end
    w.inventory:place(ItemFactory.make_ready("flame_sword", "rare", 0), "grid", 7)
    w.inventory:place(ItemFactory.make_ready("mana_crystal", "rare", 3), "grid", 8)
    w.inventory:place(ItemFactory.make_ready("frost_crossbow", "common", 0), "grid", 19)
    local mults = SynergyChips.multipliers(w)
    check(mults[7] ~= nil and mults[7] > 1, "the weapon next to an amplifier shows its multiplier")
    check(mults[19] == nil, "a weapon without links shows no number")
    require("ui.Slots").set_mode_provider(function() return "day" end)
    local input = require("ui.WorkshopInput")(w)
    local cx, cy = require("ui.Slots").center("grid", 8)
    input.pointer.x, input.pointer.y = cx, cy
    K.render("smoke_synergy_chips.png", shots, function() GridView.draw_grid(w, input, 1) end)
    input:destroy()
    require("ui.Slots").set_mode_provider(nil)
    w:destroy()
end

function SmokeNightFeedback.run(log, shots)
    check_chain(shots)
    check_dawn(shots)
    check_chips(shots)
    log("night feedback ok (chain counter show/burst/fade/reset and both drafts, dawn summary damage/best chain/top weapon after a "
        .. "real night, synergy multipliers on boosted weapons only)")
end

return SmokeNightFeedback

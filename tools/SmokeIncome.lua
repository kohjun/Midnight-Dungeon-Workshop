-- tools/SmokeIncome.lua
-- 일일 수익 검사 (tools/SmokeEconomy 가 처음에 부른다): 황금/상인 아키타입 유물만 수익을 낸다 — 진열장(시너지 배율 포함) ·
-- 다른 아키타입은 진열장에 있어도 0 (balance.economy.income_archetypes) · 전용 보관함은 공방 개조 '보관함 수익'(진열 조명 + 보관함
-- 확장 ⇒ storage_income 몫 50% / 100%)이 있을 때만 번다 (systems/DayCycle) · 툴팁 수익 칩도 그에 맞춘다 (ui/ItemChips)

local SmokeIncome = {}

local function check(condition, message)
    if not condition then
        error("SmokeIncome: " .. message, 2)
    end
end

local function income_chip(ItemChips, item, w)
    for _, c in ipairs(ItemChips.price(item, nil, w)) do
        if c.symbol == "sun" then
            return c.text
        end
    end
    return nil
end

-- 10일(1개월)마다 골드 수입 +monthly_gold (기존 대비 — 진열 수익 · 처치 골드 · 무피해 보너스 …)
local function check_gold_growth()
    local BALANCE = require("data.balance")
    local w, step = require("systems.Workshop")({ difficulty = "broker" }), BALANCE.economy.monthly_gold
    for _, case in ipairs({ { 1, 1 }, { 10, 1 }, { 11, 1 + step }, { 21, 1 + 2 * step }, { 30, 1 + 2 * step } }) do
        check(math.abs(w:gold_growth(case[1]) - case[2]) < 1e-9, "gold growth on day " .. case[1])
    end
    w.day, w.night_damage = 11, 0
    check(w:dawn_bonus() == math.floor((BALANCE.dawn.flawless_base + BALANCE.dawn.flawless_per_day * 11) * (1 + step) + 0.5),
        "the flawless dawn bonus grows with the 10-day gold step")
    w:destroy()
end

-- run_night(workshop): SmokeEconomy 의 밤 한 번 진행 도우미
function SmokeIncome.run(run_night)
    check_gold_growth()
    local Workshop, ItemFactory, EventBus = require("systems.Workshop"), require("systems.ItemFactory"), require("core.EventBus")
    local ItemChips, I18n, N = require("ui.ItemChips"), require("systems.I18n"), require("data.upgrades").nodes
    local w = Workshop({ difficulty = "broker" })
    local sword = ItemFactory.make_ready("flame_sword", "rare", 0)
    local chalice = ItemFactory.make_ready("golden_chalice", "rare", 0)
    local purse = ItemFactory.make_ready("greed_pouch", "rare", 0)
    w.inventory:place(sword, "grid", 12)
    w.inventory:place(chalice, "storage", 1)
    w.inventory:place(purse, "grid", 13)
    local paid = {}
    local token = EventBus.subscribe("economy:daily_income", function(p)
        paid = {}
        for _, entry in ipairs(p.entries) do
            paid[entry.item] = entry.amount
        end
    end)
    local function night()
        run_night(w)
        if w.phase == "shop" then
            w:close_shop()
        end
    end
    w.day = 2
    check(income_chip(ItemChips, chalice, w) == I18n.t("tooltip.chip.income_shelf", { value = tostring(math.floor(chalice:base_income() + 0.5)) }),
        "a stored gold relic shows its on-display income only")
    night()
    check(sword:base_income() == 0 and paid[sword] == 0, "a fire weapon on the showcase earns no daily income")
    check(chalice:has_income() and paid[chalice] == nil, "without Storage Income a gold relic in private storage earns nothing")
    check(purse:has_income() and (paid[purse] or 0) > 0, "a gold relic on the showcase earns income")
    w.gold = 100000
    for _, id in ipairs({ "foundation", "display_income" }) do
        check(w.upgrades:buy(id), "buy " .. id)
    end
    check(not w.upgrades:is_revealed("storage_income"), "Storage Income needs both Display Lamps and Storage Extension")
    check(w.upgrades:buy("rack_expand") and w.upgrades:buy("storage_income"), "both parents open Storage Income")
    local half = math.floor(chalice:base_income() * N.storage_income.levels[1].storage_income + 0.5)
    check(income_chip(ItemChips, chalice, w) == I18n.t("tooltip.chip.income", { value = tostring(half) }), "the chip shows the stored share")
    night()
    check(half > 0 and paid[chalice] == half, "Storage Income rank 1 pays its share for stored gold relics")
    check(w.upgrades:buy("storage_income"), "buy Storage Income rank 2")
    night()
    check(paid[chalice] == math.floor(chalice:base_income() * N.storage_income.levels[2].storage_income + 0.5),
        "Storage Income rank 2 pays the full share")
    EventBus.unsubscribe(token)
    w:destroy()
end

return SmokeIncome

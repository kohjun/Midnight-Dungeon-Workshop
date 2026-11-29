-- ui/FeedbackMarket.lua
-- 개편 패치 A 이벤트 → 연출: [바로 매입] 정체 공개 · 무기 흡수 진화(흡수 · 성급 상승 · 분기 · 촉매) · 4성 스킬 · 길드 경매.
-- Feedback 이 생성 시 subscribe(feedback) 로 붙인다 (feedback:_on / _coins / _fx / _hud / _workshop 사용). 짧은 토스트 + 숫자만.

local I18n = require("systems.I18n")
local Slots = require("ui.Slots")
local EVOLUTION = require("data.weapon_evolution")
local HISTORY = require("data.customer_history")
local UI = require("data.ui")

local FeedbackMarket = {}

local C = UI.color
local SIZE = UI.font_size
local STAR, ULTIMATE = EVOLUTION.colors.star, EVOLUTION.colors.ultimate
local SKILL_COLORS = { meteor = { 1.0, 0.5, 0.2 }, storm = { 0.7, 0.85, 1.0 }, reap = { 0.8, 0.3, 0.9 }, midas = { 1.0, 0.84, 0.3 } }

-- 그 유물이 지금 보이는 칸의 가운데 (안 보이면 nil)
local function slot_center(workshop, item)
    local area, index = workshop.inventory:locate(item)
    if area == nil or not Slots.is_visible(area) then
        return nil
    end
    return Slots.center(area, index)
end

function FeedbackMarket.subscribe(feedback)
    local fx, hud, workshop = feedback._fx, feedback._hud, feedback._workshop
    local on = function(event, handler)
        feedback:_on(event, handler)
    end

    on("appraisal:identity_revealed", function(p)          -- 감정 없이 산 유물: 정체 공개
        local color = HISTORY.verdict_colors[p.verdict] or C.text
        fx:float_text(p.x, p.y - 60, I18n.t("history.verdicts." .. p.verdict), color, { size = SIZE.large, life = 1.3 })
        if p.hidden then
            fx:shake(0.35)
            fx:ring(p.x, p.y, color, { to = 120 })
            hud:toast(I18n.t("fx.blind_caught", { verdict = I18n.t("history.verdicts." .. p.verdict) }), "bad")
        end
    end)
    on("evolution:absorbed", function(p)
        local x, y = slot_center(workshop, p.item)
        if x ~= nil then
            fx:burst(x, y, { count = 18, colors = { STAR, { 1, 1, 1 } }, speed_max = 180 })
            fx:ring(x, y, STAR, { to = 58, life = 0.35 })
            fx:float_text(x, y - 40, I18n.t("fx.evo_gain", { points = p.points }), STAR, { size = SIZE.body, life = 1.1 })
        end
        if (p.refund or 0) > 0 then                          -- 강화된 재료의 강화 비용 일부 환급
            local text = I18n.t("fx.evo_refund", { gold = p.refund })
            if x ~= nil then
                fx:float_text(x, y - 68, text, C.gold, { size = SIZE.large, life = 1.4 })
            end
            hud:toast(text, "good")
        end
    end)
    on("evolution:mended", function(p)                     -- 같은 유물 흡수: 내구도 수선
        local x, y = slot_center(workshop, p.item)
        if x ~= nil then
            fx:burst(x, y, { count = 14, colors = { C.link_boost, { 1, 1, 1 } }, speed_max = 160 })
            fx:ring(x, y, C.link_boost, { to = 54, life = 0.35 })
            fx:float_text(x, y - 40, I18n.t("fx.relic_mended", { amount = math.floor(p.amount + 0.5) }), C.link_boost,
                { size = SIZE.body, life = 1.1 })
        end
    end)
    on("evolution:star_up", function(p)
        local x, y = slot_center(workshop, p.item)
        local color = p.star >= EVOLUTION.max_star and ULTIMATE or STAR
        if x ~= nil then
            fx:ring(x, y, color, { to = 90, life = 0.6 })
            fx:burst(x, y, { count = 40, colors = { color, { 1, 1, 1 } }, speed_max = 260 })
        end
        fx:flash(color, 0.25, 0.4)
        hud:toast(I18n.t("fx.evo_star", { name = I18n.item_name(p.item), star = p.star }), "good")
    end)
    on("evolution:branch_chosen", function(p)
        hud:toast(I18n.t("fx.evo_branch", { name = I18n.item_name(p.item),
            branch = I18n.t("evolution.branches." .. p.item.proto.archetype .. "." .. p.branch .. ".name") }), "good")
    end)
    on("evolution:catalyst_gained", function(p)
        hud:toast(I18n.t("fx.catalyst_gained", { name = I18n.t("evolution.catalysts." .. p.kind) }), "good")
    end)
    on("evolution:catalyst_used", function(p)
        local x, y = slot_center(workshop, p.item)
        if x ~= nil then
            fx:burst(x, y, { count = 26, colors = { STAR, C.uv }, speed_max = 220 })
            fx:float_text(x, y - 40, I18n.t("fx.evo_gain", { points = p.points }), STAR, { size = SIZE.body, life = 1.1 })
        end
    end)
    on("combat:weapon_skill", function(p)                   -- 4 · 5성 액티브 스킬
        local color = SKILL_COLORS[p.kind] or STAR
        fx:ring(p.x, p.y, color, { to = math.max(60, p.radius or 0), life = 0.5 })
        fx:float_text(p.x, p.y - 70, I18n.t("evolution.skills." .. p.kind), color, { size = SIZE.body, life = 0.9 })
        if p.star >= EVOLUTION.max_star then
            fx:flash(ULTIMATE, 0.15, 0.25)
        end
    end)
    on("auction:started", function(p)
        hud:toast(I18n.t("fx.auction_started", { seconds = p.duration }), "info")
    end)
    on("auction:closed", function(p)
        if p.reason == "time" then
            hud:toast(I18n.t("fx.auction_closed"), "info")
        end
    end)
    on("auction:bought", function(p)
        hud:toast(I18n.t("fx.auction_bought", { price = p.price }), "good")
    end)
    on("auction:sold", function(p)
        hud:toast(I18n.t("fx.auction_sold", { name = I18n.item_name(p.item), price = p.price }), "good")
    end)
    -- 개편 패치 B: 돌발 용사 진열장 매입 (ui/SpecialBuyerModal)
    on("buyer:arrived", function(p)
        hud:toast(I18n.t("buyer.arrived", { name = I18n.t("buyer.heroes." .. p.offer.hero) }), "info")
    end)
    on("buyer:accepted", function(p)
        hud:toast(I18n.t("buyer.sold", { item = I18n.item_name(p.item), price = p.price,
            ratio = string.format("%.2f", p.ratio) }), "good")
        fx:flash(C.gold, 0.12, 0.3)
    end)
    on("buyer:declined", function(p)
        hud:toast(I18n.t("buyer.left", { name = I18n.t("buyer.heroes." .. p.hero) }), "info")
    end)
end

return FeedbackMarket

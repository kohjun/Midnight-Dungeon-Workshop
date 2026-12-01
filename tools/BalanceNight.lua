-- tools/BalanceNight.lua
-- 밸런스 AI(tools/BalanceAI)의 밤 과부하 판단과 상납 직후 길드 상점 (BalanceAI.night_tick · BalanceAI.shop 이 부른다).
--   밤: 앞 몇 초(과부하 시험 의뢰가 있으면 그 목표까지) 과부하 — 과열 위험이 없으면 밤새, 높을수록 짧게. 과부하가 마모를 가속하는
--       계약에서 AI 가 정비하는 진열품(BalanceForge.maintained)이 WEAR_GUARD% 이하로 닳았으면 시험 목표를 채운 뒤 끈다
--   상점: 방벽 수리 · 정화수/UV 보충 · 연마석

local BalanceGuild = require("tools.BalanceGuild")
local BalanceForge = require("tools.BalanceForge")
local BalanceTrace = require("tools.BalanceTrace")

local BalanceNight = {}

local REPAIR_BELOW = 0.6
local OVERCLOCK_SHARE = 0.5     -- 밤 길이의 앞 절반만 과부하 (보통 실력의 플레이어 기준, 초당 과열 OVERCLOCK_REF 일 때)
local OVERCLOCK_REF = 0.035     -- 과열 위험이 이보다 높으면 그만큼 짧게 켠다 (위험 0 = 밤새 켠다)
local OVERCLOCK_MIN = 4
local WEAR_GUARD = 12

local function overclock_seconds(w)
    local chance = w:overheat_chance()
    if chance <= 0 then
        return math.huge
    end
    return math.max(OVERCLOCK_MIN, OVERCLOCK_SHARE * w.combat.duration * math.min(1, OVERCLOCK_REF / chance))
end

-- 봉인된 진열장 칸(골렘 거미줄 · 가시덩굴 여왕 덩굴)을 사람처럼 걷어 낸다: 알아채는 데 WEB_NOTICE 초, 그 뒤 WEB_CLICK 초마다 한 번 클릭
local WEB_NOTICE, WEB_CLICK = 1.0, 0.25
local function clear_webs(w)
    local combat, now = w.combat, w.combat.elapsed
    if w._ai_web_day ~= w.day then                       -- 밤마다 새로 (전투 시계가 0 부터 다시 간다)
        w._ai_web_day, w._ai_webs, w._ai_web_next = w.day, {}, 0
    end
    local seen = w._ai_webs
    for index = 1, w.inventory:size("grid") do
        if combat.webs[index] == nil then
            seen[index] = nil
        else
            seen[index] = seen[index] or now
            if now - seen[index] >= WEB_NOTICE and (w._ai_web_next or 0) <= now then
                combat:hit_web(index)
                w._ai_web_next = now + WEB_CLICK
            end
        end
    end
end

function BalanceNight.tick(w)
    clear_webs(w)
    local goal = BalanceGuild.overclock_goal(w)
    local want = w.combat.elapsed < math.max(overclock_seconds(w), goal)
    if want and w.combat.elapsed >= goal and w:overclock_wear_mult() > 1 then
        for index = 1, w.inventory:size("grid") do
            local item = w.inventory:get("grid", index)
            if item ~= nil and item.durability > 0 and item.durability <= WEAR_GUARD and BalanceForge.maintained(item) then
                want = false
                break
            end
        end
    end
    want = BalanceTrace.overclock(w, want)
    if want ~= w.combat.overclock then
        w:set_overclock(want)
    end
end

function BalanceNight.shop(w)
    local shop = w.shop
    while w.hp < w.max_hp * REPAIR_BELOW and shop:availability("repair_kit") do
        shop:buy("repair_kit")
    end
    if w.supplies:get("water") < 40 and shop:availability("water_barrel") and BalanceGuild.affordable_supply(w, "water", "water_barrel") then
        shop:buy("water_barrel")
    end
    if w.supplies:get("uv") < 30 and shop:availability("uv_pack") and BalanceGuild.affordable_supply(w, "uv", "uv_pack") then
        shop:buy("uv_pack")
    end
    BalanceGuild.buy_stones(w)
end

return BalanceNight

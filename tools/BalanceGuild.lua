-- tools/BalanceGuild.lua
-- 밸런스 시뮬레이터(tools/BalanceSim)용 [의뢰]·[길드] 판단 — tools/BalanceAI 가 부른다. 실제 게임 API 만 호출한다.
--   의뢰: 감정 적발 · 정화 납품 · 보스 토벌은 수락, 과부하 시험은 과열 위험도가 낮을 때만, 단조 납품은 +FORGED_MAX 까지만
--         (하루 1~2번 강화하는 템포로는 기한 안에 못 맞춘다 — 기한을 넘기면 위약금). 갱신일에는 셋 중 하나를 반드시 골라야 해서,
--         원하는 후보가 없으면 위약금이 가장 작은 것을 맡는다.
--         납품: 조건에 맞는 유물이 보관함·작업대에 있으면 바로, 진열장에만 있으면 비무기이거나 무기가 넉넉할 때 보관함으로 옮겨 납품
--   길드: 여유 골드로 연마석(하루 제한) · UV 배터리 · 정화수가 바닥나기 전에 보급 (낮 영업 중 [길드] 창과 같은 값)

local QuestRules = require("systems.QuestRules")
local ItemValuation = require("systems.ItemValuation")
local BalanceGrid = require("tools.BalanceGrid")
local ITEMS = require("data.items")

local BalanceGuild = {}

local STONE_RESERVE = 220       -- 연마석은 이 골드 + 다가오는 상납금 이상 남을 때만 산다
local STONE_TARGET = 2          -- 이만큼 보유하면 더 사지 않는다
-- '스승의 흔적' 캠페인은 봉인 후보 4개를 +5 로 올릴 연마석을 따로 모은다 (하루 1개 제한 — 상점 값이 런 내내 오르므로
-- 24 개를 모으면 그 골드가 정작 강화에 모자랐다: 24 → 14)
local CAMPAIGN_STONES = 14
local SUPPLY_BELOW = 35         -- UV·정화수가 이 % 아래면 보급품을 산다
local SUPPLY_RESERVE = 60       -- 보급품은 이 골드 + 다가오는 상납금 이상 남을 때만
local SAFE_OVERHEAT = 0.04      -- 과부하 시험은 초당 과열 위험이 이 이하일 때만 수락
local REPAIR_BELOW = 0.6        -- 방벽이 이 비율 아래면 낮에도 수리 키트를 산다 (저주 유물이 매일 밤 내구도를 갉아먹는다)
local REPAIR_CRITICAL = 0.3     -- 이 비율 아래면 결계 유지비 적립분을 깨서라도 수리한다
local SUPPLY_PRICE_CAP = 2      -- 보급품이 기본가의 이 배를 넘으면 (SUPPLY_CRITICAL % 아래가 아닌 한) 더 사지 않는다
local SUPPLY_CRITICAL = 10
local MIN_WEAPONS = 3           -- 진열장 무기를 납품으로 빼더라도 이만큼은 남긴다
local FORGED_MAX = 3            -- 단조 납품 의뢰는 이 강화 단계까지만 수락
local STONE_VALUE = require("data.shop").offers.tempering_stone.price     -- 의뢰 후보를 고를 때 연마석 1개 = 길드 상점 값
local DISCOUNT_VALUE = 1500    -- 다음 결계 유지비 할인 비율 1.0 = 이 골드로 친다
local EXTRA_RESERVE = 800      -- 공방 개조: 핵심(기초 · 진열장 · 방벽) 밖 가지는 이만큼 더 남을 때만

local function due_soon(w, within)
    local due, amount = w.tribute:next_due(w.day)
    if due ~= nil and due - w.day <= within then
        return amount
    end
    return 0
end
BalanceGuild.due_soon = due_soon

-- 다음 결계 유지비를 위해 지금 남겨 둘 몫: 징수일 SAVE_DAYS 일 전부터 남은 날에 비례해 쌓는다 (징수일 = 전액)
-- (일반 처분이 기준 가치의 50% 라 징수일에 진열품을 팔아 메우면 진열장이 비어 버린다. 하루 앞당겨 전액을 쌓으면 그 전 며칠
-- 유료 손님을 덜 불러 첫 달 자금이 오히려 마른다 — 패치 C 시뮬로 확인)
-- 첫 징수일(10일차)만은 1일차부터 조금씩 쌓는다(FIRST_SAVE_DAYS): 금액이 작아 손님 호출을 거의 막지 않고, 초반 손님이 남기지 못한
-- 약한 판이 몇 G 차이로 첫 결계 유지비를 못 내는 일을 막는다 (패치 D-2 — 사거리가 레인 가운데로 줄어 초반 밤 수입이 약해졌다)
local SAVE_DAYS = 6
local FIRST_SAVE_DAYS = 10
function BalanceGuild.savings(w)
    local due, amount = w.tribute:next_due(w.day)
    if due == nil then
        return 0
    end
    local window = due <= FIRST_SAVE_DAYS and FIRST_SAVE_DAYS or SAVE_DAYS
    return amount * math.max(0, math.min(1, 1 - (due - w.day) / window))
end

local function wants(w, quest)
    if quest.kind == "overclock" then
        return w:overheat_chance() <= SAFE_OVERHEAT
    elseif quest.kind == "deliver_forged" then
        return (quest.level or 0) <= FORGED_MAX
    end
    return true
end

-- 의뢰 후보 점수: 보상 골드 + 연마석 · 유지비 할인 · 수리를 골드로 환산
local function score(quest)
    local r = quest.reward
    return r.gold + r.stones * STONE_VALUE + r.discount * DISCOUNT_VALUE + r.repair * 2
end

-- 길드 [길드 의뢰] 탭: 받을 보상은 모두 받고, 이번 후보 3개 중 원하는 것(조건이 맞는 것) 가운데 점수가 가장 높은 하나를 수락 —
-- 원하는 것이 없으면 그중 점수가 가장 높은 것 (위약금은 모두 보유 골드의 같은 몫 — 갱신일 아침 창은 하나를 골라야 닫힌다)
function BalanceGuild.answer(w)
    while w.quests:claim() do end
    if w.quests:pick_block() == nil then
        local best, best_score = nil, -math.huge
        for index, quest in ipairs(w.quests.offers) do
            if quest.state == "offer" then
                local value = wants(w, quest) and score(quest) or -1e6 + score(quest)
                if value > best_score then
                    best, best_score = index, value
                end
            end
        end
        if best ~= nil then
            w.quests:accept(best)
        end
    end
end

-- 진열장에만 조건에 맞는 유물이 있으면 가장 값싼 것(비무기 먼저)을 보관함으로 옮긴다.
-- 가장 강한 무기는 넘기지 않고, 무기는 작동 중인 무기가 MIN_WEAPONS 보다 많을 때만 (0% 무기는 언제나 넘겨도 된다)
local function stage_from_grid(w, quest)
    local slot = w.inventory:find_empty("storage")
    if slot == nil then
        return
    end
    local strongest, active = BalanceGrid.weakest(w, BalanceGrid.is_weapon), 0
    for index = 1, w.inventory:size("grid") do
        local item = w.inventory:get("grid", index)
        if item ~= nil and item:is_weapon() and not item:is_worn_out() then
            active = active + 1
            strongest = BalanceGrid.power(item) > BalanceGrid.power(strongest) and item or strongest
        end
    end
    local pick, pick_index, pick_key = nil, nil, nil
    for index = 1, w.inventory:size("grid") do
        local item = w.inventory:get("grid", index)
        if item ~= nil and item ~= strongest and QuestRules.matches(quest, item)
            and (not item:is_weapon() or item:is_worn_out() or active > MIN_WEAPONS) then
            local key = (item:is_weapon() and 1e9 or 0) + ItemValuation.sale_value(item)
            if pick_key == nil or key < pick_key then
                pick, pick_index, pick_key = item, index, key
            end
        end
    end
    if pick ~= nil then
        w:move_item("grid", pick_index, "storage", slot)
    end
end

-- 수락한 납품 의뢰를 넘길 수 있으면 넘긴다
function BalanceGuild.deliver(w)
    local keeps = require("tools.BalanceTrace").keeps
    for index, quest in ipairs(w.quests.board) do
        if quest.state == "accepted" and QuestRules.is_delivery(quest) and wants(w, quest) then   -- 억지로 맡은 납품엔 무기를 넘기지 않는다
            if w.quests:delivery_block(quest) == "quest_ui.deliver_missing" then
                stage_from_grid(w, quest)
            end
            if not keeps(w, QuestRules.candidate(w, quest)) then       -- '스승의 흔적' 봉인 후보는 넘기지 않는다
                w.quests:deliver(index)
            end
        end
    end
    while w.quests:claim() do end                                     -- 납품으로 달성한 의뢰의 보상을 바로 받는다
end

-- 밤: 진행 중인 과부하 시험이 있으면 그 목표(초)까지는 과부하를 유지한다
function BalanceGuild.overclock_goal(w)
    local goal = 0
    for _, quest in ipairs(w.quests.board) do
        if quest.state == "accepted" and quest.kind == "overclock" then
            goal = math.max(goal, quest.target + 1)
        end
    end
    return goal
end

-- [길드] 창: 여유가 있으면 연마석
function BalanceGuild.buy_stones(w)
    local target = STONE_TARGET + (w.master_trace and CAMPAIGN_STONES or 0)      -- '스승의 흔적': 봉인 후보 +5 몫까지 모은다
    while w.tempering_stones < target and w.shop:availability("tempering_stone")
        and w.gold - w.shop:price("tempering_stone") >= STONE_RESERVE + math.max(due_soon(w, 3), BalanceGuild.savings(w)) do
        w.shop:buy("tempering_stone")
    end
end

-- [길드] 창: UV 배터리 · 정화수가 떨어지기 전에 보급 (에너지 압박 — 감정·세척을 계속하려면 골드가 든다), 방벽 수리
function BalanceGuild.buy_supplies(w)
    -- 방벽이 REPAIR_CRITICAL 아래면 유지비보다 먼저, 그 위에서는 결계 유지비 적립분을 남길 때만 (수리 키트 값도 런 내내 오르므로
    -- 무조건 사면 긴 계약에서 그 골드로 퇴거했다 — '스승의 흔적' 퇴거 20%+)
    while w.hp < w.max_hp * REPAIR_BELOW and w.shop:availability("repair_kit")
        and (w.hp < w.max_hp * REPAIR_CRITICAL or w.gold - w.shop:price("repair_kit") >= BalanceGuild.savings(w)) do
        w.shop:buy("repair_kit")
    end
    BalanceGuild.top_up(w, SUPPLY_BELOW)
end

-- 손님을 받기 전 (영업 중): UV · 정화수가 below % 아래면 [길드]에서 한 통씩 산다 — 사람도 배터리가 떨어지면 낮에 다시 산다
-- (도구 소모가 1.5배라 아침 한 번만 사면 오후 손님을 눈감고 감정하게 된다)
-- 보급품 값이 기본가의 SUPPLY_PRICE_CAP 배를 넘으면 (런 내내 오르는 값) SUPPLY_CRITICAL % 아래일 때만 산다 — 사람도 값이 치솟으면
-- 덜 훑고 아껴 쓴다 ('스승의 흔적' AI 가 모든 손님을 훑느라 남는 골드를 전부 보급품에 써 퇴거했다)
function BalanceGuild.affordable_supply(w, kind, id)
    local base = require("data.shop").offers[id].price
    return w.shop:price(id) <= base * SUPPLY_PRICE_CAP or w.supplies:get(kind) < SUPPLY_CRITICAL
end

function BalanceGuild.top_up(w, below)
    for _, pair in ipairs({ { "uv", "uv_pack" }, { "water", "water_barrel" } }) do
        local kind, id = pair[1], pair[2]
        if w.supplies:get(kind) < below and w.shop:availability(id) and BalanceGuild.affordable_supply(w, kind, id)     -- 결계 유지비 적립분은 건드리지 않는다
            and w.gold - w.shop:price(id) >= SUPPLY_RESERVE + math.max(due_soon(w, 2), BalanceGuild.savings(w)) then
            w.shop:buy(id)
        end
    end
end

-- 공방 개조 트리: 기초 정비 → 진열장 확장(conduit) → 방벽을 먼저(예전 AI 와 같은 핵심), 그다음 가지들은 여유 골드가 넉넉할 때만
-- (EXTRA_RESERVE 를 더 남긴다 — 보통 실력의 플레이어가 중반 이후 하나씩 여는 정도)
-- 보급(아침 보충 · 처치 드랍)은 공짜가 없어 핵심에 넣는다. 핵심은 { 노드, 목표 단계 } 사다리 — 진열장 확장과 보급을 번갈아 올리고,
-- 앞 단계를 살 돈이 없으면 거기서 멈춰 모은다(뒤 단계를 먼저 사지 않는다). 가지 개조는 사다리를 다 오른 뒤에만.
-- 조준 증폭(range — 밤 사거리 한계선, 기본은 레인 가운데)은 교전 시간을 늘리니 4x4 진열장 뒤에 두 단계를 끼운다
-- (1일차에 사면 그 80 G 로 브로커 첫 결계 유지비를 몇 G 차이로 못 내는 판이 생긴다)
local CORE_UPGRADES = { { "foundation", 1 }, { "conduit", 1 }, { "lens_tune", 1 }, { "supply_cache", 1 },
    { "conduit", 2 }, { "range", 1 }, { "range", 2 }, { "supply_cache", 2 }, { "salvage", 1 }, { "wall", 2 }, { "supply_cache", 3 }, { "salvage", 2 },
    { "range", 3 }, { "lens_tune", 3 }, { "conduit", 3 }, { "salvage", 3 }, { "wall", 5 } }
-- (선행 노드가 늘 먼저 — 보관함 수익은 진열 조명 + 보관함 확장, 전위 결전은 망치 단련 + 야간 경계, 희귀 유물은 손님 유입 뒤)
local EXTRA_UPGRADES = { "cooling", "synergy", "furnace", "hero_drill", "durability", "haggle", "precision", "swift_appraisal",
    "keen_insight",
    "night_watch", "display_income", "rack_expand", "storage_income", "guild_ledger", "master_forge", "resonance_core",
    "hero_might", "vanguard", "customer_flow", "rare_finds", "forge_thrift", "hero_armor", "forge_ward", "hero_stride", "legend_smith" }

-- 공방 개조 '자동 판별 보조'(flaw_hint)가 있으면 전체를 훑지 않고 표식 자리만 본다: 결함 의심 자리 · (1단계이거나 위조 표식이
-- 뜬 유물만) 가운데 등급 자리. 반환: 그렇게 끝냈으면 true (표식이 알려 주는 것만 쓴다 — 사람도 표식을 보고 그 자리만 훑는다)
function BalanceGuild.hinted_scan(w, dt)
    local hint, a = w.upgrades:stat("flaw_hint", 0), w.appraisal
    local item = a:bench_item()
    if hint <= 0 or item == nil or item.owned then
        return false
    end
    local cx, cy, size = a.bench_geometry()
    local forged = ITEMS.grades[item.grade].rank < ITEMS.grades[item.claimed_grade].rank
    local spots = { item.flaw ~= nil and { item.flaw_mark.x, item.flaw_mark.y } or nil, (hint < 2 or forged) and { 0, 0 } or nil }
    for _, spot in pairs(spots) do
        for _ = 1, 3 do
            a:scan(cx + spot[1] * size, cy + spot[2] * size, dt, true)
        end
    end
    return true
end

-- 2x2 시작 진열장: 기초 정비 + 첫 확장(3x3)은 싸고 진열 칸이 가장 모자란 때라 아침에 바로 산다 (손님 몫 EARLY_RESERVE 는 남긴다)
local EARLY_RESERVE = 150
function BalanceGuild.open_showcase(w)
    local up = w.upgrades
    for _, id in ipairs({ "foundation", "conduit" }) do
        if up:rank(id) == 0 then
            local level = up:next_level(id)
            if level == nil or not up:can_buy(id) or w.gold - level.cost < EARLY_RESERVE + due_soon(w, 3) then
                return
            end
            up:buy(id)
        end
    end
end

function BalanceGuild.buy_upgrades(w, base_reserve)
    local up = w.upgrades
    local near = base_reserve + due_soon(w, 3)   -- (적립분 savings 까지 남기면 사다리가 멈춰 4x4 진열장도 못 산다 — 시뮬로 확인)
    for _, step in ipairs(CORE_UPGRADES) do
        local id, target = step[1], step[2]
        while up:rank(id) < target do
            local level = up:next_level(id)
            if level == nil or not up:can_buy(id) or w.gold - level.cost < near then
                return                                          -- 이 단계를 살 때까지 모은다
            end
            up:buy(id)
        end
    end
    local reserve = base_reserve + due_soon(w, 10) + EXTRA_RESERVE   -- 가지 개조는 다음 결계 유지비(10일 안)까지 남겨 두고 산다
    for _, id in ipairs(EXTRA_UPGRADES) do
        local level = up:next_level(id)
        while level ~= nil and up:can_buy(id) and w.gold - level.cost >= reserve do
            up:buy(id)
            level = up:next_level(id)
        end
    end
end

return BalanceGuild

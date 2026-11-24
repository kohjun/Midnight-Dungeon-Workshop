-- tools/DevPortal.lua
-- 개발용 실행 옵션: '스승의 흔적' 포탈 원정 결투를 손으로 바로 검수한다 (tools/SmokeTest 의 실행 훅이 부른다 — 게임 코드에서
-- require 금지. 캠페인은 악몽을 깨야 열리고 30 · 60일차까지 가야 하므로, 그 낮으로 곧장 들어간다).
--   love . --portal [warden|master] [lit=0~4] [weapon=<무기 id>] [gear=none] [seed=N]
--     warden : 캠페인 30일차 낮 (정찰 수문장) · master : 60일차 낮 (최종 결전 — 봉인진 lit 칸 점화, 기본 4/4 = 진엔딩 경로)
--     장비는 그날 수준의 기본 세트(무기 + 투구 · 갑옷 · 신발 — KITS), gear=none 이면 맨손 · 맨몸, weapon= 은 주인공 무기만 바꾼다
--     공방 진열장(5x5 — 공명 필살기가 투영하는 무기)도 그날 수준으로 채운다: 봉인 공명 슬롯 lit 칸 점화(그 계열 +5) + 나머지
--     열린 칸에 대표 무기(GRID_WEAPONS · 수문장 +3 · 스승 +5, 진열장 4x4). gear=none 이면 진열장도 비워 공방 영체 망치 폴백을 본다
--     (원거리 무기 예: lightning_orb · storm_rod · frost_crossbow · inferno_musket — 손맛이 근접과 다르다)
--   타이틀 대신 그 공방의 낮 화면(상단 예고 띠 · 툴팁)에서 시작한다 — Space 로 포탈 돌입. 결투가 끝나면 런이 그대로 이어진다.
--   진행도 · 메타(RP · 업적 · 엔딩 · 진엔딩 훈장) · 런 저장은 메모리에만 둔다 — 실제 세이브는 읽기만 하고(서명 이름) 건드리지 않는다.
--   환경 설정(언어 · 음량 · 화면)은 실제 값을 쓴다.

local PORTAL = require("data.portal_combat")

local DevPortal = {}

local FLAG = "--portal"
local GRADE = "rare"
local GOLD = 40000                  -- 그날 새벽의 결계 유지비 · 연마석 보급에 넉넉하게
local SLOT_ORDER = { "weapon", "helmet", "chest", "boots" }
local HERO_INDEX = { weapon = 1, helmet = 2, chest = 3, boots = 4 }
-- 그날 수준의 기본 장비 { 원형 id, 강화 단계 } (밸런스 시뮬 AI 의 30 · 60일차 평균 공격력 언저리)
local KITS = {
    warden = { weapon = { "flame_sword", 3 }, helmet = { "guild_sallet", 1 }, chest = { "guild_plate", 1 },
        boots = { "guild_greaves", 1 } },
    master = { weapon = { "flame_sword", 5 }, helmet = { "rune_greathelm", 3 }, chest = { "rune_cuirass", 3 },
        boots = { "rune_sabatons", 3 } },
}
local SOCKET_ITEMS = { fire = "flame_sword", lightning = "storm_rod", curse = "hex_scythe", gold = "midas_gauntlet" }
-- 진열장 대표 무기 (공명 필살기 영체 — 화염 · 번개 · 서리 · 물리 · 저주가 골고루) · 단계 · 진열장 개방 단계(conduit)
local GRID_WEAPONS = { "inferno_musket", "lightning_orb", "frost_crossbow", "coin_golem", "flame_sword", "storm_rod",
    "midas_gauntlet", "hex_scythe", "starforge_hammer" }
local GRID_LEVEL, GRID_STAGE = { warden = 3, master = 5 }, 3

local function warn(message)
    print("[DEV] " .. message)
end

-- 명령줄 → { boss, lit, weapon, gear, seed } (--portal 이 없으면 nil)
function DevPortal.parse(raw_args)
    local start = nil
    for i, value in ipairs(raw_args or {}) do
        if value == FLAG then
            start = i
            break
        end
    end
    if start == nil then
        return nil
    end
    local options = { boss = "warden", lit = 4, gear = "kit" }
    for i = start + 1, #raw_args do
        local token = tostring(raw_args[i])
        if token:sub(1, 2) == "--" then
            break
        end
        local key, value = token:match("^(%w+)=(.+)$")
        if key == nil and KITS[token] ~= nil then
            options.boss = token
        elseif key == "lit" and tonumber(value) ~= nil then
            options.lit = math.max(0, math.min(4, math.floor(tonumber(value))))
        elseif key == "weapon" then
            options.weapon = value
        elseif key == "gear" then
            options.gear = value
        elseif key == "seed" and tonumber(value) ~= nil then
            options.seed = math.floor(tonumber(value))
        else
            warn("--portal: ignored '" .. token .. "' (use warden|master lit=0~4 weapon=<id> gear=none seed=N)")
        end
    end
    return options
end

-- 원형 id 의 무기를 만든다 (모르는 id · 무기가 아니면 nil)
local function make_weapon(id, level)
    if require("entities.Item").prototype(id) == nil then
        return nil
    end
    local item = require("systems.ItemFactory").make_ready(id, GRADE, level)
    return item:is_weapon() and item or nil
end

local function equip(w, options)
    local ItemFactory = require("systems.ItemFactory")
    local kit = KITS[options.boss]
    for _, slot in ipairs(SLOT_ORDER) do
        local id, level = kit[slot][1], kit[slot][2]
        local item = nil
        if slot == "weapon" and options.weapon ~= nil then
            item = make_weapon(options.weapon, level)
            if item == nil then
                warn("--portal: '" .. options.weapon .. "' is not a weapon id, ignored")
            end
        end
        if options.gear ~= "none" or item ~= nil then
            item = item or ItemFactory.make_ready(id, GRADE, level)
            w.inventory:place(item, "hero", HERO_INDEX[slot])
        end
    end
end

-- 봉인 공명 슬롯 앞 lit 칸에 그 계열 +5 무기 (최종 결전의 점화 스냅숏)
local function light_sockets(w, lit)
    local ItemFactory = require("systems.ItemFactory")
    for order, slot in ipairs(require("systems.MasterTrace").SLOTS) do
        if order > lit then
            break
        end
        local old = w.inventory:get("grid", slot.index)
        if old ~= nil then
            w.inventory:remove(old)
        end
        w.inventory:place(ItemFactory.make_ready(SOCKET_ITEMS[slot.archetype], GRADE, 5), "grid", slot.index)
    end
end

-- 공방 진열장을 그날 수준으로: 개방 단계 GRID_STAGE · 봉인 슬롯 lit 칸 점화 · 나머지 열린 칸에 대표 무기 (gear=none 이면 비운다)
local function stock_grid(w, options)
    local ItemFactory = require("systems.ItemFactory")
    if w.upgrades:rank("foundation") < 1 then
        w.upgrades:buy("foundation")
    end
    while w.upgrades:grid_stage() < GRID_STAGE and w.upgrades:buy("conduit") do
        -- 진열장 확장 (살 수 없으면 거기서 멈춘다)
    end
    for index = 1, w.inventory:size("grid") do
        local old = w.inventory:get("grid", index)
        if old ~= nil then
            w.inventory:remove(old)
        end
    end
    if options.gear == "none" then
        return
    end
    light_sockets(w, options.lit)
    local next_weapon = 1
    for index = 1, w.inventory:size("grid") do
        if w:is_cell_open(index) and w.inventory:get("grid", index) == nil and w.master_trace.slot_at(index) == nil
            and next_weapon <= #GRID_WEAPONS then
            w.inventory:place(ItemFactory.make_ready(GRID_WEAPONS[next_weapon], GRADE, GRID_LEVEL[options.boss]), "grid", index)
            next_weapon = next_weapon + 1
        end
    end
end

-- 막 시작한 '스승의 흔적' 공방을 원정 날 낮으로 맞춘다. 반환: 그 일차
function DevPortal.prepare(w, options)
    local day = nil
    for _, expedition in ipairs(PORTAL.expeditions) do
        if expedition.boss == options.boss then
            day = expedition.day
        end
    end
    assert(day ~= nil and w.master_trace ~= nil, "DevPortal: needs a master_trace workshop and a known portal boss")
    w.day, w.gold = day, math.max(w.gold, GOLD)
    equip(w, options)
    w.gold = w.gold + 100000                    -- 진열장 개방 단계용 (stock_grid 가 쓴다)
    stock_grid(w, options)
    w.gold = math.max(GOLD, w.gold - 100000)
    local weapon = w:hero_gear().weapon
    warn(string.format("portal %s: day %d, weapon %s, armor %s, seals %d/4, showcase %d, seed %s - press Space to enter the portal",
        options.boss, day, weapon and (weapon.proto_id .. " +" .. weapon.level) or "bare hands",
        options.gear == "none" and "none" or "kit", w.master_trace:lit_count(), w.inventory:count("grid"),
        tostring(options.seed or "random")))
    return day
end

-- --portal 이 있으면: 세이브를 메모리 전용으로 돌리고, 타이틀이 뜨자마자 캠페인 런으로 바꿔 그 날로 맞춘다
function DevPortal.install_if_requested(raw_args)
    local options = DevPortal.parse(raw_args)
    if options == nil then
        return false
    end
    local Progress = require("systems.Progress")
    local name = Progress.player_name()            -- 실제 서명 이름은 읽기만 한다
    Progress.use_memory_only()
    require("systems.MetaProgression").use_memory_only()
    require("systems.RunSave").use_memory_only()
    local StateManager = require("core.StateManager")
    local default_run = love.run
    love.run = function()
        local frame = default_run()                 -- 내부에서 love.load → TitleState
        StateManager.switch("RunState", { difficulty = "master_trace", seed = options.seed, name = name })
        local prepared = false
        return function()
            local result = frame()
            if result == nil and not prepared and StateManager.current_name() == "RunState" then
                prepared = true
                DevPortal.prepare(StateManager.current():get_workshop(), options)
            end
            return result
        end
    end
    return true
end

return DevPortal

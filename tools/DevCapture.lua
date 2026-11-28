-- tools/DevCapture.lua
-- 개발용 실행 옵션 --capture: 트레일러 · 상점 페이지 움짤을 찍을 장면을 바로 차린다 (tools/SmokeTest 의 실행 훅이 부른다 —
-- 게임 코드에서 require 금지, 배포 빌드에는 tools/ 가 없다). 녹화는 사람이 한다 (OBS 등) — 이 도구는 장면만 만든다.
--   love . --capture day      : 브로커 12일차 낮 · 5x5 진열장(+5 무기) · 작업대에 등급 위조 유물을 든 손님 — 1 로 UV 를 켜고 훑으면 적발
--   love . --capture night    : 같은 진열장 · 실효 25일 무렵의 밤 직전 — Space 로 셔터 → 일제 사격 · 연쇄 카운터
--   love . --capture forge    : 용광로 위 전설 화염 검 +9 · 연마석 · 골드 넉넉 — 4 로 +10 을 누르면 반드시 성공(불멸 각인 · 돌파 연출)
--   (포탈 공명 필살기는 love . --portal master — tools/DevPortal)
-- 진행도 · 메타 · 런 저장은 메모리 전용 (실제 세이브 불변), 환경 설정은 실제 값. 콘솔에 [DEV] capture … 한 줄.

local DevCapture = {}

local FLAG = "--capture"
local SCENES = { day = true, night = true, forge = true }
local DAY = { day = 12, night = 25, forge = 12 }
local GRID = { "inferno_musket", "lightning_orb", "frost_crossbow", "coin_golem", "flame_sword", "storm_rod", "midas_gauntlet",
    "hex_scythe", "starforge_hammer", "storm_rod", "inferno_musket", "flame_sword", "lightning_orb", "frost_crossbow",
    "mana_crystal", "tuning_fork", "flame_sword", "inferno_musket", "storm_rod", "hex_scythe", "coin_golem", "lightning_orb",
    "frost_crossbow", "midas_gauntlet", "flame_sword" }

function DevCapture.parse(raw_args)
    for i, value in ipairs(raw_args or {}) do
        if value == FLAG then
            local scene = raw_args[i + 1]
            return SCENES[scene] and scene or "day"
        end
    end
    return nil
end

local function open_grid(w)
    w.gold = w.gold + 100000
    if w.upgrades:rank("foundation") < 1 then
        w.upgrades:buy("foundation")
    end
    while w.upgrades:next_level("conduit") ~= nil and w.upgrades:buy("conduit") do
        -- 5x5 까지 연다
    end
end

local function stock_grid(w)
    local ItemFactory = require("systems.ItemFactory")
    for index = 1, w.inventory:size("grid") do
        local old = w.inventory:get("grid", index)
        if old ~= nil then
            w.inventory:remove(old)
        end
        if w:is_cell_open(index) and GRID[index] ~= nil then
            w.inventory:place(ItemFactory.make_ready(GRID[index], index % 4 == 0 and "legendary" or "rare", 5), "grid", index)
        end
    end
end

-- 작업대에 위조품을 든 세드릭을 올린다 (하루 손님 상한과 무관한 촬영용 — 위조가 나올 때까지 최대 60번 뽑는다)
local function forged_customer(w)
    local ItemFactory, RNG = require("systems.ItemFactory"), require("core.RNG")
    for _ = 1, 60 do
        local item = ItemFactory.customer_item(RNG.stream("customers"), w.day, w:customer_rules(), w.unlocked_relics, "cedric", 1)
        if item.flaw == "forged" and item.claimed_grade ~= item.grade and not item:is_armor() then
            local current = w.appraisal:bench_item()
            if current ~= nil then
                w.inventory:remove(current)
            end
            w.appraisal:present_customer(item)
            return true
        end
    end
    return false
end

function DevCapture.prepare(w, scene)
    w.day = DAY[scene]
    open_grid(w)
    stock_grid(w)
    w.gold, w.tempering_stones = 50000, 60
    w.supplies.uv, w.supplies.water = 100, 100
    if scene == "day" then
        forged_customer(w)
    elseif scene == "forge" then
        local sword = require("systems.ItemFactory").make_ready("flame_sword", "legendary", 9)
        w.inventory:place(sword, "furnace", 1)
        local start = w.forge.start
        w.forge.start = function(self, force)          -- 녹화용: 이 공방의 강화는 반드시 성공 (잭팟 장면)
            return start(self, force or "success")
        end
    end
    print(string.format("[DEV] capture %s: day %d, showcase %d, gold %d, stones %d - %s", scene, w.day, w.inventory:count("grid"),
        w.gold, w.tempering_stones, scene == "night" and "press Space for the night" or (scene == "forge"
        and "press 4 for the +10 jackpot" or "press 1 and sweep the lens over the relic")))
end

function DevCapture.install_if_requested(raw_args)
    local scene = DevCapture.parse(raw_args)
    if scene == nil then
        return false
    end
    require("systems.Progress").use_memory_only(true)
    require("systems.MetaProgression").use_memory_only(true)
    require("systems.RunSave").use_memory_only()
    local StateManager = require("core.StateManager")
    local default_run = love.run
    love.run = function()
        local frame = default_run()                 -- 내부에서 love.load → TitleState
        StateManager.switch("RunState", { difficulty = "broker", seed = 4242 })
        local prepared = false
        return function()
            local result = frame()
            if result == nil and not prepared and StateManager.current_name() == "RunState" then
                prepared = true
                DevCapture.prepare(StateManager.current():get_workshop(), scene)
            end
            return result
        end
    end
    return true
end

return DevCapture

-- data/upgrades.lua
-- 런 내부 공방 개조 — 가지뻗기 분기 트리 (systems/WorkshopUpgrades · ui/UpgradeTreeView, [공방 개조] 버튼의 설계도 창 ui/UpgradeTreeModal). 로직 없음.
--   nodes[id] = { branch, parents, pos = { 열, 행 }, icon, levels = { { cost, 효과… }, … } } — levels[k] = k 단계가 되는 비용과
--   그 단계의 효과(노드 안에서 누적값). 노드는 parents 가 모두 1단계 이상이어야 공개된다 — 그 전에는 이름 · 효과 · 가격이 비공개(???).
--   효과 키는 effects 의 방식으로 모든 노드를 합친다: sum(더함) · min(가장 낮은 배율) · max(가장 높은 값) · any(하나라도 참).
--   가운데 공방 기초 정비(root)에서 연관된 노드끼리 묶은 여섯 갈래가 양쪽으로 퍼진다 (zones — 갈래마다 행 범위 · 왼쪽/오른쪽):
--     왼쪽(낮 영업) appraisal 감정(UV · 브러시 효율 → 판별 → 자동 판별 / 감정 가속 / 보급 창고 → 전리품 수습) ·
--       trade 상거래(흥정 → 길드 장부 / 손님 유입 → 희귀 유물) · income 수익과 보관(진열 조명 + 보관함 확장 ⇒ 보관함 수익)
--     오른쪽(밤 · 제련) circuit 진열장 회로(진열장 확장 → 시너지 · 조준 · 과부하 마모 경감 → 내구도 보호 / 과부하 출력,
--       시너지 + 내구도 보호 ⇒ 공명 코어) · forge 제련(용광로 → 명장의 모루 → 숙련 제련 + 보호 부적 ⇒ 전설의 장인 / 연마석 조달) ·
--       defense 방벽과 공방주(방벽 / 공방주 단련 → 망치 단련 + 야간 경계 ⇒ 전위 결전 · 갑주 → 가벼운 걸음)
--   34노드 · 95단계. ⇒ 는 선행 노드 둘을 모두 개조해야 열리는 끝 노드 (같은 갈래 안의 두 노드).
--   pos = { 열 0~7, 행 0~8 } — 열 3 = 기초 정비, 0~2 왼쪽 · 4~7 오른쪽 (ui/UpgradeTreeView 가 LAYOUT.upgrade_tree.tree 의 col · row
--   간격으로 놓고, 갈래마다 zones 의 행 범위에 옅은 영역 상자 + 갈래 이름을 그린다). order 는 선행 노드가 늘 먼저 오는 순서.
--   예전 13노드 트리에 있던 노드는 단계를 나눠도 총비용이 예전과 같다 (방벽 3단계 720 G → 5단계 합계 720 G 처럼).
--   conduit 의 단계 = 진열장 개방 단계 (0 = 2x2 · 1 = 3x3 · 2 = 4x4 · 3 = 5x5, grid_stages — 첫 확장은 싸다). 영구 스탯 시작
--   단계만큼 처음부터 올라가 있다. 버전 12 이하 저장(3x3 · 3x4 · 4x4 · 4x5 · 5x5 다섯 단계)은 연 칸을 잃지 않는 단계로 옮긴다.
--   legacy: 예전 목록형 개조 id → 노드 id (예전 저장 이어하기 · 예전 id 로 부르는 코드). 이름 · 설명 문구는 로케일 upgrades.<id>.

return {
    order = { "foundation",
        "lens_tune", "precision", "keen_insight", "swift_appraisal", "supply_cache", "salvage",
        "haggle", "guild_ledger", "customer_flow", "rare_finds",
        "display_income", "rack_expand", "storage_income",
        "conduit", "synergy", "range", "cooling", "durability", "overclock_tune", "resonance_core",
        "furnace", "master_forge", "stone_supply", "forge_thrift", "forge_ward", "legend_smith",
        "wall", "hero_drill", "hero_might", "night_watch", "vanguard", "hero_armor", "hero_stride" },
    branches = { "root", "appraisal", "trade", "income", "circuit", "forge", "defense" },
    branch_colors = {
        root = { 0.95, 0.82, 0.52 }, appraisal = { 0.66, 0.52, 1.00 }, trade = { 0.45, 0.84, 0.60 }, income = { 1.00, 0.84, 0.34 },
        circuit = { 0.40, 0.76, 1.00 }, forge = { 1.00, 0.52, 0.30 }, defense = { 0.78, 0.84, 0.94 },
    },
    -- 갈래 영역: 왼쪽/오른쪽 · 행 범위 (영역 상자 · 이름 — 픽셀은 LAYOUT.upgrade_tree.tree.zones)
    root_col = 3,
    zones = {
        { branch = "appraisal", side = "left", rows = { 0, 2 } }, { branch = "trade", side = "left", rows = { 3, 5 } },
        { branch = "income", side = "left", rows = { 6, 8 } }, { branch = "circuit", side = "right", rows = { 0, 2 } },
        { branch = "forge", side = "right", rows = { 3, 5 } }, { branch = "defense", side = "right", rows = { 6, 8 } },
    },

    -- 개방 영역 (행·열 범위, 5x5 기준). 나머지 칸은 봉인
    grid_stages = {
        { label = "2x2", rows = { 2, 3 }, cols = { 2, 3 } },        -- 중앙 코어 (3,3) 을 품은 4칸 (7 · 8 · 12 · 13번)
        { label = "3x3", rows = { 2, 4 }, cols = { 2, 4 } },
        { label = "4x4", rows = { 1, 4 }, cols = { 1, 4 } },
        { label = "5x5", rows = { 1, 5 }, cols = { 1, 5 } },
    },
    -- 버전 12 이하 저장의 conduit 단계(0 = 3x3 · 1 = 3x4 · 2 = 4x4 · 3 = 4x5 · 4 = 5x5) → 지금 단계 (연 칸을 모두 품는 가장 작은 단계)
    legacy_conduit = { [0] = 1, 2, 2, 3, 3 },

    -- 효과 합산 방식. refill_bonus = 아침 UV · 정화수 보충 +%p (systems/Supplies — 기본 0) · supply_drop = 몬스터 처치 시 UV 또는
    -- 정화수 드랍 확률 · boss_supply = 보스 처치 시 둘 다 +% (systems/Drops — 기본 0) · quest_reward_mult = 새로 게시되는 의뢰 보상 골드
    -- 배율 (systems/QuestRules) · income_mult = 진열 유물 일일 수익 배율 (systems/DayCycle) · detect_bonus = 밤 레인 주인공 감지 범위
    -- +px (systems/LaneHeroAI, field_scale 전) · forge_cost_mult = 용광로 골드 비용 배율 · destroy_cut = 파괴 확률 배율(줄어든 몫은
    -- 하락으로, systems/Forge) · hero_defense = 주인공 방어력 + · hero_speed = 주인공 이동속도 보너스 + (systems/HeroStats) ·
    -- summon_cap = 하루 정규 손님 + (systems/CustomerVisits) · storage_bonus = 전용 보관함 칸 + · overclock_rate_bonus = 과부하 연사 배율 +
    -- (systems/WorkshopUpgrades:apply) · stone_limit = 길드 상점 연마석 하루 구매 한도 + (systems/GuildShop) ·
    -- storage_income = 전용 보관함의 황금/상인 유물도 일일 수익의 이 몫을 낸다 (systems/DayCycle — 없으면 진열장만)
    effects = {
        storage_income = "max",
        max_hp_bonus = "sum", drain_mult = "min", radius_bonus = "max", water_mult = "min", auto_flaw = "any", clean_mult = "max",
        ask_mult = "min", summon_discount = "sum", rare_mult = "max", synergy_mult = "max", overclock_wear_cut = "min",
        wear_mult = "min", forge_bonus = "max", scrap_mult = "max", repair_mult = "max", hero_hp = "sum", hero_attack = "sum",
        strike_mult = "min", hero_attack_mult = "max", wall_guard = "max",
        refill_bonus = "sum", supply_drop = "max", boss_supply = "max", quest_reward_mult = "max", income_mult = "max", detect_bonus = "sum",
        forge_cost_mult = "min", destroy_cut = "min", hero_defense = "sum", hero_speed = "sum",
        scan_mult = "max", scrub_mult = "max", flaw_hint = "max", range_bonus = "sum",
        summon_cap = "sum", storage_bonus = "sum", overclock_rate_bonus = "sum", stone_limit = "sum",
    },
    -- range_bonus = 밤 사거리 몫 + (systems/CombatRange — 기본 0.5 = 레인 가운데, data/combat.lua 의 range.max 에서 멈춘다)
    -- 자동 판별 보조(flaw_hint 단계)가 표식을 띄우기까지의 시간(초) — 1단계 결함 의심 · 2단계 + 위조 의심
    hint = { delays = { 1.6, 0.6 } },
    -- 단계별 비용 증가: 실제 비용 = levels[k].cost × (1 + cost_step × (k − 1)) — 높은 단계일수록 더 가파르게 (1단계는 그대로,
    -- systems/WorkshopUpgrades:level_cost). 0.3 = 2단계 x1.3 · 3단계 x1.6 · 5단계 x2.2
    cost_step = 0.3,

    -- 효과 크기는 예전 값보다 약 30% 작다 (공방 개조 능력치 하향) — 단계 비용은 cost_step 으로 가파르게
    nodes = {
        foundation = { branch = "root", parents = {}, pos = { 3, 4 }, icon = "hammer",
            levels = { { cost = 60, max_hp_bonus = 7 } } },
        -- 감정 (왼쪽 위): 감정 도구 효율 → 판별 → 자동 판별 / 감정 가속 / 보급(UV · 정화수 — 공짜 보충이 없으니 아침 보충 · 처치 드랍을 여기서)
        lens_tune = { branch = "appraisal", parents = { "foundation" }, pos = { 2, 1 }, icon = "uv",
            levels = { { cost = 30, drain_mult = 0.93, radius_bonus = 1, water_mult = 0.93 },
                { cost = 40, drain_mult = 0.89, radius_bonus = 3, water_mult = 0.88 },
                { cost = 50, drain_mult = 0.86, radius_bonus = 4, water_mult = 0.83 } } },
        precision = { branch = "appraisal", parents = { "lens_tune" }, pos = { 1, 0 }, icon = "gem",
            levels = { { cost = 200, drain_mult = 0.8, radius_bonus = 5, water_mult = 0.8 },
                { cost = 300, drain_mult = 0.76, radius_bonus = 7, water_mult = 0.76, auto_flaw = true },
                { cost = 400, drain_mult = 0.72, radius_bonus = 8, water_mult = 0.72, auto_flaw = true, clean_mult = 1.55 } } },
        -- 자동 판별 보조: 결함(저주 · 균열) 의심 자리 표식 → 2단계 위조 의심 인장 + 더 빨리 (ui/FlawHint)
        keen_insight = { branch = "appraisal", parents = { "precision" }, pos = { 0, 0 }, icon = "gem",
            levels = { { cost = 300, flaw_hint = 1 }, { cost = 450, flaw_hint = 2 } } },
        -- 감정 가속: UV 렌즈 반경 배율(scan_mult — 같은 홀드로 더 넓게 훑는다) · 브러시 세척 속도(scrub_mult — 정화수 소모는 그대로)
        swift_appraisal = { branch = "appraisal", parents = { "lens_tune" }, pos = { 1, 1 }, icon = "uv",
            levels = { { cost = 150, scan_mult = 1.1, scrub_mult = 1.35 }, { cost = 250, scan_mult = 1.2, scrub_mult = 1.7 },
                { cost = 350, scan_mult = 1.3, scrub_mult = 2.1 } } },
        supply_cache = { branch = "appraisal", parents = { "lens_tune" }, pos = { 1, 2 }, icon = "stash",
            levels = { { cost = 40, refill_bonus = 8 }, { cost = 80, refill_bonus = 14 }, { cost = 140, refill_bonus = 20 } } },
        salvage = { branch = "appraisal", parents = { "supply_cache" }, pos = { 0, 2 }, icon = "moon",
            levels = { { cost = 60, supply_drop = 0.05, boss_supply = 10 }, { cost = 120, supply_drop = 0.1, boss_supply = 18 },
                { cost = 200, supply_drop = 0.14, boss_supply = 25 } } },
        -- 상거래 (왼쪽 가운데): 흥정 · 호출비 → 길드 장부(의뢰 보수) / 손님 유입(하루 손님 +) → 희귀 유물
        haggle = { branch = "trade", parents = { "foundation" }, pos = { 2, 4 }, icon = "coin",
            levels = { { cost = 100, ask_mult = 0.995, summon_discount = 3 }, { cost = 150, ask_mult = 0.99, summon_discount = 5 },
                { cost = 200, ask_mult = 0.98, summon_discount = 7 } } },
        guild_ledger = { branch = "trade", parents = { "haggle" }, pos = { 1, 3 }, icon = "quest",
            levels = { { cost = 200, quest_reward_mult = 1.07 }, { cost = 300, quest_reward_mult = 1.14 },
                { cost = 400, quest_reward_mult = 1.2 } } },
        customer_flow = { branch = "trade", parents = { "haggle" }, pos = { 1, 4 }, icon = "bell",
            levels = { { cost = 250, summon_cap = 1 }, { cost = 400, summon_cap = 2 } } },
        rare_finds = { branch = "trade", parents = { "customer_flow" }, pos = { 0, 4 }, icon = "star",
            levels = { { cost = 400, rare_mult = 1.03 }, { cost = 600, rare_mult = 1.06 } } },
        -- 수익과 보관 (왼쪽 아래): 진열 조명(진열 수익) · 전용 보관함 확장(칸 + — 한 줄 4칸까지 칸이 작아지고 넘치면 아랫줄)
        -- ⇒ 보관함 수익 (보관함의 황금/상인 유물도 일일 수익)
        display_income = { branch = "income", parents = { "foundation" }, pos = { 2, 6 }, icon = "bell",
            levels = { { cost = 300, income_mult = 1.02 }, { cost = 450, income_mult = 1.04 }, { cost = 600, income_mult = 1.07 } } },
        rack_expand = { branch = "income", parents = { "foundation" }, pos = { 2, 8 }, icon = "stash",
            levels = { { cost = 150, storage_bonus = 1 }, { cost = 300, storage_bonus = 2 } } },
        storage_income = { branch = "income", parents = { "display_income", "rack_expand" }, pos = { 1, 7 }, icon = "coin",
            levels = { { cost = 200, storage_income = 0.5 }, { cost = 300, storage_income = 1 } } },
        -- 진열장 회로 (오른쪽 위): 진열장 확장 → 시너지 · 조준 증폭 · 과부하 마모 경감 → 내구도 보호 / 과부하 출력 ⇒ 공명 코어
        conduit = { branch = "circuit", parents = { "foundation" }, pos = { 4, 1 }, icon = "grid",
            levels = { { cost = 300 }, { cost = 500 }, { cost = 2100 } } },
        synergy = { branch = "circuit", parents = { "conduit" }, pos = { 5, 0 }, icon = "gear",
            levels = { { cost = 120, synergy_mult = 1.03 }, { cost = 160, synergy_mult = 1.05 }, { cost = 200, synergy_mult = 1.07 } } },
        -- 조준 증폭: 진열장 무기 · 주인공의 사거리 한계선을 포탈 쪽으로 (기본 레인 가운데 0.5 → 3단계 0.86)
        range = { branch = "circuit", parents = { "conduit" }, pos = { 5, 1 }, icon = "banner",
            levels = { { cost = 80, range_bonus = 0.12 }, { cost = 260, range_bonus = 0.24 }, { cost = 450, range_bonus = 0.36 } } },
        cooling = { branch = "circuit", parents = { "conduit" }, pos = { 5, 2 }, icon = "hourglass",
            levels = { { cost = 60, overclock_wear_cut = 0.95 }, { cost = 90, overclock_wear_cut = 0.91 },
                { cost = 110, overclock_wear_cut = 0.86 } } },
        durability = { branch = "circuit", parents = { "cooling" }, pos = { 6, 1 }, icon = "shield",
            levels = { { cost = 160, wear_mult = 0.98 }, { cost = 210, wear_mult = 0.96 }, { cost = 270, wear_mult = 0.93 } } },
        -- 과부하 출력: 과부하 레버 연사 배율 + (계약 기본값 위에 — systems/WorkshopUpgrades:apply)
        overclock_tune = { branch = "circuit", parents = { "cooling" }, pos = { 6, 2 }, icon = "flame",
            levels = { { cost = 200, overclock_rate_bonus = 0.1 }, { cost = 350, overclock_rate_bonus = 0.2 },
                { cost = 500, overclock_rate_bonus = 0.3 } } },
        resonance_core = { branch = "circuit", parents = { "synergy", "durability" }, pos = { 7, 0 }, icon = "sun",
            levels = { { cost = 900, synergy_mult = 1.1, wear_mult = 0.91 }, { cost = 1300, synergy_mult = 1.13, wear_mult = 0.89 } } },
        -- 제련 (오른쪽 가운데): 용광로 → 명장의 모루 → 숙련 제련 + 보호 부적 ⇒ 전설의 장인 / 연마석 조달(길드 상점 하루 한도 +)
        furnace = { branch = "forge", parents = { "foundation" }, pos = { 4, 4 }, icon = "flame",
            levels = { { cost = 120, forge_bonus = 0.015 }, { cost = 200, forge_bonus = 0.03 }, { cost = 280, forge_bonus = 0.045, scrap_mult = 2 },
                { cost = 360, forge_bonus = 0.06, scrap_mult = 2 }, { cost = 420, forge_bonus = 0.075, scrap_mult = 3 } } },
        master_forge = { branch = "forge", parents = { "furnace" }, pos = { 5, 4 }, icon = "stone",
            levels = { { cost = 700, forge_bonus = 0.09, scrap_mult = 3 }, { cost = 1000, forge_bonus = 0.105, scrap_mult = 4 } } },
        stone_supply = { branch = "forge", parents = { "furnace" }, pos = { 5, 5 }, icon = "stone",
            levels = { { cost = 250, stone_limit = 1 }, { cost = 450, stone_limit = 2 } } },
        forge_thrift = { branch = "forge", parents = { "master_forge" }, pos = { 6, 3 }, icon = "coin",
            levels = { { cost = 300, forge_cost_mult = 0.965 }, { cost = 450, forge_cost_mult = 0.93 }, { cost = 600, forge_cost_mult = 0.895 } } },
        forge_ward = { branch = "forge", parents = { "master_forge" }, pos = { 6, 5 }, icon = "shield",
            levels = { { cost = 500, destroy_cut = 0.86 }, { cost = 800, destroy_cut = 0.72 }, { cost = 1100, destroy_cut = 0.58 } } },
        legend_smith = { branch = "forge", parents = { "forge_thrift", "forge_ward" }, pos = { 7, 4 }, icon = "star",
            levels = { { cost = 1600, hero_attack_mult = 1.07, forge_bonus = 0.11 }, { cost = 2400, hero_attack_mult = 1.1, forge_bonus = 0.13 } } },
        -- 방벽과 공방주 (오른쪽 아래): 방벽 / 공방주 단련 → 망치 단련 + 야간 경계 ⇒ 전위 결전 · 갑주 → 가벼운 걸음
        wall = { branch = "defense", parents = { "foundation" }, pos = { 4, 6 }, icon = "door",
            levels = { { cost = 60, max_hp_bonus = 8 }, { cost = 100, max_hp_bonus = 16 }, { cost = 140, max_hp_bonus = 28 },
                { cost = 180, max_hp_bonus = 40, repair_mult = 1.07 }, { cost = 240, max_hp_bonus = 52, repair_mult = 1.17 } } },
        hero_drill = { branch = "defense", parents = { "foundation" }, pos = { 4, 8 }, icon = "hooded",
            levels = { { cost = 120, hero_hp = 5, hero_attack = 1, strike_mult = 0.98 },
                { cost = 160, hero_hp = 10, hero_attack = 1, strike_mult = 0.965 },
                { cost = 220, hero_hp = 14, hero_attack = 2, strike_mult = 0.945 } } },
        hero_might = { branch = "defense", parents = { "hero_drill" }, pos = { 5, 6 }, icon = "hammer",
            levels = { { cost = 300, hero_attack = 1 }, { cost = 450, hero_attack = 3 }, { cost = 650, hero_attack = 4 } } },
        night_watch = { branch = "defense", parents = { "hero_drill" }, pos = { 5, 7 }, icon = "moon",
            levels = { { cost = 150, detect_bonus = 14 }, { cost = 250, detect_bonus = 28 }, { cost = 350, detect_bonus = 42 } } },
        vanguard = { branch = "defense", parents = { "hero_might", "night_watch" }, pos = { 6, 6 }, icon = "horn",
            levels = { { cost = 300, hero_attack_mult = 1.02, wall_guard = 0.007 }, { cost = 400, hero_attack_mult = 1.035, wall_guard = 0.014 },
                { cost = 500, hero_attack_mult = 1.055, wall_guard = 0.02 } } },
        hero_armor = { branch = "defense", parents = { "hero_drill" }, pos = { 5, 8 }, icon = "shield",
            levels = { { cost = 200, hero_defense = 2, hero_hp = 7 }, { cost = 320, hero_defense = 4, hero_hp = 14 },
                { cost = 480, hero_defense = 7, hero_hp = 21 } } },
        hero_stride = { branch = "defense", parents = { "hero_armor" }, pos = { 6, 8 }, icon = "door",
            levels = { { cost = 200, hero_speed = 0.035 }, { cost = 320, hero_speed = 0.07 }, { cost = 480, hero_speed = 0.105 } } },
    },
    legacy = { grid = "conduit", lens = "lens_tune", brush = "lens_tune", furnace = "furnace", wall = "wall" },
}

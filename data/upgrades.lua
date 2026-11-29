-- data/upgrades.lua
-- 런 내부 공방 개조 — 가지뻗기 분기 트리 (systems/WorkshopUpgrades · ui/UpgradeTreeView, [공방 개조] 버튼의 설계도 창 ui/UpgradeTreeModal). 로직 없음.
--   nodes[id] = { branch, parents, pos = { 열, 행 }, icon, levels = { { cost, 효과… }, … } } — levels[k] = k 단계가 되는 비용과
--   그 단계의 효과(노드 안에서 누적값). 노드는 parents 가 모두 1단계 이상이어야 공개된다 — 그 전에는 이름 · 효과 · 가격이 비공개(???).
--   효과 키는 effects 의 방식으로 모든 노드를 합친다: sum(더함) · min(가장 낮은 배율) · max(가장 높은 값) · any(하나라도 참).
--   가지: root 공방 기초 정비 / trade 감정 · 상거래(위) / circuit 진열장 · 공명 회로(가운데) / forge 방벽 · 제련 · 공방주(아래) —
--   33노드 · 93단계 (손님 유입 · 임시 거치대 확장 · 과부하 출력 · 연마석 조달 포함). 가지마다 선행 노드 둘을 모두 개조해야 열리는 끝 노드(희귀 유물 · 공명 코어 · 전위 결전 · 전설의 장인)가 있다.
--   감정 가지 맨 위(열 3 ~ 4): 위조 · 저주 판별 → 감정 가속(UV 렌즈 반경 · 브러시 세척 속도) → 자동 판별 보조(손님이 올린 뒤
--   hint.delays 초가 지나면 결함 · 위조 의심 자리에 희미한 표식 — ui/FlawHint) — 후반 반복 감정 피로를 덜어 준다.
--   아래 가지는 열 5~6 까지 뻗는다: 제련(명장의 모루 → 숙련 제련 비용 절감 → 보호 부적 파괴 방지) · 공방주(야간 경계 → 갑주 방어 →
--   가벼운 걸음 이동속도 / 전위 결전 → 망치 단련 공격력) ⇒ 전설의 장인(보호 부적 + 망치 단련).
--   pos = { 열 0~6, 행 0~8 } (ui/UpgradeTreeView 가 LAYOUT.upgrade_tree.tree 의 col · row 간격으로 놓는다).
--   예전 13노드 트리에 있던 노드는 단계를 나눠도 총비용이 예전과 같다 (방벽 3단계 720 G → 5단계 합계 720 G 처럼).
--   conduit 의 단계 = 진열장 개방 단계 (0 = 2x2 · 1 = 3x3 · 2 = 4x4 · 3 = 5x5, grid_stages — 첫 확장은 싸다). 영구 스탯 시작
--   단계만큼 처음부터 올라가 있다. 버전 12 이하 저장(3x3 · 3x4 · 4x4 · 4x5 · 5x5 다섯 단계)은 연 칸을 잃지 않는 단계로 옮긴다.
--   legacy: 예전 목록형 개조 id → 노드 id (예전 저장 이어하기 · 예전 id 로 부르는 코드). 이름 · 설명 문구는 로케일 upgrades.<id>.

return {
    order = { "foundation",
        "lens_tune", "precision", "swift_appraisal", "keen_insight", "supply_cache", "salvage", "haggle", "guild_ledger", "customer_flow",
        "rare_finds", "conduit", "rack_expand", "range", "synergy", "display_income", "cooling", "durability", "overclock_tune",
        "resonance_core",
        "wall", "furnace", "stone_supply", "master_forge", "forge_thrift", "forge_ward", "hero_drill", "night_watch", "vanguard", "hero_armor",
        "hero_stride", "hero_might", "legend_smith" },
    branches = { "root", "trade", "circuit", "forge" },
    branch_colors = {
        root = { 0.95, 0.82, 0.52 }, trade = { 0.62, 0.48, 1.00 }, circuit = { 1.00, 0.76, 0.32 }, forge = { 1.00, 0.50, 0.30 },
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
    -- summon_cap = 하루 정규 손님 + (systems/CustomerVisits) · storage_bonus = 임시 거치대 칸 + · overclock_rate_bonus = 과부하 연사 배율 +
    -- (systems/WorkshopUpgrades:apply) · stone_limit = 길드 상점 연마석 하루 구매 한도 + (systems/GuildShop)
    effects = {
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
        foundation = { branch = "root", parents = {}, pos = { 0, 4 }, icon = "hammer",
            levels = { { cost = 60, max_hp_bonus = 7 } } },
        -- 감정 · 상거래 (위)
        lens_tune = { branch = "trade", parents = { "foundation" }, pos = { 1, 1 }, icon = "uv",
            levels = { { cost = 30, drain_mult = 0.93, radius_bonus = 1, water_mult = 0.93 },
                { cost = 40, drain_mult = 0.89, radius_bonus = 3, water_mult = 0.88 },
                { cost = 50, drain_mult = 0.86, radius_bonus = 4, water_mult = 0.83 } } },
        precision = { branch = "trade", parents = { "lens_tune" }, pos = { 2, 0 }, icon = "gem",
            levels = { { cost = 200, drain_mult = 0.8, radius_bonus = 5, water_mult = 0.8 },
                { cost = 300, drain_mult = 0.76, radius_bonus = 7, water_mult = 0.76, auto_flaw = true },
                { cost = 400, drain_mult = 0.72, radius_bonus = 8, water_mult = 0.72, auto_flaw = true, clean_mult = 1.55 } } },
        -- 감정 가속: UV 렌즈 반경 배율(scan_mult — 같은 홀드로 더 넓게 훑는다) · 브러시 세척 속도(scrub_mult — 정화수 소모는 그대로)
        swift_appraisal = { branch = "trade", parents = { "precision" }, pos = { 3, 0 }, icon = "uv",
            levels = { { cost = 150, scan_mult = 1.1, scrub_mult = 1.35 }, { cost = 250, scan_mult = 1.2, scrub_mult = 1.7 },
                { cost = 350, scan_mult = 1.3, scrub_mult = 2.1 } } },
        -- 자동 판별 보조: 결함(저주 · 균열) 의심 자리 표식 → 2단계 위조 의심 인장 + 더 빨리 (ui/FlawHint)
        keen_insight = { branch = "trade", parents = { "swift_appraisal" }, pos = { 4, 0 }, icon = "gem",
            levels = { { cost = 300, flaw_hint = 1 }, { cost = 450, flaw_hint = 2 } } },
        -- 보급: 공짜 보충이 없으니(기본은 [길드] 상점뿐) 아침 보충 · 처치 드랍을 여기서 연다
        supply_cache = { branch = "trade", parents = { "lens_tune" }, pos = { 2, 1 }, icon = "stash",
            levels = { { cost = 40, refill_bonus = 8 }, { cost = 80, refill_bonus = 14 }, { cost = 140, refill_bonus = 20 } } },
        salvage = { branch = "trade", parents = { "supply_cache" }, pos = { 3, 1 }, icon = "moon",
            levels = { { cost = 60, supply_drop = 0.05, boss_supply = 10 }, { cost = 120, supply_drop = 0.1, boss_supply = 18 },
                { cost = 200, supply_drop = 0.14, boss_supply = 25 } } },
        haggle = { branch = "trade", parents = { "lens_tune" }, pos = { 2, 2 }, icon = "coin",
            levels = { { cost = 100, ask_mult = 0.995, summon_discount = 3 }, { cost = 150, ask_mult = 0.99, summon_discount = 5 },
                { cost = 200, ask_mult = 0.98, summon_discount = 7 } } },
        guild_ledger = { branch = "trade", parents = { "haggle" }, pos = { 3, 2 }, icon = "quest",
            levels = { { cost = 200, quest_reward_mult = 1.07 }, { cost = 300, quest_reward_mult = 1.14 },
                { cost = 400, quest_reward_mult = 1.2 } } },
        -- 손님 유입: 하루 정규 손님 상한 + (systems/CustomerVisits)
        customer_flow = { branch = "trade", parents = { "guild_ledger" }, pos = { 4, 2 }, icon = "bell",
            levels = { { cost = 250, summon_cap = 1 }, { cost = 400, summon_cap = 2 } } },
        rare_finds = { branch = "trade", parents = { "salvage", "guild_ledger" }, pos = { 4, 1 }, icon = "star",
            levels = { { cost = 400, rare_mult = 1.03 }, { cost = 600, rare_mult = 1.06 } } },
        -- 진열장 · 공명 회로 (가운데)
        conduit = { branch = "circuit", parents = { "foundation" }, pos = { 1, 4 }, icon = "grid",
            levels = { { cost = 80 }, { cost = 500 }, { cost = 2100 } } },
        -- 임시 거치대 확장: 칸 + (systems/WorkshopUpgrades:apply — 같은 폭 안에 칸이 작아진다)
        rack_expand = { branch = "circuit", parents = { "conduit" }, pos = { 1, 3 }, icon = "stash",
            levels = { { cost = 150, storage_bonus = 1 }, { cost = 300, storage_bonus = 2 } } },
        -- 조준 증폭: 진열장 무기 · 주인공의 사거리 한계선을 포탈 쪽으로 (기본 레인 가운데 0.5 → 3단계 0.86)
        range = { branch = "circuit", parents = { "conduit" }, pos = { 2, 4 }, icon = "banner",
            levels = { { cost = 80, range_bonus = 0.12 }, { cost = 260, range_bonus = 0.24 }, { cost = 450, range_bonus = 0.36 } } },
        synergy = { branch = "circuit", parents = { "conduit" }, pos = { 2, 3 }, icon = "gear",
            levels = { { cost = 120, synergy_mult = 1.03 }, { cost = 160, synergy_mult = 1.05 }, { cost = 200, synergy_mult = 1.07 } } },
        display_income = { branch = "circuit", parents = { "synergy" }, pos = { 3, 3 }, icon = "bell",
            levels = { { cost = 300, income_mult = 1.02 }, { cost = 450, income_mult = 1.04 }, { cost = 600, income_mult = 1.07 } } },
        cooling = { branch = "circuit", parents = { "conduit" }, pos = { 2, 5 }, icon = "hourglass",
            levels = { { cost = 60, overclock_wear_cut = 0.95 }, { cost = 90, overclock_wear_cut = 0.91 },
                { cost = 110, overclock_wear_cut = 0.86 } } },
        durability = { branch = "circuit", parents = { "cooling" }, pos = { 3, 5 }, icon = "shield",
            levels = { { cost = 160, wear_mult = 0.98 }, { cost = 210, wear_mult = 0.96 }, { cost = 270, wear_mult = 0.93 } } },
        -- 과부하 출력: 과부하 레버 연사 배율 + (계약 기본값 위에 — systems/WorkshopUpgrades:apply)
        overclock_tune = { branch = "circuit", parents = { "durability" }, pos = { 4, 5 }, icon = "flame",
            levels = { { cost = 200, overclock_rate_bonus = 0.1 }, { cost = 350, overclock_rate_bonus = 0.2 },
                { cost = 500, overclock_rate_bonus = 0.3 } } },
        resonance_core = { branch = "circuit", parents = { "display_income", "durability" }, pos = { 4, 4 }, icon = "sun",
            levels = { { cost = 900, synergy_mult = 1.1, wear_mult = 0.91 }, { cost = 1300, synergy_mult = 1.13, wear_mult = 0.89 } } },
        -- 방벽 · 제련 · 공방주 (아래)
        wall = { branch = "forge", parents = { "foundation" }, pos = { 1, 7 }, icon = "door",
            levels = { { cost = 60, max_hp_bonus = 8 }, { cost = 100, max_hp_bonus = 16 }, { cost = 140, max_hp_bonus = 28 },
                { cost = 180, max_hp_bonus = 40, repair_mult = 1.07 }, { cost = 240, max_hp_bonus = 52, repair_mult = 1.17 } } },
        furnace = { branch = "forge", parents = { "wall" }, pos = { 2, 6 }, icon = "flame",
            levels = { { cost = 120, forge_bonus = 0.015 }, { cost = 200, forge_bonus = 0.03 }, { cost = 280, forge_bonus = 0.045, scrap_mult = 2 },
                { cost = 360, forge_bonus = 0.06, scrap_mult = 2 }, { cost = 420, forge_bonus = 0.075, scrap_mult = 3 } } },
        -- 연마석 조달: 길드 상점 연마석 하루 구매 한도 + (systems/GuildShop:remaining)
        stone_supply = { branch = "forge", parents = { "furnace" }, pos = { 2, 7 }, icon = "stone",
            levels = { { cost = 250, stone_limit = 1 }, { cost = 450, stone_limit = 2 } } },
        master_forge = { branch = "forge", parents = { "furnace" }, pos = { 3, 6 }, icon = "stone",
            levels = { { cost = 700, forge_bonus = 0.09, scrap_mult = 3 }, { cost = 1000, forge_bonus = 0.105, scrap_mult = 4 } } },
        hero_drill = { branch = "forge", parents = { "wall" }, pos = { 2, 8 }, icon = "hooded",
            levels = { { cost = 120, hero_hp = 5, hero_attack = 1, strike_mult = 0.98 },
                { cost = 160, hero_hp = 10, hero_attack = 1, strike_mult = 0.965 },
                { cost = 220, hero_hp = 14, hero_attack = 2, strike_mult = 0.945 } } },
        night_watch = { branch = "forge", parents = { "hero_drill" }, pos = { 3, 8 }, icon = "moon",
            levels = { { cost = 150, detect_bonus = 14 }, { cost = 250, detect_bonus = 28 }, { cost = 350, detect_bonus = 42 } } },
        vanguard = { branch = "forge", parents = { "master_forge", "night_watch" }, pos = { 4, 7 }, icon = "horn",
            levels = { { cost = 300, hero_attack_mult = 1.02, wall_guard = 0.007 }, { cost = 400, hero_attack_mult = 1.035, wall_guard = 0.014 },
                { cost = 500, hero_attack_mult = 1.055, wall_guard = 0.02 } } },
        -- 제련 연장 (열 5 ~ 6)
        forge_thrift = { branch = "forge", parents = { "master_forge" }, pos = { 5, 6 }, icon = "coin",
            levels = { { cost = 300, forge_cost_mult = 0.965 }, { cost = 450, forge_cost_mult = 0.93 }, { cost = 600, forge_cost_mult = 0.895 } } },
        forge_ward = { branch = "forge", parents = { "forge_thrift" }, pos = { 6, 6 }, icon = "shield",
            levels = { { cost = 500, destroy_cut = 0.86 }, { cost = 800, destroy_cut = 0.72 }, { cost = 1100, destroy_cut = 0.58 } } },
        -- 공방주 연장 (열 5 ~ 6)
        hero_armor = { branch = "forge", parents = { "night_watch" }, pos = { 5, 8 }, icon = "shield",
            levels = { { cost = 200, hero_defense = 2, hero_hp = 7 }, { cost = 320, hero_defense = 4, hero_hp = 14 },
                { cost = 480, hero_defense = 7, hero_hp = 21 } } },
        hero_stride = { branch = "forge", parents = { "hero_armor" }, pos = { 6, 8 }, icon = "door",
            levels = { { cost = 200, hero_speed = 0.035 }, { cost = 320, hero_speed = 0.07 }, { cost = 480, hero_speed = 0.105 } } },
        hero_might = { branch = "forge", parents = { "vanguard" }, pos = { 5, 7 }, icon = "hammer",
            levels = { { cost = 300, hero_attack = 1 }, { cost = 450, hero_attack = 3 }, { cost = 650, hero_attack = 4 } } },
        legend_smith = { branch = "forge", parents = { "forge_ward", "hero_might" }, pos = { 6, 7 }, icon = "star",
            levels = { { cost = 1600, hero_attack_mult = 1.07, forge_bonus = 0.11 }, { cost = 2400, hero_attack_mult = 1.1, forge_bonus = 0.13 } } },
    },
    legacy = { grid = "conduit", lens = "lens_tune", brush = "lens_tune", furnace = "furnace", wall = "wall" },
}

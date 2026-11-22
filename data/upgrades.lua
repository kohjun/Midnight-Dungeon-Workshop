-- data/upgrades.lua
-- 런 내부 공방 개조 — 가지뻗기 분기 트리 (systems/WorkshopUpgrades · ui/GuildUpgradeTab, 길드 창 [공방 개조] 탭). 로직 없음.
--   nodes[id] = { branch, parents, pos = { 열, 행 }, icon, levels = { { cost, 효과… }, … } } — levels[k] = k 단계가 되는 비용과
--   그 단계의 효과(노드 안에서 누적값). 노드는 parents 가 모두 1단계 이상이어야 공개된다 — 그 전에는 이름 · 효과 · 가격이 비공개(???).
--   효과 키는 effects 의 방식으로 모든 노드를 합친다: sum(더함) · min(가장 낮은 배율) · max(가장 높은 값) · any(하나라도 참).
--   가지: root 공방 기초 정비 / trade 감정 · 상거래(위) / circuit 진열장 · 공명 회로(가운데) / forge 방벽 · 제련 · 공방주(아래)
--   conduit 의 단계 = 진열장 개방 단계 (1 = 3x4 … 4 = 5x5, grid_stages). 영구 스탯 시작 단계만큼 처음부터 올라가 있다.
--   legacy: 예전 목록형 개조 id → 노드 id (예전 저장 이어하기 · 예전 id 로 부르는 코드). 이름 · 설명 문구는 로케일 upgrades.<id>.

return {
    order = { "foundation", "lens_tune", "precision", "haggle", "rare_finds", "conduit", "synergy", "cooling", "durability",
        "wall", "furnace", "hero_drill", "vanguard" },
    branches = { "root", "trade", "circuit", "forge" },
    branch_colors = {
        root = { 0.95, 0.82, 0.52 }, trade = { 0.62, 0.48, 1.00 }, circuit = { 1.00, 0.76, 0.32 }, forge = { 1.00, 0.50, 0.30 },
    },

    -- 개방 영역 (행·열 범위, 5x5 기준). 나머지 칸은 봉인
    grid_stages = {
        { label = "3x3", rows = { 2, 4 }, cols = { 2, 4 } },
        { label = "3x4", rows = { 2, 4 }, cols = { 1, 4 } },
        { label = "4x4", rows = { 1, 4 }, cols = { 1, 4 } },
        { label = "4x5", rows = { 1, 4 }, cols = { 1, 5 } },
        { label = "5x5", rows = { 1, 5 }, cols = { 1, 5 } },
    },

    effects = {
        max_hp_bonus = "sum", drain_mult = "min", radius_bonus = "max", water_mult = "min", auto_flaw = "any", clean_mult = "max",
        ask_mult = "min", summon_discount = "sum", rare_mult = "max", synergy_mult = "max", overclock_wear_cut = "min",
        wear_mult = "min", forge_bonus = "max", scrap_mult = "max", repair_mult = "max", hero_hp = "sum", hero_attack = "sum",
        strike_mult = "min", hero_attack_mult = "max", wall_guard = "max",
    },

    nodes = {
        foundation = { branch = "root", parents = {}, pos = { 0, 2.5 }, icon = "hammer",
            levels = { { cost = 60, max_hp_bonus = 10 } } },
        -- 감정 · 상거래
        lens_tune = { branch = "trade", parents = { "foundation" }, pos = { 1, 0.5 }, icon = "uv",
            levels = { { cost = 120, drain_mult = 0.8, radius_bonus = 12, water_mult = 0.75 } } },
        precision = { branch = "trade", parents = { "lens_tune" }, pos = { 2, 0 }, icon = "gem",
            levels = { { cost = 900, drain_mult = 0.6, radius_bonus = 24, water_mult = 0.6, auto_flaw = true, clean_mult = 1.6 } } },
        haggle = { branch = "trade", parents = { "lens_tune" }, pos = { 2, 1 }, icon = "coin",
            levels = { { cost = 450, ask_mult = 0.97, summon_discount = 10 } } },
        rare_finds = { branch = "trade", parents = { "haggle" }, pos = { 3, 1 }, icon = "star",
            levels = { { cost = 1000, rare_mult = 1.1 } } },
        -- 진열장 · 공명 회로
        conduit = { branch = "circuit", parents = { "foundation" }, pos = { 1, 2.5 }, icon = "grid",
            levels = { { cost = 150 }, { cost = 350 }, { cost = 700 }, { cost = 1400 } } },
        synergy = { branch = "circuit", parents = { "conduit" }, pos = { 2, 2 }, icon = "gear",
            levels = { { cost = 480, synergy_mult = 1.1 } } },
        cooling = { branch = "circuit", parents = { "conduit" }, pos = { 2, 3 }, icon = "hourglass",
            levels = { { cost = 260, overclock_wear_cut = 0.8 } } },
        durability = { branch = "circuit", parents = { "cooling" }, pos = { 3, 3 }, icon = "shield",
            levels = { { cost = 640, wear_mult = 0.9 } } },
        -- 방벽 · 제련 · 공방주
        wall = { branch = "forge", parents = { "foundation" }, pos = { 1, 4.5 }, icon = "door",
            levels = { { cost = 100, max_hp_bonus = 20 }, { cost = 220, max_hp_bonus = 45 },
                { cost = 400, max_hp_bonus = 75, repair_mult = 1.25 } } },
        furnace = { branch = "forge", parents = { "wall" }, pos = { 2, 4 }, icon = "flame",
            levels = { { cost = 200, forge_bonus = 0.03 }, { cost = 420, forge_bonus = 0.06, scrap_mult = 2 },
                { cost = 760, forge_bonus = 0.10, scrap_mult = 3 } } },
        hero_drill = { branch = "forge", parents = { "wall" }, pos = { 2, 5 }, icon = "hooded",
            levels = { { cost = 500, hero_hp = 20, hero_attack = 2, strike_mult = 0.92 } } },
        vanguard = { branch = "forge", parents = { "hero_drill" }, pos = { 3, 5 }, icon = "horn",
            levels = { { cost = 1200, hero_attack_mult = 1.08, wall_guard = 0.03 } } },
    },

    legacy = { grid = "conduit", lens = "lens_tune", brush = "lens_tune", furnace = "furnace", wall = "wall" },
}

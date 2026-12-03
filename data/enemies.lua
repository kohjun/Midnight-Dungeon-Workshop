-- data/enemies.lua
-- 밤 몬스터 스펙: 일반 몬스터 · 소환수 · 중간 보스 4종 · 월말 대보스 4종, 보스·중간 보스 고유 패턴 수치. 로직 없음.
-- 이름은 data/locales/<언어>/items.lua 의 monsters.<id>, 툴팁 기믹 문구는 combat.lua 의 monster_tip.gimmick_<pattern>.
--   hp · speed · damage(방벽 피해) · gold(처치 골드, balance.economy.kill_gold_mult 를 곱한다) · radius(충돌 반경)
--   weight + weight_growth × (실효 일차-1), min_day(실효 일차) — 일반 웨이브 구성 (data/waves.lua)
--   elite = 정예 (연마석 드랍·넉백 저항) · boss = 월말 대보스 · midboss = 월 중순 중간 보스 · pattern = systems/BossPatterns 패턴
--   knockback_resist = 넉백 저항 (없으면 data/combat.lua 의 knockback 규칙) · slow_immune = 둔화·빙결 면역
--   중간 보스 그림: sprite 의 원화를 scale(1.35)배 · tint 색조 · aura("red" | "purple") 잉크 오라로 그린다 (ui/MidBossView)
--   ('스승의 흔적'의 최종 보스는 레인이 아니라 포탈 결투장에서 싸운다 — data/portal_combat.lua 의 bosses)
--   tier = "mid" — 중간급 3역할 (진홍-주황 윤곽선 · 툴팁 "중간급"), role = rusher(고속 돌격) · tank(고체력 · 경직 저항) ·
--   artillery(레인 중단에 멈춰 충전 → 방벽 원거리 포격 — systems/MidRoles, 수치 roles). stagger_resist = 주인공 타격 경직 저항
--   resist = { kind, cut } — 속성 저항 개체가 그 피해 종류(fire · lightning · frost · physical)를 cut 만큼 덜 받는다 (0.4~0.6, 면역 없음).
--     그 종류 중 몇 마리가 저항 개체인지는 그 밤 비중(data/waves.lua 의 resist — 1~10일 낮고 중반부터 오른다)이 정한다
--     (systems/MonsterResist). 우두머리(대보스 · 중간 보스)는 저항이 없다 — 자기 기믹으로 싸운다.

return {
    monster_order = { "slime", "goblin", "ogre", "shield_bearer", "shadow_assassin", "mid_rusher", "mid_tank", "mid_artillery" },
    monsters = {
        slime = {
            shape = "slime", hp = 20, speed = 38, damage = 5, gold = 3, radius = 15,
            weight = 60, weight_growth = 0, min_day = 1, color = { 0.45, 0.32, 0.62 },
            resist = { kind = "fire", cut = 0.45 },          -- 끈적한 몸이 열을 삼킨다
        },
        goblin = {
            shape = "goblin", hp = 14, speed = 72, damage = 4, gold = 4, radius = 13,
            weight = 15, weight_growth = 4, min_day = 2, color = { 0.62, 0.66, 0.34 },
            resist = { kind = "lightning", cut = 0.4 },
        },
        ogre = {
            shape = "ogre", hp = 90, speed = 24, damage = 15, gold = 14, radius = 22,
            weight = 4, weight_growth = 3, min_day = 4, color = { 0.62, 0.42, 0.62 }, elite = true,
            resist = { kind = "physical", cut = 0.5 },      -- 두꺼운 가죽
        },
        -- 중장갑 방패병: 연사 무기(실제 연사 rapid_rate 회/초 이상)의 직접 타격 피해 -70%. 폭발·화상·낙뢰는 그대로
        shield_bearer = {
            shape = "shield", hp = 70, speed = 25, damage = 12, gold = 10, radius = 18,
            weight = 0, weight_growth = 3, min_day = 6, color = { 0.55, 0.58, 0.66 }, elite = true,
            rapid_resist = 0.7, rapid_rate = 1.0, resist = { kind = "frost", cut = 0.5 },
        },
        -- 그림자 암살자: 빠르지만 감전에 취약 (감전 추가 피해 x shock_vulnerability)
        shadow_assassin = {
            shape = "assassin", hp = 20, speed = 118, damage = 9, gold = 8, radius = 12,
            weight = 0, weight_growth = 3, min_day = 8, color = { 0.30, 0.24, 0.44 }, elite = true,
            shock_vulnerability = 3, resist = { kind = "physical", cut = 0.5 },       -- 그림자 몸이 칼날을 흘린다
        },
        -- 중간급 3역할 (mid_monsters.png — 웨이브 구성에 섞여 나온다, 비중은 난이도 mid_mix · 웨이브 단계 mix 가 키운다)
        mid_rusher = {          -- 균열 사냥개: 체력은 중간 이하, 진열장 투사체를 뚫고 방벽으로 빠르게 파고든다
            shape = "assassin", hp = 30, speed = 150, damage = 8, gold = 9, radius = 15,
            weight = 0, weight_growth = 1.6, min_day = 7, color = { 0.62, 0.30, 0.26 }, tier = "mid", role = "rusher",
            stagger_resist = 0.2, resist = { kind = "fire", cut = 0.5 },
        },
        mid_tank = {            -- 흑요석 공성병: 느리지만 체력이 매우 높고 넉백 · 경직에 강하다
            shape = "ogre", hp = 210, speed = 17, damage = 24, gold = 20, radius = 24,
            weight = 0, weight_growth = 1.1, min_day = 10, color = { 0.36, 0.28, 0.30 }, tier = "mid", role = "tank",
            knockback_resist = 0.8, stagger_resist = 0.75, resist = { kind = "fire", cut = 0.6 },     -- 흑요석
        },
        mid_artillery = {       -- 균열 포격술사: 레인 중단~후방에 멈춰 보라 충전 뒤 방벽으로 균열탄 (damage = 균열탄 한 발)
            shape = "necro", hp = 64, speed = 30, damage = 2, gold = 14, radius = 17,
            weight = 0, weight_growth = 1.0, min_day = 8, color = { 0.50, 0.28, 0.62 }, tier = "mid", role = "artillery",
            stagger_resist = 0.1, resist = { kind = "lightning", cut = 0.5 },
        },
        -- 사령술사가 불러내는 해골 (일반 웨이브에는 없다)
        skeleton = {
            shape = "skeleton", hp = 22, speed = 50, damage = 6, gold = 2, radius = 13,
            weight = 0, weight_growth = 0, min_day = 1, color = { 0.85, 0.82, 0.72 },
            resist = { kind = "frost", cut = 0.5 },
        },

        -- 중간 보스 (월 중순 5·15·25…일, data/waves.lua 의 midboss_cycle). 처치하면 연마석·보너스 골드 확정
        mid_vanguard = {        -- 철갑 선봉장: 중장갑 + 넉백 강한 저항 + 둔화 면역, 주기적으로 아군을 이끌고 돌파
            shape = "shield", sprite = "shield_bearer", hp = 300, speed = 23, damage = 28, gold = 40, radius = 24,
            weight = 0, weight_growth = 0, min_day = 1, color = { 0.70, 0.42, 0.36 }, midboss = true, pattern = "vanguard",
            rapid_resist = 0.6, rapid_rate = 1.0, knockback_resist = 0.95, slow_immune = true,
            scale = 1.35, tint = { 1.0, 0.62, 0.52 }, aura = "red",
        },
        mid_raider = {          -- 약탈 대장: 빠르고, 체력이 떨어지면 짧게 돌진 가속
            shape = "goblin", sprite = "goblin", hp = 210, speed = 64, damage = 18, gold = 50, radius = 18,
            weight = 0, weight_growth = 0, min_day = 1, color = { 0.82, 0.70, 0.30 }, midboss = true, pattern = "dash",
            knockback_resist = 0.6, scale = 1.35, tint = { 1.0, 0.86, 0.42 }, aura = "red",
        },
        mid_hexer = {           -- 역병 주술사: 주기적으로 주변 몬스터 이동 속도 · 체력 강화 오라
            shape = "skeleton", sprite = "skeleton", hp = 230, speed = 27, damage = 16, gold = 45, radius = 18,
            weight = 0, weight_growth = 0, min_day = 1, color = { 0.50, 0.80, 0.38 }, midboss = true, pattern = "hex",
            knockback_resist = 0.6, scale = 1.35, tint = { 0.62, 1.0, 0.52 }, aura = "purple",
        },
        mid_stalker = {         -- 균열 추적자: 일정 간격으로 소형 졸개 2마리를 앞쪽에 소환
            shape = "assassin", sprite = "shadow_assassin", hp = 220, speed = 42, damage = 20, gold = 45, radius = 16,
            weight = 0, weight_growth = 0, min_day = 1, color = { 0.52, 0.34, 0.78 }, midboss = true, pattern = "stalker",
            knockback_resist = 0.6, scale = 1.35, tint = { 0.80, 0.58, 1.0 }, aura = "purple",
        },

        -- 월말 대보스 (10·20·30…일, data/waves.lua 의 boss_cycle). pattern 수치는 boss_patterns
        gatekeeper_golem = {
            shape = "golem", hp = 640, speed = 15, damage = 45, gold = 130, radius = 32,
            weight = 0, weight_growth = 0, min_day = 1, color = { 0.52, 0.48, 0.42 }, boss = true, pattern = "web",
        },
        greed_raider = {
            shape = "raider", hp = 520, speed = 19, damage = 35, gold = 150, radius = 26,
            weight = 0, weight_growth = 0, min_day = 1, color = { 0.70, 0.62, 0.28 }, boss = true, pattern = "greed",
        },
        abyss_necromancer = {
            shape = "necro", hp = 560, speed = 14, damage = 50, gold = 170, radius = 28,
            weight = 0, weight_growth = 0, min_day = 1, color = { 0.42, 0.20, 0.30 }, boss = true, pattern = "necro",
        },
        rift_lord = {
            shape = "rift", hp = 620, speed = 13, damage = 60, gold = 220, radius = 34,
            weight = 0, weight_growth = 0, min_day = 1, color = { 0.36, 0.22, 0.58 }, boss = true, pattern = "rift",
        },

        -- 분기 군주 (패치 G — 30 · 60 · 90 · 120일 …, data/waves.lua 의 lord · lord_cycle — 그날 월말 대보스 자리에 나온다).
        -- boss = true(대보스 규칙 · 윤곽선 · 의뢰 보스 토벌) + lord = true. armor = 고정 방어력(받는 피해 감소, 겨울 방어력에 더한다),
        -- 체력 · 방벽 피해는 그 달 우두머리 배율 위에 waves.lord 의 hp_mult · damage_mult 를 더 곱한다. abilities = lord_patterns 의 그 군주 줄.
        -- 그림: sprite 의 원화를 tint 색조 · aura 로 (사람이 그린 원화가 assets/sprites/<id>.png 로 오면 그 그림 — data/art.lua)
        thorn_queen = {
            shape = "necro", sprite = "abyss_necromancer", hp = 640, speed = 14, damage = 50, gold = 200, radius = 40,
            weight = 0, weight_growth = 0, min_day = 1, color = { 0.36, 0.62, 0.30 }, boss = true, lord = true, pattern = "lord",
            armor = 0.1, knockback_resist = 0.95, tint = { 0.66, 1.0, 0.58 }, aura = "green",
        },
        forge_colossus = {
            shape = "golem", sprite = "gatekeeper_golem", hp = 700, speed = 13, damage = 60, gold = 240, radius = 44,
            weight = 0, weight_growth = 0, min_day = 1, color = { 0.72, 0.38, 0.20 }, boss = true, lord = true, pattern = "lord",
            armor = 0.2, knockback_resist = 0.97, slow_immune = true, tint = { 1.0, 0.62, 0.42 }, aura = "red",
        },
        harvester = {
            shape = "rift", sprite = "rift_lord", hp = 660, speed = 15, damage = 55, gold = 260, radius = 40,
            weight = 0, weight_growth = 0, min_day = 1, color = { 0.52, 0.60, 0.50 }, boss = true, lord = true, pattern = "lord",
            armor = 0.15, knockback_resist = 0.95, tint = { 0.74, 0.92, 0.76 }, aura = "purple",
        },
        abyss_king = {
            shape = "rift", sprite = "rift_lord", hp = 760, speed = 12, damage = 70, gold = 320, radius = 46,
            weight = 0, weight_growth = 0, min_day = 1, color = { 0.62, 0.16, 0.24 }, boss = true, lord = true, pattern = "lord",
            armor = 0.2, knockback_resist = 0.98, slow_immune = true, tint = { 1.0, 0.46, 0.52 }, aura = "red",
        },
    },

    -- 분기 군주 능력 (systems/LordPatterns). 줄마다 kind · every(초 — 그 달 기믹 강도로 나눈다) · first(첫 사용 초) + 종류별 수치:
    --   seal(진열장 무기 칸 count 개를 clicks 번 클릭해야 풀리는 덩굴로 봉인 · duration 초 뒤 저절로 풀림 — 골렘 거미줄과 같은 칸) · aura(반경 radius 안 아군 count
    --   마리와 자신에게 buff) · summon(type 을 count 마리) · hex(진열장 무기 칸 count 개에 끈끈이 / 저주 낙인 — systems/GridHexes) ·
    --   reflect(time 초 동안 받는 피해의 ratio 를 방벽으로, 한 번에 cap 까지) · regen(최대 체력의 ratio 회복) · immune(물리 ↔ 원소 면역 교대)
    -- enrage: 체력이 at 이하가 되는 순간 격노 — 이동 x speed, 능력 간격 x haste. reward: 처치 확정 보상 (연마석 · 고급 촉매 · 골드 + 달마다)
    lord_patterns = {
        enrage = { at = 0.5, speed = 1.4, haste = 0.6 },
        reward = { stones = 3, catalyst = "high", gold = 100, gold_per_month = 30 },
        thorn_queen = {
            { kind = "seal", every = 12, first = 4, count = 1, clicks = 4, duration = 6 },
            { kind = "aura", every = 9, first = 2, buff = "hp_up", count = 4, radius = 220 },
            { kind = "summon", every = 8, first = 5, type = "slime", count = 3 },
        },
        forge_colossus = {
            { kind = "hex", every = 7, first = 3, hex = "curse", count = 2 },
            { kind = "hex", every = 9, first = 6, hex = "goo", count = 1 },
            { kind = "aura", every = 10, first = 2, buff = "def_x2", count = 3, radius = 220 },
        },
        harvester = {
            { kind = "regen", every = 3, first = 3, ratio = 0.02 },
            { kind = "summon", every = 7, first = 4, type = "skeleton", count = 3 },
            { kind = "reflect", every = 12, first = 6, time = 4, ratio = 0.2, cap = 15 },
            { kind = "hex", every = 9, first = 5, hex = "curse", count = 2 },
        },
        abyss_king = {
            { kind = "immune", every = 10, first = 10 },
            { kind = "summon", every = 10, first = 5, type = "mid_rusher", count = 2 },
            { kind = "aura", every = 10, first = 2, buff = "atk_x2", count = 4, radius = 240 },
            { kind = "seal", every = 14, first = 8, count = 1, clicks = 5, duration = 6 },
            { kind = "reflect", every = 14, first = 12, time = 4, ratio = 0.2, cap = 15 },
        },
    },

    -- 고유 패턴 (systems/BossPatterns · systems/MidBossPatterns). 간격은 그 달의 기믹 강도(data/waves.lua 의 escalation)로 나눈다
    boss_patterns = {
        -- 문지기 골렘: interval 초마다 진열장 무기 칸 하나를 거미줄로 봉인 (그 칸은 사격 불가, clicks 번 클릭해 해제)
        --   duration 초가 지나면 저절로 풀린다 (2026-12-03 — 예전에는 그 밤 내내 남아 너무 강했다)
        web = { interval = 10, first = 3, clicks = 5, duration = 6 },
        -- 탐욕의 약탈자: interval 초마다 골드 steal(x 강도) 강탈, 방벽 도달 전 처치하면 강탈액 x refund_mult 반환
        greed = { interval = 1, steal = 5, refund_mult = 2 },
        -- 심연의 사령술사: summon_interval 초마다 해골 summon_count 마리, shield_interval 초마다 shield_time 초 동안
        -- 받는 피해의 reflect 비율을 방벽 내구도로 반사하는 붉은 보호막 (보호막 하나당 최대 reflect_cap)
        necro = { summon_interval = 6, summon_count = 2, summon_type = "skeleton", shield_interval = 9, shield_first = 4,
            shield_time = 4, reflect = 0.25, reflect_cap = 12 },
        -- 차원의 균열 군주: interval 초마다 물리 면역 ↔ 원소 면역 교대
        rift = { interval = 10, first = "physical" },
        -- 철갑 선봉장: interval 초마다 charge_time 초 동안 이동 x charge_mult, 뒤따르는 ally_radius 안 아군도 x ally_mult
        vanguard = { interval = 7, first = 4, charge_time = 1.6, charge_mult = 1.7, ally_mult = 1.3, ally_radius = 170 },
        -- 약탈 대장: 체력이 threshold 이하면 interval 초마다 dash_time 초 동안 이동 x dash_mult
        dash = { threshold = 0.45, interval = 4, dash_time = 1.1, dash_mult = 2.3 },
        -- 역병 주술사: interval 초마다 radius 안 몬스터 이동 x speed_mult(speed_time 초) + 최대 체력의 heal(x 강도) 회복
        hex = { interval = 5, first = 3, radius = 170, speed_mult = 1.25, speed_time = 3, heal = 0.12 },
        -- 균열 추적자: interval 초마다 summon_type 졸개 count 마리(강도 per_count 마다 +1)를 ahead px 앞쪽에 소환
        stalker = { interval = 6, first = 3, summon_type = "goblin", count = 2, per_count = 0.5, ahead = 70 },
        -- 분기 군주: 능력은 lord_patterns (툴팁 기믹 줄은 자리표시자 없이 monster_tip.gimmick_lord)
        lord = {},
    },

    -- 중간급 역할 (systems/MidRoles)
    --   artillery : 레인(밤 night.lane) 가로 stop_min~stop_max 비율 지점에 멈춘다 → first 초 뒤부터 charge 초 보라 충전 →
    --               방벽으로 균열탄(bolt_speed px/s, 반경 bolt_radius, 피해 = 몬스터 damage) → cooldown 초 쉬고 다시 충전.
    --               주인공이 치면 충전이 끊기고(처음부터) 경직된다. 균열탄은 방벽에 닿으면 사라지며 피해.
    --               멈추는 자리는 기본 사거리(레인 가운데 — data/combat.lua 의 range, 레인 가로 0.50) 안쪽이다 — 사거리 밖에 서서
    --               아무도 못 치는 채로 밤새 포격하지 않게
    roles = {
        artillery = { stop_min = 0.34, stop_max = 0.48, first = 0.8, charge = 2.2, cooldown = 3.4, bolt_speed = 280, bolt_radius = 9 },
    },
}

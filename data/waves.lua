-- data/waves.lua
-- 밤 웨이브 스케줄 (systems/WaveSpawner). 실효 일차(wave_day = 1 + (일차-1) × 난이도 pace)에 따라 간격·체력·구성·동시 출현 수가 변한다.
--   night        : 밤 길이(새벽 시각, 초) = base + per_wave_day × (실효 일차-1), 상한 max, 그 위에 난이도 night_bonus 를 더한다
--                  (1배속 기준 약 35~50초 — 일차 · 난이도가 오를수록 길어진다). 스폰 창 = 밤 길이 × spawn_share
--   interval_*   : 일반 스폰 간격(초) — 시작 · 일차마다 감소 · 최저 (웨이브 단계의 interval 배율을 곱한다)
--   group_every_days : 이 실효 일차마다 한 번에 나오는 수 +1
--   phases       : 파도형 웨이브 4단 — 스폰 창의 from 비율부터 그 단계. interval = 스폰 간격 배율, mix = 그 단계 구성 가중치 배율,
--                  pack = 단계가 시작될 때 포탈에서 한꺼번에 나오는 돌격 무리(count + per_day × (실효 일차-1) 마리, types 중에서).
--                  선봉 → 고속 · 원거리 혼합 러시 → 중장갑 압박 → 새벽 직전 총공세 (밤 화면 새벽 막대의 눈금 = 2~4단 시작)
--   variance     : 일반 몬스터의 이동속도 · 체력 편차 ±(base + per_wave_day × (실효 일차-1)) (상한 max, 난이도 variance_mult 배)
--   boss / midboss : 월말(10·20·30…일) 대보스 · 월 중순(5·15·25…일) 중간 보스 — 밤 at 초에 등장 (난이도 boss · midboss 규칙이 덮어쓴다)
--   threat       : 날마다 강해지는 마물 (systems/WaveCrowd.threat — 첫날부터 매 밤 오른다): 체력 x (1 + hp_growth × (실효 일차-1)) ·
--                  방벽 피해 x (1 + damage_growth × (실효 일차-1)) · 이동속도 x (1 + min(speed_max, speed_growth × (실효 일차-1))),
--                  그 위에 아래 late 를 곱한다. 화면 "위협도 N%" = 체력 배율 × 100 (밤 시작 알림 · 새벽 막대 · 몬스터 툴팁),
--                  visual_full = 이 실효 일차에서 위협 연출(몸집 · 붉은 색조 · 발밑 붉은 기운)이 가득 찬다 (보스는 몸집 그대로)
--   late         : 중후반 위협 — 실효 일차 late.from 이후 n 일마다 체력 x (1 + late.hp × n) · 방벽 피해 x (1 + late.damage × n).
--                  체력 배율은 그 밤의 모든 몬스터(우두머리 포함 — hp_growth · 계절처럼)가 함께 받고,
--                  방벽 피해 배율은 일반 몬스터(돌격 무리·소환 포함)만 받는다 — 우두머리의 피해는 escalation 의 달별 배율만.
--                  초반은 그대로, 중후반에 새는 몬스터가 더 아프다 (밤 방어선 돌파가 패배의 주원인이 되도록)
--   escalation   : 달이 지날수록 보스·중간 보스 능력치와 기믹 강도 상승 — 강도 = 1 + per_month × (달-1) (상한 max),
--                  체력 x (1 + hp_per_month × (달-1)) — 그 밤의 체력 배율 위에 곱한다, 방벽 피해 x (1 + damage_per_month × (달-1))
--   midboss.reward : 중간 보스 처치 확정 보상 — 연마석 stones · 골드 gold + gold_per_month × (달-1) (systems/Drops)
--   crowd_cap    : 하룻밤 몬스터 수 상한 (프레임 · 레인 시인성, systems/WaveCrowd). 일반 스폰 + 돌격 무리의 계획 물량이 per_night 를
--                  넘으면 넘는 비율 r 만큼 마릿수를 1/r 로 줄이고, 정예 가중치 x(1 + elite_weight × (r - 1)) · 개별 체력 배율로
--                  그 밤의 총 체력을 메운다 (hp_share = 메우는 몫 — 적고 단단한 몬스터가 연쇄·범위 무기에 덜 맞는 만큼 1 보다 작게,
--                  밸런스 시뮬로 예전 승률에 맞춘 값). total = 우두머리·소환(해골·졸개)까지 합친 그 밤 레인 몬스터 상한 (소환을 막는다).

return {
    -- 속성 저항 개체 비중 (systems/MonsterResist — 저항 종류 · 비율은 data/enemies.lua 의 resist): 1 ~ early_days 일은 early_share,
    -- 그 뒤 max(ramp_min, 계약 일수 × ramp_share) 일까지 full_share 로 오른다 (무한 모드 = full_share). 종류마다 누적 몫으로 고르게
    -- 정한다 (난수 없음, first = 첫 몫). kinds = 제보 · 툴팁에 쓰는 속성 순서
    resist = { early_days = 10, early_share = 0.15, full_share = 0.75, ramp_min = 25, ramp_share = 0.5, first = 0.5,
        kinds = { "fire", "lightning", "frost", "physical" } },
    first_delay = 0.8,
    night = { base = 35, per_wave_day = 0.5, max = 47 },
    spawn_share = 0.8,
    interval_start = 1.5,
    interval_decay = 0.055,
    interval_min = 0.36,
    -- 10일(1개월)마다 몬스터 체력 +monthly_hp (기존 대비 — 1~10일 x1 · 11~20일 x1.3 · 21~30일 x1.6 …, 2026-12-03 사람이 정한 값).
    --   밤 레인의 모든 몬스터(우두머리 포함) — 위 성장 · 일차 체력 곡선 위에 곱한다 (WorkshopCalendar.night_modifiers 의 month_hp)
    monthly_hp = 0.3,
    hp_growth = 0.23,           -- 실효 일차마다 체력 배율 + (0.21 → 0.23: 마물 체력 비율 상향 — 0.26 은 다른 하향과 겹쳐 승률 0%)
    threat = { damage_growth = 0.012, speed_growth = 0.004, speed_max = 0.12, visual_full = 25 },
    late = { from = 5, hp = 0.04, damage = 0.04 },
    group_every_days = 6,
    phases = {
        { id = "vanguard", from = 0, interval = 1.5 },
        { id = "rush", from = 0.25, interval = 1.25,
            mix = { goblin = 1.6, shadow_assassin = 2.0, mid_rusher = 2.6, mid_artillery = 2.2 },
            pack = { count = 1, per_day = 0.25, types = { "goblin", "slime", "mid_rusher" } } },
        { id = "siege", from = 0.5, interval = 1.35,
            mix = { ogre = 1.8, shield_bearer = 2.0, mid_tank = 2.6, mid_artillery = 1.3 },
            pack = { count = 1, per_day = 0.35, types = { "goblin", "ogre", "shield_bearer", "mid_tank" } } },
        { id = "assault", from = 0.78, interval = 1.05,
            mix = { shadow_assassin = 1.4, mid_rusher = 1.6, mid_tank = 1.4, mid_artillery = 1.4 },
            pack = { count = 2, per_day = 0.45, types = { "ogre", "shield_bearer", "shadow_assassin", "mid_rusher", "mid_tank" } } },
    },
    variance = { base = 0.04, per_wave_day = 0.005, max = 0.18 },
    pack_spacing = 26,          -- 돌격 무리 안 몬스터 사이 가로 간격(px, 반경 배율 아님)
    crowd_cap = { per_night = 100, total = 130, elite_weight = 0.3, hp_share = 0.6 },

    boss = { every = 10, offset = 0, at = 9, hp_mult = 1 },
    midboss = { every = 10, offset = 5, at = 11, hp_mult = 1, reward = { stones = 1, gold = 40, gold_per_month = 12 } },
    boss_cycle = { "gatekeeper_golem", "greed_raider", "abyss_necromancer", "rift_lord" },
    -- 분기 군주 (패치 G): every 일마다(30 · 60 · 90 · 120 …) 그날 월말 대보스 자리에 lord_cycle 차례로 — 체력 x hp_mult · 방벽 피해 x damage_mult
    -- (그 달 우두머리 배율 위에, data/enemies.lua 의 lord_patterns). '스승의 흔적' 30 · 60일차는 포탈 결투라 레인에 나오지 않는다
    lord = { every = 30, hp_mult = 1.0, damage_mult = 1.0 },
    lord_cycle = { "thorn_queen", "forge_colossus", "harvester", "abyss_king" },
    midboss_cycle = { "mid_vanguard", "mid_raider", "mid_hexer", "mid_stalker" },
    escalation = { per_month = 0.1, max = 2.2, hp_per_month = 0.08, damage_per_month = 0.08 },
}

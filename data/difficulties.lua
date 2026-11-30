-- data/difficulties.lua
-- 난이도 = 길드 계약서 5장 (states/DifficultyState · ui/ContractCards). order 순서대로 rows 의 줄마다 그 수만큼 (지금은 한 줄 5열).
-- 계약 기간이 길어질수록 운영 압박(결계 유지비 · 자원 소모 · 과부하 마모)과 계절 변화가 함께 커진다. 1개월 = 10일 (data/calendar.lua).
--   days          : 계약 일수 — 30 = 3개월 · 60 = 6개월 · 120 = 1년(사계절)
--   pace          : 밤 웨이브가 강해지는 속도 (실효 일차 = 1 + (일차 - 1) × pace, systems/WaveSpawner) — 긴 계약일수록 완만하다
--   tribute_mult  : 결계 유지비 배율 (data/balance.lua 의 tribute.amounts 월별 금액 ×)
--   supply_mult   : UV 배터리·정화수 소모 배율 (data/balance.lua 의 supplies 기본 소모량 ×)
--   seasons       : true 면 30일마다 봄 → 여름 → 가을 → 겨울 (data/calendar.lua 의 seasons 효과 × season_scale)
--   quest_tier    : 길드 의뢰 목표·납품 조건 단계 (data/quests.lua 의 표에서 몇 번째 값을 쓸지)
--   overclock.rate_mult · gold_mult : 과부하 중 연사 · 처치 골드 배율 (견습은 마모 가속이 없는 대신 x1.4 로 순하다)
--   overclock.overheat_chance : 과부하 과열 위험도 — 마모 가속 x(1 + 값 × 22.2, 상한 3.6) (data/durability.lua · systems/Wear,
--                               0 = 가속 없음, 여름에는 data/calendar.lua 가산)
--   unlock_after  : 이 난이도 중 하나를 클리어하면 해금 (systems/Progress)
--   veiled        : 해금 전에는 그을린 양피지 '???' 봉인 카드로 보이고(누르면 해금 조건 안내), 해금되면 제 모습으로 열린다
--   campaign      : 진엔딩 캠페인 규칙 표 이름 (data/<campaign>.lua — 5단계 스승의 흔적 = data/master_trace.lua, systems/MasterTrace)
--   interference  : true 면 사계절 대신 달마다 포탈 균열 간섭이 단계적으로 커진다 (data/master_trace.lua 의 interference)
--   hp_ramp       : 30일차(data/combat.lua 의 day_hp_ramp.pivot)에 닿는 마물 체력 추가 배율 — 8일차부터 부드럽게 오른다 (systems/DayHpRamp).
--                   패치 E 에서 이 곡선 · 몬스터 버프 스킬 · 보급품 값 2배를 넣으며 pace 를 다시 맞췄다
--                   (견습 0.52 → 0.44 · 브로커 0.41 → 0.335 · 베테랑 0.205 → 0.20 · 악몽 0.2425 → 0.235 · 스승의 흔적 0.335 → 0.24 + 초기 400 → 600 G),
--                   용광로 비용 곡선 · +1 95% 뒤 브로커 0.335 → 0.3325 · 스승의 흔적 0.24 → 0.25
--   night         : 밤 레인 압박 (systems/WaveSpawner) — bonus = 밤 길이에 더하는 초(data/waves.lua 의 night 위에) ·
--                   mid_mix = 중간급 3역할 가중치 배율 · variance = 일반 몬스터 이동속도 · 체력 편차 배율
-- 이름·요약·브리핑 문구는 data/locales/<언어>/game.lua 의 difficulty.<id>. 로직 없음.

return {
    order = { "apprentice", "broker", "veteran", "abyss", "master_trace" },
    rows = { 5 },               -- 계약서 카드 줄 구성 (한 줄에 5장 — 세로 열 5개로 나란히 비교)
    default = "apprentice",
    first_run = "apprentice",   -- 처음 플레이(튜토리얼 직행)는 이 난이도
    modes = {
        apprentice = {
            tier_color = "good", days = 30, start_gold = 400, max_hp = 100, forge_bonus = 0.10, tribute_mult = 0.75,
            rp_mult = 1.0, pace = 0.20, supply_mult = 1.0, quest_tier = 1, hp_ramp = 1.0,
            night = { bonus = 1, mid_mix = 1.0, variance = 0.8 },
            customer = { honest_chance = 0.7, overclaim_chance = 0.5, flaw_chance = 0.35 },
            overclock = { rate_mult = 1.4, gold_mult = 1.4, overheat_chance = 0 },     -- 마모 가속 없는 대신 순한 과부하
        },
        broker = {
            tier_color = "accent", days = 60, start_gold = 400, max_hp = 100, forge_bonus = 0, tribute_mult = 0.9,
            rp_mult = 1.5, pace = 0.23, supply_mult = 1.0, quest_tier = 2, hp_ramp = 1.1,      -- 30일 첫 분기 군주가 벽이라 1.35 → 1.1
            night = { bonus = 1, mid_mix = 1.0, variance = 1.0 },
            customer = { honest_chance = 0.45, overclaim_chance = 0.8, flaw_chance = 0.4 },
            overclock = { rate_mult = 1.8, gold_mult = 2, overheat_chance = 0.035 },
        },
        veteran = {
            tier_color = "overclock", days = 120, start_gold = 350, max_hp = 100, forge_bonus = 0, tribute_mult = 0.6,
            rp_mult = 2.0, pace = 0.175, supply_mult = 1.1, quest_tier = 3, seasons = true, season_scale = 1.0, hp_ramp = 1.7,
            wear_destroys = true,      -- 내구도 0% = 부서져 사라진다 (쉬움 · 보통은 마모된 채 남는다)
            night = { bonus = 2, mid_mix = 1.3, variance = 1.3 },
            customer = { honest_chance = 0.42, overclaim_chance = 0.82, flaw_chance = 0.45 },
            overclock = { rate_mult = 1.8, gold_mult = 2, overheat_chance = 0.06 },
        },
        abyss = {
            tier_color = "danger", unlock_after = { "apprentice", "broker", "veteran" }, days = 120, start_gold = 600, max_hp = 100, forge_bonus = 0,
            tribute_mult = 0.5, rp_mult = 3.0, pace = 0.185, supply_mult = 1.2, quest_tier = 4, seasons = true, season_scale = 1.35,
            hp_ramp = 1.7, wear_destroys = true,
            night = { bonus = 3, mid_mix = 1.4, variance = 1.3 },
            customer = { honest_chance = 0.35, overclaim_chance = 0.85, flaw_chance = 0.6, flaw_weights = { crack = 1, curse = 3 },
                legendary_mult = 2.5, cursed_proto_mult = 3 },
            overclock = { rate_mult = 1.8, gold_mult = 2.5, overheat_chance = 0.09 },
            boss = { at = 7, hp_mult = 1.3 },
        },
        -- 5단계 진엔딩 캠페인 '스승의 흔적': 악몽을 클리어하면 영구 해금. 60일 · 악몽 수준의 자원 소모·유지비·마모 압박,
        -- 사계절 대신 달마다 포탈 균열 간섭. 은빛 인장 → 스승의 수기 6편, 봉인 공명 슬롯 4칸, 마지막 밤 최종 보스 (data/master_trace.lua)
        master_trace = {
            tier_color = "uv", veiled = true, campaign = "master_trace", unlock_after = { "abyss" }, days = 60, start_gold = 800,
            max_hp = 100, forge_bonus = 0, tribute_mult = 0.45, rp_mult = 3.0, pace = 0.12, supply_mult = 1.1, quest_tier = 3,
            interference = true, hp_ramp = 1.5, wear_destroys = true,
            night = { bonus = 2, mid_mix = 1.4, variance = 1.3 },
            customer = { honest_chance = 0.38, overclaim_chance = 0.85, flaw_chance = 0.5, flaw_weights = { crack = 1, curse = 2 },
                legendary_mult = 1.8 },
            overclock = { rate_mult = 1.8, gold_mult = 2.5, overheat_chance = 0.09 },
        },
    },
}

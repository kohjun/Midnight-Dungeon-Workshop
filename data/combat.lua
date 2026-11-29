-- data/combat.lua
-- 야간 전투 공통 규칙: 밤 길이, 피해 규칙(감전·연사 경감·면역), 치명타, 넉백, 투사체, 과부하. 로직 없음.
-- 몬스터·보스·중간 보스 스펙과 고유 패턴 수치는 data/enemies.lua, 웨이브·보스 일정은 data/waves.lua.
-- 몬스터 이름은 data/locales/<언어>/items.lua 의 monsters.<id>.

return {
    night = {
        duration = 35,              -- 초. 밤이 시작되기 전 기본 새벽 시각 — 실제 밤 길이는 data/waves.lua 의 night(35~50초, 실효 일차 · 난이도
                                    -- 보너스)를 systems/WaveSpawner 가 정한다. 그때 웨이브가 다 끝나 있어야(스폰·보스 출현 끝 + 살아 있는 몬스터 0) 밤이 끝난다
        overtime_max = 40,          -- 새벽이 지나도 몬스터가 남으면 소탕 시간. 이 초를 넘기면(안전장치) 남은 몬스터는 달아난다
    },

    -- 피해 규칙 (systems/DamageRules)
    damage = {
        elemental = { "fire", "lightning", "frost" },     -- 원소 면역에 막히는 피해 종류 (나머지는 물리)
        shock_bonus = 0.2,          -- 감전된 적이 받는 피해 +20% (x 몬스터 shock_vulnerability)
        immune_mult = 0,            -- 면역 피해 배율
    },

    -- 화상 중첩·폭발·낙뢰 연출 반경 등 전투 보조 수치
    area = {
        max_burn_stacks = 9,
    },

    -- 치명타: 무기의 직접 타격마다 chance 확률로 피해 x mult ("combat" 난수 스트림)
    crit = { chance = 0.06, mult = 1.8 },

    -- 넉백 (유물 효과 "knockback", 중량 물리 무기): 포탈 쪽(오른쪽)으로 밀어낸다. 정예·보스는 저항해 무한 경직을 막는다
    -- (몬스터 스펙의 knockback_resist 가 있으면 그 값 — 철갑 선봉장 0.95 등)
    knockback = { elite_resist = 0.5, boss_resist = 0.85 },

    -- 방벽에 닿은 마물 (systems/WallSiege): 일반 · 정예 · 중간급은 방벽에 붙어 버티며 interval 초마다 방벽을 친다 — 첫 타는 방벽 피해
    -- 전부, 그 뒤는 damage_share 만큼 — 처치되거나 release px 넘게 밀려날 때까지 (주인공이 되돌아와 친다). 우두머리는 부딪히며 사라진다
    siege = { interval = 2.0, damage_share = 0.5, release = 6 },

    -- 밤 사거리 (systems/CombatRange): 방벽 충돌선(LAYOUT.night.wall 오른쪽 x 570)에서 포탈 아치 중심(LAYOUT.night.portal.x 1170)까지의
    -- 거리 중 base 몫 안으로 들어온 몬스터만 진열장 무기 · 주인공이 노린다 (0.5 = 레인 가운데 — 포탈에서 나오자마자 쏘지 않고, 레인을
    -- 절반 건너온 뒤에 교전이 시작된다). [공방 개조] '조준 증폭' 노드의 range_bonus 를 더하고 max(포탈 바로 앞)에서 멈춘다.
    -- 넉백도 이 선 너머로는 밀지 않는다 (사거리 밖으로 밀어내 교착되지 않게)
    range = { base = 0.5, max = 0.98 },

    -- 일차 체력 곡선 (패치 E — systems/DayHpRamp): 기존 체력 계산 위에 곱한다. 1 ~ start 일 = 1.00, start ~ pivot 일 =
    -- 1 + (목표 - 1) × p ^ curve (p = 진행 몫 — 계약별 목표는 data/difficulties.lua 의 hp_ramp), pivot 일 뒤 = 추가 배율이
    -- tail 몫으로 tail_days 에 걸쳐 완충된다 (기존 성장이 이어받아 전체 체력은 계속 오른다). enabled = false 면 곡선 없음
    day_hp_ramp = { enabled = true, start = 7, pivot = 30, curve = 1.6, tail = 0, tail_days = 24 },

    projectiles = {
        bullet_speed = 900,         -- px/s (유도탄 — 화염·물리·저주 딜러 무기)
        beam_life = 0.14,           -- 레이저 잔상(초)
        beam_width = 4,
    },

    -- 과부하 레버: 연사 x rate_mult · 처치 골드 x gold_mult. 켜 둔 동안 진열장 유물의 내구도 마모가
    -- 과열 위험 계수(overheat_chance, 난이도가 덮어쓴다)에 비례해 빨라진다 (data/durability.lua · systems/Wear)
    overclock = {
        rate_mult = 2.5,
        gold_mult = 2,
        overheat_chance = 0.08,
    },

    hit_flash = 0.1,                -- 피격 시 흰색 점멸(초)
}

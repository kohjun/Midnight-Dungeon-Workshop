-- data/weapon_evolution.lua
-- 무기 전용 1 ~ 5성 흡수 진화 (systems/WeaponEvolution · 효과 systems/effects/EvolutionEffects · 밤 액티브 스킬 systems/WeaponSkills ·
-- 3성 분기 창 ui/EvolutionBranchModal, 문구 data/locales/<언어>/market.lua). 유물 · 방어구는 진화하지 않는다. 로직 없음.
--   흡수: 작업대 · 임시 거치대의 무기를 이미 가진 같은 무기(또는 같은 계열 = archetype 의 다른 무기) 위에 끌어 놓으면 재료가 사라지고
--         기준 무기의 게이지가 찬다 — 기준 무기의 +강화 · 각성 특성 · 내구도는 그대로.
--   need[s]   : s 성 → s + 1 성에 필요한 추가 게이지 (온전한 1성 동일 무기 = 100pt — 본체 포함 3 / 9 / 36 / 180 개급)
--   unit[s]   : 재료가 s 성 온전한 동일 무기일 때 충전량 (= 100 × value_mult[s])
--   crack_ratio · kin_ratio : 균열 재료 · 같은 계열 다른 무기의 몫 (곱한 뒤 올림 — 균열 동계열 1성 = 12pt). 위조(forged)는 흡수 불가
--   catalysts : 진화 촉매 충전량 (포탈 결투 A / S 등급 · 고위 의뢰 보상 · 경매 매물 — 작업대의 내 무기에 [촉매])
--   attack_mult[s] : 성급 화력 배율 · value_mult[s] : 성급 기본가 배율 (systems/ItemValuation)
--   성급 규칙: 1성 = 원형 효과 잠금(기본 공격만 — locked_exempt 는 남는다) · 2성 = 원형 효과(속성 특성 · 패시브) 해금 ·
--              3성 = 분기 2택1(branches[계열].focus 단일 집중 / spread 범위 · 유틸) · 4성 = 액티브 스킬(skills[계열] — 쿨타임마다
--              밤 레인에서 자동 시전, 포탈 공명 필살기 위력 x resonance[4]) · 5성 = 궁극: 두 분기 모두 + 스킬 위력 x ultimate.power ·
--              쿨타임 x ultimate.cooldown · 공명 필살기 x resonance[5]
--   late_stars : 후반(from_day 일부터) · 심연 무한 모드 손님 무기가 2성 · 3성 완제품으로 올 확률
--   refund_ratio : +1 이상 강화된 재료를 흡수하면 그 단계까지의 기대 강화 비용(systems/ItemValuation.forge_expectation)의 이 몫을
--                  골드로 돌려준다 — 그 재료의 일반 판매가(기준 가치 × sale_ratio)를 넘지 않는다, +0 재료는 0

return {
    max_star = 5,
    need = { 200, 600, 2700, 14400 },
    unit = { 100, 300, 900, 3600, 18000 },
    crack_ratio = 0.45,
    kin_ratio = 0.25,
    refund_ratio = 0.45,
    catalysts = { mid = 300, high = 900 },
    catalyst_order = { "mid", "high" },
    attack_mult = { 1.8, 1.8, 2.2, 2.8, 3.8 },
    value_mult = { 1, 3, 9, 36, 180 },
    locked_exempt = { blood_price = true },
    unlock_star = 2,            -- 원형 효과(속성 특성 · 패시브)가 열리는 성급

    branch_order = { "focus", "spread" },
    branches = {
        fire = {
            focus = { { type = "evo_hit_bonus", ratio = 0.6, vs = "burning" } },
            spread = { { type = "evo_burn_spread", radius = 80, dps = 4, duration = 2.5 } },
        },
        lightning = {
            focus = { { type = "evo_hit_bonus", ratio = 0.5, vs = "shocked" } },
            spread = { { type = "chance_chain", chance = 0.35, count = 3, range = 160, ratio = 0.5 } },
        },
        curse = {
            focus = { { type = "evo_hit_bonus", ratio = 0.45 } },
            spread = { { type = "splash", ratio = 0.45, radius = 60 } },
        },
        gold = {
            focus = { { type = "evo_hit_bonus", ratio = 0.35 }, { type = "kill_gold_burst", mult = 1.5 } },
            spread = { { type = "splash", ratio = 0.35, radius = 55 }, { type = "knockback", distance = 18 } },
        },
    },

    -- 4성 액티브 스킬 (systems/WeaponSkills — 피해 = 그 무기의 진열장 공격력 × power)
    --   meteor: 마물이 가장 많이 모인 자리에 반경 radius 폭발 + 화상 / storm: 무작위 count 마리에 낙뢰 /
    --   reap: 방벽에 가장 가까운 자리에 반경 radius 베기 + 방벽 heal / midas: 반경 radius 폭발 + 맞힌 마물마다 골드 gold
    skills = {
        fire = { kind = "meteor", cooldown = 10, power = 3.0, radius = 90, burn = 5 },
        lightning = { kind = "storm", cooldown = 8, power = 1.6, count = 5 },
        curse = { kind = "reap", cooldown = 11, power = 2.4, radius = 110, heal = 2 },
        gold = { kind = "midas", cooldown = 12, power = 2.2, radius = 80, gold = 2 },
    },
    ultimate = { power = 1.5, cooldown = 0.75 },
    resonance = { [4] = 1.3, [5] = 1.7 },

    late_stars = { from_day = 30, endless_bonus = 2, chances = { { star = 3, chance = 0.025 }, { star = 2, chance = 0.10 } } },
    colors = {
        star = { 1.00, 0.82, 0.34 }, ultimate = { 0.86, 0.36, 1.00 }, gauge = { 0.95, 0.70, 0.25 },
    },
}

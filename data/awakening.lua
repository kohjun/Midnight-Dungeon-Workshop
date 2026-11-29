-- data/awakening.lua
-- 강화 돌파 각성 (systems/ForgeAwaken · 선택 창 ui/ForgeAwakenModal). 로직 없음, 이름 · 설명 문구는 로케일 awaken.traits.<id>.
--   유물이 강화로 levels(+5 · +8 · +10)에 "처음" 닿으면 그 분류(weapon · armor · relic)의 특성 중 아직 없는 것 offer_count 개를
--   "forge" 난수로 뽑아 3택1 — 고른 특성은 유물에 남는다(item.awakenings · 같은 단계에 다시 닿아도 또 주지 않는다 item.awaken_marks).
--   tier_weights[단계] = 1 · 2 · 3 등급(각성 · 승화 · 신화) 가중치 — +10 은 높은 등급이 잘 나온다. tier_colors = 카드 · 툴팁 색.
--   traits[id] = { category, tier, effects = { 진열장에 있을 때 구독하는 효과(systems/ItemEffects — 원형 효과와 같은 형식) },
--                  hero = { 주인공이 장착했을 때의 스탯 보정 (systems/HeroStats · 포탈 결투) } }
--     hero 키: hp_mult · defense_mult · attack_mult(곱) / crit · move_speed · roll_invuln · guard · counter(더함) /
--              roll_cooldown_mult · strike_mult · skill_cooldown_mult(곱, 작을수록 빠름) · skill_power(Q 스킬 위력 곱) /
--              block_bonus(포탈 방어 경감 +) · thorns(포탈 피격 시 공격력 × 이 배율의 충격파)
--   새 효과 타입은 systems/effects/AwakenEffects.lua.

return {
    levels = { 5, 8, 10 },
    offer_count = 3,
    tier_weights = {
        [5] = { 10, 4, 0 },
        [8] = { 6, 6, 2 },
        [10] = { 2, 6, 8 },
    },
    tier_colors = { { 0.98, 0.80, 0.40 }, { 0.80, 0.52, 1.00 }, { 1.00, 0.36, 0.40 } },
    order = {
        "keen_edge", "gold_burst", "quickening", "cinder_touch", "twin_shot", "storm_touch", "mending_strike", "skill_surge",
        "doom_blast", "soul_pierce",
        "vital_core", "iron_skin", "swift_stride", "bulwark", "keen_eye", "phantom_roll", "thorn_pulse", "hunter_focus",
        "titan_frame", "war_rhythm",
        "resonant_amp", "merchant_glow", "cool_core", "ward_sigil", "swift_resonance", "gilded_aura", "arcane_reserve",
        "heart_resonance",
    },

    traits = {
        -- 무기: 진열장 사격 + 주인공이 들었을 때
        keen_edge = { category = "weapon", tier = 1, effects = { { type = "self_boost", attack_mult = 1.12 } },
            hero = { attack_mult = 1.12 } },
        gold_burst = { category = "weapon", tier = 1, effects = { { type = "kill_gold_burst", mult = 1.25 } } },   -- 골드 효과 하향 1.6 → 1.25
        quickening = { category = "weapon", tier = 1,
            effects = { { type = "awaken_adjacent", rate_mult = 1.1, target = "weapon", label_key = "awaken.labels.quickening" } } },
        cinder_touch = { category = "weapon", tier = 1, effects = { { type = "chance_burn", chance = 0.3, dps = 4, duration = 3 } },
            hero = { attack_mult = 1.05 } },
        twin_shot = { category = "weapon", tier = 2, effects = { { type = "extra_shot", chance = 0.25, ratio = 0.6 } } },
        storm_touch = { category = "weapon", tier = 2,
            effects = { { type = "chance_chain", chance = 0.2, count = 2, range = 120, ratio = 0.5 } } },
        mending_strike = { category = "weapon", tier = 2, effects = { { type = "kill_repair", chance = 0.05, amount = 1 } } },
        skill_surge = { category = "weapon", tier = 2, effects = { { type = "self_boost", attack_mult = 1.05 } },
            hero = { skill_power = 1.3, skill_cooldown_mult = 0.85 } },
        doom_blast = { category = "weapon", tier = 3, effects = { { type = "doom_blast", every = 12, radius = 90, power = 2.5 } } },
        soul_pierce = { category = "weapon", tier = 3, effects = { { type = "self_boost", attack_mult = 1.22, rate_mult = 1.08 } },
            hero = { attack_mult = 1.18 } },

        -- 방어구: 주인공 스탯 (밤 레인 · 포탈 결투)
        vital_core = { category = "armor", tier = 1, hero = { hp_mult = 1.15 } },
        iron_skin = { category = "armor", tier = 1, hero = { defense_mult = 1.2 } },
        swift_stride = { category = "armor", tier = 1, hero = { move_speed = 0.08 } },
        bulwark = { category = "armor", tier = 1, hero = { guard = 0.05, block_bonus = 0.1 } },
        keen_eye = { category = "armor", tier = 2, hero = { crit = 0.06 } },
        phantom_roll = { category = "armor", tier = 2, hero = { roll_invuln = 0.12, roll_cooldown_mult = 0.85, move_speed = 0.03 } },
        thorn_pulse = { category = "armor", tier = 2, hero = { counter = 0.35, thorns = 1.0 } },
        hunter_focus = { category = "armor", tier = 2, hero = { attack_mult = 1.1 } },
        titan_frame = { category = "armor", tier = 3, hero = { hp_mult = 1.25, defense_mult = 1.25, guard = 0.04 } },
        war_rhythm = { category = "armor", tier = 3, hero = { strike_mult = 0.8, attack_mult = 1.08 } },

        -- 유물: 진열장 공명 회로 · 경제
        resonant_amp = { category = "relic", tier = 1,
            effects = { { type = "awaken_adjacent", attack_mult = 1.1, target = "weapon", label_key = "awaken.labels.resonant_amp" } } },
        merchant_glow = { category = "relic", tier = 1, effects = { { type = "self_boost", income_mult = 1.2 } } },     -- 1.5 → 1.2
        cool_core = { category = "relic", tier = 1, effects = { { type = "overheat_guard", mult = 0.8 } } },
        ward_sigil = { category = "relic", tier = 1, effects = { { type = "wall_guard", reduction = 0.04 } } },
        swift_resonance = { category = "relic", tier = 2,
            effects = { { type = "awaken_adjacent", rate_mult = 1.1, target = "weapon", label_key = "awaken.labels.swift_resonance" } } },
        gilded_aura = { category = "relic", tier = 2, effects = { { type = "gold_bonus", gold_mult = 1.08 } } },
        arcane_reserve = { category = "relic", tier = 2, effects = { { type = "morning_supply", amount = 6 } } },
        heart_resonance = { category = "relic", tier = 3,
            effects = { { type = "grid_aura", attack_mult = 1.06, income_mult = 1.08, label_key = "awaken.labels.heart_resonance" } } },
    },
}

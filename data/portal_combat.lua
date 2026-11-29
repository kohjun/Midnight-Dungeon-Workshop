-- data/portal_combat.lua
-- '스승의 흔적' 캠페인의 포탈 원정 — 주인공이 장착 장비만 챙겨 포탈 안으로 돌입하는 2.5D 벨트 스크롤 1:1 보스전 (순수 데이터).
-- 규칙: systems/PortalExpedition(일정 · 진입 · 정산) · PortalCombat(결투장) · PortalHero · PortalSkills · PortalBoss · PortalPatterns ·
-- PortalPhysics, 화면 states/PortalBattleState · ui/PortalArenaView · ui/PortalHudView, 문구 data/locales/<언어>/portal.lua.
--   expeditions : 원정 밤 (그 날 밤은 공방 수성 대신 포탈 결투 — 진열장 · 방벽 · 몬스터 스폰 · 과부하가 모두 꺼진다).
--                 final = true 면 계약의 최종 결전 (돌입 순간의 봉인진 점화 수를 스냅숏 → 격파 시 진엔딩 / 숨은 결말)
--   arena       : 이동 가능한 바닥 = 화면 비율 bounds (portal_arena.png 의 돌바닥) · depth = Y 깊이 타격 허용치(px) ·
--                 squash = 원형 장판의 세로 납작함(2.5D 바닥) · intro = 등장 배너 동안 전투 정지(초)
--   hero        : 이동 speed(px/초, HeroStats.move_speed 배율을 곱한다 · 위아래는 depth_speed 배) · 구르기 · 근접 3타 콤보 ·
--                 (land = 휘두름의 몇 할 지점에서 맞는지) · 원거리 무기(shapes) 단발 · 피해 속성별 포탈 공격 배율 type_mult (진열장 연사·연쇄 무기 보정) · 방어(정면 70%) ·
--                 저스트 가드(누른 지 just_window 초 안에 맞으면 95% + 황금 충격파 반격 + 보스 경직) · 피격 경직 · 방어력 → 피해 감소 ·
--                 장비 마모(%p — 공격 1회 · 스킬 1회 · 피격 1회, 과부하 각성 중 x overdrive)
--   skills      : 스킬 실전 효과 (이름 · 쿨타임 · 위력 power 는 data/hero.lua · data/armors.lua, 쿨타임 감소는 투구)
--   erosion     : 균열 침식 — 일부 보스 공격이 남기는 지속 피해(초당 · 초), 저주 · 상태이상 저항이 줄인다
--   bosses      : hp · 이동 speed · 몸 폭 width · 키 height · 패턴 사이 쉬는 gap(초 범위) · 패턴 목록(가중치 · 예고 시간 · 피해) ·
--                 aegis(2페이즈 보호막: hp 비율 at 이하에서 한 번 — 받는 피해 x(1 - reduction), 파훼 게이지 1 = 그로기) · reward(승리 보상)
--                 탄(bullet)에 reflectable = true 면 저스트 가드로 되받아쳐 보스에게 돌려보낸다 (parry)
--   resonance   : 진열장 공명 필살기 (systems/PortalResonance) — 게이지 full 까지 gain(기본 공격 적중 · 콤보 3타 덤 · 스킬 적중 ·
--                 저스트 가드 · 반사 적중)으로 차오르고, 가득 차면 F(V · HUD 칸)로 발동: freeze 초 암전 · 정지 뒤 공방 5x5 진열장의
--                 작동 중인 무기(공격력 순 max_spirits 개)가 주인공 등 뒤에 영체로 떠올라(rise) spacing 초 간격으로 보스에게 날아간다
--                 (travel). 한 발 피해 = 그 무기 공격력(Item:attack — 등급 · 세척 · 강화) × share, 봉인 공명 슬롯이 점화된 칸 x lit_mult.
--                 진열장에 무기가 없으면 공방 영체 망치 fallback.count 발(주인공 공격력 × fallback.mult). 발마다 아이기스 파훼 게이지 aegis_gauge
--   parry       : 반사 — 되돌아가는 탄 speed 배 · 보스 피해 = 주인공 공격력 × attack_mult + 탄 피해 × bullet_mult · 경직 stagger ·
--                 아이기스 파훼 게이지 aegis_gauge
--   feel        : 저스트 가드 슬로모션(real 초 동안 시간 배속 scale) · 카메라 미세 줌(zoom 배율, in 초에 들어가 out 초에 돌아온다 —
--                 ui/PortalCamera) · 공명 발동 암전
--   style       : 실시간 스타일 등급 (systems/PortalStyle) — 점수가 thresholds 를 넘을 때마다 D → C → B → A → S (max 에서 멈춤).
--                 gain = 기본 타격(콤보 단계마다 combo 덤) · 스킬 · 저스트 가드 · 반사 · 공명 발동 · 공명 적중 / clean = 마지막 피격 뒤
--                 after 초부터 초당 덤 / decay = 마지막으로 피해를 준 뒤 after 초부터 초당 감쇠 / hurt = 피격 시 등급 drop 단계 하락
--                 (최대 HP 의 heavy_ratio 이상이면 heavy 단계) — 그 등급의 바닥 점수로. 결과 = 보스를 쓰러뜨린 순간의 등급,
--                 reward_mult = 그 등급의 승리 보상(골드 · 연마석) 배율

return {
    hp_ramp_share = 0.35,         -- 포탈 결투 보스가 쓰는 일차 체력 곡선 몫 (systems/DayHpRamp.portal — 1 = 레인과 같게, 0.5 면 수문장 x1.6 이 진엔딩을 깎았다)
    expeditions = {
        { day = 30, boss = "warden", kind = "scout" },
        { day = 60, boss = "master", kind = "final", final = true },
    },

    arena = {
        bounds = { x1 = 0.06, x2 = 0.94, y1 = 0.54, y2 = 0.88 },
        depth = 44,
        squash = 0.42,
        hero_start = { x = 0.20, y = 0.74 },
        boss_start = { x = 0.76, y = 0.70 },
        intro = 1.6,
    },

    hero = {
        speed = 255, depth_speed = 0.78, block_speed = 0.4, width = 46, height = 150,
        roll = { distance = 150, time = 0.22 },         -- Space 짧은 회피: 빠르게 짧게 (무적 · 쿨타임은 data/hero.lua 의 base)
        melee = { reach = 120, swing = 0.36, land = 0.4, combo_window = 0.5, combo = { 1.0, 1.1, 1.7 } },
        ranged = { shapes = { orb = true, rod = true, crossbow = true, musket = true, tome = true },
            interval = 0.46, speed = 640, range = 780, mult = 0.95, radius = 12 },
        type_mult = { physical = 1.0, fire = 1.0, frost = 1.5, lightning = 2.4 },
        block = { reduction = 0.7, just_window = 0.22, just_reduction = 0.95, shock_mult = 2.0, shock_range = 250, stagger = 0.6 },
        hitstun = 0.22, mercy = 0.35,
        defense = { per_point = 0.009, cap = 0.45 },
        wear = { swing = 0.25, skill = 0.8, hit = 0.6, overdrive = 2 },
    },

    skills = {
        ember_smash = { kind = "smash", reach = 175, depth = 70, burn = { share = 0.22, time = 4 } },
        chain_surge = { kind = "dash", distance = 270, time = 0.24, depth = 56 },
        frost_cleave = { kind = "nova", radius = 195, slow = { mult = 0.55, time = 3 } },
        crushing_blow = { kind = "smash", reach = 150, depth = 80, stagger = 0.8 },
        blood_brand = { kind = "smash", reach = 135, depth = 56, lifesteal = 0.3 },
        bare_swing = { kind = "smash", reach = 135, depth = 56 },
        brace = { heal = 0.1 },
        guild_bulwark = { steady = true },
        rune_aegis = {},
        rift_shroud = { reduction = 0.5 },
        steady_breath = { heal = 0.12 },
        overdrive = { speed = 1.3, haste = 1.35 },
    },

    erosion = { dps = 4, time = 3 },

    resonance = {
        full = 100,
        gain = { attack = 4, combo = 3, skill = 9, just_guard = 25, reflect = 16 },
        freeze = 0.25, rise = 0.22, spacing = 0.07, travel = 0.3,
        share = 0.7, lit_mult = 1.6, max_spirits = 12, aegis_gauge = 0.06,
        fallback = { count = 3, mult = 1.6 },
    },
    parry = { speed = 1.6, attack_mult = 2.2, bullet_mult = 1.5, stagger = 0.5, aegis_gauge = 0.22 },
    feel = { just_slow = { real = 0.2, scale = 0.22 }, zoom = { scale = 1.07, hold = 0.2, out = 0.35 }, ultimate_dim = 0.55 },
    style = {
        ranks = { "D", "C", "B", "A", "S" },
        thresholds = { 0, 100, 230, 390, 580 }, max = 720,
        gain = { attack = 9, combo = 5, skill = 26, just_guard = 70, reflect = 60, resonance = 80, spirit = 6 },
        clean = { after = 4, per_second = 7 },
        decay = { after = 2.5, per_second = 45 },
        hurt = { drop = 1, heavy = 2, heavy_ratio = 0.15 },
        reward_mult = { D = 1.0, C = 1.0, B = 1.15, A = 1.35, S = 1.6 },
        catalysts = { A = "mid", S = "high" },      -- 보상이 있는 결투(정찰 · 정예)의 A / S 등급 승리 = 진화 촉매 (data/weapon_evolution.lua)
    },

    bosses = {
        warden = {
            sprite = "gatekeeper_golem", shape = "golem", color = { 0.42, 0.34, 0.60 }, tint = { 0.78, 0.66, 1.0 },
            hp = 2600, speed = 72, width = 96, height = 176, gap = { 1.0, 1.7 }, keep = 210,
            patterns = {
                { id = "charge", weight = 3, telegraph = 0.9, half = 40, speed = 900, damage = 36 },
                { id = "slam", weight = 3, telegraph = 0.75, radius = 170, damage = 40, recover = 0.8 },
                { id = "fan", weight = 2, telegraph = 0.5, count = 5, spread = 0.9, speed = 330, damage = 13, radius = 14, reflectable = true },
            },
            reward = { stones = 3, gold = 350, journal = true },
        },
        master = {
            sprite = "boss_master", shape = "master", color = { 0.46, 0.34, 0.66 }, tint = { 1, 1, 1 },
            hp = 8000, speed = 80, width = 104, height = 196, gap = { 0.9, 1.5 }, keep = 230,
            patterns = {
                { id = "wave", weight = 3, telegraph = 1.0, half = 70, speed = 520, damage = 52 },    -- 패치 G: 공격 x0.85 (주인공 장비 경제가 얇아져 HP 300 → 190)
                { id = "leap", weight = 3, track = 1.0, lock = 0.4, radius = 150, damage = 63, recover = 1.3 },
                { id = "eruption", weight = 2, count = 3, interval = 0.6, telegraph = 0.7, radius = 80, damage = 53, erosion = true },
                -- 보랏빛 균열 구체 연사: 주인공을 노린 구체가 interval 초마다 — 막을 수 있고 저스트 가드로 되받아칠 수 있다
                { id = "volley", weight = 2, telegraph = 0.55, count = 3, interval = 0.4, speed = 300, damage = 61, radius = 17,
                    reflectable = true },
            },
            aegis = { at = 0.5, reduction = 0.75, groggy = 4, groggy_mult = 1.5, phase2_gap = 0.75,
                gauge = { overdrive = 0.12, just_guard = 0.34, skill = 0.2 } },
        },
    },
}

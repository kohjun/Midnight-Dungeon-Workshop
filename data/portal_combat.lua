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

return {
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
        roll = { distance = 200, time = 0.32 },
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

    bosses = {
        warden = {
            sprite = "gatekeeper_golem", shape = "golem", color = { 0.42, 0.34, 0.60 }, tint = { 0.78, 0.66, 1.0 },
            hp = 2600, speed = 72, width = 96, height = 176, gap = { 1.0, 1.7 }, keep = 210,
            patterns = {
                { id = "charge", weight = 3, telegraph = 0.9, half = 40, speed = 900, damage = 36 },
                { id = "slam", weight = 3, telegraph = 0.75, radius = 170, damage = 40, recover = 0.8 },
                { id = "fan", weight = 2, telegraph = 0.5, count = 5, spread = 0.9, speed = 330, damage = 13, radius = 14 },
            },
            reward = { stones = 3, gold = 350, journal = true },
        },
        master = {
            sprite = "boss_master", shape = "master", color = { 0.46, 0.34, 0.66 }, tint = { 1, 1, 1 },
            hp = 6500, speed = 80, width = 104, height = 196, gap = { 0.9, 1.5 }, keep = 230,
            patterns = {
                { id = "wave", weight = 3, telegraph = 1.0, half = 70, speed = 520, damage = 38 },
                { id = "leap", weight = 3, track = 1.0, lock = 0.4, radius = 150, damage = 46, recover = 1.3 },
                { id = "eruption", weight = 2, count = 3, interval = 0.6, telegraph = 0.7, radius = 80, damage = 26, erosion = true },
            },
            aegis = { at = 0.5, reduction = 0.75, groggy = 4, groggy_mult = 1.5, phase2_gap = 0.75,
                gauge = { overdrive = 0.12, just_guard = 0.34, skill = 0.2 } },
        },
    },
}

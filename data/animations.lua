-- data/animations.lua
-- 절차적 애니메이션 수치 (추가 그림 없이 원화 한 장을 움직인다). 로직 없음.
--   presets : ui/MeshDeformer 의 4x6 격자 메시 변형 (좌표는 그림 긴 변 = 1 단위)
--   gaits   : ui/EntityMotion 의 밤 몬스터 보행 사이클 (px 는 몬스터 반경 배율)
--   wall    : 방벽 공격 예비 동작 → 돌진 → 타격 스쿼시 → 복귀 / hit : 피격 흰 점멸 + 넉백 스프링
--   ambient : ui/AmbientEffects 의 주인장 반응 · 유물 튀어 오름 · 진열장 부유 · 포탈 소용돌이 · 금빛 먼지

return {
    mesh = { cols = 4, rows = 6 },

    presets = {
        -- 발바닥 고정, 가슴·어깨가 부풀고 고개가 살짝 끄덕인다
        breathe = { speed = 1.7, swell = 0.05, rise = 0.02, chest = 0.42, chest_width = 0.2, nod = 0.035 },
        -- breathe 를 가볍게 (손님 카운터의 모험가 초상 — 얼굴·어깨만 보이므로 움직임을 줄인다)
        breathe_soft = { speed = 1.35, swell = 0.022, rise = 0.01, chest = 0.6, chest_width = 0.25, nod = 0.016 },
        -- 바닥 고정, 아래에서 위로 시차를 두고 출렁이며 찌그러졌다 복원
        jelly = { speed = 3.4, sway = 0.07, squash = 0.1, lag = 1.8 },
        -- 바닥 고정 없이 8자로 부유, 아래쪽 옷자락이 바람에 물결친다
        float_cape = { speed = 1.15, drift_x = 0.035, drift_y = 0.03, cape_from = 0.45, cape = 0.075, wave = 3.4 },
        -- 육중한 석조 몸체의 미세한 기계 진동 + 룬 명멸 (가산 혼합 한 겹)
        heavy_mech = { speed = 11, jitter = 0.006, settle = 0.012, glow_speed = 2.3, glow = 0.42, glow_color = { 1.0, 0.3, 0.75 } },
    },

    -- 원화 id → 메시 변형 프리셋
    monsters = {
        goblin = "breathe", ogre = "breathe", shield_bearer = "breathe", greed_raider = "breathe", skeleton = "breathe",
        slime = "jelly",
        abyss_necromancer = "float_cape", rift_lord = "float_cape", shadow_assassin = "float_cape",
        gatekeeper_golem = "heavy_mech",
        mid_rusher = "breathe", mid_tank = "breathe", mid_artillery = "float_cape",
    },
    shopkeeper = "breathe",
    adventurer = "breathe_soft",       -- 손님 카운터 모험가 초상 (ui/AdventurerPortrait)

    -- 보행 사이클 (ui/MotionGait): 걸음은 시계가 아니라 실제로 방벽 쪽으로 움직인 거리로 진행한다 — 둔화 · 경직 · 멈춰 선 포격술사 ·
    -- 방벽에 붙은 마물은 다리도 멈춘다(미끄러지듯 제자리걸음 없음). stride = 한 걸음 거리(반경 배율), 속도 몫(지금 속도 / 스펙 속도)이
    -- 기울기 · 튀어 오름을 키운다(부드럽게 따라간다 — follow 초).
    --   light  : 통통 튀는 보폭 — hop(반경 배율, 매끄러운 1-cos 곡선) · lean 전방 기울기 · contact 발 디딤 스쿼시
    --   heavy  : 한 걸음마다 들어 올렸다 내려앉는 스쿼시(lift · squash) · 발밑 먼지(dust 개)
    --   charge : 몸을 깊이 숙인 돌진(lean) · 내디딜 때 앞으로 늘어남(stretch) · 낮은 튀어 오름 · 옅은 먼지
    --   float  : 걷지 않는다 — 느린 위아래 부유(bob · speed), 메시(float_cape)가 옷자락을 흔든다
    gaits = {
        light = { stride = 1.25, hop = 0.30, lean = 0.13, contact = 0.08, follow = 0.12 },
        heavy = { stride = 1.7, lift = 0.15, squash = 0.12, lean = 0.05, dust = 7, follow = 0.2 },
        charge = { stride = 2.1, hop = 0.12, lean = 0.28, stretch = 0.12, dust = 3, follow = 0.08 },
        float = { bob = 0.06, speed = 2.2, lean = 0.06, follow = 0.25 },
    },
    monster_gaits = {
        goblin = "light", shadow_assassin = "float", slime = "light", skeleton = "light",
        ogre = "heavy", shield_bearer = "heavy", gatekeeper_golem = "heavy", greed_raider = "charge",
        abyss_necromancer = "float", rift_lord = "float",
        mid_rusher = "charge", mid_tank = "heavy", mid_artillery = "float",
    },
    -- 처치 (ui/EntityMotion 의 사망 잔상): time 초 동안 맞은 반대쪽으로 꺾이며(tilt) 주저앉고(sink · squash) 흐려진다,
    -- 시작할 때 몸 색 잉크 조각(shards 개)이 흩어진다
    death = { time = 0.42, tilt = 0.85, sink = 0.35, squash = 0.3, shards = 10 },

    -- 밤 전투 레인의 주인공 (ui/LaneHero) — 전투 규칙과 무관한 연출. 시간은 초, 거리는 px
    --   breathe : 대기 호흡 (세로 배율 ±amount)  ·  aura : 망치 끝·건틀릿 속성 오라 (radius = 키 배율)
    --   cast    : 진열장 유물이 쏠 때의 동조 투사 — cooldown_min ~ max 마다 공격 포즈(pose_time) + 마력 파동(wave_time 동안 wave_reach 까지)
    --   flash   : 유물이 쏠 때마다 스치는 황금 마력 섬광이 사라지는 시간
    --   melee   : 방벽 앞 range 안의 마물이 맞으면 근접 망치 내려찍기 — 공격 포즈 · 내려찍는 호(arc_time · arc_radius = 반지름 배율)
    --   block   : 방벽이 맞으면 방어 포즈(pose_time) · 뒤로 밀림(recoil) · 황금 룬 방패 파동(shield_time · shield_radius)
    hero = {
        breathe = { speed = 1.7, amount = 0.014 },
        aura = { radius = 0.24, alpha = 0.6, pulse = 2.6, front = 0.75, back = 0.16, back_radius = 0.62 },
        cast = { cooldown_min = 0.25, cooldown_max = 0.35, pose_time = 0.2, lunge = 5, wave_time = 0.45, wave_reach = 150 },
        flash = 0.14,
        melee = { range = 95, cooldown = 0.32, pose_time = 0.26, lunge = 12, arc_time = 0.3, arc_radius = 1.5 },
        block = { pose_time = 0.5, recoil = 7, shield_time = 0.6, shield_radius = 62 },
        run = { tempo = 11, hop = 0.045, squash = 0.03 },          -- 돌길을 달릴 때 (키 배율 튀어 오름 · 숨 스쿼시)
        walk = { tempo = 6, hop = 0.022, squash = 0.018 },         -- 문을 나서거나 포탈 쪽으로 천천히 전진할 때
        -- 몸놀림 (ui/LaneHeroMotion): 걸음은 움직인 거리로(stride px — 키 배율), 보이는 위치는 스프링으로 따라가 출발 · 멈춤이 부드럽다
        -- (follow — 클수록 빠르다), 돌아설 때 잠깐 옆으로 오므라든다(turn 초 · pinch). 달리기 기울기 lean(라디안, 속도 비례).
        -- 공격 3단계: windup(타격 직전 이 초 동안 몸을 뒤로 젖히며 망치를 당긴다 — pull px · back 라디안 · crouch) →
        -- strike(내려찍는 순간 앞으로 급가속 lunge px · forward 라디안 · stretch, strike 초) → recover(recover 초 동안 탄성 복귀 —
        -- bounce 만큼 한 번 지나쳤다 돌아온다). 타격마다 미세 히트스톱(data/attacks.lua 의 hitstop.hero)
        motion = { stride = 0.42, follow = 16, turn = 0.12, pinch = 0.18, lean = 0.1,
            windup = 0.16, pull = 10, back = 0.14, crouch = 0.05,
            strike = 0.07, lunge = 16, forward = 0.16, stretch = 0.08, recover = 0.22, bounce = 0.25 },
        default_color = { 1.0, 0.84, 0.36 },
        gold = { 1.0, 0.86, 0.42 },
    },

    wall = {
        windup = 0.18,          -- 몸을 뒤로 젖히며 붉은 기운을 모은다
        lunge = 0.08,           -- 방벽 쪽으로 돌진
        lean_back = 0.55,       -- 뒤로 젖히는 거리 (반경 배율)
        lean_angle = 0.22,
        overshoot = 0.35,       -- 방벽에 파고드는 거리 (반경 배율)
        impact = 0.08,          -- 타격 스쿼시
        recover = 0.24,         -- 원위치로 물러나며 사라진다
        glow = { 1.0, 0.18, 0.12 },
    },
    hit = {
        flash = 0.06,           -- 흰 점멸
        impulse = 260,          -- 넉백 초기 속도 (px/s)
        stiffness = 320,        -- 스프링 복원
        damping = 18,
        tilt = 0.0009,          -- 밀리는 속도(px/s) 1 당 뒤로 젖혀지는 각도 (최대 0.35 라디안)
    },

    -- 무기 흡수 진화: 재료가 기준 무기로 빨려 들어간다 (ui/AbsorbSelect · ui/AbsorbFx). 재료가 닿는 순간 실제로 흡수된다
    absorb = {
        pull = 0.55,            -- 재료 하나가 빨려 드는 시간(초)
        stagger = 0.12,         -- 재료 사이 출발 간격(초) — 많으면 spread 안에 들도록 좁힌다
        spread = 1.0,           -- 첫 재료와 마지막 재료의 출발 차이 상한(초)
        settle = 0.3,           -- 마지막 재료가 닿은 뒤 입력을 푸는 시간(초)
        lift = 0.2,             -- 앞부분 이만큼은 제자리에서 떨며 부푼다 (pull 에 대한 몫)
        swirl = 46,             -- 나선으로 휘는 폭(px)
        spin = 5.5,             -- 도는 각도(라디안)
        shrink = 0.14,          -- 닿을 때의 크기 배율
        stretch = 0.7,          -- 기준 쪽으로 늘어나는 몫
        trail = 9,              -- 꼬리 알갱이 수
        vortex = 64,            -- 기준 무기 둘레 소용돌이 반지름(px)
    },

    ambient = {
        portrait = { nod = 0.14, lean = 0.1, bounce = 7, recoil = 6, decay = 5 },
        hop = { height = 16, time = 0.42 },             -- 세척·강화 성공 시 유물이 튀어 오른다
        levitate = { height = 3.2, speed = 1.7, phase = 0.7 },
        charge = { from = 0.85, scale = 0.1, glow = 0.45 },   -- 공격 쿨타임이 이만큼 차면 에너지를 모은다
        portal = { rings = 4, spin = 0.9, embers_per_second = 22 },
        motes = { count = 46, speed = 9, size = 1.6, alpha = 0.3, color = { 1.0, 0.82, 0.45 } },
    },
}

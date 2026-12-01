-- data/idle_anim.lua
-- 가만히 서 있을 때의 생동감 (주인공 · 몬스터 · 엘리나 · 손님 4종 — 그림 규격 _research/idle_anim_spec.md). 로직 없음.
--   ① 대기 격자 시트 (sheets — 재생 systems/SheetAnimPlayer · 그리기 ui/SheetAtlas, 초상은 ui/PortraitAnim · 밤 레인은 ui/SheetBodies):
--      data/battle_anim.lua 의 dir(assets/anim) 아래 file 이 있으면 그 시트를 돌린다. 시트마다 kind 의 값(kinds) 위에 바뀐 값만 적는다
--      — cols · rows · frame_count · fps · anchor · scale (뜻은 data/battle_anim.lua 와 같다). frame_w · frame_h = false 는
--      "칸 크기 자유"(256 · 192 · 320 어느 것이든 격자만 맞으면 된다), baseline = false 는 anchor.y x 칸 높이.
--      주인공 · 몬스터 = 발바닥 가운데(anchor.y 0.9375), 엘리나 · 손님 = 칸 바닥 가운데(anchor.y 1 — 카운터 경계선에 고정).
--   ② 시트가 없을 때: 정지 원화에 부분 흔들림 셰이더(sway — ui/IdleSwayShader · shaders/idle_sway.glsl) + 눈 깜빡임 덧그림(blink).
--      그림 전체를 늘였다 줄이지 않는다 — 머리카락 · 망토 · 옷자락만 흔든다.
--      masks_dir/<원화 이름>_mask.png (흰색 = 흔들 곳 · 검정 = 고정) 이 있으면 그 마스크, 없으면 기본 보호 규칙(sway.kinds):
--        face = 고정할 얼굴 중심(그림 또는 초상 영역 안 0~1) · face_r = 그 반지름 · edge = 가로로 이 거리부터 가장자리로 갈수록 흔들림 ·
--        top = 위에서 이 높이까지 흔들림 · ground = { 여기부터 줄어 · 여기서 0 } (발 · 카운터 접지선 고정) · gain = 그 종류의 세기 몫
--      enabled = 켜기 · strength = 세기 배율 · speed = 빠르기 배율 · amplitude = 가장 크게 밀리는 거리(그림 폭의 몫) ·
--      rate_spread = 개체마다 주기 편차(±) — 위상은 개체마다 따로 (ui/IdleSwayShader 가 fx 난수로 고른다)
--   ③ 눈 깜빡임 (엘리나 · 손님 — systems/BlinkTimer): blink_dir/<원화 이름>_blink.png (감은 눈만 그린 투명 패치, 원화와 같은 크기)
--      가 있으면 interval 초마다 closed 초 동안 겹쳐 그린다. double_chance 확률로 double_gap 초 뒤 한 번 더.
-- --tune 손맛 탭 '생동감' 그룹이 sway 값을 바꾼다 (값은 쓸 때마다 읽는다).

return {
    masks_dir = "assets/anim/masks",
    blink_dir = "assets/anim/blink",
    kinds = {
        hero = { cols = 6, rows = 6, frame_count = 36, fps = 12, loop = true, frame_w = false, frame_h = false,
            anchor = { x = 0.5, y = 0.9375 }, baseline = false, scale = 1.15 },
        monster = { cols = 6, rows = 6, frame_count = 36, fps = 12, loop = true, frame_w = false, frame_h = false,
            anchor = { x = 0.5, y = 0.9375 }, baseline = false, scale = 1.15 },
        elina = { cols = 4, rows = 4, frame_count = 16, fps = 8, loop = true, frame_w = false, frame_h = false,
            anchor = { x = 0.5, y = 1 }, baseline = false, scale = 1 },
        guest = { cols = 4, rows = 4, frame_count = 16, fps = 8, loop = true, frame_w = false, frame_h = false,
            anchor = { x = 0.5, y = 1 }, baseline = false, scale = 1 },
    },
    still = 0.05,           -- 몬스터가 이 속도 몫보다 느리면 서 있는 것으로 본다 (ui/SheetBodies — <원화>_idle 시트)
    order = {
        "hero_stand",
        "elina_idle", "elina_present_idle", "elina_thanks_idle",
        "guest_bern_idle", "guest_rina_idle", "guest_ellen_idle", "guest_thorin_idle", "guest_kain_idle", "guest_cedric_idle",
        "goblin_idle", "slime_idle", "skeleton_idle", "ogre_idle", "shield_bearer_idle", "shadow_assassin_idle",
        "mid_rusher_idle", "mid_tank_idle", "mid_artillery_idle",
        "gatekeeper_golem_idle", "greed_raider_idle", "abyss_necromancer_idle", "rift_lord_idle",
    },
    sheets = {
        hero_stand = { kind = "hero", file = "hero/idle.png" },                       -- 있으면 hero_idle 대신 (ui/SheetBodies)

        elina_idle = { kind = "elina", file = "npcs/elina_idle.png" },                -- 대기 포즈
        elina_present_idle = { kind = "elina", file = "npcs/elina_present_idle.png" },   -- 표정 변형 (없으면 elina_idle)
        elina_thanks_idle = { kind = "elina", file = "npcs/elina_thanks_idle.png" },

        guest_bern_idle = { kind = "guest", file = "guests/bern_idle.png" },
        guest_rina_idle = { kind = "guest", file = "guests/rina_idle.png" },
        guest_ellen_idle = { kind = "guest", file = "guests/ellen_idle.png" },
        guest_thorin_idle = { kind = "guest", file = "guests/thorin_idle.png" },
        guest_kain_idle = { kind = "guest", file = "guests/kain_idle.png" },
        guest_cedric_idle = { kind = "guest", file = "guests/cedric_idle.png" },

        goblin_idle = { kind = "monster", file = "monsters/goblin_idle.png" },
        slime_idle = { kind = "monster", file = "monsters/slime_idle.png" },
        skeleton_idle = { kind = "monster", file = "monsters/skeleton_idle.png" },
        ogre_idle = { kind = "monster", file = "monsters/ogre_idle.png" },
        shield_bearer_idle = { kind = "monster", file = "monsters/shield_bearer_idle.png" },
        shadow_assassin_idle = { kind = "monster", file = "monsters/shadow_assassin_idle.png" },
        mid_rusher_idle = { kind = "monster", file = "monsters/mid_rusher_idle.png" },
        mid_tank_idle = { kind = "monster", file = "monsters/mid_tank_idle.png" },
        mid_artillery_idle = { kind = "monster", file = "monsters/mid_artillery_idle.png" },
        gatekeeper_golem_idle = { kind = "monster", file = "monsters/gatekeeper_golem_idle.png" },
        greed_raider_idle = { kind = "monster", file = "monsters/greed_raider_idle.png" },
        abyss_necromancer_idle = { kind = "monster", file = "monsters/abyss_necromancer_idle.png" },
        rift_lord_idle = { kind = "monster", file = "monsters/rift_lord_idle.png" },
    },
    sway = {
        enabled = true,
        strength = 1.0,
        speed = 1.0,
        amplitude = 0.012,
        rate_spread = 0.22,
        kinds = {
            hero = { gain = 0.8, face = { 0.52, 0.17 }, face_r = 0.13, edge = 0.24, top = 0.22, ground = { 0.72, 0.92 } },
            monster = { gain = 0.9, face = { 0.5, 0.32 }, face_r = 0.18, edge = 0.26, top = 0.20, ground = { 0.70, 0.90 } },
            elina = { gain = 1.0, face = { 0.5, 0.16 }, face_r = 0.10, edge = 0.20, top = 0.10, ground = { 0.78, 0.94 } },
            guest = { gain = 1.0, face = { 0.5, 0.46 }, face_r = 0.20, edge = 0.30, top = 0.16, ground = { 0.80, 0.96 } },
        },
    },
    blink = {
        enabled = true,
        interval = { 2.4, 5.2 },
        closed = 0.12,
        double_chance = 0.18,
        double_gap = 0.14,
    },
}

-- data/ink_vfx.lua
-- 패치 F 먹선 VFX — 거친 먹선 그래픽노블 화풍의 이펙트 수치 (ui/InkTextures · ui/InkShapes · ui/InkFx · ui/InkRecipes ·
-- ui/InkBuffs · ui/UvLens · ui/EffectsParticles · ui/CursorFx). 로직 없음.
--   palette  : 먹선 VFX 전용 색 — 굵은 먹 외곽 #120E0B · 낡은 황동 · 호박 불씨 · 탁한 핏빛 · 탁한 남보라 · 청록 성수 · 바랜 종이
--              (형광 네온 없음 — 게임 이벤트 색은 tone 으로 채도와 밝기를 눌러 이 팔레트 쪽으로 붙인다)
--   textures : 먹선 스탬프 · 파티클 텍스처 6종. assets/vfx/ink/<id>.png 가 있으면 그 그림(흰 마스크 + 먹선, 밉맵 · 선형 필터),
--              없거나 --missing-assets 면 ui/InkShapes 가 단단한 경계의 불규칙 다각형 · 붓터치 ImageData 를 만든다.
--              size = 폴백 생성 크기(px) · rotation = 기본 회전(라디안) · blend = "alpha" (먹선은 가산 혼합을 쓰지 않는다)
--   density  : 먹선 파편 밀도 배율 · outline = 먹 외곽 강도(0~1 — 밑그림 먹 알파) · outline_px = 외곽 두께(화면 px)
--   tone     : 이벤트 색 → 먹선 색 (saturation = 채도 배율 · value = 밝기 상한) · replace_soft_sheets = Kenney 뿌연 점 시트
--              (data/vfx_sprites.lua 의 soft = true) 대신 먹선 파티클로 그린다 (false 면 예전 시트를 다시 쓴다)
--   recipes  : 이벤트별 조합 — 주인공 타격 · 방어막 파괴 · 커서 클릭 · 스킬 시전 예고 · 버프 연결 리본 · 몸 오라

return {
    dir = "assets/vfx/ink",
    order = { "ink_shard", "ink_blot", "brush_arc", "impact_cross", "rough_smoke", "ink_sigil" },
    textures = {
        ink_shard = { size = 64, rotation = 0, blend = "alpha" },        -- 날카롭고 불규칙한 각진 파편 (+x = 뾰족한 앞)
        ink_blot = { size = 64, rotation = 0, blend = "alpha" },         -- 거친 붓끝 잉크 얼룩 · 비말
        brush_arc = { size = 128, rotation = 0, blend = "alpha" },       -- 양끝이 뾰족한 붓터치 호 (위쪽 반원, 왼 → 오른쪽)
        impact_cross = { size = 128, rotation = 0, blend = "alpha" },    -- 만화식 방사 타격 균열
        rough_smoke = { size = 96, rotation = 0, blend = "alpha" },      -- 각진 목판화풍 연기 · 먼지 덩어리
        ink_sigil = { size = 128, rotation = 0, blend = "alpha" },       -- 손그림 원형 결계 문양
    },
    palette = {
        ink = { 0.071, 0.055, 0.043 },          -- #120E0B
        brass = { 0.70, 0.55, 0.30 },
        ember = { 0.90, 0.56, 0.22 },
        blood = { 0.55, 0.14, 0.12 },
        indigo = { 0.30, 0.23, 0.46 },
        holy = { 0.34, 0.64, 0.62 },
        bone = { 0.90, 0.85, 0.72 },
        steel = { 0.62, 0.64, 0.68 },
    },
    density = 1.0,
    outline = 0.9,
    outline_px = 2.2,
    tone = { saturation = 0.72, value = 0.9 },
    replace_soft_sheets = true,

    recipes = {
        -- 주인공 타격 (밤 레인 · 포탈 결투): 붓터치 궤적 + 0.1초 먹선 임팩트 스탬프 + 각진 파편 · 잉크 비말
        hero_strike = { arc_life = 0.2, arc_size = 2.1, arc_sweep = 0.9, stamp_life = 0.1, stamp_size = 1.5,
            shards = { 5, 8 }, blots = { 2, 3 }, speed = { 150, 380 }, gravity = 980, drag = 2.4, shard_size = { 7, 13 },
            blot_size = { 6, 10 }, life = { 0.32, 0.55 }, spin = 14 },
        -- 1회 방어막 파괴: 청록 · 먹 외곽의 각진 결계 파편이 사방으로
        shield_break = { shards = 12, speed = { 160, 420 }, gravity = 620, drag = 2.0, shard_size = { 8, 15 }, life = { 0.35, 0.6 },
            stamp_life = 0.12, stamp_size = 1.2, spin = 16 },
        -- 마우스 커서 클릭: 작은 붓터치 반원 1 + 황동 · 먹 외곽의 금속 파편 4~6 + 미세 먼지 2 (0.18~0.26초)
        cursor_click = { arc_size = 32, arc_life = 0.2, shards = { 4, 6 }, smoke = 2, speed = { 90, 190 }, gravity = 520, drag = 5.5,
            shard_size = { 5, 8 }, smoke_size = { 6, 9 }, life = { 0.18, 0.26 }, spin = 12 },
        -- 몬스터 스킬 시전 예고 (0.6초): 발밑 납작한 먹선 결계 문양 + 안쪽으로 빨려 드는 파편
        telegraph = { sigil_size = 2.8, squash = 0.36, spin = 2.2, shards = 4, shard_size = 10, reach = 1.9 },
        -- 아군 버프 연결: 시전자 → 대상 포물선 먹선 리본 (2~3겹 · 끝이 가늘어짐) + 흩어지는 비말 + 닿는 순간 임팩트 스탬프
        skill_link = { time = 0.5, travel = 0.62, strands = 3, width = 7, lift = 0.28, spread = 9, blots = 3, stamp_size = 1.0,
            segments = 18 },
        -- 몸 오라: 방어막 = 깨진 호 조각 · 공격 2배 = 위로 솟는 먹선 불꽃 파편 · 방어 2배 / 자기 강화 = 발밑 · 옆 철제 방패 꺾쇠
        aura = { shield_arcs = 5, shield_gap = 0.34, flames = 5, flame_rise = 1.4, flame_size = 1.3, brackets = 4 },
    },
}

-- data/vfx_sprites.lua
-- 2D 전투 VFX 가로 1줄 스프라이트 시트 규격 (systems/VfxPlayer · ui/VfxSprites). 로직 없음.
-- assets/vfx/<id>.png 가 있으면 코드 이펙트 대신 스프라이트 시트를 재생하고, 없거나 --missing-assets 면 기존 코드 연출로 폴백한다.
--   file      : assets/vfx/ 안의 PNG 이름 (가로 1줄 시트, 너비 <= 4096px)
--   frames    : 총 프레임 수
--   frame_w · frame_h : 한 프레임 픽셀 크기
--   fps       : 초당 재생 프레임
--   blend     : "alpha"(투명 알파 배경) | "add"(순흑색 배경 가산 블렌딩)
--   scale     : 기본 화면 배율 (호출 측 opts.scale 로 추가 조절)
--   ox · oy   : 0~1 정규화 앵커 (기본 0.5, 0.5 = 정중앙 · 발밑 먼지는 oy = 0.78)
--   soft      : 뿌연 원형 점(Kenney Particle Pack) 시트 — 패치 F 부터 data/ink_vfx.lua 의 replace_soft_sheets 가 켜져 있으면
--               재생하지 않고 호출 측의 먹선 파편 폴백을 쓴다 (파일은 그대로 남아 false 로 되돌릴 수 있다)

return {
    dir = "assets/vfx",
    order = {
        "slash", "hit_spark", "anvil_spark", "parry_flash", "roll_dust",
        "impact_fire", "impact_ice", "impact_lightning", "impact_void", "boss_slam",
    },
    effects = {
        slash = { file = "slash.png", frames = 16, frame_w = 256, frame_h = 256, fps = 42, blend = "alpha", scale = 0.65, ox = 0.5, oy = 0.5 },
        hit_spark = { file = "hit_spark.png", frames = 10, frame_w = 256, frame_h = 256, fps = 36, blend = "add", scale = 0.48, ox = 0.5, oy = 0.5,
            soft = true },
        anvil_spark = { file = "anvil_spark.png", frames = 12, frame_w = 256, frame_h = 256, fps = 30, blend = "add", scale = 0.78, ox = 0.5, oy = 0.62,
            soft = true },
        parry_flash = { file = "parry_flash.png", frames = 12, frame_w = 256, frame_h = 256, fps = 30, blend = "add", scale = 0.95, ox = 0.5, oy = 0.5,
            soft = true },
        roll_dust = { file = "roll_dust.png", frames = 16, frame_w = 256, frame_h = 256, fps = 32, blend = "alpha", scale = 0.58, ox = 0.5, oy = 0.76 },
        impact_fire = { file = "impact_fire.png", frames = 16, frame_w = 256, frame_h = 256, fps = 36, blend = "alpha", scale = 0.58, ox = 0.5, oy = 0.5 },
        impact_ice = { file = "impact_ice.png", frames = 12, frame_w = 256, frame_h = 256, fps = 30, blend = "add", scale = 0.52, ox = 0.5, oy = 0.5,
            soft = true },
        impact_lightning = { file = "impact_lightning.png", frames = 10, frame_w = 256, frame_h = 256, fps = 34, blend = "add", scale = 0.56, ox = 0.5, oy = 0.5,
            soft = true },
        impact_void = { file = "impact_void.png", frames = 12, frame_w = 256, frame_h = 256, fps = 28, blend = "add", scale = 0.58, ox = 0.5, oy = 0.5,
            soft = true },
        boss_slam = { file = "boss_slam.png", frames = 14, frame_w = 256, frame_h = 256, fps = 28, blend = "add", scale = 1.15, ox = 0.5, oy = 0.58,
            soft = true },
    },
}

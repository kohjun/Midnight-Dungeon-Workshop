-- data/sfx_map.lua
-- 상용/CC0 교체 효과음 슬롯 메타데이터 (assets/sfx_custom/<slot>.ogg). 로직 없음.
-- 망치 커서 클릭(cursor_tap) · 패링(parry_clang) · 밤 레인 무기 공격(shoot_bullet · shoot_laser · monster_hit)과
-- 손님 반응음(VoiceOver 전용 3종)만 교체음을 사용하고, 나머지 슬롯은 기본 assets/sfx/ · assets/bgm/ 를 사용한다.
-- 패치 D-1: 무기 종류별 발사음 6종 · [바로 매입] 다중 결함 공개음은 이 폴더에만 있는 소리다 (기본 파일 없음 — 원본 · 가공은 _research/sfx_mapping.md).
return {
    cursor_tap = { file = "assets/sfx_custom/cursor_tap.ogg", pack = "kenney_impact", category = "hammer", peak_db = -6.0, duration = 0.11 },
    parry_clang = { file = "assets/sfx_custom/parry_clang.ogg", pack = "shapeforms", category = "parry", peak_db = -1.0, duration = 0.74 },
    shoot_bullet = { file = "assets/sfx_custom/shoot_bullet.ogg", pack = "shapeforms", category = "impact", peak_db = -3.5, duration = 0.09 },
    shoot_laser = { file = "assets/sfx_custom/shoot_laser.ogg", pack = "shapeforms", category = "impact", peak_db = -3.5, duration = 0.55 },
    monster_hit = { file = "assets/sfx_custom/monster_hit.ogg", pack = "shapeforms", category = "impact", peak_db = -2.5, duration = 0.07 },
    guest_greet_1 = { file = "assets/sfx_custom/guest_greet_1.ogg", pack = "kenney_rpg", category = "voice", peak_db = -3.5, duration = 0.63 },
    guest_greet_2 = { file = "assets/sfx_custom/guest_greet_2.ogg", pack = "kenney_rpg", category = "voice", peak_db = -3.5, duration = 0.18 },
    guest_caught = { file = "assets/sfx_custom/guest_caught.ogg", pack = "kenney_interface", category = "voice", peak_db = -2.5, duration = 0.32 },
    shoot_blade = { file = "assets/sfx_custom/shoot_blade.ogg", pack = "shapeforms", category = "impact", peak_db = -3.5, duration = 0.28 },
    shoot_thrust = { file = "assets/sfx_custom/shoot_thrust.ogg", pack = "kenney_rpg", category = "impact", peak_db = -3.5, duration = 0.30 },
    shoot_bow = { file = "assets/sfx_custom/shoot_bow.ogg", pack = "kenney_interface+shapeforms", category = "impact", peak_db = -3.5, duration = 0.36 },
    shoot_gun = { file = "assets/sfx_custom/shoot_gun.ogg", pack = "shapeforms", category = "impact", peak_db = -3.5, duration = 0.45 },
    shoot_spell = { file = "assets/sfx_custom/shoot_spell.ogg", pack = "shapeforms", category = "impact", peak_db = -3.5, duration = 0.50 },
    shoot_blunt = { file = "assets/sfx_custom/shoot_blunt.ogg", pack = "shapeforms", category = "impact", peak_db = -6.8, duration = 0.26 },
    blind_buy_multi_defect = { file = "assets/sfx_custom/blind_buy_multi_defect.ogg", pack = "kenney_impact+shapeforms", category = "bell",
        peak_db = -1.5, duration = 1.33 },
}

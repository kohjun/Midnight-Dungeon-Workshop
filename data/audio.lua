-- data/audio.lua
-- 효과음·루프·배경음 목록과 게임 이벤트 → 효과음 매핑 (systems/Audio.lua). 로직 없음.
-- 파일은 tools/generate_audio.py(+ tools/audio_scenes.py · tools/audio_trace.py)가 assets/sfx · assets/bgm 에 생성한다.
-- 없으면 그 소리만 조용히 건너뛴다.
-- volume: 기본 음량(0~1), min_interval: 같은 효과음 최소 재생 간격(초), voices: 동시에 겹칠 수 있는 수
-- category: 지터 분류(categories — 재생마다 음높이 · 음량을 살짝 흔든다, 팡파르 · 종 · 목소리는 흔들지 않는다)
--   jitter: 그 소리만의 지터 폭 배율(없으면 1, 0 = 끔 — --tune 의 효과음 탭이 바꾼다)
-- 교체: assets/sfx_custom/<이름>.ogg|wav 가 있으면 그 파일을 먼저 읽는다 (custom — 루프도 같다, Audio.reload() 로 다시 읽기)
-- 장면 배경음·앰비언스(loops 의 scene = true)는 Audio.set_scene(이름)이 scenes 목록대로 크로스페이드한다 (fade = 1초당 음량 변화).
--   bus = "bgm" 은 배경음 볼륨, 그 밖(앰비언스·입력 루프)은 효과음 볼륨을 따른다. 마스터·음소거는 전부 따른다

return {
    -- 손님 모험가 반응음 (systems/VoiceOver): 기존 더빙(assets/voices/) 참조를 제거하고 상용/CC0 짧은 반응 효과음 사용
    --   delay: 문 종소리 뒤 초상이 자리 잡고 대사·반응음이 시작되는 시간(초, ui/AdventurerPortrait 도 같은 값으로 미끄러져 들어온다)
    --   footsteps_after_buy: 매입 동전 소리 뒤 손님 발걸음까지(초). 볼륨 = volume × 효과음 볼륨 × 마스터
    voice = { dir = "assets/sfx_custom", volume = 0.78, delay = 0.62, footsteps_after_buy = 0.35,
        cues = { greet_1 = "guest_greet_1", greet_2 = "guest_greet_2", caught_forgery = "guest_caught",
            caught_curse = "guest_caught", caught_crack = "guest_caught" } },

    custom = { dir = "assets/sfx_custom", extensions = { "ogg", "wav" } },

    -- 지터 분류 (systems/AudioJitter — core/RNG 와 분리된 오디오 전용 난수): pitch · volume = 재생마다 고르는 배율 범위
    --   jitter = false 면 늘 그대로 (팡파르 · 중요한 종 · 목소리 — 같은 소리가 늘 같아야 하는 신호)
    categories = {
        impact = { pitch = { 0.94, 1.06 }, volume = { 0.93, 1.0 } },     -- 타격 · 피격 · 발사 · 둔탁한 쇳소리
        hammer = { pitch = { 0.94, 1.06 }, volume = { 0.93, 1.0 } },     -- 망치 · 모루 · 가열
        parry = { pitch = { 0.94, 1.06 }, volume = { 0.93, 1.0 } },      -- 저스트 가드 금속음
        coin = { pitch = { 0.94, 1.06 }, volume = { 0.93, 1.0 } },       -- 동전 · 정산
        ui = { pitch = { 0.94, 1.06 }, volume = { 0.93, 1.0 } },         -- 클릭 · 감정 적발 · 경고음
        world = { pitch = { 0.97, 1.03 }, volume = { 0.95, 1.0 } },      -- 화면 전환 · 천둥 · 발걸음 (살짝만)
        fanfare = { jitter = false },                                     -- 강화 성공 · 돌파 · 필살기 · 보스 등장
        bell = { jitter = false },                                        -- 문 종소리 · 은빛 인장 · 최종 보스 조종
        voice = { jitter = false },                                       -- 손님 더빙 (systems/VoiceOver)
        loop = { jitter = false },                                        -- 루프 · 배경음
    },
    category_order = { "impact", "hammer", "parry", "coin", "ui", "world", "fanfare", "bell", "loop" },
    loop_fade = 9,                          -- 루프 음량이 목표로 수렴하는 속도(1/초)

    sfx = {
        ui_click = { file = "assets/sfx/ui_click.wav", category = "ui", volume = 0.55, min_interval = 0.03, voices = 3 },
        flaw_found = { file = "assets/sfx/flaw_found.wav", category = "ui", volume = 0.8, min_interval = 0.1, voices = 2 },
        coin_buy = { file = "assets/sfx/coin_buy.wav", category = "coin", volume = 0.7, min_interval = 0.06, voices = 3 },
        forge_charge = { file = "assets/sfx/forge_charge.wav", category = "hammer", volume = 0.75, min_interval = 0.2, voices = 1 },
        forge_success = { file = "assets/sfx/forge_success.wav", category = "fanfare", volume = 0.85, min_interval = 0.2, voices = 1 },
        forge_fail = { file = "assets/sfx/forge_fail.wav", category = "impact", volume = 0.9, min_interval = 0.2, voices = 1 },
        -- 용광로 오버클럭(+2 이상, ui/ForgeDrama): 상승하는 금속 공명 → 웅장한 모루 타격 / 둔탁한 파쇄
        forge_heat = { file = "assets/sfx/forge_heat.wav", category = "hammer", volume = 0.8, min_interval = 0.2, voices = 1 },
        forge_overclock_ok = { file = "assets/sfx/forge_overclock_ok.wav", category = "fanfare", volume = 0.95, min_interval = 0.2, voices = 1 },
        forge_shatter = { file = "assets/sfx/forge_shatter.wav", category = "impact", volume = 1.0, min_interval = 0.2, voices = 1 },
        -- 용광로 타격 손맛 (ui/ForgeStrike): 망치 내려찍기 · 구간 돌파(+5 · +8 · +10) · 실패 균열
        forge_strike = { file = "assets/sfx/forge_strike.wav", category = "hammer", volume = 0.9, min_interval = 0.15, voices = 1 },
        forge_breakthrough = { file = "assets/sfx/forge_breakthrough.wav", category = "fanfare", volume = 0.95, min_interval = 0.4, voices = 1 },
        forge_crack = { file = "assets/sfx/forge_crack.wav", category = "impact", volume = 0.8, min_interval = 0.15, voices = 1 },
        -- 포탈 결투 클라이맥스: 저스트 가드 패링(맑고 묵직한 금속) · 진열장 공명 필살기
        parry_clang = { file = "assets/sfx/parry_clang.wav", category = "parry", volume = 0.95, min_interval = 0.08, voices = 2 },
        resonance_burst = { file = "assets/sfx/resonance_burst.wav", category = "fanfare", volume = 0.95, min_interval = 0.5, voices = 1 },
        -- UV 감정 결함·위조 적발 (날카로운 감정 적발음)
        uv_defect_reveal = { file = "assets/sfx/uv_defect_reveal.wav", category = "ui", volume = 0.85, min_interval = 0.15, voices = 2 },
        -- 망치 커서 클릭 (ui/CursorManager — 버튼 위가 아닌 곳을 누를 때만, 낮은 볼륨 · 짧은 쿨타임 · 재생마다 미세 피치 랜덤)
        cursor_tap = { file = "assets/sfx/cursor_tap.wav", category = "hammer", volume = 0.32, min_interval = 0.07, voices = 2 },
        coin_tally = { file = "assets/sfx/coin_tally.wav", category = "coin", volume = 0.7, min_interval = 0.3, voices = 1 },       -- 새벽 정산 카운트업
        shop_door_bell = { file = "assets/sfx/shop_door_bell.wav", category = "bell", volume = 0.6, min_interval = 0.3, voices = 1 },   -- 새 손님 입장
        guest_footsteps_out = { file = "assets/sfx/guest_footsteps_out.wav", category = "world", volume = 0.55, min_interval = 0.3, voices = 1 },
        supply_low = { file = "assets/sfx/supply_low.wav", category = "ui", volume = 0.6, min_interval = 0.8, voices = 1 },   -- UV·정화수 25% 미만 경고
        forge_dud = { file = "assets/sfx/forge_dud.wav", category = "impact", volume = 0.85, min_interval = 0.2, voices = 1 },     -- 강화 실패: 단계 유지·하락
        midboss_horn = { file = "assets/sfx/midboss_horn.wav", category = "fanfare", volume = 0.85, min_interval = 1.0, voices = 1 }, -- 중간 보스 출현
        shoot_bullet = { file = "assets/sfx/shoot_bullet.wav", category = "impact", volume = 0.32, min_interval = 0.06, voices = 4 },
        shoot_laser = { file = "assets/sfx/shoot_laser.wav", category = "impact", volume = 0.3, min_interval = 0.07, voices = 4 },
        monster_hit = { file = "assets/sfx/monster_hit.wav", category = "impact", volume = 0.34, min_interval = 0.05, voices = 4 },
        overclock_on = { file = "assets/sfx/overclock_on.wav", category = "impact", volume = 0.85, min_interval = 0.3, voices = 1 },
        intro_thunder = { file = "assets/sfx/intro_thunder.wav", category = "world", volume = 0.9, min_interval = 0.5, voices = 1 },
        -- 화면 전환 (ui/TransitionManager)
        seal_stamp = { file = "assets/sfx/seal_stamp.wav", category = "impact", volume = 0.9, min_interval = 0.3, voices = 1 },
        iris_brass = { file = "assets/sfx/iris_brass.wav", category = "world", volume = 0.7, min_interval = 0.2, voices = 2 },
        shutter_slam = { file = "assets/sfx/shutter_slam.wav", category = "impact", volume = 0.9, min_interval = 0.3, voices = 1 },
        bolt_unlock = { file = "assets/sfx/bolt_unlock.wav", category = "world", volume = 0.8, min_interval = 0.3, voices = 1 },
        -- 타이틀 2.5D 배경 연출 (ui/TitleScene · ui/TitleWeather)
        title_thunder = { file = "assets/sfx/title_thunder.wav", category = "world", volume = 0.78, min_interval = 0.6, voices = 2 },
        sign_creak = { file = "assets/sfx/sign_creak.wav", category = "world", volume = 0.55, min_interval = 0.4, voices = 2 },
        -- '스승의 흔적' 캠페인 (tools/audio_trace.py): UV 로 찾은 스승의 은빛 인장 · 최종 보스 등장 조종 · 균열 아이기스 파훼
        seal_clue_found = { file = "assets/sfx/seal_clue_found.wav", category = "bell", volume = 0.7, min_interval = 0.2, voices = 1 },
        master_toll = { file = "assets/sfx/master_toll.wav", category = "bell", volume = 1.0, min_interval = 1.0, voices = 1 },
        -- 시네마틱 영상의 효과음 큐 (data/cinematics.lua — ElevenLabs Sound Effects v3, tools/process_eleven_sfx.py)
        portal_open = { file = "assets/sfx_custom/portal_open.ogg", category = "world", volume = 0.7, min_interval = 0.5, voices = 1 },
        barrier_rise = { file = "assets/sfx_custom/barrier_rise.ogg", category = "world", volume = 0.6, min_interval = 0.5, voices = 1 },
        parchment_unroll = { file = "assets/sfx_custom/parchment_unroll.ogg", category = "world", volume = 0.7, min_interval = 0.5, voices = 1 },
        quill_scratch = { file = "assets/sfx_custom/quill_scratch.ogg", category = "world", volume = 0.6, min_interval = 0.5, voices = 1 },
        aegis_break = { file = "assets/sfx/aegis_break.wav", category = "impact", volume = 0.95, min_interval = 0.3, voices = 1 },
        -- 밤 연쇄 처치 폭발 (ui/ChainCounter 의 ui:chain_burst — tools/audio_feedback.py): 쿵 + 금속 아르페지오 + 동전 반짝임
        chain_burst = { file = "assets/sfx/chain_burst.wav", category = "coin", volume = 0.8, min_interval = 0.4, voices = 1 },
        -- 무기 흡수 진화 (ui/AbsorbSelect — tools/audio_absorb.py): 재료가 빨려 드는 소리 · 기준 무기에 닿아 스며드는 소리
        absorb_pull = { file = "assets/sfx/absorb_pull.wav", category = "world", volume = 0.7, min_interval = 0.2, voices = 1 },
        absorb_land = { file = "assets/sfx/absorb_land.wav", category = "hammer", volume = 0.7, min_interval = 0.05, voices = 3 },
        -- 감정 등급 판명 (tools/audio_grades.py): 희귀 차임 · 유니크 아르페지오 · 전설 팡파르 (일반은 flaw_found 그대로 — grade_reveal)
        grade_reveal_rare = { file = "assets/sfx/grade_reveal_rare.wav", category = "bell", volume = 0.75, min_interval = 0.2, voices = 1 },
        grade_reveal_unique = { file = "assets/sfx/grade_reveal_unique.wav", category = "fanfare", volume = 0.8, min_interval = 0.3, voices = 1 },
        grade_reveal_legendary = { file = "assets/sfx/grade_reveal_legendary.wav", category = "fanfare", volume = 0.9, min_interval = 0.5,
            voices = 1 },
        -- 몬스터 버프 (패치 E — 팩 원본만 있는 소리, _research/sfx_mapping.md): 버프 시전 · 1회 방어막 파괴
        buff_cast = { file = "assets/sfx_custom/buff_cast.ogg", category = "world", volume = 0.45, min_interval = 0.18, voices = 2 },
        shield_break = { file = "assets/sfx_custom/shield_break.ogg", category = "impact", volume = 0.55, min_interval = 0.07, voices = 3 },
        -- 밤 진열 무기 종류별 발사음 (weapon_sounds — 상용/CC0 원본을 변환한 파일이 assets/sfx_custom 에만 있다,
        --   없으면 systems/AudioEvents 가 예전 공용 발사음 shoot_bullet / shoot_laser 로 조용히 대신한다)
        shoot_blade = { file = "assets/sfx_custom/shoot_blade.ogg", category = "impact", volume = 0.32, min_interval = 0.06, voices = 4 },
        shoot_thrust = { file = "assets/sfx_custom/shoot_thrust.ogg", category = "impact", volume = 0.32, min_interval = 0.06, voices = 4 },
        shoot_bow = { file = "assets/sfx_custom/shoot_bow.ogg", category = "impact", volume = 0.32, min_interval = 0.06, voices = 4 },
        shoot_gun = { file = "assets/sfx_custom/shoot_gun.ogg", category = "impact", volume = 0.28, min_interval = 0.07, voices = 4 },
        shoot_spell = { file = "assets/sfx_custom/shoot_spell.ogg", category = "impact", volume = 0.3, min_interval = 0.07, voices = 4 },
        shoot_blunt = { file = "assets/sfx_custom/shoot_blunt.ogg", category = "impact", volume = 0.3, min_interval = 0.06, voices = 4 },
        -- [바로 매입] 정체 공개에 숨은 문제가 둘 이상(blind_reveal — 위조품 = 가짜 인장 + 낮은 진짜 등급): 낮은 이중 조종 + 꺼져 가는 잡음
        blind_buy_multi_defect = { file = "assets/sfx_custom/blind_buy_multi_defect.ogg", category = "bell", volume = 0.85,
            min_interval = 0.3, voices = 1 },
        -- 몬스터 처치음 (kill_sounds — 몬스터 종류(type_id)마다 하나, ElevenLabs 로 만들어 assets/sfx_custom 에만 있다).
        --   웨이브 몬스터는 0.3~0.45초로 짧게 · 중간 보스 · 대보스 · 분기 군주는 0.7~1.3초. 파일이 없으면 처치음 없이 예전처럼 피격음만
        kill_slime = { file = "assets/sfx_custom/kill_slime.ogg", category = "impact", volume = 0.42, min_interval = 0.08, voices = 2 },
        kill_goblin = { file = "assets/sfx_custom/kill_goblin.ogg", category = "impact", volume = 0.42, min_interval = 0.08, voices = 2 },
        kill_ogre = { file = "assets/sfx_custom/kill_ogre.ogg", category = "impact", volume = 0.42, min_interval = 0.08, voices = 2 },
        kill_shield_bearer = { file = "assets/sfx_custom/kill_shield_bearer.ogg", category = "impact", volume = 0.42, min_interval = 0.08, voices = 2 },
        kill_shadow_assassin = { file = "assets/sfx_custom/kill_shadow_assassin.ogg", category = "impact", volume = 0.42, min_interval = 0.08, voices = 2 },
        kill_skeleton = { file = "assets/sfx_custom/kill_skeleton.ogg", category = "impact", volume = 0.42, min_interval = 0.08, voices = 2 },
        kill_mid_rusher = { file = "assets/sfx_custom/kill_mid_rusher.ogg", category = "impact", volume = 0.42, min_interval = 0.08, voices = 2 },
        kill_mid_tank = { file = "assets/sfx_custom/kill_mid_tank.ogg", category = "impact", volume = 0.42, min_interval = 0.08, voices = 2 },
        kill_mid_artillery = { file = "assets/sfx_custom/kill_mid_artillery.ogg", category = "impact", volume = 0.42, min_interval = 0.08, voices = 2 },
        kill_mid_vanguard = { file = "assets/sfx_custom/kill_mid_vanguard.ogg", category = "impact", volume = 0.8, min_interval = 0.5, voices = 1 },
        kill_mid_raider = { file = "assets/sfx_custom/kill_mid_raider.ogg", category = "impact", volume = 0.8, min_interval = 0.5, voices = 1 },
        kill_mid_hexer = { file = "assets/sfx_custom/kill_mid_hexer.ogg", category = "impact", volume = 0.8, min_interval = 0.5, voices = 1 },
        kill_mid_stalker = { file = "assets/sfx_custom/kill_mid_stalker.ogg", category = "impact", volume = 0.8, min_interval = 0.5, voices = 1 },
        kill_gatekeeper_golem = { file = "assets/sfx_custom/kill_gatekeeper_golem.ogg", category = "impact", volume = 0.8, min_interval = 0.5, voices = 1 },
        kill_greed_raider = { file = "assets/sfx_custom/kill_greed_raider.ogg", category = "impact", volume = 0.8, min_interval = 0.5, voices = 1 },
        kill_abyss_necromancer = { file = "assets/sfx_custom/kill_abyss_necromancer.ogg", category = "impact", volume = 0.8, min_interval = 0.5, voices = 1 },
        kill_rift_lord = { file = "assets/sfx_custom/kill_rift_lord.ogg", category = "impact", volume = 0.8, min_interval = 0.5, voices = 1 },
        kill_thorn_queen = { file = "assets/sfx_custom/kill_thorn_queen.ogg", category = "impact", volume = 0.8, min_interval = 0.5, voices = 1 },
        kill_forge_colossus = { file = "assets/sfx_custom/kill_forge_colossus.ogg", category = "impact", volume = 0.8, min_interval = 0.5, voices = 1 },
        kill_harvester = { file = "assets/sfx_custom/kill_harvester.ogg", category = "impact", volume = 0.8, min_interval = 0.5, voices = 1 },
        kill_abyss_king = { file = "assets/sfx_custom/kill_abyss_king.ogg", category = "impact", volume = 0.8, min_interval = 0.5, voices = 1 },
        -- 몬스터 피격음 (hit_sounds — 몬스터 종류마다 하나, 재질에 맞춘 0.15~0.3초 ElevenLabs 소리 · assets/sfx_custom 에만 있다)
        hit_slime = { file = "assets/sfx_custom/hit_slime.ogg", category = "impact", volume = 0.34, min_interval = 0.05, voices = 3 },
        hit_goblin = { file = "assets/sfx_custom/hit_goblin.ogg", category = "impact", volume = 0.34, min_interval = 0.05, voices = 3 },
        hit_ogre = { file = "assets/sfx_custom/hit_ogre.ogg", category = "impact", volume = 0.34, min_interval = 0.05, voices = 3 },
        hit_shield_bearer = { file = "assets/sfx_custom/hit_shield_bearer.ogg", category = "impact", volume = 0.34, min_interval = 0.05, voices = 3 },
        hit_shadow_assassin = { file = "assets/sfx_custom/hit_shadow_assassin.ogg", category = "impact", volume = 0.34, min_interval = 0.05, voices = 3 },
        hit_skeleton = { file = "assets/sfx_custom/hit_skeleton.ogg", category = "impact", volume = 0.34, min_interval = 0.05, voices = 3 },
        hit_mid_rusher = { file = "assets/sfx_custom/hit_mid_rusher.ogg", category = "impact", volume = 0.34, min_interval = 0.05, voices = 3 },
        hit_mid_tank = { file = "assets/sfx_custom/hit_mid_tank.ogg", category = "impact", volume = 0.34, min_interval = 0.05, voices = 3 },
        hit_mid_artillery = { file = "assets/sfx_custom/hit_mid_artillery.ogg", category = "impact", volume = 0.34, min_interval = 0.05, voices = 3 },
        hit_mid_vanguard = { file = "assets/sfx_custom/hit_mid_vanguard.ogg", category = "impact", volume = 0.36, min_interval = 0.07, voices = 2 },
        hit_mid_raider = { file = "assets/sfx_custom/hit_mid_raider.ogg", category = "impact", volume = 0.36, min_interval = 0.07, voices = 2 },
        hit_mid_hexer = { file = "assets/sfx_custom/hit_mid_hexer.ogg", category = "impact", volume = 0.36, min_interval = 0.07, voices = 2 },
        hit_mid_stalker = { file = "assets/sfx_custom/hit_mid_stalker.ogg", category = "impact", volume = 0.36, min_interval = 0.07, voices = 2 },
        hit_gatekeeper_golem = { file = "assets/sfx_custom/hit_gatekeeper_golem.ogg", category = "impact", volume = 0.36, min_interval = 0.07, voices = 2 },
        hit_greed_raider = { file = "assets/sfx_custom/hit_greed_raider.ogg", category = "impact", volume = 0.36, min_interval = 0.07, voices = 2 },
        hit_abyss_necromancer = { file = "assets/sfx_custom/hit_abyss_necromancer.ogg", category = "impact", volume = 0.36, min_interval = 0.07, voices = 2 },
        hit_rift_lord = { file = "assets/sfx_custom/hit_rift_lord.ogg", category = "impact", volume = 0.36, min_interval = 0.07, voices = 2 },
        hit_thorn_queen = { file = "assets/sfx_custom/hit_thorn_queen.ogg", category = "impact", volume = 0.36, min_interval = 0.07, voices = 2 },
        hit_forge_colossus = { file = "assets/sfx_custom/hit_forge_colossus.ogg", category = "impact", volume = 0.36, min_interval = 0.07, voices = 2 },
        hit_harvester = { file = "assets/sfx_custom/hit_harvester.ogg", category = "impact", volume = 0.36, min_interval = 0.07, voices = 2 },
        hit_abyss_king = { file = "assets/sfx_custom/hit_abyss_king.ogg", category = "impact", volume = 0.36, min_interval = 0.07, voices = 2 },
    },

    -- 밤 진열 무기 발사음 (combat:fired → systems/AudioEvents.shot_for): 원형의 모양(shape) → 종류 → 소리.
    --   모양에 종류가 없거나 그 소리 파일이 적재되지 않았으면 예전 공용 발사음 (projectile = "laser" → laser, 그 밖 default)
    weapon_sounds = {
        by_shape = {
            sword = "blade", scythe = "blade",              -- 화염 검 · 저주 낫: 베기
            dagger = "thrust",                              -- 저주받은 단검: 찌르기
            crossbow = "bow",                               -- 서리 석궁: 시위 + 화살
            musket = "gun",                                 -- 폭염 화승총: 화약 격발
            orb = "spell", rod = "spell", tome = "spell",   -- 번개 오브 · 폭풍 피뢰침 · 사령술사의 금서: 주문
            gauntlet = "blunt", golem = "blunt", hammer = "blunt",   -- 미다스의 건틀릿 · 동전 골렘 · 별똥별 단조 망치: 묵직한 타격
        },
        sounds = { blade = "shoot_blade", thrust = "shoot_thrust", bow = "shoot_bow", gun = "shoot_gun",
            spell = "shoot_spell", blunt = "shoot_blunt" },
        generic = { laser = "shoot_laser", default = "shoot_bullet" },
    },

    -- 몬스터 처치음 (combat:monster_killed → systems/AudioEvents.kill_sound): prefix .. 몬스터 종류(type_id) 소리.
    --   한꺼번에 많이 쓰러지면 window 초 안에 max 번까지만 (중간 보스 · 대보스 · 분기 군주는 늘 낸다) — 소리마다 min_interval · voices 도
    kill_sounds = { prefix = "kill_", window = 0.25, max = 4 },
    -- 몬스터 피격음 (combat:damage_dealt → systems/AudioEvents.hit_sound): prefix .. 몬스터 종류(type_id) 소리, 파일이 없으면 fallback.
    --   window 초 안에 max 번까지만 (예전 공용 피격음 하나의 간격 0.05초 = 초당 20번과 같다 — 우두머리는 소리마다의 간격만)
    hit_sounds = { prefix = "hit_", fallback = "monster_hit", window = 0.1, max = 2 },

    -- [바로 매입] 정체 공개음 (appraisal:identity_revealed → systems/AudioEvents.reveal_for): 숨은 문제 defects 가
    --   multi_at 개 이상 = multi (없으면 single) · 숨은 문제 하나 = single (UV 적발음과 같다) · 깨끗하면 소리 없음
    blind_reveal = { multi_at = 2, multi = "blind_buy_multi_defect", single = "uv_defect_reveal" },

    -- 감정으로 진짜 등급이 드러날 때(appraisal:grade_revealed — systems/AudioEvents.grade_sound): 등급별 소리. 위조가 드러난
    -- 손님 유물(진짜 등급 < 주장)은 축하하지 않고 common 소리 · 파일이 적재되지 않았으면 common
    grade_reveal = { common = "flaw_found", rare = "grade_reveal_rare", unique = "grade_reveal_unique", legendary = "grade_reveal_legendary" },

    -- 누르고 있는 동안만 이어지는 입력 루프(UV · 세척)와 장면 배경음·앰비언스(scene = true — scenes 목록)
    loops = {
        uv_hum = { file = "assets/sfx/uv_hum.wav", category = "loop", volume = 0.5 },
        scrub = { file = "assets/sfx/scrub.wav", category = "loop", volume = 0.6 },
        title_ambience = { file = "assets/bgm/title_ambience.wav", category = "loop", volume = 0.48, bus = "bgm", fade = 0.8, stream = true, scene = true },
        -- 타이틀 밖 메뉴·인트로·엔딩·결과 화면의 어두운 공방 드론
        workshop_ambient = { file = "assets/bgm/workshop_ambient.wav", category = "loop", volume = 0.5, bus = "bgm", fade = 0.8, stream = true, scene = true },
        -- 낮 공방: 음울한 류트·현악 + 벽난로 장작 앰비언스
        day_bgm = { file = "assets/bgm/day_bgm.wav", category = "loop", volume = 0.5, bus = "bgm", fade = 0.8, stream = true, scene = true },
        day_ambience = { file = "assets/bgm/day_ambience.wav", category = "loop", volume = 0.42, fade = 0.8, stream = true, scene = true },
        -- 밤 전투: 긴박한 저음 타악 + 포탈 저주파 앰비언스. 보스 긴장감(Audio.set_intensity — ui/RunAudio)에 따라
        --   1 = 대보스가 살아 있음 → boss_pitch · boss_gain, 2 = '스승의 흔적' 포탈 최종 결전(states/PortalBattleState) → final_pitch · final_gain
        --   (음높이 = 템포도 함께 빨라진다, 없는 값은 한 단계 아래 값 그대로 · 사이 값은 보간)
        night_bgm = { file = "assets/bgm/night_bgm.wav", category = "loop", volume = 0.55, bus = "bgm", fade = 0.8, stream = true, scene = true,
            boss_pitch = 1.06, boss_gain = 1.2, final_pitch = 1.12, final_gain = 1.4 },
        night_ambience = { file = "assets/bgm/night_ambience.wav", category = "loop", volume = 0.45, fade = 0.8, stream = true, scene = true,
            final_gain = 1.35 },                -- 최종 결전에서는 포탈 저주파도 부풀어 오른다
        -- 시네마틱(인트로 · 엔딩 영상 — data/cinematics.lua 의 stage.music): ElevenLabs Music v2.5 루프 + Sound Effects v3 환경음 루프
        intro_calm_bgm = { file = "assets/bgm/intro_calm_bgm.ogg", category = "loop", volume = 0.55, bus = "bgm", fade = 0.7, stream = true, scene = true },
        intro_storm_bgm = { file = "assets/bgm/intro_storm_bgm.ogg", category = "loop", volume = 0.55, bus = "bgm", fade = 0.7, stream = true, scene = true },
        intro_rise_bgm = { file = "assets/bgm/intro_rise_bgm.ogg", category = "loop", volume = 0.55, bus = "bgm", fade = 0.7, stream = true, scene = true },
        ending_bright_bgm = { file = "assets/bgm/ending_bright_bgm.ogg", category = "loop", volume = 0.55, bus = "bgm", fade = 0.7, stream = true, scene = true },
        ending_dark_bgm = { file = "assets/bgm/ending_dark_bgm.ogg", category = "loop", volume = 0.55, bus = "bgm", fade = 0.7, stream = true, scene = true },
        rain_ambience = { file = "assets/bgm/rain_ambience.ogg", category = "loop", volume = 0.34, fade = 0.7, stream = true, scene = true },
        hearth_ambience = { file = "assets/bgm/hearth_ambience.ogg", category = "loop", volume = 0.3, fade = 0.7, stream = true, scene = true },
        wind_ambience = { file = "assets/bgm/wind_ambience.ogg", category = "loop", volume = 0.32, fade = 0.7, stream = true, scene = true },
    },

    -- 장면 → 함께 트는 루프 (Audio.set_scene)
    scenes = {
        title = { "workshop_ambient", "title_ambience" },
        menu = { "workshop_ambient" },
        day = { "day_bgm", "day_ambience" },
        night = { "night_bgm", "night_ambience" },
        intro_calm = { "intro_calm_bgm", "hearth_ambience" }, intro_storm = { "intro_storm_bgm", "rain_ambience" },
        intro_cold = { "intro_calm_bgm", "wind_ambience" }, intro_rise = { "intro_rise_bgm", "hearth_ambience" },
        ending_bright = { "ending_bright_bgm" }, ending_dark = { "ending_dark_bgm", "wind_ambience" },
    },
    default_scene = "menu",

    -- 조건 없이 그대로 재생하는 이벤트 (발사 종류·과부하 켜짐 같은 조건부 매핑은 systems/Audio.lua)
    events = {
        ["appraisal:flaw_revealed"] = "uv_defect_reveal",      -- 결함·위조 적발 (날카로운 감정 적발음)
        ["appraisal:forgery_revealed"] = "uv_defect_reveal",
        ["appraisal:item_bought"] = "coin_buy",
        ["appraisal:customer_arrived"] = "shop_door_bell",        -- 새 손님: 황동 문 종소리 (그 뒤 더빙은 systems/VoiceOver)
        ["appraisal:customer_left"] = "guest_footsteps_out",      -- 돌려보내기 · 밤: 멀어지는 발걸음
        ["appraisal:item_sold"] = "coin_buy",
        ["appraisal:summoned"] = "coin_buy",
        ["shop:purchased"] = "coin_buy",
        ["upgrades:purchased"] = "coin_buy",
        ["economy:tribute_paid"] = "coin_buy",
        ["meta:upgraded"] = "coin_buy",
        ["meta:achievement_unlocked"] = "forge_success",
        ["quest:accepted"] = "seal_stamp",            -- 의뢰 수락: 계약 도장
        ["quest:completed"] = "coin_buy",
        ["quest:delivered"] = "seal_stamp",           -- 의뢰 납품: 길드 인수 도장
        ["supplies:low"] = "supply_low",              -- UV 배터리·정화수 25% 아래로
        ["equip:rejected"] = "forge_dud",             -- 3분류 배치 거절 (방어구 → 진열장 · 유물 → 주인공): 둔탁한 쇳소리
        -- 포탈 원정 결투 (systems/Portal*): 타격 · 피격 · 저스트 가드 · 구르기 · 스킬 · 아이기스 · 장비 마모
        ["portal:hit"] = "monster_hit",
        ["portal:hero_hit"] = "forge_dud",
        ["portal:just_guard"] = "parry_clang",          -- 저스트 가드: 맑고 묵직한 금속 패링
        ["portal:parry_hit"] = "forge_strike",          -- 되받아친 탄이 보스에 꽂힘
        ["portal:resonance_fired"] = "resonance_burst", -- 진열장 공명 필살기
        ["portal:roll"] = "cursor_tap",
        ["portal:skill"] = "overclock_on",
        ["portal:aegis_raised"] = "uv_defect_reveal",
        ["portal:aegis_broken"] = "aegis_break",
        ["portal:gear_wear_warning"] = "supply_low",
        ["portal:gear_worn_out"] = "forge_fail",
        ["combat:midboss_arrived"] = "midboss_horn",  -- 중간 보스 출현 경고
        ["combat:charge_started"] = "forge_charge",   -- 중간급 포격술사가 균열탄을 모은다
        ["combat:bolt_hit"] = "forge_dud",            -- 균열탄이 방벽에 꽂힘
        ["combat:charge_broken"] = "forge_overclock_ok", -- 주인공의 일격이 충전을 끊음
        -- '스승의 흔적' 캠페인 (systems/MasterTrace · systems/DayCycle — 포탈 결투는 위 portal:*, 조종 master_toll 은 PortalBattleState)
        ["appraisal:seal_revealed"] = "seal_clue_found",      -- UV 렌즈 아래 스승의 은빛 인장: 맑은 은빛 종 + 유리 반짝임
        ["master:journal_unlocked"] = "seal_stamp",           -- 스승의 수기 한 편이 열림: 밀랍·양피지 도장
        ["master:seal_lit"] = "flaw_found",                   -- 봉인 공명 슬롯 점화: 딸깍 + 맑은 울림 (꺼짐은 화면 연출만)
        ["master:array_complete"] = "forge_overclock_ok",     -- 봉인진 4칸 완성: 웅장한 모루 타격 + 장조 종소리
        ["calendar:interference_rose"] = "intro_thunder",     -- 새 달 아침 포탈 간섭 상승: 인트로의 마나 폭풍 천둥
        ["ui:chain_burst"] = "chain_burst",                   -- 밤 연쇄 처치 폭발 (ui/ChainCounter)
        ["ui:absorb_pull"] = "absorb_pull",                   -- 흡수 재료가 빨려 들기 시작 (ui/AbsorbSelect)
        ["evolution:absorbed"] = "absorb_land",               -- 재료 하나가 기준 무기에 흡수됨
        ["evolution:mended"] = "absorb_land",                 -- 같은 유물 흡수 → 내구도 수선
        ["monster:hex_thrown"] = "buff_cast",                 -- 등급 몬스터의 진열장 끈끈이 · 저주 낙인 투척
        ["item:shattered"] = "forge_shatter",                 -- 어려움 이상: 내구도 0% 유물 · 장비가 부서짐
        ["monster:skill_cast"] = "buff_cast",                 -- 몬스터 버프 스킬 시전 (systems/MonsterBuffs)
        ["monster:shield_broken"] = "shield_break",           -- 1회 방어막이 타격을 막고 깨짐
        ["monster:buff_dispelled"] = "shield_break",          -- 저스트 가드로 보스 버프 해제
    },
}

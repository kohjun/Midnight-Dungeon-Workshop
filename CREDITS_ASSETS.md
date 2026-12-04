# Third-Party Commercial / CC0 Asset Credits

이 문서는 **심야 던전 공방 (Midnight Dungeon Workshop)** 의 `assets/sfx_custom/`, `assets/ui/`, `assets/vfx/` 에 통합된 외부 무료·상용 라이선스 에셋 팩의 출처와 라이선스 조건을 기록합니다.
모든 팩은 상업적 PC 게임 배포(Steam 포함)를 허용하며, 저작권 불분명 AI 음성(`assets/voices/`)은 빌드 및 런타임에서 제거되었습니다. `assets/sfx_custom/` 의 효과음 78종 · 밤 배경음 1곡과 `assets/bgm/` 의 인트로 · 엔딩 배경음 5곡 · 앰비언스 3종(`.ogg`)은 프로젝트 소유자의 유료 ElevenLabs 계정으로 생성한 AI 효과음 · 음악입니다 (아래 표). 인트로 · 엔딩 영상(`assets/video/`)은 프로젝트 소유자 원화를 three.js 로 연출해 구운 것입니다 (아래 4절).

## 1. 효과음 (`assets/sfx_custom/`)

| 팩 이름 | 제작자 | 출처 URL | 라이선스 | 크레딧 표기 | 사용 슬롯 |
|---|---|---|---|---|---|
| **Impact Sounds** | Kenney | https://kenney.nl/assets/impact-sounds | CC0 1.0 Universal (Public Domain) | 선택 (권장) | `cursor_tap`, `blind_buy_multi_defect` (heavy bell 레이어), `shield_break` (glass 레이어) |
| **RPG Audio** | Kenney | https://kenney.nl/assets/rpg-audio | CC0 1.0 Universal (Public Domain) | 선택 (권장) | `guest_greet_1`, `guest_greet_2`, `shoot_thrust` |
| **Interface Sounds** | Kenney | https://kenney.nl/assets/interface-sounds | CC0 1.0 Universal (Public Domain) | 선택 (권장) | `guest_caught`, `shoot_bow` (pluck 레이어) |
| **Shapeforms Audio Free Sound Effects** | Shapeforms Audio | https://shapeforms.itch.io/shapeforms-audio-free-sfx | Royalty-Free Commercial License | 불필요 (감사의 뜻으로 표기) | `parry_clang`, `shoot_bullet`, `shoot_laser`, `monster_hit`, `shoot_blade`, `shoot_bow` (whoosh 레이어), `shoot_gun`, `shoot_spell`, `shoot_blunt`, `blind_buy_multi_defect` (glitch · impact 레이어), `buff_cast`, `shield_break` (shield deactivate 레이어) |
| **ElevenLabs Sound Effects v3** (AI 생성, 2026-12-02 · 12-03) | 프로젝트 소유자 계정으로 생성 (ElevenLabs Creator 유료 플랜) | https://elevenlabs.io/sound-effects | ElevenLabs 이용 약관 — 유료 플랜 생성물의 상업적 이용 허용 | 불필요 | `ui_click`, `flaw_found`, `chain_burst`, `forge_charge`, `forge_heat`, `forge_strike`, `forge_success`, `forge_overclock_ok`, `forge_breakthrough`, `forge_fail`, `forge_dud`, `forge_crack`, `forge_shatter`, `resonance_burst`, `guest_footsteps_out`, `supply_low`, `midboss_horn`, `overclock_on`, `intro_thunder`, `title_thunder`, `iris_brass`, `shutter_slam`, `bolt_unlock`, `sign_creak`, `seal_clue_found`, `master_toll`, `aegis_break`, `absorb_pull`, `absorb_land`, `grade_reveal_rare`, `grade_reveal_unique`, `grade_reveal_legendary`, 몬스터 처치음 21종 `kill_<몬스터 id>`, 몬스터 피격음 21종 `hit_<몬스터 id>`, 인트로 시네마틱 `portal_open`, `barrier_rise`, `parchment_unroll`, `quill_scratch` (2026-12-04) (프롬프트 · 가공 `tools/process_eleven_sfx.py`), 앰비언스 루프 `assets/bgm/rain_ambience.ogg`, `hearth_ambience.ogg`, `wind_ambience.ogg` (2026-12-04, Loop On — 크기 맞춤 `tools/process_eleven_music.py --whole`) |
| **ElevenLabs Music v2.5** (AI 생성, 2026-12-03) | 프로젝트 소유자 계정으로 생성 (ElevenLabs Creator 유료 플랜) | https://elevenlabs.io/music | ElevenLabs 이용 약관 — 유료 플랜 생성물의 상업적 이용 허용 | 불필요 | `night_bgm` (밤 전투 배경음 — 프롬프트 · 루프 가공 `tools/process_eleven_music.py`), 인트로 · 엔딩 배경음 `assets/bgm/intro_calm_bgm.ogg`, `intro_storm_bgm.ogg`, `intro_rise_bgm.ogg`, `ending_bright_bgm.ogg`, `ending_dark_bgm.ogg` (2026-12-04) |

> Steam 에 올릴 때는 이 AI 생성 효과음 · 음악을 Steamworks 의 콘텐츠 설문 "AI 생성 콘텐츠 공개(사전 생성)" 항목에 적어야 한다.

## 2. 9-슬라이스 UI 스킨 (`assets/ui/`)

| 팩 이름 | 제작자 | 출처 URL | 라이선스 | 크레딧 표기 | 사용 슬롯 |
|---|---|---|---|---|---|
| **자체 생성 (먹선 스킨)** | 이 프로젝트 (`tools/generate_ui_skin.py`) | 없음 | 게임과 같은 라이선스 | 불필요 | `btn_normal.png`, `btn_hover.png`, `btn_pressed.png`, `btn_disabled.png`, `bar_frame.png`, `bar_fill.png`, `divider.png` |
| **원화 스킨 8종** | 프로젝트 소유자 제공 원화 (`assets/sheets/ui_skin_sheet.png` → `tools/process_ui_skin_sheet.py`) | 없음 | 게임과 같은 라이선스 | 불필요 | `skin/panel_iron.png`, `skin/panel_ledger.png`, `skin/btn_wax_primary.png`, `skin/gauge_frame.png`, `skin/btn_iron_secondary.png`, `skin/slot_weapon.png`, `skin/tab_active.png`, `skin/tab_inactive.png` (둘째 시트 `ui_skin_sheet_2.png`) |
| **Fantasy UI Borders** | Kenney | https://kenney.nl/assets/fantasy-ui-borders | CC0 1.0 Universal (Public Domain) | 선택 (권장) | `parchment_card.png` (테두리) |
| **UI Pack: RPG Expansion** | Kenney | https://kenney.nl/assets/ui-pack-rpg-expansion | CC0 1.0 Universal (Public Domain) | 선택 (권장) | `parchment_card.png` (양피지 바탕) |

## 3. 2D 전투 VFX 스프라이트 시트 (`assets/vfx/`)

| 팩 이름 | 제작자 | 출처 URL | 라이선스 | 크레딧 표기 | 사용 시트 |
|---|---|---|---|---|---|
| **SEAMPROOF Free VFX Sampler** | SEAMPROOF | https://seamproof.itch.io/free-vfx-sampler | Perpetual Commercial Free (No AI) | 불필요 (감사의 뜻으로 표기) | `slash.png` (`04_slash_arc`), `roll_dust.png` (`01_landing_dust`), `impact_fire.png` (`03_ember_puff`) |
| **Particle Pack** | Kenney | https://kenney.nl/assets/particle-pack | CC0 1.0 Universal (Public Domain) | 선택 (권장) | `hit_spark.png`, `anvil_spark.png`, `parry_flash.png`, `impact_ice.png`, `impact_lightning.png`, `impact_void.png`, `boss_slam.png` |

## 4. 코드 라이브러리 (`lib/`)

| 라이브러리 | 제작자 | 출처 URL | 라이선스 | 크레딧 표기 | 사용처 |
|---|---|---|---|---|---|
| **moonshine** (commit `d39271e`, 2019-02-01) | Matthias Richter (vrld) | https://github.com/vrld/moonshine | MIT (`init.lua`) · 효과 셰이더 파일은 각자 퍼블릭 도메인 고지 | 필수 (MIT 고지 동봉) | `lib/moonshine/` — 화면 후처리 `ui/PostFx` (glow · chromasep · colorgradesimple · vignette). 원본 코드 수정 없음, 라이선스 원문 `lib/moonshine/LICENSE` |
| **three.js** (r174, 개발 도구 — 배포하지 않음) | three.js authors (mrdoob 외) | https://github.com/mrdoob/three.js | MIT (원문 `tools/cinematics/vendor/THREE-LICENSE`) | 불필요 (코드를 배포하지 않는다) | `tools/cinematics/` — 프로젝트 원화로 인트로 · 엔딩 연출을 렌더해 `assets/video/*.ogv` 로 굽는다 (`render.mjs`), 게임은 영상만 재생 |

## 5. 배포 참고

- `tools/build_windows.ps1` 빌드 시 본 문서는 배포 폴더의 `licenses/CREDITS-ASSETS.md` 로 함께 복사됩니다.
- `lib/moonshine/LICENSE` 는 `.love` 안에 그대로 들어가고, 배포 폴더의 `licenses/MOONSHINE-LICENSE.txt` 로도 복사됩니다.
- 모든 원본 팩은 개발용 읽기 전용 폴더(`_raw_packs/`)에만 보관되며 배포 빌드에는 가공된 최종 에셋만 포함됩니다.

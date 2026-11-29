# Third-Party Commercial / CC0 Asset Credits

이 문서는 **심야 던전 공방 (Midnight Dungeon Workshop)** 의 `assets/sfx_custom/`, `assets/ui/`, `assets/vfx/` 에 통합된 외부 무료·상용 라이선스 에셋 팩의 출처와 라이선스 조건을 기록합니다.
모든 팩은 상업적 PC 게임 배포(Steam 포함)를 허용하며, 저작권 불분명 AI 음성(`assets/voices/`)은 빌드 및 런타임에서 제거되었습니다.

## 1. 효과음 (`assets/sfx_custom/`)

| 팩 이름 | 제작자 | 출처 URL | 라이선스 | 크레딧 표기 | 사용 슬롯 |
|---|---|---|---|---|---|
| **Impact Sounds** | Kenney | https://kenney.nl/assets/impact-sounds | CC0 1.0 Universal (Public Domain) | 선택 (권장) | `cursor_tap`, `blind_buy_multi_defect` (heavy bell 레이어), `shield_break` (glass 레이어) |
| **RPG Audio** | Kenney | https://kenney.nl/assets/rpg-audio | CC0 1.0 Universal (Public Domain) | 선택 (권장) | `guest_greet_1`, `guest_greet_2`, `shoot_thrust` |
| **Interface Sounds** | Kenney | https://kenney.nl/assets/interface-sounds | CC0 1.0 Universal (Public Domain) | 선택 (권장) | `guest_caught`, `shoot_bow` (pluck 레이어) |
| **Shapeforms Audio Free Sound Effects** | Shapeforms Audio | https://shapeforms.itch.io/shapeforms-audio-free-sfx | Royalty-Free Commercial License | 불필요 (감사의 뜻으로 표기) | `parry_clang`, `shoot_bullet`, `shoot_laser`, `monster_hit`, `shoot_blade`, `shoot_bow` (whoosh 레이어), `shoot_gun`, `shoot_spell`, `shoot_blunt`, `blind_buy_multi_defect` (glitch · impact 레이어), `buff_cast`, `shield_break` (shield deactivate 레이어) |

## 2. 9-슬라이스 UI 스킨 (`assets/ui/`)

| 팩 이름 | 제작자 | 출처 URL | 라이선스 | 크레딧 표기 | 사용 슬롯 |
|---|---|---|---|---|---|
| **Gilded Fantasy UI Kit — LITE** | Pinewick Studio (GildedForge) | https://gildedforge.itch.io/gilded-fantasy-ui-kit-lite-free-sample | Commercial Free (No AI, Blender-rendered) | 선택 (감사의 뜻으로 표기) | `panel_frame.png`, `btn_normal.png`, `btn_hover.png`, `btn_pressed.png`, `btn_disabled.png`, `slot_frame.png`, `bar_frame.png`, `bar_fill.png` |
| **Fantasy UI Borders** | Kenney | https://kenney.nl/assets/fantasy-ui-borders | CC0 1.0 Universal (Public Domain) | 선택 (권장) | `tooltip_frame.png`, `parchment_card.png` (테두리), `divider.png` |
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

## 5. 배포 참고

- `tools/build_windows.ps1` 빌드 시 본 문서는 배포 폴더의 `licenses/CREDITS-ASSETS.md` 로 함께 복사됩니다.
- `lib/moonshine/LICENSE` 는 `.love` 안에 그대로 들어가고, 배포 폴더의 `licenses/MOONSHINE-LICENSE.txt` 로도 복사됩니다.
- 모든 원본 팩은 개발용 읽기 전용 폴더(`_raw_packs/`)에만 보관되며 배포 빌드에는 가공된 최종 에셋만 포함됩니다.

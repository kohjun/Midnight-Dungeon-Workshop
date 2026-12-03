# UI 리디자인 인계 메모 (새 세션용)

## 끝난 것 (0단계)

- 커밋 `4b66d31` (브랜치 `ui-feedback`, 푸시 안 함): 대기 모션, `tools/sprite_pipe.py`, 그때까지 미커밋이던 작업 전부.
- `_research/figma_before/` — 1280x720 "Before" 6장. 다시 뽑기: `lovec . --smoke-test --only ExportUiRef` (`tools/ExportUiRef.lua`).
- `_research/ui_ux_audit.md` — 현재 토큰, 스모크가 의존하는 UI 계약, 화면별 문제.
- `_research/` 는 빌드 화이트리스트 밖이다 (`tools/build_windows.ps1 -DryRun` = MANIFEST OK 672 files).
- 위 세 가지(`ExportUiRef.lua`, `figma_before/`, 감사 문서, 이 메모)는 아직 커밋하지 않았다.

## 막힌 것

- 2단계(Figma MCP 이식)와 3단계(ElevenLabs 오디오)는 0단계 세션에 Figma, ElevenLabs 도구가 없어 시작하지 못했다. 새 세션에서 두 플러그인이 보이는지 먼저 확인한다.
- 2단계는 Figma 링크(디자인 시스템 페이지, 화면 프레임)와 새 스킨 PNG가 있어야 한다. UI 이미지는 사람이 만든다 (CLAUDE.md 마감 원칙 2).

## 시작 전에 정할 것 (감사 문서 4장)

1. 테마 파일: `data/ui.lua` 유지 또는 `data/ui_theme.lua` 신설.
2. 스킨: `assets/ui/` + 기존 11슬롯 유지(그림만 교체) 또는 `assets/ui/skin/` + 새 이름. 유지가 변경이 가장 적다.
3. 글자 하한: 13px 유지 또는 12px 허용 (`tools/SmokeText`가 13px를 검사한다).
4. 계약 선택 진입: 카드 클릭 즉시 시작 유지 또는 선택 후 확정 (시나리오 A2, D 수정 필요).
5. 밤 화면 진열장 패널 폭. 레인의 판정 좌표(`LAYOUT.night.field`, `wall`, `portal`)는 옮기지 않는다.

## 지킬 것

- 버튼 id와 사각형 함수 이름(감사 문서 2장)을 유지하면 레이아웃은 옮겨도 스모크가 통과한다.
- 시각, 타이밍 값은 사람이 `--tune`으로 고른다 (마감 원칙 4). 조절 항목을 `data/tune_schema.lua`에 노출하는 데서 멈춘다.
- 효과음을 바꿀 때 지터 분류는 `data/audio.lua`의 `categories`를 따른다 (마감 원칙 3). 교체 파일은 `assets/sfx_custom/<소리 이름>.ogg`.
- 제안서의 효과음 이름(`ui_click_iron`, `weapon_absorb_pull` 등)은 현재 슬롯 이름과 다르다. 현재 이름: `ui_click`, `absorb_pull`, `absorb_land`, `forge_strike`, `guest_greet_1`, `guest_greet_2`, `guest_caught`, `buff_cast`, `shield_break`. `ui_hover`, 확정음, 장부 넘김음은 슬롯이 없어 새로 만들어야 한다.

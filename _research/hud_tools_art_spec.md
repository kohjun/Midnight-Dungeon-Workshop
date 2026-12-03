# HUD · 도구 원화 규격서

사람이 그려 넣는 원화의 받을 자리와 규격이다. 파일이 없거나 깨졌거나 `--missing-assets`이면 지금의 코드 그림이 그대로 나온다.
받을 자리는 `ui/UiArt`(규격 `data/ui_art.lua`)가 맡고, 기존 파일 교체 항목은 같은 이름으로 덮어쓰면 된다.

## 공통 규칙

- 배경: 단색 어두운 바탕(예: `#121014` 근처). 그림의 먹선보다 차가운 색이어야 하고, 배경 노이즈는 채널 차 6 이하.
- 외곽 먹선 `#120E0B`은 닫혀 있어야 한다. 바깥 경계에서만 배경을 지우므로, 먹선이 끊기면 안쪽 어두운 면까지 뚫린다.
- 부품 사이 간격: 칸 폭의 8% 이상. 그림자나 빛번짐을 배경에 깔지 않는다.
- 최종 PNG는 RGBA. 아래 "최종 해상도"는 도구가 줄여 저장하는 크기이고, 시트는 그 2배 이상으로 그리면 된다.

## 항목 표

| # | 항목 | 파일 경로 | 종류 | 최종 해상도 | 기준점 · 주의 | 받을 자리 |
|---|---|---|---|---|---|---|
| 1 | HUD 상태 칩 틀 | `assets/ui/hud/chip_frame.png` | 신규 · 9-슬라이스 | 가로 192 (높이 약 96) | 모서리 장식은 네 귀퉁이 28px 안. 가운데는 평평한 어두운 면(숫자가 올라간다). 여백은 `data/ui_art.lua`의 `hud_chip.nine` | `ui/HudStatus` 칩 3개 |
| 2 | 가운데 시계 판 | `assets/ui/hud/clock_plate.png` | 신규 · 9-슬라이스 | 가로 536 (높이 약 112) | 판과 테두리만. 달력 · 일수 · 해/달 · 낮/밤 색 선은 코드가 그 위에 그린다. 좌우 40px · 상하 36px 안에 장식 | `ui/HudStatus.badge` |
| 3 | 진열장 잠금 자물쇠 | `assets/ui/tools/grid_lock.png` | 신규 · 한 장 | 128x128 | 가운데 정렬. 칸 변의 46% 크기로 그린다(`grid_lock.fit`) | `ui/GridView` 봉인 칸 |
| 4 | UV 스캐너 타일 아이콘 | `assets/ui/tools/icon_uv.png` | 신규 · 한 장 | 128x128 | 가운데 정렬. 버튼 틀 위에 약 42px로 얹힌다. 비활성일 때는 코드가 어둡게 한다 | `ui/Button` 도구 타일 |
| 5 | 세척 브러시 타일 아이콘 | `assets/ui/tools/icon_brush.png` | 신규 · 한 장 | 128x128 | 4번과 같다 | `ui/Button` 도구 타일 |
| 6 | 세척 브러시 커서 | `assets/ui/tools/brush_cursor.png` | 신규 · 한 장 | 긴 변 256 | **세로로 선 붓, 털이 아래.** 닿는 점 = 맨 아래 털 끝. 도구가 `data/art.lua`의 `brush_cursor.hot_x · hot_y`에 재서 적는다. 화면 크기 96px · 기울기 -0.6rad도 그 표에 있다 | `ui/BenchTools` |
| 7 | 과부하 레버 OFF | `assets/ui/tools/ui_lever_off.png` | 신규 · 통짜 | 가로 260 (130x136 칸의 2배 → 260x272) | 손잡이 위(해제), 경고등 꺼짐. ON과 **같은 캔버스 크기 · 같은 받침 위치** | `ui/OverclockLever` |
| 8 | 과부하 레버 ON | `assets/ui/tools/ui_lever_on.png` | 신규 · 통짜 | 7번과 같다 | 손잡이 아래(가동), 경고등 켜짐. 두 장이 다 있어야 쓴다. 증기 · 떨림 · 전환 흔들림은 코드 | `ui/OverclockLever` |
| 9 | 용광로 모루 | `assets/sprites/ui_anvil.png` | 교체 | 가로 272 (지금 272x138) | 뿔은 왼쪽, 작업면은 오른쪽. 바꾼 뒤 `data/art.lua`의 `anvil.face_top`(작업면 윗선 · 높이 대비) · `face_cx`(작업면 가운데 · 폭 대비) · `face_w`를 다시 잰다 | 기존 |
| 10 | UV 스캐너 커서 | `assets/ui/tools/uv_lens.png` | 교체 | 512x512 | 유리 안쪽도 배경과 같은 단색으로 둔다(구멍으로 뚫는다). 유리 중심 · 반지름은 도구가 재서 `data/art.lua`의 `uv_lens`에 적는다. 원본은 `assets/sheets/uv_lens.png` 한 장 | 기존 |
| 11 | 방벽 아이콘 | `assets/sprites/icon_ward.png` | 교체 | 긴 변 176 | 가운데 정렬. HUD에서 약 34px로 줄어드니 굵은 실루엣 | 기존 |
| 12 | 결계 유지비 아이콘 | `assets/sprites/icon_tribute.png` | 교체 | 긴 변 176 | 11번과 같다 | 기존 |
| 13 | 골드 아이콘 | `assets/sprites/icon_gold.png` | 교체 | 긴 변 176 | 용광로 비용 칩에도 쓰인다 | 기존 |
| 14 | 연마석 아이콘 | `assets/sprites/icon_stone.png` | 교체 | 긴 변 176 | 용광로 비용 칩에도 쓰인다 | 기존 |
| 15 | 달력 아이콘 | `assets/sprites/icon_calendar.png` | 교체 | 긴 변 176 | 시계 판 왼쪽에 34px로 그린다 | 기존 |

## 권장 시트 배치

시트 두 장으로 나눈다. 칸은 같은 크기의 격자이고, 그림은 칸 가운데에 둔다. 빈 칸은 건너뛰므로 일부만 채워 넘겨도 된다.

### 시트 A — 아이콘과 낱개 그림 (4열 x 3행, 권장 2000x1500)

| | 1열 | 2열 | 3열 | 4열 |
|---|---|---|---|---|
| 1행 | 방벽 아이콘 | 결계 유지비 아이콘 | 골드 아이콘 | 연마석 아이콘 |
| 2행 | 달력 아이콘 | 진열장 자물쇠 | UV 타일 아이콘 | 브러시 타일 아이콘 |
| 3행 | 브러시 커서 (세로, 털 아래) | 모루 | 비움 | 비움 |

```powershell
python tools\process_ink_ui_art.py --hud-icons assets\sheets\hud_icons_sheet.png
```

### 시트 B — 틀과 레버 (2열 x 2행, 권장 2000x1200)

| | 1열 | 2열 |
|---|---|---|
| 1행 | HUD 칩 틀 | 시계 판 |
| 2행 | 레버 OFF | 레버 ON |

```powershell
python tools\process_ink_ui_art.py --hud-frames assets\sheets\hud_frames_sheet.png
```

틀 안쪽 면이 배경과 같은 색이어도 먹선으로 닫혀 있으면 남는다. 칩 틀과 시계 판은 안쪽 면을 배경보다 조금 밝게(`#242126` 근처) 칠하는 편이 안전하다.

UV 커서는 시트 A의 UV 타일 아이콘 칸에서 함께 만든다. 도구가 칠해진 유리를 뚫어 `assets/ui/tools/uv_lens.png`로 저장하고 유리 중심 · 반지름을 `data/art.lua`에 적는다.

## 도구가 하는 일

1. 빈 띠로 줄을 나눈 뒤 줄마다 따로 칸을 나눈다(줄마다 그림 폭이 달라도 된다).
2. 칸 테두리에서 배경색을 flood-fill로 지운다. 아이콘 시트는 그림에 갇힌 배경색 구멍(자물쇠 고리 안)도 뚫는다. 소프트 매트 1단계와 먹색 프린지 제거를 거친다.
3. 콘텐츠 상자로 자른다. 정사각 항목(3 · 4 · 5번)은 사방 7% 여백을 두고 가운데에 놓는다.
4. 표의 최종 해상도로 줄여 저장한다(알파를 미리 곱해 리샘플).
5. 레버 두 장은 받침 판 왼쪽 위를 기준으로 같은 캔버스에 맞춘다.
6. 브러시 커서는 저장된 PNG에서 털 끝을 재 `data/art.lua`에 적는다. `--no-art-sync`를 주면 적지 않는다.

## 넣은 뒤 확인

- `love . --tune`으로 켜서 화면을 본다. 칩 틀과 시계 판의 여백은 `data/ui_art.lua`의 `nine` 값을 고친다.
- 자물쇠 · 도구 아이콘 크기는 `data/ui_art.lua`의 `fit`, 브러시 커서 크기 · 기울기는 `data/art.lua`의 `brush_cursor`.
- `lovec . --smoke-test --only SmokeUiArt`가 받을 자리 자체를 검사한다(임시 PNG 사용, 실제 파일과 무관).

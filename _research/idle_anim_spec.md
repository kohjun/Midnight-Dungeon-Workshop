# 대기(Idle) 생동감 그림 규격

주인공, 몬스터, 엘리나, 손님 4종이 가만히 있을 때의 움직임. 세 단계로 동작한다.

1. **대기 격자 시트**가 있으면 그 시트를 돌린다.
2. 시트가 없으면 **정지 원화 + 부분 흔들림 셰이더** (머리카락, 망토, 옷자락만 흔든다).
3. 엘리나와 손님은 그 위에 **눈 깜빡임 패치**를 겹친다.

그림 전체를 위아래로 늘였다 줄이는 호흡은 쓰지 않는다. 파일이 하나도 없어도 게임은 2번(마스크 없는 기본 보호 규칙)으로 돈다.

규격 값은 `data/idle_anim.lua`, 로더는 `ui/SheetAtlas`, 초상 쪽 연결은 `ui/PortraitAnim`, 밤 레인 쪽은 `ui/SheetBodies`.

## 1. 대기 시트

| 종류 | 파일 | 시트 id | 권장 칸 | 격자와 프레임 | fps | 기준점 |
|---|---|---|---|---|---|---|
| 주인공 | `assets/anim/hero/idle.png` | `hero_stand` | 256px (192 가능) | 6x6 36프레임 (4x4 16 가능) | 12 | 발바닥 가운데, 칸 높이의 93.75% |
| 몬스터 | `assets/anim/monsters/<원화 id>_idle.png` | `<원화 id>_idle` | 256px (192 가능) | 6x6 36프레임 (4x4 16 가능) | 12 | 발바닥 가운데, 칸 높이의 93.75% |
| 엘리나 | `assets/anim/npcs/elina_idle.png` | `elina_idle` | 320px (256 가능) | 4x4 16프레임 | 8 | 칸 바닥 가운데 |
| 엘리나 표정 | `assets/anim/npcs/elina_<mood>_idle.png` | `elina_<mood>_idle` | 320px | 4x4 16프레임 | 8 | 칸 바닥 가운데 |
| 손님 | `assets/anim/guests/<손님 id>_idle.png` | `guest_<손님 id>_idle` | 320px (256 가능) | 4x4 16프레임 | 8 | 칸 바닥 가운데 |

- 칸 순서는 왼쪽 위가 1번, 오른쪽으로, 다음 줄.
- 칸 크기는 자유다. 시트 너비가 `cols`로, 높이가 `rows`로 나누어떨어지면 된다. 너비는 4096px 이하.
- 격자나 프레임 수가 기본값과 다르면 `data/idle_anim.lua`의 그 시트 줄에 `cols`, `rows`, `frame_count`, `fps`를 적는다. `tools/sprite_pipe.py`가 붙여 넣을 줄을 출력한다.
- 첫 프레임과 마지막 프레임이 이어지는 루프여야 한다.
- 방향: 주인공은 오른쪽(포탈), 몬스터는 왼쪽(방벽), 엘리나는 오른쪽(업무 패널)을 본다. 손님은 **화면에 보일 방향 그대로**(왼쪽, 주인장 쪽) 그린다. 손님 시트는 코드가 뒤집지 않는다.
- 엘리나 mood: `present`(안내), `thanks`(감사). 없으면 `elina_idle`을 쓴다.
- 손님 id: `bern`, `rina`, `ellen`, `thorin`, `kain`, `cedric`.
- 몬스터 원화 id: `goblin`, `slime`, `skeleton`, `ogre`, `shield_bearer`, `shadow_assassin`, `mid_rusher`, `mid_tank`, `mid_artillery`, `gatekeeper_golem`, `greed_raider`, `abyss_necromancer`, `rift_lord`. 중간 보스 4종은 기본 몬스터 원화를 다시 쓴다.

구도:

- 주인공과 몬스터: 전신. 발이 모든 프레임에서 같은 땅선을 밟는다.
- 엘리나: 카운터 위로 보이는 전신 또는 무릎 위. 칸 바닥이 카운터 아래로 가려지는 자리다.
- 손님: 원형 초상에 들어갈 얼굴과 어깨. 칸 바닥 가운데가 원의 아래 끝에 온다. 얼굴은 칸 가운데 위쪽.

언제 재생되나:

- 주인공: 이동, 공격, 방어가 아닐 때. `hero/idle.png`가 있으면 예전 `hero_idle.png`보다 먼저 쓴다.
- 몬스터: 서 있을 때(방벽에 붙어 다음 타격을 기다리는 동안, 포격술사가 멈춘 자리). 걷기 시트가 없어도 대기 시트만으로 동작한다.
- 엘리나: 길드 창이 열려 있는 동안 항상.
- 손님: 손님이 카운터에 있는 동안 항상.

## 2. 흔들림 마스크 (선택)

`assets/anim/masks/<원화 이름>_mask.png`

- 원화와 **같은 크기, 같은 구도**의 흑백 PNG.
- 흰색 = 흔들 곳(머리카락 끝, 망토, 옷자락), 검정 = 고정(얼굴, 몸통, 발). 회색은 그만큼 약하게.
- 경계는 4~8px 정도 부드럽게 번지게 칠한다. 딱 끊기면 경계가 찢어져 보인다.
- 원화 이름은 `assets/sprites/`의 파일 이름이다: `protagonist_idle`, `protagonist_attack`, `protagonist_block`, `goblin`(몬스터 원화 id), `elina_idle`, `elina_present`, `elina_thanks`, `adventurer_bern` 등.

마스크가 없으면 기본 보호 규칙을 쓴다: 그림 가장자리와 위쪽만 흔들고, 얼굴 원과 바닥 쪽은 고정한다. 종류별 값은 `data/idle_anim.lua`의 `sway.kinds`.

## 3. 눈 깜빡임 패치 (선택, 엘리나와 손님)

`assets/anim/blink/<원화 이름>_blink.png`

- 원화와 **같은 크기**의 투명 PNG. 감은 눈(눈꺼풀과 속눈썹) 부분만 그리고 나머지는 완전 투명.
- 눈 주변 피부색으로 뜬 눈을 덮고 그 위에 감은 눈 선을 그린다.
- 2.4~5.2초마다 0.12초 동안 겹쳐 그린다. 가끔 연달아 두 번.
- 원화 이름 예: `elina_idle_blink.png`, `adventurer_rina_blink.png`.
- 대기 시트가 있는 초상은 시트 안에 깜빡임을 그려 넣는다(패치는 정지 원화에만 쓴다).

## 4. 변환 도구

```
python tools/sprite_pipe.py <입력 시트.png 또는 루프.mp4> --preset hero|monster|elina|guest [옵션]
```

| 옵션 | 뜻 |
|---|---|
| `--id` | 몬스터 원화 id 또는 손님 id |
| `--mood` | 엘리나 표정 변형 (`present`, `thanks`) |
| `--grid 6x6` | 입력 시트의 격자 |
| `--frames 16` | 출력 프레임 수 (36 = 6x6, 16 = 4x4) |
| `--select even\|motion` | 균등 추출 또는 변화량 기준 추출 |
| `--cell 256` | 출력 칸 크기 |
| `--bg` | 배경색 (`green`, `magenta`, `blue`, `#RRGGBB`). 생략하면 테두리에서 감지 |
| `--tolerance 110` | 배경으로 볼 색 거리 |
| `--crop-edges 1` | 가장자리 깎기(px) |
| `--outline 1 --outline-color #120E0B` | 먹선 보강 |
| `--out`, `--preview-dir` | 출력 경로 |
| `--self-test` | 합성 시트로 자체 검사 |

산출물: 게임용 시트 PNG(기본 위치는 위 표의 경로), `data/idle_anim.lua`에 붙일 Lua 줄, 어두운 배경(#121014) 미리보기 WebP와 GIF(`_research/anim_previews/`, 빌드에서 빠진다).

초록 피부 몬스터는 마젠타 배경으로 뽑는다. 영상 입력은 OpenCV가 필요하다.

## 5. 확인

- `love . --tune` 손맛 탭의 "생동감 (Idle Motion)" 그룹: 켜기/끄기, 강도, 속도, 폭. [테스트]는 인식된 시트 수, 셰이더 상태, 마스크 수, 깜빡임 패치 수를 알려 준다.
- `lovec . --smoke-test --only SmokeIdleAnim --shots`: `smoke_idle_*.png`.

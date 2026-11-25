# 상점 페이지 · 트레일러 초안 (Midnight Dungeon Workshop)

스팀 상점 페이지 · 넥스트 페스트 · SNS 소개에 그대로 붙일 문구와, 트레일러를 찍는 순서. 게임 안 UI 문구가 아니라 마케팅 문구다.
훅은 하나만 앞세운다 — 28노드 트리 · 3일 의뢰 · 포탈 결투 같은 부가 시스템은 첫 화면에서 말하지 않는다.

## 한 줄 훅

- **ko**: 낮엔 가짜 유물을 감정해 싸게 사들이고, 밤엔 그 진열장이 포탑이 된다.
- **en**: By day, catch forged relics and buy them cheap. By night, your display case becomes the turret line.

## 짧은 설명 (Steam short description — 300자 이내)

- **ko**: 던전 포탈 옆 작은 감정 공방. 낮에는 UV 렌즈로 위조 인장과 숨은 저주를 잡아내 유물을 싸게 사들이고, 용광로에서 +10까지 강화를 건다. 밤이 되면 5x5 진열장의 무기들이 마력 도선으로 이어져 몰려오는 마물에게 일제 사격을 퍼붓는다. 매달 말일 결계 유지비를 못 내면 끝.
- **en**: A tiny appraisal shop next to a dungeon portal. By day, sweep a UV lens to expose forged seals and hidden curses, buy relics cheap and gamble them up to +10 at the forge. By night, the weapons on your 5x5 display case link up and unload on the horde. Miss the monthly ward fee and you're evicted.

## 핵심 특징 (키워드 위주)

- UV 감정 — 위조 인장 · 숨은 저주 · 균열을 잡으면 매입가가 깎인다
- 5x5 진열장 = 밤의 포탑 — 이웃 칸끼리 증폭, 연쇄 처치 ×N
- 용광로 +1 ~ +10 — 연마석 도박, +5 · +8 · +10 돌파 각성 3택1
- 매달 말일 결계 유지비 — 못 내면 즉시 퇴거
- 계약 5장 · 120일 사계절 · 포탈 1:1 보스전 · 심연 무한 모드 (본편)
- 한국어 · English

## 태그 · 비교작

- 태그: Roguelite, Shop Keeper, Tower Defense, Auto Battler, Deckbuilding-like synergy, Management, Pixel/Hand-drawn 2D, Singleplayer
- 비교작(소개 · 기자 메일): *Recettear* · *Moonlighter*(상점 경영) × *Dome Keeper*(낮 준비 · 밤 방어) × *Backpack Battles*(격자 인접 시너지)

## 무료 체험판

- `powershell -ExecutionPolicy Bypass -File tools\build_windows.ps1 -Demo` → `dist/MidnightDungeonWorkshopDemo/`
- 견습 30일 계약만 (나머지 계약 카드 = "본편" 잠금) · 심연 무한 모드 · 스팀 도전과제 없음 · 체험판 완료 화면에 본편 키워드 + [본편 상점]
- [본편 상점] 주소는 `data/edition.lua` 의 `store_url` (비면 버튼을 숨긴다)
- 밸런스 시뮬(견습, AI): 승리 90% · 30일 안에 첫 +5 · 첫 각성 98%(중앙값 14일) · 연쇄 폭발 100%(첫 폭발 중앙값 9일) · 10 · 20 · 30일 대보스 처치 99 · 99 · 91%

## 트레일러 — 첫 5초 (훅)

| 초 | 장면 | 찍는 법 |
|---|---|---|
| 0 – 1.5 | UV 렌즈가 유물을 훑자 가짜 길드 인장이 붉게 터진다 · 매입가가 깎인다 | `love . --capture day` → `1` → 유물 위에서 누른 채 훑기 |
| 1.5 – 2.5 | 진열장에 무기를 툭 내려놓는다 (시너지 숫자 ×1.4 가 뜬다) | 같은 장면에서 거치대 · 작업대 유물을 진열장으로 끌기 |
| 2.5 – 3.2 | [영업 마감] → 셔터가 쾅 | `love . --capture night` → `Space` |
| 3.2 – 5 | 도선이 가운데부터 점등 → 25칸이 일제 사격 · "연쇄 ×12" | 같은 장면, 과부하 레버 `Space` · 배속 x1 |

## 트레일러 — 30 ~ 60초

1. 훅 5초 (위)
2. 용광로 +10 잭팟 — `love . --capture forge` → `4` (반드시 성공 · 불멸 각인 · 돌파 섬광)
3. 돌파 각성 3택1 카드 (같은 장면에서 이어서)
4. 월말 대보스 (골렘 거미줄 · 약탈자) — 평소 플레이 녹화
5. 결계 유지비 경고 띠 → 납부 / 퇴거 화면
6. 본편: 포탈 결투 공명 필살기 — `love . --portal master` → `Space` → 게이지를 채우고 `F`
7. 엔드 카드: 한 줄 훅 + 위시리스트

녹화 전: 설정 → 화면 흔들림 100% · 배속 x1 · 창모드 1280x720 또는 전체화면 1920x1080. `--tune` 을 함께 켜지 말 것 (오른쪽 위 [TUNE] 버튼이 찍힌다).

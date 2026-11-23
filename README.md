# 심야 던전 공방 (Midnight Dungeon Workshop)

던전 포탈 옆 작은 감정 공방을 지키는 2D 로그라이크 — **LÖVE(Love2D) 11.5 + LuaJIT**, PC 싱글플레이, 한국어 / English.

낮에는 모험가가 가져온 유물을 UV 렌즈로 감정하고, 닦고, 용광로에서 +10까지 강화하는 도박을 합니다. 밤에는 5x5 공명 진열장에 놓은 무기가 포탈에서 몰려오는 몬스터를 막습니다. 매달 말일 던전 관리 길드에 내는 **결계 유지비**를 못 내면 즉시 퇴거입니다.

<!-- 스크린샷: docs/ 폴더에 이미지를 넣고 아래처럼 연결하세요.
![낮 공방](docs/day.png) ![밤 방어](docs/night.png) -->

## 핵심 루프

**감정 → 세척 → 용광로 +10 강화 도박 → 그리드 야간 방어(유물 마모) → 매달 말일 결계 유지비**

- **낮**: 손님은 **[손님 호출]로 부르고 첫 손님부터 골드를 냅니다** — 같은 날 부를수록 비싸지고(25 G → +15 G → 상한 85 G) 다음 날 아침 다시 기본 비용입니다. UV 홀드 스캔으로 위조 등급 · 저주 · 균열을 적발해 싸게 사들이고, 문질러 세척하고, 강화합니다. 매입한 유물은 작업대에 남고, [자동 배치]나 끌기로 무기와 유물은 5x5 진열장에, 방어구는 주인공 4부위 장비창에 놓습니다(임시 거치대 3칸). UV 배터리 · 정화수는 저절로 차지 않습니다 — [길드] 상점에서 사고, 아침 보충 · 처치 드랍은 공방 개조(보급 창고 · 전리품 수습)로 엽니다.
- **밤**: 진열장의 무기가 자동으로 사격하고, 과부하 레버로 연사·수익을 올리는 대신 유물이 빨리 닳습니다. 주인공은 밤이 시작되면 공방 문을 나서서, 감지 범위 안에 들어온 적에게 다가가 근접으로만 치고(원거리 없음) 처치한 자리에서 다음 적을 기다립니다. 장비는 체력 · 공격 · 방어 · 이동속도만 바꾸고, 주인공 · 장비 · 몬스터 툴팁은 심볼과 숫자로 보여 줍니다. 월 중순에는 중간 보스, 월말에는 대보스가 나옵니다.
- **장기전**: 1개월 = 10일. 사계절 효과와 런 사이의 영구 강화(장인 명성)가 있습니다. 상단 바 정중앙에 큰 시계([달력] 27 / 60 · [해/달] 낮/밤)가 있고, 왼쪽부터 방벽 · 결계 유지비 · 골드/연마석이 메뉴 버튼과 같은 결의 칠한 아이콘과 숫자로 보입니다. 상호작용 결과(수락 · 획득 · 납품 등)는 화면 가운데 철판 리본 배너(종류별 메달)로 뜹니다.
- **던전 관리 길드**: 1일차에는 의뢰가 없고, **2일차부터 3일마다**(2 · 5 · 8 …일) 아침에 접수원 엘리나의 길드 창이 스스로 열립니다 — 새 의뢰 3장 중 **하나를 수락해야 창이 닫힙니다**(4분야 — 의뢰 탭 맨 위에 다음 갱신 DAY 와 이번 주기 일정이 보입니다). 기한을 넘기면 보상 골드의 절반을 위약금으로 내고, 모자라면 다음 결계 유지비에 붙습니다. 납품 의뢰는 [납품]을 누르면 거치대 · 작업대에서 넘길 유물을 직접 고릅니다. 맡은 의뢰는 [의뢰] 핀 게시판에서, 26노드 · 77단계의 가지뻗기 공방 개조 트리(보급 · 제련 비용/파괴 방지 · 주인공 방어/이속/공격 가지 포함)는 [공방 개조] 설계도 창에서 봅니다 — 선행 개조를 마치기 전까지 다음 노드는 `???` 로 숨어 있습니다.
- **난이도**: 계약 증서 카드(단계 밀랍 인장 · 먹 글씨)를 골라 시작합니다 — 견습 감정사(30일) · 심야의 브로커(60일) · 그레이븐의 베테랑(120일, 사계절) · 심연의 장물아비(악몽) · 클리어하면 열리는 진엔딩 캠페인. 엔딩 여러 종과 유물 도감 수집 요소가 있습니다.
- 처음 플레이하면 17단계 튜토리얼로 바로 들어갑니다(길드 의뢰 · 길드 상점 안내 포함, 첫 손님은 UV 감정 단계에서 들어옵니다). 안내는 화면 가운데 카드(진행도 · 제목 · 본문)로 뜨고, 설명하는 곳만 밝게 남깁니다.

## 실행

1. [LÖVE 11.5](https://love2d.org/)를 설치합니다 (11.4 이상 호환).
2. 이 저장소를 받아 폴더에서 실행합니다.

```
love .
```

해상도는 1280x720 창이고, 설정에서 전체화면과 언어(한국어 / English)를 바꿀 수 있습니다. 세이브는 운영체제의 LÖVE 저장 폴더(Windows: `%APPDATA%\LOVE\midnight_workshop`)에 만들어집니다.

## 조작

| 키 | 동작 |
|---|---|
| `1` / `2` | UV 스캐너 / 세척 브러시 (우클릭: 도구 해제) |
| `3` / `4` | 유물 매입 / 용광로 강화 |
| `R` | 낮: 손님 호출 (작업대가 비었을 때) |
| `Space` | 낮: 영업 마감(밤 시작) · 밤: 과부하 레버 |
| `Tab` | 밤: 전투 배속 1x → 2x → 3x |
| `ESC` | 모달 닫기 / 시스템 메뉴 |
| 우클릭 (도구 꺼짐) | 칸 위에서 빠른 교체 — 장착 · 벗기 · 진열 |

UV 스캔은 **버튼을 누르고 있는 동안만** 렌즈가 켜집니다. 유물과 방어구는 끌어서 옮깁니다.

## 개발

개발 규칙(아키텍처 · 코딩 규칙 · 데이터/문구 분리 · 검증 절차)은 [`CLAUDE.md`](CLAUDE.md)에 있습니다. 요약:

- 단일 `.lua` 파일 300줄 이하, 전역 변수 금지, 난수는 `core/RNG` 만 사용
- 게임 수치는 `data/` 의 순수 테이블, 화면 문구는 `data/locales/` 의 한/영 키로만
- 에셋이 하나도 없어도 크래시 없이 돌아가야 합니다 (도형 · 무음 폴백)

```
lovec . --smoke-test                    # 린트 + 전 모듈 검증 + 입력 시나리오 (Windows 는 lovec, 그 밖에는 love)
lovec . --smoke-test --shots            # 주요 화면 스크린샷 저장
lovec . --smoke-test --missing-assets   # 에셋 없는 상태 검증 (assets 를 뺀 사본에서)
lovec . --smoke-test --only SmokeForge  # 모듈 하나만
lovec . --balance-sim 100               # 난이도별 밸런스 시뮬레이션 (예: ... 60 veteran)
```

| 폴더 | 내용 |
|---|---|
| `core/` `lib/` | 상태 · 이벤트 버스 · 난수 · 뷰포트 등 인프라와 범용 라이브러리 |
| `states/` | 타이틀 · 난이도 계약서 · 인트로 · 공방 · 엔딩 화면 |
| `systems/` | 게임 규칙 (그리기 없음) — 감정 · 용광로 · 전투 · 달력 · 의뢰 · 저장 · 주인공 장비 등 |
| `ui/` | 렌더링 · 입력 · 연출 |
| `entities/` `data/` | 유물 · 몬스터 클래스 / 수치 · 문구 테이블 |
| `shaders/` | GLSL 셰이더 |
| `tools/` | 스모크 테스트 · 밸런스 시뮬 · 에셋 생성 스크립트 |
| `assets/` | 그림 · 음악 · 효과음 · 글꼴 |

### 에셋 다시 만들기

Python 3 + `pip install pillow numpy` 가 필요합니다.

```
python tools/extract_sprites.py     # assets/sheets 의 원화 시트 → assets/sprites
python tools/generate_audio.py      # 효과음 · 배경음 합성
python tools/generate_voices.py     # 모험가 더빙 (edge-tts, 네트워크 필요 — --procedural 이면 오프라인 합성)
```

## 라이선스

- **소스 코드**: [MIT](LICENSE)
- **에셋**(`assets/`): MIT에 포함되지 않습니다 — [`assets/LICENSE.md`](assets/LICENSE.md) 참고
- **글꼴**: 송명(Song Myung) · Pretendard — SIL OFL 1.1 (`assets/fonts/`에 원문)
- **엔진**: [LÖVE](https://love2d.org/) — zlib 라이선스

---

## English

**Midnight Dungeon Workshop** is a 2D roguelike made with LÖVE 11.5 (LuaJIT). By day you appraise relics brought by adventurers (UV lens, cleaning, a +1~+10 forge gamble); by night the weapons on your 5x5 resonance showcase hold off the portal's monsters. Miss a monthly guild ward fee and you are evicted.

Install [LÖVE 11.5](https://love2d.org/) and run `love .` in this folder. The game supports Korean and English (Settings). Source code is MIT; assets are not covered by that license (see `assets/LICENSE.md`). Development rules and the test workflow are in [`CLAUDE.md`](CLAUDE.md) (Korean).

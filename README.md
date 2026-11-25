# 심야 던전 공방 (Midnight Dungeon Workshop)

던전 포탈 옆 작은 감정 공방을 지키는 2D 로그라이크 — **LÖVE(Love2D) 11.5 + LuaJIT**, PC 싱글플레이, 한국어 / English.

낮에는 모험가가 가져온 유물을 UV 렌즈로 감정하고, 닦고, 용광로에서 +10까지 강화하는 도박을 합니다. 밤에는 5x5 공명 진열장에 놓은 무기가 포탈에서 몰려오는 몬스터를 막습니다. 매달 말일 던전 관리 길드에 내는 **결계 유지비**를 못 내면 즉시 퇴거입니다.

<!-- 스크린샷: docs/ 폴더에 이미지를 넣고 아래처럼 연결하세요.
![낮 공방](docs/day.png) ![밤 방어](docs/night.png) -->

## 핵심 루프

**감정(손님 이력) → 세척 → 용광로 +10 강화 도박 · 무기 흡수 진화 → 그리드 야간 방어(유물 마모) → 매달 말일 결계 유지비**

- **낮**: 손님은 **하루 5명까지** 옵니다 — 아침 첫 손님은 무료로 저절로 찾아오고, 그다음 4명은 [손님 호출]로 부릅니다(100 → 140 → 180 → 220 G). 5명을 다 부르면 "5/5 마감", 다음 날 아침 초기화입니다. UV 홀드 스캔으로 위조 등급 · 저주 · 균열을 적발해 싸게 사들이고, 문질러 세척하고, 강화합니다. 매입한 유물은 작업대에 남고, [자동 배치] · 작업대 **우클릭** · 끌기로 무기와 유물은 5x5 진열장(가득하면 임시 거치대)에, 방어구는 주인공 4부위 장비창에 놓습니다(임시 거치대 3칸). 용광로는 망치를 들어 올린 짧은 정적 뒤 내려찍는 타격 연출(불꽃 · 스파크 · 흔들림 · 성공/돌파/실패 차등 소리)과 함께 결과가 나오고, 유물이 **+5 · +8 · +10 에 처음 닿으면 각성 특성 3장 중 하나를 고릅니다**(무기 10 · 방어구 10 · 유물 8종 — 진열장 전투 · 경제 · 주인공 · 포탈 결투에 실제로 적용, 툴팁 황금 영역에 표시). UV 배터리 · 정화수는 저절로 차지 않습니다 — [길드] 상점에서 사고, 아침 보충 · 처치 드랍은 공방 개조(보급 창고 · 전리품 수습)로 엽니다.
- **밤**: 진열장의 무기가 자동으로 사격하고, 과부하 레버로 연사·수익을 올리는 대신 유물이 빨리 닳습니다. 주인공은 밤이 시작되면 공방 문을 나서 포탈 쪽으로 천천히 전진하며 만나는 마물을 근접으로만 치고(원거리 없음), 주인공을 지나쳐 방벽에 붙어 치는 마물이 생기면 그 마물에게 달려 돌아갑니다(방벽에 붙은 마물은 사라지지 않고 계속 칩니다). 마물은 **날마다 강해집니다** — 새벽 막대의 "위협도 N%"(체력 배율) · 밤 시작 알림 · 몬스터 툴팁으로 보이고, 위협이 오를수록 레인의 마물이 커지고 붉어집니다. 장비는 체력 · 공격 · 방어 · 이동속도만 바꾸고, 주인공 · 장비 · 몬스터 툴팁은 심볼과 숫자로 보여 줍니다. 월 중순에는 중간 보스, 월말에는 대보스가 나옵니다.
- **손님 이력**: 손님 카운터의 **[이력]** 으로 그 모험가의 최근 거래 10회(정상 · 균열 · 저주 · 위조)를 봅니다. 전과가 0이면 언제나 정직한 유물이고, 전과가 쌓일수록 숨은 결함 · 위조 확률이 30 → 50 → 70 → 85%+ 로 오릅니다. UV 로 찾은 저주 · 균열은 제시가에서 10~30% 깎이고, 감정 없이 **[바로 매입]** 하면 산 순간 정체가 드러납니다. 균열 유물은 진열장 상하좌우 이웃을 더 빨리 닳게 하고, 위조품은 화력이 크게 떨어집니다.
- **무기 1~5성 흡수 진화**: 작업대 · 임시 거치대의 무기를 가진 같은 무기(또는 같은 계열 무기) 위로 끌어 놓으면 흡수해 진화 게이지를 채웁니다(+강화 · 각성은 그대로). 1성은 속성 특성이 잠겨 있고, 2성에 풀리며, 3성에 집중 / 확산 분기를 하나 고르고, 4성은 밤에 스스로 시전하는 액티브 스킬, 5성은 두 분기를 모두 얻습니다. 진화 촉매는 포탈 결투 A/S 등급 · 고위 의뢰 · 경매에서 얻습니다. 30일부터는 손님 · 경매에 2 · 3성 무기가 나옵니다.
- **기준 가치 · 길드 경매장**: 유물마다 기준 가치(성급 기본가 + 강화 기대 비용)가 있고 일반 판매는 그 50% 입니다. 길드 창의 **[경매장]** 에서 하루 한 번 [경매 시작]을 누르면 40초 동안 팝니다(2 · 3성 무기 · 고강화 유물 · 촉매) / 삽니다(조건에 맞는 내 유물) 매물이 시세 85~115% 로 올라옵니다 — 창을 닫고 다른 일을 해도 타이머는 흐르고 [길드] 버튼 배지에 남은 초가 보입니다.
- **낮 웨이브 제보**: 작업대 위 왼쪽에 "오늘 밤 제보: 중장갑 우세 · 관통/단일 권장" 같은 한 줄이 뜹니다 — 그날 밤 실제 웨이브 표로 계산한 것이라 밤과 정확히 맞습니다. 올려 두면 예상 마릿수 · 밤 길이 · 위협도 · 구성 비율이 보입니다.
- **딜미터기**: 밤에 배속 버튼 아래 [피해](`G`)를 누르면 진열 유물 · 주인공별 누적 피해 막대그래프가 레인 하늘에 반투명으로 실시간 표시됩니다. 새벽 정산창은 이제 **`Space` 나 [다음 날로] 버튼으로만** 넘어가고(배경 클릭 무시), 그 위 [피해 그래프]로 그 밤의 피해를 자세히 봅니다.
- **돌발 용사**: 낮에 가끔 용사가 찾아와 진열장 유물 하나를 기준 가치의 120~160% 에 사겠다고 합니다(하루 손님 5명과 별개). 수락하면 그 자리에서 골드, 거절하면 유물은 그대로입니다.
- **계약 해금 · 스승의 기록**: 견습 · 브로커 · 베테랑은 처음부터 열려 있고, 그중 하나만 클리어해도 악몽이, 악몽을 클리어하면 5단계 '스승의 흔적'이 열립니다. 계약을 클리어할 때마다 스승이 사라진 이유를 쫓는 기록이 도감의 **[스승의 기록]** 탭에 쌓이고(기본 3계약 = 단서 1편씩, 악몽 = 전부), 새 기록은 탭 배지 · 엔딩 · 결과 화면으로 알려 줍니다.
- **경제**: 진열 유물의 일일 수익은 수익이 큰 12점까지만 전액이고 그 밖의 진열품은 40%만 들어옵니다 — 진열장을 넓힌 후반에 골드가 눈덩이처럼 불어나지 않습니다. 결계 유지비가 임박하면 [영업 마감] 오른쪽에 목표 · 보유 · 부족 금액 띠가 뜹니다.
- **장기전**: 1개월 = 10일. 사계절 효과와 런 사이의 영구 강화(장인 명성)가 있습니다. 상단 바 정중앙에 큰 시계([달력] 27 / 60 · [해/달] 낮/밤)가 있고, 왼쪽부터 방벽 · 결계 유지비 · 골드/연마석이 메뉴 버튼과 같은 결의 칠한 아이콘과 숫자로 보입니다. 상호작용 결과(수락 · 획득 · 납품 등)는 화면 가운데 철판 리본 배너(종류별 메달)로 뜹니다.
- **던전 관리 길드**: 1일차에는 의뢰가 없고, **2일차 아침 첫 의뢰 뒤 4일차부터 3일마다**(2 · 4 · 7 · 10 …일) 아침에 접수원 엘리나의 길드 창이 스스로 열립니다 — 새 의뢰 3장 중 **하나를 수락해야 창이 닫힙니다**(4분야 — 의뢰 탭 맨 위에 다음 갱신 DAY 와 이번 주기 일정이 보입니다). 기한을 넘기면 보상 골드의 절반을 위약금으로 내고, 모자라면 다음 결계 유지비에 붙습니다. 납품 의뢰는 [납품]을 누르면 거치대 · 작업대에서 넘길 유물을 직접 고릅니다. 맡은 의뢰는 [의뢰] 핀 게시판에서, 28노드 · 82단계의 가지뻗기 공방 개조 트리(보급 · 제련 비용/파괴 방지 · 주인공 방어/이속/공격 · 감정 가속 · 자동 판별 보조 가지 포함)는 [공방 개조] 설계도 창에서 봅니다 — 선행 개조를 마치기 전까지 다음 노드는 `???` 로 숨어 있습니다.
- **난이도**: 계약 증서 카드(단계 밀랍 인장 · 먹 글씨)를 골라 시작합니다 — 견습 감정사(30일) · 심야의 브로커(60일) · 그레이븐의 베테랑(120일, 사계절) · 심연의 장물아비(악몽) · 클리어하면 열리는 진엔딩 캠페인. 엔딩 여러 종과 유물 도감 수집 요소가 있습니다.
- **진엔딩 캠페인의 포탈 결투**(30일차 수문장 · 60일차 스승): 주인공이 포탈 안으로 들어가 1:1 로 싸웁니다. 타격 · 스킬 · 특히 **저스트 가드**로 공명 게이지를 채워 `F` 를 누르면, 균열 너머 공방 진열장의 무기들이 황금빛 영체로 떠올라 보스에게 일제히 꽂힙니다 — 진열 무기가 강할수록, 봉인 공명 슬롯이 점화된 칸일수록 셉니다(진열장이 비면 공방 망치 3발). 저스트 가드 순간에는 짧은 슬로모션과 미세 줌이 걸리고, 보스의 탄막 · 보랏빛 구체를 저스트 가드하면 보스에게 되돌아갑니다. 오른쪽 위 스타일 등급(D~S)은 결과 창에 밀랍 도장으로 찍히고 정찰 보상(골드 · 연마석)을 최대 x1.6 올리며, 보스별 최고 등급이 기록됩니다.
- **심연 무한 모드**: 어떤 계약이든 이기면 결과 화면의 **[심연 무한 모드 이어하기]**(`E`)로 같은 공방(진열장 · 강화 · 각성 장비 · 개조 · 골드 · 의뢰)을 계약 마지막 날 다음 날부터 끝없이 이어 갑니다. 밤마다 마물이 가파르게 강해지고(체력 · 방벽 피해 · 중간급 비중), 10일마다 대보스가 오며, 20일마다 낮에 상단 보라 띠를 눌러 **포탈 정예 결전**(강화된 수문장 · 스승)에 도전할 수 있습니다. 상단 시계는 `61일 (무한)` 으로 표시되고, 끝나면 심연 무한 정산(도달 일수 · 신기록 · 처치 · 수익 · 최고 강화 장비)이 뜨며 최고 도달 일수가 기록됩니다(계약서 화면 · 도감).
- **도전과제 24종**: 계약 · 엔딩 · 강화 · 각성 · 공방 개조 · 대보스 · 포탈 결투 · 무한 모드 도전과제가 있습니다(특수 유물 8종은 도전과제로 열립니다). 도감의 [도전과제] 탭에서 달성 여부와 조건을 볼 수 있고, 스팀 버전에서는 같은 도전과제가 스팀에도 기록됩니다(Steamworks 가 없으면 로컬에만).
- 처음 플레이하면 15단계 튜토리얼로 바로 들어갑니다(첫 손님은 UV 감정 단계에서 들어옵니다). 안내는 화면 가운데 카드(진행도 · 제목 · 본문)로 뜨고, 설명하는 곳만 밝게 남깁니다.
- **1 · 2 · 3일차 점진적 해금**: 처음 플레이는 1일차에 핵심 루프(손님 · 감정 · 매입 · 진열 · 강화)만 열리고, 1일차 밤 과부하 레버 → 2일차 아침 [길드] 의뢰 · 상점 · [의뢰] 게시판 → 3일차 아침 방어구 손님 · 주인공 장비창 · [공방 개조]가 길드 접수원 엘리나의 안내와 함께 열립니다(길드가 닫힌 1일차엔 UV · 정화수가 15% 아래로 줄지 않습니다). 계약서의 **[1일차부터 모든 기능 열기]**(F7 — 한 번이라도 클리어한 프로필은 기본 켜짐)로 처음부터 모두 열 수 있습니다.

## 실행

1. [LÖVE 11.5](https://love2d.org/)를 설치합니다 (11.4 이상 호환).
2. 이 저장소를 받아 폴더에서 실행합니다.

```
love .
```

해상도는 1280x720 창이고, 설정에서 전체화면과 언어(한국어 / English)를 바꿀 수 있습니다. 세이브는 운영체제의 LÖVE 저장 폴더(Windows: `love .` 로 실행하면 `%APPDATA%\LOVE\midnight_workshop`, 배포용 `MidnightDungeonWorkshop.exe` 는 `%APPDATA%\midnight_workshop`)에 만들어집니다.

## 조작

| 키 | 동작 |
|---|---|
| `1` / `2` | UV 스캐너 / 세척 브러시 (우클릭: 도구 해제) |
| `3` / `4` | 유물 매입 / 용광로 강화 |
| `R` | 낮: 손님 호출 (작업대가 비었을 때 · 하루 5명까지) |
| `Space` | 낮: 영업 마감(밤 시작) · 밤: 과부하 레버 |
| `Tab` | 밤: 전투 배속 1x → 2x → 3x |
| `G` | 밤: 실시간 딜미터 열기 · 닫기 |
| `Space` / [다음 날로] (새벽 정산) | 다음 날로 (배경 클릭으로는 넘어가지 않음) · Enter / Esc (돌발 용사) = 수락 / 거절 |
| `ESC` | 모달 닫기 / 시스템 메뉴 |
| 우클릭 (도구 꺼짐) | 칸 위에서 빠른 교체 — 장착 · 벗기 · 진열 (작업대 = 자동 배치와 같은 자리로) |
| `1` / `2` / `3` (각성 창) | 강화 돌파 각성 카드 고르기 |
| `1` / `2` (3성 분기 창) | 무기 진화 분기(집중 / 확산) 고르기 |
| `F6` / `F7` (계약서) | 튜토리얼 다시 보기 / 1일차부터 모든 기능 열기 |
| 포탈 결투 | 방향키 이동 · `Space` 짧은 회피(구르기) · `X`/좌클릭 공격 · `C`/우클릭 방어(저스트 가드) · `A` 무기 스킬 · `S` 갑옷 스킬 · `D` 과부하 각성 · `F`/`V` 공명 필살기(게이지 100%) |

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
lovec . --smoke-test --only SmokeLocaleAudit,SmokeEndless,SmokeSteam   # 영문 로케일 감사 · 무한 모드 · 도전과제
lovec . --smoke-test --only SmokePolishTools,SmokePolishPanel --shots  # 9-슬라이스 스킨 · 효과음 지터 · --tune 패널
lovec . --smoke-test --only SmokeDemo,SmokeNightFeedback,SmokeSfxDrafts,SmokeCapture --shots  # 체험판 · 밤 숫자 · 효과음 시안 · 촬영 장면
lovec . --smoke-test --only SmokeSummons,SmokeEvolution,SmokeAuctionHistory --shots     # 하루 손님 5명 · 무기 진화 · 손님 이력 · 경매
lovec . --smoke-test --only SmokePatchB --shots         # 웨이브 제보 · 딜미터 · 정산 넘김 · 돌발 용사 · 계약 해금 · 스승의 기록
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

## 마감 도구 — 손맛 튜닝 · UI 스킨 · 효과음 교체

손맛 · 시각 · 타이밍 값은 사람이 게임을 켠 채로 고릅니다 (AI 가 반복 조정하지 않습니다 — `CLAUDE.md` 의 마감 원칙).

### `--tune` 튜닝 패널

```
love . --tune                      # 타이틀부터 평소처럼 플레이 + 튜닝 패널
love . --portal master --tune      # 포탈 최종 결전 바로 열기와 함께 (warden = 30일차 정찰)
```

- `F9` 또는 오른쪽 위 `[TUNE]` 으로 반투명 패널을 켜고 끕니다. 패널 밖은 그대로 플레이됩니다.
- **[손맛]** 용광로(모으기 · 가열 시간 · 흔들림 · 불꽃 수) · 밤 레인(주인공 이동 · 교전 반경 · 경직) · 포탈(주인공 이동 · 구르기 거리/시간/무적 · 저스트 가드 창 · 슬로모션 시간/배속 · 줌 · 공명 정지) 슬라이더. 그룹마다 `[테스트]` — 낮 공방에서 망치 타격, 밤 레인에서 고블린 3마리, 포탈 결투에서 저스트 가드 / 공명 필살기.
- **[효과음]** 44개를 지터 분류별로 — 줄을 누르면 지금 설정으로 재생, 아래에서 볼륨 · 지터 배율. `[오디오 파일 다시 읽기]` 는 재시작 없이 교체 파일을 읽습니다.
- **[UI]** 스킨 슬롯 10개의 인식 상태 · 여백 L/R/T/B 실시간 조절 · 미리보기 · `[스킨 다시 읽기]` · 이미지 스킨 ↔ 코드 폴백 토글.
- `[현재 값 저장]` 은 기본값과 다른 항목만 `data/tune_overrides.lua` 에 씁니다(게임이 부팅 때 덮어쓰고, 배포 빌드에도 들어갑니다). `[초기화]` 는 모든 기본값으로.
- 진행도 · 메타 · 이어하기 · 설정은 지금 값을 한 번 읽어 **메모리로만** 씁니다 — 실제 세이브 파일은 바뀌지 않습니다. 패널(`ui/TunePanel*.lua`)과 `tools/DevTune.lua` 는 배포 빌드에 들어가지 않습니다.

### 9-슬라이스 UI 스킨 — `assets/ui/`

아래 PNG 를 넣으면 게임 전체의 공용 패널 · 버튼 · 칸 · 바 · 툴팁이 그 그림으로 바뀌고, 없으면(또는 `--missing-assets`) 지금의 코드 그림 그대로입니다. 여백(원본 픽셀)은 `data/ui_skin.lua` · `--tune` 의 UI 탭에서 정합니다.

| 파일 | 쓰는 곳 | 기본 여백 L/R/T/B |
|---|---|---|
| `panel_frame.png` | 패널 · 모달 · 결과 창 (`Frame.panel`) · 포탈 HUD 패널 | 24 / 24 / 24 / 24 |
| `tooltip_frame.png` | 툴팁 상자 (어두운 판 — 밝은 글자) | 16 / 16 / 16 / 16 |
| `parchment_card.png` | 계약서 카드 (밝은 벨럼 — 먹 글자) | 18 / 18 / 18 / 18 |
| `btn_normal.png` · `btn_hover.png` · `btn_pressed.png` · `btn_disabled.png` | 버튼 4상태 (없는 상태는 `btn_normal`) | 12 / 12 / 12 / 12 |
| `slot_frame.png` | 진열장 · 장비창 · 거치대 칸 · 오목한 칸 · 포탈 스킬 칸 | 10 / 10 / 10 / 10 |
| `bar_frame.png` · `bar_fill.png` | 진행 바 (보스 HP · 게이지) · 새벽 막대 — 가로 3-슬라이스 | 8 / 8 / 0 / 0 · 6 / 6 / 0 / 0 |
| `divider.png` | 툴팁 영역 구분선 — 가로 3-슬라이스 | 12 / 12 / 0 / 0 |

모서리는 원본 크기 그대로, 변은 한 방향으로, 가운데는 양쪽으로 늘어납니다. 고해상도(2배) 원본이면 `scale = 0.5`. 버튼 · 바 채움 · 구분선은 게임이 스타일 색을 곱하므로 밝은 무채색으로 그립니다.

스킨 그림은 직접 그려 넣습니다. `love . --tune` → UI 탭에서 슬롯 인식 상태를 보고, 여백을 맞추고, [이미지 스킨 | 코드 폴백]으로 예전 화면과 비교합니다.

### 효과음 교체 — `assets/sfx_custom/`

`assets/sfx_custom/<소리 이름>.ogg` 또는 `.wav`(예: `forge_strike.ogg`)를 두면 기본 `assets/sfx/` 파일보다 먼저 읽습니다 (루프 · 배경음도 같은 이름 규칙). 소리 이름 · 볼륨 · 분류는 `data/audio.lua`. 재생마다 음높이 · 음량을 살짝 흔드는 지터는 분류별입니다 — 타격 · 망치 · 패링 · 동전 · UI 클릭 = 음높이 0.94~1.06 · 음량 0.93~1.00, 팡파르 · 종 · 목소리 · 루프 = 흔들지 않음 (게임 난수와 분리된 오디오 전용 난수).

**효과음 시안**: `python tools/generate_sfx_drafts.py` 가 단발 효과음마다 A(묵직함) · B(선명함) 두 벌을 `tools/sfx_drafts/` 에 만듭니다. `--tune` 효과음 탭에서 소리를 고르고 [현재] [A] [B] 로 들어 본 뒤 [이 소리에 적용](→ `assets/sfx_custom/`) · [기본으로].

### 무료 체험판 · 촬영 장면 · 플레이테스트 기록

```
love . --demo                      # 체험판 규칙으로 실행 (견습 30일만 · 본편 잠금 · 체험판 완료 화면)
love . --capture day               # 트레일러 장면: 위조 유물 감정 (night = 큰 밤 · forge = +10 잭팟)
love . --playtest                  # 세이브 폴더 playtest_log.csv 에 런 · 일차 · 세션 기록 (네트워크 없음)
```

- 체험판 빌드: `powershell -ExecutionPolicy Bypass -File tools\build_windows.ps1 -Demo` → `dist/MidnightDungeonWorkshopDemo/` (`-Playtest` 를 함께 주면 기록이 켜진 빌드). [본편 상점] 주소는 `data/edition.lua` 의 `store_url`.
- 상점 페이지 문구 · 트레일러 촬영 순서: [`docs/STORE_PAGE.md`](docs/STORE_PAGE.md)

## 스팀 배포용 Windows 실행 파일 빌드

LÖVE 를 설치하지 않은 사용자도 실행할 수 있게, 게임 데이터(`.love`)를 LÖVE 런타임과 이어 붙인(fused) 실행 파일을 만듭니다.

**준비물**: Windows 10/11 · Windows PowerShell 5.1(기본 포함) · LÖVE **11.5 64비트**(기본 위치 `C:\Program Files\LOVE` — 다른 곳이면 `-LovePath`). 배포할 때마다 `data/version.lua` 의 `version`(semver)을 올립니다 (타이틀 오른쪽 아래에 `v1.0.0` 으로 보입니다).

```powershell
powershell -ExecutionPolicy Bypass -File tools\build_windows.ps1 -DryRun
```

```powershell
powershell -ExecutionPolicy Bypass -File tools\build_windows.ps1
```

```powershell
powershell -ExecutionPolicy Bypass -File tools\build_windows.ps1 -LovePath "D:\love-11.5-win64"
```

- `-DryRun` 은 포함 목록과 검증만 합니다 — 마지막 줄 `[BUILD] MANIFEST OK (… files, … MB)`. 파일 하나하나를 보려면 `-ListFiles`.
- **포함**: `main.lua` · `conf.lua` + `core/ lib/ data/ entities/ systems/ states/ ui/`(.lua) · `shaders/` · `assets/` (파일이 있으면 `assets/ui/` 스킨 · `assets/sfx_custom/` 교체 소리도) · `data/tune_overrides.lua`(사람이 고른 튜닝 값 — 늘 포함).
  **제외**: `tools/` · `ui/TunePanel*.lua`(개발용 `--tune` 패널) · `assets/sheets/`(원화 시트 — 추출 도구 입력) · `assets/` 바로 아래의 웹 프로토타입 파일 · `*.py` · `*.md`(`assets/LICENSE.md` 만 남김) · 세이브 · 스모크 스크린샷 · `node_modules/ dist/ src/ scripts/ index.html package*.json vite.config.js`.
- **검증**: 모든 `require` 대상 · 상태 모듈 · 셰이더 · 글꼴 4종과 OFL 원문 · 코드에 적힌 에셋 경로가 빌드에 들어갔는지(zip 안은 대소문자를 가립니다). 실패하면 `[BUILD] MANIFEST FAIL: …` 과 종료 코드 1, 게임이 켜져 있어 실행 파일이 잠겨 있으면 아무것도 지우지 않고 멈춥니다.

**결과물** (`dist/` 의 다른 파일 — 웹 빌드 — 은 건드리지 않습니다)

```
dist/
  MidnightDungeonWorkshop.love        게임 데이터 zip ("C:\Program Files\LOVE\lovec.exe" dist\MidnightDungeonWorkshop.love 로 바로 시험)
  MidnightDungeonWorkshop/            ← 스팀 디포에 올리는 폴더
    MidnightDungeonWorkshop.exe       love.exe + .love
    love.dll lua51.dll SDL2.dll OpenAL32.dll mpg123.dll msvcp120.dll msvcr120.dll
    licenses/                         LOVE-license.txt · LICENSE.txt · ASSETS-LICENSE.md · OFL-SongMyung.txt · OFL-Pretendard.txt
```

배포 빌드는 콘솔 창을 띄우지 않습니다 (로그가 필요하면 `MidnightDungeonWorkshop.exe --console`). 실행 파일 아이콘을 바꾸려면 이어 붙이기 **전에** love.exe 사본의 아이콘을 바꿉니다.

**세이브 위치** — 퓨즈 빌드는 LÖVE 가 `LOVE\` 폴더를 빼고 identity 이름만 씁니다:

| 실행 방식 | 세이브 폴더 |
|---|---|
| `love .` / `lovec .` (개발) | `%APPDATA%\LOVE\midnight_workshop` |
| `MidnightDungeonWorkshop.exe` (배포) | `%APPDATA%\midnight_workshop` |

개발 중 저장(진행도 `progress.txt` · 메타 `save_meta.lua` · 설정 · 이어하기 `save_run.lua`)은 배포 빌드로 이어지지 않습니다 — 필요하면 폴더째 복사합니다. 스팀 클라우드(Auto-Cloud)는 Roaming AppData 의 `midnight_workshop` 폴더를 등록합니다.

**Steamworks 연결 지점**: 실행 파일 옆에 `steam_api64.dll`(Steamworks SDK `redistributable_bin/win64`)과 64비트 `luasteam.dll` 을 둡니다 — LuaJIT 의 `package.cpath` 가 실행 파일 폴더를 찾으므로 `require("luasteam")` 이 그대로 읽습니다. 게임 쪽은 `systems/SteamBridge.lua` 가 `pcall(require, "luasteam")` 으로 읽어 도전과제(`data/achievements.lua` 의 `ACH_…` API 이름)를 `setAchievement` · `storeStats` 로 보내고, DLL 이 없으면(개발 실행 · 스팀 밖) 조용히 로컬 기록만 합니다. 지금 빌드 스크립트는 두 DLL 을 복사하지 않습니다 (직접 넣거나 스크립트에 단계를 추가). 스팀 밖에서 시험할 때만 실행 파일 옆에 `steam_appid.txt`(앱 ID 한 줄)를 두고, 디포에는 넣지 않습니다.

## 라이선스

- **소스 코드**: [MIT](LICENSE)
- **에셋**(`assets/`): MIT에 포함되지 않습니다 — [`assets/LICENSE.md`](assets/LICENSE.md) 참고
- **글꼴**: 송명(Song Myung) · Pretendard — SIL OFL 1.1 (`assets/fonts/`에 원문)
- **엔진**: [LÖVE](https://love2d.org/) — zlib 라이선스

---

## English

**Midnight Dungeon Workshop** is a 2D roguelike made with LÖVE 11.5 (LuaJIT). By day you appraise relics brought by adventurers (UV lens, cleaning, a +1~+10 forge gamble); by night the weapons on your 5x5 resonance showcase hold off the portal's monsters. Miss a monthly guild ward fee and you are evicted.

Up to 5 guests a day (the first one is free each morning, then 100 → 140 → 180 → 220 G calls). Each adventurer keeps a 10-deal ledger ([History]) — the more past frauds, the likelier a hidden crack, curse or fake. Weapons evolve 1★ → 5★ by absorbing copies or same-element weapons (2★ unlocks traits, 3★ picks a branch, 4★ casts an active skill at night, 5★ gets both branches). Every item has a base value (star price + expected forge cost); a plain sale pays 50%, while the guild auction (once a day, 40 s real-time) trades at 85–115%.

Each day a one-line wave report (computed from the very same wave tables as that night) tells you what is coming. At night, press `G` for a live per-item/hero damage meter; the dawn summary now advances only with `Space` or [Next Day] and offers a detailed damage graph. Surprise heroes sometimes offer 120–160% of an item's base value for a showcase relic (outside the 5-guest cap). Tiers 1–3 are open from the start; clearing any one unlocks Nightmare, and clearing Nightmare unlocks The Master's Trace. Clears also unlock the "Master's Records" archive in the compendium — the story of why your master vanished.

Win any contract to continue the same workshop into the **Endless Abyss** (monsters grow sharply stronger every night, optional elite portal duels every 20 days, best day recorded). 24 achievements map 1:1 to Steam achievements (`systems/SteamBridge.lua` — local-only without Steamworks). A standalone Windows build: `powershell -ExecutionPolicy Bypass -File tools\build_windows.ps1` (`-DryRun` to only validate the manifest).

Free demo: `love . --demo` (or build with `-Demo`) plays the 30-day apprentice contract only, with full-game contracts locked and a demo-complete screen. Trailer scenes: `love . --capture day|night|forge`. Finishing tools: `love . --tune` (optionally with `--portal master`) opens an in-game tuning panel (F9) — it also auditions SFX drafts (A/B) for hit-feel, SFX and UI-skin values — `[Save values]` writes only the changed entries to `data/tune_overrides.lua`, saves stay in memory. Drop 9-slice PNGs into `assets/ui/` (slots in `data/ui_skin.lua`) to reskin every shared panel, button, slot and bar; drop `assets/sfx_custom/<sound>.ogg|wav` to replace a sound.

Install [LÖVE 11.5](https://love2d.org/) and run `love .` in this folder. The game supports Korean and English (Settings). Source code is MIT; assets are not covered by that license (see `assets/LICENSE.md`). Development rules and the test workflow are in [`CLAUDE.md`](CLAUDE.md) (Korean).

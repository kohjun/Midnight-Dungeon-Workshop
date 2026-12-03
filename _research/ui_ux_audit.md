# UI/UX 감사 (Figma 리디자인 전 기준선)

기준 커밋 `4b66d31`, 논리 해상도 1280x720. "Before" 화면 6장은 `_research/figma_before/`에 있다 (`lovec . --smoke-test --only ExportUiRef`로 다시 뽑는다, 스크립트 `tools/ExportUiRef.lua`).

스크린샷은 실제 `RunState`와 `DifficultyState`를 그대로 그린 것이다. 단, 화면 후처리(비네트, 색보정, 글로우 — `ui/PostFx`)는 실리지 않았다. 실제 게임 화면은 모서리가 조금 어둡고 색이 약간 따뜻하다.

숫자(색 리터럴 수, 스모크 의존 수)는 정규식으로 센 근사치다. 방향을 잡는 용도로 읽는다.

## 1. 현재 디자인 토큰

### 1-1. 색 — `data/ui.lua`의 `color` (32개)

| 키 | Hex | 쓰는 곳 |
|---|---|---|
| `background` | #0D0D14 | 화면 바탕 |
| `panel` | #1A1A24 | 패널 바탕 (코드 폴백) |
| `panel_border` | #38384C | 패널 테두리 |
| `slot` | #242430 | 칸 바탕 |
| `slot_border` | #424257 | 칸 테두리 |
| `slot_hover` | #FAC74C | 칸 호버, 놓을 칸 |
| `text` | #EBEBF2 | 기본 글자 (차가운 흰색) |
| `text_dim` | #BDB5A6 | 보조 글자 |
| `text_disabled` | #8C91A6 | 비활성 글자 |
| `accent` | #FAC74C | 강조, 금빛 |
| `gold` | #FFD64C | 골드 수치 |
| `good` | #73E680 | 성공, 체크 |
| `danger` | #F26161 | 경고, 실패 |
| `hp` | #D94C4C | 체력 |
| `uv` | #9E61FF | UV 도구, 보라 강조 |
| `uv_tint` | #1A0838 | UV 렌즈 안 |
| `grime` | #4C381F | 오염 |
| `link_boost` | #66E0FF | 시너지 증폭선 (네온 청록) |
| `link_curse` | #CC4CE6 | 저주 연결선 (네온 자홍) |
| `overclock` | #FF572E | 과부하 |
| `furnace` | #FF731F | 용광로 |
| `stone` | #A8CCEB | 연마석 (구 색, 상점은 호박색을 따로 쓴다) |
| `wall` | #94806B | 방벽 |
| `day_sky` / `night_sky` / `ground` | #24212B / #0A0D1F / #17141A | 배경 폴백 |
| `button` | #2B2B3D | 기본 버튼 (스킨에 곱하는 색) |
| `button_accent` | #855C1A | 강조 버튼 |
| `button_danger` | #852924 | 위험 버튼 |
| `button_tool` | #332B52 | 도구 타일 |
| `button_active` | #6B42B8 | 켜진 도구 |
| `button_disabled` | #1C1C24 | 비활성 버튼 |

제안 토큰과의 차이:

- 지금 기본 톤은 **차가운 청회색**(#1A1A24, #EBEBF2)이고, 9-슬라이스 스킨과 원화는 따뜻한 갈색과 황동이다. 톤이 섞여 있다.
- 강조색이 금빛 하나(`accent`)에 몰려 있다. "화면당 하나의 주 실행 버튼"을 구분하는 색이 없다.
- 네온 계열(`link_boost`, `link_curse`, `uv`)이 진열장과 도구에 남아 있다.

### 1-2. 글꼴 — `data/fonts.lua`, `data/ui.lua`의 `type` / `font_size`

| 역할 | 파일 | 쓰는 곳 |
|---|---|---|
| `display` | 송명 | 로고, 창 제목, 간판, 카드 이름 |
| `story` | 송명 | 계약서, 인트로 본문 |
| `ui` | 프리텐다드 SemiBold | 버튼, 라벨, HUD 수치 |
| `body` | 프리텐다드 Medium | 설명, 툴팁 본문 |

| 이름 | 역할과 크기 |
|---|---|
| `logo` / `headline` / `title` / `card_title` | display 64 / 40 / 28 / 24 |
| `menu` / `item_name` / `plate` | display 25 / 18 / 17 |
| `tooltip_name` / `value` / `value_small` | ui 17 / 22 / 16 |
| `button` / `button_small` / `label` | ui 14 / 13 / 13 |
| `story_large` / `story` | story 22 / 18 |
| `font_size` | title 60, heading 34, large 22, body 17, small 14, tiny 13 |

- 크기 단계가 **15개 이름 + 6개 숫자**로 흩어져 있다. 제안의 4단계(24~28 / 18~20 / 14~15 / 12)로 줄이려면 13px 계열(`label`, `button_small`, `tiny`)을 어디로 보낼지 정해야 한다.
- 현재 하한은 13px이고 `tools/SmokeText`가 이를 검사한다. 제안의 Caption 12px는 이 검사와 충돌한다(3장 참고).
- 좁은 칸은 `Draw.fit_size`로 단계적으로 줄인다(예: 20 → 16px). 고정 크기가 아닌 곳이 많다.

### 1-3. 여백과 치수

- 여백 토큰은 없다. 좌표는 `data/layout.lua`에 화면별 절대값으로 들어 있고(예: 낮 왼쪽 패널 X 14~706), 패널 안쪽 여백은 각 `ui/*.lua` 상단 상수(`PAD`, `GAP`, `ROW_H` 등)에 흩어져 있다.
- 툴팁만 공용 값이 있다: `tooltip_box` — 행간 1.22, 줄 간격 3, 영역 간격 7.
- 주요 치수: 상단 HUD 높이 60, 일반 버튼 높이 32~40, 길드 탭 46, 유물 칸 64/70/80, 툴팁 폭 300/312.

### 1-4. 9-슬라이스 스킨 — `data/ui_skin.lua` (11슬롯, 폴더 `assets/ui/`)

| 슬롯 | 여백 L/R/T/B | 배율 | 쓰는 곳 |
|---|---|---|---|
| `panel_frame` | 45/45/45/45 | 0.45 | `Frame.panel` — 패널, 모달, 결과 창 |
| `tooltip_frame` | 24/24/24/24 | 0.55 | `TooltipBox`, `StorageMenu` |
| `parchment_card` | 28/28/28/28 | 0.55 | 계약서 카드 |
| `btn_normal` / `btn_hover` / `btn_pressed` / `btn_disabled` | 34/34/14/14 | 0.55 | `Button` 4상태 (스타일 색을 곱한다) |
| `slot_frame` | 20/20/20/20 | 0.50 | 진열장, 장비창, 보관함 칸, `Frame.inset` |
| `bar_frame` / `bar_fill` | 10/10/0/0 | 0.50 | `Draw.bar`, 새벽 막대 |
| `divider` | 42/42/0/0 | 0.55 | 툴팁과 카드 구분선 |

`UiSkin`을 부르는 파일은 17개다: `Button`, `ContractColumn`, `ContractVellum`, `DamageMeterView`, `DawnBar`, `Draw`, `Frame`, `GridView`, `GuildAuctionHero`, `NightSummaryView`, `PortalHudView`, `PortalResultView`, `StorageMenu`, `TooltipBox`, `TunePanel`, `TunePanelSkin`, `UiSkin`.

제안 문서와 이름이 다르다. 맞춰야 할 것:

| 제안 | 현재 | 비고 |
|---|---|---|
| `assets/ui/skin/` | `assets/ui/` | 폴더를 바꾸면 빌드 스크립트와 `SmokeVfx`, `SmokePolishTools`도 고쳐야 한다 |
| `panel_iron.png` | `panel_frame` | 같은 역할 |
| `panel_ledger.png` | `tooltip_frame` | 지금은 툴팁 전용. 도감, 이력, 상세 패널로 넓히려면 호출부 추가 |
| `btn_wax_primary.png` | 없음 | 새 슬롯. 지금 강조 버튼은 `btn_*`에 `button_accent` 색을 곱한다 |
| `gauge_frame.png` | `bar_frame` | 같은 역할 |
| `data/ui_theme.lua` | `data/ui.lua` | 새 파일로 나눌지, `data/ui.lua`를 그대로 쓸지 결정 필요 |

### 1-5. 하드코딩된 색 (분산 위치)

`ui/*.lua` 220개 파일 중 144개에 색 리터럴이 있고, 합계는 약 906개다. 76개 파일은 리터럴이 없다.

| 묶음 | 파일 (리터럴 수) | 성격 |
|---|---|---|
| 공용 틀 | `Frame` 26, `ToastStack` 17, `Lettering` 17, `TooltipBox` 9, `SpeedToggle` 8 | 테마 토큰으로 옮길 1순위 |
| HUD와 심볼 | `HudSymbols` 32, `StatSymbols` 20, `HudStatus` 14, `DawnBar` 14, `OverclockLever` 12 | 아이콘 색. 토큰 일부만 해당 |
| 길드와 계약 | `ContractVellum` 27, `QuestPinCards` 19, `GuildShopTab` 15, `UpgradeTreeView` 11, `GuildQuestCards` 11, `GuildClerkView` 10, `ContractCards` 9 | 화면 고유 재질색(목재, 양피지, 코르크) |
| 전투 연출 | `Feedback` 25, `LaneView` 22, `ForgeDrama` 18, `PortalArenaView` 18, `FeedbackPortal` 10 | 이펙트 색. UI 테마 대상이 아니다 |
| 폴백 그림 | `ShopIcons` 22, `MonsterShapes` 21, `RuneArt` 19, `LaneHeroArt` 10 | 원화가 없을 때의 코드 그림 |
| 장면 | `EndingScenes*` 62, `IntroScenes` 13, `TitleBackdrop` 10 | 일러스트 대체. 대상이 아니다 |

`data/` 쪽 색: `items.lua` 75(등급, 속성), `cursors.lua` 36, `ui.lua` 32, `enemies.lua` 29, `armors.lua` 24, `transitions.lua` 24, `attacks.lua` 18, `endings.lua` 16.

테마 교체의 실제 범위는 "공용 틀 + HUD + 길드와 계약" 묶음이다. 전투 연출, 폴백 그림, 장면 색은 건드리지 않는 편이 안전하다.

## 2. 스모크 테스트가 의존하는 UI (보호할 계약)

전체 실행은 1066단계다. 좋은 점은 대부분의 클릭이 **고정 좌표가 아니라 뷰가 내놓는 사각형 함수**를 거친다는 것이다. 함수 이름과 반환 형태(`{x, y, w, h}`)만 지키면 위치는 옮겨도 된다.

### 2-1. 버튼 id — `data/layout.lua`의 `buttons` (이름을 바꾸면 깨진다)

`buy`, `sell`, `summon`, `dismiss`, `stash`, `uv`, `brush`, `scroll`, `history`, `catalyst`, `forge`, `guild`, `quests`, `compendium`, `upgrades`, `settings`, `start_night`, `pay_tribute`, `speed`, `speed_1`, `speed_2`, `meter`, `overclock`, `journal`, `journal_night`, `elite_portal`

스모크가 직접 누르는 횟수가 많은 순: `start_night`, `buy`, `summon`, `guild`, `uv`, `journal`, `overclock`, `quests`.

### 2-2. 사각형 함수 (이름과 의미를 지킨다)

| 화면 | 함수 |
|---|---|
| 슬롯 | `Slots.center(area, index)`, `Slots.rect`, `Slots.at`, `Slots.is_visible`, `Slots.set_mode_provider` |
| 계약서 | `ContractCards.rect(i)`, `ContractCards.inner_width`, `LAYOUT.difficulty.parchment / back / replay / endless_y` |
| 길드 창 | `GuildModalView.tab_rect(i)`, `close_rect`, 의뢰 탭 `card_rect(i)` / `accept_rect(i)`, `GuildShopTab.slot_rect(i)` / `buy_rect()`, `GuildAuctionTab.row_rect(i)` / `button_rect(i)` / `start_rect()` |
| 핀 게시판 | `AcceptedQuestBoardView` `card_rect` / `button_rect` / `guild_rect`, 납품 선택 `slot_rect` |
| 개조 설계도 | `UpgradeTreeView.node_center(id)`, `upgrade_rect()`, `UpgradeTreeZones.rect` / `label_rect` |
| 공용 모달 | `Modal.row_button_rect(i)`, `footer_rect(i, n)`, `item_rect`, `button_rect` |
| 설정 | `SettingsModal.option_rect(key, i)`, `step_rect(key, ±1)`, `back_rect()` |
| 우클릭 메뉴와 흡수 | `StorageMenu:action_rect(id)`, `AbsorbPanel.button_rect(1|2|3)` |
| 밤 | `SpeedToggle.segment_rect(i)`, `DawnBar.rect()`, `MidBossView.bar_rect` |
| 새벽 정산 | `DawnSummary.button_rect`, `graph_rect()` |
| 그 밖 | `EvictionModal.button_rect`, `ForgeAwakenModal.card_rect`, `CompendiumModal.cell_rect` / `tab_rect`, `CompendiumAchievements.card_rect`, `CompendiumLore.card_rect`, `MasterJournalModal.card_rect` / `close_rect`, `IntroSkipHint.hit_rect`, `SpecialBuyerModal.button_rect` / `item_rect`, `TunePanel.*_rect` |

### 2-3. 레이아웃 값을 직접 읽는 곳 (값의 의미가 바뀌면 깨진다)

| 키 | 의존 내용 |
|---|---|
| `LAYOUT.night.field`, `field_scale`, `sprite_scale`, `wall`, `lane`, `portal` | 몬스터 배치와 픽셀 검사 (가장 많이 쓰인다). 전투 규칙 좌표이기도 하다 |
| `LAYOUT.hud.badge`, `tribute`, `gold`, `stones`, `ward`, `purse` | 튜토리얼 스포트라이트가 이 칩과 ±6px로 정확히 일치하는지 검사 |
| `LAYOUT.tutorial_banners` | 안내 카드가 화면 가로 중심 640에 오는지 검사 |
| `LAYOUT.day.customer_card`, `bench_slot`, `furnace_info`, `hero_stats`, `storage_slots`, `grid_section` | 낮 화면 렌더와 겹침 검사 |
| `LAYOUT.guild.counter`, `guild.auction.tip` | 엘리나가 그려졌는지 밝기 검사, 경매 툴팁이 버튼을 가리지 않는지 검사 |
| `LAYOUT.portal.*` | 포탈 HUD 겹침 검사 |
| `LAYOUT.title.menu`, `gameover.meta_button` | 타이틀과 결과 화면 클릭 |

`night.field`, `wall`, `portal`은 전투 판정에도 쓰이므로 밤 레인의 **보행 띠와 방벽 충돌선은 옮기지 않는다**. HUD를 얇게 하는 것은 가능하지만 레인 자체의 좌표는 규칙이다.

### 2-4. 키 입력

`Space`(영업 마감, 과부하, 정산 넘김), `Escape`(창 닫기, 메뉴), `Tab`(배속), `1` `2` `3` `4` `R`(도구, 매입, 강화, 손님 호출), `F1`~`F7`(계약서), `Enter`, 포탈 `A` `D` `E` `F`.

### 2-5. 화면 규칙 검사 (디자인이 바뀌어도 통과해야 한다)

| 검사 | 내용 | 리디자인과의 관계 |
|---|---|---|
| `SmokeText` | ui/body 글자 최소 13px, 버튼과 패널 위 글자 대비 4.5:1 이상 | Caption 12px를 쓰려면 이 하한을 12로 내려야 한다 |
| `SmokePatchD` | ko/en 문구 값에 가운뎃점 0개, 계약서 5열이 같은 줄과 높이, 계약서 화면에 글자 그림자 0 | 계약서 구조를 바꾸면 검사도 함께 고친다 |
| `SmokeLocaleAudit` | 영문 20개 화면에서 한글 0, 버튼 라벨 넘침 0 | 버튼 폭을 줄이면 바로 걸린다 |
| `SmokePolishTools` | 스킨 이미지가 없을 때 스킨 켜기/끄기 렌더가 바이트 단위로 같음 | 폴백 색을 바꾸는 것은 괜찮다. 폴백이 `UiSkin`을 거치는 구조는 유지 |
| `SmokeVfx` | `assets/ui/` 11슬롯이 모두 읽히고 치수가 맞음 | 슬롯을 추가하거나 폴더를 옮기면 목록을 고친다 |
| `SmokeContracts`, `SmokeReadability` | 계약서 요약과 좁은 칸 문구가 가장 작은 글자에서 칸 안 | 칸 폭을 줄이면 걸린다 |
| `SmokeGuildOverhaul` | 길드 창 탭 3개, 엘리나는 클릭에만 반응, 의뢰 탭에 DAY 갱신 패널, 상점은 칸 클릭 → [구매] | 2단 분할로 바꿔도 이 흐름은 유지 |
| `SmokeHoverInfo` | 경매 툴팁이 정해진 자리(`auction.tip`)에 뜨고 [구매]/[판매] 버튼을 가리지 않음 | 우측 고정 상세로 바꾸면 검사 좌표를 고친다 |
| `SmokeTutorialScenario` | 스포트라이트가 HUD 칩 3곳과 일치, 카드가 화면 가운데 | HUD 칩을 합치거나 옮기면 `layout.hud` 키를 같이 고친다 |
| 픽셀 검사 22개 모듈 | 윤곽선 색, 버프 아이콘 색, 도선 색, 커서 도안 등 | 대부분 전투와 연출. 테마 색을 바꿔도 영향이 적다 |

## 3. 스크린샷 육안 검수

### 01 낮 공방

| 위치 | 문제 |
|---|---|
| 상단 60px 바 아래 Y 62~98 | 웨이브 제보 띠, "나의 작업대" 간판, [영업 마감]이 HUD와 패널 사이 36px에 겹쳐 끼어 있다. 간판과 버튼이 패널 테두리를 덮는다 |
| 왼쪽 패널 | 손님 카운터 → 흐름 리본 → 도구/작업대/꼬리표 → 안내 띠 → 용광로, 5단이 세로로 쌓였다. 핵심인 작업대 유물 영역은 258x258로 패널의 약 15%뿐이다 |
| 손님 카운터 | 손님 초상(반지름 40)이 대사와 버튼 사이에 끼어 있고, 대사 줄이 초상 바로 앞까지 간다. 영문에서는 더 빠듯하다 |
| 감정 꼬리표 | "등급 / 결함 / 스캔 / 오염도"가 13px 라벨과 값의 세로 나열이다. 값과 라벨의 위계가 약하고 오른쪽 절반이 비어 있다 |
| 흐름 리본 | "1 손님 › 2 UV 감정 › 3 세척 › 4 강화"가 카운터와 작업대 경계선 위에 걸쳐 있다. 리본 오른쪽 Y 246 근처에 검은 점 하나가 남는다 |
| 도구 타일 | UV와 브러시 타일(약 100x115)이 작업대만큼 눈에 띈다. 꺼진 브러시는 대비가 낮아 비활성처럼 보인다 |
| 용광로 구역 | 빈 상태에서 막대그래프, 범례, 체크 줄이 함께 나온다. [강화 도박] 비활성 버튼은 글자 대비가 매우 낮다 |
| 오른쪽 진열장 | 5x5 중 잠긴 16칸이 자물쇠로 가득하다. 실제로 쓰는 3x3은 패널의 약 35% |
| 진열장 색 | 시너지선과 테두리가 네온 청록과 자홍이다. 주변의 황동과 갈색 톤과 따로 논다 |
| 장비창 | 스탯 줄과 "우클릭: 흡수, 이동, 판매" 안내가 13px로 작다 |

### 02 길드 상점

| 위치 | 문제 |
|---|---|
| 머리줄 | "보유 G \| 연마석 \| 일수 … 다음 결계 유지비 \| G (D-9)"가 상단 HUD와 같은 정보를 다시 보여 준다 |
| 가격 상승 | 오른 값이 안내판의 "2회 구매 \| 값 +50%" 작은 금색 글자로만 나온다. 선반 카드에는 오른 표시가 없다. 가격 태그 숫자만 바뀐다 |
| 엘리나 말풍선 | 한 줄 대사에 말풍선 높이가 78px 고정이라 절반이 빈다 |
| 안내판 | 설명이 회색 13px 두 줄 문장이다. 효과(+30%)와 현재 보유량(80%)이 떨어져 있다 |
| [구매] 버튼 | 190x36으로 창의 유일한 실행 버튼인데 오른쪽 아래 구석에 작게 있다 |
| 뒤 화면 | 어둡게 깔린 낮 화면의 HUD가 창 위아래로 보여 숫자가 두 번 읽힌다 |

### 03 경매장

| 위치 | 문제 |
|---|---|
| 툴팁 자리 | 매물 툴팁이 엘리나와 말풍선을 완전히 덮는다. 말풍선의 양옆 모서리가 툴팁 뒤로 삐져나와 보인다 |
| 툴팁 테두리 | 등급 색(파랑) 테두리라 황동 틀과 어울리지 않는다 |
| 매물 줄 | 줄 높이 85px에 정보가 왼쪽 400px에 몰리고 가운데가 빈다. 수명 막대가 3px로 가늘다 |
| 구분 | "팝니다/삽니다"가 12px 라벨과 왼쪽 색 띠뿐이라 한눈에 갈리지 않는다 |
| 배지 | 탭의 남은 초 배지(빨간 원 "37")와 HUD [길드] 배지("9+")가 같은 모양인데 뜻이 다르다 |
| 상단 띠 | 남은 시간 막대, "오늘 1/1", "보유 G"가 한 띠에 섞여 있다 |

### 04 공방 개조 설계도

| 위치 | 문제 |
|---|---|
| 노드 | 38px 아이콘만 있고 이름이 없다. 노드를 눌러야 이름을 안다. 아이콘 모양도 여럿이 겹친다(불꽃 모양 4개) |
| 미공개 노드 | "???" 원이 34개 중 14개로 화면의 큰 부분을 차지한다 |
| 단계 눈금 | 노드 아래 3px 점이라 몇 단계인지 읽기 어렵다 |
| 갈래 이름 | 12~13px로 영역 가장자리에 있다. "방벽과 공방주"는 두 줄로 꺾인다 |
| 상세 패널 | 오른쪽 290px 패널의 가운데 220px가 비어 있고 [개조] 버튼만 아래에 있다 |
| 머리줄과 바닥 줄 | 머리줄 정보가 13px 한 줄, 바닥 안내는 긴 문장이다 |

### 05 밤 전투

| 위치 | 문제 |
|---|---|
| 버프 아이콘 | 17px 아이콘 4개가 체력 바 위에 붙어 1280 화면에서 종류를 구분하기 어렵다 |
| 겹침 | 주인공, 오우거, 방어막 오라, 연결 리본이 X 760~1100에 겹친다. 주인공이 오우거에 가려진다 |
| 사거리 선 | 가운데 금빛 점선이 가늘어 돌길 무늬에 묻힌다 |
| 왼쪽 진열장 | 화면의 36%를 쓰는데 잠긴 칸이 대부분이다. 전투 시야는 64% |
| 과부하 레버 패널 | 레버 그림 옆에 글자 4줄이 13px로 빽빽하다. 맨 아래 줄은 설명 문장이다 |
| 방벽 체력 | 왼쪽 위 칩에만 있다. 싸움이 벌어지는 레인과 멀다 |
| 메뉴 | 밤에 못 쓰는 [길드], [공방 개조]가 어둡게 자리를 차지한다 |
| 새벽 막대 | 아래 줄 3개 문구가 12~13px이고, 배속 틀 아래에 안내 문구가 또 있다 |

### 06 계약 선택

| 위치 | 문제 |
|---|---|
| 카드 높이 | 규칙이 4줄인 카드(견습, 브로커)는 가운데 약 90px가 빈다. 베테랑은 6줄로 꽉 찬다 |
| 잠긴 카드 | 사슬과 꼬리표가 규칙 칸을 덮어 조건 3줄만 읽힌다 |
| 봉인 카드 | 혼자 어두운 색이라 5장의 통일감이 깨진다. 의도된 연출이지만 무게가 크다 |
| 아래 안내 줄 | "카드 클릭 또는 F1~F5 \| …" 13px 갈색 글자가 양피지 위에서 대비가 낮다 |
| 아래 버튼판 | 짙은 호두나무 판 3개가 밝은 양피지 위에서 카드보다 무겁다. 토글 2개가 주 화면 요소처럼 보인다 |
| 진입 방식 | 카드를 누르면 바로 시작한다. 제안의 "밀랍 인장 버튼 하나로 진입"으로 바꾸면 선택 → 확정 2단계가 되고, 시나리오 A2와 D의 카드 클릭 단계를 고쳐야 한다 |

### 공통

- 창 제목은 송명 28px 금박인데 그 아래 정보는 13~14px다. 중간 단계(18~20px)가 거의 쓰이지 않는다.
- 비활성 상태의 대비가 낮다(강화 버튼, 브러시 타일, 밤의 메뉴 버튼).
- 정보 구분에 `|` 세로선이 많다. 한 줄에 3~5개 항목이 이어지는 곳(길드 머리줄, 설계도 머리줄, 레버 패널)은 줄바꿈이나 칩으로 나눌 후보다.
- 강조색이 금빛 하나라 "지금 누를 것"과 "값"이 같은 색이다.

## 4. 리디자인 전에 정할 것

1. 테마 파일: `data/ui.lua`를 그대로 쓸지, `data/ui_theme.lua`로 나눌지.
2. 스킨 폴더와 슬롯 이름: `assets/ui/`와 기존 11슬롯을 유지하고 그림만 바꿀지, `assets/ui/skin/`과 새 이름으로 옮길지. 유지하는 쪽이 코드와 검사 변경이 가장 적다.
3. 글자 하한: 13px 유지 또는 12px 허용.
4. 계약 선택의 진입 방식: 카드 클릭 즉시 시작 유지 또는 선택 후 확정.
5. 밤 화면: 진열장 패널 폭(36%)을 줄일지. 레인의 판정 좌표는 그대로 둔다.

# 전투 애니메이션 격자 시트 규격 (사람이 그려 넣는 PNG)

밤 전투 레인의 주인공과 몬스터는 지금 원화 한 장(`assets/sprites/<id>.png`)을 코드로 움직인다 — 메시 호흡 · 보행 통통 · 방벽 돌진 · 피격 흰 점멸(`ui/EntityMotion` · `ui/MeshDeformer` · `ui/LaneHero`).
아래 경로에 **격자 시트 PNG** 를 넣으면 그 동작은 시트의 프레임 애니메이션으로 재생된다. 파일이 없으면(또는 규격이 틀리면 · `--missing-assets` 면) 지금 코드 모션 그대로다 — 크래시 없음, 시트마다 따로 넣어도 된다.

> 지금은 로더 · 규격 · 검사까지 들어가 있다. 게임 화면(`ui/LaneHero` · `ui/LaneView` · `ui/EntityMotion`)에 연결하는 작업은 따로 한다 — 연결 전에는 파일을 넣어도 화면에 보이지 않는다.

## 3계층 구조

| 계층 | 파일 | 하는 일 |
|---|---|---|
| 규격 (순수 표) | `data/battle_anim.lua` | 시트마다 `file` · `cols` · `rows` · `frame_count` · `fps` · `loop` · `frame_w` · `frame_h` · `anchor` · `baseline` · `scale` · `flip` · `events`. 공통값은 `defaults`, 시트에는 바뀐 값만. 만드는 순서 = `order` |
| 재생 상태 (그리기 없음) | `systems/SheetAnimPlayer.lua` | `SheetAnimPlayer(id)` → `update(dt)` 가 fps 대로 프레임을 넘긴다 (반복 / 한 번 — 마지막 프레임에서 멈추고 `done`), `consume_events()` 가 지난 호출 뒤 들어선 프레임의 이벤트(타격 순간 등)를 **한 번씩** 돌려준다 (dt 가 여러 프레임을 건너뛰어도). 난수 없음 · 결정론 |
| 그리기 | `ui/SheetAtlas.lua` | 처음 물을 때 시트를 한 번 읽고(밉맵 + 선형 필터) 규격을 검사한 뒤 cols × rows 쿼드를 만든다. `draw(id, frame, x, y, opts)` — (x, y) = **발 중심**. 시트가 없으면 `false` → 호출 측이 코드 모션으로 그린다 |

## 만드는 순서 (`data/battle_anim.lua` 의 `order`)

| 순서 | 시트 | 까닭 |
|---|---|---|
| 1 | `hero_idle` · `hero_walk` · `hero_attack` | 주인공은 매 밤 처음부터 끝까지 화면 가운데 있다 — 문을 나서 전진(걷기) · 마물을 치는 망치 내려찍기(공격)가 가장 자주 보인다 |
| 2 | `goblin_*` · `slime_*` (walk · attack · hit · death) | 1일차부터 가장 많이 나오는 물량 몬스터 (실효 1~10일 대부분) |
| 3 | `hero_block` · `hero_hit` | 주인공 반응 — 방벽 곁 방어 · (포탈 결투에서) 피격 |
| 4 | `skeleton_*` · `ogre_*` · `shield_bearer_*` · `shadow_assassin_*` | 중반 웨이브 구성 (해골 = 사령술사 소환 · 오우거 · 방패병 = 중장갑 · 암살자 = 고속). 중간 보스 4종도 이 원화를 다시 쓴다 (`data/enemies.lua` 의 `sprite` — 선봉장 = 방패병 · 약탈 대장 = 고블린 · 주술사 = 해골 · 추적자 = 암살자) |
| 5 | `mid_rusher_*` | 중간급 대표 — 균열 사냥개는 실효 7일부터 무리로 빠르게 파고들어 화면에서 가장 많이 보이는 중간급 |
| 6 | `gatekeeper_golem_*` · `greed_raider_*` · `abyss_necromancer_*` · `rift_lord_*` | 월말 대보스 4종 (10일마다 한 마리 — 오래 보이지만 자주 나오지 않는다) |

## 파일 경로 · 이름

- 경로: `assets/anim/<id>.png` — `<id>` = `<대상>_<동작>`. 대상 = 주인공 `hero` 또는 `data/enemies.lua` 의 몬스터 id (`goblin` · `slime` · `skeleton` · `ogre` · `shield_bearer` · `shadow_assassin` · `mid_rusher` · `gatekeeper_golem` · `greed_raider` · `abyss_necromancer` · `rift_lord`), 동작 = `idle` · `walk` · `attack` · `block` · `hit` · `death` (주인공 5종 · 몬스터 4종).
  예: `assets/anim/hero_walk.png` · `assets/anim/goblin_attack.png` · `assets/anim/rift_lord_death.png`.
- 폴더 `assets/anim/` 은 처음 넣을 때 만든다. 소문자 · 밑줄 그대로 (배포 zip 은 대소문자를 가린다).
- 새 대상(예: `mid_tank_walk`)을 넣으려면 `data/battle_anim.lua` 의 `order` 와 `sheets` 에 같은 줄을 추가한다.

## 격자 규격

| 항목 | 값 |
|---|---|
| 격자 | **6 열 × 5 줄 = 30 프레임** (`cols = 6` · `rows = 5` · `frame_count = 30`) |
| 칸 순서 | 왼쪽 위가 1 → 오른쪽으로 6 → 다음 줄 첫 칸이 7 … 오른쪽 아래가 30 |
| 칸 크기 | 주인공 · 일반 몬스터 · 중간급 **160 × 160 px → 시트 960 × 800** / 대보스 **192 × 192 px → 시트 1152 × 960** |
| 최대 너비 | 4096 px (`max_width`) — 넘으면 쓰지 않는다 |
| 배경 | **투명** RGBA PNG (sRGB) — 그림자 · 바닥 · 배경을 굽지 않는다 (코드가 접지 그림자를 깐다) |
| 속도 | 기본 30 fps (30 프레임 = 1초). 처음 값: 대기 20 fps (1.5초 숨 한 번) · 피격 60 fps (0.5초) — 그림이 들어오면 사람이 보고 고른다 |
| 다른 격자 | 8 × 4 (32칸 중 30 프레임) 같은 격자도 된다 — 그 시트의 `cols` · `rows` · `frame_count` · `frame_w` · `frame_h` 를 `data/battle_anim.lua` 에 적는다. 남는 칸은 비워 둔다 |

**시트 크기는 정확히 `cols × frame_w` × `rows × frame_h` 여야 한다.** 칸 크기가 정수로 나뉘지 않거나 규격과 다르면 콘솔에 한 줄(`[SheetAtlas] … rejected (grid | cell | too_wide | broken)`)을 남기고 없는 것으로 친다 → 그 동작은 코드 모션. 다른 칸 크기(예: 192)로 그렸으면 그 시트의 `frame_w` · `frame_h` · `baseline` 을 같이 고친다.

## 발 중심 · 땅선 (가장 중요)

- **발 중심 = 칸 가로 가운데 · 땅선 위** — 160 칸은 (80, 150), 192 칸은 (96, 180). 코드는 이 점을 캐릭터의 레인 위치(발바닥)에 맞춰 그린다 (`anchor = { x = 0.5, y = 0.9375 }` · `baseline = 150 | 180`).
- **모든 프레임 · 모든 동작이 같은 땅선을 밟는다.** 걷기의 통통 튐 · 공격의 앞으로 쏠림은 그림 안에서 몸을 움직여 표현하되, 서 있는 발은 땅선 위에 둔다 (점프 · 넉백으로 뜬 프레임만 예외). 땅선 아래(150~160)는 비워 둔다.
- 캐릭터는 칸 **가로 가운데**에 — 무기 · 꼬리가 한쪽으로 길면 몸통(발)을 가운데에 두고 무기가 칸 끝까지 뻗게. 공격으로 앞으로 내딛는 거리도 발 중심 기준으로 그린다.
- **같은 대상의 시트끼리 크기 · 비율이 같아야 한다** (걷기 → 공격 → 피격으로 갈아 끼울 때 튀지 않게). 160 칸에서 서 있는 키 약 130~136 px (머리 꼭대기 y ≈ 14~20), 대보스 192 칸은 키 약 160~170 px.
- 칸 테두리 안쪽 **8 px 이상 투명 여백** — 밉맵으로 줄여 그릴 때 옆 칸이 번져 들어오지 않게.

## 방향

| 대상 | 코드가 기대하는 방향 | 반대로 그렸으면 |
|---|---|---|
| 주인공 | **오른쪽** (포탈 쪽) — 왼쪽(방벽 쪽)으로 달릴 때는 코드가 뒤집는다 | 그 시트의 `flip = true` |
| 몬스터 · 보스 | **왼쪽** (방벽 쪽으로 걸어온다) | 그 시트의 `flip = true` |

## 반복 · 한 번 재생 · 이벤트 프레임

| 동작 | 재생 | 그리는 법 | 이벤트 (`events`) |
|---|---|---|---|
| `idle` | 반복 | 30 프레임 = 숨 한 번, 30 → 1 이 이어지게 | — |
| `walk` | 반복 | 30 프레임 = 두 걸음 (왼발 · 오른발), 30 → 1 이 이어지게 | 8 · 23 = `"step"` (발이 땅에 닿는 순간 — 무거운 몬스터 먼지) |
| `attack` | 한 번 | 1~10 들어 올림(예비 동작) → **12~14 타격** → 나머지 되돌아옴. 30 = 다시 설 자세 | 주인공 13 · 몬스터 14 = `"hit"` (망치가 닿는 · 방벽을 치는 순간 — 불꽃 · 히트스톱을 맞춘다) |
| `block` | 한 번 | 방패를 들어 버팀 → 5 에서 막아 냄 → 풀림 | 5 = `"guard"` (룬 방패 파동) |
| `hit` | 한 번 (60 fps = 0.5초) | 2~6 크게 움찔 · 뒤로 젖힘 → 15~20 까지 제자리로, 나머지는 서 있는 자세 | — |
| `death` | 한 번 | 쓰러짐 → 18 땅에 닿음 → 나머지 가라앉음 · 흩어짐. 30 = 마지막 모습 (그 뒤 코드가 지운다) | 18 = `"fall"` |

- 한 번 재생 시트는 끝나면 마지막 프레임에 멈춘다 (`done`). 이벤트 프레임을 바꿔 그렸으면 `data/battle_anim.lua` 의 `events` 도 같이 고친다 (`{ [프레임] = "이름" }`, 한 프레임에 여럿이면 `{ "hit", "shake" }`).

## 크기 맞추기 (`scale`)

- 그리는 크기 = 칸 크기 × `scale` × `opts.scale` — 호출 측이 `opts.size`(지금 코드 몸체를 그리는 긴 변 px — 몬스터 `SpriteBank.draw_monster` 의 size, 주인공 `art.hero.height`)를 주면 **칸 긴 변 = size × scale** 로 맞춘다. 처음 값 `scale = 1.15` (칸 안 캐릭터가 칸의 약 85% 라 지금 원화와 같은 크기로 보이게) — 그림이 들어오면 사람이 보고 고른다 (마감 원칙 4).
- 그 위에 `opts.sx` · `opts.sy`(찌그러짐 — 발 중심 기준) · `opts.rotation`(발 중심 기준) · `opts.flip` · `opts.color` / `opts.alpha` 를 곱한다. 색을 주지 않으면 지금 색 · 셰이더(흰 점멸 실루엣 등)를 그대로 쓴다.

## 읽는 방식 · 폴백

- `ui/SheetAtlas.has(id)` 가 처음 물을 때 한 번 찾는다 (`love.filesystem.getInfo` → `pcall(love.image.newImageData)` → 크기 검사 → `love.graphics.newImage(…, { mipmaps = true })`, 선형 필터). 결과(시트 또는 없음)를 캐시하고 `SheetAtlas.reload()` 가 다시 찾는다. 없는 까닭은 `SheetAtlas.reason(id)` = `"ok"` | `"missing"` | `"broken"` | `"too_wide"` | `"grid"` | `"cell"` | `"unknown"` | `"disabled"`, 전체 목록은 `SheetAtlas.status()`.
- 없음 · 깨짐 · 규격 틀림 · `--missing-assets` · `SheetAtlas.set_enabled(false)` → `draw` 가 `false` → 지금 코드 모션. 동작마다 따로라, 예를 들어 `goblin_walk` 만 넣으면 고블린 걷기만 시트로 바뀌고 공격 · 피격 · 죽음은 지금 그대로다.
- 게임을 켠 채 파일을 바꾸면 다음 실행부터 보인다.
- 배포: `tools/build_windows.ps1` 은 `assets/` 전체를 싣는다 → `assets/anim/*.png` 는 따로 고칠 것 없이 실린다 (데이터에는 폴더 `"assets/anim"` + 파일 이름만 있어 파일이 없어도 경고가 나지 않는다).

## 검사

- `lovec . --smoke-test --only SmokeBattleAnim` (`--shots` 면 세이브 폴더에 `smoke_battle_anim.png`): 규격 표 (id · 칸 수 · 너비 · 발 중심 = baseline · 공격마다 `"hit"`) · 재생 상태 (fps · 반복 · 한 번 재생 · 건너뛴 프레임 이벤트 한 번 · restart · seek) · 세이브 폴더 `assets/anim/` 에 임시 6×5 · 8×4 시트를 써서 쿼드 수 · 1 / 30 프레임 색 · **발 중심이 (x, y) 에 오는지** · 뒤집기 · size · 찌그러짐 · 색 · 4096 초과 / 정수 아닌 칸 / 규격과 다른 칸 / 깨진 파일 / 없는 파일 = 폴백 · 임시 파일 정리. 넣은 실제 시트가 규격에 맞는지도 이 검사의 `sheets found` 수와 콘솔의 `[SheetAtlas] … rejected` 줄로 본다.

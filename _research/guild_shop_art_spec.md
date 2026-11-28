# 길드 상점 품목 그림 규격 (사람이 그려 넣는 PNG)

길드 창 [길드 상점] 탭(`ui/GuildShopTab`)의 4개 품목은 지금 코드로 그린 벡터 아이콘(`ui/ShopIcons`)으로 보인다.
아래 경로에 PNG 를 넣으면 **선반 칸 아이콘**과 **아래 안내판의 큰 메달 아이콘** 두 곳이 그 그림으로 바뀐다.
파일이 없으면 지금 화면 그대로다 (마감 원칙 2 — UI 이미지는 사람이 만들어 넣고, 코드는 훅과 폴백만).

## 품목 표

| id (`data/shop.lua` day_offers 순서) | 이름 ko / en (`shop.<id>.name`) | 효과 문구 ko / en (`shop.<id>.text`) | 쓰임새 ko / en (`guild_ui.shop_use.<id>`) | 값 · 효과 (`data/shop.lua`) | 지금 그림 (없을 때) | **PNG 넣을 곳** |
|---|---|---|---|---|---|---|
| `water_barrel` | 축복받은 정화수 통 / Blessed Water Barrel | 정화수 +70% / Purified water +70% | 세척 브러시로 오염을 닦을 때 쓰는 정화수를 채웁니다. 완세척한 유물은 가치와 공격력이 1.5배. / Refills the purified water your scrub brush uses. A fully cleaned relic is worth 1.5x and hits 1.5x harder. | 35 G · `kind = "supply"` · 정화수 +70 | `ShopIcons` 의 `ICONS.water_barrel` (둥근 유리 병 · 푸른 성수 · 코르크 · 별 꼬리표) | `assets/ui/shop/water_barrel.png` |
| `uv_pack` | 고농축 UV 배터리 팩 / Concentrated UV Battery Pack | UV 배터리 +70% / UV battery +70% | UV 스캐너 렌즈를 켜는 동안 줄어드는 배터리를 채웁니다. 위조 인장 · 숨은 저주 · 균열 적발에 필요합니다. / Refills the battery your UV scanner lens drains while lit — needed to expose forged seals, hidden curses and cracks. | 35 G · `kind = "supply"` · UV +70 | `ICONS.uv_pack` (황동 마개 유리 원통 · 보라 발광 심 · 구리 코일 · 번개 표식) | `assets/ui/shop/uv_pack.png` |
| `repair_kit` | 방벽 수리 키트 / Wall Repair Kit | 방벽 내구도 +30 / Wall HP +30 | 밤에 몬스터가 갉아 먹은 방벽 내구도를 즉시 메웁니다. 방벽이 0이 되면 패배입니다. / Instantly patches wall durability gnawed away at night. If the wall hits 0, you lose. | 60 G · `kind = "repair"` · 방벽 +30 | `ICONS.repair_kit` (쇠띠로 묶은 결계석 블록 3개 · 리벳 · 푸른 결계 룬) | `assets/ui/shop/repair_kit.png` |
| `tempering_stone` | 연마석 / Tempering Stone | 용광로 +2 이상 강화 재화 (하루 1개 한정) / Fuel for +2 and higher forging (1 per day) | 용광로 +2 이상 강화에 들어가는 숫돌입니다. 길드는 하루에 하나만 풉니다. / The whetstone the forge needs from +2 and up. The guild releases only one a day. | 60 G · `kind = "stone"` · 연마석 1 · `daily_limit = 1` | `ICONS.tempering_stone` (`HudSymbols` whetstone 숫돌 + 물방울 2 + 반짝임) | `assets/ui/shop/tempering_stone.png` |

- 문구 출처: `data/locales/<ko|en>/game.lua` (`shop.*`) · `data/locales/<ko|en>/guild.lua` (`guild_ui.shop_use.*`). 화면 표시는 언제나 로케일에서 읽는다 — 그림 안에 글자를 넣지 않는다.
- 그림을 그리는 곳 (둘 다 `ShopIcons.draw(id, cx, cy, size, time)` 한 함수를 거친다):
  - 선반 칸: `GuildShopTab:_slot` — 칸(`layout.guild.shelf`, 칸 164x192)의 가로 가운데 · 칸 위에서 76px, **아이콘 상자 78px** (구매 순간 최대 x1.16 ≈ 90px 로 톡 튐, 호버 3px · 고르면 6px 들림). 뒤에 품목 색 빛번짐(`Draw.glow` 반지름 54), 아래(칸 위에서 118px)에 납작한 그림자 타원.
  - 안내판 메달: `GuildShopTab:_counter` — 안내판(`layout.guild.shop_counter`) 왼쪽 위에서 (92, 92) 중심, 어두운 원판(반지름 61) · 황동 고리(반지름 58) 안, **아이콘 상자 92px**.
- 품목 강조 색 (선반 빛번짐 · 보유량 배지 · 안내판 이름 글자, `GuildShopTab` 의 `COLORS`): 정화수 = `link_boost` 청록 (0.40, 0.88, 1.00) · UV = `uv` 보라 (0.62, 0.38, 1.00) · 수리 키트 = `good` 초록 (0.45, 0.90, 0.50) · 연마석 = `stone` 청회 (0.66, 0.80, 0.92).

## 권장 PNG 규격

| 항목 | 값 | 근거 |
|---|---|---|
| 크기 | **512 x 512 px** (정사각형, 최소 256 x 256 — 4K 전체화면은 x3 = 276px 라 256 은 조금 늘어난다, 512 를 넘기지 않는다) | 화면에서 가장 크게 그리는 곳 = 안내판 메달 92px (선반은 78px, 톡 튈 때 ≈ 90px). 논리 해상도 1280x720 기준이라 전체화면 1920x1080 은 x1.5 = 138px, 2560x1440 은 x2 = 184px → 2배 여유를 둔 256. 밉맵 + 선형 필터로 줄여 그리므로 크게 그려도 깨끗하다 |
| 배경 | **투명** (RGBA PNG, sRGB) | 선반 칸 · 메달 원판 위에 얹힌다 |
| 맞춤 | 비율 유지 · 가운데 · **긴 변 = 아이콘 상자** (`data/art.lua` 의 `shop_icons.fit` = 1.0) | 정사각형이 아니어도 찌그러지지 않는다 — 긴 변이 78 / 92px 에 맞춰지고 짧은 쪽은 빈다 |
| 안쪽 여백 | 사방 약 6% (256 기준 **16px**), 바닥은 8~12px | 선반 칸 왼쪽 위 모서리에 가격 태그가 겹친다 · 메달은 원(황동 고리)이라 네모 캔버스의 네 모서리가 고리 밖으로 나간다 → 주체는 캔버스에 내접하는 원 안에 |
| 바닥선 | 물건의 아래 끝을 캔버스 아래쪽 가까이 | 선반의 그림자 타원이 아이콘 상자 바로 아래(칸 위에서 118px)에 깔린다 — 물건이 그림자 위에 놓여 보이게 |

## 아트 디렉션

- 다크 판타지 · 그래픽노블 잉크 톤 (유물 원화 · 엘리나 · 방어구와 같은 결): 굵은 먹 외곽선(어두운 갈색 `#120E0B` 근처), 금속 · 유리 · 돌의 음영, 따뜻한 황동 포인트.
- 주체 하나를 **가운데**에 — 작은 크기(78px)에서도 실루엣으로 무엇인지 읽혀야 한다: 정화수 = 둥근 병/통 + 푸른 물, UV = 보라로 빛나는 유리 전지 + 구리 코일, 수리 키트 = 쇠띠 묶은 돌 블록 + 푸른 룬, 연마석 = 숫돌 덩이 + 물방울.
- 품목 강조 색(위 표)을 그림 안 발광부에 맞추면 선반 빛번짐 · 배지 색과 어울린다.
- **바깥 그림자 · 큰 외곽 광채는 굽지 않는다** — 선반이 빛번짐과 바닥 그림자를, 메달이 어두운 원판을 이미 그린다. 은은한 림 라이트 · 안쪽 발광은 괜찮다.
- 그림 안에 글자 · 숫자 · 가격을 넣지 않는다 (이름 · 가격 · 보유량은 코드가 로케일로 그린다).
- 정지 그림으로 쓰인다 (벡터 아이콘의 맥동 대신) — 위치 들림 · 구매 순간 톡 튀는 크기 변화는 코드가 그대로 준다.

## 읽는 방식 · 폴백

- 경로: `data/art.lua` 의 `shop_icons = { dir = "assets/ui/shop/", fit = 1.0 }` → `<dir><품목 id>.png`. 폴더 `assets/ui/shop/` 은 처음 넣을 때 만든다.
- `ui/ShopIcons.image(id)` 가 처음 그릴 때 한 번 찾는다(`love.filesystem.getInfo` → `pcall(love.graphics.newImage, path, { mipmaps = true })`, 선형 필터) — 결과(그림 또는 없음)를 캐시하고, `ShopIcons.reload()` 가 다시 찾는다. 지금 경로는 `ShopIcons.source(id)` = `"image"` | `"vector"`.
- 그림이 있으면 `ShopIcons.draw` 가 벡터 아이콘 대신 같은 중심 · 같은 상자에 비율을 지켜 그린다 (선반의 들림 · 구매 팝 크기 · 빛번짐 · 그림자 · 테두리는 그대로).
- 파일이 없으면, 읽지 못하면(깨진 파일 — 콘솔에 `[ShopIcons] failed to load …` 한 줄), `--missing-assets` 면 지금 벡터 아이콘 그대로 — 크래시 없음. 4개 중 일부만 넣어도 된다 (품목마다 따로).
- 게임을 켠 채 파일을 바꾸면 다음 실행부터 보인다 (`ShopIcons.reload()` 를 부르는 UI 는 아직 없다).
- 배포: `tools/build_windows.ps1` 은 `assets/` 전체를 싣는다(`assets/sheets/` · `assets/voices/` · `.md` 등만 뺀다) → `assets/ui/shop/*.png` 는 따로 고칠 것 없이 실린다. 데이터의 `"assets/ui/shop/"` 은 폴더 경로라 파일이 없어도 경고가 나지 않는다.
- 검사: `lovec . --smoke-test --only SmokeShopArt` (`tools/SmokeShopArt.lua` — 그림 없는 품목 = 벡터 · 세이브 폴더에 임시 64x32 PNG 를 넣고 reload → 선반 칸 · 메달 가운데 픽셀이 그 그림 · 비율 유지 · 상자 안 · 깨진 파일 = 벡터 · 임시 파일 정리, `--shots` 면 `smoke_shop_art.png`).

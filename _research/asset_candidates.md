# 심야 던전 공방 (Midnight Dungeon Workshop) — 스팀 상용 마감 리소스 구매 리서치

- **조사 기준일:** 2026-11-25
- **대상 엔진 및 조건:** LÖVE2D 11.5 (Unity 전용 셰이더/프리팹 제외, 일반 `WAV`/`OGG`, 투명 `PNG`/`PSD`/`SVG`/`AI` 원본 필수)
- **화풍 기준:** 굵은 검은 먹선 + 무광 어두운 어스 톤(철제·낡은 목재·양피지·황동·버건디/보라 포인트)의 2D 다크 판타지 핸드드로운 코믹 화풍
- **검증 원칙:** 모든 후보(총 21종 = 카테고리별 7종)는 실제 판매 페이지와 라이선스 문구를 브라우저로 직접 열어 가격·포맷·라이선스·비AI 근거를 확인한 상품만 수록했습니다. 픽셀 아트, 8비트/칩튠, 모바일 캐주얼 광택 UI, AI 보조/생성 공시 팩, 비상업(CC-BY-NC)·구독형·Unity 제한 라이선스는 전량 제외했습니다.

> **참고 (조사 중 사이트 보안 확인):** GameDev Market 추가 페이지 열람 및 itch.io 태그 검색 과정에서 Cloudflare 보안 확인(Turnstile/403)이 발생해, 안전 규칙에 따라 우회 없이 즉시 중단하고 차단 이전에 직접 열람·확인 완료한 상품들만 본 보고서에 수록했습니다. 일부 GameDev Market UI 팩의 확대 갤러리(4상태 버튼 세부 확인 등)는 하단 **10분 직접 검수 체크리스트**에서 구매 전 최종 확인하시길 권장합니다.

---

## 1. 효과음 (SFX) — 7개 후보

**대체 목표 범위 (기존 44종 슬롯):**
- **대장간/용광로:** 모루 쇠망치 타격(약/중/강), 실패 균열음, 화로 불꽃, 숫돌
- **상점/감정/UI:** 묵직한 목재·철제 버튼 클릭, 양피지 넘김, 밀랍 도장, 금화, 브러시/물, 마법 스캔
- **전투/보스전:** 근접 검격, 화염/번개/서리/암흑 마법 투사·적중, 방벽 피격, 구르기, 금속 저스트 가드 패링, 반사 충격파

| 후보명 | 제작자 | 스토어 및 직접 URL | 가격 (무료 샘플 URL) | 상업용/스팀 라이선스 (크레딧 필요 여부) | 제공 포맷 | 비AI 근거 / 출시연도 | 우리 게임 적합도 (강점 / 부족한 파트) |
|---|---|---|---|---|---|---|---|
| **#GameAudioGDC Bundles** (2015–2024 아카이브 + GDC 2026) | Sonniss (다수 전문 스튜디오) | Sonniss<br>https://sonniss.com/gameaudiogdc/<br>https://gdc.sonniss.com/ | **$0 (무료)**<br>(직접 ZIP/토렌트 및 트랙리스트 시트 제공; 페이지 내 플레이어 없음) | 영구·로열티 프리·상업/스팀 무제한 ([License v2.0](https://sonniss.com/gdc-bundle-license/)) · **크레딧 불필요** · AI 학습 금지 | 무압축 원본 **WAV** (벤더 원본, 통상 44.1–96kHz / 16–24bit), 총 200GB+ (2026 7.47GB+) | 2015–2024 & 2026<br>홈페이지 *"Sonniss does not accept AI-generated sounds"* 명시, 실제 스튜디오 녹음 | **강점:** 금속 타격·불꽃·나무/돌·물·기계 클릭 등 실제 녹음 폴리를 무료로 대량 확보 가능.<br>**부족:** 다장르 혼합 샘플러라 톤 통일을 위해 직접 선별·EQ 정리가 필요하며, 판타지 마법·일관된 UI 세트는 보완 필요. |
| **Fearless Fantasy Bundle** *(및 개별 판타지 팩 4종)* | Ovani Sound | Ovani Sound<br>[번들](https://ovanisound.com/products/black-friday-mega-bundle-2026?variant=67980177834299&currency=USD)<br>개별: [Medieval](https://ovanisound.com/products/medieval-fantasy-sound-fx-pack?currency=USD) / [Fantasy UI](https://ovanisound.com/products/fantasy-ui-sound-fx-pack?currency=USD) / [Melee](https://ovanisound.com/products/weaponry-melee-sound-fx-pack?currency=USD) / [Magic](https://ovanisound.com/products/simple-magic-sound-fx-pack-vol-1?currency=USD) | 번들 **$34.99** 세일 (정가 가치 $670; SFX 11팩+BGM 9팩)<br>개별 **$10.00** 세일 (정가 **$20.00**)<br>(각 상품 페이지 내 SoundCloud 미리듣기) | 영구·로열티 프리·상업/스팀 가능 ([ToS](https://ovanisound.com/policies/terms-of-service), [FAQ](https://ovanisound.com/pages/faq)) · **SFX/BGM 크레딧 불필요** (Voices만 크레딧 필수, Roblox 업로드 금지) | **WAV** (44.1kHz / 16-bit, 메타데이터 포함)<br>개별 4팩 합계 713종 (Medieval 171 + UI 180 + Melee 171 + Magic 191) | FAQ 명시 *"No. We do not use AI to create any of our sounds or music."*<br>실제 사운드 디자이너 제작 (약관 2026-10-30 갱신) | **강점:** 단일 스튜디오 제작으로 **UI 클릭/인벤토리 · 근접 검격/방어/패링 · 화염/번개/서리 마법**의 톤 통일감이 최상.<br>**부족:** 전용 대장간(모루 강약·숫돌·화로)과 양피지·밀랍 도장·브러시/물 감정 폴리 부재 → `Blacksmith Sounds Pack`·Sonniss 병행 필수. |
| **Medieval Fantasy SFX Bundle** | MagicSoundEffects | GameDev Market<br>https://www.gamedevmarket.net/asset/medieval-fantasy-sfx-bundle | **$99.00** (개별 합산 $207)<br>(페이지 내 SoundCloud 미리듣기 & PDF 트랙리스트 링크) | GameDev Market Pro Licence ([약관 4절](https://www.gamedevmarket.net/terms-conditions)) · 영구·스팀 무제한 상업 가능 · **크레딧 불필요** | **WAV & OGG** (Stereo 44.1kHz / 16-bit), **2,944 SFX** (12팩, 1.9 GB ZIP) | 최종 업데이트 **2023-04-27**<br>Logic 제작 · `Allows usage with AI?: No` | **강점:** **암흑/흑마법+원소 마법(1,081종), 중세 무기/방패/패링(901종), UI/인벤토리(296종), 비/바람 루프**를 단일 제작자 WAV+OGG로 한 번에 해결.<br>**부족:** 대장간 모루 약/중/강 타격·숫돌·밀랍 도장·물세척 감정은 세분화 부족. |
| **Blacksmith Sounds Pack** | Rnaw Sala / AudioPixel | GameDev Market<br>https://www.gamedevmarket.net/asset/blacksmith-sounds-pack | **$18.00**<br>(페이지 내 YouTube · SoundCloud 미리듣기 및 트랙리스트 링크) | GameDev Market Pro Licence · 영구·스팀 무제한 상업 가능 · **크레딧 불필요** | **WAV & OGG** (Stereo 44.1kHz / 16-bit), **101 SFX** (72.75 MB, 심리스 루프 포함) | **2021-05-05** (2022년 이전 검증)<br>**"Recorded with Zoom H6"** + Logic Pro X 명시 · `No AI` | **강점:** 우리 게임의 핵심 정체성인 **대장간/용광로(모루 타격, 제련, 심리스 화로 루프)**를 실제 마이크 녹음으로 정확히 저격하며 LÖVE2D용 WAV+OGG 동시 제공.<br>**부족:** 상점 UI·감정·전투/마법 파트는 전혀 없어 대형 판타지 팩과 조합 필수. |
| **Full Fantasy 250 SFX Pack** *(+ Free 200 SFX Pack)* | TomMusic | itch.io<br>https://tommusic.itch.io/full-250-fantasy-sfx-pack | **$5.00** (BGM 포함 번들 $7.50)<br>무료판(200종): https://tommusic.itch.io/free-fantasy-200-sfx-pack<br>(페이지 내 YouTube 미리듣기) | 커스텀 로열티 프리 라이선스 · 상업/개인 프로젝트 허용 · **크레딧 불필요**(선택) · 재배포 금지 | **WAV & OGG**, **250+ SFX** (~325 MB; 무료판 200+ SFX, 317 MB) | itch.io **`No generative AI was used`** 명시 · 2025–2026 활성 유지, 실제 스팀 출시작 채택 사례 확인 | **강점:** $5(또는 무료 200종)로 검/활·주문·채광 강타·문/상자·발걸음·인벤토리 UI를 WAV+OGG로 확보하는 최고 가성비 스타터.<br>**부족:** 모루/숫돌, 저스트 가드 금속 패링, 양피지·밀랍 도장, 4원소 마법 세분화 부족. |
| **Combat Sound Bundle / Arcane Activations** *(+ Free SFX)* | Shapeforms (Rich McBride) | itch.io<br>[Combat Bundle](https://itch.io/s/200771/combat-sound-bundle)<br>[Arcane Activations](https://shapeforms.itch.io/arcane-activations)<br>[Complete 2025 ($179)](https://itch.io/s/196755/shapeforms-audio-complete-collection-2025) | Combat **$49.00** (정가 $68.98) / Arcane **$29.99**<br>무료(180종): https://shapeforms.itch.io/shapeforms-audio-free-sfx<br>(페이지 내 SoundCloud 미리듣기) | 로열티 프리·상업/비상업 프로젝트 가능 · **크레딧 불필요** | **WAV** (**24-bit/48kHz & 16-bit/44.1kHz**, Arcane은 **24-bit/96kHz** 포함)<br>Hack&Slash 316 + Bow 570 / Arcane 275+ / Free 180 | 2020-11-23~2025-09 지속 업데이트<br>*"hand-crafted with AAA quality microphones and custom synthesis. No generative AI."* 명시 | **강점:** AAA급 실제 마이크로 녹음한 **금속 검격·방패/패링 충돌**과 **룬/포탈 공명·아케인 UI 61종**이 포탈 1:1 보스전·공명 필살기에 압도적 위력.<br>**부족:** 화로/숫돌, 양피지/브러시 감정, 직관적 화염/서리/번개 투사체 마법은 별도 보완 필요. |
| **Forge & Fantasy - Weapon SFX** | Case Portman | itch.io<br>https://caseportman.itch.io/forge-fantasy-weapon-sfx | **£12.99 GBP** (약 $16~17 USD)<br>(페이지 내 HTML5 인터랙티브 미리듣기 + YouTube 미리듣기) | 커스텀 로열티 프리 · 상업/개인 무제한 프로젝트·수정/레이어링 허용 · **크레딧 불필요** | **WAV & OGG** (**24-bit / 48kHz**), **250+ SFX** (22 MB ZIP) | 페이지 명시 *"Absolutely no AI was used in the making of these sounds"* · 2026년 활성 | **강점:** **모루 타격 약 5종 + 강 5종**과 장검/도끼/창/철퇴/금속·목재 타격 240+종을 24/48 WAV+OGG로 컴팩트하게 제공.<br>**부족:** 대장간 화로 불꽃·숫돌·실패 균열음, 상점 UI, 원소 마법 미포함. |

> **추가 확인된 GameDev Market 대안:** `Audios_With_Love` — [SFX Bundle Collection](https://www.gamedevmarket.net/asset/sfx-bundle-collection) ($100, 5,246 WAV, 23팩, Logic Pro X, No AI) 및 `The_Sound_Guild` — [Combat Sounds Bundle](https://www.gamedevmarket.net/asset/combat-sounds-bundle) ($35, 719 WAV) + [User Interface - SFX Bundle](https://www.gamedevmarket.net/asset/user-interface-sfx-bundle-2) ($35, 883 WAV)도 모두 GDM Pro Licence·비AI로 확인되었습니다.

---

## 2. 2D 다크 판타지 UI 에셋 (9-슬라이스 교체용) — 7개 후보

**필수 10개 슬롯 기준:** `panel_frame`(어두운 철제/목재 모달), `parchment_card`(낡은 양피지 카드/툴팁), `btn_normal`/`btn_hover`/`btn_pressed`/`btn_disabled`(4상태 버튼), `slot_frame`(음각 아이템 슬롯), `bar_frame`·`bar_fill`(진행 바), `divider`(황동/장식 구분선)

| 후보명 | 제작자 | 스토어 및 직접 URL | 가격 (무료 샘플 URL) | 상업용/스팀 라이선스 (크레딧 필요 여부) | 제공 포맷 | 비AI 근거 / 출시연도 | 우리 게임 적합도 (강점 / 부족한 파트) |
|---|---|---|---|---|---|---|---|
| **Dark Fantasy GUI + Icons Bundle** *(+ PSD/AI)* / 단품 **Dark Fantasy GUI** | BluBluGames | GameDev Market<br>[번들 ($30)](https://www.gamedevmarket.net/asset/dark-fantasy-gui-icons-bundle-psd-gui-files-ai-icons-files)<br>[단품 ($15)](https://www.gamedevmarket.net/asset/dark-fantasy-gui-2) | 번들 **$30.00**<br>단품 **$15.00**<br>(무료 샘플 없음, 페이지 내 24장 미리보기) | GameDev Market Pro Licence · 영구·엔진 무관·스팀 상업 가능 · **크레딧 불필요** | 번들: **개별 투명 PNG + 레이어 분리 PSD(GUI) + AI(아이콘 200+)** (804 MB)<br>단품: PNG 200+ (387 MB) | Illustrator & Photoshop 제작 · `Allows usage with AI?: No`<br>업데이트 2025-09 / 2025-11 | **강점:** **굵은 검은 먹선 + 어두운 철제·버건디·슬레이트 + 장식 모서리**가 우리 게임 코믹 화풍과 일치도 1순위. 리컬러용 흰 프레임 변형 포함.<br>**부족:** `parchment_card`(낡은 양피지) 여부와 4상태 버튼·`divider` 세부 시트는 구매 전 24장 갤러리에서 직접 확인 필요(양피지 보완 시 Cleric/Rexard 조합 추천). |
| **Cleric RPG GUI** | Kodiak Graphics | itch.io<br>https://kodiakgraphics.itch.io/cleric | **$8.00**<br>(무료 샘플 없음, 페이지 내 다수 완성·분해 스크린샷) | 제작자 댓글 공식 확인: 유료 상업 게임(스팀) 사용 허용 · **크레딧 의무 표기 없음** | **슬라이스 투명 PNG (1920×1080) + 스마트 오브젝트 PSD 25종** (메인 12 + 리소스 13) + 폰트/가이드 (841 MB RAR) | itch.io **`No generative AI was used`** 명시 + *"Hand-painted Elements"* + 25개 스마트 오브젝트 PSD (1년+ 검증) | **강점:** **10슬롯 커버력 최상 + $8 최고 가성비.** 어두운 철제/황동 모달 + **붉은 밀랍 도장이 찍힌 낡은 양피지 책/두루마리(`parchment_card`)**·음각 슬롯·게이지 바·구분선 모두 확인.<br>**부족:** 굵은 코믹 먹선보다는 클래식 회화형 CRPG 톤(PSD에서 외곽선 Stroke 보강 가능), 4상태 버튼 중 `disabled`/`pressed`는 PSD 레이어로 간편 파생 필요. |
| **Fantasy GUI** | Rexard | GameDev Market<br>https://www.gamedevmarket.net/asset/fantasy-gui-8738 | **$6.00**<br>(무료 샘플 없음, 페이지 미리보기) | GameDev Market Pro Licence · 영구·스팀 상업 가능 · **크레딧 불필요** | **개별 투명 PNG + 레이어 분리 PSD** (Photoshop, 9.79 MB) | **2017-05-13** (2022년 이전 프리-AI 검증 제작자) · `Allows usage with AI?: No` | **강점:** **굵은 어두운 윤곽선 + 낡은 양피지(`parchment_card`) + 철제/황동 테두리 + 3x4 음각 `slot_frame` + `bar_frame`/`bar_fill`**이 $6에 레이어 PSD까지 제공됨.<br>**부족:** 9.79 MB 컴팩트 구성이라 대규모 모달 변형·4상태 버튼 전체·`divider`는 PSD 레이어 변형이나 메인 UI 팩 보조로 활용 추천. |
| **Mercenary RPG GUI** | Kodiak Graphics | itch.io<br>https://kodiakgraphics.itch.io/mercenary-rpg-gui | **$5.00**<br>(무료 샘플 없음, 페이지 미리보기) | 동일 제작자 상업용/스팀 영구 허용 · **크레딧 의무 표기 없음** | **슬라이스 PNG + 레이어 분리 PSD 18종** | Kodiak Graphics 비AI 핸드페인팅 + 18개 PSD 원본 제공 | **강점:** $5 초저가로 투박한 철제/가죽 계열 용병 공방 UI의 PSD 18종 확보 가능 (`Cleric`과 톤 호환).<br>**부족:** 화려한 황동 장식·양피지 요소는 `Cleric` 대비 적으며, 4상태 버튼·구분선 세부는 구매 전 미리보기 확인 필요. |
| **DARK FANTASY RPG UI – PRIMORDIAL** | Ultra-Knight | GameDev Market<br>https://www.gamedevmarket.net/asset/dark-fantasy-rpg-ui-primordial | **$29.25** 세일 (정가 **$45.00**)<br>(무료 샘플 없음) | GameDev Market Pro Licence · 영구·스팀 상업 가능 · **크레딧 불필요** | **개별 PNG + 레이어 분리 SVG** (Inkscape 벡터, 50.3 MB) | Inkscape 레이어 벡터 제작 · `Allows usage with AI?: No`<br>업데이트 2026-11-18 | **강점:** 디아블로 풍 철제·석재 프레임 + **낡은 양피지 초상/카드(`parchment_card`)** + 크림슨 포인트 + `slot_frame`·`divider` 확인. SVG 원본이라 먹선 굵기/해상도 조절 자유도 높음.<br>**부족:** 4상태 버튼·진행 바 상세 시트는 구매 전 갤러리 직접 검수 필요. |
| **Dark Fantasy RPG UI Toolkit** | Ultra-Knight | GameDev Market<br>https://www.gamedevmarket.net/asset/dark-fantasy-rpg-ui-toolkit | **$25.35** 세일 (정가 **$39.00**)<br>(무료 샘플 없음) | GameDev Market Pro Licence · 영구·스팀 상업 가능 · **크레딧 불필요** | **개별 PNG + 레이어 분리 SVG** (Inkscape 벡터, 69.84 MB) | Inkscape 레이어 벡터 제작 · `Allows usage with AI?: No`<br>업데이트 2026-03-25 | **강점:** 69.8 MB 대형 SVG+PNG 툴킷으로 다크 슬레이트/크림슨 모달·탭·인벤토리 그리드·버튼 폭넓게 수록.<br>**부족:** `PRIMORDIAL`보다 양피지/목재 온기가 적고 차가운 다크 톤 위주. 4상태 버튼·구분선 세부는 구매 전 갤러리 확인 필요. |
| **Dark Fantasy ui** | GabrielaTot | GameDev Market<br>https://www.gamedevmarket.net/asset/dark-fantasy-ui | **$6.00**<br>(무료 샘플 없음) | GameDev Market Pro Licence · 영구·스팀 상업 가능 · **크레딧 불필요** | **개별 PNG + 편집 가능 AI** (Adobe Illustrator 벡터, 27.42 MB) | Adobe Illustrator 벡터 제작 · `Allows usage with AI?: No`<br>업데이트 2024-10-07 | **강점:** 블라스퍼머스/캐슬바니아 풍 검은 잉크 가시 장식·은/크림슨 고딕 프레임·체력/진행 바가 $6에 벡터 AI 원본으로 제공됨(포탈 보스전 HUD에 강점).<br>**부족:** **따뜻한 목재·황동·낡은 양피지(`parchment_card`) 부재**로 낮 공방 메인 UI 단독 사용에는 부적합. |

> **직접 열람 후 제외한 주요 UI 후보:**
> - **LayerLab** (`GUI Pro - Fantasy RPG` $39.99 / `GUI - The Stone` $15~$24.99, `layerlab.io` · `layerlab.itch.io`): 비유니티 PNG/PSD 직접 구매와 영구 상업 라이선스는 확인했으나, 화풍이 밝고 광택 있는 모바일 캐주얼 스타일(가상 조이스틱·하트/코인 상단 바)이라 제외.
> - **Ravenmore** (`Fantasy 2D GUI`, GDM $5) & **beelance** (`Dark Spirit [GUI]`, GDM): 모바일 캐주얼/가챠 스타일로 제외.
> - **Velora Society** (`Wayside`, itch.io): 페이지 FAQ에 AI 이미지 생성 보조(`ImageGen drafts`) 공시로 제외.

---

## 3. 2D 전투 VFX 스프라이트 시트 / PNG 시퀀스 — 7개 후보

**필수 이펙트 5영역:** ① 근접 검기/슬래시 ② 타격 스파크/불꽃 ③ 황금 패링 섬광·원형 충격파 ④ 구르기 먼지/연기 ⑤ 화염·번개·서리·보라(균열) 적중 임팩트

| 후보명 | 제작자 | 스토어 및 직접 URL | 가격 (무료 샘플 URL) | 상업용/스팀 라이선스 (크레딧 필요 여부) | 제공 포맷 | 비AI 근거 / 출시연도 | 우리 게임 적합도 (강점 / 부족한 파트) |
|---|---|---|---|---|---|---|---|
| **Toon VFX Suite (4팩 조합)**<br>Combat + Magic & Elemental + Explosions/Fire/Smoke + Platformer/Movement | SEAMPROOF | itch.io<br>[Combat](https://seamproof.itch.io/toon-combat-vfx)<br>[Magic & Elemental](https://seamproof.itch.io/toon-magic-elemental-vfx)<br>[Explosions/Fire/Smoke](https://seamproof.itch.io/toon-explosions-fire-smoke-vfx)<br>[Platformer/Movement](https://seamproof.itch.io/toon-platformer-movement-fx) | 개당 **$1.99** 세일 (정가 **$3.99**)<br>핵심 3팩 **$5.97** / 4팩 **$7.96** (정가 $15.96)<br>**각 페이지 내 고해상도 무료 샘플 직접 다운로드 제공** | 상업/비상업 무제한 프로젝트·수정 가능 · **크레딧 불필요**(선택) · 재판매 금지 | **투명 스트레이트 알파 PNG 시퀀스 (1024×1024, 30fps)** + **256px/512px 스프라이트 시트** + `manifest.json` | **`No generative AI was used`** & **`No AI`** 명시<br>2026년 11월 출시 | **강점:** **화풍·기능 모두 1순위 (5/5 완비)!** 굵은 검은 먹선+셀 셰이딩 그래픽노블 톤에 **검격(강철/화염/서리/번개+3연타), 타격 스파크, 황금/강철 패링 섬광+충격파, 구르기 먼지/연기, 화염·번개·서리·보라 아케인/어둠 균열 임팩트**까지 전부 포함.<br>**부족:** 거의 없음 (포탈 보스전 클라이맥스용 과장된 코믹 브러시 변주만 선택 보강 가능). |
| **Sprite VFX Complete Vol. 3** *(또는 개별 $2.99 볼륨)* | Taproot Solutions LLC | itch.io<br>[Vol. 3 번들](https://taproot-solutions-llc.itch.io/sprite-vfx-complete-vol3)<br>개별: [Hits & Impacts](https://taproot-solutions-llc.itch.io/toon-hits-impacts-vfx-vol1) / [Comic Ink](https://taproot-solutions-llc.itch.io/comic-halftone-ink-vfx-vol1) / [Elemental](https://taproot-solutions-llc.itch.io/toon-elemental-magic-vfx-vol1) | 번들 **$21.99** (9팩, 288종)<br>개별 볼륨 **$2.99** (32종)<br>(무료 샘플 없음) | 로열티 프리·상업/개인 가능 · **크레딧 불필요** · 에셋 재판매 금지 | 비유니티 `*-pack.zip` 포함: **768×768 RGBA 투명 PNG 시퀀스 (24fps)** + **3840×3840 5×5 스프라이트 시트** (일반 알파 블렌딩) | **`No generative AI was used`** 명시 · 이미지/비디오 AI 없이 코드 기반 도형 렌더링 명시<br>2026-10~11 업데이트 | **강점:** **인쇄 코믹북 굵은 먹선·하프톤·드라이브러시 검기 + 전용 `Parry Flash`(4점 섬광+반짝임)·원형 충격파·구르기 먼지** 4.5/5 커버.<br>**부족:** 기본 색상이 팝코믹처럼 밝아 LÖVE2D 셰이더 틴팅/채도 억제 권장, 전용 보라 균열 이펙트 부재. |
| **Ultimate Cartoon VFX MEGA PACK - Spritesheets** *(및 Essentials / Sword Slash)* | CartoonCoffee | itch.io<br>[MEGA PACK](https://cartooncoffee.itch.io/megapack-spritesheets)<br>[Essentials ($59.99)](https://cartooncoffee.itch.io/deluxe-spritesheets)<br>[Sword Slash ($19.99)](https://cartooncoffee.itch.io/sword-spritesheets) | MEGA **$98.00** 세일 (정가 **$200**)<br>Essentials **$59.99** / Slash **$19.99**<br>([Sword Slash 페이지 웹 미리보기](https://cartooncoffee.itch.io/sword-spritesheets)) | 상업/개인 프로젝트 무료 사용·수정 가능 · **크레딧 의무 표기 없음** · 재배포 금지 | HD **투명 PNG 스프라이트 시트** (~3.67 GB, **1,500+ VFX**, 보너스 텍스처/마스크) *(별도 PNG 시퀀스판 `megapack-video` 판매)* | **`No generative AI was used`** · Photoshop / After Effects / Clip Studio Paint 제작<br>2023-10~2024-09 업데이트 | **강점:** 1,500+ 압도적 수량으로 검격·타격·충격파·연기·화염/번개/물/차지업 5/5 풀 커버.<br>**부족:** 밝은 애니/발광 위주 톤이라 무광 어두운 먹선 화풍에 맞추려면 채도·블룸 억제가 필요하며, 가격·용량이 큼. |
| **Hand-Painted Elemental VFX Collection Vol. 1** *(+ Vol. 2 & Lightning)* | AD_FX (Animated Effects) | itch.io<br>[Elemental Vol. 1](https://ad-fx.itch.io/vfx-flipbook-elemental-pack-01)<br>[Vol. 2](https://ad-fx.itch.io/vfx-flipbook-cartoon-projectiles-pack)<br>[Lightning](https://ad-fx.itch.io/ad-lightning-pack) | Vol. 1 **$4.90** / Vol. 2 **$2.90** / Lightning **$2.90**<br>**무료 샘플러 3종:** [Free 1](https://ad-fx.itch.io/free), [Free 2](https://ad-fx.itch.io/gameplayvfx-02), [Free 3](https://ad-fx.itch.io/gameplayvfx-03) | `Royalty Free` 태그 표기 (**구체적 크레딧 문구 미기재 → 무료 샘플 ZIP 내부 라이선스 텍스트 확인 필수**) | **투명 PNG 스프라이트 시트 + 1024×1024 PNG 시퀀스** | **`No generative AI was used`** & **`Hand-drawn`** 명시<br>2026년 11월 업데이트 | **강점:** 브러시 질감의 **화염·보라 아케인 소용돌이·연기·93종 번개**가 다크 판타지 포탈 마법에 잘 어울리며 무료 샘플러 3종으로 LÖVE2D 사전 테스트 용이.<br>**부족:** 전용 황금 패링 섬광과 결정질 서리/얼음 부족, 굵은 먹선보다는 회화형 붓질. |
| **118 sprite effects bundle** *(+ Slash sprite effects)* | bestgamekits | GameDev Market<br>[118 번들](https://www.gamedevmarket.net/asset/118-sprite-effects-bundle)<br>[Slash 추가팩](https://www.gamedevmarket.net/asset/slash-sprite-effects) | 번들 **$60.00** (8팩)<br>Slash **$19.00** (23종×4색+BW)<br>(무료 샘플 없음) | GameDev Market Pro Licence · 영구·스팀 무제한 상업 가능 · **크레딧 불필요** | **투명 PNG 스프라이트 시트 / 24fps PNG 시퀀스 + PSD 원본** (번들 244.9 MB / Slash 122.5 MB) | **2017–2022 출시 (완전 프리-AI 검증)**<br>Flash / Photoshop / After Effects 제작 · `No AI` | **강점:** 2017–2020년 원작으로 비AI 신뢰도 100%. **흑백(BW) 틴트용 슬래시 세트**가 LÖVE2D 속성별 색상 변조에 매우 실용적.<br>**부족:** 전용 황금 패링·서리·보라 균열 임팩트 부재, 굵은 먹선보단 깔끔한 Flash 셀 스타일. |
| **2D Handdrawn Sword Slash Effects Pack – 5 Sets** | maomaoshuai | GameDev Market<br>https://www.gamedevmarket.net/asset/2d-handdrawn-sword-slash-effects-pack-5-sets-png-sequences | **$5.00**<br>(무료 샘플 없음) | GameDev Market Pro Licence · 영구·스팀 무제한 상업 가능 · **크레딧 불필요** | **투명 PNG 시퀀스 (5~24프레임, 24fps) + 스프라이트 시트** (2.5 MB) | Photoshop / Animate / AE / Spine 제작 (`Vector`, `Layered`, `No AI`)<br>업데이트 2026-03-05 | **강점:** $5로 날카로운 핸드드로운 근접 검격 5세트를 확보해 포탈 1:1 결투 3연타 콤보 손맛 보강에 적합.<br>**부족:** 근접 검격 단일 전용 팩 → 타격·패링·먼지·원소 마법은 메인 VFX 팩 필수. |
| **Slash FX** | R0i3in | GameDev Market<br>https://www.gamedevmarket.net/asset/slash-fx | **$5.00**<br>(무료 샘플 없음) | GameDev Market Pro Licence · 영구·스팀 무제한 상업 가능 · **크레딧 불필요** | **4K+ 고해상도 PNG 스프라이트/텍스처 시트 20장** (58.42 MB) | **2018-05-22 (완전 프리-AI 검증)**<br>After Effects / Photoshop 제작 · `No AI` | **강점:** 2018년 검증 4K 초고해상도 역동적 브러시 검기 20종 — 보스 강타/주인공 스킬 궤적 보강에 유리.<br>**부족:** 검격 단일 전용 팩 → 나머지 4영역 미포함. |

> **직접 열람 후 제외한 주요 VFX 후보:**
> - **AI 보조/생성 공시로 제외 (9종):** `inkharbor (Pulse Flipbooks)`, `ADLq Studio / AdielFru`, `badicalthings`, `The Cooked Works`, `OhmTap`, `taeyeyta`, `Sh4rkDev`, `Snayneo`, `aigameassetlab`.
> - **LÖVE2D 비호환(Unity/Godot 전용 셰이더·프리팹, PNG 시트 없음)으로 제외:** `EricWang` (Unity `.unitypackage` 전용), `Hun0FX Stylized Combat VFX` (Godot/Three.js 씬 전용), `coal1220` (정적 텍스처).
> - **픽셀 아트·라이선스 미기재·스타일 불일치로 제외:** `Pimen`, `Ansimuz`, `BDragon1727`, `sinbadstudios`(라이선스 미기재+픽셀), `ashishlko11`(ParticleIllusion 소프트 입자), `zhengzhy`(모바일 광택 폭발).

---

## 4. 최종 조합 추천안 (총예산 USD)

### 추천안 1: 가성비 조합 (총 **$50 이하**)
무료 검증 실녹음 팩으로 대량 폴리를 깔고, 우리 게임 핵심 정체성(대장간 타격·양피지/철제 UI·먹선 전투 VFX)에만 예산을 집중하는 실전 조합입니다.

| 영역 | 선택 상품 | 현재 세일가 (USD) | 정가 기준 (USD) | 역할 및 보완 포인트 |
|---|---|---:|---:|---|
| **SFX (무료 베이스)** | Sonniss `#GameAudioGDC` + Shapeforms `Free SFX` (180종) | $0.00 | $0.00 | 금속 충돌·불꽃·종이/양피지·물·UI 기본 실녹음 폴리 |
| **SFX (핵심 유료)** | TomMusic `Full Fantasy 250 SFX Pack` | $5.00 | $5.00 | 검/활·주문·문/상자·인벤토리 기본 톤 통일 (WAV+OGG) |
| **SFX (대장간 전용)** | Rnaw Sala `Blacksmith Sounds Pack` | $18.00 | $18.00 | Zoom H6 실녹음(2021) 모루 타격·제련·심리스 화로 루프 |
| **2D UI (메인)** | Kodiak Graphics `Cleric RPG GUI` | $8.00 | $8.00 | 25개 PSD + 철제/황동 모달 + 붉은 밀랍 도장 양피지 + 슬롯/바/구분선 |
| **2D UI (먹선/양피지 보완)** | Rexard `Fantasy GUI` | $6.00 | $6.00 | 2017년 프리-AI 굵은 윤곽선 양피지 카드·3x4 음각 슬롯 PSD |
| **2D VFX (올인원)** | SEAMPROOF `Toon VFX Suite` 4팩 *(Combat + Magic + Explosions + Platformer)* | $7.96 | $15.96 *(3팩 시 $11.97)* | 굵은 먹선 1024px PNG 시퀀스, 5/5 전 영역 완비 (+ AD_FX 무료 샘플러 3종 $0) |
| **총예산 합계** | | **$44.96** | **$52.96** *(3팩 시 **$48.97**)* | **세일가 $44.96 / 정가 시 Platformer 1팩 제외로 $48.97 ($50 이하 유지)** |

---

### 추천안 2: 스팀 상용 추천 조합 (통일감·퀄리티 최우선, 총 **$100 ~ $150 선**)
단일 스튜디오 오디오 톤 통일 + 실제 대장간 녹음 + AAA 포탈 아케인 사운드 + **굵은 검은 먹선 코믹 UI(PSD 원본)** + **먹선/코믹 하프톤 전투 VFX**로 스팀 패키지 완성도를 끌어올리는 구성입니다.

| 영역 | 선택 상품 | 현재 세일가 (USD) | 비고 / 정가 시 대체안 | 역할 |
|---|---|---:|---|---|
| **SFX (메인 통일)** | Ovani Sound `Fearless Fantasy Bundle` *(SFX 11팩+BGM 9팩)* | $34.99 | *세일 종료 시:* GDM `MagicSoundEffects Medieval Fantasy Bundle` (**$99.00**)로 대체 | UI·근접 검격·원소 마법 단일 스튜디오 톤 통일 (+ BGM 9팩 보너스) |
| **SFX (대장간 전용)** | Rnaw Sala `Blacksmith Sounds Pack` | $18.00 | 정가 동일 ($18.00) | Zoom H6 실녹음 모루 타격·제련·화로 루프 |
| **SFX (포탈 클라이맥스)** | Shapeforms `Arcane Activations` | $29.99 | *MagicSoundEffects 선택 시 생략 가능* | 24/96 AAA 아케인 포탈 공명·룬·UI 275종 (+ Sonniss GDC 무료 보완) |
| **2D UI (메인 먹선)** | BluBluGames `Dark Fantasy GUI + Icons Bundle` *(PSD+AI 포함)* | $30.00 | *예산 조정 시* 단품 PNG ($15.00) | 굵은 검은 먹선 + 어두운 철제/버건디 코믹 화풍 일치도 최상 + 리컬러 프레임 |
| **2D UI (양피지·밀랍)** | Kodiak Graphics `Cleric RPG GUI` *(25 PSD)* | $8.00 | 정가 동일 ($8.00) | 붉은 밀랍 도장 낡은 양피지 계약서·수기·툴팁 + 10슬롯 빈틈 완벽 보강 |
| **2D VFX (메인 5/5)** | SEAMPROOF `Toon VFX Suite` 4팩 | $7.96 | 정가 $15.96 (핵심 3팩 $11.97) | 1024px 먹선 PNG 시퀀스 전 영역 베이스 |
| **2D VFX (패링·검격 특화)** | Taproot `Comic Halftone & Ink` + `Toon Hits & Impacts` ($2.99×2) + maomaoshuai `Sword Slash` ($5.00) | $10.98 | 정가 동일 ($10.98) | 전용 `Parry Flash`·드라이브러시 잉크 슬래시·24fps 핸드드로운 3연타 검격 |
| **총예산 합계** | | **$139.92** | *세일 종료 대체안:* Magic($99)+Blacksmith($18)+BluBlu 단품($15)+Cleric($8)+SEAMPROOF 3팩($11.97) = **$151.97** *(Rexard $6 교체 시 **$142.97**)* | **전 영역 크레딧 의무 없음 · 영구 상업 라이선스 · 100% 비AI** |

---

## 5. 구매 전 10분 직접 검수 체크리스트

아래 미리보기·무료 데모 링크만 순서대로 열어 **화풍 일치감**과 **귀로 듣는 톤 통일감**을 최종 확인하세요.

### A. 효과음 (SFX) 청음 검수 — 4분
- [ ] **Ovani Sound 미리듣기 (1분):** [Medieval Fantasy SFX](https://ovanisound.com/products/medieval-fantasy-sound-fx-pack?currency=USD) · [Fantasy UI SFX](https://ovanisound.com/products/fantasy-ui-sound-fx-pack?currency=USD) · [Weaponry: Melee](https://ovanisound.com/products/weaponry-melee-sound-fx-pack?currency=USD) · [Simple Magic Vol. 1](https://ovanisound.com/products/simple-magic-sound-fx-pack-vol-1?currency=USD) — UI 클릭이 지나치게 가볍지 않고 묵직한지, 번들 할인가($34.99)가 아직 유효한지 확인.
- [ ] **MagicSoundEffects 미리듣기 (1분):** [Medieval Fantasy SFX Bundle (GDM)](https://www.gamedevmarket.net/asset/medieval-fantasy-sfx-bundle) 페이지 내 SoundCloud 플레이리스트 — 암흑 마법·무기·UI 톤이 차분한 다크 판타지에 맞는지 비교.
- [ ] **대장간 모루/화로 청음 (1분):** [Blacksmith Sounds Pack (GDM)](https://www.gamedevmarket.net/asset/blacksmith-sounds-pack) 내 YouTube/SoundCloud 데모 + [Case Portman HTML5 플레이어](https://caseportman.itch.io/forge-fantasy-weapon-sfx) — 용광로 타격음(약/중/강)과 화로 루프 질감 확인.
- [ ] **포탈 아케인 & 가성비 무료 청음 (1분):** [Shapeforms Arcane Activations](https://shapeforms.itch.io/arcane-activations) & [Free SFX](https://shapeforms.itch.io/shapeforms-audio-free-sfx) SoundCloud 플레이어 · [TomMusic Free Fantasy 200](https://tommusic.itch.io/free-fantasy-200-sfx-pack) YouTube 미리듣기 · [Sonniss GDC 2026 트랙리스트](https://gdc.sonniss.com/).

### B. 2D 다크 판타지 UI 시각 검수 — 3분
- [ ] **BluBluGames 갤러리 24장 확인 (1분):** [Dark Fantasy GUI + Icons Bundle](https://www.gamedevmarket.net/asset/dark-fantasy-gui-icons-bundle-psd-gui-files-ai-icons-files) — `title.png`와 나란히 두고 먹선 굵기·철제/버건디 톤 확인, 4상태 버튼(`hover`/`pressed`/`disabled`)과 `divider` 포함 여부 육안 확인.
- [ ] **Kodiak Graphics & Rexard 양피지 확인 (1분):** [Cleric RPG GUI](https://kodiakgraphics.itch.io/cleric) (붉은 밀랍 도장 양피지·모달·슬롯) & [Rexard Fantasy GUI](https://www.gamedevmarket.net/asset/fantasy-gui-8738) (2017년 먹선 양피지·3x4 음각 슬롯) 스크린샷 비교.
- [ ] **Ultra-Knight SVG 대안 확인 (1분):** [DARK FANTASY RPG UI – PRIMORDIAL](https://www.gamedevmarket.net/asset/dark-fantasy-rpg-ui-primordial) — BluBluGames보다 더 거친 디아블로 풍 석재/철제+양피지를 선호할 경우 갤러리에서 4상태 버튼·바 확인.

### C. 2D 전투 VFX GIF & 무료 샘플 검수 — 3분
- [ ] **SEAMPROOF 무료 샘플 다운로드 테스트 (1.5분):** [Toon Combat VFX](https://seamproof.itch.io/toon-combat-vfx) · [Toon Magic & Elemental VFX](https://seamproof.itch.io/toon-magic-elemental-vfx) · [Toon Explosions, Fire & Smoke](https://seamproof.itch.io/toon-explosions-fire-smoke-vfx) — 각 페이지의 **무료 샘플 PNG**를 내려받아 먹선 굵기·검격/패링/포탈 마법 느낌을 `title.png`·밤 레인 아트와 비교.
- [ ] **Taproot 패링/코믹 잉크 & 검격 보강 확인 (1분):** [Toon Hits & Impacts (Parry Flash)](https://taproot-solutions-llc.itch.io/toon-hits-impacts-vfx-vol1) · [Comic Halftone & Ink](https://taproot-solutions-llc.itch.io/comic-halftone-ink-vfx-vol1) · [maomaoshuai 2D Handdrawn Sword Slash](https://www.gamedevmarket.net/asset/2d-handdrawn-sword-slash-effects-pack-5-sets-png-sequences) GIF/시트 확인.
- [ ] **AD_FX 무료 샘플러 & 라이선스 파일 확인 (0.5분):** [AD_FX Free Sampler](https://ad-fx.itch.io/free) — 브러시 마법 스타일이 필요할 경우 ZIP 안의 라이선스 파일(크레딧 여부)만 확인.

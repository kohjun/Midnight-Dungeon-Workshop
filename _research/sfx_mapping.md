# 상용 효과음 1차 매칭표 (`assets/sfx_custom/`)

## 2026-12-04 — 인트로 · 엔딩 시네마틱 소리 (ElevenLabs)

three.js 로 구운 인트로 · 엔딩 영상(`assets/video/`, `data/cinematics.lua`)은 소리가 없다 — 게임이 큐 시각에 효과음을 틀고
장면마다 배경음 · 앰비언스를 바꾼다(`data/audio.lua` 의 scenes `intro_calm` · `intro_storm` · `intro_cold` · `intro_rise` · `ending_bright` · `ending_dark`).
원본은 모두 `_raw_packs/music/elevenlabs/` · `_raw_packs/sfx/elevenlabs/<이름>__<생성 id>.mp3` (2 테이크씩).

- **배경음 5곡** — Music v2.5, 60초 · instrumental. `python tools/process_eleven_music.py <이름> <테이크…> --ref assets/bgm/day_bgm.wav
  --out assets/bgm/<이름>.ogg [--min-loop 24]` (기본 `day_bgm.wav` 와 같은 RMS):
  `intro_calm_bgm` = `01yWhw` 3.44~56.60초(유사도 0.96) · `intro_storm_bgm` = `lG0eTF` 1.50~53.87초(0.80) ·
  `intro_rise_bgm` = `1SPvZz` 4.16~36.16초(0.77 — 쌓아 올리는 곡이라 48초 루프는 0.51, `--min-loop 24`) ·
  `ending_bright_bgm` = `1wGY1p` 3.60~56.93초(0.97) · `ending_dark_bgm` = `bm6cPM` 1.50~31.53초(0.78, `--min-loop 24`).
- **앰비언스 3종** — Sound Effects v3, 20초 · Loop On. `--whole` 로 통째로(끝 → 처음 이음 점수가 높은 테이크) 크기만 맞춘다:
  `rain_ambience` = `ajKMiF` (기준 `title_ambience.wav`) · `hearth_ambience` = `5CoAqY` (기준 `day_ambience.wav` — 장작 튀는 소리가
  바닥보다 40 dB 커서 `--limit` 룩어헤드 리미터로 튀는 소리만 누른다) · `wind_ambience` = `GneETw` (기준 `night_ambience.wav`).
- **단발 4종** — Sound Effects v3, `tools/process_eleven_sfx.py _raw_packs/sfx/elevenlabs/manifest_intro.tsv` (기준 소리 = `REFERENCE`):
  `portal_open` = `6Wstp7` (기준 `aegis_break`, 차오르는 쪽) · `barrier_rise` = `87SQwn` (`forge_charge`) ·
  `parchment_unroll` = `uelMeL` (`iris_brass`) · `quill_scratch` = `0WeqWB` (`sign_creak`). 2위 테이크는 `--tune` [D] 시안.

## 2026-12-03 — 되돌린 소리 · 몬스터 처치음 · 피격음 각 21종 · 밤 배경음

- **기본 합성음으로 되돌림 (사람이 들어 보고):** `coin_tally`(새벽 정산 골드 카운트업) · `shop_door_bell`(손님 입장 종) · `coin_buy`(매입) ·
  `scrub`(브러시 루프) · `uv_defect_reveal`(위조 · 결함 적발) · `uv_hum`(UV 스캐너 루프) · `seal_stamp`(계약서 밀랍 인장) —
  `assets/sfx_custom/` 의 ogg 를 지웠고,
  `tools/process_eleven_sfx.py` 의 `KEEP_BUILTIN` 이 다시 깔지 않는다 (단발 5종의 ElevenLabs 테이크는 `--tune` [C]~[F] 시안으로 남는다).
- **몬스터 처치음 21종** (`kill_<몬스터 id>` — `combat:monster_killed` → `systems/AudioEvents.kill_sound`, 기본 파일 없음):
  웨이브 9종은 0.3~0.45초, 중간 보스 4종 0.7~0.8초, 대보스 4종 · 분기 군주 4종 1.1~1.3초. 크기 기준 = 짧은 것은 `monster_hit`,
  우두머리는 `forge_shatter` (`REFERENCE`). 한꺼번에 많이 쓰러지면 0.25초에 4번까지만(`data/audio.lua` 의 `kill_sounds`), 우두머리는 늘.
  원본 `_raw_packs/sfx/elevenlabs/manifest_kill.tsv` (84 테이크) — 재현 `python tools/process_eleven_sfx.py _raw_packs/sfx/elevenlabs/manifest_kill.tsv`
  (설정은 위와 같다 — prompt_influence 0.55, 테이크 4개, 약 277 크레딧).
- **몬스터 피격음 21종** (`hit_<몬스터 id>` — `combat:damage_dealt` → `systems/AudioEvents.hit_sound`, 파일이 없으면 예전 공용
  `monster_hit`): 몬스터의 재질에 맞춘 프롬프트(슬라임 = 끈적한 철퍽 · 방패병 = 쇠방패 쨍 · 해골 = 뼈 딱 · 흑요석 공성병 = 돌 깨짐 ·
  용광로 거인 = 달군 쇠 + 김 …), 웨이브 0.15~0.2초 · 중간 보스 0.22초 · 대보스 · 분기 군주 0.28초. 쉴 새 없이 울리니 `from_main_hit` 이
  가장 큰 타격(10 ms 에너지가 최대의 −6 dB 를 처음 넘는 곳) 20 ms 앞에서 자른다(타격이 소리 가운데 있는 테이크가 많았다).
  크기 기준 `monster_hit`. 한꺼번에 0.1초에 2번까지(`hit_sounds` — 예전 공용 피격음의 간격 0.05초와 같다, 우두머리는 소리마다의 간격만).
  원본 `manifest_hit.tsv` (84 테이크 · 약 140~168 크레딧) — 재현 `python tools/process_eleven_sfx.py _raw_packs/sfx/elevenlabs/manifest_hit.tsv`.
- **밤 배경음 `night_bgm`** — ElevenLabs Music v2.5 (`eleven_music_v2_5`, 75초 · instrumental, 3 테이크 · 약 3,375 크레딧),
  플로우의 `night_bgm` 노드. 원본 `_raw_packs/music/elevenlabs/night_bgm_<테이크>.mp3`. `python tools/process_eleven_music.py night_bgm
  _raw_packs/music/elevenlabs/night_bgm_*.mp3` 가 테이크마다 이음매를 찾는다 — 설치 = `8AdcmH` 3.82~71.83초 = 68.01초(120 BPM 34마디),
  이음매 앞뒤 특징 유사도 0.60(무작위 지점 0.00 ± 0.14 · 반 박자 어긋나면 0.26), 0.4초 크로스페이드, 기본 `night_bgm.wav` 와 같은 RMS
  (−23.2 dBFS · 피크 −8.5 dBFS), 44.1 kHz 스테레오 Vorbis q5 1.3 MB. `X1fEdy` 는 끝 4초가 페이드아웃, `vrQ9q2` 는 이음매 유사도 0.34 —
  바꾸려면 `--pick vrQ9q2`.

| 슬롯 | 프롬프트 (duration_seconds) | 설치한 테이크 | 길이 |
|---|---|---|---:|
| `kill_slime` | Short wet gelatinous splat as a small slime bursts, quick gooey squelch, dry close-mic (0.5) | `BvYUKk…` | 0.29s |
| `kill_goblin` | Short high-pitched goblin death squeal cut off by a small body thud, quick and dry (0.5) | `SbYjpF…` | 0.35s |
| `kill_ogre` | Short deep ogre death grunt with a heavy body thud on stone, quick, dry (0.6) | `VgC1QS…` | 0.45s |
| `kill_shield_bearer` | Short clang of a heavy iron shield dropping onto stone with a brief armor rattle (0.6) | `CDByNG…` | 0.45s |
| `kill_shadow_assassin` | Short dark whispery hiss as a shadow creature dissolves into smoke, quick airy whoosh (0.5) | `0u5b7S…` | 0.35s |
| `kill_skeleton` | Short dry clatter of a skeleton's bones collapsing onto stone, quick (0.5) | `urdzJM…` | 0.40s |
| `kill_mid_rusher` | Short demonic hound yelp ending in a crackling magical fizz, quick (0.5) | `oPEbaa…` | 0.40s |
| `kill_mid_tank` | Short heavy crack of obsidian rock armor shattering into chunks, deep and dry (0.6) | `8z434O…` | 0.45s |
| `kill_mid_artillery` | Short arcane energy implosion with a glassy crack and fizzle, quick magical pop (0.5) | `2jfJY9…` | 0.40s |
| `kill_mid_vanguard` | Armored warrior collapsing, steel plates crashing onto stone with a final low groan (1.0) | `vLJQfU…` | 0.68s |
| `kill_mid_raider` | Goblin chieftain death screech followed by a handful of coins spilling onto stone (1.0) | `CDDm8N…` | 0.80s |
| `kill_mid_hexer` | Plague shaman death, a guttural wheeze with a bubbling toxic hiss and rattling bone charms (1.0) | `6GZBVb…` | 0.80s |
| `kill_mid_stalker` | Shadow stalker vanishing, a sharp reversed whoosh and ghostly rasp sucked into a magical rift (1.0) | `puZwTr…` | 0.77s |
| `kill_gatekeeper_golem` | Stone golem crumbling apart, deep rock cracks and boulders collapsing with a low rumble (1.5) | `4WtKBO…` | 1.30s |
| `kill_greed_raider` | Greedy goblin boss death cry followed by a burst of gold coins scattering across stone (1.5) | `3vbD63…` | 1.30s |
| `kill_abyss_necromancer` | Necromancer death, a ghostly wail swallowed by a dark magical implosion and clattering bones (1.5) | `AQcSW4…` | 1.30s |
| `kill_rift_lord` | Dimensional rift lord defeated, a warping tear collapsing inward with a heavy sub-bass boom (1.5) | `1ud9Qi…` | 1.17s |
| `kill_thorn_queen` | Thorn queen death, thick vines snapping and dry wood splintering with a fading creature hiss (1.5) | `aRGRc6…` | 1.11s |
| `kill_forge_colossus` | Molten forge giant collapsing, hissing steam, cracking hot metal and a heavy iron crash (1.5) | `FOsr26…` | 1.30s |
| `kill_harvester` | Soul harvester death, many ghostly whispers rushing away and a scythe clanging onto stone (1.5) | `Ae4rAN…` | 1.30s |
| `kill_abyss_king` | Abyss king defeated, a deep demonic roar cut short by a massive dark energy implosion and rumble (1.5) | `JfwrB7…` | 1.30s |

| 피격음 슬롯 | 프롬프트 (duration_seconds) | 설치한 테이크 | 길이 |
|---|---|---|---:|
| `hit_slime` | Single short wet squishy slap on a jelly blob, tiny gooey plop, dry close-mic (0.5) | `W5pjVs…` | 0.15s |
| `hit_goblin` | Single short thwack on a small leathery creature with a tiny grunt, quick, dry close-mic (0.5) | `DHtjXP…` | 0.20s |
| `hit_ogre` | Single short heavy meaty punch on a huge thick-skinned body, deep fleshy thud, dry close-mic (0.5) | `15xGJh…` | 0.20s |
| `hit_shield_bearer` | Single short sword strike on a heavy iron shield, sharp metallic clank, dry close-mic (0.5) | `4biri3…` | 0.20s |
| `hit_shadow_assassin` | Single short muffled hit on dark cloth with a faint shadowy whoosh, quick, dry close-mic (0.5) | `8WFzcu…` | 0.18s |
| `hit_skeleton` | Single short hollow bone clack, a strike on a dry skeleton, quick, dry close-mic (0.5) | `428JS8…` | 0.15s |
| `hit_mid_rusher` | Single short hit on a demonic hound's hide with a tiny crackle of magic, quick, dry close-mic (0.5) | `1EkG0Q…` | 0.18s |
| `hit_mid_tank` | Single short strike chipping hard obsidian rock armor, glassy stone crack, dry close-mic (0.5) | `8iaWC3…` | 0.20s |
| `hit_mid_artillery` | Single short hit on a crackling arcane ward, quick magical zap, dry close-mic (0.5) | `NI9pXQ…` | 0.18s |
| `hit_mid_vanguard` | Single short blow on thick steel plate armor, heavy dull clang, dry close-mic (0.5) | `yoDthW…` | 0.22s |
| `hit_mid_raider` | Single short punch on leather armor with a small jingle of coins, quick, dry close-mic (0.5) | `WesEPp…` | 0.22s |
| `hit_mid_hexer` | Single short hit on a robed shaman, rattling bone charms and a wet toxic hiss, quick, dry (0.5) | `GkVEkN…` | 0.22s |
| `hit_mid_stalker` | Single short slash through a shadow creature, airy ghostly whoosh impact, quick, dry (0.5) | `EDu8YP…` | 0.22s |
| `hit_gatekeeper_golem` | Single short heavy strike on a stone golem, solid rock knock with a few falling pebbles, dry (0.5) | `BDJwPI…` | 0.28s |
| `hit_greed_raider` | Single short heavy thump on a fat creature carrying a sack of gold coins that rattle, dry (0.5) | `MxnMut…` | 0.24s |
| `hit_abyss_necromancer` | Single short hit on a dark magic barrier, hollow bone knock with a brief ghostly hum, dry (0.5) | `N9nKeW…` | 0.28s |
| `hit_rift_lord` | Single short strike on a dimensional rift creature, warped distorted thump with a glassy shimmer (0.5) | `CMNmFO…` | 0.28s |
| `hit_thorn_queen` | Single short strike on thick thorny vines and bark, woody crack, dry close-mic (0.5) | `cNM8eh…` | 0.27s |
| `hit_forge_colossus` | Single short strike on hot molten iron armor, ringing clang with a quick steam hiss (0.5) | `NXzISs…` | 0.28s |
| `hit_harvester` | Single short hit on a ghostly reaper, hollow bone knock with a brief whispering echo (0.5) | `9WVkyi…` | 0.30s |
| `hit_abyss_king` | Single short heavy blow on dark abyssal armor, deep metallic thud with a low demonic rumble (0.5) | `8Q74Pf…` | 0.28s |

## ElevenLabs 효과음 39종 (2026-12-02 — 아래 1차 매칭표보다 우선, 그중 7종은 위에서 되돌렸다)

- **생성:** ElevenLabs Sound Effects v3 (`eleven_text_to_sound_v3`, prompt_influence 0.55, 루프 2종은 `loop`), 소리마다 3~4 테이크.
  ElevenLabs 플로우 `sH6ASdJuOgcSmx4nMgrf` 에 소리 이름을 라벨로 단 노드 39개가 남아 있어 같은 설정으로 다시 돌릴 수 있다.
- **원본:** 받은 mp3 테이크와 목록은 `_raw_packs/sfx/elevenlabs/` (`manifest.tsv` — git · 빌드 제외). 지금 설치본 재현 =
  `python tools/process_eleven_sfx.py _raw_packs/sfx/elevenlabs/manifest.tsv --pick seal_stamp=iSko0p`
- **가공:** `python tools/process_eleven_sfx.py <manifest.tsv> [--pick 이름=테이크ID] [--sheet <폴더>]` — 앞 무음 −40 dB · 꼬리 −50 dB
  트리밍, 소리별 최대 길이 + 페이드, 대체하는 기본 소리(`assets/sfx/<이름>.wav`)와 같은 순간 라우드니스(가장 큰 100 ms 의 RMS)로
  맞춤(피크 −1 dBFS, 넘치면 룩어헤드 리미터로 최대 6 dB), 루프는 50 ms 이음매 크로스페이드, 44.1 kHz OGG Vorbis q5.
  테이크 순위 = 휴리스틱(어택 · 타격 수 · 잘린 꼬리 · 클리핑 · 리미터로도 모자란 크기) → 1위가 `assets/sfx_custom/<이름>.ogg`,
  1~4위가 `tools/sfx_drafts/c~f/<이름>.wav` (`--tune` 효과음 탭 [C]~[F], 무음 테이크는 뺀다).
- **사람이 고친 선택:** `seal_stamp` = 4위였던 `iSko0p`(짧고 깨끗한 쿵 — 나머지는 긴 잡음 꼬리), `supply_low` 는 첫 프롬프트가
  길게 한 번 울리는 종이라 프롬프트를 바꿔 다시 만들었다, `ui_click` 은 버튼마다 울려 0.15초로 자른다.
- **크기 메모:** 뾰족한 자연음이라 리미터로도 원래 크기에 못 미친 소리 — `forge_fail` −7 dB · `coin_buy` −5 dB · `forge_crack` −4 dB
  (나머지는 ±3 dB 안). 들어 보고 작으면 `--tune` 효과음 탭의 볼륨으로 올린다.

| 슬롯 | 프롬프트 (duration_seconds) | 설치한 테이크 | 길이 |
|---|---|---|---:|
| `ui_click` | Single short crisp click of a small brass button on an iron panel, dry, close-mic (0.5) | `Q7t5NY…` | 0.15s |
| `flaw_found` | Small brass click followed by a soft clear glass chime, short appraisal ping (0.8) | `TsdkEt…` | 0.80s |
| `coin_buy` | Small handful of gold coins dropped onto a wooden counter, short bright jingle (0.7) | `fUGukZ…` | 0.59s |
| `forge_charge` | Rising magical energy charge-up hum with crackling embers, building tension (1.0) | `URRBuH…` | 0.86s |
| `forge_success` | Bright ringing anvil hit followed by a short triumphant magical chime, success sting (1.2) | `AeBTuU…` | 1.01s |
| `forge_fail` | Dull failed hammer strike on metal, low clank with a descending fizzle of dying sparks (1.0) | `U1Cv9Q…` | 1.00s |
| `forge_heat` | Short whoosh of forge bellows flaring the fire, roaring flame burst (0.6) | `196iga…` | 0.60s |
| `forge_overclock_ok` | Massive anvil strike with a long bright magical golden ringing shimmer (1.8) | `93UFZW…` | 1.28s |
| `forge_shatter` | Metal blade shattering into pieces, harsh crack and scattering metal shards (1.4) | `7xJloN…` | 1.21s |
| `forge_strike` | Heavy blacksmith hammer striking a hot iron anvil, single sharp metallic clang with a short ring, close-mic (0.8) | `WidakB…` | 0.50s |
| `forge_breakthrough` | Powerful magical breakthrough, deep impact boom swelling into a bright ascending shimmer (2.0) | `1cQDVw…` | 1.41s |
| `forge_crack` | Sharp crack of cooling iron splitting, brittle metallic snap (0.6) | `bwTTdQ…` | 0.18s |
| `resonance_burst` | Huge arcane energy burst, deep whoomp with shimmering crystalline resonance swelling outward (1.8) | `3ggENM…` | 1.52s |
| `uv_defect_reveal` | Ominous magical reveal sting, dissonant glassy zap with a low hiss (0.7) | `317dm4…` | 0.68s |
| `coin_tally` | Quick series of small gold coins clinking as they are counted and stacked on wood (1.0) | `2wk0ki…` | 0.83s |
| `shop_door_bell` | Small brass bell above a shop door jingling as the door opens (1.4) | `0Ske2K…` | 1.35s |
| `guest_footsteps_out` | Leather boots walking away on old wooden floorboards, four footsteps fading out (1.6) | `1yXnIb…` | 1.47s |
| `supply_low` | Two short dull metallic warning beeps in quick succession, low pitch, muted alarm (0.8) | `FyCLwi…` | 0.51s |
| `forge_dud` | Dull heavy thud of metal hitting metal, muted clunk with no ring (0.5) | `mmzCfR…` | 0.48s |
| `midboss_horn` | Deep ominous war horn blast echoing in the distance (2.0) | `DWqeWo…` | 1.89s |
| `overclock_on` | Heavy iron lever pulled down with a clunk, then a surging electric hum (1.0) | `8oCTpP…` | 0.84s |
| `intro_thunder` | Close thunder crack with a deep rolling rumble, violent magical storm (3.0) | `xgJBgA…` | 2.70s |
| `seal_stamp` | Wax seal stamp pressed firmly onto thick parchment on a wooden desk, soft solid thump (0.6) | `iSko0p…` | 0.60s |
| `iris_brass` | Brass mechanical iris shutter closing, quick metallic ratcheting slide (0.8) | `19SSEk…` | 0.50s |
| `shutter_slam` | Heavy wooden shop shutter with iron bands slamming down shut, loud bang with a short rattle (1.3) | `K7isuZ…` | 1.08s |
| `bolt_unlock` | Heavy iron door bolt sliding open with a solid clunk (0.9) | `OEvO9p…` | 0.72s |
| `title_thunder` | Distant thunder rumbling across the sky at night, long low roll (3.5) | `87LM7d…` | 3.43s |
| `sign_creak` | Old wooden hanging sign creaking once on rusty iron chains (0.6) | `0JxKRQ…` | 0.60s |
| `seal_clue_found` | Delicate silver bell chime with a faint magical shimmer, discovery (1.3) | `I4zwGK…` | 1.16s |
| `master_toll` | Single deep cathedral bell toll, ominous, long resonant decay (3.0) | `HgSfKb…` | 2.57s |
| `aegis_break` | Magical barrier shattering like a giant pane of glass, powerful crystalline explosion (1.2) | `1J5mkt…` | 1.00s |
| `chain_burst` | Punchy explosive burst of gold coins scattering with bright jingling sparkle (1.0) | `llRLiu…` | 1.00s |
| `absorb_pull` | Magical suction whoosh, swirling energy being pulled inward, rising (0.8) | `3qdnrY…` | 0.48s |
| `absorb_land` | Soft magical metallic thump as energy is absorbed into a blade, short shimmering ring (0.5) | `6ZqUiL…` | 0.48s |
| `grade_reveal_rare` | Bright magical two-note chime rising upward, clear and sparkly (1.0) | `3REbQd…` | 0.91s |
| `grade_reveal_unique` | Magical ascending harp arpeggio with sparkling chimes, treasure reveal (1.5) | `22GKrF…` | 1.34s |
| `grade_reveal_legendary` | Legendary treasure reveal, deep low impact swelling into a golden shimmering choir chord (2.5) | `5ojOMb…` | 2.11s |
| `uv_hum` | Steady low magical electric hum of a glowing lens, continuous, smooth (3.0, loop) | `EVfvnw…` | 2.95s |
| `scrub` | Stiff bristle brush scrubbing wet metal, continuous rhythmic back and forth scrubbing (3.0, loop) | `AHhB0t…` | 2.95s |

- **변환 규격:** `44.1kHz`, `OGG Vorbis (q=5)`, 앞뒤 무음 트리밍(`-45 dB`), 카테고리별 피크 정규화(전투/망치/패링/팡파르 `-1.0 dB`, 동전/종/환경 `-2.0 ~ -3.5 dB`, UI 클릭 `-4.5 dB`, 미세 탭/루프 `-5.5 ~ -7.0 dB`)
- **교체 방법:** `love . --tune` → `F9` → `[효과음]` 탭에서 청음 후, 변경하고 싶은 슬롯은 아래 대체 후보 1·2 원본 파일로 변환해 `assets/sfx_custom/<슬롯>.ogg`에 덮어쓰고 `[오디오 파일 다시 읽기]`를 누르면 즉시 반영됩니다.
- **기존 더빙(`assets/voices/`) 대체:** 권리 관계가 불명확한 `edge-tts` 더빙 참조를 제거하고 `guest_greet_1`, `guest_greet_2`, `guest_caught` 3종 CC0 반응 효과음으로 대체했습니다.
- **배경음(BGM) 유지:** `day_bgm`, `day_ambience`, `night_bgm`, `workshop_ambient`, `title_ambience` 5종은 원곡 루프를 유지합니다.
- **패치 D-1 추가 슬롯 (팩 원본만 있는 소리 — `data/audio.lua` 의 `file` 이 `assets/sfx_custom/` 를 가리킨다, 기본 `assets/sfx/` 파일 · 시안 없음):**
  밤 진열 무기 종류별 발사음 6종(`shoot_blade` · `shoot_thrust` · `shoot_bow` · `shoot_gun` · `shoot_spell` · `shoot_blunt` — 무기 모양 → 종류 매핑은
  `data/audio.lua` 의 `weapon_sounds`, 파일이 없으면 `shoot_bullet` / `shoot_laser`)와 [바로 매입] 다중 결함 공개음 `blind_buy_multi_defect`
  (숨은 문제 2개 이상 — `blind_reveal`, 없으면 `uv_defect_reveal`). 변환 도구: ffmpeg(libvorbis) 디코드/인코드 + numpy 가공 —
  위 규격에 더해 **레이어 믹스**(아래 `+` 로 이은 원본을 각자 피크 정규화 → 표기한 dB · 지연으로 합침), **테이프 피치**(`x0.72` = 재생 속도 ·
  음높이를 함께 낮춤), **최대 길이 + 페이드아웃**, **RMS 상한(라우드니스)**: 발사음 -17 dB · 다중 결함음 -16 dB 를 넘으면 그만큼 낮춘다
  (`shoot_gun` · `shoot_blunt` 가 상한에 걸렸다).

| 슬롯명 | 분류 | 용도 | 목표 피크 | 길이 | 1순위 적용 원본 (`_raw_packs/sfx/`) | 대체 후보 1 | 대체 후보 2 |
|---|---|---|---:|---:|---|---|---|
| `forge_strike` | 대장간/용광로 (`hammer`) | 모루 쇠망치 강타 | -1.0 dB | 0.29s | `shapeforms/Shapeforms Audio Free Sound Effects/Hit and Punch Preview/AUDIO/HIT_METAL_WRENCH_HEAVIEST_02.wav` | `kenney_impact/Audio/impactMetal_heavy_001.ogg` | `kenney_impact/Audio/impactMining_000.ogg` |
| `forge_charge` | 대장간/용광로 (`hammer`) | 용광로 강화 모으기 | -2.0 dB | 3.04s | `leohpaz/8_Atk_Magic_SFX/45_Charge_05.wav` | `shapeforms/Shapeforms Audio Free Sound Effects/Arcane Activations Preview/AUDIO/Glyph Activation Warm Aura.wav` | `shapeforms/Shapeforms Audio Free Sound Effects/Sci Fi Warp Speed Preview/Empty Void Suction Riser_02.wav` |
| `forge_heat` | 대장간/용광로 (`hammer`) | 오버클럭 가열 상승 | -1.5 dB | 8.51s | `shapeforms/Shapeforms Audio Free Sound Effects/Arcane Activations Preview/AUDIO/Glyph Activation Warm Aura.wav` | `leohpaz/8_Atk_Magic_SFX/45_Charge_05.wav` | `shapeforms/Shapeforms Audio Free Sound Effects/Sci Fi Spacecraft Preview/Thruster Ignite Oneshot_02.wav` |
| `forge_success` | 대장간/용광로 (`fanfare`) | 강화 성공 / 도전과제 | -1.0 dB | 2.67s | `shapeforms/Shapeforms Audio Free Sound Effects/Arcane Activations Preview/AUDIO/Glyph Activation Light 01.wav` | `leohpaz/8_Buffs_Heals_SFX/16_Atk_buff_04.wav` | `kenney_interface/Audio/confirmation_002.ogg` |
| `forge_overclock_ok` | 대장간/용광로 (`fanfare`) | 연마석 대성공 / 봉인진 완성 | -1.0 dB | 1.96s | `shapeforms/Shapeforms Audio Free Sound Effects/Arcane Activations Preview/AUDIO/Arcane Beacon.wav` | `leohpaz/8_Buffs_Heals_SFX/30_Revive_03.wav` | `shapeforms/Shapeforms Audio Free Sound Effects/Arcane Activations Preview/AUDIO/Activate Plinth 03.wav` |
| `forge_breakthrough` | 대장간/용광로 (`fanfare`) | +5/+8/+10 돌파 각성 | -1.0 dB | 2.89s | `shapeforms/Shapeforms Audio Free Sound Effects/Arcane Activations Preview/AUDIO/Activate Glyph Forcefield.wav` | `shapeforms/Shapeforms Audio Free Sound Effects/Arcane Activations Preview/AUDIO/Arcane Beacon.wav` | `leohpaz/8_Buffs_Heals_SFX/30_Revive_03.wav` |
| `forge_fail` | 대장간/용광로 (`impact`) | 강화 실패 / 장비 완전 마모 | -1.5 dB | 0.13s | `kenney_impact/Audio/impactMetal_heavy_004.ogg` | `leohpaz/8_Buffs_Heals_SFX/21_Debuff_01.wav` | `kenney_impact/Audio/impactPlate_heavy_002.ogg` |
| `forge_dud` | 대장간/용광로 (`impact`) | 강화 유지·하락 / 배치 거절 / 피격 | -2.0 dB | 0.13s | `kenney_impact/Audio/impactTin_medium_002.ogg` | `kenney_impact/Audio/impactMetal_medium_003.ogg` | `leohpaz/10_UI_Menu_SFX/033_Denied_03.wav` |
| `forge_crack` | 대장간/용광로 (`impact`) | 강화 실패 균열음 | -1.5 dB | 0.34s | `kenney_impact/Audio/impactGlass_medium_002.ogg` | `kenney_impact/Audio/impactMining_002.ogg` | `kenney_impact/Audio/impactGlass_light_003.ogg` |
| `forge_shatter` | 대장간/용광로 (`impact`) | 유물 파괴 / 결투 패배 | -1.0 dB | 0.31s | `kenney_impact/Audio/impactGlass_heavy_001.ogg` | `shapeforms/Shapeforms Audio Free Sound Effects/Sci Fi Weapons Cyberpunk Arsenal Preview/AUDIO/EXPLDsgn_Explosion Impact_14.wav` | `kenney_impact/Audio/impactGlass_heavy_003.ogg` |
| `ui_click` | 상점/감정/UI (`ui`) | 철제·목재 버튼 클릭 | -4.5 dB | 0.34s | `kenney_rpg/Audio/metalClick.ogg` | `kenney_interface/Audio/click_003.ogg` | `kenney_interface/Audio/switch_004.ogg` |
| `cursor_tap` | 상점/감정/UI (`hammer`) | 망치 커서 빈 곳 클릭 / 구르기 | -6.0 dB | 0.11s | `kenney_impact/Audio/impactWood_light_002.ogg` | `kenney_interface/Audio/tick_002.ogg` | `kenney_impact/Audio/impactMetal_light_001.ogg` |
| `flaw_found` | 상점/감정/UI (`ui`) | 등급 판명 / 봉인 슬롯 점화 | -3.0 dB | 0.49s | `shapeforms/Shapeforms Audio Free Sound Effects/Arcane Activations Preview/AUDIO/UI Message Appear 01.wav` | `kenney_interface/Audio/confirmation_001.ogg` | `kenney_rpg/Audio/metalLatch.ogg` |
| `uv_defect_reveal` | 상점/감정/UI (`ui`) | UV 결함·위조 적발 | -2.0 dB | 4.77s | `shapeforms/Shapeforms Audio Free Sound Effects/Arcane Activations Preview/AUDIO/Arcane Symbol Activate 01.wav` | `kenney_interface/Audio/glitch_003.ogg` | `leohpaz/8_Buffs_Heals_SFX/21_Debuff_01.wav` |
| `blind_buy_multi_defect` | 상점/감정/UI (`bell`) | [바로 매입] 숨은 문제 2개 이상 공개 (위조품 · 결함 + 부풀린 등급) — 낮은 이중 조종 + 꺼져 가는 잡음 | -1.5 dB | 1.33s | `kenney_impact/Audio/impactBell_heavy_002.ogg` (x0.70) + `kenney_impact/Audio/impactBell_heavy_004.ogg` (x0.63, -3 dB, +0.24s) + `shapeforms/Shapeforms Audio Free Sound Effects/Glitch and Noise Preview/Future Hologram Turn Off_02.wav` (x0.75, -12 dB, LPF 2.2 kHz, +0.06s) + `shapeforms/Shapeforms Audio Free Sound Effects/Sci Fi Weapons Cyberpunk Arsenal Preview/AUDIO/EXPLDsgn_Explosion Impact_14.wav` (x0.8, -7 dB, LPF 900 Hz) | `shapeforms/Shapeforms Audio Free Sound Effects/Sci Fi Warp Speed Preview/Empty Void Suction Riser_02.wav` | `kenney_impact/Audio/impactBell_heavy_000.ogg` + `shapeforms/Shapeforms Audio Free Sound Effects/Glitch and Noise Preview/Electric Glitch_01.wav` |
| `coin_buy` | 상점/감정/UI (`coin`) | 매입·판매·상점·유지비 금화 | -2.5 dB | 0.70s | `kenney_rpg/Audio/handleCoins.ogg` | `kenney_rpg/Audio/handleCoins2.ogg` | `leohpaz/10_UI_Menu_SFX/079_Buy_sell_01.wav` |
| `coin_tally` | 상점/감정/UI (`coin`) | 새벽 정산 금화 집계 | -2.5 dB | 0.26s | `kenney_rpg/Audio/handleCoins2.ogg` | `kenney_rpg/Audio/handleCoins.ogg` | `leohpaz/10_UI_Menu_SFX/079_Buy_sell_01.wav` |
| `shop_door_bell` | 상점/감정/UI (`bell`) | 손님 입장 황동 문 종소리 | -2.5 dB | 1.34s | `kenney_impact/Audio/impactBell_heavy_001.ogg` | `kenney_impact/Audio/impactBell_heavy_003.ogg` | `kenney_interface/Audio/bong_001.ogg` |
| `guest_footsteps_out` | 상점/감정/UI (`world`) | 손님 퇴장 나무 바닥 발걸음 | -3.5 dB | 0.25s | `kenney_impact/Audio/footstep_wood_002.ogg` | `kenney_rpg/Audio/footstep04.ogg` | `kenney_rpg/Audio/doorClose_2.ogg` |
| `supply_low` | 상점/감정/UI (`ui`) | UV/정화수 부족 · 장비 마모 경고 | -3.5 dB | 0.11s | `kenney_interface/Audio/error_004.ogg` | `kenney_interface/Audio/error_002.ogg` | `leohpaz/10_UI_Menu_SFX/029_Decline_09.wav` |
| `seal_stamp` | 상점/감정/UI (`impact`) | 밀랍 도장 / 의뢰 수락·납품 / 수기 해금 | -2.0 dB | 0.23s | `kenney_rpg/Audio/bookClose.ogg` | `kenney_rpg/Audio/bookPlace2.ogg` | `kenney_impact/Audio/impactSoft_heavy_001.ogg` |
| `iris_brass` | 상점/감정/UI (`world`) | 황동 조리개 화면 전환 | -3.0 dB | 0.19s | `kenney_rpg/Audio/metalLatch.ogg` | `kenney_rpg/Audio/beltHandle1.ogg` | `shapeforms/Shapeforms Audio Free Sound Effects/Arcane Activations Preview/AUDIO/Rotate Stone 03.wav` |
| `shutter_slam` | 상점/감정/UI (`impact`) | 영업 마감 방범 셔터 닫힘 | -1.0 dB | 0.57s | `kenney_rpg/Audio/doorClose_4.ogg` | `kenney_impact/Audio/impactWood_heavy_002.ogg` | `kenney_impact/Audio/impactPlate_heavy_000.ogg` |
| `bolt_unlock` | 상점/감정/UI (`world`) | 새벽 빗장 풀림 | -2.5 dB | 0.89s | `kenney_rpg/Audio/doorOpen_1.ogg` | `kenney_rpg/Audio/metalLatch.ogg` | `kenney_rpg/Audio/doorOpen_2.ogg` |
| `title_thunder` | 상점/감정/UI (`world`) | 타이틀 밤하늘 천둥·번개 | -1.5 dB | 2.30s | `leohpaz/8_Atk_Magic_SFX/18_Thunder_02.wav` | `shapeforms/Shapeforms Audio Free Sound Effects/Sci Fi Weapons Cyberpunk Arsenal Preview/AUDIO/EXPLDsgn_Explosion Rumble Distorted_01.wav` | `shapeforms/Shapeforms Audio Free Sound Effects/Sci Fi Warp Speed Preview/Exit Wormhole Deceleration Boom_01.wav` |
| `intro_thunder` | 상점/감정/UI (`world`) | 인트로/포탈 간섭 천둥 | -1.5 dB | 2.25s | `shapeforms/Shapeforms Audio Free Sound Effects/Sci Fi Weapons Cyberpunk Arsenal Preview/AUDIO/EXPLDsgn_Explosion Rumble Distorted_01.wav` | `leohpaz/8_Atk_Magic_SFX/18_Thunder_02.wav` | `shapeforms/Shapeforms Audio Free Sound Effects/Sci Fi Warp Speed Preview/Exit Wormhole Deceleration Boom_01.wav` |
| `sign_creak` | 상점/감정/UI (`world`) | 타이틀 나무 간판 삐걱임 | -4.5 dB | 0.51s | `kenney_rpg/Audio/creak1.ogg` | `kenney_rpg/Audio/creak2.ogg` | `kenney_rpg/Audio/creak3.ogg` |
| `shoot_bullet` | 전투/보스전 (`impact`) | 진열장 투사체 발사 / 검기 | -3.5 dB | 0.09s | `shapeforms/Shapeforms Audio Free Sound Effects/Hack and Slash Melee Combat Preview/Whoosh Short Light 03.wav` | `shapeforms/Shapeforms Audio Free Sound Effects/Hack and Slash Melee Combat Preview/Dagger Slash 01.wav` | `leohpaz/12_Player_Movement_SFX/56_Attack_03.wav` |
| `shoot_laser` | 전투/보스전 (`impact`) | 번개/서리 광선 발사 | -3.5 dB | 1.60s | `shapeforms/Shapeforms Audio Free Sound Effects/Hack and Slash Melee Combat Preview/Blade Recall Magic 02.wav` | `leohpaz/8_Atk_Magic_SFX/18_Thunder_02.wav` | `leohpaz/8_Atk_Magic_SFX/13_Ice_explosion_01.wav` |
| `shoot_blade` | 전투/보스전 (`impact`) | 베기 무기 발사 (화염 검 · 저주 낫 — 모양 sword · scythe) | -3.5 dB | 0.28s | `shapeforms/Shapeforms Audio Free Sound Effects/Hack and Slash Melee Combat Preview/Blade Swing Noise Slice 02.wav` | `shapeforms/Shapeforms Audio Free Sound Effects/Hack and Slash Melee Combat Preview/Blade Slash Short 01.wav` | `leohpaz/10_Battle_SFX/22_Slash_04.wav` |
| `shoot_thrust` | 전투/보스전 (`impact`) | 찌르기 무기 발사 (저주받은 단검 — dagger) | -3.5 dB | 0.30s | `kenney_rpg/Audio/knifeSlice2.ogg` | `shapeforms/Shapeforms Audio Free Sound Effects/Hack and Slash Melee Combat Preview/Dagger Slash 01.wav` | `shapeforms/Shapeforms Audio Free Sound Effects/Hack and Slash Melee Combat Preview/Gore Splat Stab Poke 03.wav` |
| `shoot_bow` | 전투/보스전 (`impact`) | 석궁 시위 + 화살 (서리 석궁 — crossbow) | -3.5 dB | 0.36s | `kenney_interface/Audio/pluck_002.ogg` (x0.72) + `shapeforms/Shapeforms Audio Free Sound Effects/Hit and Punch Preview/AUDIO/WHOOSH_AIRY_FLUTTER_01.wav` (-3 dB, +0.025s) | `kenney_interface/Audio/pluck_001.ogg` + `shapeforms/Shapeforms Audio Free Sound Effects/Hack and Slash Melee Combat Preview/Whoosh Short Light 03.wav` | `shapeforms/Shapeforms Audio Free Sound Effects/Sci Fi Weapons Cyberpunk Arsenal Preview/AUDIO/BLLTBy_Bullet By Centred Fast_02.wav` |
| `shoot_gun` | 전투/보스전 (`impact`) | 화약 격발 (폭염 화승총 — musket) | -3.5 dB (RMS 상한) | 0.45s | `shapeforms/Shapeforms Audio Free Sound Effects/Sci Fi Weapons Cyberpunk Arsenal Preview/AUDIO/GUNPis_Pistol Fire Longer Tail_05.wav` (x0.9) | `shapeforms/Shapeforms Audio Free Sound Effects/Sci Fi Weapons Cyberpunk Arsenal Preview/AUDIO/GUNTech_Tormentor Shotgun Fire_05.wav` | `shapeforms/Shapeforms Audio Free Sound Effects/Sci Fi Weapons Cyberpunk Arsenal Preview/AUDIO/GUNSupr_Silenced Pistol Fire Short_01.wav` |
| `shoot_spell` | 전투/보스전 (`impact`) | 주문 시전 (번개 오브 · 폭풍 피뢰침 · 사령술사의 금서 — orb · rod · tome) | -3.5 dB | 0.50s | `shapeforms/Shapeforms Audio Free Sound Effects/Sci Fi Weapons Cyberpunk Arsenal Preview/AUDIO/LASRGun_Particle Compressor Fire_01.wav` + `shapeforms/Shapeforms Audio Free Sound Effects/Arcane Activations Preview/AUDIO/Glyph Activation Light 01.wav` (-12 dB, +0.01s) | `shapeforms/Shapeforms Audio Free Sound Effects/Sci Fi Weapons Cyberpunk Arsenal Preview/AUDIO/SCIEnrg_Energy Orb_05.wav` | `shapeforms/Shapeforms Audio Free Sound Effects/Sci Fi Weapons Cyberpunk Arsenal Preview/AUDIO/LASRGun_Classic Blaster A Fire_03.wav` |
| `shoot_blunt` | 전투/보스전 (`impact`) | 묵직한 둔기 휘두르기 + 타격 (미다스의 건틀릿 · 동전 골렘 · 별똥별 단조 망치 — gauntlet · golem · hammer) | -6.8 dB (RMS 상한) | 0.26s | `shapeforms/Shapeforms Audio Free Sound Effects/Hit and Punch Preview/AUDIO/WHOOSH_ARM_SWING_01_WIDE.wav` (x0.85) + `shapeforms/Shapeforms Audio Free Sound Effects/Hit and Punch Preview/AUDIO/PUNCH_CLEAN_HEAVY_10.wav` (x0.9, -2 dB, +0.05s) | `kenney_impact/Audio/impactPunch_heavy_002.ogg` | `shapeforms/Shapeforms Audio Free Sound Effects/Hit and Punch Preview/AUDIO/PUNCH_PERCUSSIVE_HEAVY_09.wav` |
| `monster_hit` | 전투/보스전 (`impact`) | 몬스터/보스 피격 타격 | -2.5 dB | 0.07s | `shapeforms/Shapeforms Audio Free Sound Effects/Hit and Punch Preview/AUDIO/HIT_SHORT_04.wav` | `shapeforms/Shapeforms Audio Free Sound Effects/Hack and Slash Melee Combat Preview/Blade Slash Short 01.wav` | `leohpaz/10_Battle_SFX/15_Impact_flesh_02.wav` |
| `overclock_on` | 전투/보스전 (`impact`) | 과부하 발동 / 포탈 스킬 | -1.5 dB | 0.90s | `shapeforms/Shapeforms Audio Free Sound Effects/Hit and Punch Preview/AUDIO/PUNCH_ELECTRIC_HEAVY_02.wav` | `shapeforms/Shapeforms Audio Free Sound Effects/Arcane Activations Preview/AUDIO/Activate Plinth 03.wav` | `leohpaz/8_Buffs_Heals_SFX/48_Speed_up_02.wav` |
| `parry_clang` | 전투/보스전 (`parry`) | 저스트 가드 금속 패링 | -1.0 dB | 0.74s | `shapeforms/Shapeforms Audio Free Sound Effects/Hack and Slash Melee Combat Preview/Blade Metal Impact Recoil 01.wav` | `shapeforms/Shapeforms Audio Free Sound Effects/Sci Fi Weapons Cyberpunk Arsenal Preview/AUDIO/BLLTRico_Metallic_11.wav` | `leohpaz/10_Battle_SFX/39_Block_03.wav` |
| `resonance_burst` | 전투/보스전 (`fanfare`) | 진열장 공명 필살기 발동 | -1.0 dB | 5.54s | `shapeforms/Shapeforms Audio Free Sound Effects/Sci Fi Warp Speed Preview/Exit Wormhole Deceleration Boom_01.wav` | `shapeforms/Shapeforms Audio Free Sound Effects/Arcane Activations Preview/AUDIO/Activate Glyph Forcefield.wav` | `shapeforms/Shapeforms Audio Free Sound Effects/Hit and Punch Preview/AUDIO/PUNCH_INTENSE_HEAVY_03.wav` |
| `midboss_horn` | 전투/보스전 (`fanfare`) | 중간 보스 / 수문장 등장 | -1.0 dB | 4.96s | `shapeforms/Shapeforms Audio Free Sound Effects/Arcane Activations Preview/AUDIO/Raise Stone Pillar Long.wav` | `shapeforms/Shapeforms Audio Free Sound Effects/Sci Fi Weapons Cyberpunk Arsenal Preview/AUDIO/CREAMnstr_Beast Vocalisation_09.wav` | `leohpaz/10_Battle_SFX/55_Encounter_02.wav` |
| `seal_clue_found` | 전투/보스전 (`bell`) | 은빛 인장 발견 종소리 | -2.0 dB | 7.43s | `shapeforms/Shapeforms Audio Free Sound Effects/Arcane Activations Preview/AUDIO/Arcane Wind Chime Gust.wav` | `shapeforms/Shapeforms Audio Free Sound Effects/Arcane Activations Preview/AUDIO/Glyph Activation Light 01.wav` | `kenney_interface/Audio/glass_003.ogg` |
| `master_toll` | 전투/보스전 (`bell`) | 스승 최종 결전 조종 | -1.0 dB | 1.14s | `kenney_impact/Audio/impactBell_heavy_000.ogg` | `kenney_impact/Audio/impactBell_heavy_004.ogg` | `shapeforms/Shapeforms Audio Free Sound Effects/Arcane Activations Preview/AUDIO/Raise Stone Pillar Long.wav` |
| `aegis_break` | 전투/보스전 (`impact`) | 균열 아이기스 파훼 | -1.0 dB | 2.82s | `shapeforms/Shapeforms Audio Free Sound Effects/Sci Fi Warp Speed Preview/Hyperspeed Warp Jump Implosion_05.wav` | `kenney_impact/Audio/impactGlass_heavy_004.ogg` | `leohpaz/8_Atk_Magic_SFX/13_Ice_explosion_01.wav` |
| `chain_burst` | 전투/보스전 (`coin`) | 밤 연쇄 처치 폭발 | -1.5 dB | 3.27s | `shapeforms/Shapeforms Audio Free Sound Effects/Sci Fi Weapons Cyberpunk Arsenal Preview/AUDIO/DSGNStngr_Kill Confirm Metallic_02.wav` | `leohpaz/8_Atk_Magic_SFX/04_Fire_explosion_04_medium.wav` | `shapeforms/Shapeforms Audio Free Sound Effects/Hit and Punch Preview/AUDIO/PUNCH_PERCUSSIVE_HEAVY_08.wav` |
| `uv_hum` | 루프/앰비언스 (`loop`) | UV 렌즈 홀드 스캔 루프 | -6.0 dB | 2.13s | `shapeforms/Shapeforms Audio Free Sound Effects/Sci Fi Weapons Cyberpunk Arsenal Preview/AUDIO/LASRBeam_Plasma Loop_01.wav` | `shapeforms/Shapeforms Audio Free Sound Effects/Arcane Activations Preview/AUDIO/Glyph Activation Warm Aura.wav` | `shapeforms/Shapeforms Audio Free Sound Effects/Sci Fi Warp Speed Preview/Eerie Wormhole Ambience Loop_02.wav` |
| `scrub` | 루프/앰비언스 (`loop`) | 브러시/정화수 세척 루프 | -5.5 dB | 1.00s | `kenney_rpg/Audio/cloth2.ogg` | `kenney_rpg/Audio/cloth1.ogg` | `leohpaz/12_Player_Movement_SFX/14_Step_water_02.wav` |
| `night_ambience` | 루프/앰비언스 (`loop`) | 밤 포탈 저주파 앰비언스 | -7.0 dB | 6.70s | `shapeforms/Shapeforms Audio Free Sound Effects/Sci Fi Warp Speed Preview/Eerie Wormhole Ambience Loop_02.wav` | `shapeforms/Shapeforms Audio Free Sound Effects/Sci Fi Spacecraft Preview/Thruster or Wind Turbulence Loop_07.wav` | `shapeforms/Shapeforms Audio Free Sound Effects/Arcane Activations Preview/AUDIO/Glyph Activation Warm Aura.wav` |
| `guest_greet_1` | 손님 반응(더빙 대체) (`voice`) | 손님 입장 양피지 펼침 | -3.5 dB | 0.63s | `kenney_rpg/Audio/bookFlip1.ogg` | `kenney_rpg/Audio/bookOpen.ogg` | `kenney_rpg/Audio/handleSmallLeather.ogg` |
| `guest_greet_2` | 손님 반응(더빙 대체) (`voice`) | 손님 입장 가죽 보따리 내려놓음 | -3.5 dB | 0.18s | `kenney_rpg/Audio/handleSmallLeather.ogg` | `kenney_rpg/Audio/bookFlip2.ogg` | `kenney_rpg/Audio/dropLeather.ogg` |
| `guest_caught` | 손님 반응(더빙 대체) (`voice`) | 결함·위조 적발 시 손님 당황 반응음 | -2.5 dB | 0.32s | `kenney_interface/Audio/question_002.ogg` | `kenney_rpg/Audio/clothBelt2.ogg` | `kenney_interface/Audio/drop_002.ogg` |
| `buff_cast` | 전투/보스전 (`world`) | 몬스터 버프 스킬 시전 (패치 E — 방어막 부여 · 전투 함성 · 방어 결속 · 철벽 태세) | -3.0 dB (RMS 상한 -18 dB) | 0.75s | `shapeforms/Shapeforms Audio Free Sound Effects/Arcane Activations Preview/AUDIO/Activate Plinth 03.wav` (0.75s, 꼬리 0.25s 페이드) | `shapeforms/Shapeforms Audio Free Sound Effects/Arcane Activations Preview/AUDIO/Glyph Activation Light 01.wav` | `shapeforms/Shapeforms Audio Free Sound Effects/Arcane Activations Preview/AUDIO/UI Message Appear 01.wav` |
| `shield_break` | 전투/보스전 (`impact`) | 1회 방어막이 타격을 막고 깨짐 · 저스트 가드 버프 해제 (패치 E) | -2.5 dB (RMS 상한 -17 dB) | 0.50s | `kenney_impact/Audio/impactGlass_light_002.ogg` + `shapeforms/Shapeforms Audio Free Sound Effects/Sci Fi Weapons Cyberpunk Arsenal Preview/AUDIO/SCIEnrg_Shield Activate Deactivate_02.wav` (-9 dB, +0.01s) | `kenney_impact/Audio/impactGlass_medium_001.ogg` | `kenney_impact/Audio/impactGlass_light_000.ogg` |

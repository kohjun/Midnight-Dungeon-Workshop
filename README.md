# 심야 던전 공방 (Midnight Dungeon Workshop)

던전 포탈 옆 작은 감정 공방을 지키는 2D 로그라이크 — **LÖVE(Love2D) 11.5 + LuaJIT**, PC 싱글플레이, 한국어 / English.

낮에는 모험가가 가져온 유물을 UV 렌즈로 감정하고, 닦고, 용광로에서 +10까지 강화하는 도박을 합니다. 밤에는 5x5 공명 진열장에 놓은 무기가 포탈에서 몰려오는 몬스터를 막습니다. 매달 말일 낮에 던전 관리 길드에 내는 **결계 유지비**(650 G 부터)를 못 내면 퇴거입니다.

<!-- 스크린샷: docs/ 폴더에 이미지를 넣고 아래처럼 연결하세요.
![낮 공방](docs/day.png) ![밤 방어](docs/night.png) -->

## 핵심 루프

**감정(손님 이력) → 세척 → 용광로 +10 강화 도박 · 무기 흡수 진화 → 그리드 야간 방어(유물 마모) → 매달 말일 결계 유지비**

- **낮**: 손님은 **하루 5명까지**(공방 개조 '손님 유입'으로 +1 / +2) 옵니다 — 아침 첫 손님은 무료로 저절로 찾아오고, 그다음 4명은 [손님 호출]로 부릅니다(100 → 140 → 180 → 220 G). 5명을 다 부르면 "5/5 마감", 다음 날 아침 초기화입니다. UV 홀드 스캔으로 위조 등급 · 저주 · 균열을 적발해 싸게 사들이고, 문질러 세척하고(완세척 = 가치 x1.5, 화력에는 붙지 않습니다), 강화합니다. **유물(증폭기 · 성배 · 계약서 등)은 강화할 수 없고**, 같은 유물을 그 위에 끌어 놓아 흡수시키면 내구도가 회복됩니다(무기 · 방어구는 강화 성공 = 100%). 어려움 이상 계약(베테랑 · 악몽 · 스승의 흔적)은 **내구도 0% 가 되는 순간 유물 · 장비가 부서져 사라집니다**(쉬움 · 보통은 마모된 채 남습니다). 매입한 유물은 작업대에 남고, [자동 배치] · 작업대 **우클릭** · 끌기로 무기와 유물은 5x5 진열장(가득하면 전용 보관함)에, 방어구는 주인공 4부위 장비창에 놓습니다(전용 보관함 3칸 — 공방 개조로 5칸까지). 용광로(+1 45 G · 성공 95% 부터 +10 1,560 G + 연마석 6개 · 8% 까지 — 높은 단계일수록 비용이 가파르게 오르고, 골드 비용은 등급에 따라 일반 x1 · 희귀 x1.2 · 유니크 x1.35 · 전설 x1.5)는 망치를 들어 올린 짧은 정적 뒤 내려찍는 타격 연출(불꽃 · 스파크 · 흔들림 · 성공/돌파/실패 차등 소리)과 함께 결과가 나오고, 유물이 **+5 · +8 · +10 에 처음 닿으면 각성 특성 3장 중 하나를 고릅니다**(무기 10 · 방어구 10 · 유물 8종 — 진열장 전투 · 경제 · 주인공 · 포탈 결투에 실제로 적용, 툴팁 황금 영역에 표시). UV 배터리 · 정화수는 저절로 차지 않습니다 — [길드] 상점에서 사고(배터리 팩 · 정화수 통 각 70 G · +30%, 연마석 · 수리 키트 120 G — **같은 날 같은 품목을 살수록 25%씩 비싸지고** 아침에 원래 값으로), 아침 보충 · 처치 드랍은 공방 개조(보급 창고 · 전리품 수습)로 엽니다.
- **밤**: 진열장의 무기가 자동으로 사격하고(단 **레인 가운데의 사거리 한계선** — 바닥의 은은한 금빛 점선 — 안으로 들어온 마물만 노립니다. [공방 개조] '조준 증폭' 3단계로 레인 86% 까지 넓힙니다), 과부하 레버로 연사(x1.8 — 공방 개조 '과부하 출력'으로 +0.3 까지)·수익을 올리는 대신 유물이 빨리 닳습니다. 주인공은 밤이 시작되면 공방 문을 나서 포탈 쪽으로 천천히 전진하며 만나는 마물을 근접으로만 치고(원거리 없음), 주인공을 지나쳐 방벽에 붙어 치는 마물이 생기면 그 마물에게 달려 돌아갑니다(방벽에 붙은 마물은 사라지지 않고 계속 칩니다). 마물은 **날마다 강해집니다** — 새벽 막대의 "위협도 N%"(체력 배율) · 밤 시작 알림 · 몬스터 툴팁으로 보이고, 위협이 오를수록 레인의 마물이 커지고 붉어집니다. 장비는 체력 · 공격 · 방어 · 이동속도만 바꾸고, 주인공 · 장비 · 몬스터 툴팁은 심볼과 숫자로 보여 줍니다. 월 중순에는 중간 보스, 월말에는 대보스가 나오고, **30일마다(30 · 60 · 90 · 120일) 분기 군주**(가시덩굴 여왕 · 용광로 거인 · 망자의 수확자 · 심연의 왕)가 그 대보스 자리에 옵니다 — 방어력 · 덩굴 봉인 · 아군 버프 오라 · 소환 · 저주 투척 · 반사 · 회복 중 세 가지 이상을 쓰고, 체력 50% 아래에서 격노하며, 쓰러뜨리면 연마석 3 · 고급 진화 촉매 · 골드를 확정으로 줍니다. 마물은 실제로 움직인 만큼 걷고(멈추면 다리도 멈춥니다), 주인공은 망치를 뒤로 당겼다 내려찍고 튕겨 돌아오며, 쓰러진 마물은 꺾이며 주저앉아 사라집니다.
- **손님 이력**: 손님 카운터의 **[이력]** 으로 그 모험가의 최근 거래 10회(정상 · 균열 · 저주 · 위조)를 봅니다. 전과가 0이면 언제나 정직한 유물이고, 전과가 쌓일수록 숨은 결함 · 위조 확률이 30 → 50 → 70 → 85%+ 로 오릅니다. UV 로 찾은 저주 · 균열은 제시가에서 10~30% 깎이고, 감정 없이 **[바로 매입]** 하면 산 순간 정체가 드러납니다. 균열 유물은 진열장 인접한 유물을 더 빨리 닳게 하고, 저주 유물은 가치가 절반이지만 인접한 무기의 공격을 +20% 올리는 대신 그 무기를 20% 더 빨리 닳게 하며, 위조품은 화력이 크게 떨어집니다.
- **무기 1~5성 흡수 진화**: 작업대 · 전용 보관함의 무기를 가진 같은 무기(또는 같은 계열 무기) 위로 끌어 놓으면 흡수해 진화 게이지를 채웁니다(+강화 · 각성은 그대로). 진열장 · 주인공 장비창 · 보관함의 무기를 **우클릭 → [흡수]** 하면 재료가 될 무기들이 밝게 남고, 여러 개를 눌러 고른 뒤 **[선택 완료]** 를 누르면 재료가 빨려 들어가며 흡수됩니다. 진열장 · 장비창의 무기를 같은 무기 위로 끌어 놓거나, 전용 보관함의 무기를 진열장 · 장비창의 같은 무기 위에 놓으면 그 재료가 골라진 채 같은 화면이 열려 흡수([선택 완료])와 맞바꿈([자리 교체]) 중에 고릅니다. 오를 수 있는 성급은 **등급이 정합니다 — 일반 1성 · 희귀 2성 · 유니크 3성 · 전설 5성**(유물 툴팁 기본 정보 오른쪽의 별 줄에 지금 성급이 보입니다). 1성은 속성 특성이 잠겨 있고, 2성에 풀리며, 3성에 집중 / 확산 분기를 하나 고르고, 4성은 밤에 스스로 시전하는 액티브 스킬, 5성은 두 분기를 모두 얻습니다. 강화(+1 이상)된 무기를 재료로 흡수하면 그 강화 비용의 일부(45% — 판매가 이하)를 골드로 돌려받습니다("+N G 환급"). 진화 촉매는 포탈 결투 A/S 등급 · 고위 의뢰 · 경매에서 얻습니다. 30일부터는 손님 · 경매에 2 · 3성 무기가 나옵니다.
- **대기 생동감**: 주인공, 몬스터, 엘리나, 손님은 가만히 있을 때도 머리카락과 옷자락이 바람에 흔들립니다(그림 전체를 늘이지 않는 부분 흔들림 셰이더). `assets/anim/` 에 대기 시트, 마스크, 눈 깜빡임 패치를 넣으면 그 그림을 씁니다 — 규격은 `_research/idle_anim_spec.md`, 변환은 `python tools/sprite_pipe.py`. **성급 상승 연출**: 무기의 성급이 오르면 화면 가운데로 떠올라 터지며 별이 하나씩 찍힙니다 — 성급이 높을수록 어둡고 빛살 · 고리 · 불티가 커지고, 5성은 보라 궁극 색과 역회전 빛살이 겹칩니다. 길드 보급품은 살수록 비싸지고 아침에도 내려가지 않습니다(런 내내 누적). 전용 보관함을 넓히면 한 줄 4칸을 넘는 칸은 아랫줄로 갑니다. 이름 아래를 기본 정보(등급 · 분류 · 속성 · 아키타입 + 무기의 성급 별) · 능력치 · 가치 · 효과로 나누고 영역마다 가운데 소제목을 답니다. 능력치 · 결함 효과 · 가치 · 시너지 배율은 모두 방어구 스탯처럼 심볼 아이콘 + 숫자 칩으로 보입니다(검 = 공격력 · 겹 갈매기표 = 연사 · 별 = 진화 · 모래시계 = 마모 · 금화 = 가치 · 돈주머니 = 처분가 · 해 = 일일 수익 — 황금/상인 유물만). 원형 효과의 세기는 등급을 따릅니다(일반 x0.85 · 희귀 x1 · 유니크 x1.15 · 전설 x1.3 — 효과 영역 맨 위 "등급 효과 xN"). 진열장 위 유물은 오른쪽 카드에 받은 시너지(공격 · 연사 · 수익 · 마모 배율과 이웃 보너스, 없으면 "시너지 효과 없음")가 따로 보입니다. 내구도는 칸 아래 게이지로, 오염도는 작업대에 올렸을 때만 봅니다.
- **기준 가치 · 길드 경매장**: 유물마다 기준 가치(성급 기본가 + 강화 기대 비용)가 있고 일반 판매는 그 50% 입니다. 길드 창의 **[경매장]** 에서 하루 한 번 [경매 시작]을 누르면 40초 동안 팝니다(2 · 3성 무기 · 고강화 유물 · 촉매) / 삽니다(조건에 맞는 내 유물) 매물이 시세 85~115% 로 올라옵니다 — 창을 닫고 다른 일을 해도 타이머는 흐르고 [길드] 버튼 배지에 남은 초가 보입니다. 매물 줄에 마우스를 올리면 그 유물의 정보가 왼쪽에 뜹니다.
- **낮 웨이브 제보**: 작업대 위 왼쪽에 "오늘 밤 제보: 중장갑 우세 · 관통/단일 권장" 같은 한 줄이 뜹니다 — 그날 밤 실제 웨이브 표로 계산한 것이라 밤과 정확히 맞습니다. 올려 두면 예상 마릿수 · 밤 길이 · 위협도 · 구성 비율이 보입니다.
- **딜미터기**: 밤에 배속 버튼 아래 [피해](`G`)를 누르면 진열 유물 · 주인공별 누적 피해 막대그래프가 레인 하늘에 반투명으로 실시간 표시됩니다. 새벽 정산창은 이제 **`Space` 나 [다음 날로] 버튼으로만** 넘어가고(배경 클릭 무시), 그 위 [피해 그래프]로 그 밤의 피해를 자세히 봅니다.
- **돌발 용사**: 낮에 가끔 용사가 찾아와 진열장 유물 하나를 기준 가치의 120~160% 에 사겠다고 합니다(하루 손님 5명과 별개). 수락하면 그 자리에서 골드, 거절하면 유물은 그대로입니다. 창의 유물에 마우스를 올리면 그 유물의 정보를 볼 수 있습니다.
- **계약 해금 · 스승의 기록**: 견습 · 브로커 · 베테랑은 처음부터 열려 있고, 그중 하나만 클리어해도 악몽이, 악몽을 클리어하면 5단계 '스승의 흔적'이 열립니다. 계약을 클리어할 때마다 스승이 사라진 이유를 쫓는 기록이 도감의 **[스승의 기록]** 탭에 쌓이고(기본 3계약 = 단서 1편씩, 악몽 = 전부), 새 기록은 탭 배지 · 엔딩 · 결과 화면으로 알려 줍니다.
- **2x2 시작 진열장**: 새 런은 진열장 가운데 2x2(4칸)만 열려 있습니다. [공방 개조]의 진열장 확장으로 3x3(80 G — 가장 싸다) → 4x4 → 5x5 로 넓힙니다. 예전 저장은 열어 둔 칸을 그대로 이어 갑니다.
- **몬스터 속성 저항**: 마물 종류마다 한 속성(화염 · 번개 · 서리 · 물리)을 40~60% 덜 받습니다(면역은 없음). 1~10일에는 저항 개체가 드물고 중반부터 늘어납니다 — 낮 웨이브 제보에 "화염 저항 우세" 같은 태그와 속성별 저항 비율이 보이니, 진열 무기 속성을 섞어 대비하세요. 저항에 깎인 피해는 회색 작은 숫자로 뜹니다.
- **중후반 체력 가속 · 몬스터 버프 스킬**: 1~7일차 마물은 예전 그대로이고, 8일차부터 체력이 조금씩 더 붙어 **30일차에 브로커 x1.1 · 스승의 흔적 x1.5 · 베테랑 · 악몽 x1.7** 이 됩니다(견습은 가속 없음)(그 뒤로는 추가 몫이 천천히 줄고 원래의 날마다 강해지는 성장이 이어받습니다 — 체력은 한 번도 줄지 않습니다). 8일차부터는 일부 마물(12% → 30일 28%)이 **버프 스킬**을 지니고 나와 **포탈에서 나오자마자 한 번, 그 뒤 쿨타임(6~8초)마다** 씁니다 — 슬라임 '방어막 부여'(주변 3마리에게 피격 1회 흡수 방어막) · 슬라임 · 해골 · 오우거 '생명 고취'(주변 3마리 **체력 증가** — 최대 체력 x1.3) · 고블린 '전투 함성'(주변 3마리 공격 2배) · 포격술사 · 방패병 '방어 결속'(주변 3마리 **방어력 증가** +40%) · 오우거 · 방패병 · 공성병 '철벽 태세'(자신 **피해 감소** — 받는 피해 절반). 버프는 3.5~4초로 짧고(방어막은 8초), 중간급 · 보스급 마물은 8일차부터 진열장의 무기 칸 하나에 **끈끈이**(4초 동안 그 무기 연사 x0.5)나 **저주 낙인**(공격 x0.6)을 던집니다. 시전 직전 0.6초 동안 발밑에 먹선 결계 문양이 번지고 파편이 빨려 들며, 그 사이 주인공이 치면 끊깁니다. 걸린 버프는 체력 바 위 아이콘과 남은 시간 게이지로 보이고(버프가 겹쳐도 원래 피해의 25% 아래로는 안 줄어듭니다), 낮 웨이브 제보 툴팁이 그 밤 스킬 마물 수를 알려 줍니다. 포탈 결투의 수문장 · 스승도 스스로 버프를 걸며, **저스트 가드에 성공하면 보스의 버프 하나가 풀립니다**.
- **경제**: 일일 수익은 **황금/상인 유물만** 냅니다(그 밖의 유물은 수익 0) — 진열장뿐 아니라 전용 보관함에 두어도 들어옵니다. 그 수익은 수익이 큰 12점까지만 전액이고 그 밖의 진열품은 40%만 들어옵니다 — 진열장을 넓힌 후반에 골드가 눈덩이처럼 불어나지 않습니다. 결계 유지비가 임박하면 [영업 마감] 오른쪽에 목표 · 보유 · 부족 금액 띠가 뜹니다. 징수일(D-0)에는 그날 낮 동안 **[유지비 납부]**로 냅니다 — 안 낸 채 [영업 마감]을 누르면 골드가 넉넉할 땐 자동으로 내고, 모자라면 퇴거 경고 창이 밤을 막습니다([자금 마련]으로 돌아가 손님 · 처분 · 경매 · 돌발 용사로 마련하거나 [퇴거 확정]).
- **장기전**: 1개월 = 10일. 사계절 효과와 런 사이의 영구 강화(장인 명성)가 있습니다. 상단 바 정중앙에 큰 시계([달력] 27 / 60 · [해/달] 낮/밤)가 있고, 왼쪽부터 방벽 · 결계 유지비 · 골드/연마석이 메뉴 버튼과 같은 결의 칠한 아이콘과 숫자로 보입니다. 상호작용 결과(수락 · 획득 · 납품 등)는 화면 가운데 철판 리본 배너(종류별 메달)로 뜹니다.
- **던전 관리 길드**: 1일차에는 의뢰가 없고, **2일차 아침 첫 의뢰 뒤 4일차부터 3일마다**(2 · 4 · 7 · 10 …일) 아침에 접수원 엘리나의 길드 창이 스스로 열립니다 — 새 의뢰 3장 중 **하나를 수락해야 창이 닫힙니다**(4분야 — 의뢰 탭 맨 위에 다음 갱신 DAY 와 이번 주기 일정이 보입니다). 의뢰 보상 골드는 다음 결계 유지비에 비례해 커지고(4~10%), 기한을 넘기면 **보유 골드의 20% 와 보상의 절반 중 큰 값**을 위약금으로 내며, 모자라면 다음 결계 유지비에 붙습니다. 납품 의뢰는 [납품]을 누르면 보관함 · 작업대에서 넘길 유물을 직접 고릅니다. 맡은 의뢰는 [의뢰] 핀 게시판에서, 34노드 · 95단계의 공방 개조 트리(가운데 기초 정비에서 감정 · 상거래 · 수익과 보관 / 진열장 회로 · 제련 · 방벽과 공방주 여섯 갈래가 양쪽으로, 보관함 수익 · 보급 · 제련 비용/파괴 방지 · 주인공 방어/이속/공격 · 감정 가속 · 자동 판별 보조 · 손님 유입 · 전용 보관함 확장 · 과부하 출력 · 연마석 조달 가지 포함 — 단계가 오를수록 비용이 가파르게 오릅니다)는 [공방 개조] 설계도 창에서 봅니다 — 선행 개조를 마치기 전까지 다음 노드는 `???` 로 숨어 있습니다.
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
| `1` / `2` | UV 스캐너 / 세척 브러시 (우클릭: 도구 해제, 스캔 완료 · 오염도 0% 면 저절로 꺼짐) |
| `3` / `4` | 유물 매입 / 용광로 강화 |
| `R` | 낮: 손님 호출 (작업대가 비었을 때 · 하루 5명까지) |
| `Space` | 낮: 영업 마감(밤 시작) · 밤: 과부하 레버 |
| `Tab` | 밤: 전투 배속 1x ↔ 2x |
| `G` | 밤: 실시간 딜미터 열기 · 닫기 |
| `Space` / [다음 날로] (새벽 정산) | 다음 날로 (배경 클릭으로는 넘어가지 않음) · Enter / Esc (돌발 용사) = 수락 / 거절 |
| `ESC` | 모달 닫기 / 시스템 메뉴 |
| 우클릭 (도구 꺼짐) | 전용 보관함 유물 · 진열장과 장비창의 무기 = 메뉴(흡수 · 장착 · 진열장 · 보관함 · 용광로 · 작업대, 보관함은 즉시 판매도) / 그 밖의 칸 = 빠른 교체(장착 · 벗기 · 진열) |
| 흡수 재료 고르기 | 후보 클릭 = 고르기 / 빼기 · `Enter` [선택 완료] · `Esc` / 우클릭 [취소] |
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
lovec . --smoke-test                    # 핵심 검증 (약 80초): 린트 + 핵심 모듈 14개 + 핵심 입력 시나리오 (Windows 는 lovec, 그 밖에는 love)
lovec . --smoke-test --full             # 전체 검증 (약 10분): 모든 모듈 59개 + 입력 시나리오 전체
lovec . --smoke-test --shots            # 주요 화면 스크린샷 저장
lovec . --smoke-test --missing-assets   # 에셋 없는 상태 검증 (assets 를 뺀 사본에서)
lovec . --smoke-test --only SmokeForge  # 모듈 하나만
lovec . --balance-sim 100               # 난이도별 밸런스 시뮬레이션 (예: ... 60 veteran)
lovec . --smoke-test --only SmokeLocaleAudit,SmokeEndless,SmokeSteam   # 영문 로케일 감사 · 무한 모드 · 도전과제
lovec . --smoke-test --only SmokePolishTools,SmokePolishPanel --shots  # 9-슬라이스 스킨 · 효과음 지터 · --tune 패널
lovec . --smoke-test --only SmokeDemo,SmokeNightFeedback,SmokeSfxDrafts,SmokeCapture --shots  # 체험판 · 밤 숫자 · 효과음 시안 · 촬영 장면
lovec . --smoke-test --only SmokeSummons,SmokeEvolution,SmokeAuctionHistory --shots     # 하루 손님 5명 · 무기 진화(+ 우클릭 흡수 · 호버 정보 · 도구 자동 꺼짐) · 손님 이력 · 경매
lovec . --smoke-test --only SmokePatchB --shots         # 웨이브 제보 · 딜미터 · 정산 넘김 · 돌발 용사 · 계약 해금 · 스승의 기록
lovec . --smoke-test --only SmokePatchC --shots         # 2x2 시작 · 속성 저항 · 흡수 환급 · D-0 결계 유지비
lovec . --smoke-test --only SmokePostFx --shots         # 화면 후처리(moonshine) · 폴백 · 패링 색수차 · --tune [후처리] 탭
lovec . --smoke-test --only SmokePatchD,SmokeAudioD1,SmokeShopArt --shots   # 패치 D-1: 계약서 5열 · 빈 장비 칸 · 경매장 · 정산 분석판 · 효과음 · 상점 원화
lovec . --smoke-test --only SmokePatchD,SmokeBattleAnim --shots   # 패치 D-2: 사거리 한계선 · 조준 증폭 · 몸놀림 · 30프레임 격자 시트 · 폴백
lovec . --smoke-test --only SmokeWaves --shots          # 패치 E: 일차 체력 곡선 · 몬스터 버프 스킬 · 포탈 해제 · 버프 아이콘 (SmokeMonsterBuffs 포함)
lovec . --smoke-test --only SmokeVfx,SmokeMonsterBuffs --shots   # 패치 F: 먹선 VFX · UV 돋보기 정렬 · 버프 아이콘 원화 (SmokeInkVfx 포함 — smoke_ink_vfx.png)
```

| 폴더 | 내용 |
|---|---|
| `core/` `lib/` | 상태 · 이벤트 버스 · 난수 · 뷰포트 등 인프라와 범용 라이브러리 (`lib/moonshine/` = 외부 셰이더 체인 [vrld/moonshine](https://github.com/vrld/moonshine), 원본 그대로) |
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
- **[손맛]** 용광로(모으기 · 가열 시간 · 흔들림 · 불꽃 수) · 밤 레인(주인공 이동 · 교전 반경 · 경직) · 포탈(주인공 이동 · 구르기 거리/시간/무적 · 저스트 가드 창 · 슬로모션 시간/배속 · 줌 · 공명 정지) · 일차 체력 곡선(보호 일수 · 곡선 지수 · 계약별 30일 배율 · 포탈 몫) · 몬스터 버프(피해 하한 · 버프 지속 · 스킬 쿨타임 · 지닐 확률 · 버프 아이콘 크기/간격 px) · 먹선 이펙트(커서 클릭 — 파편 밀도 · 먹 외곽 강도/두께 · 채도 · 클릭 붓터치 / 주인공 타격 — 붓터치 · 균열 스탬프 크기와 시간 · 파편 중력 · 회전 / 버프 연결 — 리본 시간 · 폭 · 휘는 높이 · 발밑 결계 문양) 슬라이더. 그룹마다 `[테스트]` — 낮 공방에서 망치 타격, 밤 레인에서 고블린 3마리, 포탈 결투에서 저스트 가드 / 공명 필살기, 곡선 그룹은 지금 계약의 1 · 15 · 30 · 45일차 배율, 버프 그룹은 레인 마물 · 포탈 보스에게 버프를 걸어 아이콘 · 시전 예고를 보여 주고, 먹선 그룹은 화면 가운데 망치 클릭 · 주인공 앞 일반/치명타 타격 · 마물 사이 연결 리본을 띄웁니다.
- **[효과음]** 44개를 지터 분류별로 — 줄을 누르면 지금 설정으로 재생, 아래에서 볼륨 · 지터 배율. `[오디오 파일 다시 읽기]` 는 재시작 없이 교체 파일을 읽습니다.
- **[UI]** 스킨 슬롯 11개의 인식 상태 · 여백 L/R/T/B 실시간 조절 · 미리보기 · `[스킨 다시 읽기]` · 이미지 스킨 ↔ 코드 폴백 토글.
- **[후처리]** 화면 후처리(비네트 · 색보정 · 글로우 · 패링 색수차) — 마스터 ON/OFF · 효과마다 ON/OFF · 슬라이더(비네트 농도/반경/번짐 · 색보정 R/G/B · 글로우 세기/밝기 문턱 · 색수차 피크 반경/감쇠 초) · `[패링 색수차 테스트]` · `[기본값 복원]`. 패널은 후처리 바깥에서 그려 늘 선명합니다.
- `[현재 값 저장]` 은 기본값과 다른 항목만 `data/tune_overrides.lua` 에 씁니다(게임이 부팅 때 덮어쓰고, 배포 빌드에도 들어갑니다). `[초기화]` 는 모든 기본값으로.
- 진행도 · 메타 · 이어하기 · 설정은 지금 값을 한 번 읽어 **메모리로만** 씁니다 — 실제 세이브 파일은 바뀌지 않습니다. 패널(`ui/TunePanel*.lua`)과 `tools/DevTune.lua` 는 배포 빌드에 들어가지 않습니다.

### 길드 상점 원화 — `assets/ui/shop/`

`water_barrel.png` · `uv_pack.png` · `repair_kit.png` · `tempering_stone.png`(512x512 정사각형 · 투명 배경 · 그림에 맞게 여백을 잘라 둔다 — 칸에는 긴 변 기준으로 맞춘다, 512 를 넘겨도 화면은 같고 빌드 용량만 커진다)를 넣으면 길드 상점 선반과 안내판 메달이 그 그림을 씁니다. 없으면 지금의 벡터 아이콘 그대로입니다. 품목별 규격 · 여백 · 아트 방향은 [`_research/guild_shop_art_spec.md`](_research/guild_shop_art_spec.md).

### 화면 후처리 — `lib/moonshine`

`data/post_fx.lua`(수치) · `systems/PostFx.lua`(규칙 · 패링 색수차 감쇠 — 그리기 없음) · `ui/PostFx.lua`(셰이더 체인) 세 겹입니다. 게임 화면을 **글로우 → 패링 색수차 → 색보정 → 비네트** 순서로 한 번에 지나가게 하고, 색수차는 포탈 저스트 가드(크게) · 보스 강타(작고 짧게) 순간에만 켜졌다 0.16초 만에 사라집니다. 셰이더를 못 만드는 환경이거나 마스터를 끄면 원본 화면을 그대로 그립니다(크래시 없음). 기본값은 툴팁 · 장부 · 딜미터 글자가 번지지 않게 보수적으로 두었고, 바꾸려면 `--tune` 의 [후처리] 탭에서 고른 뒤 `[현재 값 저장]`.

### 9-슬라이스 UI 스킨 — `assets/ui/`

아래 PNG 를 넣으면 게임 전체의 공용 패널 · 버튼 · 칸 · 바 · 툴팁이 그 그림으로 바뀌고, 없으면(또는 `--missing-assets`) 지금의 코드 그림 그대로입니다. 여백(원본 픽셀)은 `data/ui_skin.lua` · `--tune` 의 UI 탭에서 정합니다.

| 파일 | 쓰는 곳 | 여백 L/R/T/B · 배율 |
|---|---|---|
| `panel_frame.png` | 패널 · 모달 · 결과 창 (`Frame.panel`) · 포탈 HUD 패널 | 45 / 45 / 45 / 45 · `0.45` |
| `tooltip_frame.png` | 툴팁 상자 (어두운 판 — 밝은 글자) | 24 / 24 / 24 / 24 · `0.55` |
| `parchment_card.png` | 계약서 카드 (밝은 벨럼 — 먹 글자) | 28 / 28 / 28 / 28 · `0.55` |
| `btn_normal.png` · `btn_hover.png` · `btn_pressed.png` · `btn_disabled.png` | 버튼 4상태 (없는 상태는 `btn_normal`) | 34 / 34 / 14 / 14 · `0.55` |
| `slot_frame.png` | 진열장 · 장비창 · 보관함 칸 · 오목한 칸 · 포탈 스킬 칸 | 20 / 20 / 20 / 20 · `0.50` |
| `bar_frame.png` · `bar_fill.png` | 진행 바 (보스 HP · 게이지) · 새벽 막대 — 가로 3-슬라이스 | 10 / 10 / 0 / 0 · `0.50` |
| `divider.png` | 툴팁 영역 구분선 — 가로 3-슬라이스 | 42 / 42 / 0 / 0 · `0.55` |

모서리는 원본 크기 그대로, 변은 한 방향으로, 가운데는 양쪽으로 늘어납니다. 고해상도(2배) 원본이면 `scale = 0.45~0.55`. 버튼 · 바 채움 · 구분선은 게임이 스타일 색을 곱하므로 밝은 무채색으로 그립니다.

### 2D 전투 VFX 스프라이트 시트 — `assets/vfx/`

가로 1줄 PNG 시트 10종(`slash`, `hit_spark`, `anvil_spark`, `parry_flash`, `roll_dust`, `impact_fire`, `impact_ice`, `impact_lightning`, `impact_void`, `boss_slam`, 너비 ≤ 4096px)이 `data/vfx_sprites.lua` → `systems/VfxPlayer.lua` → `ui/VfxSprites.lua` 3계층으로 연동됩니다. 시트 파일이 없거나 `--missing-assets` 로 실행하면 공방 용광로 · 밤 레인 · 포탈 보스전 모두 기존 코드 이펙트로 자동 폴백합니다. 뿌연 점 시트 7종(hit_spark · anvil_spark · parry_flash · impact_ice · impact_lightning · impact_void · boss_slam — `soft = true`)은 패치 F 부터 쓰지 않고 먹선 파티클로 그립니다(`data/ink_vfx.lua` 의 `replace_soft_sheets = false` 면 다시 시트).

### 먹선 VFX · UV 돋보기 · 버프 아이콘 원화 — `assets/vfx/ink/` · `assets/ui/tools/` · `assets/ui/buffs/`

패치 F 는 빛번짐 · 가산 혼합 · 매끈한 원 · 직선 레이저 · 뿌연 점 같은 코드 이펙트를 **거친 먹선 그래픽노블 화풍**으로 바꿨습니다 — 주인공 타격(붓터치 궤적 · 짧은 먹선 균열 스탬프 · 각진 파편 · 잉크 비말), 커서 클릭(작은 붓터치 · 황동 파편), 방어막 파괴(청록 결계 파편), 몬스터 시전 예고(발밑 결계 문양), 버프 연결(포물선 먹선 리본), 몸 오라(깨진 호 · 먹선 불꽃 · 철제 꺾쇠), 공용 파티클. 수치는 `data/ink_vfx.lua`, 그림은 `ui/Ink*.lua` · `ui/EffectsParticles.lua` · `ui/UvLens.lua`.

| 파일 | 지금 | 규격 |
|---|---|---|
| `assets/ui/tools/uv_lens.png` | 들어 있음 (원화) | 512x512 · 렌즈 유리는 투명 구멍 · 유리 중심과 반지름은 `data/art.lua` 의 `uv_lens` — 그 중심이 UV 스캔 판정 중심(포인터)에, 반지름이 스캔 반경(기본 30px, `data/balance.lua` 의 `appraisal.scan_radius`)에 맞춰 그려집니다 |
| `assets/ui/buffs/<id>.png` (shield_1hit · atk_x2 · def_x2 · self_fortify) | 들어 있음 (원화 4장) | 128x128 · 사방 6~8% 여백 · 화면에서는 17px (밉맵) |
| `assets/vfx/ink/<id>.png` (ink_shard · ink_blot · brush_arc · impact_cross · rough_smoke · ink_sigil) | 없음 — 생성 텍스처 | 흰 마스크 + 안쪽 먹선 · 바깥 외곽선은 코드가 그림 · 단단한 경계 |

없거나 깨진 파일은 코드 그림(먹선 · 황동 코드 돋보기 · 먹 인장 아이콘 · 생성 텍스처)으로 돌아갑니다. 사람이 그린 원본(단색 배경)은 `assets/sheets/uv_lens.png` · `buff_icons.png`(2x2 — 좌상 방어막 · 우상 공격 · 좌하 방어 · 우하 자기 강화)에 두고 `python tools/process_ink_ui_art.py` 로 배경 제거 · 프린지 제거 · 여백 맞춤 · 돋보기 유리 좌표 기록을 한 번에 합니다. 규격 · 사전 진단 표는 [`_research/ink_vfx_art_spec.md`](_research/ink_vfx_art_spec.md).

### 2D 격자 전투 애니메이션 시트 — `assets/anim/`

밤 레인의 주인공 · 몬스터 몸을 30프레임 격자 시트(기본 6열 x 5줄 · 160px 칸 · 30fps, 대보스 192px)로 바꿔 끼울 수 있습니다. `hero_idle.png` · `hero_walk.png` · `hero_attack.png` · `hero_block.png` · `goblin_walk.png` · `goblin_attack.png` · `goblin_hit.png` · `goblin_death.png` … 처럼 클립마다 한 장을 넣으면(규격 49종 `data/battle_anim.lua`, 그림 규격 · 만드는 순서 [`_research/battle_anim_spec.md`](_research/battle_anim_spec.md)) 그 클립만 시트로 그립니다 — 주인공의 타격 프레임은 실제 타격 순간에, 몬스터의 방벽 공격 프레임은 방벽에 닿는 순간에 맞춰 재생되고, 걷기는 실제로 움직인 속도만큼 돕니다. 파일이 없거나 격자 규격이 맞지 않으면 그 클립은 지금의 코드 모션(원화 + 메시 변형)으로 그립니다.

### 효과음 교체 — `assets/sfx_custom/`

`assets/sfx_custom/<소리 이름>.ogg` 또는 `.wav`(예: `parry_clang.ogg`)를 두면 기본 `assets/sfx/` 파일보다 먼저 읽습니다 (루프 · 배경음도 같은 이름 규칙). 현재 망치 커서 클릭(`cursor_tap`) · 패링(`parry_clang`) · 밤 레인 무기 공격(`shoot_bullet`, `shoot_laser`, `monster_hit`) 5종, 무기 유형별 공격음 6종 · 다중 결함 적발음, 몬스터 버프 시전(`buff_cast`) · 보호막 깨짐(`shield_break`)과 모험가 반응음 3종(44.1kHz OGG Vorbis q=5 · 무음 제거 · 피크 정규화)이 배치되어 있으며, 나머지 슬롯은 기존 `assets/sfx/` · `assets/bgm/` 기본음을 사용합니다(매핑 `data/sfx_map.lua` · 후보 목록 `_research/sfx_mapping.md` · 출처 [`CREDITS_ASSETS.md`](CREDITS_ASSETS.md)). 재생마다 음높이 · 음량을 살짝 흔드는 지터는 분류별입니다 — 타격 · 망치 · 패링 · 동전 · UI 클릭 = 음높이 0.94~1.06 · 음량 0.93~1.00, 팡파르 · 종 · 목소리 · 루프 = 흔들지 않음 (게임 난수와 분리된 오디오 전용 난수).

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
- **포함**: `main.lua` · `conf.lua` + `core/ lib/ data/ entities/ systems/ states/ ui/`(.lua) · `shaders/` · `assets/` (`assets/ui/` 11슬롯 스킨 · `assets/sfx_custom/` 교체 소리 · `assets/vfx/` 2D VFX 시트 · `assets/ui/buffs/` 버프 아이콘 · `assets/ui/tools/` UV 돋보기 포함 — `assets/` 안의 `tools` 폴더는 그림 폴더로 보고, 개발 폴더로 빼는 것은 루트 `tools/` 뿐입니다) · `data/tune_overrides.lua`(사람이 고른 튜닝 값 — 늘 포함).
  **제외**: `tools/` · `ui/TunePanel*.lua`(개발용 `--tune` 패널) · `assets/sheets/`(원화 시트 — 추출 도구 입력) · `assets/voices/`(구 `edge-tts` 음성 — `assets/sfx_custom/` 로 대체) · `_raw_packs/`(원본 외부 팩) · `assets/` 바로 아래의 웹 프로토타입 파일 · `*.py` · `*.md`(`assets/LICENSE.md` 만 남김) · 세이브 · 스모크 스크린샷 · `node_modules/ dist/ src/ scripts/ index.html package*.json vite.config.js`.
- **검증**: 모든 `require` 대상 · 상태 모듈 · 셰이더 · 글꼴 4종과 OFL 원문 · 코드에 적힌 에셋 경로 · `lib/moonshine/` 의 후처리 효과 4종과 `LICENSE` 가 빌드에 들어갔는지(zip 안은 대소문자를 가립니다). 원본 그대로 싣는 `lib/moonshine/` 안에서 게임이 읽지 않는 파일의 풀리지 않는 require(`fog.lua`)는 경고만 냅니다. 실패하면 `[BUILD] MANIFEST FAIL: …` 과 종료 코드 1, 게임이 켜져 있어 실행 파일이 잠겨 있으면 아무것도 지우지 않고 멈춥니다.

**결과물** (`dist/` 의 다른 파일 — 웹 빌드 — 은 건드리지 않습니다)

```
dist/
  MidnightDungeonWorkshop.love        게임 데이터 zip ("C:\Program Files\LOVE\lovec.exe" dist\MidnightDungeonWorkshop.love 로 바로 시험)
  MidnightDungeonWorkshop/            ← 스팀 디포에 올리는 폴더
    MidnightDungeonWorkshop.exe       love.exe + .love
    love.dll lua51.dll SDL2.dll OpenAL32.dll mpg123.dll msvcp120.dll msvcr120.dll
    licenses/                         LOVE-license.txt · LICENSE.txt · ASSETS-LICENSE.md · CREDITS-ASSETS.md · MOONSHINE-LICENSE.txt · OFL-SongMyung.txt · OFL-Pretendard.txt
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
- **에셋**(`assets/`): MIT에 포함되지 않습니다 — [`assets/LICENSE.md`](assets/LICENSE.md) · 외부 팩 출처 [`CREDITS_ASSETS.md`](CREDITS_ASSETS.md) 참고
- **글꼴**: 송명(Song Myung) · Pretendard — SIL OFL 1.1 (`assets/fonts/`에 원문)
- **후처리 셰이더**: [moonshine](https://github.com/vrld/moonshine) (Matthias Richter) — `init.lua` MIT, 효과 파일 퍼블릭 도메인 (`lib/moonshine/LICENSE`)
- **엔진**: [LÖVE](https://love2d.org/) — zlib 라이선스

---

## English

**Midnight Dungeon Workshop** is a 2D roguelike made with LÖVE 11.5 (LuaJIT). By day you appraise relics brought by adventurers (UV lens, cleaning, a +1~+10 forge gamble: +1 costs 45 G at 95%, +10 costs 1,560 G and 6 stones at 8%); by night the weapons on your 5x5 resonance showcase hold off the portal's monsters. Miss a monthly guild ward fee and you are evicted.

Up to 5 guests a day (the first one is free each morning, then 100 → 140 → 180 → 220 G calls). Each adventurer keeps a 10-deal ledger ([History]) — the more past frauds, the likelier a hidden crack, curse or fake. Weapons evolve 1★ → 5★ by absorbing copies or same-element weapons (2★ unlocks traits, 3★ picks a branch, 4★ casts an active skill at night, 5★ gets both branches). Every item has a base value (star price + expected forge cost); a plain sale pays 50%, while the guild auction (once a day, 40 s real-time) trades at 85–115%.

Each day a one-line wave report (computed from the very same wave tables as that night) tells you what is coming. Days 1–7 keep their old monster HP; from day 8 an extra HP curve climbs to x1.3 (Apprentice), x1.75 (Broker) or x2.2 (Veteran, Nightmare, Master's Trace) on day 30 and then eases off while the normal daily growth takes over. From day 8 some monsters also carry buff skills (one-hit shield, attack x2, defense x2, self-fortify — shown as icons over their HP bars, with a 0.6 s cast sigil at the caster's feet the hero can interrupt); portal bosses buff themselves too, and a Just Guard strips one buff. Guild supplies now cost 70 G for +30% and get 25% pricier each time you buy the same item that day (resets every morning). At night, press `G` for a live per-item/hero damage meter; the dawn summary now advances only with `Space` or [Next Day] and offers a detailed damage graph. Surprise heroes sometimes offer 120–160% of an item's base value for a showcase relic (outside the 5-guest cap). Tiers 1–3 are open from the start; clearing any one unlocks Nightmare, and clearing Nightmare unlocks The Master's Trace. Clears also unlock the "Master's Records" archive in the compendium — the story of why your master vanished.

Win any contract to continue the same workshop into the **Endless Abyss** (monsters grow sharply stronger every night, optional elite portal duels every 20 days, best day recorded). 24 achievements map 1:1 to Steam achievements (`systems/SteamBridge.lua` — local-only without Steamworks). A standalone Windows build: `powershell -ExecutionPolicy Bypass -File tools\build_windows.ps1` (`-DryRun` to only validate the manifest).

Free demo: `love . --demo` (or build with `-Demo`) plays the 30-day apprentice contract only, with full-game contracts locked and a demo-complete screen. Trailer scenes: `love . --capture day|night|forge`. Finishing tools: `love . --tune` (optionally with `--portal master`) opens an in-game tuning panel (F9) — it also auditions SFX drafts (A/B) for hit-feel, SFX and UI-skin values — `[Save values]` writes only the changed entries to `data/tune_overrides.lua`, saves stay in memory. Drop 9-slice PNGs into `assets/ui/` (slots in `data/ui_skin.lua`) to reskin every shared panel, button, slot and bar; drop `assets/sfx_custom/<sound>.ogg|wav` to replace a sound. Combat and cursor effects use a rough-ink graphic-novel style (brush-stroke slashes, angular ink shards, curved ink ribbons — no glow, additive blending or laser lines; `data/ink_vfx.lua`). The UV magnifier (`assets/ui/tools/uv_lens.png`, glass centre and radius in `data/art.lua`) and the four buff icons (`assets/ui/buffs/`) are hand-drawn PNG hooks processed by `tools/process_ink_ui_art.py`; six ink textures can be dropped into `assets/vfx/ink/` (generated fallbacks otherwise). Spec: `_research/ink_vfx_art_spec.md`.

Install [LÖVE 11.5](https://love2d.org/) and run `love .` in this folder. The game supports Korean and English (Settings). Source code is MIT; assets are not covered by that license (see `assets/LICENSE.md`). Development rules and the test workflow are in [`CLAUDE.md`](CLAUDE.md) (Korean).

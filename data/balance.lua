-- data/balance.lua
-- 공방 경제·감정·세척·용광로·자원·상납금 밸런스 수치. 로직 없음.

return {
    -- 생존 일수·초기 자금·내구도는 난이도별 (data/difficulties.lua)
    workshop = {
        storage_slots = 3,          -- 임시 거치대 칸 수 (Inventory "storage" — 방어구 교체 · 강화 대기 · 진열장 만석 때)
        -- 시작 지급 유물: 튜토리얼이 아닌 런은 진열장 cell 칸에 이 유물을 두고 시작한다 (무기 없이 밤을 맞는 소프트락 방지)
        starter_items = { { id = "flame_sword", grade = "common", cell = 12 } },
        -- 하루 정규 손님 daily_cap 명: 첫 free_visits 명은 아침에 무료로 찾아오고(작업대가 비어 있으면 저절로, 아니면 [손님 호출] 0 G),
        -- 그 뒤는 [손님 호출] 유료 — n 번째 유료 호출 = paid_costs[n] (목록보다 많으면 마지막 값). 할인(영구 스탯 · [공방 개조] 흥정)은 그 뒤에 빼고
        -- min_cost 아래로는 안 내려간다. daily_cap 을 다 부르면 [손님 호출]은 "5/5 마감" — 다음 날 아침 초기화.
        -- 돌발 이벤트 손님(Appraisal:present_special — is_special_visit)은 이 상한을 쓰지 않는다
        summon = {
            daily_cap = 5,
            free_visits = 1,
            paid_costs = { 50, 80, 120, 150 },  -- 2 · 3 · 4 · 5번째 손님 (2026-12-03 — 예전 100 + 40씩)
            min_cost = 50,
        },
    },

    -- 손님 유물: 결함 · 위조 여부는 그 모험가의 최근 거래 이력(전과 수)이 정한다 (data/customer_history.lua · systems/CustomerHistory)
    customer = {
        ask_ratio = 0.6,            -- 손님 제시가 = 성급 기본가(원형 가치 × 주장 등급 × 성급) × 이 비율 × 흥정
        forgery_discount = 0.9,     -- 위조를 들키면 진짜 등급 값에서 다시 × 0.9 (UV 결함 할인과 겹친다)
        honest_chance = 0.6,        -- 기준 정직도 — 난이도 · 계절의 honest_chance 가 이보다 낮으면 사기 확률이 그만큼 오른다
        contamination = { min = 25, max = 95 },   -- 오염도(%)
        grime_spots = { min = 6, max = 11 },
    },

    appraisal = {
        scan_radius = 30,           -- UV 렌즈 반경(px) = 돋보기 유리 반지름 (사람이 고른 크기 — 60 의 절반)
        flaw_reveal_ratio = 0.75,   -- 결함 표식이 렌즈 반경의 이 비율 안에 들어오면 발견
        scan_complete_ratio = 0.85, -- 스캔 커버리지가 이 이상이면 정밀 스캔 완료
        scrub_per_pixel = 0.07,     -- 문지른 거리 1px 당 오염도 감소(%p)
        clean_mult = 1.5,           -- 오염도 0% 달성 시 가치(판매가 · 기준 가치 · 일일 수익) 배율 — 화력에는 붙지 않는다 (방어구 스탯에는 붙는다)
    },

    -- UV 배터리 · 정화수 (0~100%)
    supplies = {
        start = 100,
        max = 100,
        -- 공짜 보충은 없다 — 기본은 [길드] 상점 구매뿐이고, 아침 보충 · 처치 드랍 · 보스 드랍은 공방 개조(보급 창고 · 전리품 수습)가
        -- 연다 (systems/Supplies · systems/Drops 가 이 기본값 + 개조 효과를 쓴다)
        morning_refill = 0,             -- 매일 아침 각각 +% (기본 0 — 보급 창고 refill_bonus)
        -- 소모량 (난이도 supply_mult 를 곱한다 — 어려움 x1.1 · 악몽 x1.2). 화면 문구는 실제 값(Appraisal)을 그대로 보여 준다
        uv_drain_per_second = 16.2,     -- 렌즈가 켜져 있는 동안(버튼 홀드) 초당 소모(%) — 예전 10.8 의 1.5배
        water_per_contamination = 0.54, -- 오염도 1%p 제거당 정화수 소모(%) — 10% 제거 = 5.4%, 완세척(100%) = 54% (예전의 1.5배)
        low_warning = 25,               -- 이 % 아래로 떨어지는 순간 경고(supplies:low — 토스트·경고음·게이지 맥동)
        drop_chance = 0,                -- 일반 몬스터 처치 시 UV 또는 정화수 드랍 확률 (기본 0 — 전리품 수습 supply_drop)
        drop_amount = 15,               -- 드랍 한 번의 보충량 %
        boss_drop = 0,                  -- 보스 처치 시 UV·정화수 각각 (기본 0 — 전리품 수습 boss_supply)
    },

    -- 결계 유지비 (던전 관리 길드): 매달 말일(every 일마다) 밤이 끝난 새벽에 징수. 미달 시 즉시 퇴거(파산).
    -- 금액 = amounts[달] × 난이도 tribute_mult × 그 달 계절의 tribute_mult(겨울, data/calendar.lua). 계약 기간 안의 날짜만 징수한다.
    -- amounts 보다 긴 계약이면 마지막 값에서 after_step 씩 더한다. 징수일(D-0) 낮에 그 밤 수입 없이 내므로(개편 패치 C) 첫 두 달은
    -- 800 · 2200 → 650 · 2000 으로 낮췄다 (밸런스 시뮬 — 첫 달 퇴거)
    tribute = {
        every = 10,
        amounts = { 650, 2000, 3400, 5300, 7800, 11800, 14800, 17800, 20800, 23800, 26800, 29800 },     -- 3 ~ 5달 완만하게 (패치 G 시뮬 — 30 · 40일 퇴거)
        after_step = 3000,
        warn_days_before = 1,           -- D-1 부터 상단 경고 배너
    },

    -- 연마석 (용광로 +2 이상 강화 재화): 밤 처치 드랍 · 보스·중간 보스 확정 · 길드 상점(하루 제한) · 길드 의뢰 보상.
    -- 강화 템포(하루 1~2회)를 정하는 재화라 무작위 드랍은 한 밤에 night_cap 개까지만 (보스·중간 보스 확정분은 제외, systems/Drops)
    stones = {
        start = 0,
        drop_chance = 0.003,            -- 일반 몬스터 처치 시
        elite_chance = 0.04,            -- 엘리트(data/enemies 의 elite = true) 처치 시
        night_cap = 1,                  -- 한 밤의 무작위 드랍 상한
        boss_drop = 1,                  -- 보스 처치 시 확정
    },

    -- 저주 유물의 밤마다 방벽 대가(피의 대가 · 피의 계약): 한 밤에 모두 합쳐 night_cap 까지만 깎인다 (systems/WorkshopEconomy —
    -- 상한을 넘긴 대가는 받지 않고, 계약 골드도 실제로 바친 만큼만). 상한은 HP 1 당 골드가 큰 계약부터 쓰고 단검은 맨 나중
    -- (CurseEffects.hp_for_gold 의 구독 우선순위 — 진열 순서와 무관). 새벽 무피해 보너스 판정에는 넣지 않는다.
    curse = { night_cap = 3 },

    -- 새벽 방벽 무피해 보너스: 그 밤에 방벽이 한 번도 피해를 입지 않았으면 새벽 정산(ui/DawnSummary · DayCycle)에서 지급
    dawn = { flawless_base = 5, flawless_per_day = 2 },      -- 골드 = base + per_day × 일차

    economy = {
        -- 10일(1개월)마다 골드 수입 +monthly_gold (기존 대비 — 1~10일 x1 · 11~20일 x1.2 · 21~30일 x1.4 …, 2026-12-03 사람이 정한 값):
        --   진열 수익 · 처치 골드 · 새벽 무피해 보너스 · 중간 보스 · 분기 군주 보상 · 저주 계약 · 무기 스킬 · 포탈 보상
        --   (매각 · 경매 · 돌발 용사 · 의뢰 보상은 그대로 — WorkshopEconomy:gold_growth)
        monthly_gold = 0.2,
        daily_income_ratio = 0.60,  -- 일일 수익 = 기본 판매가(원형 가치 × 감정 등급 × 결함) × 비율 (유료 손님 호출에 맞춰 0.25 → 0.40, 암시장 장물아비 제거 뒤 0.44, 공짜 UV · 정화수 보충을 없앤 뒤 0.47, 패치 G 유물 골드 효과 하향 뒤 0.60)
        -- 진열 수익 체감: 수익이 큰 유물 income_full 점까지는 전액, 그 밖의 유물은 income_tail_share 만 (systems/DayCycle —
        -- 진열장이 5x5 로 넓어진 후반에 골드가 눈덩이처럼 불어나지 않게, 진열품이 적은 초반은 그대로)
        income_full = 12,
        income_tail_share = 0.4,
        income_archetypes = { gold = true },     -- 진열 일일 수익을 내는 아키타입 (황금/상인만 — 그 밖의 유물은 수익 0, Item:has_income)
        kill_gold_mult = 0.45,      -- 밤 처치 골드 = 몬스터 gold(data/combat) × 이 배율 × 과부하 골드 배율 (감정·매매가 주 수입)
        -- 기준 가치(정가, systems/ItemValuation) = 성급 기본가 + 지금 강화 단계까지 기대 강화 비용 누적합
        --   기대 강화 비용(+N) = (골드 + 연마석 × stone_gold) / 기본 성공률 (data/forge.lua 의 levels — 난이도 · 개조 보정 없이)
        -- 일반 판매(작업대 [판매] · 처분) = 기준 가치 × sale_ratio. 길드 경매는 data/auction.lua 의 시세 비율
        stone_gold = 60,
        sale_ratio = 0.5,
        -- 아이템 단가 스케일: 원형 가치(data/items.lua · armors.lua 의 value) × 이 배율이 모든 값의 바탕 — 손님 제시가 · 기준 가치 ·
        -- 일일 수익 · 길드 상점 유물 값 (하루 손님 5명 · 유료 호출 100 G 부터에 맞춘 경제 규모)
        value_scale = 2,
    },
}

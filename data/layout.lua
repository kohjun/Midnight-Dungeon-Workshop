-- data/layout.lua
-- 화면 배치 (1280x720). 시스템(히트 판정·투사체 원점)과 UI 가 함께 참조하는 단일 출처. 로직 없음.
-- 공방 화면은 낮과 밤의 배치가 완전히 다르다:
--   day   : 왼쪽 55% 작업대(손님 카운터·감정·세척·용광로) / 오른쪽 45% = 위 보관함 4칸 + 아래 5x5 진열장·시너지 미리보기
--           (탭 없음 — 보관함에서 진열장으로 바로 끌어 놓는다. 길드 상점·길드 의뢰는 [길드] 창, 맡은 의뢰는 [의뢰] 핀 게시판)
--   night : 왼쪽 36% 확대 진열장 + 과부하 레버 / 오른쪽 64% 와이드 전투 레인(방벽·포탈)
-- 야간 전투(systems/Combat)는 night 좌표에서 돈다. field_scale = 이전 620px 레인 대비 넓어진 배율로,
-- 몬스터 크기·속도·범위 효과 거리·탄속에 곱해 밸런스를 그대로 유지한다.

return {
    screen = { w = 1280, h = 720 },   -- 논리 해상도 (전체화면에서는 core/Viewport 가 비율 유지 확대)
    top_bar = { x = 0, y = 0, w = 1280, h = 60 },
    grid_cols = 5,
    grid_rows = 5,
    grid_core = { row = 3, col = 3 },   -- 진열장 정중앙 칸 (systems/Grid.CORE — 밤 마력 도선이 여기서 바깥으로 점등된다)

    -- 상단 HUD (ui/Hud · ui/HudStatus): 철제·황동 이중 테두리 바. 왼쪽 = 상태 칩 3장 / 정중앙 = 큰 시계 (그 아래 [영업 마감]) / 오른쪽 = 메뉴 버튼 5개
    --   badge: 날짜·페이즈 배지 · ward: 방벽 내구도 · tribute: 결계 유지비 카드 · purse: 골드(gold) · 연마석(stones)
    --   gold / stones 의 cx, cy 는 골드·연마석 연출(동전 파티클)의 목표 지점이기도 하다
    -- 상태 칩: 전용 심볼(ui/HudSymbols) + 숫자 (ui/HudStatus), 정식 이름 · 뜻은 호버 툴팁(ui/HoverTooltip).
    -- gold · stones · uv · water 는 칩 안 한 쌍의 자리(호버 영역)와 가운데(cx, cy — 획득 연출이 날아드는 곳)
    hud = {
        -- 상단 정중앙 시계: [달력] 27 / 60 · [해/달] 낮 · 밤 한 줄 (큰 글자 — ui/HudStatus.badge)
        badge = { x = 506, y = 5, w = 268, h = 50 },
        -- 왼쪽부터 상태 칩 (UV 배터리 · 정화수는 HUD 에 없다 — 작업대 도구 타일 게이지)
        -- 한 줄 칩: [방패] 98% [게이지] · [인장] D-8 1120 · [금화] 골드 | [숫돌] 연마석 — 가운데 시계 왼쪽까지 빈틈없이 채운다
        ward = { x = 10, y = 7, w = 164, h = 46 },
        tribute = { x = 180, y = 7, w = 150, h = 46 },
        purse = { x = 336, y = 7, w = 162, h = 46 },
        gold = { x = 336, y = 7, w = 100, h = 46, cx = 386, cy = 30 },
        stones = { x = 436, y = 7, w = 62, h = 46, cx = 467, cy = 30 },
        dividers = { 782 },            -- 시계 | 메뉴 칸막이
    },
    -- 상납 경고 띠 (상단 바 바로 아래, D-1 / D-Day 낮)
    -- [영업 마감] 버튼 오른쪽 (왼쪽은 '나의 작업대' 간판 자리). 포탈 원정 낮에는 이 자리를 원정 예고 띠가 쓰고 경고는 그 툴팁 줄로
    tribute_warning = { x = 744, y = 61, w = 522, h = 18 },

    -- ── 낮 (영업) ──────────────────────────────────────────
    day = {
        workbench = { x = 14, y = 86, w = 692, h = 620 },
        -- 왼쪽 주인장 초상(portrait_*) ↔ 오른쪽 손님 모험가 초상(guest_*)이 대사를 사이에 두고 마주 본다
        customer_card = { x = 30, y = 106, w = 660, h = 122, portrait_x = 84, portrait_r = 40, text_x = 140, text_w = 378,
            guest_x = 500, guest_r = 40, guest_text_w = 296 },
        bench_slot = { x = 148, y = 238, w = 262, h = 262, item_size = 210 },
        appraisal_tag = { x = 420, y = 238, w = 270, h = 262 },
        hint_strip = { x = 30, y = 508, w = 660, h = 28 },
        furnace_section = { x = 30, y = 544, w = 660, h = 152 },
        furnace_slot = { x = 44, y = 556, w = 128, h = 128, item_size = 70 },   -- item_size: 모루 작업면에 얹힌 유물 (art.anvil)
        furnace_info = { x = 188, y = 554, w = 300, h = 132 },

        panel = { x = 718, y = 86, w = 548, h = 620 },
        -- 위: 주인공 4부위 장비창(왼쪽 — 무기 · 투구 · 갑옷 · 신발) + 임시 거치대(오른쪽, 칸 수는 balance.workshop.storage_slots).
        -- ui/HeroEquipView · ui/Slots ("hero" / "storage" 영역). hero_title · hero_stats 는 주인공 툴팁이 뜨는 줄
        storage_section = { x = 732, y = 98, w = 520, h = 150 },
        hero_slots = { x = 748, y = 124, size = 64, gap = 6, item_size = 50 },
        storage_slots = { x = 1040, y = 124, size = 64, gap = 6, item_size = 50, max_cols = 4 },   -- 한 줄 최대 4칸, 넘치면 아랫줄
        hero_title = { x = 744, y = 100, w = 282, h = 22 },
        hero_stats = { x = 744, y = 210, w = 282, h = 30 },
        rack_title = { x = 1036, y = 100, w = 212, h = 22 },
        -- 아래: 5x5 진열장 + 시너지 미리보기 띠
        grid_section = { x = 732, y = 256, w = 520, h = 440 },
        grid = { x = 811, y = 288, cell = 70, gap = 3, item_size = 54 },
        -- 낮 웨이브 제보 배지 (ui/WaveIntelView — 작업대 위 '나의 작업대' 간판 왼쪽, 호버 = 예상 구성 툴팁)
        wave_intel = { x = 18, y = 63, w = 274, h = 24 },
    },

    -- ── 밤 (방어) ──────────────────────────────────────────
    night = {
        grid_panel = { x = 14, y = 86, w = 444, h = 620 },
        grid = { x = 30, y = 112, cell = 80, gap = 3, item_size = 64 },
        lever_panel = { x = 30, y = 536, w = 412, h = 160 },
        lane = { x = 470, y = 86, w = 796, h = 620 },
        wall = { x = 470, y = 86, w = 100, h = 620 },    -- 방벽 충돌선 = 오른쪽 끝 (공방 건물 오른쪽 벽면, data/art.lua 의 buildings)
        horizon_y = 340,                -- 하늘과 땅의 경계 (= 밤 레인 배경의 돌길 윗선, data/art.lua 의 night_lane.road_y) — 하늘 41% : 땅 59%
        field = { y = 372, h = 180 },   -- 몬스터가 걷는 돌길 (스폰 Y 범위, 포탈 아치 중심 = 띠 가운데)
        field_scale = 1.27,
        sprite_scale = 1.35,            -- 그림만 더 크게 (충돌 반경·밸런스와 무관)
        portal = { x = 1170, size = 270 },  -- 포탈 아치 중심 x · 그림 높이 (몬스터는 이 x, 보행 띠 안에서 나온다)
        -- 실시간 딜미터 (ui/DamageMeterView — [피해] 버튼 · G): 레인 하늘, 중간 보스 체력 바 아래 · 연쇄 카운터 왼쪽 (rows = 보이는 줄 수)
        meter = { x = 690, y = 182, w = 320, h = 186, rows = 6 },
    },

    buttons = {
        -- 손님 카운터: 같은 자리에 상황별 버튼 하나만 보인다 (빈 작업대 / 손님 유물 / 내 유물)
        buy = { x = 550, y = 114, w = 132, h = 48 },
        sell = { x = 550, y = 114, w = 132, h = 48 },
        summon = { x = 550, y = 140, w = 132, h = 54 },        -- 빈 작업대: [손님 호출 N G] 하나만 (가운데)
        dismiss = { x = 550, y = 170, w = 132, h = 48 },
        stash = { x = 550, y = 170, w = 132, h = 48 },
        uv = { x = 30, y = 238, w = 108, h = 128 },
        brush = { x = 30, y = 372, w = 108, h = 128 },
        scroll = { x = 558, y = 458, w = 120, h = 34 },          -- 감정 꼬리표 아래 줄 (오염도 게이지 아래)
        history = { x = 432, y = 458, w = 120, h = 34 },        -- 손님 유물: [이력 · 전과 N]
        catalyst = { x = 432, y = 458, w = 120, h = 34 },       -- 작업대의 내 무기: [촉매 N] (손님 유물이 아니라 [이력]과 겹치지 않는다)
        forge = { x = 504, y = 578, w = 172, h = 54 },
        -- 상단 바 (오른쪽 구역): 메뉴 버튼 5개 · [영업 마감]은 정중앙 시계 바로 아래
        guild = { x = 790, y = 10, w = 84, h = 40 },
        quests = { x = 880, y = 10, w = 84, h = 40 },
        compendium = { x = 970, y = 10, w = 84, h = 40 },
        upgrades = { x = 1060, y = 10, w = 104, h = 40 },
        settings = { x = 1170, y = 10, w = 96, h = 40 },
        -- [영업 마감]: 상단 정중앙 시계 바로 아래 (낮에만 — 밤에는 숨긴다) — 유지비 경고 띠 · 포탈 예고 띠는 양옆
        start_night = { x = 542, y = 60, w = 196, h = 39 },
        -- D-0 낮 [유지비 납부] (ui/TributeButtons — 그날 아직 안 냈을 때만): '나의 작업대' 간판과 [영업 마감] 사이
        pay_tribute = { x = 424, y = 63, w = 114, h = 32 },
        -- 밤 전투 배속 토글 (전투 레인 오른쪽 위)
        speed = { x = 1150, y = 93, w = 108, h = 30 },          -- 배속 세그먼트 틀 전체 (Tab 순환 숨은 버튼 · ui/SpeedToggle)
        speed_1 = { x = 1150, y = 93, w = 54, h = 30 },         -- [x1 | x2] 각 칸
        speed_2 = { x = 1204, y = 93, w = 54, h = 30 },
        meter = { x = 1150, y = 147, w = 108, h = 26 },          -- 밤: [피해] 딜미터 토글 (G — 배속 틀 · "Esc 일시정지" 안내 아래)
        -- 밤 과부하 레버 (레버 패널 안)
        overclock = { x = 42, y = 548, w = 130, h = 136 },
        -- '스승의 흔적' 캠페인의 [수기 N/6 · 봉인진 N/4] (ui/MasterJournalModal 을 연다, ui/TraceButtons):
        -- 낮 = 오른쪽 진열장 머리줄 오른쪽 (진열장 제목 글자 뒤) · 밤 = 전투 레인 왼쪽 위 — 새벽 진행 막대 글자와
        -- 가운데 위쪽 중간 보스 체력 바 상자(ui/MidBossView)보다 아래, 중간 보스 출현 배너보다 위
        journal = { x = 1046, y = 261, w = 198, h = 25 },
        journal_night = { x = 482, y = 152, w = 198, h = 22 },
        elite_portal = { x = 744, y = 61, w = 536, h = 18 },       -- 심연 무한 모드 정예 결전 띠 (숨은 버튼 = portal.notice 자리)
    },

    -- 퇴거 경고 창 (ui/EvictionModal — D-0 결계 유지비가 모자란 채 [영업 마감]): 머리 · 숫자 칩 세 줄 · [자금 마련] [퇴거 확정]
    eviction = { x = 380, y = 190, w = 520, h = 330, button_w = 200, button_h = 48 },
    -- 손님 [이력] 장부 (ui/CustomerHistoryModal): 머리 · 칩 줄 · 최근 10회 표 (table_y = 창 위에서 표까지, row_h = 줄 높이)
    history = { x = 330, y = 86, w = 620, h = 560, table_y = 122, row_h = 36 },
    -- 무기 3성 분기 2택1 (ui/EvolutionBranchModal): 위 무기 그림 · 제목 · 카드 2장
    evolution = { x = 250, y = 70, w = 780, h = 580, item_y = 70, title_y = 120, sub_y = 168,
        card = { y = 206, w = 320, h = 320, gap = 40 }, hint_y = 542 },

    -- '스승의 흔적' 수기 창 (ui/MasterJournalModal): 양피지 — 왼쪽 위 봉인진 상자 · 그 아래 수기 6편 목록 · 오른쪽 본문
    --   x 기준 오프셋(list_x · detail_x)과 y 기준 오프셋(array_top · list_top · page_top · text_top)은 창 왼쪽 위 기준
    journal = { x = 130, y = 58, w = 1020, h = 620, list_x = 40, list_w = 300, array_top = 96, array_h = 86, list_top = 196,
        card_h = 50, card_gap = 7, detail_x = 384, detail_w = 596, page_top = 96, text_top = 150, close_w = 200, close_h = 44 },

    -- 튜토리얼 안내 띠 후보 자리 (ui/TutorialView): 앞에서부터 스포트라이트 영역과 겹치지 않는 첫 자리 (모두 겹치면 첫 자리)
    -- 튜토리얼 안내 카드 (ui/TutorialView): 화면 가운데 — 강조 영역과 겹치면 다음 후보 (가운데 위 · 아래 · 오른쪽 · 왼쪽).
    -- 머리줄(진행도 · 제목) header_h · 본문 · 아랫줄([다음] [건너뛰기] 또는 직접 해 보라는 안내) footer_h, 안쪽 여백 pad
    tutorial_banners = {
        skip_w = 108, button_h = 36, line_height = 1.32, pad = 18, header_h = 58, footer_h = 54,
        day = { { x = 340, y = 236, w = 600, h = 240 }, { x = 340, y = 92, w = 600, h = 240 }, { x = 340, y = 462, w = 600, h = 240 },
            { x = 706, y = 236, w = 560, h = 240 }, { x = 30, y = 236, w = 600, h = 240 } },
        night = { { x = 560, y = 136, w = 600, h = 230 }, { x = 24, y = 170, w = 430, h = 320 },
            { x = 882, y = 190, w = 384, h = 300 } },          -- 새벽 정산창(dawn_summary X 410~870) 오른쪽
    },

    -- 인트로 오른쪽 위 [건너뛰기] (states/IntroState)
    intro_skip = { right = 1252, cy = 22, pad = 8, font = { role = "ui", size = 15 }, alpha_min = 0.30, alpha_max = 0.95, blink_speed = 2.6 },   -- 인트로 오른쪽 위 깜빡이는 "ESC로 건너뛰기" (ui/IntroSkipHint — 위 검은 띠 가운데 높이)

    -- 새벽 방어 정산 결과창 (ui/DawnSummary): 밤 화면 가운데, 위 상단 바는 밝게 둔다
    --   graph = [다음 날로] 위 [피해 그래프] 버튼 · detail = 그 그래프 판 (ui/DamageMeterView — 열려 있어도 Space · [다음 날로]만 넘긴다)
    dawn_summary = { x = 410, y = 140, w = 460, h = 420, button_w = 260, button_h = 48, graph_w = 220, graph_h = 34, graph_gap = 8,
        detail = { x = 230, y = 70, w = 820, h = 372 } },        -- [피해 그래프] 분석판 (ui/NightSummaryView — [정산으로] 버튼 위까지)
    -- 돌발 용사 매입 제안 (ui/SpecialBuyerModal)
    special_buyer = { x = 340, y = 150, w = 600, h = 400, button_w = 220, button_h = 46,
        tip = { x = 954, y = 150 } },             -- 유물에 올렸을 때 정보 (창 오른쪽 옆)

    -- 무기 흡수 재료 고르기 (ui/AbsorbSelect): 낮 손님 카운터 자리의 판 — 기준 무기 · 게이지 미리 보기 · 오른쪽 버튼 세 줄
    absorb_select = { x = 24, y = 96, w = 672, h = 136, icon = 100, button_w = 158, button_h = 34, button_gap = 6 },

    -- 공용 모달 (상납 직후 길드 상점 · 영구 강화 · 시스템 메뉴)
    modal = { x = 240, y = 84, w = 800, h = 572, row_top = 92, row_h = 64, row_gap = 6,
        button_w = 150, button_h = 40, footer_h = 44, footer_w = 220 },

    -- 그레이븐 던전 관리 길드 창 (ui/GuildModalView — 상단 [길드] · [의뢰] · [공방 개조] 버튼과 아침 자동 오픈이 같은 창의 탭을 연다):
    --   counter : 왼쪽 카운터 구역(약 33% — 접수원 엘리나 · 이름표 · 말풍선, ui/GuildClerkView) / tabs : 오른쪽 위 큰 탭 3개 /
    --   header : 탭 아래 보유 골드 · 연마석 · "N일 / M일" · 다음 결계 유지비 / body : 탭 내용 (의뢰 3카드 · 상점 카드 · 개조 트리)
    --   tree : 개조 트리 노드 열 · 행 간격과 반지름 (data/upgrades.lua 의 pos) / detail : 트리 오른쪽 노드 상세 · [개조]
    guild = { x = 86, y = 50, w = 1108, h = 634, title_y = 60,
        counter = { x = 104, y = 106, w = 362, h = 562 },
        tabs = { x = 484, y = 106, w = 692, h = 46, gap = 8 },
        header = { x = 484, y = 158, w = 692, h = 30 },          -- [길드 상점] 탭만: 골드 · 연마석 · 날짜 · 유지비 줄
        refresh = { x = 484, y = 162, w = 692, h = 84 },         -- [길드 의뢰] 탭: DAY 갱신 패널 (ui/GuildRefreshPanel)
        body = { x = 484, y = 194, w = 692, h = 474 },
        close = { x = 1082, y = 60, w = 98, h = 36 },
        strip_h = 40, strip_gap = 6, card_gap = 12, button_h = 38,
        -- [길드 상점] 진열 선반: 품목 칸 shelf(한 줄 4칸) · 그 아래 고른 품목 안내판 counter (ui/GuildShopTab)
        shelf = { x = 484, y = 222, w = 692, h = 214, slot_gap = 12, plank_h = 22 },
        shop_counter = { x = 484, y = 448, w = 692, h = 220 },
        -- [경매장] 탭 (ui/GuildAuctionTab): 세션 전 = 탭 정중앙 안내판(hero — ui/GuildAuctionHero) + 그 안 큰 [경매 시작](start) /
        -- 세션 중 = 위 남은 시간 띠(top) · 매물 줄(row — 위에서부터 max_listings 줄)
        auction = { top = { x = 484, y = 162, w = 692, h = 66 }, hero = { x = 560, y = 166, w = 540, h = 494 },
            start = { x = 680, y = 546, w = 300, h = 58 },
            row = { x = 484, y = 240, w = 692, h = 78, gap = 7 }, button_w = 176,
            tip = { x = 135, y = 118 } } },       -- 가리킨 매물 정보 (ui/AuctionTooltip — 왼쪽 카운터 위, 매물 줄 · 버튼을 가리지 않는다)

    -- 공방 개조 설계도 창 (ui/UpgradeTreeModal — [공방 개조] 버튼이 길드를 거치지 않고 바로 연다): 왼쪽 가지뻗기 트리 · 오른쪽 상세
    upgrade_tree = { x = 50, y = 50, w = 1180, h = 634, title_y = 60,
        header = { x = 80, y = 108, w = 1120, h = 26 },
        close = { x = 1118, y = 60, w = 98, h = 36 },
        -- 열 0~7 · 행 0~8 (34노드 — 열 3 = 기초 정비). zones = 갈래 영역 상자(왼쪽 · 오른쪽 x · 폭, 행 중심 위 top · 아래 bottom 여백)
        -- 와 바깥쪽 갈래 이름 칸 폭 label_w
        tree = { x = 130, y = 150, col = 92, row = 54, radius = 19, tick = 7,
            zones = { left = { x = 64, w = 314 }, right = { x = 494, w = 408 }, top = 22, bottom = 30, label_w = 66 } },
        detail = { x = 906, y = 146, w = 300, h = 508 }, hint_y = 646, button_h = 40 },

    -- 점진적 해금 안내 (ui/UnlockNotice): clerk = 엘리나 안내 창(2 · 3일차 아침 — 왼쪽 counter 에 엘리나) · card = 짧은 카드(1일차 밤)
    unlock_notice = { clerk = { x = 190, y = 130, w = 900, h = 460 }, counter = { x = 212, y = 152, w = 300, h = 416 },
        card = { x = 340, y = 200, w = 600, h = 300 }, title_y = 46, confirm = { w = 220, h = 46 } },

    -- 강화 돌파 각성 3택1 (ui/ForgeAwakenModal — +5 · +8 · +10): 다크 판타지 카드 3장 (card 크기 · 간격 · 위쪽 y)
    awaken = { x = 150, y = 60, w = 980, h = 600, item_y = 52, title_y = 90, sub_y = 134, card = { w = 290, h = 380, gap = 24, y = 162 },
        hint_y = 560 },

    -- 수락한 의뢰 핀 게시판 (ui/AcceptedQuestBoardView — [의뢰] 버튼): 어두운 목재 틀 · 코르크/판자 바탕 · 핀으로 꽂힌 의뢰서
    quest_board = { x = 150, y = 56, w = 980, h = 620, title_y = 66,
        cork = { x = 182, y = 116, w = 916, h = 500 },
        card = { w = 380, h = 470, gap = 36, top = 136, tilt = 0.022 },     -- 보상은 한 행에 하나 (3장일 때도 [납품] 위에 들게)
        close = { x = 1018, y = 66, w = 98, h = 36 },
        guild = { x = 182, y = 628, w = 240, h = 40 }, button_h = 40 },

    -- 유물 도감 (ui/CompendiumModal): 아키타입별 한 줄(기본 유물 → 특수 유물) · 오른쪽 상세 · 아래 엔딩 수집 두 줄
    --   (ui/CompendiumEndings — 첫 줄 일반 엔딩 3종 / 둘째 줄 '스승의 흔적' 엔딩 2종 + 진엔딩 훈장).
    --   endings_y = "엔딩 수집" 머리글 줄, 카드는 그 아래 ending_top · 둘째 줄은 첫 줄 아래 ending_row_gap (사이에 캠페인 머리글)
    compendium = { x = 70, y = 46, w = 1140, h = 628, grid_x = 24, grid_y = 80, label_w = 128, cell = 58, gap = 8,
        row_h = 66, detail_x = 848, detail_w = 268, detail_h = 500, endings_y = 348, ending_top = 24, ending_h = 72,
        ending_gap = 14, ending_row_gap = 30, close_w = 200, close_h = 44 },

    -- 환경 설정 모달 행 (공용 모달 창 안)
    settings = { row_top = 74, row_h = 50, label_x = 40, label_w = 190, control_x = 240, control_w = 520,
        option_h = 34, option_gap = 8, step_w = 40 },

    tooltip = { width = 300, padding = 12, offset = 18 },

    -- 포탈 원정 결투장 (states/PortalBattleState · ui/PortalHudView — 이동 바닥은 data/portal_combat.lua 의 arena.bounds)
    --   hero_panel : 왼쪽 위 주인공 HP · 4부위 내구도 · 과부하 각성 / boss_bar : 가운데 위 보스 이름 · HP · 보호막 · 원정 날짜
    --   skill_bar  : 바닥 아래 12% 여백의 조작 · 스킬 바 (LMB · RMB · Space · Q · E · R) / message_y : 화면 가운데 안내
    portal = {
        hero_panel = { x = 14, y = 12, w = 360, h = 104 },
        boss_bar = { x = 400, y = 12, w = 480, h = 78 },
        skill_bar = { y = 644, slot_w = 74, slot_h = 64, gap = 8 },
        message_y = 238,
        result = { x = 380, y = 180, w = 520, h = 300 },
        notice = { x = 744, y = 61, w = 536, h = 18 },            -- [영업 마감] 버튼 오른쪽
        style = { x = 1206, y = 70, radius = 44 },                -- 오른쪽 위 스타일 등급 배지 (ui/PortalStyleBadge)
        pause_y = 140,                                            -- 배지 아래 "ESC 일시정지"
        stamp = { x = 872, y = 214, radius = 62, tilt = -0.16, at = 0.35, drop = 0.18 },   -- 결과 창 등급 도장 (ui/PortalResultView)
    },

    -- 타이틀: 왼쪽 위 로고 · 그 아래 세로 메뉴 한 줄 (오른쪽은 배경 그림)
    title = {
        logo = { cx = 330, y = 58, w = 560 },
        menu = { x = 96, y = 312, w = 420, h = 48, gap = 6 },
        press_y = 540,
        hint_y = 684,
    },

    -- 난이도(계약) 선택
    -- 난이도 계약서: 어두워진 타이틀 배경 위로 양피지가 위에서 아래로 펼쳐진다 (카드 3장 + 서명란)
    difficulty = {
        parchment = { x = 56, y = 26, w = 1168, h = 662 },
        title_y = 38,
        -- 계약 카드: 줄마다 가운데 정렬 (줄별 카드 수는 data/difficulties.lua 의 rows — 한 줄 5열, 세로로 긴 계약 증서)
        cards = { w = 208, gap = 14, rows = { { y = 116, h = 402 } } },
        endless_y = 528,                                    -- 심연 무한 모드 최고 기록 한 줄 (systems/Progress.best_endless_day)
        notice_y = 566,
        hint_y = 594,
        back = { x = 92, y = 622, w = 184, h = 44 },
        replay = { x = 916, y = 622, w = 272, h = 44 },     -- [튜토리얼 다시 보기] 토글 (오른쪽 아래, [뒤로]와 대칭)
        open_all = { x = 596, y = 622, w = 304, h = 44 },   -- [1일차부터 모든 기능 열기] 토글 (튜토리얼 토글 왼쪽)
    },

    -- 결과 화면
    gameover = {
        meta_button = { x = 520, y = 600, w = 240, h = 40 },
        meta_pair = { x = 330, y = 600, w = 260, h = 40 },        -- 계약 승리: [영구 능력치 강화] · [심연 무한 모드 이어하기] 나란히
        endless_button = { x = 610, y = 600, w = 340, h = 40 },
    },
}

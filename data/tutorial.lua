-- data/tutorial.lua
-- 첫 런 튜토리얼(낮 → 첫 밤 → 새벽 정산 완전판): 첫 손님 · 단계별 스포트라이트 대상 · 잠금 규칙. 로직 없음.
-- 튜토리얼 런은 1 · 2 · 3일차 점진적 해금으로 진행한다 (systems/RunUnlock): 1일차는 핵심 루프만 — 길드 의뢰 · 상점 · 경매장 ·
-- [의뢰] 게시판은 2일차 아침, 방어구 · 주인공 장비창 · 공방 개조는 3일차 아침에 길드 접수원 엘리나의 안내 창(ui/UnlockNotice)이 설명한다.
--   낮: ① 상단 상태(가운데 시계 · 방벽 · 골드 · 연마석) ② 결계 유지비와 10일 주기(마물 체력 · 골드 수입 상승) ③ 상단 메뉴 바
--       ④ 작업대 · 보관함 · 2x2 진열장 세 구역 ⑤ 첫 손님 UV 감정 ⑥ 할인 매입 · [이력] · [바로 매입] ⑦ 브러시 세척 · 보급 주의
--       ⑧ 용광로(95% · 연마석 · 파괴 · +5/+8/+10 각성 · 유물 강화 불가) ⑨ [자동 배치] ⑩ 3분류 배치 · 흡수 ⑪ 오늘 밤 제보
--       ⑫ [영업 마감] · 하루 손님 5명과 호출 비용
--   밤: ⑬ 공명 진열장 · 증폭기 ⑭ 사거리 한계선 · 문을 나서는 근접 주인공 ⑮ 과부하 레버 ⑯ 배속 · [피해] · 몬스터 툴팁 · 설정
--       (⑬~⑯ 은 읽는 동안 전투 정지) → ⑰ 첫 밤 방어(새벽 막대) → ⑱ 새벽 정산([피해 그래프] · Space / [다음 날로])  (모두 18단계)
-- highlight: "button:<id>" | "slot:<area>" | "area:<name>" | "hud:badge|ward|tribute|purse"
--   area = grid · workbench · storage · counter · tag · furnace · lever · lane · intel(웨이브 제보 배지) · range(밤 사거리 한계선) ·
--   hero(레인의 주인공) · dawn_bar(새벽 막대) · dawn(새벽 정산창) — 사각형은 ui/TutorialView 의 AREAS.
--   ui/TutorialView 가 그 영역만 스포트라이트로 뚫고 나머지 화면은 반투명 암막으로 덮는다 (dim = false 면 암막 없이 테두리만).
--   클릭은 막지 않는다. 안내 카드는 강조 영역과 겹치지 않는 자리(LAYOUT.tutorial_banners)에 놓는다.
-- 단계 안내 문구는 data/locales/<언어>/game.lua 의 tutorial.steps.<id> — {address} 는 호칭, {rate} · {gold} · {wear} 는 이 계약의
--   과부하 연사 · 골드 · 마모 배율, {costs} 는 유료 손님 호출 비용 목록(data/balance.lua 의 summon.paid_costs)으로 치환된다.
-- complete_on: 이 이벤트가 오면 단계 완료 (condition 이 있으면 systems/Tutorial.lua 의 판정 함수도 통과해야 함).
--   이후 단계의 완료 이벤트가 먼저 오면 그 단계까지 건너뛴다. info = true: 안내 카드의 [다음](Tutorial:next)으로 넘어간다.
-- pause = true: 이 단계가 떠 있는 동안 밤 전투를 멈춘다 (RunState — 읽고 [다음]을 누르면 재개).

return {
    first_customer_step = "scan",          -- 이 단계가 시작될 때 첫 손님이 온다 (그 전 HUD · 메뉴 · 구역 안내 동안은 빈 작업대)
    first_customer = {
        proto = "flame_sword", grade = "rare", claimed_grade = "rare", flaw = "crack", adventurer = "bern",
        flaw_mark = { x = 0.05, y = -0.22 }, contamination = 65, uv_discount = 0.3,
        grime = {
            { x = -0.15, y = -0.25, r = 0.14 }, { x = 0.12, y = 0.05, r = 0.16 },
            { x = -0.05, y = 0.3, r = 0.12 }, { x = 0.2, y = -0.35, r = 0.1 },
        },
    },

    steps = {
        -- 낮 ① 상단 상태 ② 결계 유지비 · 10일 주기
        { id = "hud_status", info = true, complete_on = "tutorial:next", highlight = { "hud:badge", "hud:ward", "hud:purse" } },
        { id = "hud_tribute", info = true, complete_on = "tutorial:next", highlight = { "hud:tribute" } },
        -- ③ 상단 메뉴 바
        { id = "menu_bar", info = true, complete_on = "tutorial:next",
            highlight = { "button:guild", "button:quests", "button:compendium", "button:upgrades", "button:settings" } },
        -- ④ 공방 세 구역
        { id = "areas", info = true, complete_on = "tutorial:next", highlight = { "area:workbench", "area:storage", "area:grid" } },
        -- ⑤ 첫 손님 · UV 감정 ⑥ 할인 매입 · 손님 이력
        { id = "scan", complete_on = "appraisal:flaw_revealed", highlight = { "area:counter", "button:uv", "slot:bench" } },
        { id = "buy", complete_on = "appraisal:item_bought", highlight = { "button:buy", "button:history", "area:tag" } },
        -- ⑦ 브러시 세척 · 보급 주의
        { id = "clean", complete_on = "appraisal:cleaned", highlight = { "button:brush", "slot:bench", "button:uv" } },
        -- ⑧ 용광로 강화
        { id = "forge_info", info = true, complete_on = "forge:resolved", highlight = { "area:furnace" } },
        -- ⑨ [자동 배치] → ⑩ 배치 규칙 · 흡수 → ⑪ 오늘 밤 제보 → ⑫ [영업 마감]
        { id = "stash", complete_on = "inventory:changed", condition = "grid_not_empty", highlight = { "button:stash", "area:grid" } },
        { id = "place", info = true, complete_on = "tutorial:next", highlight = { "area:storage", "area:grid" } },
        { id = "wave_intel", info = true, complete_on = "tutorial:next", highlight = { "area:intel" } },
        { id = "night", complete_on = "phase:night_started", highlight = { "button:start_night" } },
        -- 밤 ⑬~⑯ (읽는 동안 전투 정지)
        { id = "night_grid", info = true, pause = true, complete_on = "tutorial:next", highlight = { "area:grid" } },
        { id = "night_range", info = true, pause = true, complete_on = "tutorial:next", highlight = { "area:range", "area:hero" } },
        { id = "night_lever", info = true, pause = true, complete_on = "tutorial:next", highlight = { "area:lever" } },
        { id = "night_speed", info = true, pause = true, complete_on = "tutorial:next",
            highlight = { "button:speed", "button:meter", "area:lane", "button:settings" } },
        -- ⑰ 첫 밤 방어 → ⑱ 새벽 정산 (확인하면 끝)
        { id = "defend", complete_on = "dawn:summary_opened", dim = false,
            highlight = { "area:dawn_bar", "button:speed", "button:overclock" } },
        { id = "dawn", complete_on = "dawn:tallied", dim = false, highlight = { "area:dawn" } },
    },

    -- 행동별로 잠기는 단계 (튜토리얼이 막히지 않도록 최소한만 잠근다)
    locks = {
        new_customer = { "hud_status", "hud_tribute", "menu_bar", "areas", "scan", "buy", "clean" },
        sell = { "hud_status", "hud_tribute", "menu_bar", "areas", "scan", "buy", "clean", "forge_info", "stash", "place" },
        forge = { "hud_status", "hud_tribute", "menu_bar", "areas", "scan", "buy", "clean" },
        start_night = { "hud_status", "hud_tribute", "menu_bar", "areas", "scan", "buy", "clean", "forge_info", "stash", "place",
            "wave_intel" },
    },
}

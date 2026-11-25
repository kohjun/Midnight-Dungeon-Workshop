-- data/controls.lua
-- 키/마우스 바인딩. 키 이름은 LÖVE KeyConstant 기준. 로직 없음.

return {
    keys = {
        confirm = { "space", "return", "kpenter" },
        back = { "escape" },
        retry = { "r" },
        tool_uv = { "1" },
        tool_brush = { "2" },
        buy = { "3" },
        forge = { "4" },
        phase_action = { "space" },     -- 낮: 영업 마감(밤 시작) / 밤: 과부하 레버 토글
        start_night = { "n" },
        overclock = { "o" },
        speed_toggle = { "tab" },       -- 밤: 전투 배속 1x → 2x → 3x
        damage_meter = { "g" },         -- 밤: 실시간 딜미터 열기 · 닫기 (ui/DamageMeterView)
        summon = { "r" },               -- 낮: [손님 호출] (작업대가 비었을 때만 — 손님이 있으면 안내만, 결과 화면의 retry 와 다른 상태)
        replay_tutorial = { "f6" },     -- 난이도 계약서: [튜토리얼 다시 보기] 토글 (서명란이 글자를 받으므로 F 키)
        open_all = { "f7" },            -- 난이도 계약서: [1일차부터 모든 기능 열기] 토글 (systems/RunUnlock)
        difficulty_1 = { "f1" },        -- 계약서 카드 F1~F5 (data/difficulties.lua 의 order 순서)
        difficulty_2 = { "f2" },
        difficulty_3 = { "f3" },
        difficulty_4 = { "f4" },
        difficulty_5 = { "f5" },
        -- 포탈 원정 결투 (states/PortalBattleState): 방향키 8방향 이동 · Space 짧은 회피(구르기) · X/좌클릭 공격 ·
        -- C/우클릭 방어(저스트 가드) · A 무기 스킬 · S 갑옷 스킬 · D 과부하 각성 (Q / E / R 도 같은 스킬)
        portal_up = { "up" },
        portal_down = { "down" },
        portal_left = { "left" },
        portal_right = { "right" },
        portal_roll = { "space" },
        portal_attack = { "x" },
        portal_block = { "c", "lshift", "rshift" },
        portal_q = { "a", "q" },
        portal_e = { "s", "e" },
        portal_r = { "d", "r" },
        portal_ultimate = { "f", "v" },     -- 공명 필살기 (게이지 100%, HUD F 칸 클릭도)
    },
    mouse = {
        confirm = { 1 },   -- 1 = 좌클릭
        primary = { 1 },
        cancel = { 2 },    -- 2 = 우클릭 (도구 해제)
        portal_attack = { 1 },
        portal_block = { 2 },
    },
    -- 버튼 모서리에 표시하는 키 힌트 (버튼 id → 표기)
    hints = {
        uv = "1", brush = "2", buy = "3", forge = "4", summon = "R",
        start_night = "Space", overclock = "Space", settings = "Esc", speed = "Tab", meter = "G",
    },
    -- 포탈 결투 스킬 바 · 툴팁에 보이는 키 (ui/PortalHudView · PortalText)
    portal_keys = { attack = "X", block = "C", roll = "Space", q = "A", e = "S", r = "D", ultimate = "F" },
}

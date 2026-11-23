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
        summon = { "r" },               -- 낮: [손님 호출] (작업대가 비었을 때만 — 손님이 있으면 안내만, 결과 화면의 retry 와 다른 상태)
        replay_tutorial = { "f6" },     -- 난이도 계약서: [튜토리얼 다시 보기] 토글 (서명란이 글자를 받으므로 F 키)
        difficulty_1 = { "f1" },        -- 계약서 카드 F1~F5 (data/difficulties.lua 의 order 순서)
        difficulty_2 = { "f2" },
        difficulty_3 = { "f3" },
        difficulty_4 = { "f4" },
        difficulty_5 = { "f5" },
        -- 포탈 원정 결투 (states/PortalBattleState): WASD(방향키 보조) 8방향 이동 · Space 구르기 · J/좌클릭 공격 ·
        -- Shift/우클릭 방어 · Q / E / R 스킬
        portal_up = { "w", "up" },
        portal_down = { "s", "down" },
        portal_left = { "a", "left" },
        portal_right = { "d", "right" },
        portal_roll = { "space" },
        portal_attack = { "j" },
        portal_block = { "lshift", "rshift" },
        portal_q = { "q" },
        portal_e = { "e" },
        portal_r = { "r" },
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
        start_night = "Space", overclock = "Space", settings = "Esc", speed = "Tab",
    },
}

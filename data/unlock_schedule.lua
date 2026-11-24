-- data/unlock_schedule.lua
-- 1 · 2 · 3일차 점진적 해금 (systems/RunUnlock — 처음 플레이 · 튜토리얼 런, 그리고 계약서의 [1일차부터 모든 기능 열기]를
-- 끈 런). 로직 없음, 기능 이름 · 안내 문구는 로케일 unlock.*.
--   features[id] = { day, at } — 그 일차의 at("morning" = 아침(낮이 시작될 때) · "night" = 그날 밤이 시작될 때)에 열린다.
--     overclock = 밤 과부하 레버 · guild = [길드] 창(길드 의뢰 + 길드 상점) · quests = [의뢰] 핀 게시판
--     gear = 방어구 손님 + 주인공 4부위 장비창 · upgrades = [공방 개조] 설계도 창
--   notices = 해금 안내 팝업 (ui/UnlockNotice) — 그 묶음의 기능이 모두 열린 뒤 한 번. clerk = true 면 길드 접수원 엘리나가 안내한다
--     (대사 로케일 clerk.<line>). 1일차 밤 과부하 레버는 엘리나 없이 짧은 카드로 (튜토리얼 런은 튜토리얼 단계가 대신 안내한다)
--   day1_supply_floor = 길드 상점이 닫혀 있는 동안 UV 배터리 · 정화수가 이 % 아래로는 줄지 않는다 (1일차 소프트락 방지 —
--     시작은 100% 충전, systems/Supplies)
--   모든 기능이 열린 런(숙련자 토글 · 이어하기 버전 8 이하 저장 · 개발 실행 --portal · 밸런스 시뮬)에는 해금도 안내도 없다.

return {
    order = { "overclock", "guild", "quests", "gear", "upgrades" },
    features = {
        overclock = { day = 1, at = "night" },
        guild = { day = 2, at = "morning" },
        quests = { day = 2, at = "morning" },
        gear = { day = 3, at = "morning" },
        upgrades = { day = 3, at = "morning" },
    },
    notices = {
        { id = "overclock", features = { "overclock" }, clerk = false, icon = "flame" },
        { id = "guild", features = { "guild", "quests" }, clerk = true, line = "unlock_guild", icon = "banner" },
        { id = "workshop", features = { "gear", "upgrades" }, clerk = true, line = "unlock_workshop", icon = "hammer" },
    },
    day1_supply_floor = 15,
}

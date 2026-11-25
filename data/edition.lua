-- data/edition.lua
-- 판(edition): 본편 / 무료 체험판(데모). 로직 없음 — systems/Edition 이 읽는다.
--   demo           : true = 체험판. tools/build_windows.ps1 -Demo 가 이 파일의 `demo = false,` 한 줄만 true 로 바꿔 .love 에 싣는다
--                    (개발 실행은 love . --demo). 데모 빌드는 실행 파일 이름도 MidnightDungeonWorkshopDemo
--   demo_contracts : 체험판에서 고를 수 있는 계약 — 본편 수치 그대로, 그 밖의 계약 카드는 "본편" 잠금
--   store_url      : 체험판 완료 화면의 [본편 상점] 버튼이 여는 주소 (비어 있으면 버튼을 숨긴다)
--   full_features  : 체험판 완료 줄에 나열하는 본편 키워드 (로케일 edition.features.<id>)
--   playtest_log   : true = 플레이테스트 기록 (systems/PlaytestLog — 세이브 폴더 playtest_log.csv, 네트워크 없음).
--                    빌드 -Playtest 가 `playtest_log = false,` 한 줄만 true 로 바꿔 싣는다 (개발 실행 --playtest)
-- 체험판은 심연 무한 모드 · 스팀 도전과제 전달을 끈다. 세이브 폴더는 본편과 같다 (체험판 진행이 본편으로 이어진다).

return {
    demo = false,
    demo_contracts = { "apprentice" },
    store_url = "",
    full_features = { "contracts", "seasons", "portal", "endless" },
    playtest_log = false,
}

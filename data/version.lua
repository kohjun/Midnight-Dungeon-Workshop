-- data/version.lua
-- 게임 버전 (순수 데이터). 로직 없음.
--   version : 유의적 버전(semver) "주.부.수" — 스팀 배포 빌드마다 올린다. tools/build_windows.ps1 이 이 줄을 읽어
--             빌드 이름표에 쓰고, tools/SmokeBuild 가 형식을 검사한다
--   build   : "release" (배포) / "dev" (개발 중 시험판) — 화면 표시 · 로그 구분용

return {
    version = "1.0.0",
    build = "release",
}

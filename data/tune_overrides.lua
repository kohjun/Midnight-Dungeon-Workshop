-- data/tune_overrides.lua
-- 사람이 --tune 으로 고른 손맛 · 효과음 · UI 스킨 · 화면 후처리 값 (tools/DevTune 의 [현재 값 저장]이 기본값과 다른 항목만 다시 쓴다). 로직 없음.
-- 키 = "data 모듈 이름.필드.필드" 경로, 값 = 숫자 또는 true / false. systems/TuneOverrides 가 부팅 때(main.lua) data 표에 덮어쓴다.
-- 비워 두면 모든 값이 data/ 의 기본값 그대로다. 배포 빌드에 함께 들어간다 (tools/build_windows.ps1).

return {}
